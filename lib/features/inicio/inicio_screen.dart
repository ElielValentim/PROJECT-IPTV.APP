import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../router/rotas.dart';
import '../conteudo/providers.dart';
import '../conteudo/widgets.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';

class DadosInicio {
  const DadosInicio({
    this.destaque,
    this.continuar = const [],
    this.canaisFavoritos = const [],
    this.filmesFavoritos = const [],
    this.seriesFavoritas = const [],
    this.recentes = const [],
    this.filmesNovos = const [],
    this.seriesNovas = const [],
    this.porCategoria = const [],
  });

  final Object? destaque;
  final List<ProgressoRow> continuar;
  final List<CanalRow> canaisFavoritos;
  final List<FilmeRow> filmesFavoritos;
  final List<SerieRow> seriesFavoritas;
  final List<CanalRow> recentes;
  final List<FilmeRow> filmesNovos;
  final List<SerieRow> seriesNovas;

  /// (nome da categoria, filmes)
  final List<(String, List<FilmeRow>)> porCategoria;

  bool get vazio =>
      destaque == null &&
      continuar.isEmpty &&
      canaisFavoritos.isEmpty &&
      recentes.isEmpty &&
      filmesNovos.isEmpty &&
      seriesNovas.isEmpty &&
      porCategoria.isEmpty;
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

  final canaisFav = (await repo.canaisPorIds(id, await repo.favoritos(id, 'canal')))
      .where((c) => !ocCanais.contains(c.categoriaId))
      .toList();
  final filmesFav = (await repo.filmesPorIds(id, await repo.favoritos(id, 'filme')))
      .where((f) => !ocFilmes.contains(f.categoriaId))
      .toList();
  final seriesFav = (await repo.seriesPorIds(id, await repo.favoritos(id, 'serie')))
      .where((s) => !ocSeries.contains(s.categoriaId))
      .toList();
  final recentes = (await repo.canaisPorIds(id, await repo.canaisRecentes(id)))
      .where((c) => !ocCanais.contains(c.categoriaId))
      .toList();

  final cats = (await repo.categorias(id, TipoConteudo.filme))
      .where((c) => !ocFilmes.contains(c.extId))
      .take(8)
      .toList();
  final porCategoria = <(String, List<FilmeRow>)>[];
  for (final c in cats) {
    final f = await repo.filmes(id, categoriaId: c.extId, limite: 20);
    if (f.isNotEmpty) porCategoria.add((c.nome, f));
  }

  return DadosInicio(
    destaque: await repo.destaqueAleatorio(id, excluirFilmes: ocFilmes, excluirSeries: ocSeries),
    continuar: await repo.continuarAssistindo(id),
    canaisFavoritos: canaisFav,
    filmesFavoritos: filmesFav,
    seriesFavoritas: seriesFav,
    recentes: recentes,
    filmesNovos: await repo.filmes(id, recentes: true, limite: 20, excluirCategorias: ocFilmes),
    seriesNovas: await repo.series(id, recentes: true, limite: 20, excluirCategorias: ocSeries),
    porCategoria: porCategoria,
  );
});

class InicioScreen extends ConsumerWidget {
  const InicioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(dadosInicioProvider);
    final isTv = ref.watch(isTvProvider);
    final sync = ref.watch(syncProvider);

