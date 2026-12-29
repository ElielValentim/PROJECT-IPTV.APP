import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../data/local/listas_store.dart';
import '../../data/local/preferences.dart';
import '../../router/rotas.dart';
import '../conteudo/providers.dart';
import '../listas/listas_controller.dart';
import 'item_reproducao.dart';
import 'player_screen.dart';

/// Último pedido enviado ao player. A rota usa isto se o `extra` se perder
/// (ex.: tela recriada pelo sistema), em vez de abrir uma tela vazia.
final ultimoPedidoProvider = StateProvider<PedidoReproducao?>((ref) => null);

/// Abre o player numa rota própria do Navigator raiz, com o pedido passado
/// direto ao widget (sem depender do `extra` do go_router).
Future<void> _abrirPlayer(BuildContext context, WidgetRef ref, PedidoReproducao pedido) async {
  ref.read(ultimoPedidoProvider.notifier).state = pedido;
  await Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      settings: const RouteSettings(name: Rotas.player),
      // Troca de tela instantânea, como no protótipo (`go('player')`).
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => PlayerScreen(pedido: pedido),
    ),
  );
}

FabricaReproducao? fabricaAtual(WidgetRef ref) {
  final lista = ref.read(listaAtivaProvider);
  if (lista == null) return null;
  return FabricaReproducao(lista, formatoXtream: ref.read(settingsProvider).formatoXtream);
}

/// Abre um canal ao vivo; a fila é a categoria dele (para ↑/↓ e a lista lateral).
Future<void> abrirCanal(BuildContext context, WidgetRef ref, CanalRow canal, {List<CanalRow>? fila}) async {
  final f = fabricaAtual(ref);
  final lista = ref.read(listaAtivaProvider);
  if (f == null || lista == null) return;
  if (!await liberarConteudo(context, ref, tipo: TipoConteudo.aoVivo, categoriaId: canal.categoriaId)) return;
  final repo = ref.read(catalogoRepositoryProvider);
  final canais = fila ?? await repo.canais(lista.id, categoriaId: canal.categoriaId);
  final itens = f.canais(canais.isEmpty ? [canal] : canais);
  final idx = itens.indexWhere((i) => i.id == canal.extId);
  final bloqueadas = await ref.read(categoriasBloqueadasProvider(TipoConteudo.aoVivo).future);
  if (!context.mounted) return;
  await _abrirPlayer(
    context,
    ref,
    PedidoReproducao(
      listaId: lista.id,
      fila: itens,
      indice: idx < 0 ? 0 : idx,
      porNumero: (n) async {
        final c = await repo.canalPorNumero(lista.id, n);
        if (c == null || bloqueadas.contains(c.categoriaId)) return null;
        return f.canal(c);
      },
    ),
  );
}

Future<void> abrirFilme(BuildContext context, WidgetRef ref, FilmeRow filme, {String? extensao}) async {
  final f = fabricaAtual(ref);
  final lista = ref.read(listaAtivaProvider);
  if (f == null || lista == null) return;
  final item = f.filme(filme, extensao: extensao);
  if (item.url.isEmpty) {
    mostrarMensagem(context, 'Endereço do filme indisponível.', erro: true);
    return;
  }
  if (!context.mounted) return;
  await _abrirPlayer(context, ref, PedidoReproducao(listaId: lista.id, fila: [item]));
}

Future<void> abrirEpisodios(
  BuildContext context,
  WidgetRef ref, {
  required List<EpisodioItem> episodios,
  required int indice,
  required String serieNome,
  String? capaSerie,
  String? categoriaId,
}) async {
  final f = fabricaAtual(ref);
  final lista = ref.read(listaAtivaProvider);
  if (f == null || lista == null || episodios.isEmpty) return;
  final itens = [
    for (final e in episodios) f.episodio(e, serieNome: serieNome, capaSerie: capaSerie, categoriaId: categoriaId),
  ];
  if (!context.mounted) return;
  await _abrirPlayer(context, ref, PedidoReproducao(listaId: lista.id, fila: itens, indice: indice));
}

/// "Continuar assistindo": abre direto o filme ou o episódio no player (com a
/// pergunta de retomar). Se não der, abre o detalhe.
Future<void> continuarProgresso(BuildContext context, WidgetRef ref, ProgressoRow p) async {
  final lista = ref.read(listaAtivaProvider);
  if (lista == null) return;
  final repo = ref.read(catalogoRepositoryProvider);
  final id = p.chave.substring(p.chave.indexOf(':') + 1);
  if (p.tipo == 'filme') {
    final f = await repo.filme(lista.id, id);
    if (!context.mounted) return;
    if (f == null) {
      mostrarMensagem(context, 'Este filme não está mais na lista.', erro: true);
      return;
    }
    if (!await liberarConteudo(context, ref, tipo: TipoConteudo.filme, categoriaId: f.categoriaId)) return;
    if (!context.mounted) return;
    await abrirFilme(context, ref, f);
    return;
  }
  if (p.tipo != 'episodio') return;
  Map<String, dynamic> extra = {};
  try {
    extra = jsonDecode(p.extra ?? '{}') as Map<String, dynamic>;
  } catch (_) {}
  final serieId = extra['serieId']?.toString();
  if (serieId == null) return;
  final s = await repo.serie(lista.id, serieId);
  if (!context.mounted || s == null) return;
  if (!await liberarConteudo(context, ref, tipo: TipoConteudo.serie, categoriaId: s.categoriaId)) return;
  List<EpisodioItem> eps = const [];
  try {
    if (lista.tipo == TipoLista.xtream) {
      eps = (await ref.read(sincronizadorProvider).clienteXtream(lista).infoSerie(serieId)).episodios;
    } else {
      eps = [
        for (final e in await repo.episodios(lista.id, serieId))
          EpisodioItem(
            id: e.extId,
            serieId: serieId,
            temporada: e.temporada,
            numero: e.numero,
            titulo: e.titulo,
            url: e.url,
            capa: e.capa,
            extensao: e.extensao,
            duracaoSeg: e.duracaoSeg,
          ),
      ];
    }
  } catch (_) {}
  eps = [...eps]..sort((a, b) => a.temporada != b.temporada ? a.temporada - b.temporada : a.numero - b.numero);
  await repo.religarEpisodios(lista.id, serieId, eps);
  final pendente = id.startsWith('~');
  final i = eps.indexWhere(
    (e) => pendente ? '${e.temporada}' == '${extra['temporada']}' && '${e.numero}' == '${extra['numero']}' : e.id == id,
  );
  if (!context.mounted) return;
  if (i < 0) {
    await context.push('${Rotas.serie}/${Uri.encodeComponent(serieId)}');
    return;
  }
  await abrirEpisodios(
    context,
    ref,
    episodios: eps,
    indice: i,
    serieNome: s.nome,
    capaSerie: s.capa,
    categoriaId: s.categoriaId,
  );
}
