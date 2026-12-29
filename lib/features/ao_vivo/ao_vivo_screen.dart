import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../busca/escopo_busca.dart';
import '../../core/device/device_profile.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../data/local/preferences.dart';
import '../../router/rotas.dart';
import '../conteudo/providers.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';
import '../player/item_reproducao.dart';

const catTodos = '__todos';
const catFavoritos = '__favoritos';

/// Última categoria e canal vistos (o foco volta para eles).
final ultimaCategoriaAoVivoProvider = StateProvider<String?>((ref) => null);
final ultimoCanalProvider = StateProvider<int>((ref) => 0);

/// (id, nome) das categorias de canais (usado também pelo Guia).
final categoriasAoVivoProvider =
    FutureProvider.autoDispose<List<(String, String)>>((ref) async {
      final lista = ref.watch(listaAtivaProvider);
      ref.watch(versaoCatalogoProvider);
      if (lista == null) return [];
      final cats = await ref
          .read(catalogoRepositoryProvider)
          .categorias(lista.id, TipoConteudo.aoVivo);
      return [for (final c in cats) (c.extId, c.nome)];
    });

class CategoriaContada {
  const CategoriaContada(this.id, this.nome, this.quantidade);
  final String id;
  final String nome;
  final int quantidade;
}

/// Chips "Todos 16", "Favoritos 3", "Notícias 2"… (`liveCats()`).
final categoriasContadasProvider =
    FutureProvider.autoDispose<List<CategoriaContada>>((ref) async {
      final lista = ref.watch(listaAtivaProvider);
      ref.watch(versaoCatalogoProvider);
      ref.watch(_versaoFavoritosProvider);
      if (lista == null) return [];
      final repo = ref.read(catalogoRepositoryProvider);
      final ocultas = await ref.watch(
        categoriasOcultasProvider(TipoConteudo.aoVivo).future,
      );
      final cont = await repo.contagemCanaisPorCategoria(lista.id);
      final cats = (await repo.categorias(
        lista.id,
        TipoConteudo.aoVivo,
      )).where((c) => (cont[c.extId] ?? 0) > 0).toList();
      final total = [
        for (final c in cats)
          if (!ocultas.contains(c.extId)) cont[c.extId] ?? 0,
      ].fold<int>(0, (a, b) => a + b);
      final favs = (await repo.canaisPorIds(
        lista.id,
        await repo.favoritos(lista.id, 'canal'),
      )).where((c) => !ocultas.contains(c.categoriaId)).length;
      return [
        CategoriaContada(catTodos, 'Todos', total),
        CategoriaContada(catFavoritos, 'Favoritos', favs),
        for (final c in cats)
          CategoriaContada(c.extId, c.nome, cont[c.extId] ?? 0),
      ];
    });

final _versaoFavoritosProvider = StateProvider<int>((ref) => 0);

class CanaisComEpg {
  const CanaisComEpg(
    this.canais,
    this.agora, {
    this.favoritos = const {},
    this.categorias = const {},
  });
  final List<CanalRow> canais;
  final Map<String, ProgramaEpg> agora;
  final Set<String> favoritos;

  /// id → nome da categoria (mostrado quando o canal não tem EPG).
  final Map<String, String> categorias;
}

