import '../../core/utils/texto.dart';

enum TipoItemM3u { aoVivo, filme, episodio }

/// Informação de episódio extraída do nome ("Série S01E02").
class InfoEpisodio {
  const InfoEpisodio(this.serie, this.temporada, this.episodio);
  final String serie;
  final int temporada;
  final int episodio;
}

/// Classifica itens de listas M3U em ao vivo, filme ou episódio.
class Classificador {
  Classificador._();

  static const _extVod = {
    'mp4', 'mkv', 'avi', 'mov', 'wmv', 'flv', 'm4v', 'webm', 'mpg', 'mpeg', 'divx', 'xvid',
  };

  static final _reSxE = RegExp(
    r'(?:^|[\s._\-\[(|])[sStT]\s?(\d{1,2})\s?[eE][pP]?\s?(\d{1,4})(?![0-9])',
  );
  static final _reNxM = RegExp(r'(?:^|[\s._\-\[(|])(\d{1,2})x(\d{1,3})(?![0-9])');

  static const _palavrasSerie = ['serie', 'series', 'temporada', 'season'];
  static const _palavrasFilme = ['filme', 'movie', 'vod', 'cinema', 'lancamento'];

  /// Extrai série/temporada/episódio do nome, se houver o padrão.
  static InfoEpisodio? extrairEpisodio(String nome) {
    final m = _reSxE.firstMatch(nome) ?? _reNxM.firstMatch(nome);
    if (m == null) return null;
    final t = int.tryParse(m.group(1)!) ?? 1;
    final e = int.tryParse(m.group(2)!) ?? 1;
    var serie = nome.substring(0, m.start).trim();
    serie = serie.replaceAll(RegExp(r'[\s\-_.|:\[(]+$'), '').trim();
    if (serie.isEmpty) serie = nome.trim();
    return InfoEpisodio(serie, t, e);
  }

  /// Extensão do caminho da URL (sem query string), em minúsculas.
  static String extensao(String url) {
    var p = url;
    final q = p.indexOf('?');
    if (q >= 0) p = p.substring(0, q);
    final barra = p.lastIndexOf('/');
    final nome = barra >= 0 ? p.substring(barra + 1) : p;
    final ponto = nome.lastIndexOf('.');
    if (ponto < 0) return '';
    return nome.substring(ponto + 1).toLowerCase();
  }

  static bool _temPalavra(String? grupo, List<String> palavras) {
    final g = normalizar(grupo);
    if (g.isEmpty) return false;
    return palavras.any((p) => RegExp('(^|[^a-z])$p').hasMatch(g));
  }

  static TipoItemM3u classificar({
    required String url,
    required String nome,
    String? grupo,
  }) {
    final u = url.toLowerCase();
    if (u.contains('/movie/')) return TipoItemM3u.filme;
    if (u.contains('/series/')) return TipoItemM3u.episodio;

    final ext = extensao(url);
    final ehVod = _extVod.contains(ext);
    final ep = extrairEpisodio(nome);

    if (ehVod && ep == null) {
      return _temPalavra(grupo, _palavrasSerie) ? TipoItemM3u.episodio : TipoItemM3u.filme;
    }
    if (ep != null && (ehVod || _temPalavra(grupo, _palavrasSerie) || !_ehStreamAoVivo(ext))) {
      return TipoItemM3u.episodio;
    }
    if (_temPalavra(grupo, _palavrasSerie)) return TipoItemM3u.episodio;
    if (_temPalavra(grupo, _palavrasFilme)) return TipoItemM3u.filme;
    return TipoItemM3u.aoVivo;
  }

  static bool _ehStreamAoVivo(String ext) => ext == 'ts' || ext == 'm3u8' || ext.isEmpty;

  /// Ano entre parênteses no nome: "Filme (2010)" → 2010.
  static int? extrairAno(String nome) {
    final m = RegExp(r'[\(\[]((?:19|20)\d{2})[\)\]]').firstMatch(nome);
    return m == null ? null : int.tryParse(m.group(1)!);
  }
}
