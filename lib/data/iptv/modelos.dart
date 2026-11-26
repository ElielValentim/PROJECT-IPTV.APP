/// Modelos imutáveis do motor IPTV (independentes de banco e de interface).
library;

enum TipoConteudo { aoVivo, filme, serie }

extension TipoConteudoX on TipoConteudo {
  /// Código curto guardado no banco.
  String get codigo => switch (this) {
    TipoConteudo.aoVivo => 'live',
    TipoConteudo.filme => 'movie',
    TipoConteudo.serie => 'series',
  };

  static TipoConteudo porCodigo(String c) => switch (c) {
    'movie' => TipoConteudo.filme,
    'series' => TipoConteudo.serie,
    _ => TipoConteudo.aoVivo,
  };
}

class CategoriaItem {
  const CategoriaItem({
    required this.tipo,
    required this.id,
    required this.nome,
    this.ordem = 0,
  });
  final TipoConteudo tipo;
  final String id;
  final String nome;
  final int ordem;
}

class CanalItem {
  const CanalItem({
    required this.id,
    required this.nome,
    required this.categoriaId,
    this.numero,
    this.logo,
    this.epgId,
    this.url,
    this.userAgent,
    this.referrer,
    this.catchup,
    this.catchupFonte,
    this.ordem = 0,
  });
  final String id;
  final String nome;
  final String categoriaId;
  final int? numero;
  final String? logo;
  final String? epgId;

  /// URL direta (M3U). No Xtream fica nula e é montada na hora de tocar.
  final String? url;
  final String? userAgent;
  final String? referrer;
  final String? catchup;
  final String? catchupFonte;
  final int ordem;
}

class FilmeItem {
  const FilmeItem({
    required this.id,
    required this.nome,
    required this.categoriaId,
    this.capa,
    this.nota,
    this.ano,
    this.extensao,
    this.url,
    this.adicionadoEm,
    this.ordem = 0,
  });
  final String id;
  final String nome;
  final String categoriaId;
  final String? capa;
  final double? nota;
  final int? ano;
  final String? extensao;
  final String? url;

  /// Segundos desde 1970 (quando o provedor informa).
  final int? adicionadoEm;
  final int ordem;
}

class SerieItem {
  const SerieItem({
    required this.id,
    required this.nome,
    required this.categoriaId,
    this.capa,
    this.nota,
    this.ano,
    this.sinopse,
    this.adicionadoEm,
    this.ordem = 0,
  });
  final String id;
  final String nome;
  final String categoriaId;
  final String? capa;
  final double? nota;
  final int? ano;
  final String? sinopse;
  final int? adicionadoEm;
  final int ordem;
}

class EpisodioItem {
  const EpisodioItem({
    required this.id,
    required this.serieId,
    required this.temporada,
    required this.numero,
    required this.titulo,
    this.url,
    this.capa,
    this.extensao,
    this.duracaoSeg,
    this.sinopse,
  });
  final String id;
  final String serieId;
  final int temporada;
  final int numero;
  final String titulo;
  final String? url;
  final String? capa;
  final String? extensao;
  final int? duracaoSeg;
  final String? sinopse;
}

class ProgramaEpg {
  const ProgramaEpg({
    required this.canalId,
    required this.inicio,
    required this.fim,
    required this.titulo,
    this.descricao,
  });

  /// Id do canal no guia (tvg-id / epg_channel_id), em minúsculas.
  final String canalId;
  final DateTime inicio;
  final DateTime fim;
  final String titulo;
  final String? descricao;

  bool emExibicao(DateTime agora) => !agora.isBefore(inicio) && agora.isBefore(fim);

  double progresso(DateTime agora) {
    final total = fim.difference(inicio).inSeconds;
    if (total <= 0) return 0;
    return (agora.difference(inicio).inSeconds / total).clamp(0.0, 1.0);
  }
}

/// Catálogo completo lido de uma fonte (M3U ou Xtream).
class Catalogo {
  const Catalogo({
    this.categorias = const [],
    this.canais = const [],
    this.filmes = const [],
    this.series = const [],
    this.episodios = const [],
    this.epgUrl,
    this.ignoradas = 0,
  });
  final List<CategoriaItem> categorias;
  final List<CanalItem> canais;
  final List<FilmeItem> filmes;
  final List<SerieItem> series;
  final List<EpisodioItem> episodios;
  final String? epgUrl;

  /// Linhas quebradas ignoradas na leitura.
  final int ignoradas;

  bool get vazio => canais.isEmpty && filmes.isEmpty && series.isEmpty;
}

/// Detalhes extras de um filme (Xtream `get_vod_info`).
class DetalheFilme {
  const DetalheFilme({
    this.sinopse,
    this.elenco,
    this.diretor,
    this.genero,
    this.ano,
    this.nota,
    this.duracao,
    this.capaFundo,
    this.trailer,
    this.extensao,
  });
  final String? sinopse;
  final String? elenco;
  final String? diretor;
  final String? genero;
  final int? ano;
  final double? nota;
  final Duration? duracao;
  final String? capaFundo;

  /// Id do YouTube ou URL.
  final String? trailer;
  final String? extensao;
}

/// Detalhes de uma série com temporadas e episódios.
class DetalheSerie {
  const DetalheSerie({
    this.sinopse,
    this.elenco,
    this.genero,
    this.ano,
    this.nota,
    this.capaFundo,
    this.trailer,
    this.episodios = const [],
  });
  final String? sinopse;
  final String? elenco;
  final String? genero;
  final int? ano;
  final double? nota;
  final String? capaFundo;
  final String? trailer;
  final List<EpisodioItem> episodios;

  Map<int, List<EpisodioItem>> get porTemporada {
    final m = <int, List<EpisodioItem>>{};
    for (final e in episodios) {
      (m[e.temporada] ??= []).add(e);
    }
    for (final l in m.values) {
      l.sort((a, b) => a.numero.compareTo(b.numero));
    }
    return Map.fromEntries(
      m.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
  }
}