final canaisDaCategoriaProvider = FutureProvider.autoDispose
    .family<CanaisComEpg, String>((ref, cat) async {
      final lista = ref.watch(listaAtivaProvider);
      ref.watch(versaoCatalogoProvider);
      ref.watch(_versaoFavoritosProvider);
      if (lista == null) return const CanaisComEpg([], {});
      final repo = ref.read(catalogoRepositoryProvider);
      final ocultas = await ref.watch(
        categoriasOcultasProvider(TipoConteudo.aoVivo).future,
      );
      final favoritos = (await repo.favoritos(lista.id, 'canal')).toSet();
      List<CanalRow> canais;
      if (cat == catFavoritos) {
        canais = (await repo.canaisPorIds(
          lista.id,
          favoritos.toList(),
        )).where((c) => !ocultas.contains(c.categoriaId)).toList();
      } else if (cat == catTodos) {
        canais = await repo.canais(lista.id, excluirCategorias: ocultas);
      } else {
        canais = await repo.canais(lista.id, categoriaId: cat);
      }
      // Programa atual de cada canal (em blocos, para listas grandes).
      final agora = DateTime.now().toUtc();
      final chaves = canais
          .map((c) => c.epgChave)
          .whereType<String>()
          .toSet()
          .toList();
      final atual = <String, ProgramaEpg>{};
      for (var i = 0; i < chaves.length; i += 800) {
        final parte = chaves.sublist(i, (i + 800).clamp(0, chaves.length));
        final m = await repo.programas(
          lista.id,
          parte,
          de: agora,
          ate: agora.add(const Duration(minutes: 1)),
        );
        m.forEach((k, v) {
          for (final p in v) {
            if (p.emExibicao(agora)) atual[k] = p;
          }
        });
      }
      final nomes = {
        for (final c in await repo.categorias(lista.id, TipoConteudo.aoVivo))
          c.extId: limparNomeCategoria(c.nome),
      };
      return CanaisComEpg(
        canais,
        atual,
        favoritos: favoritos,
        categorias: nomes,
      );
    });

/// `V.live`.
class AoVivoScreen extends ConsumerStatefulWidget {
  const AoVivoScreen({super.key});

  @override
  ConsumerState<AoVivoScreen> createState() => _AoVivoScreenState();
}

class _AoVivoScreenState extends ConsumerState<AoVivoScreen> {
  CanalRow? _focado;

  /// Último canal assistido (o app já abre nele).
  String? _ultimoCanalId;
  bool _posicionado = false;

  /// Canal em que a lista foi posicionada ao abrir. Não acompanha o foco: se
  /// acompanhasse, a lista seria recriada e o canal focado perderia o foco.
  int _ancora = 0;

  @override
  void initState() {
    super.initState();
    // Primeira entrada na sessão: começa em "Todos", no último canal assistido.
    if (ref.read(ultimaCategoriaAoVivoProvider) == null) {
      final lista = ref.read(listaAtivaProvider);
      if (lista != null) {
        ref
            .read(catalogoRepositoryProvider)
            .canaisRecentes(lista.id, limite: 1)
            .then((r) {
              if (mounted && r.isNotEmpty) {
                setState(() => _ultimoCanalId = r.first);
              }
            });
      }
    } else {
      _posicionado = true;
    }
  }

  Future<void> _selecionarCategoria(String id) async {
    if (id != catFavoritos && id != catTodos) {
      final bloqueadas = await ref.read(
        categoriasBloqueadasProvider(TipoConteudo.aoVivo).future,
      );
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
    final fav = await ref
        .read(catalogoRepositoryProvider)
        .alternarFavorito(lista.id, 'canal', c.extId);
    if (mounted) {
      mostrarMensagem(
        context,
        fav
            ? '${c.nome} adicionado aos favoritos'
            : '${c.nome} removido dos favoritos',
      );
    }
    ref.read(_versaoFavoritosProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final tv = ref.watch(isTvProvider);
    final cats = ref.watch(categoriasContadasProvider).value;
    if (cats == null) return const Carregando();
    if (cats.length <= 2 && (cats.isEmpty || cats.first.quantidade == 0)) {
      return const EstadoMensagem(
        icone: Icons.live_tv_rounded,
        titulo: 'Sem canais ao vivo',
        mensagem: 'A lista ativa não tem canais ao vivo.',
      );
    }
    final atual = ref.watch(ultimaCategoriaAoVivoProvider) ?? catTodos;
    final dados = ref.watch(canaisDaCategoriaProvider(atual)).value;
    if (!_posicionado &&
        _ultimoCanalId != null &&
        dados != null &&
        atual == catTodos) {
      _posicionado = true;
      final i = dados.canais.indexWhere((c) => c.extId == _ultimoCanalId);
      if (i >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ref.read(ultimoCanalProvider.notifier).state = i;
          setState(() {
            _focado = dados.canais[i];
            _ancora = i;
          });
        });
      }
    }
    final lista = ref.watch(listaAtivaProvider);
    return AoVivoView(
      tv: tv,
      categorias: cats,
      categoria: atual,
      dados: dados,
      nomeLista: lista?.nome,
      focado: _focado,
      ultimoIndice: ref.read(ultimoCanalProvider),
      ancora: _ancora,
      onCategoria: _selecionarCategoria,
      onGuia: () => context.go(Rotas.guia),
      onBuscar: () => abrirBuscaDaAba(context, EscopoBusca.canais, tv: tv),
      onPerfil: () => context.go(Rotas.config),
      onCanal: (c) => abrirCanal(context, ref, c, fila: dados?.canais),
      onFavoritar: _favoritar,
      onFocar: (i, c) {
        ref.read(ultimoCanalProvider.notifier).state = i;
        setState(() => _focado = c);
      },
      previa: tv
          ? (c) => _Previa(
              canal: c,
              onTelaCheia: () =>
                  abrirCanal(context, ref, c, fila: dados?.canais),
              onFavoritar: () => _favoritar(c),
              onGuia: () => context.go(Rotas.guia),
              favorito: dados?.favoritos.contains(c.extId) ?? false,
              categoria: dados?.categorias[c.categoriaId],
            )
          : null,
    );
  }
}

