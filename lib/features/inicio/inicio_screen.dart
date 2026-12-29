import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/suporte_whatsapp.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../data/local/preferences.dart';
import '../../router/rotas.dart';
import '../ao_vivo/ao_vivo_screen.dart';
import '../avisos/avisos.dart';
import '../conteudo/providers.dart';
import '../conteudo/vn_dados.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';

class DadosInicio {
  const DadosInicio({
    this.filmes = const [],
    this.series = const [],
    this.continuar = const [],
    this.aoVivo = const [],
    this.agora = const {},
    this.favFilmes = const {},
    this.favSeries = const {},
    this.categoriasFilmes = const {},
    this.categoriasSeries = const {},
    this.categoriasAoVivo = const [],
  });

  /// Recentes da lista (com capa primeiro).
  final List<FilmeRow> filmes;
  final List<SerieRow> series;
  final List<ProgressoRow> continuar;
  final List<CanalRow> aoVivo;
  final Map<String, ProgramaEpg> agora;
  final Set<String> favFilmes;
  final Set<String> favSeries;

  /// id → nome (para os chips do carrossel).
  final Map<String, String> categoriasFilmes;
  final Map<String, String> categoriasSeries;

  /// (id, nome) das categorias de canais.
  final List<(String, String)> categoriasAoVivo;

  bool get vazio => filmes.isEmpty && series.isEmpty && aoVivo.isEmpty && continuar.isEmpty;

  List<VnDestaque> destaques(int aba) {
    final fs = [
      for (final f in filmes.where((f) => f.capa != null))
        vnDestaqueFilme(f, categoria: categoriasFilmes[f.categoriaId]),
    ];
    final ss = [
      for (final s in series.where((s) => s.capa != null))
        vnDestaqueSerie(s, categoria: categoriasSeries[s.categoriaId]),
    ];
    final fsTodos = fs.isNotEmpty
        ? fs
        : [for (final f in filmes) vnDestaqueFilme(f, categoria: categoriasFilmes[f.categoriaId])];
    final ssTodos = ss.isNotEmpty
        ? ss
        : [for (final s in series) vnDestaqueSerie(s, categoria: categoriasSeries[s.categoriaId])];
    switch (aba) {
      case 1: // Novos
        return [...fsTodos.reversed.take(4), ...ssTodos.reversed.take(3)];
      case 2:
        return fsTodos.take(7).toList();
      case 3:
        return ssTodos.take(7).toList();
      default: // Em alta: intercala filmes e séries
        final r = <VnDestaque>[];
        for (var i = 0; r.length < 7 && (i < fsTodos.length || i < ssTodos.length); i++) {
          if (i < fsTodos.length) r.add(fsTodos[i]);
          if (r.length < 7 && i < ssTodos.length && i.isOdd) r.add(ssTodos[i]);
        }
        return r;
    }
  }
}

final dadosInicioProvider = FutureProvider.autoDispose<DadosInicio>((ref) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(versaoCatalogoProvider);
  if (lista == null) return const DadosInicio();
  final repo = ref.read(catalogoRepositoryProvider);
  final id = lista.id;
  final ocCanais = await ref.watch(categoriasOcultasProvider(TipoConteudo.aoVivo).future);
  final ocFilmes = await ref.watch(categoriasOcultasProvider(TipoConteudo.filme).future);
  final ocSeries = await ref.watch(categoriasOcultasProvider(TipoConteudo.serie).future);

  // Canais para "AO VIVO agora": favoritos, recentes e os primeiros da lista.
  final ids = <String>{...await repo.favoritos(id, 'canal'), ...await repo.canaisRecentes(id, limite: 8)};
  var canais = (await repo.canaisPorIds(id, ids.toList())).where((c) => !ocCanais.contains(c.categoriaId)).toList();
  if (canais.length < 8) {
    final mais = await repo.canais(id, limite: 8 - canais.length, excluirCategorias: ocCanais);
    canais = [...canais, ...mais.where((m) => !ids.contains(m.extId))];
  }
  canais = canais.take(8).toList();
  final agoraUtc = DateTime.now().toUtc();
  final progs = await repo.programas(
    id,
    [for (final c in canais) ?c.epgChave],
    de: agoraUtc,
    ate: agoraUtc.add(const Duration(minutes: 1)),
  );
  final agora = <String, ProgramaEpg>{
    for (final e in progs.entries)
      for (final p in e.value)
        if (p.emExibicao(agoraUtc)) e.key: p,
  };

  final filmes = await repo.filmes(id, recentes: true, limite: 20, excluirCategorias: ocFilmes);
  final series = await repo.series(id, recentes: true, limite: 20, excluirCategorias: ocSeries);
  filmes.sort((a, b) => (b.capa != null ? 1 : 0) - (a.capa != null ? 1 : 0));
  series.sort((a, b) => (b.capa != null ? 1 : 0) - (a.capa != null ? 1 : 0));

  return DadosInicio(
    filmes: filmes,
    series: series,
    continuar: await repo.continuarAssistindo(id),
    aoVivo: canais,
    agora: agora,
    favFilmes: (await repo.favoritos(id, 'filme')).toSet(),
    favSeries: (await repo.favoritos(id, 'serie')).toSet(),
    categoriasFilmes: {for (final c in await repo.categorias(id, TipoConteudo.filme)) c.extId: c.nome},
    categoriasSeries: {for (final c in await repo.categorias(id, TipoConteudo.serie)) c.extId: c.nome},
    categoriasAoVivo: [
      for (final c in (await repo.categorias(
        id,
        TipoConteudo.aoVivo,
      )).where((c) => !ocCanais.contains(c.extId)).take(8))
        (c.extId, c.nome),
    ],
  );
});

