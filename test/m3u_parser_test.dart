import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/iptv/classificador.dart';
import 'package:vnexus_tv/data/iptv/m3u_parser.dart';

void main() {
  group('Parser M3U', () {
    test('lê a lista de demonstração (canais, filmes e episódios)', () async {
      final c = await M3uParser.lerArquivo('test/fixtures/lista_demo.m3u');
      expect(c.canais.length, 5);
      expect(c.filmes.length, 4);
      expect(c.series.length, 2);
      expect(c.episodios.length, 5);
      expect(c.ignoradas, 0);
      expect(c.epgUrl, 'https://exemplo.invalid/epg-demo.xml');
    });

    test('atributos com aspas e vírgula no nome', () {
      final c = M3uParser.lerTexto('''
#EXTM3U
#EXTINF:-1 tvg-id="prisma" tvg-name="Prisma, Música" tvg-logo="http://x/logo.png" group-title="Música, Shows" tvg-chno="42",Prisma Música, Clipes & Shows
http://exemplo.invalid/live/1.ts
''');
      expect(c.canais, hasLength(1));
      final canal = c.canais.first;
      expect(canal.nome, 'Prisma Música, Clipes & Shows');
      expect(canal.epgId, 'prisma');
      expect(canal.logo, 'http://x/logo.png');
      expect(canal.categoriaId, 'Música, Shows');
      expect(canal.numero, 42);
    });

    test('lista quebrada: ignora linhas ruins e conta quantas', () {
      final c = M3uParser.lerTexto('''
#EXTM3U
#EXTINF:-1 group-title="A",Canal sem URL
#EXTINF:-1 group-title="A",Canal OK
http://exemplo.invalid/ok.m3u8
http://exemplo.invalid/url-solta.ts
#EXTINF:-1,Canal com URL inválida
isto-nao-e-url
#EXTINF:-1 group-title="B",Último sem URL
''');
      expect(c.canais.map((e) => e.nome), ['Canal OK']);
      expect(c.ignoradas, 4);
    });

    test('séries S01E01, T01E02 e 1x03 agrupadas por série e temporada', () {
      final c = M3uParser.lerTexto('''
#EXTM3U
#EXTINF:-1 group-title="Séries",Minha Série S01E01
http://exemplo.invalid/a.mp4
#EXTINF:-1 group-title="Séries",Minha Série T01E02
http://exemplo.invalid/b.mp4
#EXTINF:-1 group-title="Séries",Minha Série 2x03
http://exemplo.invalid/c.mkv
''');
      expect(c.series, hasLength(1));
      expect(c.series.first.nome, 'Minha Série');
      final eps = c.episodios.map((e) => (e.temporada, e.numero)).toList();
      expect(eps, [(1, 1), (1, 2), (2, 3)]);
    });

    test('EXTVLCOPT e EXTGRP', () {
      final c = M3uParser.lerTexto('''
#EXTM3U url-tvg="http://epg.invalid/guia.xml.gz"
#EXTINF:-1,Canal Especial
#EXTGRP:Especiais
#EXTVLCOPT:http-user-agent=MeuPlayer/1.0
#EXTVLCOPT:http-referrer=http://site.invalid/
http://exemplo.invalid/esp.m3u8
''');
      final canal = c.canais.single;
      expect(canal.categoriaId, 'Especiais');
      expect(canal.userAgent, 'MeuPlayer/1.0');
      expect(canal.referrer, 'http://site.invalid/');
      expect(c.epgUrl, 'http://epg.invalid/guia.xml.gz');
    });

    test('canais sem número recebem a sequência', () {
      final c = M3uParser.lerTexto('''
#EXTM3U
#EXTINF:-1 tvg-chno="2",B
http://e.invalid/b.ts
#EXTINF:-1,A
http://e.invalid/a.ts
#EXTINF:-1,C
http://e.invalid/c.ts
''');
      expect(c.canais.map((e) => e.numero), [2, 1, 3]);
    });

    test('BOM no início não atrapalha', () {
      final c = M3uParser.lerTexto('﻿#EXTM3U x-tvg-url="http://g.invalid/x.xml"\n#EXTINF:-1,A\nhttp://e.invalid/a.ts\n');
      expect(c.epgUrl, 'http://g.invalid/x.xml');
      expect(c.ignoradas, 0);
    });

    test('lista grande (200 mil linhas) é lida sem travar', () async {
      final dir = await Directory.systemTemp.createTemp('m3u');
      final f = File('${dir.path}/grande.m3u');
      final sink = f.openWrite()..writeln('#EXTM3U');
      for (var i = 0; i < 100000; i++) {
        sink
          ..writeln('#EXTINF:-1 tvg-id="c$i" group-title="Grupo ${i % 50}",Canal $i')
          ..writeln('http://exemplo.invalid/live/u/p/$i.ts');
      }
      await sink.close();
      final sw = Stopwatch()..start();
      final c = await M3uParser.lerArquivo(f.path);
      sw.stop();
      expect(c.canais.length, 100000);
      expect(c.categorias.length, 50);
      expect(sw.elapsed.inSeconds, lessThan(90));
      await dir.delete(recursive: true);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('Classificador', () {
    TipoItemM3u cl(String url, String nome, [String? g]) =>
        Classificador.classificar(url: url, nome: nome, grupo: g);

    test('URL /movie/ é filme e /series/ é episódio', () {
      expect(cl('http://s/movie/u/p/1.mkv', 'X'), TipoItemM3u.filme);
      expect(cl('http://s/series/u/p/2.mp4', 'Y'), TipoItemM3u.episodio);
    });
    test('extensão de vídeo sem padrão de série é filme', () {
      expect(cl('http://s/a/filme.mp4?token=1', 'Filme Legal (2020)'), TipoItemM3u.filme);
    });
    test('nome com SxxEyy é episódio', () {
      expect(cl('http://s/v/ep.mkv', 'Show S02E05'), TipoItemM3u.episodio);
    });
    test('stream .ts/.m3u8 comum é ao vivo', () {
      expect(cl('http://s/live/1.ts', 'Canal 1 HD', 'Esportes'), TipoItemM3u.aoVivo);
      expect(cl('http://s/hls/index.m3u8', 'Notícias 24h'), TipoItemM3u.aoVivo);
    });
    test('group-title com "Filmes" ou "VOD" vira filme', () {
      expect(cl('http://s/x/123', 'Algum Filme', 'VOD | Ação'), TipoItemM3u.filme);
      expect(cl('http://s/x/124.m3u8', 'Outro', 'Filmes Lançamentos'), TipoItemM3u.filme);
    });
    test('extrai série, temporada e episódio', () {
      final e = Classificador.extrairEpisodio('Casa Nova - S03E12 - Título')!;
      expect(e.serie, 'Casa Nova');
      expect(e.temporada, 3);
      expect(e.episodio, 12);
    });
    test('extrai ano do nome', () {
      expect(Classificador.extrairAno('Filme (1999)'), 1999);
      expect(Classificador.extrairAno('Sem ano'), isNull);
    });
  });
}