/// Parte visual da tela Ao vivo (sem provedores) — usada também nas capturas.
class AoVivoView extends StatelessWidget {
  const AoVivoView({
    super.key,
    required this.categorias,
    required this.categoria,
    required this.dados,
    this.tv = false,
    this.nomeLista,
    this.focado,
    this.ultimoIndice = 0,
    this.ancora = 0,
    this.agoraRef,
    this.onCategoria,
    this.onGuia,
    this.onBuscar,
    this.onPerfil,
    this.onCanal,
    this.onFavoritar,
    this.onFocar,
    this.previa,
  });

  final List<CategoriaContada> categorias;
  final String categoria;
  final CanaisComEpg? dados;
  final bool tv;
  final String? nomeLista;
  final CanalRow? focado;
  final int ultimoIndice;

  /// Muda só quando a lista deve ser reposicionada (último canal assistido).
  final int ancora;
  final DateTime? agoraRef;
  final ValueChanged<String>? onCategoria;
  final VoidCallback? onGuia;
  final VoidCallback? onBuscar;
  final VoidCallback? onPerfil;
  final ValueChanged<CanalRow>? onCanal;
  final ValueChanged<CanalRow>? onFavoritar;
  final void Function(int indice, CanalRow canal)? onFocar;

  /// Prévia do canal focado (TV). `null` nas capturas.
  final Widget Function(CanalRow canal)? previa;