/// `V.home`.
class InicioScreen extends ConsumerStatefulWidget {
  const InicioScreen({super.key});

  @override
  ConsumerState<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends ConsumerState<InicioScreen> {
  int _aba = 0;

  Future<void> _favoritar(String tipo, String id) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, tipo, id);
    ref.invalidate(dadosInicioProvider);
  }

  Future<void> _assistir(VnDestaque d) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final id = d.id.substring(2);
    if (d.id.startsWith('f:')) {
      final f = await ref.read(catalogoRepositoryProvider).filme(lista.id, id);
      if (f != null &&
          mounted &&
          await liberarConteudo(context, ref, tipo: TipoConteudo.filme, categoriaId: f.categoriaId)) {
        if (mounted) await abrirFilme(context, ref, f);
      }
    } else if (mounted) {
      vnAbrirDestaque(context, d);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tv = ref.watch(isTvProvider);
    final sync = ref.watch(syncProvider);
    final dados = ref.watch(dadosInicioProvider);
    // Atualização automática em segundo plano: só avisa (discretamente) se falhar.
    final avisoSync = sync.erro == null
        ? null
        : AvisoInicio(
            id: 'sync',
            titulo: 'Não foi possível atualizar a lista agora.',
            texto: 'O app tenta de novo mais tarde.',
          );
    final aviso = avisoSync ?? ref.watch(avisoInicioProvider);
    final reduzir = ref.watch(settingsProvider.select((s) => s.reduzirAnimacoes));
    final d = dados.value;
    if (d == null) {
      return dados.hasError
          ? EstadoMensagem.erro(
              'Não foi possível abrir o catálogo.',
              onTentarNovamente: () => ref.invalidate(dadosInicioProvider),
            )
          : const Carregando(texto: 'Carregando…');
    }
    if (d.vazio) {
      return EstadoMensagem(
        icone: Icons.playlist_add_rounded,
        titulo: 'Nada por aqui ainda',
        mensagem: 'A lista ativa não tem itens. Atualize a lista ou adicione outra em Configurações.',
        rotuloAcao: 'Minhas listas',
        onAcao: () => context.go(Rotas.config),
      );
    }
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(dadosInicioProvider),
      child: InicioView(
        dados: d,
        tv: tv,
        aba: _aba,
        reduzirAnimacoes: reduzir,
        sincronizando: null,
        aviso: aviso,
        onAba: (i) => setState(() => _aba = i),
        onFecharAviso: aviso == null
            ? null
            : () =>
                  aviso.id == 'sync' ? ref.read(syncProvider.notifier).limparErro() : dispensarAvisoInicio(ref, aviso),
        onRenovar: () => abrirWhatsappSuporte(context, ref),
        onBuscar: () => context.go(Rotas.busca),
        onPerfil: () => context.go(Rotas.config),
        onDestaque: (x) => vnAbrirDestaque(context, x),
        onAssistir: _assistir,
        onFavoritarDestaque: (x) => _favoritar(x.id.startsWith('f:') ? 'filme' : 'serie', x.id.substring(2)),
        onContinuar: (p) => vnContinuar(context, ref, p),
        onCanal: (c) => abrirCanal(context, ref, c, fila: d.aoVivo),
        onVerTudoAoVivo: () => context.go(Rotas.aoVivo),
        onFilme: (f) => vnAbrirFilme(context, f.extId),
        onSerie: (s) => vnAbrirSerie(context, s.extId),
        onFavoritar: _favoritar,
        onCategoriaAoVivo: (id) {
          ref.read(ultimaCategoriaAoVivoProvider.notifier).state = id;
          context.go(Rotas.aoVivo);
        },
      ),
    );
  }
}

