import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../router/rotas.dart';
import '../conteudo/providers.dart';
import '../conteudo/widgets.dart';
import '../listas/listas_controller.dart';

const _catTodos = '__todos';
const _catFavoritos = '__favoritos';

/// Item genérico da grade (filme ou série).
class _ItemGrade {
  const _ItemGrade(this.id, this.nome, this.capa, this.nota, this.ano, this.categoriaId);
  final String id;
  final String nome;
  final String? capa;
  final double? nota;
  final int? ano;
  final String categoriaId;
}

final _ultimaCategoriaVodProvider = StateProvider.family<String?, TipoConteudo>((ref, t) => null);

final _categoriasVodProvider =
    FutureProvider.autoDispose.family<List<(String, String)>, TipoConteudo>((ref, tipo) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(versaoCatalogoProvider);
  if (lista == null) return [];
  final cats = await ref.read(catalogoRepositoryProvider).categorias(lista.id, tipo);
  return [
    (_catTodos, 'Todos'),
    (_catFavoritos, '★ Favoritos'),
    for (final c in cats) (c.extId, c.nome),
  ];
});

/// Tela de Filmes ou Séries.
class VodScreen extends ConsumerStatefulWidget {
  const VodScreen({super.key, required this.tipo});
  final TipoConteudo tipo;

  @override
  ConsumerState<VodScreen> createState() => _VodScreenState();
}

class _VodScreenState extends ConsumerState<VodScreen> {
  static const _pagina = 60;
  final _itens = <_ItemGrade>[];
  bool _carregando = false;
  bool _fim = false;
  String? _categoria;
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
    final categoriaId = (cat == _catTodos || cat == _catFavoritos) ? null : cat;
    final novos = <_ItemGrade>[];
    if (cat == _catFavoritos) {
      final ids = await repo.favoritos(lista.id, _ehFilme ? 'filme' : 'serie');
      if (_ehFilme) {
        for (final f in await repo.filmesPorIds(lista.id, ids)) {
          novos.add(_ItemGrade(f.extId, f.nome, f.capa, f.nota, f.ano, f.categoriaId));
        }
      } else {
        for (final s in await repo.seriesPorIds(lista.id, ids)) {
          novos.add(_ItemGrade(s.extId, s.nome, s.capa, s.nota, s.ano, s.categoriaId));
        }
      }
      novos.removeWhere((e) => ocultas.contains(e.categoriaId));
      _fim = true;
    } else if (_ehFilme) {
      final r = await repo.filmes(lista.id,
          categoriaId: categoriaId,
          excluirCategorias: categoriaId == null ? ocultas : const {},
          limite: _pagina,
          deslocamento: _itens.length);
      novos.addAll(r.map((f) => _ItemGrade(f.extId, f.nome, f.capa, f.nota, f.ano, f.categoriaId)));
      if (r.length < _pagina) _fim = true;
    } else {
      final r = await repo.series(lista.id,
          categoriaId: categoriaId,
          excluirCategorias: categoriaId == null ? ocultas : const {},
          limite: _pagina,
          deslocamento: _itens.length);
      novos.addAll(r.map((s) => _ItemGrade(s.extId, s.nome, s.capa, s.nota, s.ano, s.categoriaId)));
      if (r.length < _pagina) _fim = true;
    }
    if (!mounted || cat != _categoria) return;
    setState(() {
      _itens.addAll(novos);
      _carregando = false;
    });
  }

  Future<void> _selecionar(String id) async {
    if (id == _categoria) return;
    if (id != _catTodos && id != _catFavoritos) {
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

  void _abrir(_ItemGrade item) {
    final rota = _ehFilme ? Rotas.filme : Rotas.serie;
    context.push('$rota/${Uri.encodeComponent(item.id)}');
  }

  Future<void> _favoritar(_ItemGrade item) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final fav = await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, _ehFilme ? 'filme' : 'serie', item.id);
    if (mounted) mostrarMensagem(context, fav ? 'Adicionado aos favoritos' : 'Removido dos favoritos');
    if (_categoria == _catFavoritos) _carregar(reiniciar: true);
  }

  @override
  Widget build(BuildContext context) {
    final isTv = ref.watch(isTvProvider);
    final cats = ref.watch(_categoriasVodProvider(widget.tipo));
    final versao = ref.watch(versaoCatalogoProvider);
    final bloqueadas = ref.watch(categoriasBloqueadasProvider(widget.tipo)).value ?? {};
    final titulo = _ehFilme ? 'Filmes' : 'Séries';

    return Scaffold(
      appBar: isTv ? null : AppBar(title: Text(titulo)),
      body: cats.when(
        loading: () => const Carregando(),
        error: (_, _) => EstadoMensagem.erro('Não foi possível abrir as categorias.',
            onTentarNovamente: () => ref.invalidate(_categoriasVodProvider(widget.tipo))),
        data: (lista) {
          if (lista.length <= 2) {
            return EstadoMensagem(
              icone: _ehFilme ? Icons.movie_outlined : Icons.video_library_outlined,
              titulo: _ehFilme ? 'Sem filmes' : 'Sem séries',
              mensagem: 'A lista ativa não tem ${titulo.toLowerCase()}.',
            );
          }
          if (_categoria == null || versao != _versao) {
            _versao = versao;
            _categoria ??= ref.read(_ultimaCategoriaVodProvider(widget.tipo)) ?? _catTodos;
            WidgetsBinding.instance.addPostFrameCallback((_) => _carregar(reiniciar: true));
          }
          final seletor = SeletorCategorias(
            itens: lista,
            selecionada: _categoria,
            bloqueadas: bloqueadas,
            onSelecionar: _selecionar,
          );
          final grade = _grade(isTv);
          if (!isTv) return Column(children: [seletor, Expanded(child: grade)]);
          return Row(
            children: [
              SizedBox(width: 250, child: seletor),
              Container(width: 1, color: AppColors.line),
              Expanded(child: grade),
            ],
          );
        },
      ),
    );
  }

  Widget _grade(bool isTv) {
    if (_itens.isEmpty && _carregando) return const Carregando();
    if (_itens.isEmpty) {
      return EstadoMensagem(
        icone: _categoria == _catFavoritos ? Icons.star_border_rounded : Icons.inbox_outlined,
        titulo: _categoria == _catFavoritos ? 'Nenhum favorito ainda' : 'Nada nesta categoria',
        mensagem: _categoria == _catFavoritos
            ? (isTv ? 'Aperte Menu (ou segure OK) numa capa para favoritar.' : 'Toque e segure numa capa para favoritar.')
            : null,
      );
    }
    final larguraItem = isTv ? 150.0 : 112.0;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) _carregar();
        return false;
      },
      child: FocusTraversalGroup(
        child: GridView.builder(
          key: PageStorageKey('grade-${widget.tipo.name}-$_categoria'),
          padding: EdgeInsets.all(isTv ? 28 : 14),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: larguraItem + 16,
            mainAxisSpacing: 18,
            crossAxisSpacing: 16,
            childAspectRatio: larguraItem / (larguraItem * 1.5 + 58),
          ),
          itemCount: _itens.length + (_fim ? 0 : 1),
          itemBuilder: (ctx, i) {
            if (i >= _itens.length) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _carregar());
              return const Center(child: CircularProgressIndicator(strokeWidth: 2));
            }
            final it = _itens[i];
            return CartaoCapa(
              titulo: it.nome,
              capa: it.capa,
              nota: it.nota,
              ano: it.ano,
              largura: larguraItem,
              onTap: () => _abrir(it),
              onLongPress: () => _favoritar(it),
            );
          },
        ),
      ),
    );
  }
}
