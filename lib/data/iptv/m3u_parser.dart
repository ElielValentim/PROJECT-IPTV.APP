import 'dart:convert';
import 'dart:io';

import '../../core/utils/texto.dart';
import 'classificador.dart';
import 'modelos.dart';

/// Parser próprio de listas M3U/M3U8, linha a linha, para listas gigantes.
///
/// Uso típico (fora da thread de interface):
/// `await Isolate.run(() => M3uParser.lerArquivo(caminho))`.
class M3uParser {
  M3uParser();

  static final _reAtributo = RegExp(r'([A-Za-z0-9_\-]+)\s*=\s*"([^"]*)"');
  static const _semCategoria = 'Sem categoria';

  // Estado da linha #EXTINF pendente.
  Map<String, String>? _attrs;
  String? _titulo;
  String? _grupoExtgrp;
  String? _userAgent;
  String? _referrer;

  String? _epgUrl;
  int _ignoradas = 0;
  int _ordem = 0;

  final _categorias = <String, CategoriaItem>{}; // chave: tipo|nome
  final _canais = <CanalItem>[];
  final _filmes = <FilmeItem>[];
  final _series = <String, SerieItem>{}; // chave: nome normalizado
  final _episodios = <EpisodioItem>[];
  final _contagemEpisodios = <String, int>{};
  final _idsUsados = <String>{};

  /// Processa uma linha da lista.
  void linha(String bruta) {
    var l = bruta.trim();
    if (l.startsWith('﻿')) l = l.substring(1).trim(); // BOM
    if (l.isEmpty) return;
    if (l.startsWith('#')) {
      _diretiva(l);
      return;
    }
    // Linha de URL
    if (_attrs == null) {
      _ignoradas++; // URL sem #EXTINF
      return;
    }
    if (!l.contains('://') && !l.startsWith('rtmp') && !l.startsWith('udp')) {
      _ignoradas++;
      _limpar();
      return;
    }
    try {
      _adicionar(l);
    } catch (_) {
      _ignoradas++;
    }
    _limpar();
  }

  void _diretiva(String l) {
    final maiuscula = l.length > 12 ? l.substring(0, 12).toUpperCase() : l.toUpperCase();
    if (maiuscula.startsWith('#EXTM3U')) {
      final a = _atributos(l);
      final epg = a['url-tvg'] ?? a['x-tvg-url'] ?? a['tvg-url'];
      if (epg != null && epg.trim().isNotEmpty) {
        _epgUrl = epg.split(',').first.trim();
      }
    } else if (maiuscula.startsWith('#EXTINF')) {
      if (_attrs != null) _ignoradas++; // #EXTINF anterior ficou sem URL
      _limpar();
      final conteudo = l.substring(l.indexOf(':') + 1);
      _attrs = _atributos(conteudo);
      _titulo = _tituloDepoisDaVirgula(conteudo);
    } else if (maiuscula.startsWith('#EXTGRP')) {
      _grupoExtgrp = l.substring(l.indexOf(':') + 1).trim();
    } else if (maiuscula.startsWith('#EXTVLCOPT')) {
      final op = l.substring(l.indexOf(':') + 1);
      final igual = op.indexOf('=');
      if (igual > 0) {
        final chave = op.substring(0, igual).trim().toLowerCase();
        final valor = op.substring(igual + 1).trim();
        if (chave == 'http-user-agent') _userAgent = valor;
        if (chave == 'http-referrer' || chave == 'http-referer') _referrer = valor;
      }
    }
  }

  static Map<String, String> _atributos(String s) {
    final m = <String, String>{};
    for (final a in _reAtributo.allMatches(s)) {
      m[a.group(1)!.toLowerCase()] = a.group(2)!.trim();
    }
    return m;
  }

  /// Nome do item: o texto depois da primeira vírgula fora de aspas.
  static String _tituloDepoisDaVirgula(String s) {
    var aspas = false;
    for (var i = 0; i < s.length; i++) {
      final c = s.codeUnitAt(i);
      if (c == 0x22) {
        aspas = !aspas;
      } else if (c == 0x2C && !aspas) {
        return s.substring(i + 1).trim();
      }
    }
    return '';
  }

  void _limpar() {
    _attrs = null;
    _titulo = null;
    _grupoExtgrp = null;
    _userAgent = null;
    _referrer = null;
  }

  String _idUnico(String base) {
    var id = hashEstavel(base);
    var n = 1;
    while (!_idsUsados.add(id)) {
      id = hashEstavel('$base#${n++}');
    }
    return id;
  }

  String _categoria(TipoConteudo tipo, String? nome) {
    final n = (nome == null || nome.trim().isEmpty) ? _semCategoria : nome.trim();
    final chave = '${tipo.codigo}|$n';
    _categorias.putIfAbsent(
      chave,
      () => CategoriaItem(tipo: tipo, id: n, nome: n, ordem: _categorias.length),
    );
    return n;
  }

