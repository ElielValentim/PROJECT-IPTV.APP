import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/focus_card.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../ao_vivo/ao_vivo_screen.dart';
import '../conteudo/providers.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';

const _horasJanela = 12;

DateTime _inicioJanela() {
  final a = DateTime.now();
  final arred = DateTime(a.year, a.month, a.day, a.hour, a.minute >= 30 ? 30 : 0);
  return arred.subtract(const Duration(minutes: 30));
}

class DadosGuia {
  const DadosGuia(this.canais, this.programas, this.inicio, this.temEpg);
  final List<CanalRow> canais;
  final Map<String, List<ProgramaEpg>> programas;
  final DateTime inicio;
  final bool temEpg;
}

final _categoriaGuiaProvider = StateProvider<String?>((ref) => null);

final dadosGuiaProvider = FutureProvider.autoDispose.family<DadosGuia, String>((ref, cat) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(versaoCatalogoProvider);
  final inicio = _inicioJanela();
  if (lista == null) return DadosGuia(const [], const {}, inicio, false);
  final repo = ref.read(catalogoRepositoryProvider);
  final canais = await repo.canais(lista.id, categoriaId: cat, limite: 500);
  final chaves = canais.map((c) => c.epgChave).whereType<String>().toSet().toList();
  final fim = inicio.add(const Duration(hours: _horasJanela));
  final progs = <String, List<ProgramaEpg>>{};
  for (var i = 0; i < chaves.length; i += 800) {
    progs.addAll(await repo.programas(
      lista.id,
      chaves.sublist(i, (i + 800).clamp(0, chaves.length)),
      de: inicio.toUtc(),
      ate: fim.toUtc(),
    ));
  }
  return DadosGuia(canais, progs, inicio, await repo.temEpg(lista.id));
});

class GuiaScreen extends ConsumerStatefulWidget {
  const GuiaScreen({super.key});

  @override
  ConsumerState<GuiaScreen> createState() => _GuiaScreenState();
}

class _GuiaScreenState extends ConsumerState<GuiaScreen> {
  double _deslocamento = 0; // px do eixo de tempo
  double _larguraVisivel = 800;

  double get _pxPorMin => ref.read(isTvProvider) ? 6 : 4;

  void _garantirVisivel(double x, double largura) {
    var d = _deslocamento;
    if (x < d) d = x;
    if (x + largura > d + _larguraVisivel) d = (x + largura - _larguraVisivel).clamp(0, x);
    final maximo = _horasJanela * 60 * _pxPorMin - _larguraVisivel;
    d = d.clamp(0, maximo < 0 ? 0 : maximo);
    if (d != _deslocamento) setState(() => _deslocamento = d);
  }

