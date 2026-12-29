import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../busca/escopo_busca.dart';
import '../../core/device/device_profile.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/preferences.dart';
import '../../router/rotas.dart';
import '../conteudo/providers.dart';
import '../conteudo/vn_dados.dart';
import '../listas/listas_controller.dart';

const catTodosVod = '__todos';
const catFavoritosVod = '__favoritos';

/// Item genérico da grade (filme ou série).
class ItemVod {
  const ItemVod(this.id, this.nome, this.capa, this.nota, this.ano, this.categoriaId);
  final String id;
  final String nome;
  final String? capa;
  final double? nota;
  final int? ano;
  final String categoriaId;
}

final _ultimaCategoriaVodProvider = StateProvider.family<String?, TipoConteudo>((ref, t) => null);

final _categoriasVodProvider = FutureProvider.autoDispose.family<List<(String, String)>, TipoConteudo>((ref, tipo) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(versaoCatalogoProvider);
  if (lista == null) return [];
  final cats = await ref.read(catalogoRepositoryProvider).categorias(lista.id, tipo);
  return [
    (catTodosVod, 'Todos'),
    (catFavoritosVod, 'Favoritos'),
    for (final c in cats) (c.extId, c.nome),
  ];
});

/// `vodPage()` — Filmes ou Séries.
class VodScreen extends ConsumerStatefulWidget {
  const VodScreen({super.key, required this.tipo});
  final TipoConteudo tipo;

  @override
  ConsumerState<VodScreen> createState() => _VodScreenState();
}

class _VodScreenState extends ConsumerState<VodScreen> {
  static const _pagina = 60;
  final _itens = <ItemVod>[];
  List<VnDestaque> _destaques = const [];
  Set<String> _favoritos = {};
  bool _carregando = false;
  bool _fim = false;
  String? _categoria;
  String _ordem = '';
  int _versao = -1;

  bool get _ehFilme => widget.tipo == TipoConteudo.filme;

  Future<void> _carregar({bool reiniciar = false}) async {
    final lista = ref.read(listaAtivaProvider);
    final cat = _categoria;
    if (lista == null || cat == null) return;
    if (_carregando || (_fim && !reiniciar)) return;
    if (reiniciar) {
      _itens.clear();
      _fim = false;
    }
    setState(() => _carregando = true);
    final repo = ref.read(catalogoRepositoryProvider);
    final ocultas = await ref.read(categoriasOcultasProvider(widget.tipo).future);
    final categoriaId = (cat == catTodosVod || cat == catFavoritosVod) ? null : cat;
    final tipoFav = _ehFilme ? 'filme' : 'serie';
    _favoritos = (await repo.favoritos(lista.id, tipoFav)).toSet();
    final novos = <ItemVod>[];
    if (cat == catFavoritosVod) {
      if (_ehFilme) {
        for (final f in await repo.filmesPorIds(lista.id, _favoritos.toList())) {
          novos.add(ItemVod(f.extId, f.nome, f.capa, f.nota, f.ano, f.categoriaId));
        }
      } else {
        for (final s in await repo.seriesPorIds(lista.id, _favoritos.toList())) {
          novos.add(ItemVod(s.extId, s.nome, s.capa, s.nota, s.ano, s.categoriaId));
        }
      }
      novos.removeWhere((e) => ocultas.contains(e.categoriaId));
      _fim = true;
    } else if (_ehFilme) {
      final r = await repo.filmes(lista.id,
          categoriaId: categoriaId,
          excluirCategorias: categoriaId == null ? ocultas : const {},
          limite: _pagina,
          deslocamento: _itens.length,
          recentes: _ordem.isEmpty,
          ordenar: _ordem);
      novos.addAll(r.map((f) => ItemVod(f.extId, f.nome, f.capa, f.nota, f.ano, f.categoriaId)));
      if (r.length < _pagina) _fim = true;
    } else {
      final r = await repo.series(lista.id,
          categoriaId: categoriaId,
          excluirCategorias: categoriaId == null ? ocultas : const {},
          limite: _pagina,
          deslocamento: _itens.length,
          recentes: _ordem.isEmpty,
          ordenar: _ordem);
      novos.addAll(r.map((s) => ItemVod(s.extId, s.nome, s.capa, s.nota, s.ano, s.categoriaId)));
      if (r.length < _pagina) _fim = true;
    }
    if (reiniciar && cat == catTodosVod) {
      final cats = {for (final (id, nome) in ref.read(_categoriasVodProvider(widget.tipo)).value ?? <(String, String)>[]) id: nome};
      _destaques = [
        for (final i in novos.where((i) => i.capa != null).take(7))
          VnDestaque(
            id: '${_ehFilme ? 'f' : 's'}:${i.id}',
            titulo: i.nome,
            capa: i.capa,
            rotulo: _ehFilme ? 'Filme' : 'Série',
            ano: i.ano,
            genero: cats[i.categoriaId] == null ? null : limparNomeCategoria(cats[i.categoriaId]!),
            nota: i.nota,
          ),
      ];
    }
    if (!mounted || cat != _categoria) return;
    setState(() {
      _itens.addAll(novos);
      _carregando = false;
    });
  }