  Widget _lista(BuildContext context) {
    final d = dados;
    if (d == null) return const Carregando();
    if (d.canais.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(40),
        child: Text(
          categoria == catFavoritos
              ? (tv
                    ? 'Nenhum favorito ainda. Aperte Menu (ou segure OK) num canal para favoritar.'
                    : 'Nenhum favorito ainda. Toque e segure num canal para favoritar.')
              : 'Nenhum canal nesta categoria.',
          textAlign: TextAlign.center,
          style: VnTipo.sora(14, cor: VnCor.mu),
        ),
      );
    }
    final agoraUtc = agoraRef ?? DateTime.now().toUtc();
    final ultimo = ultimoIndice.clamp(0, d.canais.length - 1);
    final sel =
        focado?.extId ?? (tv || ultimo > 0 ? d.canais[ultimo].extId : null);
    return FocusTraversalGroup(
      child: _RolagemInicial(
        key: ValueKey('canais-$categoria-$ancora'),
        // Já abre rolado até o último canal assistido.
        deslocamento: (ultimo * 70.0 - 140).clamp(0, double.infinity),
        builder: (controller) => ListView.builder(
          controller: controller,
          padding: tv
              ? const EdgeInsets.fromLTRB(14, 10, 14, 40)
              : const EdgeInsets.fromLTRB(12, 8, 12, 20),
          itemCount: d.canais.length,
          itemExtent: 70,
          itemBuilder: (ctx, i) {
            final c = d.canais[i];
            final p = c.epgChave == null ? null : d.agora[c.epgChave];
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: VnLinhaCanal(
                nome: c.nome,
                numero: c.numero,
                logo: c.logo,
                programa: p?.titulo ?? d.categorias[c.categoriaId],
                progresso: p?.progresso(agoraUtc),
                favorito: d.favoritos.contains(c.extId),
                catchup: c.catchup != null && c.catchup!.isNotEmpty,
                selecionado: c.extId == sel,
                autofocus: tv && i == ultimo,
                onTap: () => onCanal?.call(c),
                onLongPress: () => onFavoritar?.call(c),
                onFocado: () => onFocar?.call(i, c),
                // Windows: o foco liga a prévia; no clique ela tocaria atrás da tela cheia.
                focoNoClique: false,
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!tv) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VnHeader(
            titulo: 'Ao vivo',
            extras: [
              VnIconButton(
                icone: Icons.event_note_outlined,
                onTap: onGuia ?? () {},
                dica: 'Guia',
              ),
            ],
            onBuscar: onBuscar,
            onPerfil: onPerfil,
          ),
          VnChipBar(
            children: [
              for (final c in categorias)
                VnChip(
                  texto: '${limparNomeCategoria(c.nome)} ${c.quantidade}',
                  ativo: c.id == categoria,
                  onTap: () => onCategoria?.call(c.id),
                ),
            ],
          ),
          Expanded(child: _lista(context)),
        ],
      );
    }
    final acc = vnAcc(context);
    final d = dados;
    final canalPrevia =
        focado ??
        (d == null || d.canais.isEmpty
            ? null
            : d.canais[ultimoIndice.clamp(0, d.canais.length - 1)]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VnHeader(
          titulo: 'TV ao vivo',
          tv: true,
          onBuscar: onBuscar,
          extraTv: nomeLista == null
              ? null
              : Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: VnCor.linha),
                  ),
                  child: Text(
                    nomeLista!,
                    style: VnTipo.sora(11, cor: VnCor.mu),
                  ),
                ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // .cats
                SizedBox(
                  width: 190,
                  child: FocusTraversalGroup(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 10, 30),
                      children: [
                        for (final c in categorias)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: VnFoco(
                              raio: 12,
                              onTap: () => onCategoria?.call(c.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: c.id == categoria
                                      ? VnCor.card
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        limparNomeCategoria(c.nome),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: VnTipo.sora(
                                          13.5,
                                          peso: c.id == categoria ? 600 : 400,
                                          cor: c.id == categoria
                                              ? Colors.white
                                              : VnCor.catTx,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${c.quantidade}',
                                      style: VnTipo.sora(
                                        12,
                                        cor: c.id == categoria
                                            ? acc
                                            : VnCor.catNum,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // .chlist
                SizedBox(width: 380, child: _lista(context)),
                // .preview
                Expanded(
                  child: canalPrevia == null
                      ? const SizedBox.shrink()
                      : (previa?.call(canalPrevia) ??
                            PreviaCanalView(
                              canal: canalPrevia,
                              agora: canalPrevia.epgChave == null
                                  ? null
                                  : d?.agora[canalPrevia.epgChave],
                              categoria: d?.categorias[canalPrevia.categoriaId],
                              favorito:
                                  d?.favoritos.contains(canalPrevia.extId) ??
                                  false,
                              agoraRef: agoraRef,
                            )),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// `.preview` — vídeo 16:9, etiquetas, programa atual, próximos e ações.
class PreviaCanalView extends StatelessWidget {
  const PreviaCanalView({
    super.key,
    required this.canal,
    this.video,
    this.agora,
    this.proximos = const [],
    this.categoria,
    this.favorito = false,
    this.agoraRef,
    this.onTelaCheia,
    this.onFavoritar,
    this.onGuia,
  });

  final CanalRow canal;
  final Widget? video;
  final ProgramaEpg? agora;
  final List<ProgramaEpg> proximos;
  final String? categoria;
  final bool favorito;
  final DateTime? agoraRef;
  final VoidCallback? onTelaCheia;
  final VoidCallback? onFavoritar;
  final VoidCallback? onGuia;

  String _hm(DateTime d) {
    final l = d.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final a = agora;
    final agoraUtc = agoraRef ?? DateTime.now().toUtc();
    final catchup = canal.catchup != null && canal.catchup!.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, VnEsp.lateralTv, 20),
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(VnRaio.preview),
            boxShadow: VnSombra.preview,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(VnRaio.preview),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // `vidLayer()`: sem vídeo, o `.fakevid` (Ken Burns + brilho).
                  video ?? VnVideoFalso(child: VnArte(nome: a?.titulo ?? canal.nome, mostrarTitulo: false)),
                  Positioned(
                    left: 14,
                    top: 14,
                    child: Row(
                      children: [
                        const VnAoVivo(),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x80000000),
                            borderRadius: BorderRadius.circular(VnRaio.tag),
                            border: Border.all(color: const Color(0x38FFFFFF)),
                          ),
                          child: Text(
                            '${canal.numero ?? ''} · ${canal.nome}',
                            style: VnTipo.tag(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            if (categoria != null) VnTag(categoria!),
            if (catchup) const VnTag('CATCH-UP', cor: VnCor.ciano),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          a?.titulo ?? canal.nome,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: VnTipo.unbounded(20, peso: 700),
        ),
        const SizedBox(height: 4),
        if (a != null) ...[
          Text(
            '${_hm(a.inicio)} – ${_hm(a.fim)} · faltam ${a.fim.difference(agoraUtc).inMinutes.clamp(1, 9999)} min',
            style: VnTipo.sora(12, cor: VnCor.mu),
          ),
          const SizedBox(height: 10),
          VnPbar(valor: a.progresso(agoraUtc)),
        ] else
          Text(
            'Sem informação de programação',
            style: VnTipo.sora(12, cor: VnCor.mu),
          ),
        if (proximos.isNotEmpty) ...[
          const SizedBox(height: 14),
          for (final p in proximos.take(3))
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: VnCor.ep,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 50,
                    child: Text(
                      _hm(p.inicio),
                      style: VnTipo.sora(12.5, peso: 600),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      p.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VnTipo.sora(12.5, cor: const Color(0xFFC8C2DF)),
                    ),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            VnBotao(
              texto: 'Tela cheia',
              icone: Icons.play_arrow_rounded,
              primario: true,
              pequeno: true,
              onTap: onTelaCheia ?? () {},
            ),
            VnBotao(
              texto: favorito ? 'Favorito' : 'Favoritar',
              icone: favorito
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              pequeno: true,
              onTap: onFavoritar ?? () {},
            ),
            VnBotao(
              texto: 'Guia',
              icone: Icons.event_note_outlined,
              pequeno: true,
              onTap: onGuia ?? () {},
            ),
          ],
        ),
      ],
    );
  }
}

/// Prévia do canal focado (TV): player separado e leve, mudo por padrão.
class _Previa extends ConsumerStatefulWidget {
  const _Previa({
    required this.canal,
    required this.onTelaCheia,
    required this.onFavoritar,
    required this.onGuia,
    required this.favorito,
    this.categoria,
  });

  final CanalRow canal;
  final VoidCallback onTelaCheia;
  final VoidCallback onFavoritar;
  final VoidCallback onGuia;
  final bool favorito;
  final String? categoria;

  @override
  ConsumerState<_Previa> createState() => _PreviaState();
}

class _PreviaState extends ConsumerState<_Previa> {
  Player? _player;
  VideoController? _video;
  Timer? _atraso;
  ProgramaEpg? _agora;
  List<ProgramaEpg> _proximos = const [];

  @override
  void initState() {
    super.initState();
    _agendar();
  }

  @override
  void didUpdateWidget(covariant _Previa old) {
    super.didUpdateWidget(old);
    if (old.canal.extId != widget.canal.extId) _agendar();
  }

  /// Busca aberta por cima da aba (APP-18): a prévia para e volta com ela.
  bool _naFrente = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final f = ModalRoute.of(context)?.isCurrent ?? true;
    if (f == _naFrente) return;
    _naFrente = f;
    if (f) {
      _agendar();
    } else {
      _atraso?.cancel();
      _player?.stop();
    }
  }

  void _agendar() {
    _atraso?.cancel();
    final c = widget.canal;
    _carregarEpg(c);
    // Prévia automática (padrão ligado): toca depois de 0,8 s parado no canal.
    if (!ref.read(settingsProvider).previaAutomatica) return;
    _atraso = Timer(const Duration(milliseconds: 800), () => _tocar(c));
  }

  Future<void> _carregarEpg(CanalRow c) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null || c.epgChave == null) {
      setState(() {
        _agora = null;
        _proximos = const [];
      });
      return;
    }
    final agora = DateTime.now().toUtc();
    final m = await ref
        .read(catalogoRepositoryProvider)
        .programas(
          lista.id,
          [c.epgChave!],
          de: agora,
          ate: agora.add(const Duration(hours: 6)),
        );
    final l = m[c.epgChave] ?? const [];
    if (mounted && widget.canal.extId == c.extId) {
      setState(() {
        _agora = l.where((p) => p.emExibicao(agora)).firstOrNull;
        _proximos = l.where((p) => p.inicio.isAfter(agora)).take(3).toList();
      });
    }
  }

  Future<void> _tocar(CanalRow c) async {
    final bloqueadas = await ref.read(
      categoriasOcultasProvider(TipoConteudo.aoVivo).future,
    );
    if (!mounted || !_naFrente || bloqueadas.contains(c.categoriaId)) return;
    final f = fabricaAtual(ref);
    if (f == null) return;
    final ItemReproducao item = f.canal(c);
    if (_player == null) {
      _player = Player(
        configuration: const PlayerConfiguration(
          bufferSize: 8 * 1024 * 1024,
          title: 'VNEXUS TV prévia',
        ),
      );
      _video = VideoController(
        _player!,
        configuration: const VideoControllerConfiguration(
          width: 640,
          height: 360,
        ),
      );
      final comSom = ref.read(settingsProvider).previaComSom;
      await _player!.setVolume(comSom ? 70 : 0);
      setState(() {});
    }
    try {
      await _player!.open(
        Media(
          item.url,
          httpHeaders: {
            'User-Agent': (item.userAgent?.isNotEmpty ?? false)
                ? item.userAgent!
                : ref.read(userAgentProvider),
            if (item.referrer?.isNotEmpty ?? false) 'Referer': item.referrer!,
          },
        ),
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _atraso?.cancel();
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PreviaCanalView(
    canal: widget.canal,
    video: _video == null
        ? null
        : Video(
            controller: _video!,
            controls: NoVideoControls,
            wakelock: false,
          ),
    agora: _agora,
    proximos: _proximos,
    categoria: widget.categoria,
    favorito: widget.favorito,
    onTelaCheia: widget.onTelaCheia,
    onFavoritar: widget.onFavoritar,
    onGuia: widget.onGuia,
  );
}

/// Cria o controle de rolagem uma única vez (abre já no deslocamento dado).
class _RolagemInicial extends StatefulWidget {
  const _RolagemInicial({
    super.key,
    required this.deslocamento,
    required this.builder,
  });
  final double deslocamento;
  final Widget Function(ScrollController controller) builder;

  @override
  State<_RolagemInicial> createState() => _RolagemInicialState();
}

class _RolagemInicialState extends State<_RolagemInicial> {
  late final ScrollController _c = ScrollController(
    initialScrollOffset: widget.deslocamento,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_c);
}