  Future<void> _abrirPrograma(CanalRow c, ProgramaEpg? p, List<CanalRow> canais) async {
    final agora = DateTime.now().toUtc();
    if (p == null || p.emExibicao(agora)) {
      await abrirCanal(context, ref, c, fila: canais);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p.titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${c.nome} • ${formatarHora(p.inicio)} – ${formatarHora(p.fim)}',
                style: AppText.sora(13, cor: AppColors.mu)),
            if (p.descricao != null) ...[const SizedBox(height: 12), Text(p.descricao!)],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
          FilledButton(
            autofocus: true,
            onPressed: () {
              Navigator.pop(ctx);
              abrirCanal(context, ref, c, fila: canais);
            },
            child: const Text('Ver canal agora'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isTv = ref.watch(isTvProvider);
    final cats = ref.watch(categoriasAoVivoProvider);
    return Scaffold(
      appBar: isTv ? null : AppBar(title: const Text('Guia de programação')),
      body: cats.when(
        loading: () => const Carregando(),
        error: (_, _) => EstadoMensagem.erro('Não foi possível abrir o guia.'),
        data: (todas) {
          final reais = todas.where((c) => !c.$1.startsWith('__')).toList();
          if (reais.isEmpty) {
            return const EstadoMensagem(icone: Icons.grid_view_rounded, titulo: 'Sem canais ao vivo');
          }
          final cat = ref.watch(_categoriaGuiaProvider) ?? reais.first.$1;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(isTv ? 28 : 8, isTv ? 20 : 4, isTv ? 28 : 8, 4),
                child: SizedBox(
                  height: 50,
                  child: FocusTraversalGroup(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: reais.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => ChoiceChip(
                        label: Text(reais[i].$2),
                        selected: reais[i].$1 == cat,
                        onSelected: (_) async {
                          final bloq = await ref.read(categoriasBloqueadasProvider(TipoConteudo.aoVivo).future);
                          if (bloq.contains(reais[i].$1) && context.mounted && !await pedirPin(context, ref)) return;
                          ref.read(_categoriaGuiaProvider.notifier).state = reais[i].$1;
                          setState(() => _deslocamento = 0);
                        },
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(child: _grade(cat, isTv)),
            ],
          );
        },
      ),
    );
  }

  Widget _grade(String cat, bool isTv) {
    final dados = ref.watch(dadosGuiaProvider(cat));
    final destaque = Theme.of(context).colorScheme.primary;
    return dados.when(
      loading: () => const Carregando(texto: 'Carregando programação…'),
      error: (_, _) => EstadoMensagem.erro('Não foi possível carregar a programação.'),
      data: (d) {
        if (!d.temEpg) {
          return EstadoMensagem(
            icone: Icons.event_note_rounded,
            titulo: 'Guia ainda não carregado',
            mensagem: 'A lista não trouxe o guia de programação. Informe a URL do EPG em '
                'Configurações → Guia de programação.',
            rotuloAcao: 'Atualizar guia agora',
            onAcao: () async {
              final l = ref.read(listaAtivaProvider);
              if (l != null) await ref.read(syncProvider.notifier).atualizarEpg(l);
            },
          );
        }
        final pxMin = _pxPorMin;
        final larguraCanal = isTv ? 220.0 : 130.0;
        final alturaLinha = isTv ? 72.0 : 64.0;
        final agora = DateTime.now();
        final xAgora = agora.difference(d.inicio).inMinutes * pxMin;

        return LayoutBuilder(builder: (context, c) {
          _larguraVisivel = c.maxWidth - larguraCanal - (isTv ? 56 : 16);
          return GestureDetector(
            onHorizontalDragUpdate: isTv
                ? null
                : (g) => setState(() {
                      final maximo = _horasJanela * 60 * pxMin - _larguraVisivel;
                      _deslocamento = (_deslocamento - g.delta.dx).clamp(0, maximo < 0 ? 0 : maximo);
                    }),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: isTv ? 28 : 8),
              child: Column(
                children: [
                  // Cabeçalho com horários
                  SizedBox(
                    height: 34,
                    child: Row(
                      children: [
                        SizedBox(width: larguraCanal),
                        Expanded(
                          child: ClipRect(
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                for (var m = 0; m <= _horasJanela * 60; m += 30)
                                  Positioned(
                                    left: m * pxMin - _deslocamento,
                                    top: 8,
                                    child: Text(
                                      formatarHora(d.inicio.add(Duration(minutes: m))),
                                      style: AppText.sora(12, peso: 600, cor: AppColors.mu),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: FocusTraversalGroup(
                      child: ListView.builder(
                        itemCount: d.canais.length,
                        itemExtent: alturaLinha,
                        itemBuilder: (ctx, i) {
                          final canal = d.canais[i];
                          final progs = canal.epgChave == null ? const <ProgramaEpg>[] : (d.programas[canal.epgChave] ?? const []);
                          return Row(
                            children: [
                              SizedBox(
                                width: larguraCanal,
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 8, top: 3, bottom: 3),
                                  child: Container(
                                    decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(10)),
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    child: Row(children: [
                                      SizedBox(
                                        width: 40,
                                        height: 30,
                                        child: ImagemRede(url: canal.logo, nome: canal.nome, fit: BoxFit.contain, larguraCache: 100),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text('${canal.numero ?? ''} ${canal.nome}', maxLines: 2,
                                            overflow: TextOverflow.ellipsis, style: AppText.sora(12, peso: 600, cor: AppColors.tx)),
                                      ),
                                    ]),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: ClipRect(
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      if (progs.isEmpty)
                                        Positioned(
                                          left: 0,
                                          top: 3,
                                          bottom: 3,
                                          width: _larguraVisivel,
                                          child: FocusCard(
                                            escala: 1,
                                            raio: 8,
                                            onTap: () => _abrirPrograma(canal, null, d.canais),
                                            child: Container(
                                              color: AppColors.card,
                                              alignment: Alignment.centerLeft,
                                              padding: const EdgeInsets.symmetric(horizontal: 12),
                                              child: Text('Sem programação', style: AppText.sora(12, cor: AppColors.mu)),
                                            ),
                                          ),
                                        ),
                                      for (final p in progs)
                                        _blocoPrograma(p, d, canal, pxMin, destaque),
                                      Positioned(
                                        left: xAgora - _deslocamento,
                                        top: 0,
                                        bottom: 0,
                                        child: IgnorePointer(child: Container(width: 2, color: destaque)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  Widget _blocoPrograma(ProgramaEpg p, DadosGuia d, CanalRow canal, double pxMin, Color destaque) {
    final ini = p.inicio.toLocal();
    final fim = p.fim.toLocal();
    final janelaFim = d.inicio.add(const Duration(hours: _horasJanela));
    final iniC = ini.isBefore(d.inicio) ? d.inicio : ini;
    final fimC = fim.isAfter(janelaFim) ? janelaFim : fim;
    final x = iniC.difference(d.inicio).inMinutes * pxMin;
    final w = (fimC.difference(iniC).inMinutes * pxMin).clamp(24.0, double.infinity);
    final noAr = p.emExibicao(DateTime.now().toUtc());
    return Positioned(
      left: x - _deslocamento,
      top: 3,
      bottom: 3,
      width: w - 4,
      child: FocusCard(
        escala: 1,
        raio: 8,
        corFundoFoco: destaque.withValues(alpha: 0.25),
        onFocusChange: (f) {
          if (f) _garantirVisivel(x, w);
        },
        onTap: () => _abrirPrograma(canal, p, d.canais),
        child: Container(
          color: noAr ? destaque.withValues(alpha: 0.14) : AppColors.card,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(p.titulo, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppText.sora(13, peso: 600, cor: AppColors.tx)),
              Text('${formatarHora(p.inicio)} – ${formatarHora(p.fim)}', maxLines: 1,
                  style: AppText.sora(11, cor: AppColors.mu)),
            ],
          ),
        ),
      ),
    );
  }
}