  Future<void> _selecionar(String id) async {
    if (id == _categoria) return;
    if (id != catTodosVod && id != catFavoritosVod) {
      final bloqueadas = await ref.read(categoriasBloqueadasProvider(widget.tipo).future);
      if (bloqueadas.contains(id) && mounted && !await pedirPin(context, ref)) return;
    }
    ref.read(_ultimaCategoriaVodProvider(widget.tipo).notifier).state = id;
    setState(() {
      _categoria = id;
      _carregando = false;
    });
    _carregar(reiniciar: true);
  }

  Future<void> _favoritar(ItemVod item) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final fav = await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, _ehFilme ? 'filme' : 'serie', item.id);
    setState(() => fav ? _favoritos.add(item.id) : _favoritos.remove(item.id));
    if (_categoria == catFavoritosVod) _carregar(reiniciar: true);
  }

  @override
  Widget build(BuildContext context) {
    final tv = ref.watch(isTvProvider);
    final cats = ref.watch(_categoriasVodProvider(widget.tipo));
    final versao = ref.watch(versaoCatalogoProvider);
    final reduzir = ref.watch(settingsProvider.select((s) => s.reduzirAnimacoes));
    final titulo = _ehFilme ? 'Filmes' : 'Séries';
    final lista = cats.value;
    if (lista == null) return const Carregando();
    if (lista.length <= 2) {
      return EstadoMensagem(
        icone: _ehFilme ? Icons.movie_outlined : Icons.video_library_outlined,
        titulo: _ehFilme ? 'Sem filmes' : 'Sem séries',
        mensagem: 'A lista ativa não tem ${titulo.toLowerCase()}.',
      );
    }
    if (_categoria == null || versao != _versao) {
      _versao = versao;
      _categoria ??= ref.read(_ultimaCategoriaVodProvider(widget.tipo)) ?? catTodosVod;
      WidgetsBinding.instance.addPostFrameCallback((_) => _carregar(reiniciar: true));
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical && n.metrics.pixels > n.metrics.maxScrollExtent - 700) _carregar();
        return false;
      },
      child: VodView(
        titulo: titulo,
        filme: _ehFilme,
        tv: tv,
        categorias: lista,
        categoria: _categoria!,
        itens: _itens,
        favoritos: _favoritos,
        destaques: _categoria == catTodosVod ? _destaques : const [],
        carregando: _carregando,
        temMais: !_fim,
        ordem: _ordem,
        reduzirAnimacoes: reduzir,
        onCategoria: _selecionar,
        onOrdem: (o) {
          setState(() => _ordem = o);
          _carregar(reiniciar: true);
        },
        onAbrir: (i) => _ehFilme ? vnAbrirFilme(context, i.id) : vnAbrirSerie(context, i.id),
        onDestaque: (d) => vnAbrirDestaque(context, d),
        onFavoritar: _favoritar,
        onBuscar: () => abrirBuscaDaAba(context, _ehFilme ? EscopoBusca.filmes : EscopoBusca.series, tv: tv),
        onPerfil: () => context.go(Rotas.config),
      ),
    );
  }
}

/// Parte visual de Filmes/Séries (sem provedores) — usada também nas capturas.
class VodView extends StatelessWidget {
  const VodView({
    super.key,
    required this.titulo,
    required this.filme,
    required this.categorias,
    required this.categoria,
    required this.itens,
    this.favoritos = const {},
    this.destaques = const [],
    this.tv = false,
    this.carregando = false,
    this.temMais = false,
    this.ordem = '',
    this.reduzirAnimacoes = false,
    this.autoplay = true,
    this.onCategoria,
    this.onOrdem,
    this.onAbrir,
    this.onDestaque,
    this.onFavoritar,
    this.onBuscar,
    this.onPerfil,
  });

