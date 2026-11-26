import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/focus_card.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../data/local/preferences.dart';
import '../conteudo/providers.dart';
import '../conteudo/widgets.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';
import '../player/item_reproducao.dart';

const _catFavoritos = '__favoritos';
const _catRecentes = '__recentes';

/// Última categoria e canal vistos (o foco volta para eles).
final ultimaCategoriaAoVivoProvider = StateProvider<String?>((ref) => null);
final ultimoCanalProvider = StateProvider<int>((ref) => 0);

final categoriasAoVivoProvider = FutureProvider.autoDispose<List<(String, String)>>((ref) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(versaoCatalogoProvider);
  if (lista == null) return [];
  final cats = await ref.read(catalogoRepositoryProvider).categorias(lista.id, TipoConteudo.aoVivo);
  return [
    (_catFavoritos, '★ Favoritos'),
    (_catRecentes, 'Recentes'),
    for (final c in cats) (c.extId, c.nome),
  ];
});

class CanaisComEpg {
  const CanaisComEpg(this.canais, this.agora);
  final List<CanalRow> canais;
  final Map<String, ProgramaEpg> agora;
}

final canaisDaCategoriaProvider = FutureProvider.autoDispose.family<CanaisComEpg, String>((ref, cat) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(versaoCatalogoProvider);
  if (lista == null) return const CanaisComEpg([], {});
  final repo = ref.read(catalogoRepositoryProvider);
  final ocultas = await ref.watch(categoriasOcultasProvider(TipoConteudo.aoVivo).future);
  List<CanalRow> canais;
  if (cat == _catFavoritos) {
    canais = await repo.canaisPorIds(lista.id, await repo.favoritos(lista.id, 'canal'));
  } else if (cat == _catRecentes) {
    canais = await repo.canaisPorIds(lista.id, await repo.canaisRecentes(lista.id, limite: 30));
  } else {
    canais = await repo.canais(lista.id, categoriaId: cat);
  }
  if (cat == _catFavoritos || cat == _catRecentes) {
    canais = canais.where((c) => !ocultas.contains(c.categoriaId)).toList();
  }
  // Programa atual de cada canal (em blocos, para listas grandes).
  final agora = DateTime.now().toUtc();
  final chaves = canais.map((c) => c.epgChave).whereType<String>().toSet().toList();
  final atual = <String, ProgramaEpg>{};
  for (var i = 0; i < chaves.length; i += 800) {
    final parte = chaves.sublist(i, (i + 800).clamp(0, chaves.length));
    final m = await repo.programas(lista.id, parte, de: agora, ate: agora.add(const Duration(minutes: 1)));
    m.forEach((k, v) {
      for (final p in v) {
        if (p.emExibicao(agora)) atual[k] = p;
      }
    });
  }
  return CanaisComEpg(canais, atual);
});

class AoVivoScreen extends ConsumerStatefulWidget {
  const AoVivoScreen({super.key});

  @override
  ConsumerState<AoVivoScreen> createState() => _AoVivoScreenState();
}

class _AoVivoScreenState extends ConsumerState<AoVivoScreen> {
  CanalRow? _focado;

  void _selecionarCategoria(String id) async {
    if (id != _catFavoritos && id != _catRecentes) {
      final bloqueadas = await ref.read(categoriasBloqueadasProvider(TipoConteudo.aoVivo).future);
      if (bloqueadas.contains(id) && mounted) {
        if (!await pedirPin(context, ref)) return;
      }
    }
    ref.read(ultimaCategoriaAoVivoProvider.notifier).state = id;
    ref.read(ultimoCanalProvider.notifier).state = 0;
  }

