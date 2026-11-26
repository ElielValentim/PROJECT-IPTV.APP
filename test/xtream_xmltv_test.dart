import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/utils/texto.dart';
import 'package:vnexus_tv/data/iptv/xmltv_parser.dart';
import 'package:vnexus_tv/data/iptv/xtream_client.dart';

void main() {
  group('Xtream', () {
    test('normaliza o servidor (http, porta, barra, URL completa)', () {
      String n(String s) => XtreamCredenciais.normalizarServidor(s);
      expect(n('servidor.com:8080'), 'http://servidor.com:8080');
      expect(n('http://servidor.com:8080/'), 'http://servidor.com:8080');
      expect(n('https://srv.com/player_api.php?username=a&password=b'), 'https://srv.com');
      expect(n('http://srv.com:8000/get.php?username=a'), 'http://srv.com:8000');
      expect(n('  srv.com/painel/  '), 'http://srv.com/painel');
    });

    test('JSON com sujeira e BOM é decodificado', () {
      final d = decodificarJsonTolerante('﻿  aviso php\n[{"stream_id":1}] lixo');
      expect(d, isA<List>());
    });

    test('canais com tipos misturados (número como texto, null, vazio)', () {
      final canais = XtreamClient.mapearCanais(jsonDecode('''
[
  {"num": "7", "name": "Canal Sete", "stream_id": 77, "stream_icon": "", "epg_channel_id": null, "category_id": "3"},
  {"num": 8, "name": null, "stream_id": "88", "stream_icon": "http://x/l.png", "epg_channel_id": "oito.br", "category_id": 4, "tv_archive": "1"},
  {"name": "Sem id"},
  "lixo"
]'''));
      expect(canais, hasLength(2));
      expect(canais[0].numero, 7);
      expect(canais[0].id, '77');
      expect(canais[0].logo, isNull);
      expect(canais[0].epgId, isNull);
      expect(canais[1].nome, 'Canal 88');
      expect(canais[1].categoriaId, '4');
      expect(canais[1].catchup, 'xc');
    });

    test('lista no formato de mapa {"0": {...}} também funciona', () {
      final filmes = XtreamClient.mapearFilmes({
        '0': {'stream_id': '5', 'name': 'Filme A', 'rating': '7,5', 'container_extension': 'mkv', 'added': '1700000000'},
        '1': {'stream_id': 6, 'name': 'Filme B', 'rating': null, 'year': '2021'},
      });
      expect(filmes.map((f) => f.id), ['5', '6']);
      expect(filmes[0].nota, 7.5);
      expect(filmes[0].extensao, 'mkv');
      expect(filmes[0].adicionadoEm, 1700000000);
      expect(filmes[1].ano, 2021);
      expect(filmes[1].extensao, 'mp4');
    });

    test('séries com campos faltando', () {
      final s = XtreamClient.mapearSeries([
        {'series_id': 10, 'name': 'Série X', 'cover': 'http://c/x.jpg', 'releaseDate': '2019-05-01', 'rating': 8},
        {'series_id': null},
      ]);
      expect(s, hasLength(1));
      expect(s.first.ano, 2019);
      expect(s.first.nota, 8.0);
    });

    test('URLs de reprodução com usuário e senha codificados', () {
      final x = XtreamClient(XtreamCredenciais(servidor: 'srv.com:8080', usuario: 'joão', senha: 'a/b'));
      expect(x.urlAoVivo('1'), 'http://srv.com:8080/live/jo%C3%A3o/a%2Fb/1.ts');
      expect(x.urlAoVivo('1', formato: 'm3u8'), endsWith('/1.m3u8'));
      expect(x.urlFilme('2', 'mkv'), 'http://srv.com:8080/movie/jo%C3%A3o/a%2Fb/2.mkv');
      expect(x.urlEpisodio('3', null), endsWith('/series/jo%C3%A3o/a%2Fb/3.mp4'));
    });

    test('página de erro do XUI.one (debug mode) vira mensagem clara', () {
      const pagina = '<html><head><title>XUI.one - Debug Mode</title></head><body>'
          '<div id="notfound"><h1>XUI.ONE</h1><h2>INVALID_CREDENTIALS</h2>'
          '<p>Username or password is invalid.</p></div></body></html>';
      final e = erroDoPainel(pagina)!;
      expect(e.mensagem, contains('recusou o usuário ou a senha'));
      expect(e.mensagem, contains('INVALID_CREDENTIALS'));
      expect(erroDoPainel(pagina.replaceAll('INVALID_CREDENTIALS', 'BLOCKED_USER_AGENT'))!.mensagem,
          contains('user-agent'));
      expect(erroDoPainel(pagina.replaceAll('INVALID_CREDENTIALS', 'EXPIRED'))!.mensagem, contains('vencida'));
      expect(erroDoPainel('<html><body>Bem-vindo</body></html>')!.mensagem, contains('página'));
    });

    test('JSON válido do Xtream não é tratado como erro', () {
      expect(erroDoPainel('{"user_info":{"auth":1,"status":"Active"}}'), isNull);
      expect(erroDoPainel('[{"stream_id":1}]'), isNull);
      expect(erroDoPainel('#EXTM3U'), isNull);
    });

    test('texto do EPG curto em base64', () {
      expect(decodificarTalvezBase64(base64.encode(utf8.encode('Jornal da Noite'))), 'Jornal da Noite');
      expect(decodificarTalvezBase64('Texto normal'), 'Texto normal');
    });
  });

  group('XMLTV', () {
    const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<tv>
  <channel id="Nexus.News"><display-name>Nexus Notícias</display-name></channel>
  <channel id="aurora"><display-name>Aurora Esportes HD</display-name></channel>
  <programme start="20261125120000 -0300" stop="20261125130000 -0300" channel="Nexus.News">
    <title lang="pt">Jornal do Meio-Dia</title>
    <desc>Notícias &amp; mais</desc>
  </programme>
  <programme start="20261125130000 -0300" stop="20261125140000 -0300" channel="Nexus.News">
    <title><![CDATA[Tarde Livre]]></title>
  </programme>
  <programme start="20261120000000 +0000" stop="20261120010000 +0000" channel="aurora">
    <title>Antigo demais</title>
  </programme>
</tv>''';

    final ini = DateTime.utc(2026, 11, 25, 9);
    final fim = DateTime.utc(2026, 11, 26, 9);

    test('lê programas na janela, converte o fuso para UTC e liga por id', () async {
      final r = await XmltvParser.lerBytes(utf8.encode(xml), inicioJanela: ini, fimJanela: fim);
      expect(r.programas, hasLength(2));
      final p = r.programas.first;
      expect(p.canalId, 'nexus.news');
      expect(p.inicio, DateTime.utc(2026, 11, 25, 15));
      expect(p.fim, DateTime.utc(2026, 11, 25, 16));
      expect(p.titulo, 'Jornal do Meio-Dia');
      expect(p.descricao, 'Notícias & mais');
      expect(r.programas[1].titulo, 'Tarde Livre');
      expect(r.canaisPorNome[normalizar('Aurora Esportes HD')], 'aurora');
    });

    test('ajuste de fuso do usuário', () async {
      final r = await XmltvParser.lerBytes(utf8.encode(xml), inicioJanela: ini, fimJanela: fim, ajusteHoras: -2);
      expect(r.programas.first.inicio, DateTime.utc(2026, 11, 25, 13));
    });

    test('arquivo .gz é descompactado', () async {
      final gz = gzip.encode(utf8.encode(xml));
      final r = await XmltvParser.lerBytes(gz, inicioJanela: ini, fimJanela: fim);
      expect(r.programas, hasLength(2));

      final dir = await Directory.systemTemp.createTemp('epg');
      final f = File('${dir.path}/guia.xml.gz')..writeAsBytesSync(gz);
      final r2 = await XmltvParser.lerArquivo(f.path, inicioJanela: ini, fimJanela: fim);
      expect(r2.programas, hasLength(2));
      await dir.delete(recursive: true);
    });

    test('data inválida é ignorada sem quebrar', () async {
      const ruim = '<tv><programme start="xx" stop="yy" channel="a"><title>X</title></programme></tv>';
      final r = await XmltvParser.lerBytes(utf8.encode(ruim), inicioJanela: ini, fimJanela: fim);
      expect(r.programas, isEmpty);
    });
  });

  group('Texto', () {
    test('normaliza acentos e maiúsculas', () {
      expect(normalizar('  Órbita   KIDS Ação '), 'orbita kids acao');
    });
    test('hash estável e diferente para entradas diferentes', () {
      expect(hashEstavel('a'), hashEstavel('a'));
      expect(hashEstavel('a'), isNot(hashEstavel('b')));
      expect(hashEstavel('abc').length, 16);
    });
  });
}
