import 'dart:convert';

import 'http_lista.dart';

/// O que veio no corpo de uma resposta de painel IPTV.
enum TipoCorpo { json, xuiDebug, cloudflare, vazio, m3u, xml, html, outro }

class AnaliseCorpo {
  const AnaliseCorpo({
    required this.tipo,
    this.json,
    this.codigo,
    this.descricao,
    this.titulo,
    this.textoInicio = '',
  });

  final TipoCorpo tipo;

  /// JSON decodificado (quando [tipo] é [TipoCorpo.json]).
  final Object? json;

  /// Código do painel (ex.: `INVALID_CREDENTIALS`).
  final String? codigo;
  final String? descricao;

  /// `<title>` da página HTML.
  final String? titulo;

  /// Primeiros caracteres do corpo (ainda sem máscara).
  final String textoInicio;

  bool get ehJson => tipo == TipoCorpo.json;
}

final _reH2 = RegExp(r'<h2[^>]*>\s*([A-Za-z0-9_ ]{3,60}?)\s*</h2>', caseSensitive: false);
final _reP = RegExp(r'<p[^>]*>\s*([^<]{3,300}?)\s*</p>', caseSensitive: false);
final _reTitulo = RegExp(r'<title[^>]*>\s*([^<]{1,200}?)\s*</title>', caseSensitive: false);

/// Analisa o corpo sem confiar no Content-Type.
AnaliseCorpo analisarCorpo(List<int> bytes, {Map<String, String> cabecalhos = const {}}) =>
    analisarTexto(decodificarTexto(bytes), cabecalhos: cabecalhos);

AnaliseCorpo analisarTexto(String bruto, {Map<String, String> cabecalhos = const {}}) {
  final s = bruto.replaceFirst('﻿', '').trimLeft();
  final inicio = s.length > 400 ? s.substring(0, 400) : s;
  if (s.trim().isEmpty) return AnaliseCorpo(tipo: TipoCorpo.vazio, textoInicio: inicio);

  final c0 = s[0];
  if (c0 == '{' || c0 == '[') {
    final j = decodificarJsonTolerante(s);
    if (j != null) return AnaliseCorpo(tipo: TipoCorpo.json, json: j, textoInicio: inicio);
  }
  if (s.startsWith('#EXTM3U') || s.startsWith('#EXTINF')) {
    return AnaliseCorpo(tipo: TipoCorpo.m3u, textoInicio: inicio);
  }

  final baixo = s.length > 20000 ? s.substring(0, 20000).toLowerCase() : s.toLowerCase();
  final titulo = _reTitulo.firstMatch(s)?.group(1)?.trim();

  // XUI.one em "Debug Mode": <h1>XUI.ONE</h1><h2>CODIGO</h2><p>descrição</p>
  if (baixo.contains('xui.one') || baixo.contains('xui one') || baixo.contains('debug mode')) {
    final codigo = _reH2.firstMatch(s)?.group(1)?.trim().replaceAll(' ', '_').toUpperCase();
    final desc = _reP.firstMatch(s)?.group(1)?.trim();
    return AnaliseCorpo(
      tipo: TipoCorpo.xuiDebug,
      codigo: codigo,
      descricao: desc,
      titulo: titulo,
      textoInicio: inicio,
    );
  }

  final servidor = (cabecalhos['server'] ?? '').toLowerCase();
  final cf = cabecalhos.containsKey('cf-ray') || servidor.contains('cloudflare');
  if (baixo.contains('just a moment') || baixo.contains('attention required') ||
      baixo.contains('cf-browser-verification') || baixo.contains('challenge-platform') ||
      baixo.contains('cf-error-details') || (cf && baixo.contains('cloudflare') && baixo.contains('<html'))) {
    final cod = RegExp(r'error code[:\s]*(\d{3,4})', caseSensitive: false).firstMatch(s)?.group(1);
    return AnaliseCorpo(
      tipo: TipoCorpo.cloudflare,
      codigo: cod == null ? null : 'CLOUDFLARE_$cod',
      titulo: titulo,
      textoInicio: inicio,
    );
  }

  if (s.startsWith('<?xml') || baixo.startsWith('<tv')) {
    return AnaliseCorpo(tipo: TipoCorpo.xml, textoInicio: inicio);
  }
  if (c0 == '<' || baixo.contains('<html') || baixo.contains('<body')) {
    // Outros painéis com o mesmo padrão de código em <h2>.
    final codigo = _reH2.firstMatch(s)?.group(1)?.trim();
    final codigoOk = codigo != null && RegExp(r'^[A-Z0-9_]{4,}$').hasMatch(codigo) ? codigo : null;
    return AnaliseCorpo(
      tipo: TipoCorpo.html,
      titulo: titulo,
      codigo: codigoOk,
      descricao: codigoOk == null ? null : _reP.firstMatch(s)?.group(1)?.trim(),
      textoInicio: inicio,
    );
  }
  // JSON com lixo antes (aviso de PHP, por exemplo).
  final j = decodificarJsonTolerante(s);
  if (j != null) return AnaliseCorpo(tipo: TipoCorpo.json, json: j, textoInicio: inicio);
  return AnaliseCorpo(tipo: TipoCorpo.outro, textoInicio: inicio);
}

/// JSON tolerante: BOM, espaços e lixo antes/depois. `null` se não for JSON.
Object? decodificarJsonTolerante(String texto) {
  final s = texto.replaceFirst('﻿', '').trim();
  if (s.isEmpty) return null;
  try {
    return jsonDecode(s);
  } catch (_) {}
  final i = s.indexOf(RegExp(r'[\{\[]'));
  final f = s.lastIndexOf(RegExp(r'[\}\]]'));
  if (i >= 0 && f > i) {
    try {
      return jsonDecode(s.substring(i, f + 1));
    } catch (_) {}
  }
  return null;
}

/// Esconde usuário e senha em qualquer texto (relatórios e logs).
///
/// Ex.: `5848123414` → `5848****14`; senha → `********`.
String mascarar(String texto, {String? usuario, String? senha}) {
  var t = texto;
  void troca(String? valor, String Function(String) mascara) {
    if (valor == null || valor.isEmpty) return;
    final m = mascara(valor);
    for (final forma in {
      valor,
      Uri.encodeComponent(valor),
      Uri.encodeQueryComponent(valor),
    }) {
      if (forma.isNotEmpty) t = t.replaceAll(forma, m);
    }
  }

  // Senha primeiro (pode conter o usuário).
  troca(senha, (_) => '********');
  troca(usuario, mascararUsuario);
  // Qualquer username=/password= que tenha sobrado.
  t = t.replaceAllMapped(
    RegExp(r'(password=)[^&\s"]+', caseSensitive: false),
    (m) => '${m.group(1)}********',
  );
  return t;
}

String mascararUsuario(String u) {
  if (u.length <= 4) return '****';
  if (u.length <= 6) return '${u.substring(0, 2)}****';
  return '${u.substring(0, 4)}****${u.substring(u.length - 2)}';
}
