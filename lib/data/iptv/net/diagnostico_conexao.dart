import 'dart:async';
import 'dart:io';

import 'analise_resposta.dart';
import 'http_lista.dart';
import 'xtream_net.dart';

/// Um passo do diagnóstico (✅/❌).
class PassoDiagnostico {
  const PassoDiagnostico(this.titulo, {required this.ok, this.detalhe});
  final String titulo;
  final bool ok;
  final String? detalhe;
}

class RelatorioDiagnostico {
  const RelatorioDiagnostico({required this.passos, required this.texto, required this.ok});
  final List<PassoDiagnostico> passos;

  /// Relatório para copiar (usuário e senha já mascarados).
  final String texto;
  final bool ok;
}

/// Versão curta do `tool/diagnostico_lista.dart`, para rodar no aparelho:
/// DNS, conexão, login (User-Agents testados), redirecionamentos e o tipo de
/// resposta/código do servidor.
class DiagnosticoConexao {
  DiagnosticoConexao({ClienteHttpLista? http, required this.versaoApp, required this.rotuloVersao, this.userAgentConfigurado})
    : http = http ?? ClienteHttpLista();

  final ClienteHttpLista http;
  final String versaoApp;

  /// Ex.: `v1.0.1 (build 2)`.
  final String rotuloVersao;
  final String? userAgentConfigurado;