  Future<void> _favoritar(CanalRow c) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final fav = await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, 'canal', c.extId);
    if (mounted) mostrarMensagem(context, fav ? '${c.nome} adicionado aos favoritos' : '${c.nome} removido dos favoritos');
    ref.invalidate(canaisDaCategoriaProvider(_catFavoritos));
  }

  @override
  Widget build(BuildContext context) {
    final isTv = ref.watch(isTvProvider);
    final cats = ref.watch(categoriasAoVivoProvider);
    final bloqueadas = ref.watch(categoriasBloqueadasProvider(TipoConteudo.aoVivo)).value ?? {};

    return Scaffold(
      appBar: isTv ? null : AppBar(title: const Text('TV ao vivo')),
      body: cats.when(
        loading: () => const Carregando(),
        error: (_, _) => EstadoMensagem.erro('Não foi possível abrir os canais.',
            onTentarNovamente: () => ref.invalidate(categoriasAoVivoProvider)),
        data: (lista) {
          if (lista.length <= 2) {
            return const EstadoMensagem(
              icone: Icons.live_tv_rounded,
              titulo: 'Sem canais ao vivo',
              mensagem: 'A lista ativa não tem canais ao vivo.',
            );
          }
          final atual = ref.watch(ultimaCategoriaAoVivoProvider) ?? lista[2].$1;
          final seletor = SeletorCategorias(
            itens: lista,
            selecionada: atual,
            bloqueadas: bloqueadas,
            onSelecionar: _selecionarCategoria,
          );
          final canais = _ListaCanais(
            categoria: atual,
            onFocar: (c) => setState(() => _focado = c),
            onFavoritar: _favoritar,
          );
          if (!isTv) {
            return Column(children: [seletor, Expanded(child: canais)]);
          }
          return Row(
            children: [
              SizedBox(width: 250, child: seletor),
              Container(width: 1, color: AppColors.line),
              Expanded(child: canais),
              if (MediaQuery.sizeOf(context).width > 1000)
                SizedBox(width: 400, child: _Previa(canal: _focado)),
            ],
          );
        },
      ),
    );
  }
}

