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
import '../../data/local/listas_store.dart';
import '../conteudo/providers.dart';
import '../filmes/filme_detalhe_screen.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';
import '../player/logica_vod.dart';

class DadosSerie {
  const DadosSerie(this.serie, this.detalhe, this.progressos, this.favorito);
  final SerieRow serie;
  final DetalheSerie detalhe;
  final Map<String, ProgressoRow> progressos;
  final bool favorito;
}

final dadosSerieProvider = FutureProvider.autoDispose.family<DadosSerie?, String>((ref, id) async {
  final lista = ref.watch(listaAtivaProvider);
  if (lista == null) return null;
  final repo = ref.read(catalogoRepositoryProvider);
  final s = await repo.serie(lista.id, id);
  if (s == null) return null;
  DetalheSerie det;
  if (lista.tipo == TipoLista.xtream) {
    det = await ref.read(sincronizadorProvider).clienteXtream(lista).infoSerie(id);
  } else {
    final eps = await repo.episodios(lista.id, id);
    det = DetalheSerie(
      sinopse: s.sinopse,
      ano: s.ano,
      nota: s.nota,
      episodios: [
        for (final e in eps)
          EpisodioItem(
            id: e.extId,
            serieId: id,
            temporada: e.temporada,
            numero: e.numero,
            titulo: e.titulo,
            url: e.url,
            capa: e.capa,
            extensao: e.extensao,
            duracaoSeg: e.duracaoSeg,
          ),
      ],
    );
  }
  final progressos = await repo.progressosPorChaves(lista.id, [for (final e in det.episodios) 'ep:${e.id}']);
  return DadosSerie(s, det, progressos, await repo.ehFavorito(lista.id, 'serie', id));
});

class SerieDetalheScreen extends ConsumerWidget {
  const SerieDetalheScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(dadosSerieProvider(id));
    return Scaffold(
      body: dados.when(
        loading: () => const Carregando(texto: 'Carregando episódios…'),
        error: (_, _) => EstadoMensagem.erro('Não foi possível abrir a série.',
            onTentarNovamente: () => ref.invalidate(dadosSerieProvider(id))),
        data: (d) => d == null
            ? const EstadoMensagem(icone: Icons.video_library_outlined, titulo: 'Série não encontrada')
            : _Conteudo(dados: d),
      ),
    );
  }
}

class _Conteudo extends ConsumerStatefulWidget {
  const _Conteudo({required this.dados});
  final DadosSerie dados;

  @override
  ConsumerState<_Conteudo> createState() => _ConteudoState();
}

class _ConteudoState extends ConsumerState<_Conteudo> {
  int? _temporada;

  /// Episódio do botão principal: o último assistido não concluído ("Continuar"),
  /// ou o próximo não assistido depois do último concluído ("Assistir").
  (int, EpisodioItem)? _proximoParaAssistir(List<EpisodioItem> todos) {
    if (todos.isEmpty) return null;
    final p = widget.dados.progressos;
    ProgressoRow? ultimo;
    for (final x in p.values) {
      if (ultimo == null || x.atualizadoEm > ultimo.atualizadoEm) ultimo = x;
    }
    if (ultimo == null) return (0, todos.first);
    final i = todos.indexWhere((e) => 'ep:${e.id}' == ultimo!.chave);
    if (i < 0) return (0, todos.first);
    if (ultimo.concluido) {
      final n = indiceProximoEpisodio([for (final e in todos) (temporada: e.temporada, numero: e.numero)], i);
      return n == null ? (i, todos[i]) : (n, todos[n]);
    }
    return (i, todos[i]);
  }

  Future<void> _tocar(List<EpisodioItem> todos, int indice) async {
    final s = widget.dados.serie;
    if (!await liberarConteudo(context, ref, tipo: TipoConteudo.serie, categoriaId: s.categoriaId)) return;
    if (!mounted) return;
    await abrirEpisodios(context, ref, episodios: todos, indice: indice, serieNome: s.nome, capaSerie: s.capa, categoriaId: s.categoriaId);
    ref.invalidate(dadosSerieProvider(s.extId));
  }

