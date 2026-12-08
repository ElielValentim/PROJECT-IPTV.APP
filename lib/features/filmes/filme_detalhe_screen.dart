import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/device/device_profile.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../data/local/listas_store.dart';
import '../../router/rotas.dart';
import '../conteudo/detalhe_view.dart';
import '../conteudo/providers.dart';
import '../conteudo/vn_dados.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';
import '../player/logica_vod.dart';

class DadosFilme {
  const DadosFilme(this.filme, this.detalhe, this.progresso, this.favorito, {this.similares = const [], this.favSimilares = const {}});
  final FilmeRow filme;
  final DetalheFilme? detalhe;
  final ProgressoRow? progresso;
  final bool favorito;

  /// Mesma categoria ("Mais como este").
  final List<FilmeRow> similares;
  final Set<String> favSimilares;
}

final dadosFilmeProvider = FutureProvider.autoDispose.family<DadosFilme?, String>((ref, id) async {
  final lista = ref.watch(listaAtivaProvider);
  if (lista == null) return null;
  final repo = ref.read(catalogoRepositoryProvider);
  final f = await repo.filme(lista.id, id);
  if (f == null) return null;
  DetalheFilme? det;
  if (lista.tipo == TipoLista.xtream) {
    try {
      det = await ref.read(sincronizadorProvider).clienteXtream(lista).infoFilme(id);
    } catch (_) {}
  }
  return DadosFilme(
    f,
    det,
    await repo.progresso(lista.id, 'filme:$id'),
    await repo.ehFavorito(lista.id, 'filme', id),
    similares: (await repo.filmes(lista.id, categoriaId: f.categoriaId, limite: 10)).where((x) => x.extId != f.extId).take(8).toList(),
    favSimilares: (await repo.favoritos(lista.id, 'filme')).toSet(),
  );
});

/// Abre o trailer (YouTube) no app/navegador.
Future<void> abrirTrailer(BuildContext context, String trailer) async {
  final url = trailer.startsWith('http') ? trailer : 'https://www.youtube.com/watch?v=$trailer';
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) mostrarMensagem(context, 'Não foi possível abrir o trailer.', erro: true);
}

class FilmeDetalheScreen extends ConsumerWidget {
  const FilmeDetalheScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(dadosFilmeProvider(id));
    return Scaffold(
      body: dados.when(
        loading: () => const Carregando(),
        error: (_, _) => EstadoMensagem.erro('Não foi possível abrir o filme.',
            onTentarNovamente: () => ref.invalidate(dadosFilmeProvider(id))),
        data: (d) => d == null
            ? const EstadoMensagem(icone: Icons.movie_outlined, titulo: 'Filme não encontrado')
            : _Conteudo(dados: d),
      ),
    );
  }
}

class _Conteudo extends ConsumerWidget {
  const _Conteudo({required this.dados});
  final DadosFilme dados;

  Future<void> _assistir(BuildContext context, WidgetRef ref) async {
    if (!await liberarConteudo(context, ref, tipo: TipoConteudo.filme, categoriaId: dados.filme.categoriaId)) return;
    if (!context.mounted) return;
    await abrirFilme(context, ref, dados.filme, extensao: dados.detalhe?.extensao);
    ref.invalidate(dadosFilmeProvider(dados.filme.extId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isTvProvider);
    final f = dados.filme;
    final d = dados.detalhe;
    final p = dados.progresso;
    final continuar = p != null &&
        !p.concluido &&
        RegrasProgresso.perguntarRetomar(
          Duration(milliseconds: p.posicaoMs),
          Duration(milliseconds: p.duracaoMs),
          InicioCreditos.calcular(duracao: Duration(milliseconds: p.duracaoMs), serie: false),
        );
    final ano = d?.ano ?? f.ano;
    final nota = d?.nota ?? f.nota;
    final pos = p == null ? Duration.zero : Duration(milliseconds: p.posicaoMs);
    return DetalheView(
      serie: false,
      tv: isTv,
      titulo: f.nome,
      capa: d?.capaFundo ?? f.capa,
      ano: ano,
      genero: d?.genero == null ? null : limparNomeCategoria(d!.genero!.split(RegExp(r'[,/]')).first),
      infoExtra: d?.duracao == null ? null : vnDuracaoCurta(d!.duracao!),
      nota: nota,
      sinopse: d?.sinopse,
      textoPrincipal: continuar ? 'Continuar de ${formatarDuracao(pos)}' : 'Assistir',
      progressoPrincipal: continuar && p.duracaoMs > 0 ? p.posicaoMs / p.duracaoMs : null,
      onPrincipal: () => _assistir(context, ref),
      favorito: dados.favorito,
      onFavoritar: () async {
        final lista = ref.read(listaAtivaProvider);
        if (lista == null) return;
        await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, 'filme', f.extId);
        ref.invalidate(dadosFilmeProvider(f.extId));
      },
      onTrailer: d?.trailer == null ? null : () => abrirTrailer(context, d!.trailer!),
      elenco: [for (final n in (d?.elenco ?? '').split(',')) if (n.trim().isNotEmpty) n.trim()].take(12).toList(),
      diretor: d?.diretor,
      similares: [
        for (final x in dados.similares) SimilarDetalhe(id: x.extId, titulo: x.nome, capa: x.capa, favorito: dados.favSimilares.contains(x.extId)),
      ],
      onFavoritarSimilar: (x) async {
        final lista = ref.read(listaAtivaProvider);
        if (lista == null) return;
        await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, 'filme', x.id);
        ref.invalidate(dadosFilmeProvider(f.extId));
      },
      onSimilar: (x) => context.pushReplacement('${Rotas.filme}/${Uri.encodeComponent(x.id)}'),
      onVoltar: () => Navigator.of(context).maybePop(),
    );
  }
}