class _ListaCanais extends ConsumerWidget {
  const _ListaCanais({required this.categoria, required this.onFocar, required this.onFavoritar});
  final String categoria;
  final ValueChanged<CanalRow> onFocar;
  final ValueChanged<CanalRow> onFavoritar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(canaisDaCategoriaProvider(categoria));
    final destaque = Theme.of(context).colorScheme.primary;
    final isTv = ref.watch(isTvProvider);
    return dados.when(
      loading: () => const Carregando(),
      error: (_, _) => EstadoMensagem.erro('Não foi possível carregar os canais.'),
      data: (d) {
        if (d.canais.isEmpty) {
          return EstadoMensagem(
            icone: categoria == _catFavoritos ? Icons.star_border_rounded : Icons.tv_off_rounded,
            titulo: categoria == _catFavoritos ? 'Nenhum favorito ainda' : 'Nenhum canal aqui',
            mensagem: categoria == _catFavoritos
                ? (isTv
                      ? 'Aperte o botão de menu do controle (ou segure OK) num canal para favoritar.'
                      : 'Toque e segure num canal para favoritar.')
                : null,
          );
        }
        final ultimo = ref.read(ultimoCanalProvider).clamp(0, d.canais.length - 1);
        final agoraUtc = DateTime.now().toUtc();
        return FocusTraversalGroup(
          child: ListView.builder(
            key: PageStorageKey('canais-$categoria'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            itemCount: d.canais.length,
            itemExtent: 76,
            controller: ScrollController(initialScrollOffset: (ultimo * 76.0 - 150).clamp(0, double.infinity)),
            itemBuilder: (ctx, i) {
              final c = d.canais[i];
              final prog = c.epgChave == null ? null : d.agora[c.epgChave];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: FocusCard(
                  escala: 1.02,
                  raio: 12,
                  autofocus: isTv && i == ultimo,
                  corFundoFoco: destaque.withValues(alpha: 0.12),
                  onFocusChange: (f) {
                    if (f) {
                      ref.read(ultimoCanalProvider.notifier).state = i;
                      onFocar(c);
                    }
                  },
                  onTap: () => abrirCanal(context, ref, c, fila: d.canais),
                  onLongPress: () => onFavoritar(c),
                  child: Container(
                    color: AppColors.card,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 44,
                          child: Text('${c.numero ?? ''}', style: AppText.sora(14, peso: 700, cor: AppColors.mu)),
                        ),
                        SizedBox(
                          width: 72,
                          height: 46,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: ImagemRede(url: c.logo, nome: c.nome, fit: BoxFit.contain, larguraCache: 150),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.nome, maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: AppText.sora(15, peso: 600, cor: AppColors.tx)),
                              if (prog != null) ...[
                                const SizedBox(height: 3),
                                Text(prog.titulo, maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: AppText.sora(12, cor: AppColors.mu)),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: prog.progresso(agoraUtc),
                                  minHeight: 3,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// Prévia do canal focado: player separado e leve, mudo por padrão.
class _Previa extends ConsumerStatefulWidget {
  const _Previa({required this.canal});
  final CanalRow? canal;

  @override
  ConsumerState<_Previa> createState() => _PreviaState();
}

class _PreviaState extends ConsumerState<_Previa> {
  Player? _player;
  VideoController? _video;
  Timer? _atraso;
  ProgramaEpg? _agora;
  ProgramaEpg? _proximo;

  @override
  void initState() {
    super.initState();
    _agendar();
  }

  @override
  void didUpdateWidget(covariant _Previa old) {
    super.didUpdateWidget(old);
    if (old.canal?.extId != widget.canal?.extId) _agendar();
  }

  void _agendar() {
    _atraso?.cancel();
    final c = widget.canal;
    if (c == null) return;
    _carregarEpg(c);
    // Espera o foco parar num canal antes de abrir o stream.
    _atraso = Timer(const Duration(milliseconds: 800), () => _tocar(c));
  }

  Future<void> _carregarEpg(CanalRow c) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final ap = await ref.read(catalogoRepositoryProvider).agoraProximo(lista.id, c.epgChave);
    if (mounted && widget.canal?.extId == c.extId) {
      setState(() {
        _agora = ap.agora;
        _proximo = ap.proximo;
      });
    }
  }

  Future<void> _tocar(CanalRow c) async {
    final bloqueadas = await ref.read(categoriasOcultasProvider(TipoConteudo.aoVivo).future);
    if (!mounted || bloqueadas.contains(c.categoriaId)) return;
    final f = fabricaAtual(ref);
    if (f == null) return;
    final ItemReproducao item = f.canal(c);
    if (_player == null) {
      _player = Player(configuration: const PlayerConfiguration(bufferSize: 8 * 1024 * 1024, title: 'VNEXUS TV prévia'));
      _video = VideoController(_player!, configuration: const VideoControllerConfiguration(width: 640, height: 360));
      final comSom = ref.read(settingsProvider).previaComSom;
      await _player!.setVolume(comSom ? 70 : 0);
      setState(() {});
    }
    try {
      await _player!.open(Media(item.url, httpHeaders: {
        'User-Agent': (item.userAgent?.isNotEmpty ?? false) ? item.userAgent! : ref.read(userAgentProvider),
        if (item.referrer?.isNotEmpty ?? false) 'Referer': item.referrer!,
      }));
    } catch (_) {}
  }

  @override
  void dispose() {
    _atraso?.cancel();
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.canal;
    final destaque = Theme.of(context).colorScheme.primary;
    final agoraUtc = DateTime.now().toUtc();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 28, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                color: Colors.black,
                child: _video == null
                    ? Center(child: Icon(Icons.live_tv_rounded, size: 48, color: destaque.withValues(alpha: 0.6)))
                    : Video(controller: _video!, controls: NoVideoControls, wakelock: false),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (c != null) ...[
            Text(c.nome, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppText.unbounded(18, cor: AppColors.tx)),
            const SizedBox(height: 12),
            if (_agora != null) ...[
              Text('AGORA • ${formatarHora(_agora!.inicio)} – ${formatarHora(_agora!.fim)}',
                  style: AppText.sora(11, peso: 700, cor: destaque)),
              const SizedBox(height: 3),
              Text(_agora!.titulo, style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: _agora!.progresso(agoraUtc), minHeight: 4,
                  borderRadius: BorderRadius.circular(4)),
              if (_agora!.descricao != null) ...[
                const SizedBox(height: 8),
                Text(_agora!.descricao!, maxLines: 4, overflow: TextOverflow.ellipsis,
                    style: AppText.sora(12, cor: AppColors.mu, altura: 1.4)),
              ],
            ] else
              Text('Sem informação de programação', style: AppText.sora(12, cor: AppColors.mu)),
            if (_proximo != null) ...[
              const SizedBox(height: 12),
              Text('A SEGUIR • ${formatarHora(_proximo!.inicio)}', style: AppText.sora(11, peso: 700, cor: AppColors.mu)),
              Text(_proximo!.titulo, style: AppText.sora(14, cor: AppColors.tx)),
            ],
            const Spacer(),
            Text('OK para assistir • Menu para favoritar', style: AppText.sora(11, cor: AppColors.mu)),
          ],
        ],
      ),
    );
  }
}
