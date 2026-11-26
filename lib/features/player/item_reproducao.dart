import '../../data/iptv/modelos.dart';
import '../../data/iptv/xtream_client.dart';
import '../../data/local/database.dart';
import '../../data/local/listas_store.dart';

enum TipoReproducao { canal, filme, episodio }

/// Um item que o player sabe tocar.
class ItemReproducao {
  const ItemReproducao({
    required this.tipo,
    required this.id,
    required this.titulo,
    required this.url,
    this.urlAlternativa,
    this.subtitulo,
    this.capa,
    this.userAgent,
    this.referrer,
    this.epgChave,
    this.numero,
    this.categoriaId,
    this.extra = const {},
  });

  final TipoReproducao tipo;
  final String id;
  final String titulo;
  final String? subtitulo;
  final String? capa;
  final String url;

  /// Outro formato no Xtream (.ts ↔ .m3u8), tentado antes de desistir.
  final String? urlAlternativa;
  final String? userAgent;
  final String? referrer;
  final String? epgChave;
  final int? numero;
  final String? categoriaId;

  /// Dados extras guardados no progresso (série, temporada, episódio...).
  final Map<String, Object?> extra;

  bool get aoVivo => tipo == TipoReproducao.canal;

  /// Chave do progresso/histórico local.
  String get chaveProgresso => switch (tipo) {
    TipoReproducao.canal => 'canal:$id',
    TipoReproducao.filme => 'filme:$id',
    TipoReproducao.episodio => 'ep:$id',
  };

  String get tipoProgresso => switch (tipo) {
    TipoReproducao.canal => 'canal',
    TipoReproducao.filme => 'filme',
    TipoReproducao.episodio => 'episodio',
  };
}

/// O que abrir no player: a fila (canais da categoria ou episódios) e a posição.
class PedidoReproducao {
  const PedidoReproducao({
    required this.listaId,
    required this.fila,
    this.indice = 0,
    this.porNumero,
  });

  final String listaId;
  final List<ItemReproducao> fila;
  final int indice;

  /// Busca um canal pelo número em toda a lista (digitar no controle).
  final Future<ItemReproducao?> Function(int numero)? porNumero;
}

/// Monta itens de reprodução a partir do catálogo e da lista ativa.
class FabricaReproducao {
  FabricaReproducao(this.lista, {this.formatoXtream = 'ts'});

  final ListaConfig lista;
  final String formatoXtream;

  XtreamClient? get _x => lista.tipo == TipoLista.xtream
      ? XtreamClient(
          XtreamCredenciais(
            servidor: lista.servidor ?? '',
            usuario: lista.usuario ?? '',
            senha: lista.senha ?? '',
          ),
          uaDetectado: lista.uaDetectado,
          baseDetectada: lista.baseDetectada,
        )
      : null;

  /// Mesmo User-Agent usado na conexão com a lista (API/M3U).
  String? get _ua => lista.uaEfetivo;

  ItemReproducao canal(CanalRow c) {
    final x = _x;
    final outro = formatoXtream == 'ts' ? 'm3u8' : 'ts';
    return ItemReproducao(
      tipo: TipoReproducao.canal,
      id: c.extId,
      titulo: c.nome,
      capa: c.logo,
      url: x?.urlAoVivo(c.extId, formato: formatoXtream) ?? c.url ?? '',
      urlAlternativa: x?.urlAoVivo(c.extId, formato: outro),
      userAgent: c.userAgent ?? _ua,
      referrer: c.referrer,
      epgChave: c.epgChave,
      numero: c.numero,
      categoriaId: c.categoriaId,
    );
  }

  List<ItemReproducao> canais(List<CanalRow> l) {
    final x = _x;
    final outro = formatoXtream == 'ts' ? 'm3u8' : 'ts';
    return [
      for (final c in l)
        ItemReproducao(
          tipo: TipoReproducao.canal,
          id: c.extId,
          titulo: c.nome,
          capa: c.logo,
          url: x?.urlAoVivo(c.extId, formato: formatoXtream) ?? c.url ?? '',
          urlAlternativa: x?.urlAoVivo(c.extId, formato: outro),
          userAgent: c.userAgent ?? _ua,
          referrer: c.referrer,
          epgChave: c.epgChave,
          numero: c.numero,
          categoriaId: c.categoriaId,
        ),
    ];
  }

  ItemReproducao filme(FilmeRow f, {String? extensao}) => ItemReproducao(
    tipo: TipoReproducao.filme,
    id: f.extId,
    titulo: f.nome,
    capa: f.capa,
    url: _x?.urlFilme(f.extId, extensao ?? f.extensao) ?? f.url ?? '',
    userAgent: _ua,
    extra: {'ext': extensao ?? f.extensao, 'categoriaId': f.categoriaId},
  );

  ItemReproducao episodio(EpisodioItem e, {required String serieNome, String? capaSerie, String? categoriaId}) =>
      ItemReproducao(
        tipo: TipoReproducao.episodio,
        id: e.id,
        titulo: serieNome,
        subtitulo: 'T${e.temporada}:E${e.numero} · ${e.titulo}',
        capa: e.capa ?? capaSerie,
        url: _x?.urlEpisodio(e.id, e.extensao) ?? e.url ?? '',
        userAgent: _ua,
        extra: {
          'serieId': e.serieId,
          'serieNome': serieNome,
          'temporada': e.temporada,
          'numero': e.numero,
          'capaSerie': capaSerie,
          'episodioTitulo': e.titulo,
          'sinopse': ?e.sinopse,
          'duracaoSeg': ?e.duracaoSeg,
          'categoriaId': ?categoriaId,
        },
      );
}