  /// Xtream: [servidor]/[usuario]/[senha]. M3U: [urlM3u].
  Future<RelatorioDiagnostico> executar({
    String? servidor,
    String? usuario,
    String? senha,
    String? urlM3u,
    String? uaPreferido,
  }) async {
    final passos = <PassoDiagnostico>[];
    EntradaXtream? xt;
    Uri? alvo;
    if (urlM3u != null && urlM3u.trim().isNotEmpty) {
      xt = EntradaXtream.extrairDeUrl(urlM3u);
      alvo = Uri.tryParse(urlM3u.trim());
    } else {
      xt = EntradaXtream.interpretar(servidor: servidor ?? '', usuario: usuario ?? '', senha: senha ?? '');
      alvo = Uri.tryParse(xt.servidor);
    }
    final u = xt?.usuario ?? alvo?.queryParameters['username'];
    final s = xt?.senha ?? alvo?.queryParameters['password'];
    String m(String t) => mascarar(t, usuario: u, senha: s);

    void add(String titulo, bool ok, [String? detalhe]) =>
        passos.add(PassoDiagnostico(m(titulo), ok: ok, detalhe: detalhe == null ? null : m(detalhe)));

    if (alvo == null || alvo.host.isEmpty) {
      add('Endereço', false, 'Endereço inválido.');
      return _fim(passos, m);
    }
    final ehHttps = alvo.scheme == 'https';
    final porta = alvo.hasPort ? alvo.port : (ehHttps ? 443 : 80);
    add('Endereço', true, '${alvo.scheme}://${alvo.host}:$porta');

    // DNS
    List<InternetAddress> ips;
    try {
      ips = await InternetAddress.lookup(alvo.host).timeout(const Duration(seconds: 10));
      add('DNS', ips.isNotEmpty, ips.map((e) => e.address).take(3).join(', '));
      if (ips.isEmpty) return _fim(passos, m);
    } catch (e) {
      add('DNS', false, 'Não foi possível encontrar o servidor (${e.runtimeType}). Teste em outra rede (Wi-Fi/4G).');
      return _fim(passos, m);
    }

    // Conexão TCP
    try {
      final sw = Stopwatch()..start();
      final sock = await Socket.connect(alvo.host, porta, timeout: const Duration(seconds: 10));
      sock.destroy();
      add('Conexão na porta $porta', true, '${sw.elapsedMilliseconds} ms');
    } on SocketException catch (e) {
      final f = ClienteHttpLista.classificarSocket(e);
      add('Conexão na porta $porta', false, erroDeRede(f).mensagem);
      return _fim(passos, m);
    } catch (e) {
      add('Conexão na porta $porta', false, '$e');
      return _fim(passos, m);
    }

    if (xt != null && xt.usuario.isNotEmpty) {
      // Login Xtream (mesmo código do app).
      final net = XtreamNet(http: http, versaoApp: versaoApp, userAgentConfigurado: userAgentConfigurado);
      final tentativas = <String>[];
      try {
        final r = await net.conectar(xt, uaPreferido: uaPreferido, registrar: tentativas.add);
        add('User-Agents testados', true, tentativas.join('\n'));
        add('Login no servidor Xtream', true,
            'Conta ${r.conta.status}'
            '${r.conta.expiraEm == null ? '' : ', válida até ${_data(r.conta.expiraEm!)}'}'
            ', conexões ${r.conta.conexoesAtivas ?? '?'}/${r.conta.maxConexoes ?? '?'}'
            '\nEndereço final: ${r.sessao.base}\nUser-Agent: ${UserAgents.rotulo(r.sessao.userAgent)}');
        if (r.aviso != null) add('Conexões em uso', false, r.aviso);
        try {
          final cats = await net.acaoParaJson(r.sessao, 'get_live_categories');
          add('Categorias ao vivo', true, '${cats is List ? cats.length : 0} categorias');
        } on ErroLista catch (e) {
          add('Categorias ao vivo', false, '${e.mensagem} [${e.codigo}]');
        }
      } on ErroLista catch (e) {
        add('User-Agents testados', false, tentativas.join('\n'));
        add('Login no servidor Xtream', false, '${e.mensagem}\nCódigo: ${e.codigo}');
      }
    } else {
      // M3U comum: só o começo da resposta.
      try {
        final r = await http.get(
          alvo,
          userAgent: uaPreferido ?? userAgentConfigurado ?? UserAgents.app(versaoApp),
          timeoutResposta: const Duration(seconds: 90),
          maxBytes: 64 * 1024,
        );
        final a = analisarCorpo(r.bytes, cabecalhos: r.cabecalhos);
        add('Redirecionamentos', true,
            r.redirecionamentos.isEmpty ? 'nenhum' : '${r.redirecionamentos.length} → ${r.urlFinal.replace(query: '')}');
        final ok = a.tipo == TipoCorpo.m3u;
        add('Resposta do servidor', ok,
            'HTTP ${r.status} • ${r.contentType} • ${ok ? 'lista M3U' : a.tipo.name}'
            '${a.codigo == null ? '' : ' • código ${a.codigo}'}${a.titulo == null ? '' : ' • "${a.titulo}"'}'
            '${ok ? '' : '\n${erroDoCorpo(a, r.status).mensagem}'}');
      } on FalhaRede catch (f) {
        add('Resposta do servidor', false, '${erroDeRede(f).mensagem} [${f.tipo.name}]');
      }
    }
    return _fim(passos, m);
  }

  RelatorioDiagnostico _fim(List<PassoDiagnostico> passos, String Function(String) m) {
    final b = StringBuffer()
      ..writeln('Diagnóstico de conexão — VNEXUS TV $rotuloVersao')
      ..writeln('Data: ${DateTime.now().toIso8601String()}')
      ..writeln();
    for (final p in passos) {
      b.writeln('${p.ok ? '✅' : '❌'} ${p.titulo}');
      if (p.detalhe != null && p.detalhe!.isNotEmpty) {
        for (final l in p.detalhe!.split('\n')) {
          b.writeln('   $l');
        }
      }
    }
    final ok = passos.isNotEmpty && passos.every((p) => p.ok || p.titulo == 'Conexões em uso');
    return RelatorioDiagnostico(passos: passos, texto: m(b.toString()), ok: ok);
  }

  static String _data(DateTime d) {
    final l = d.toLocal();
    return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
  }
}