  final String titulo;
  final bool filme;
  final List<(String, String)> categorias;
  final String categoria;
  final List<ItemVod> itens;
  final Set<String> favoritos;
  final List<VnDestaque> destaques;
  final bool tv;
  final bool carregando;
  final bool temMais;
  final String ordem;
  final bool reduzirAnimacoes;
  final bool autoplay;
  final ValueChanged<String>? onCategoria;
  final ValueChanged<String>? onOrdem;
  final ValueChanged<ItemVod>? onAbrir;
  final ValueChanged<VnDestaque>? onDestaque;
  final ValueChanged<ItemVod>? onFavoritar;
  final VoidCallback? onBuscar;
  final VoidCallback? onPerfil;

  static const _ordens = [('', 'Recentes'), ('az', 'A–Z'), ('nota', 'Nota')];

  @override
  Widget build(BuildContext context) {
    final lateral = tv ? VnEsp.lateralTv : VnEsp.lateralCel;
    final chips = [
      for (final (id, nome) in categorias)
        VnChip(texto: limparNomeCategoria(nome), ativo: id == categoria, onTap: () => onCategoria?.call(id)),
    ];
    Widget cartao(ItemVod i) => VnPosterCard(
      titulo: i.nome,
      capa: i.capa,
      rotulo: filme ? 'Filme' : 'Série',
      tv: tv,
      largura: tv ? VnTam.posterTv.width : null,
      favorito: favoritos.contains(i.id),
      onTap: () => onAbrir?.call(i),
      onFavoritar: () => onFavoritar?.call(i),
    );
    return CustomScrollView(
      key: PageStorageKey('vod-$titulo'),
      slivers: [
        SliverToBoxAdapter(child: VnHeader(titulo: titulo, tv: tv, onBuscar: onBuscar, onPerfil: onPerfil)),
        if (destaques.isNotEmpty)
          SliverToBoxAdapter(
            child: VnCoverflow(
              itens: destaques,
              tv: tv,
              reduzirAnimacoes: reduzirAnimacoes,
              autoplay: autoplay,
              onAbrir: (d) => onDestaque?.call(d),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: destaques.isNotEmpty ? 14 : 0, bottom: 6),
            child: tv
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: VnEsp.lateralTv),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Wrap(spacing: VnEsp.gapChip, runSpacing: 10, children: chips)),
                        const SizedBox(width: 16),
                        _MinSeg(opcoes: _ordens, selecionada: ordem, onSelecionar: (o) => onOrdem?.call(o)),
                      ],
                    ),
                  )
                : VnChipBar(lateral: lateral, children: chips),
          ),
        ),
        if (itens.isEmpty && !carregando)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Text(
                categoria == catFavoritosVod ? 'Nada por aqui. Toque no ♥ de uma capa.' : 'Nada nesta categoria.',
                textAlign: TextAlign.center,
                style: VnTipo.sora(14, cor: VnCor.mu),
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(lateral, tv ? 12 : 10, lateral, tv ? 40 : 30),
            sliver: SliverLayoutBuilder(
              builder: (context, c) {
                // Celular: 3 colunas (`.grid{grid-template-columns:repeat(3,1fr)}`); TV: 150 px.
                final largura = tv ? VnTam.posterTv.width + 18 : (c.crossAxisExtent - 20) / 3;
                final altura = tv ? vnAlturaPoster(tv: true) + 4 : largura * 1.5 + 26;
                return SliverGrid(
                  gridDelegate: tv
                      ? SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: largura,
                          mainAxisSpacing: 22,
                          crossAxisSpacing: 18,
                          childAspectRatio: largura / altura,
                        )
                      : SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 10,
                          childAspectRatio: largura / altura,
                        ),
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => i >= itens.length
                        ? const Center(child: VnGiro(tamanho: 20, espessura: 2))
                        : Align(alignment: Alignment.topLeft, child: cartao(itens[i])),
                    childCount: itens.length + (temMais ? 1 : 0),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// `.minseg` — Recentes / A–Z / Nota.
class _MinSeg extends StatelessWidget {
  const _MinSeg({required this.opcoes, required this.selecionada, required this.onSelecionar});
  final List<(String, String)> opcoes;
  final String selecionada;
  final ValueChanged<String> onSelecionar;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: const Color(0x0FFFFFFF), borderRadius: BorderRadius.circular(11)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (id, rotulo) in opcoes)
          VnFoco(
            raio: 9,
            onTap: () => onSelecionar(id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: id == selecionada ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(rotulo,
                  style: VnTipo.sora(12, peso: id == selecionada ? 600 : 400, cor: id == selecionada ? VnCor.chipOnTx : VnCor.catTx)),
            ),
          ),
      ],
    ),
  );
}