  void _adicionar(String url) {
    final a = _attrs!;
    var nome = _titulo ?? '';
    if (nome.isEmpty) nome = a['tvg-name'] ?? '';
    if (nome.isEmpty) {
      _ignoradas++;
      return;
    }
    final grupo = a['group-title'] ?? _grupoExtgrp;
    final logo = a['tvg-logo'];
    final tipo = Classificador.classificar(url: url, nome: nome, grupo: grupo);
    final ordem = _ordem++;

    switch (tipo) {
      case TipoItemM3u.aoVivo:
        _canais.add(
          CanalItem(
            id: _idUnico('live|$url|$nome'),
            nome: nome,
            categoriaId: _categoria(TipoConteudo.aoVivo, grupo),
            numero: int.tryParse(a['tvg-chno'] ?? ''),
            logo: _vazioNulo(logo),
            epgId: _vazioNulo(a['tvg-id']),
            url: url,
            userAgent: _userAgent ?? _vazioNulo(a['user-agent']),
            referrer: _referrer,
            catchup: _vazioNulo(a['catchup']),
            catchupFonte: _vazioNulo(a['catchup-source']),
            ordem: ordem,
          ),
        );
      case TipoItemM3u.filme:
        _filmes.add(
          FilmeItem(
            id: _idUnico('movie|$url|$nome'),
            nome: nome,
            categoriaId: _categoria(TipoConteudo.filme, grupo),
            capa: _vazioNulo(logo),
            ano: Classificador.extrairAno(nome),
            extensao: Classificador.extensao(url),
            url: url,
            ordem: ordem,
          ),
        );
      case TipoItemM3u.episodio:
        final info = Classificador.extrairEpisodio(nome);
        final nomeSerie = info?.serie ?? nome;
        final chave = normalizar(nomeSerie);
        final catId = _categoria(TipoConteudo.serie, grupo);
        final serie = _series.putIfAbsent(
          chave,
          () => SerieItem(
            id: hashEstavel('series|$chave'),
            nome: nomeSerie,
            categoriaId: catId,
            capa: _vazioNulo(logo),
            ano: Classificador.extrairAno(nomeSerie),
            ordem: ordem,
          ),
        );
        final seq = (_contagemEpisodios[chave] ?? 0) + 1;
        _contagemEpisodios[chave] = seq;
        _episodios.add(
          EpisodioItem(
            id: _idUnico('ep|$url|$nome'),
            serieId: serie.id,
            temporada: info?.temporada ?? 1,
            numero: info?.episodio ?? seq,
            titulo: nome,
            url: url,
            capa: _vazioNulo(logo),
            extensao: Classificador.extensao(url),
          ),
        );
    }
  }

  static String? _vazioNulo(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

  /// Termina a leitura e devolve o catálogo.
  Catalogo finalizar() {
    if (_attrs != null) _ignoradas++;
    // Canais sem número recebem a sequência (para digitar no controle).
    final usados = _canais.map((c) => c.numero).whereType<int>().toSet();
    var proximo = 1;
    final canais = <CanalItem>[];
    for (final c in _canais) {
      if (c.numero != null) {
        canais.add(c);
        continue;
      }
      while (usados.contains(proximo)) {
        proximo++;
      }
      usados.add(proximo);
      canais.add(
        CanalItem(
          id: c.id,
          nome: c.nome,
          categoriaId: c.categoriaId,
          numero: proximo,
          logo: c.logo,
          epgId: c.epgId,
          url: c.url,
          userAgent: c.userAgent,
          referrer: c.referrer,
          catchup: c.catchup,
          catchupFonte: c.catchupFonte,
          ordem: c.ordem,
        ),
      );
    }
    return Catalogo(
      categorias: _categorias.values.toList(),
      canais: canais,
      filmes: _filmes,
      series: _series.values.toList(),
      episodios: _episodios,
      epgUrl: _epgUrl,
      ignoradas: _ignoradas,
    );
  }

  // ---------------------------------------------------------------------
  // Entradas
  // ---------------------------------------------------------------------

  static Catalogo lerTexto(String texto) {
    final p = M3uParser();
    for (final l in const LineSplitter().convert(texto)) {
      p.linha(l);
    }
    return p.finalizar();
  }

  static Future<Catalogo> lerLinhas(Stream<String> linhas) async {
    final p = M3uParser();
    await for (final l in linhas) {
      p.linha(l);
    }
    return p.finalizar();
  }

  /// Lê um arquivo em fluxo (sem carregar tudo na memória como uma string só).
  static Future<Catalogo> lerArquivo(String caminho) {
    final linhas = File(caminho)
        .openRead()
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter());
    return lerLinhas(linhas);
  }

  /// O conteúdo parece uma lista M3U?
  static bool pareceM3u(String inicio) {
    final s = inicio.trimLeft().replaceFirst('﻿', '');
    return s.startsWith('#EXTM3U') || s.contains('#EXTINF');
  }
}
