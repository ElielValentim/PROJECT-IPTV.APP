import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/device_profile.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../data/local/listas_store.dart';
import '../conteudo/detalhe_view.dart';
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
  // Lista trocada: o progresso guardado pela temporada e pelo número acha o episódio.
  await repo.religarEpisodios(lista.id, id, det.episodios);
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
    final progProximo = proximo == null ? null : widget.dados.progressos['ep:${proximo.$2.id}'];
    final temProgresso = progProximo != null && !progProximo.concluido && progProximo.posicaoMs > 0;
    final rotulo = proximo == null ? null : 'T${proximo.$2.temporada}:E${proximo.$2.numero}';

    return DetalheView(
      serie: true,
      tv: isTv,
      titulo: s.nome,
      capa: det.capaFundo ?? s.capa,
      ano: det.ano ?? s.ano,
      genero: det.genero == null ? null : limparNomeCategoria(det.genero!.split(RegExp(r'[,/]')).first),
      infoExtra: '${temporadas.length} temporada${temporadas.length == 1 ? '' : 's'}',
      nota: det.nota ?? s.nota,
      sinopse: det.sinopse ?? s.sinopse,
      textoPrincipal: proximo == null ? 'Sem episódios' : (temProgresso ? 'Continuar · $rotulo' : 'Assistir · $rotulo'),
      onPrincipal: () {
        if (proximo != null) _tocar(todos, proximo.$1);
      },
      favorito: widget.dados.favorito,
      onFavoritar: () async {
        final lista = ref.read(listaAtivaProvider);
        if (lista == null) return;
        await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, 'serie', s.extId);
        ref.invalidate(dadosSerieProvider(s.extId));
      },
      onTrailer: det.trailer == null ? null : () => abrirTrailer(context, det.trailer!),
      temporadas: temporadas,
      temporada: _temporada,
      onTemporada: (t) => setState(() => _temporada = t),
      episodios: [
        for (final e in episodios)
          () {
            final p = widget.dados.progressos['ep:${e.id}'];
            return EpisodioDetalhe(
              numero: e.numero,
              titulo: e.titulo,
              sinopse: e.sinopse,
              duracao: e.duracaoSeg != null && e.duracaoSeg! > 0 ? Duration(seconds: e.duracaoSeg!) : null,
              capa: e.capa,
              progresso: p == null || p.duracaoMs == 0 ? 0 : p.posicaoMs / p.duracaoMs,
              concluido: p?.concluido ?? false,
            );
          }(),
      ],
      onEpisodio: (i) => _tocar(todos, todos.indexOf(episodios[i])),
      elenco: [for (final n in (det.elenco ?? '').split(',')) if (n.trim().isNotEmpty) n.trim()].take(12).toList(),
      onVoltar: () => Navigator.of(context).maybePop(),
    );
  }
}