    return Scaffold(
      body: dados.when(
        loading: () => const Carregando(texto: 'Carregando…'),
        error: (e, _) => EstadoMensagem.erro(
          'Não foi possível abrir o catálogo.',
          onTentarNovamente: () => ref.invalidate(dadosInicioProvider),
        ),
        data: (d) {
          if (d.vazio) {
            return EstadoMensagem(
              icone: Icons.playlist_add_rounded,
              titulo: 'Nada por aqui ainda',
              mensagem: 'A lista ativa não tem itens. Atualize a lista ou adicione outra em Configurações.',
              rotuloAcao: 'Minhas listas',
              onAcao: () => context.go(Rotas.config),
            );
          }
          final larguraCapa = isTv ? 150.0 : 120.0;
          final alturaCapa = larguraCapa * 1.5 + 60;
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(dadosInicioProvider),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: [
                if (!isTv) const _BarraTopoCelular(),
                if (sync.rodando && sync.listaId != null)
                  _FaixaAtualizando(texto: sync.progresso?.texto ?? 'Atualizando a lista…'),
                if (d.destaque != null) _Destaque(item: d.destaque!),
                Fileira(
                  titulo: 'Continuar assistindo',
                  quantidade: d.continuar.length,
                  alturaItem: alturaCapa,
                  construtor: (_, i) {
                    final p = d.continuar[i];
                    return CartaoCapa(
                      titulo: p.titulo,
                      capa: p.capa,
                      largura: larguraCapa,
                      progresso: p.duracaoMs == 0 ? null : p.posicaoMs / p.duracaoMs,
                      autofocus: i == 0 && d.destaque == null,
                      onTap: () => _abrirProgresso(context, ref, p),
                    );
                  },
                ),
                Fileira(
                  titulo: 'Canais favoritos',
                  quantidade: d.canaisFavoritos.length,
                  alturaItem: 170,
                  construtor: (_, i) => _canal(context, ref, d.canaisFavoritos[i], d.canaisFavoritos),
                ),
                Fileira(
                  titulo: 'Canais recentes',
                  quantidade: d.recentes.length,
                  alturaItem: 170,
                  construtor: (_, i) => _canal(context, ref, d.recentes[i], null),
                ),
                Fileira(
                  titulo: 'Filmes favoritos',
                  quantidade: d.filmesFavoritos.length,
                  alturaItem: alturaCapa,
                  construtor: (_, i) => _filme(context, d.filmesFavoritos[i], larguraCapa),
                ),
                Fileira(
                  titulo: 'Séries favoritas',
                  quantidade: d.seriesFavoritas.length,
                  alturaItem: alturaCapa,
                  construtor: (_, i) => _serie(context, d.seriesFavoritas[i], larguraCapa),
                ),
                Fileira(
                  titulo: 'Filmes adicionados recentemente',
                  quantidade: d.filmesNovos.length,
                  alturaItem: alturaCapa,
                  construtor: (_, i) => _filme(context, d.filmesNovos[i], larguraCapa),
                ),
                Fileira(
                  titulo: 'Séries adicionadas recentemente',
                  quantidade: d.seriesNovas.length,
                  alturaItem: alturaCapa,
                  construtor: (_, i) => _serie(context, d.seriesNovas[i], larguraCapa),
                ),
                for (final (nome, filmes) in d.porCategoria)
                  Fileira(
                    titulo: nome,
                    quantidade: filmes.length,
                    alturaItem: alturaCapa,
                    construtor: (_, i) => _filme(context, filmes[i], larguraCapa),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _canal(BuildContext context, WidgetRef ref, CanalRow c, List<CanalRow>? fila) => CartaoCanal(
    nome: c.nome,
    logo: c.logo,
    numero: c.numero,
    largura: 170,
    onTap: () => abrirCanal(context, ref, c, fila: fila),
  );

  Widget _filme(BuildContext context, FilmeRow f, double largura) => CartaoCapa(
    titulo: f.nome,
    capa: f.capa,
    nota: f.nota,
    largura: largura,
    onTap: () => context.push('${Rotas.filme}/${Uri.encodeComponent(f.extId)}'),
  );

  Widget _serie(BuildContext context, SerieRow s, double largura) => CartaoCapa(
    titulo: s.nome,
    capa: s.capa,
    nota: s.nota,
    largura: largura,
    onTap: () => context.push('${Rotas.serie}/${Uri.encodeComponent(s.extId)}'),
  );

  Future<void> _abrirProgresso(BuildContext context, WidgetRef ref, ProgressoRow p) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final id = p.chave.substring(p.chave.indexOf(':') + 1);
    if (p.tipo == 'filme') {
      context.push('${Rotas.filme}/${Uri.encodeComponent(id)}');
    } else {
      Map<String, dynamic> extra = {};
      try {
        extra = jsonDecode(p.extra ?? '{}') as Map<String, dynamic>;
      } catch (_) {}
      final serieId = extra['serieId']?.toString();
      if (serieId != null) {
        context.push('${Rotas.serie}/${Uri.encodeComponent(serieId)}');
      }
    }
  }
}

class _BarraTopoCelular extends StatelessWidget {
  const _BarraTopoCelular();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
    child: Row(
      children: [
        const LogoVnexus(altura: 38),
        const Spacer(),
        IconButton(
          tooltip: 'Buscar',
          onPressed: () => context.go(Rotas.busca),
          icon: const Icon(Icons.search_rounded),
        ),
      ],
    ),
  );
}

class _FaixaAtualizando extends StatelessWidget {
  const _FaixaAtualizando({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 12),
        Expanded(child: Text(texto, style: AppText.sora(13, cor: AppColors.mu))),
      ],
    ),
  );
}

/// Banner de destaque no topo (filme ou série aleatório com capa).
class _Destaque extends ConsumerWidget {
  const _Destaque({required this.item});
  final Object item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isTvProvider);
    final ehFilme = item is FilmeRow;
    final nome = ehFilme ? (item as FilmeRow).nome : (item as SerieRow).nome;
    final capa = ehFilme ? (item as FilmeRow).capa : (item as SerieRow).capa;
    final nota = ehFilme ? (item as FilmeRow).nota : (item as SerieRow).nota;
    final ano = ehFilme ? (item as FilmeRow).ano : (item as SerieRow).ano;
    final sinopse = ehFilme ? null : (item as SerieRow).sinopse;
    final rota = ehFilme
        ? '${Rotas.filme}/${Uri.encodeComponent((item as FilmeRow).extId)}'
        : '${Rotas.serie}/${Uri.encodeComponent((item as SerieRow).extId)}';
    final altura = isTv ? 330.0 : 260.0;

    return Container(
      height: altura,
      margin: EdgeInsets.fromLTRB(isTv ? 36 : 16, 16, isTv ? 36 : 16, 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(22)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImagemRede(url: capa, nome: nome, larguraCache: 900),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xF205040A), Color(0xB305040A), Color(0x0005040A)],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(isTv ? 32 : 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FaixaGradiente(),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Text(
                    nome,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.unbounded(isTv ? 32 : 24, peso: 700, cor: Colors.white),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(ehFilme ? 'Filme' : 'Série', style: AppText.sora(13, peso: 600, cor: AppColors.mu)),
                    if (ano != null) Text('  •  $ano', style: AppText.sora(13, cor: AppColors.mu)),
                    if (nota != null && nota > 0) ...[
                      const SizedBox(width: 10),
                      const Icon(Icons.star_rounded, size: 16, color: AppColors.ambar),
                      Text(' ${nota.toStringAsFixed(1)}', style: AppText.sora(13, cor: AppColors.mu)),
                    ],
                  ],
                ),
                if (sinopse != null && isTv) ...[
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Text(sinopse, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: AppText.sora(13, cor: AppColors.tx, altura: 1.4)),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  autofocus: true,
                  onPressed: () => context.push(rota),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Ver agora'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
