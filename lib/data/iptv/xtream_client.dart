import 'dart:convert';
import 'dart:isolate';

import 'package:dio/dio.dart';

import '../../core/errors.dart';
import 'modelos.dart';

// ---------------------------------------------------------------------------
// Conversores tolerantes: o Xtream manda número como texto, null, "", etc.
// ---------------------------------------------------------------------------
String? xStr(Object? v) {
  if (v == null) return null;
  final s = v.toString().trim();
  if (s.isEmpty || s == 'null') return null;
  return s;
}

int? xInt(Object? v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  final s = v.toString().trim();
  return int.tryParse(s) ?? double.tryParse(s)?.toInt();
}

double? xDouble(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().trim().replaceAll(',', '.'));
}

List<Map<String, dynamic>> xLista(Object? v) {
  Iterable<Object?> itens;
  if (v is List) {
    itens = v;
  } else if (v is Map) {
    itens = v.values; // alguns painéis mandam {"0": {...}, "1": {...}}
  } else {
    return const [];
  }
  return itens
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

Map<String, dynamic> xMapa(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// Decodifica JSON aceitando BOM, espaços e lixo antes/depois.
Object? decodificarJsonTolerante(Object? dados) {
  if (dados == null) return null;
  if (dados is Map || dados is List) return dados;
  var s = dados is List<int> ? utf8.decode(dados, allowMalformed: true) : dados.toString();
  s = s.replaceFirst('﻿', '').trim();
  if (s.isEmpty) return null;
  try {
    return jsonDecode(s);
  } catch (_) {
    final i = s.indexOf(RegExp(r'[\{\[]'));
    final fimObj = s.lastIndexOf('}');
    final fimLista = s.lastIndexOf(']');
    final f = fimObj > fimLista ? fimObj : fimLista;
    if (i >= 0 && f > i) {
      return jsonDecode(s.substring(i, f + 1));
    }
    rethrow;
  }
}

/// Texto que pode vir em base64 (EPG curto do Xtream).
String decodificarTalvezBase64(String? s) {
  if (s == null || s.isEmpty) return '';
  final limpo = s.trim();
  if (limpo.length % 4 == 0 && RegExp(r'^[A-Za-z0-9+/]+={0,2}$').hasMatch(limpo)) {
    try {
      return utf8.decode(base64.decode(limpo), allowMalformed: true);
    } catch (_) {}
  }
  return limpo;
}

/// Reconhece páginas/JSON de erro de painéis IPTV (XUI.one em "debug mode",
/// Xtream UI...) e devolve uma mensagem clara, ou `null` se não for erro.
AppException? erroDoPainel(String texto) {
  final t = texto.trimLeft();
  if (t.isEmpty) return null;
  String? codigo;
  String? detalhe;
  if (t.startsWith('<') || t.toLowerCase().contains('<html')) {
    codigo = RegExp(r'<h2[^>]*>\s*([A-Z0-9_]{3,})\s*</h2>').firstMatch(t)?.group(1);
    detalhe = RegExp(r'<p[^>]*>([^<]{3,200})</p>').firstMatch(t)?.group(1)?.trim();
    codigo ??= RegExp(r'(INVALID_CREDENTIALS|BLOCKED_USER_AGENT|EXPIRED|BANNED|DISABLED|'
            r'IP_BLOCKED|BLOCKED_IP|ASN_BLOCKED|COUNTRY_BLOCKED|NOT_IN_ALLOWED_IPS|'
            r'LINE_[A-Z_]+|USER_[A-Z_]+)')
        .firstMatch(t)
        ?.group(1);
    if (codigo == null) {
      return const AppException(
        'O servidor respondeu uma página em vez de dados. Confira o endereço do servidor.',
      );
    }
  } else if (t.startsWith('{')) {
    final m = RegExp(r'"(?:error|message|status)"\s*:\s*"([A-Z0-9_]{3,})"').firstMatch(t);
    if (m == null || t.contains('"user_info"')) return null;
    codigo = m.group(1);
  } else {
    return null;
  }
  return mensagemDoCodigoPainel(codigo!, detalhe);
}

/// Traduz os códigos de erro mais comuns dos painéis.
AppException mensagemDoCodigoPainel(String codigo, [String? detalhe]) {
  final c = codigo.toUpperCase();
  String msg;
  if (c.contains('INVALID_CREDENTIALS') || c.contains('INVALID_LOGIN') || c == 'AUTH_FAILED') {
    msg = 'O provedor recusou o usuário ou a senha. Confira os dados (sem espaços) '
        'e se o servidor é o mesmo informado pelo provedor.';
  } else if (c.contains('EXPIRED')) {
    msg = 'A conta do provedor está vencida. Fale com o seu provedor.';
  } else if (c.contains('BANNED') || c.contains('DISABLED') || c.contains('LINE_DISABLED')) {
    msg = 'A conta do provedor está bloqueada ou desativada. Fale com o seu provedor.';
  } else if (c.contains('USER_AGENT')) {
    msg = 'O provedor bloqueou o aplicativo (user-agent). Em Configurações → Player, '
        'informe o user-agent indicado pelo provedor e tente de novo.';
  } else if (c.contains('IP') || c.contains('ASN') || c.contains('COUNTRY') || c.contains('ISP')) {
    msg = 'O provedor bloqueou a sua conexão (IP, operadora ou país). Fale com o seu provedor.';
  } else if (c.contains('MAX_CONNECTION') || c.contains('CONNECTIONS')) {
    msg = 'A conta do provedor atingiu o limite de conexões. Feche outros aparelhos e tente de novo.';
  } else {
    msg = 'O provedor recusou o acesso';
  }
  final extra = detalhe == null ? '' : ' — $detalhe';
  return AppException('$msg (código do servidor: $codigo$extra)');
}

class XtreamCredenciais {
  XtreamCredenciais({
    required String servidor,
    required this.usuario,
    required this.senha,
  }) : servidor = normalizarServidor(servidor);

  final String servidor;
  final String usuario;
  final String senha;

  /// Aceita com ou sem http://, com porta, com barra no final e até a URL
  /// completa do player_api.php ou get.php.
  static String normalizarServidor(String s) {
    var v = s.trim();
    if (v.isEmpty) return v;
    if (!v.contains('://')) v = 'http://$v';
    final uri = Uri.tryParse(v);
    if (uri == null || uri.host.isEmpty) return v.replaceAll(RegExp(r'/+$'), '');
    var caminho = uri.path;
    for (final sufixo in ['player_api.php', 'get.php', 'xmltv.php', 'panel_api.php']) {
      final i = caminho.indexOf(sufixo);
      if (i >= 0) caminho = caminho.substring(0, i);
    }
    caminho = caminho.replaceAll(RegExp(r'/+$'), '');
    final porta = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$porta$caminho';
  }
}

/// Dados da conta do provedor (validade, conexões...).
class ContaXtream {
  const ContaXtream({
    required this.status,
    this.expiraEm,
    this.maxConexoes,
    this.conexoesAtivas,
    this.teste = false,
  });
  final String status;
  final DateTime? expiraEm;
  final int? maxConexoes;
  final int? conexoesAtivas;
  final bool teste;

  bool get ativa => status.toLowerCase() == 'active';
}

class XtreamClient {
  XtreamClient(this.cred, {Dio? dio, String userAgent = 'VNEXUS TV'})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 120),
              responseType: ResponseType.plain,
              followRedirects: true,
              maxRedirects: 5,
              headers: {'User-Agent': userAgent},
            ),
          );

  final XtreamCredenciais cred;
  final Dio _dio;

  String get _api => '${cred.servidor}/player_api.php';

  Future<Object?> _get(Map<String, String> extra) async =>
      decodificarJsonTolerante(await _getTexto(extra));

  Future<String> _getTexto(Map<String, String> extra) async {
    final r = await _dio.get<Object>(
      _api,
      queryParameters: {
        'username': cred.usuario,
        'password': cred.senha,
        ...extra,
      },
      options: Options(responseType: ResponseType.plain),
    );
    final d = r.data;
    if (d is List<int>) return utf8.decode(d, allowMalformed: true);
    return d?.toString() ?? '';
  }

  /// Confere usuário/senha e a validade da conta no provedor.
  Future<ContaXtream> autenticar() async {
    Object? dados;
    try {
      final texto = await _getTexto(const {});
      final erroPainel = erroDoPainel(texto);
      if (erroPainel != null) throw erroPainel;
      dados = decodificarJsonTolerante(texto);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        throw const AppException('Usuário ou senha do provedor incorretos.');
      }
      throw AppException(mensagemAmigavel(e));
    } on FormatException {
      throw const AppException(
        'O endereço não respondeu como um servidor Xtream. Confira o servidor.',
      );
    }
    final m = xMapa(dados);
    final ui = xMapa(m['user_info']);
    if (ui.isEmpty) {
      throw const AppException(
        'O endereço não respondeu como um servidor Xtream. Confira o servidor.',
      );
    }
    if (xInt(ui['auth']) == 0) {
      throw const AppException('Usuário ou senha do provedor incorretos.');
    }
    final status = xStr(ui['status']) ?? 'Active';
    final exp = xInt(ui['exp_date']);
    final conta = ContaXtream(
      status: status,
      expiraEm: exp == null || exp == 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true),
      maxConexoes: xInt(ui['max_connections']),
      conexoesAtivas: xInt(ui['active_cons']),
      teste: xInt(ui['is_trial']) == 1,
    );
    final s = status.toLowerCase();
    if (s == 'expired') {
      throw const AppException('A conta do provedor está vencida. Fale com o seu provedor.');
    }
    if (s == 'banned' || s == 'disabled') {
      throw const AppException('A conta do provedor está bloqueada. Fale com o seu provedor.');
    }
    return conta;
  }

  Future<List<CategoriaItem>> categorias(TipoConteudo tipo) async {
    final acao = switch (tipo) {
      TipoConteudo.aoVivo => 'get_live_categories',
      TipoConteudo.filme => 'get_vod_categories',
      TipoConteudo.serie => 'get_series_categories',
    };
    final lista = xLista(await _get({'action': acao}));
    final r = <CategoriaItem>[];
    for (var i = 0; i < lista.length; i++) {
      final c = lista[i];
      final id = xStr(c['category_id']);
      if (id == null) continue;
      r.add(
        CategoriaItem(
          tipo: tipo,
          id: id,
          nome: xStr(c['category_name']) ?? 'Sem nome',
          ordem: i,
        ),
      );
    }
    return r;
  }

  /// Listas grandes são decodificadas fora da thread da interface.
  Future<List<CanalItem>> canais() async {
    final t = await _getTexto({'action': 'get_live_streams'});
    return Isolate.run(() => mapearCanais(decodificarJsonTolerante(t)));
  }

  Future<List<FilmeItem>> filmes() async {
    final t = await _getTexto({'action': 'get_vod_streams'});
    return Isolate.run(() => mapearFilmes(decodificarJsonTolerante(t)));
  }

  Future<List<SerieItem>> series() async {
    final t = await _getTexto({'action': 'get_series'});
    return Isolate.run(() => mapearSeries(decodificarJsonTolerante(t)));
  }

  static List<CanalItem> mapearCanais(Object? dados) {
    final lista = xLista(dados);
    final r = <CanalItem>[];
    for (var i = 0; i < lista.length; i++) {
      final c = lista[i];
      final id = xStr(c['stream_id']);
      if (id == null) continue;
      r.add(
        CanalItem(
          id: id,
          nome: xStr(c['name']) ?? 'Canal $id',
          categoriaId: xStr(c['category_id']) ?? '0',
          numero: xInt(c['num']),
          logo: xStr(c['stream_icon']),
          epgId: xStr(c['epg_channel_id']),
          catchup: xInt(c['tv_archive']) == 1 ? 'xc' : null,
          ordem: i,
        ),
      );
    }
    return r;
  }

  static List<FilmeItem> mapearFilmes(Object? dados) {
    final lista = xLista(dados);
    final r = <FilmeItem>[];
    for (var i = 0; i < lista.length; i++) {
      final f = lista[i];
      final id = xStr(f['stream_id']);
      if (id == null) continue;
      r.add(
        FilmeItem(
          id: id,
          nome: xStr(f['name']) ?? 'Filme $id',
          categoriaId: xStr(f['category_id']) ?? '0',
          capa: xStr(f['stream_icon']),
          nota: xDouble(f['rating']),
          ano: xInt(f['year']) ?? _ano(xStr(f['releaseDate']) ?? xStr(f['release_date'])),
          extensao: xStr(f['container_extension']) ?? 'mp4',
          adicionadoEm: xInt(f['added']),
          ordem: i,
        ),
      );
    }
    return r;
  }

  static List<SerieItem> mapearSeries(Object? dados) {
    final lista = xLista(dados);
    final r = <SerieItem>[];
    for (var i = 0; i < lista.length; i++) {
      final s = lista[i];
      final id = xStr(s['series_id']);
      if (id == null) continue;
      r.add(
        SerieItem(
          id: id,
          nome: xStr(s['name']) ?? 'Série $id',
          categoriaId: xStr(s['category_id']) ?? '0',
          capa: xStr(s['cover']),
          nota: xDouble(s['rating']),
          ano: xInt(s['year']) ?? _ano(xStr(s['releaseDate']) ?? xStr(s['release_date'])),
          sinopse: xStr(s['plot']),
          adicionadoEm: xInt(s['last_modified']),
          ordem: i,
        ),
      );
    }
    return r;
  }

  Future<DetalheFilme> infoFilme(String id) async {
    final m = xMapa(await _get({'action': 'get_vod_info', 'vod_id': id}));
    final info = xMapa(m['info']);
    final dados = xMapa(m['movie_data']);
    final fundo = info['backdrop_path'];
    final seg = xInt(info['duration_secs']);
    return DetalheFilme(
      sinopse: xStr(info['plot']) ?? xStr(info['description']),
      elenco: xStr(info['cast']) ?? xStr(info['actors']),
      diretor: xStr(info['director']),
      genero: xStr(info['genre']),
      ano: _ano(xStr(info['releasedate']) ?? xStr(info['release_date'])),
      nota: xDouble(info['rating']),
      duracao: seg != null && seg > 0 ? Duration(seconds: seg) : _duracaoTexto(xStr(info['duration'])),
      capaFundo: fundo is List && fundo.isNotEmpty ? xStr(fundo.first) : xStr(fundo),
      trailer: xStr(info['youtube_trailer']),
      extensao: xStr(dados['container_extension']),
    );
  }

  Future<DetalheSerie> infoSerie(String id) async {
    final m = xMapa(await _get({'action': 'get_series_info', 'series_id': id}));
    final info = xMapa(m['info']);
    final eps = <EpisodioItem>[];
    final bruto = m['episodes'];
    void lerTemporada(Object? lista, int? temporadaPadrao) {
      for (final e in xLista(lista)) {
        final eid = xStr(e['id']);
        if (eid == null) continue;
        final ei = xMapa(e['info']);
        final t = xInt(e['season']) ?? temporadaPadrao ?? 1;
        eps.add(
          EpisodioItem(
            id: eid,
            serieId: id,
            temporada: t,
            numero: xInt(e['episode_num']) ?? eps.length + 1,
            titulo: xStr(e['title']) ?? 'Episódio ${xInt(e['episode_num']) ?? ''}',
            capa: xStr(ei['movie_image']) ?? xStr(ei['cover_big']),
            extensao: xStr(e['container_extension']) ?? 'mp4',
            duracaoSeg: xInt(ei['duration_secs']),
            sinopse: xStr(ei['plot']),
          ),
        );
      }
    }

    if (bruto is Map) {
      bruto.forEach((k, v) => lerTemporada(v, int.tryParse('$k')));
    } else if (bruto is List) {
      // Lista de temporadas (cada uma é uma lista) ou lista plana de episódios.
      if (bruto.isNotEmpty && bruto.first is List) {
        for (var i = 0; i < bruto.length; i++) {
          lerTemporada(bruto[i], i + 1);
        }
      } else {
        lerTemporada(bruto, null);
      }
    }
    final fundo = info['backdrop_path'];
    return DetalheSerie(
      sinopse: xStr(info['plot']),
      elenco: xStr(info['cast']),
      genero: xStr(info['genre']),
      ano: _ano(xStr(info['releaseDate']) ?? xStr(info['release_date'])),
      nota: xDouble(info['rating']),
      capaFundo: fundo is List && fundo.isNotEmpty ? xStr(fundo.first) : xStr(fundo),
      trailer: xStr(info['youtube_trailer']),
      episodios: eps,
    );
  }

  /// EPG curto (agora/próximo) de um canal.
  Future<List<ProgramaEpg>> epgCurto(String streamId, {String? epgId, int limite = 4}) async {
    final m = xMapa(
      await _get({
        'action': 'get_short_epg',
        'stream_id': streamId,
        'limit': '$limite',
      }),
    );
    final r = <ProgramaEpg>[];
    for (final p in xLista(m['epg_listings'])) {
      final ini = xInt(p['start_timestamp']);
      final fim = xInt(p['stop_timestamp']);
      if (ini == null || fim == null) continue;
      r.add(
        ProgramaEpg(
          canalId: (epgId ?? streamId).toLowerCase(),
          inicio: DateTime.fromMillisecondsSinceEpoch(ini * 1000, isUtc: true),
          fim: DateTime.fromMillisecondsSinceEpoch(fim * 1000, isUtc: true),
          titulo: decodificarTalvezBase64(xStr(p['title'])),
          descricao: decodificarTalvezBase64(xStr(p['description'])),
        ),
      );
    }
    return r;
  }

  // URLs de reprodução ---------------------------------------------------
  String urlAoVivo(String id, {String formato = 'ts'}) =>
      '${cred.servidor}/live/${_e(cred.usuario)}/${_e(cred.senha)}/$id.$formato';

  String urlFilme(String id, String? extensao) =>
      '${cred.servidor}/movie/${_e(cred.usuario)}/${_e(cred.senha)}/$id.${extensao ?? 'mp4'}';

  String urlEpisodio(String id, String? extensao) =>
      '${cred.servidor}/series/${_e(cred.usuario)}/${_e(cred.senha)}/$id.${extensao ?? 'mp4'}';

  String get urlXmltv =>
      '${cred.servidor}/xmltv.php?username=${Uri.encodeQueryComponent(cred.usuario)}'
      '&password=${Uri.encodeQueryComponent(cred.senha)}';

  static String _e(String s) => Uri.encodeComponent(s);

  static int? _ano(String? data) {
    if (data == null) return null;
    final m = RegExp(r'(19|20)\d{2}').firstMatch(data);
    return m == null ? null : int.tryParse(m.group(0)!);
  }

  static Duration? _duracaoTexto(String? s) {
    if (s == null) return null;
    final p = s.split(':').map(int.tryParse).toList();
    if (p.length == 3 && p.every((e) => e != null)) {
      return Duration(hours: p[0]!, minutes: p[1]!, seconds: p[2]!);
    }
    return null;
  }
}
