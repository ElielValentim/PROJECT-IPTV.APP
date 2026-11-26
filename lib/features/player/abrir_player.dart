import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../data/local/preferences.dart';
import '../../router/rotas.dart';
import '../conteudo/providers.dart';
import '../listas/listas_controller.dart';
import 'item_reproducao.dart';

FabricaReproducao? fabricaAtual(WidgetRef ref) {
  final lista = ref.read(listaAtivaProvider);
  if (lista == null) return null;
  return FabricaReproducao(lista, formatoXtream: ref.read(settingsProvider).formatoXtream);
}

/// Abre um canal ao vivo; a fila é a categoria dele (para ↑/↓ e a lista lateral).
Future<void> abrirCanal(
  BuildContext context,
  WidgetRef ref,
  CanalRow canal, {
  List<CanalRow>? fila,
}) async {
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
  await context.push(
    Rotas.player,
    extra: PedidoReproducao(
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
  await context.push(Rotas.player, extra: PedidoReproducao(listaId: lista.id, fila: [item]));
}

Future<void> abrirEpisodios(
  BuildContext context,
  WidgetRef ref, {
  required List<EpisodioItem> episodios,
  required int indice,
  required String serieNome,
  String? capaSerie,
}) async {
  final f = fabricaAtual(ref);
  final lista = ref.read(listaAtivaProvider);
  if (f == null || lista == null || episodios.isEmpty) return;
  final itens = [for (final e in episodios) f.episodio(e, serieNome: serieNome, capaSerie: capaSerie)];
  await context.push(
    Rotas.player,
    extra: PedidoReproducao(listaId: lista.id, fila: itens, indice: indice),
  );
}