/// Parte visual do Início (sem provedores) — usada também nas capturas.
class InicioView extends StatelessWidget {
  const InicioView({
    super.key,
    required this.dados,
    this.tv = false,
    this.aba = 0,
    this.reduzirAnimacoes = false,
    this.autoplay = true,
    this.sincronizando,
    this.aviso,
    this.agoraRef,
    this.onAba,
    this.onFecharAviso,
    this.onRenovar,
    this.onBuscar,
    this.onPerfil,
    this.onDestaque,
    this.onAssistir,
    this.onFavoritarDestaque,
    this.onContinuar,
    this.onCanal,
    this.onVerTudoAoVivo,
    this.onFilme,
    this.onSerie,
    this.onFavoritar,
    this.onCategoriaAoVivo,
  });

  final DadosInicio dados;
  final bool tv;
  final int aba;
  final bool reduzirAnimacoes;
  final bool autoplay;
  final String? sincronizando;
  final AvisoInicio? aviso;
  final DateTime? agoraRef;
  final ValueChanged<int>? onAba;
  final VoidCallback? onFecharAviso;
  final VoidCallback? onRenovar;
  final VoidCallback? onBuscar;
  final VoidCallback? onPerfil;
  final ValueChanged<VnDestaque>? onDestaque;
  final ValueChanged<VnDestaque>? onAssistir;
  final ValueChanged<VnDestaque>? onFavoritarDestaque;
  final ValueChanged<ProgressoRow>? onContinuar;
  final ValueChanged<CanalRow>? onCanal;
  final VoidCallback? onVerTudoAoVivo;
  final ValueChanged<FilmeRow>? onFilme;
  final ValueChanged<SerieRow>? onSerie;
  final void Function(String tipo, String id)? onFavoritar;
  final ValueChanged<String>? onCategoriaAoVivo;

  static const abas = ['Em alta', 'Novos', 'Filmes', 'Séries', 'Ao vivo'];

  Widget? _faixaAviso() {
    final a = aviso;
    if (a == null) return null;
    return VnAviso(
      titulo: a.titulo,
      texto: a.texto,
      tv: tv,
      onFechar: onFecharAviso,
      onAcao: a.renovar ? onRenovar : null,
      rotuloAcao: a.rotuloAcao ?? 'Renovar',
    );
  }

  Widget _faixaSync() => Padding(
    padding: EdgeInsets.fromLTRB(
      tv ? VnEsp.lateralTv : VnEsp.lateralCel,
      0,
      tv ? VnEsp.lateralTv : VnEsp.lateralCel,
      10,
    ),
    child: Row(
      children: [
        const VnGiro(tamanho: 14, espessura: 2),
        const SizedBox(width: 10),
        Expanded(
          child: Text(sincronizando!, style: VnTipo.sora(12.5, cor: VnCor.mu)),
        ),
      ],
    ),
  );