  @override
  Widget build(BuildContext context) {
    final isTv = ref.watch(isTvProvider);
    final s = widget.dados.serie;
    final det = widget.dados.detalhe;
    final porTemporada = det.porTemporada;
    final todos = [for (final l in porTemporada.values) ...l];
    final temporadas = porTemporada.keys.toList();
    final proximo = _proximoParaAssistir(todos);
    _temporada ??= proximo?.$2.temporada ?? (temporadas.isEmpty ? null : temporadas.first);
    final episodios = porTemporada[_temporada] ?? const <EpisodioItem>[];
    final destaque = Theme.of(context).colorScheme.primary;
    final progProximo = proximo == null ? null : widget.dados.progressos['ep:${proximo.$2.id}'];
    final temProgresso = progProximo != null && !progProximo.concluido && progProximo.posicaoMs > 0;

    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(opacity: 0.3, child: ImagemRede(url: det.capaFundo ?? s.capa, nome: s.nome, larguraCache: 800)),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xB305040A), AppColors.bg],
              stops: [0, 0.55],
            ),
          ),
        ),
        SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(isTv ? 48 : 20, isTv ? 36 : 8, isTv ? 48 : 20, 8),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isTv)
                        IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
                      const FaixaGradiente(),
                      const SizedBox(height: 12),
                      Text(s.nome, style: AppText.unbounded(isTv ? 32 : 24, peso: 700, cor: Colors.white)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 14, children: [
                        if ((det.ano ?? s.ano) != null) Text('${det.ano ?? s.ano}', style: AppText.sora(14, cor: AppColors.mu)),
                        Text('${temporadas.length} temporada${temporadas.length == 1 ? '' : 's'}',
                            style: AppText.sora(14, cor: AppColors.mu)),
                        if (det.genero != null) Text(det.genero!, style: AppText.sora(14, cor: AppColors.mu)),
                        if ((det.nota ?? s.nota ?? 0) > 0)
                          Text('★ ${(det.nota ?? s.nota)!.toStringAsFixed(1)}', style: AppText.sora(14, cor: AppColors.ambar)),
                      ]),
                      const SizedBox(height: 18),
                      Wrap(spacing: 12, runSpacing: 12, children: [
                        if (proximo != null)
                          FilledButton.icon(
                            autofocus: true,
                            onPressed: () => _tocar(todos, proximo.$1),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(temProgresso
                                ? 'Continuar T${proximo.$2.temporada}:E${proximo.$2.numero}'
                                : 'Assistir T${proximo.$2.temporada}:E${proximo.$2.numero}'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final lista = ref.read(listaAtivaProvider);
                            if (lista == null) return;
                            await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, 'serie', s.extId);
                            ref.invalidate(dadosSerieProvider(s.extId));
                          },
                          icon: Icon(widget.dados.favorito ? Icons.favorite_rounded : Icons.add_rounded),
                          label: Text(widget.dados.favorito ? 'Na minha lista' : 'Minha lista'),
                        ),
                        if (det.trailer != null)
                          OutlinedButton.icon(
                            onPressed: () => abrirTrailer(context, det.trailer!),
                            icon: const Icon(Icons.smart_display_outlined),
                            label: const Text('Trailer'),
                          ),
                      ]),
                      if (det.sinopse != null) ...[
                        const SizedBox(height: 16),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 820),
                          child: Text(det.sinopse!, maxLines: 4, overflow: TextOverflow.ellipsis,
                              style: AppText.sora(14, cor: AppColors.tx, altura: 1.5)),
                        ),
                      ],
                      if (det.elenco != null) ...[
                        const SizedBox(height: 8),
                        Text('Elenco: ${det.elenco}', maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: AppText.sora(12, cor: AppColors.mu)),
                      ],
                      const SizedBox(height: 22),
                      if (temporadas.isNotEmpty)
                        SizedBox(
                          height: 46,
                          child: FocusTraversalGroup(
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: temporadas.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 8),
                              itemBuilder: (_, i) => ChoiceChip(
                                label: Text('Temporada ${temporadas[i]}'),
                                selected: temporadas[i] == _temporada,
                                onSelected: (_) => setState(() => _temporada = temporadas[i]),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (todos.isEmpty)
                const SliverToBoxAdapter(
                  child: EstadoMensagem(icone: Icons.inbox_outlined, titulo: 'Nenhum episódio disponível'),
                ),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: isTv ? 48 : 20, vertical: 8),
                sliver: SliverList.builder(
                  itemCount: episodios.length,
                  itemBuilder: (ctx, i) {
                    final e = episodios[i];
                    final prog = widget.dados.progressos['ep:${e.id}'];
                    final idxGlobal = todos.indexOf(e);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: FocusCard(
                        escala: 1.02,
                        corFundoFoco: destaque.withValues(alpha: 0.10),
                        onTap: () => _tocar(todos, idxGlobal),
                        child: Container(
                          color: AppColors.card,
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: isTv ? 190 : 130,
                                  child: AspectRatio(
                                    aspectRatio: 16 / 9,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        ImagemRede(url: e.capa ?? s.capa, nome: 'E${e.numero}', larguraCache: 380),
                                        if (prog != null && (prog.posicaoMs > 0 || prog.concluido))
                                          Positioned(
                                            left: 0,
                                            right: 0,
                                            bottom: 0,
                                            child: LinearProgressIndicator(
                                              value: prog.concluido ? 1 : (prog.duracaoMs == 0 ? 0 : prog.posicaoMs / prog.duracaoMs),
                                              minHeight: 4,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Episódio ${e.numero}', style: AppText.sora(12, peso: 700, cor: destaque)),
                                    const SizedBox(height: 3),
                                    Text(e.titulo, maxLines: 2, overflow: TextOverflow.ellipsis,
                                        style: AppText.sora(15, peso: 600, cor: AppColors.tx)),
                                    if (e.duracaoSeg != null && e.duracaoSeg! > 0)
                                      Text(formatarDuracaoCurta(Duration(seconds: e.duracaoSeg!)),
                                          style: AppText.sora(12, cor: AppColors.mu)),
                                    if (e.sinopse != null && isTv)
                                      Text(e.sinopse!, maxLines: 2, overflow: TextOverflow.ellipsis,
                                          style: AppText.sora(12, cor: AppColors.mu)),
                                  ],
                                ),
                              ),
                              if (prog?.concluido ?? false)
                                const Icon(Icons.check_circle_rounded, color: AppColors.sucesso),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          ),
        ),
      ],
    );
  }
}
