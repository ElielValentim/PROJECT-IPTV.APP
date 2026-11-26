import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/iptv/m3u_parser.dart';
import 'package:vnexus_tv/data/iptv/net/analise_resposta.dart';
import 'package:vnexus_tv/data/iptv/net/http_lista.dart';
import 'package:vnexus_tv/data/iptv/net/m3u_net.dart';
import 'package:vnexus_tv/data/iptv/net/xtream_net.dart';

const _login = '{"user_info":{"username":"u","auth":1,"status":"Active","exp_date":"1893456000",'
    '"active_cons":"0","max_connections":"1"},"server_info":{"url":"srv.com","port":"8080",'
    '"https_port":"8443","server_protocol":"http"}}';

String _xui(String codigo, [String p = 'Descrição.']) =>
    '<html><head><title>XUI.one - Debug Mode</title></head><body><div id="notfound">'
    '<h1>XUI.ONE</h1><h2>$codigo</h2><p>$p</p></div></body></html>';

/// Servidor HTTP local para simular painéis.
Future<HttpServer> _servidor(Future<void> Function(HttpRequest r) h) async {
  final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  s.listen((r) async {
    try {
      await h(r);
    } catch (_) {}
  });
  return s;
}

void main() {
  group('Leitura da resposta (sem confiar no Content-Type)', () {
    test('JSON servido como text/html', () {
      final a = analisarCorpo(utf8.encode(_login), cabecalhos: {'content-type': 'text/html; charset=UTF-8'});
      expect(a.tipo, TipoCorpo.json);
      expect(validarLogin(a).status, 'Active');
    });

    test('JSON com BOM e com espaços antes', () {
      expect(analisarTexto('﻿$_login').tipo, TipoCorpo.json);
      expect(analisarTexto('  \n\t $_login').tipo, TipoCorpo.json);
      expect(analisarCorpo([0xEF, 0xBB, 0xBF, ...utf8.encode(_login)]).tipo, TipoCorpo.json);
    });

    test('gzip sem cabeçalho Content-Encoding', () {
      final a = analisarCorpo(gzip.encode(utf8.encode(_login)));
      expect(a.tipo, TipoCorpo.json);
    });

    test('XUI.one Debug Mode: extrai código e descrição', () {
      final a = analisarTexto(_xui('INVALID_CREDENTIALS', 'Username or password is invalid.'));
      expect(a.tipo, TipoCorpo.xuiDebug);
      expect(a.codigo, 'INVALID_CREDENTIALS');
      final e = erroDoCorpo(a, 200);
      expect(e.codigo, 'INVALID_CREDENTIALS');
      expect(e.mensagem, contains('Usuário ou senha incorretos'));
      expect(e.podeTentarOutroUa, isFalse);

      final ua = erroDoCorpo(analisarTexto(_xui('BLOCKED_USER_AGENT')), 200);
      expect(ua.podeTentarOutroUa, isTrue);
      expect(ua.mensagem, contains('User-Agent'));
      expect(erroDoCorpo(analisarTexto(_xui('BLOCKED_ASN')), 200).mensagem, contains('operadora'));
      expect(erroDoCorpo(analisarTexto(_xui('NOT_IN_ALLOWED_COUNTRY')), 200).mensagem, contains('país'));
      expect(erroDoCorpo(analisarTexto(_xui('EXPIRED')), 200).mensagem, contains('vencida'));
      expect(erroDoCorpo(analisarTexto(_xui('ALGO_NOVO')), 200).codigo, 'ALGO_NOVO');
    });

    test('página do Cloudflare', () {
      const html = '<!DOCTYPE html><html><head><title>Just a moment...</title></head>'
          '<body>Checking your browser</body></html>';
      final a = analisarTexto(html, cabecalhos: {'cf-ray': 'abc', 'server': 'cloudflare'});
      expect(a.tipo, TipoCorpo.cloudflare);
      final e = erroDoCorpo(a, 403);
      expect(e.mensagem, contains('Cloudflare'));
      expect(e.podeTentarOutroUa, isTrue);
    });

    test('corpo vazio com status 200', () {
      final a = analisarCorpo(const []);
      expect(a.tipo, TipoCorpo.vazio);
      final e = erroDoCorpo(a, 200);
      expect(e.codigo, 'EMPTY_BODY');
      expect(e.podeTentarOutroUa, isTrue);
    });

    test('outra página HTML mostra o título', () {
      final e = erroDoCorpo(analisarTexto('<html><title>Meu Blog</title><body>oi</body></html>'), 200);
      expect(e.mensagem, contains('Meu Blog'));
    });
  });

  group('Validação do login Xtream', () {
    test('auth: 0', () {
      final e = _erro(() => validarLogin(analisarTexto('{"user_info":{"auth":0}}')));
      expect(e.codigo, 'AUTH_0');
      expect(e.mensagem, contains('Usuário ou senha incorretos'));
    });

    test('status Expired com exp_date', () {
      final e = _erro(
        () => validarLogin(analisarTexto('{"user_info":{"auth":1,"status":"Expired","exp_date":"1700000000"}}')),
      );
      expect(e.codigo, 'EXPIRED');
      expect(e.mensagem, contains('vencida'));
      expect(e.mensagem, contains('2023'));
    });

    test('conexões no limite não bloqueia o login', () {
      final c = validarLogin(
        analisarTexto('{"user_info":{"auth":"1","status":"Active","active_cons":"2","max_connections":"2"}}'),
      );
      expect(c.emUsoNoLimite, isTrue);
    });
  });

  group('Entrada do usuário', () {
    test('servidor com /player_api.php, barra final, espaço e query', () {
      String n(String s) => EntradaXtream.normalizarServidor(s);
      expect(n('  srv.com:8080/player_api.php?username=a&password=b '), 'http://srv.com:8080');
      expect(n('http://srv.com/'), 'http://srv.com');
      expect(n('HTTPS://Srv.com:8443/c/'), 'https://srv.com:8443');
      expect(n('srv.com/index.php'), 'http://srv.com');
      expect(n('srv.com/get.php?type=m3u'), 'http://srv.com');
      expect(n('srv.com/painel/'), 'http://srv.com/painel');
    });

    test('espaços invisíveis no usuário e na senha', () {
      final e = EntradaXtream.interpretar(servidor: ' srv.com ', usuario: ' joao ', senha: 'abc\t ');
      expect(e.usuario, 'joao');
      expect(e.senha, 'abc');
      expect(e.servidor, 'http://srv.com');
    });

    test('URL get.php colada no campo servidor', () {
      final e = EntradaXtream.interpretar(
        servidor: 'http://srv.com:8080/get.php?username=joao&password=s%40%23%26%2B&type=m3u_plus&output=ts',
        usuario: '',
        senha: '',
      );
      expect(e.servidor, 'http://srv.com:8080');
      expect(e.usuario, 'joao');
      expect(e.senha, 's@#&+');
      expect(EntradaXtream.extrairDeUrl('http://srv.com/lista.m3u'), isNull);
    });

    test('senha com @#&+ é codificada na URL', () {
      const s = SessaoXtream(base: 'http://srv.com', usuario: 'jo ão', senha: 'a@b#c&d+e%', userAgent: '');
      final u = s.api({'action': 'get_live_categories'});
      expect(u.queryParameters['password'], 'a@b#c&d+e%');
      expect(u.toString(), isNot(contains('a@b#c&d+e%')));
      expect(u.toString(), contains('action=get_live_categories'));
    });

    test('máscara de usuário e senha', () {
      final t = mascarar('http://x/player_api.php?username=5848123414&password=s%40nha', usuario: '5848123414', senha: 's@nha');
      expect(t, contains('5848****14'));
      expect(t, isNot(contains('s%40nha')));
      expect(t, isNot(contains('5848123414')));
    });
  });

  group('Rede com servidor simulado', () {
    test('redirecionamento http → outra porta, mantendo o User-Agent', () async {
      final destino = await _servidor((r) async {
        final ua = r.headers.value('user-agent');
        r.response.headers.contentType = ContentType.html; // JSON como text/html
        r.response.write(ua == UserAgents.smarters ? _login : '');
        await r.response.close();
      });
      final origem = await _servidor((r) async {
        r.response.statusCode = 302;
        r.response.headers.set('location', 'http://127.0.0.1:${destino.port}${r.uri}');
        await r.response.close();
      });
      final x = XtreamNet(versaoApp: '1.0.0');
      final res = await x.conectar(
        EntradaXtream.interpretar(servidor: '127.0.0.1:${origem.port}', usuario: 'u', senha: 'p@#&+'),
      );
      // O UA do app recebe corpo vazio; o do Smarters funciona.
      expect(res.sessao.userAgent, UserAgents.smarters);
      expect(res.sessao.base, 'http://127.0.0.1:${destino.port}');
      expect(res.passos.where((p) => p.contains('redirecionamento')), isNotEmpty);
      await origem.close(force: true);
      await destino.close(force: true);
    });

    test('credenciais inválidas param na primeira tentativa (evita ban por flood)', () async {
      var chamadas = 0;
      final s = await _servidor((r) async {
        chamadas++;
        r.response.write(_xui('INVALID_CREDENTIALS'));
        await r.response.close();
      });
      final x = XtreamNet(versaoApp: '1.0.0');
      final e = await _erroAsync(
        () => x.conectar(EntradaXtream.interpretar(servidor: '127.0.0.1:${s.port}', usuario: 'u', senha: 'p')),
      );
      expect(e.codigo, 'INVALID_CREDENTIALS');
      expect(chamadas, 1);
      await s.close(force: true);
    });

    test('todos os User-Agents com corpo vazio', () async {
      final s = await _servidor((r) async => r.response.close());
      final e = await _erroAsync(
        () => XtreamNet(versaoApp: '1.0.0')
            .conectar(EntradaXtream.interpretar(servidor: '127.0.0.1:${s.port}', usuario: 'u', senha: 'p')),
      );
      expect(e.codigo, 'EMPTY_BODY');
      expect(e.mensagem, contains('recusados'));
      await s.close(force: true);
    });

    test('porta fechada', () async {
      final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final porta = s.port;
      await s.close();
      final e = await _erroAsync(
        () => XtreamNet(versaoApp: '1.0.0')
            .conectar(EntradaXtream.interpretar(servidor: '127.0.0.1:$porta', usuario: 'u', senha: 'p')),
      );
      expect(e.codigo, 'CONNECTION_REFUSED');
    });

    test('ação grande baixada em arquivo e mapeada em Isolate', () async {
      final itens = List.generate(5000, (i) => {'stream_id': i, 'name': 'Canal $i'});
      final s = await _servidor((r) async {
        r.response.headers.contentType = ContentType.html;
        r.response.write(r.uri.queryParameters['action'] == null ? _login : jsonEncode(itens));
        await r.response.close();
      });
      final x = XtreamNet(versaoApp: '1.0.0');
      final login = await x.conectar(EntradaXtream.interpretar(servidor: '127.0.0.1:${s.port}', usuario: 'u', senha: 'p'));
      final n = await x.acaoMapeada(login.sessao, 'get_live_streams', _contar);
      expect(n, 5000);
      await s.close(force: true);
    });
  });

  group('M3U', () {
    test('download cai no meio e continua por Range', () async {
      final b = StringBuffer('#EXTM3U\n');
      for (var i = 0; i < 3000; i++) {
        b.writeln('#EXTINF:-1 group-title="Canais",Canal $i\nhttp://x/$i.ts');
      }
      final tudo = utf8.encode(b.toString());
      var pedidos = 0;
      final s = await _servidor((r) async {
        pedidos++;
        final range = r.headers.value('range');
        if (range == null) {
          r.response.headers.set('accept-ranges', 'bytes');
          r.response.contentLength = tudo.length;
          final sock = await r.response.detachSocket(writeHeaders: true);
          sock.add(tudo.sublist(0, tudo.length ~/ 2));
          await sock.flush();
          sock.destroy(); // queda no meio
          return;
        }
        final ini = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
        r.response.statusCode = 206;
        r.response.headers.set('content-range', 'bytes $ini-${tudo.length - 1}/${tudo.length}');
        r.response.add(tudo.sublist(ini));
        await r.response.close();
      });
      final dir = await Directory.systemTemp.createTemp('dl');
      final destino = '${dir.path}/l.m3u';
      final res = await M3uNet(versaoApp: '1.0.0').baixar('http://127.0.0.1:${s.port}/get.php', destino);
      expect(res.incompleta, isFalse);
      expect(File(destino).readAsBytesSync(), tudo);
      expect(pedidos, 2);
      expect(res.passos.where((p) => p.contains('continuando do byte')), isNotEmpty);
      await s.close(force: true);
      await dir.delete(recursive: true);
    });

    test('M3U truncado no meio: o que veio é aproveitado', () async {
      final b = StringBuffer('#EXTM3U\n');
      for (var i = 0; i < 300; i++) {
        b.writeln('#EXTINF:-1 group-title="Canais",Canal $i\nhttp://x/$i.ts');
      }
      b.write('#EXTINF:-1 group-title="Canais",Canal cort');
      final dir = await Directory.systemTemp.createTemp('m3u');
      final f = File('${dir.path}/l.m3u')..writeAsStringSync(b.toString());
      final cat = M3uParser.lerArquivo(f.path);
      expect((await cat).canais.length, 300);
      await dir.delete(recursive: true);
    });
  });
}

int _contar(Object? json) => json is List ? json.length : 0;

ErroLista _erro(void Function() f) {
  try {
    f();
  } on ErroLista catch (e) {
    return e;
  }
  fail('esperava ErroLista');
}

Future<ErroLista> _erroAsync(Future<Object?> Function() f) async {
  try {
    await f();
  } on ErroLista catch (e) {
    return e;
  }
  fail('esperava ErroLista');
}