  List<Widget> _fileiras() {
    final altPoster = vnAlturaPoster(tv: tv);
    final altLcard = vnAlturaLcard(tv: tv);
    final larguraPoster = tv ? VnTam.posterTv.width : VnTam.posterCel.width;
    return [
      VnFileira(
        titulo: 'Continuar assistindo',
        tv: tv,
        quantidade: dados.continuar.length,
        altura: altLcard,
        construtor: (_, i) =>
            vnCartaoContinuar(dados.continuar[i], tv: tv, onTap: () => onContinuar?.call(dados.continuar[i])),
      ),
      VnFileira(
        titulo: tv ? 'agora na sua lista' : 'agora',
        prefixo: const VnAoVivo(),
        mais: tv ? 'OK para assistir' : 'Ver tudo',
        onMais: onVerTudoAoVivo,
        tv: tv,
        quantidade: dados.aoVivo.length,
        altura: altLcard,
        construtor: (_, i) {
          final c = dados.aoVivo[i];
          return vnCartaoAoVivo(
            c,
            c.epgChave == null ? null : dados.agora[c.epgChave],
            tv: tv,
            agoraRef: agoraRef,
            onTap: () => onCanal?.call(c),
          );
        },
      ),
      VnFileira(
        titulo: 'Filmes em alta',
        tv: tv,
        quantidade: dados.filmes.length,
        altura: altPoster,
        construtor: (_, i) {
          final f = dados.filmes[i];
          return VnPosterCard(
            titulo: f.nome,
            capa: f.capa,
            rotulo: 'Filme',
            largura: larguraPoster,
            tv: tv,
            favorito: dados.favFilmes.contains(f.extId),
            onTap: () => onFilme?.call(f),
            onFavoritar: () => onFavoritar?.call('filme', f.extId),
          );
        },
      ),
      VnFileira(
        titulo: tv ? 'Séries recém-adicionadas' : 'Séries',
        tv: tv,
        quantidade: dados.series.length,
        altura: altPoster,
        construtor: (_, i) {
          final s = dados.series[i];
          return VnPosterCard(
            titulo: s.nome,
            capa: s.capa,
            rotulo: 'Série',
            largura: larguraPoster,
            tv: tv,
            favorito: dados.favSeries.contains(s.extId),
            onTap: () => onSerie?.call(s),
            onFavoritar: () => onFavoritar?.call('serie', s.extId),
          );
        },
      ),
      if (dados.categoriasAoVivo.isNotEmpty) ...[
        if (tv) ...[const SizedBox(height: 6), const VnTituloSecao(titulo: 'Explorar categorias', tv: true)],
        Padding(
          padding: EdgeInsets.only(top: 12, bottom: 20),
          child: VnChipBar(
            quebrar: true,
            lateral: tv ? VnEsp.lateralTv : VnEsp.lateralCel,
            children: [
              for (final (id, nome) in dados.categoriasAoVivo)
                VnChip(
                  texto: limparNomeCategoria(nome),
                  icone: Icons.live_tv_rounded,
                  onTap: () => onCategoriaAoVivo?.call(id),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final aviso = _faixaAviso();
    if (tv) {
      final feats = dados.destaques(0).take(5).toList();
      return ListView(
        padding: const EdgeInsets.only(bottom: 30),
        children: [
          if (feats.isNotEmpty)
            _HeroTv(
              itens: feats,
              autoplay: autoplay,
              favoritos: {...dados.favFilmes.map((e) => 'f:$e'), ...dados.favSeries.map((e) => 's:$e')},
              onAssistir: onAssistir,
              onDetalhes: onDestaque,
              onFavoritar: onFavoritarDestaque,
            )
          else
            const VnHeader(tv: true),
          ?aviso,
          if (sincronizando != null) _faixaSync(),
          ..._fileiras(),
        ],
      );
    }
    final destaques = dados.destaques(aba);
    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        VnHeader(onBuscar: onBuscar, onPerfil: onPerfil),
        ?aviso,
        if (sincronizando != null) _faixaSync(),
        VnAbasTexto(abas: abas, selecionada: aba, onSelecionar: (i) => onAba?.call(i)),
        if (aba == 4)
          SizedBox(
            height: vnAlturaLcard() + 22,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(VnEsp.lateralCel, 10, VnEsp.lateralCel, 12),
              itemCount: dados.aoVivo.length,
              separatorBuilder: (_, _) => const SizedBox(width: VnEsp.gapFileiraCel),
              itemBuilder: (_, i) {
                final c = dados.aoVivo[i];
                return vnCartaoAoVivo(
                  c,
                  c.epgChave == null ? null : dados.agora[c.epgChave],
                  agoraRef: agoraRef,
                  onTap: () => onCanal?.call(c),
                );
              },
            ),
          )
        else if (destaques.isNotEmpty)
          VnCoverflow(
            key: ValueKey('cf-$aba'),
            itens: destaques,
            reduzirAnimacoes: reduzirAnimacoes,
            autoplay: autoplay,
            onAbrir: (x) => onDestaque?.call(x),
          ),
        const SizedBox(height: 12),
        ..._fileiras(),
      ],
    );
  }
}

/// `.hero` da TV: capa de fundo, título grande, meta, sinopse, botões e pontinhos.
class _HeroTv extends StatefulWidget {
  const _HeroTv({
    required this.itens,
    required this.favoritos,
    this.autoplay = true,
    this.onAssistir,
    this.onDetalhes,
    this.onFavoritar,
  });

  final List<VnDestaque> itens;
  final Set<String> favoritos;
  final bool autoplay;
  final ValueChanged<VnDestaque>? onAssistir;
  final ValueChanged<VnDestaque>? onDetalhes;
  final ValueChanged<VnDestaque>? onFavoritar;

  @override
  State<_HeroTv> createState() => _HeroTvState();
}

class _HeroTvState extends State<_HeroTv> {
  int _i = 0;
  Timer? _t;
  Timer? _troca;
  bool _focoDentro = false;
  bool _visivel = true;

  @override
  void initState() {
    super.initState();
    if (widget.autoplay) {
      // `setInterval(…,6000)`: some (opacity .5s), troca aos 450 ms e volta. Não troca com o texto focado.
      _t = Timer.periodic(VnAnim.destaqueTv, (_) {
        if (!mounted || _focoDentro || widget.itens.length < 2) return;
        setState(() => _visivel = false);
        _troca = Timer(VnAnim.destaqueTroca, () {
          if (mounted) {
            setState(() {
              _i = (_i + 1) % widget.itens.length;
              _visivel = true;
            });
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _troca?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    final h = widget.itens[_i % widget.itens.length];
    final fav = widget.favoritos.contains(h.id);
    return SizedBox(
      height: 430,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // `#herobd`: capa com Ken Burns + brilho e o fade da troca.
          AnimatedOpacity(
            opacity: _visivel ? 1 : 0,
            duration: VnAnim.destaqueFade,
            curve: Curves.ease,
            child: VnVideoFalso(
              child: VnImagem(
                key: ValueKey(h.id),
                url: h.capa,
                nome: h.titulo,
                tituloNoFallback: false,
                larguraCache: 1280,
              ),
            ),
          ),
          // .hero .bd .art::after
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [VnCor.app, Color(0x8C08070F), Color(0x0008070F)],
                stops: [.18, .5, .75],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [VnCor.app, Color(0x0008070F)],
                stops: [.02, .4],
              ),
            ),
          ),
          const Positioned(top: 0, left: 0, right: 0, child: VnHeader(tv: true)),
          Positioned(
            left: VnEsp.lateralTv,
            top: 96,
            width: 560,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (f) => setState(() => _focoDentro = f),
              child: AnimatedOpacity(
                opacity: _visivel ? 1 : 0,
                duration: VnAnim.destaqueFade,
                curve: Curves.ease,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${h.rotulo ?? 'Filme'} · Destaque da sua lista'.toUpperCase(), style: VnTipo.eyebrow(acc)),
                    const SizedBox(height: 12),
                    Text(h.titulo.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: VnTipo.heroTv()),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (h.ano != null) Text('${h.ano}', style: VnTipo.meta()),
                        if (h.genero != null) VnTag(h.genero!),
                        if (h.duracao != null) Text(h.duracao!, style: VnTipo.meta()),
                        if (h.nota != null && h.nota! > 0) VnNota(h.nota!),
                      ],
                    ),
                    const SizedBox(height: 20),
                    FocusTraversalGroup(
                      child: Row(
                        children: [
                          VnBotao(
                            texto: 'Assistir',
                            icone: Icons.play_arrow_rounded,
                            primario: true,
                            autofocus: true,
                            onTap: () => widget.onAssistir?.call(h),
                          ),
                          const SizedBox(width: 12),
                          VnBotao(
                            texto: 'Minha lista',
                            icone: fav ? Icons.favorite_rounded : Icons.add_rounded,
                            onTap: () => widget.onFavoritar?.call(h),
                          ),
                          const SizedBox(width: 12),
                          VnBotao(
                            texto: 'Detalhes',
                            icone: Icons.info_outline_rounded,
                            onTap: () => widget.onDetalhes?.call(h),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: VnEsp.lateralTv,
            bottom: 30,
            child: Row(
              children: [
                for (var k = 0; k < widget.itens.length; k++)
                  AnimatedContainer(
                    duration: VnAnim.pontos,
                    curve: Curves.ease,
                    margin: const EdgeInsets.only(left: 7),
                    width: k == _i ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: k == _i ? acc : const Color(0x44FFFFFF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
