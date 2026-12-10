import 'dart:convert';

import 'package:http/http.dart' as http;

/// Todo texto que o app recebe por HTTP é UTF-8 (painel, Supabase, listas IPTV).
///
/// Quando a resposta não traz `charset`, o `response.body` do pacote `http`
/// cai em Latin-1 e "Animações" vira "AnimaÃ§Ãµes". Por isso o app nunca
/// confia no cabeçalho: lê os bytes e decodifica como UTF-8.
String textoUtf8(List<int> bytes) {
  var s = utf8.decode(bytes, allowMalformed: true);
  if (s.startsWith('﻿')) s = s.substring(1);
  return s;
}

/// JSON a partir dos bytes, sempre em UTF-8 (`null` se vazio).
Object? jsonUtf8(List<int> bytes) {
  final s = textoUtf8(bytes).trim();
  return s.isEmpty ? null : jsonDecode(s);
}

/// `Content-Type` com `charset=utf-8` quando ele não diz qual é o charset.
/// Devolve o mesmo valor quando o charset já veio.
String tipoComUtf8(String? tipo) {
  final t = (tipo ?? '').trim();
  if (t.isEmpty) return 'application/octet-stream; charset=utf-8';
  if (t.toLowerCase().contains('charset=')) return t;
  return '$t; charset=utf-8';
}

/// Cliente HTTP do Supabase (`Supabase.initialize(httpClient: …)`): o
/// `postgrest`, o login e as funções leem `response.body`, que sem `charset`
/// decodificaria em Latin-1. Este cliente marca a resposta como UTF-8 antes,
/// e assim `config_app`, avisos, perfil e RPCs chegam com os acentos certos.
class ClienteUtf8 extends http.BaseClient {
  ClienteUtf8([http.Client? interno]) : _interno = interno ?? http.Client();
  final http.Client _interno;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final r = await _interno.send(request);
    final tipo = r.headers['content-type'];
    final novo = tipoComUtf8(tipo);
    if (novo == tipo) return r;
    return http.StreamedResponse(
      r.stream,
      r.statusCode,
      contentLength: r.contentLength,
      request: r.request,
      headers: {...r.headers, 'content-type': novo},
      isRedirect: r.isRedirect,
      persistentConnection: r.persistentConnection,
      reasonPhrase: r.reasonPhrase,
    );
  }

  @override
  void close() => _interno.close();
}
