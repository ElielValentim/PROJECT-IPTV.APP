import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vnexus_tv/core/errors.dart';
import 'package:vnexus_tv/data/conexao/envio_conexao.dart';
import 'package:vnexus_tv/data/conexao/medidas.dart';
import 'package:vnexus_tv/data/conexao/teste_conexao.dart';
import 'package:vnexus_tv/data/falhas/classificacao_falha.dart';
import 'package:vnexus_tv/data/falhas/fila_falhas.dart';
import 'package:vnexus_tv/data/falhas/travamentos.dart';
import 'package:vnexus_tv/data/supabase/lista_conta_api.dart';

/// Painel e armazenamento de mentira, em 127.0.0.1.
class _Painel {
  _Painel(this.s);
  final HttpServer s;
  final arquivo = Uint8List(300000);
  final cabecalhos = <String, HttpHeaders>{};
  final concluidos = <String>[];
  int recebidos = 0;
  int pings = 0;
  int statusTeste = 200;
  String erroTeste = '';
  bool pingFalha = false;
  int falharPingCada = 0;
  int statusUpload = 200;
  Duration demoraDownload = Duration.zero;

  String get base => 'http://127.0.0.1:${s.port}';

  static Future<_Painel> abrir() async {
    final p = _Painel(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    p.s.listen(p._atender, onError: (_) {});
    return p;
  }

  Future<void> _atender(HttpRequest r) async {
    try {
      cabecalhos[r.uri.path] = r.headers;
      switch (r.uri.path) {
        case '/api/conexao/ping':
          pings++;
          r.response.statusCode = pingFalha || (falharPingCada > 0 && pings % falharPingCada == 0) ? 500 : 204;
        case '/api/conexao/teste':
          r.response.statusCode = statusTeste;
          r.response.write(jsonEncode(statusTeste == 200
              ? {
                  'download': {'url': '$base/arquivo', 'bytes': 10485760},
                  'upload': {'url': '$base/envio', 'bytes_max': 10485760, 'id': 'id-1'},
                  'ping': 'http://outro.invalid/ping',
                }
              : {'erro': erroTeste}));
        case '/arquivo':
          for (var i = 0; i < arquivo.length; i += 30000) {
            r.response.add(Uint8List.sublistView(arquivo, i, i + 30000));
            await r.response.flush();
            if (demoraDownload > Duration.zero) await Future<void>.delayed(demoraDownload);
          }
        case '/envio':
          await for (final p in r) {
            recebidos += p.length;
          }
          r.response.statusCode = statusUpload;
        case '/api/conexao/teste/concluir':
          concluidos.add(jsonDecode(await utf8.decodeStream(r))['id'] as String);
          r.response.write('{"ok":true}');
      }
      await r.response.close();
    } catch (_) {}
  }
}

void main() {
  group('Contas', () {
    test('mediana, variação e Mbps', () {
      expect(mediana([30, 10, 20]), 20);
      expect(mediana([10, 20]), 15);
      expect(variacao([10, 20, 15]), 7.5);
      expect(variacao([10]), 0);
      expect(mbps(1250000, const Duration(seconds: 1)), 10);
    });

    test('parâmetros do contrato, sem dar nota de qualidade', () {
      final r = ResultadoConexao(
        medidoEm: DateTime.utc(2026, 12, 24, 10), downloadMbps: 93.456, uploadMbps: 12, latenciaMs: 20.6,
        jitterMs: 3.26, latenciaCargaMs: 55.2, requisicoes: 40, falhas: 2, tipoRede: 'wifi',
      );
      expect(r.paraRpc(deviceId: 'd', versaoApp: '1.0.11', plataforma: 'windows'), {
        'p_device_id': 'd', 'p_download_mbps': 93.46, 'p_upload_mbps': 12.0, 'p_latencia_ms': 21, 'p_jitter_ms': 3.3,
        'p_falhas_requisicao': 2, 'p_resultado': 'inconclusiva', 'p_medido_em': '2026-12-24T10:00:00.000Z',
        'p_latencia_carga_ms': 55, 'p_requisicoes': 40, 'p_origem': 'manual', 'p_tipo_rede': 'wifi',
        'p_versao_app': '1.0.11', 'p_plataforma': 'windows',
      });
      final semUpload = ResultadoConexao(medidoEm: DateTime(2026), downloadMbps: 1, latenciaMs: 1);
      expect(semUpload.paraRpc(deviceId: 'd', versaoApp: '', plataforma: ''), isNull);
      final sem = ResultadoConexao(medidoEm: DateTime(2026), semConexao: true, falhas: 1);
      expect(sem.paraRpc(deviceId: 'd', versaoApp: '', plataforma: '')!['p_resultado'], 'sem_conexao');
    });
  });

  group('Teste de velocidade', () {
    late _Painel p;
    setUp(() async => p = await _Painel.abrir());
    tearDown(() => p.s.close(force: true));

    TesteConexao montar({String? sha, Duration limite = const Duration(seconds: 20)}) => TesteConexao(
      ClientePainel(token: ({bool renovar = false}) async => 'token-de-teste', deviceId: () async => 'dev', base: p.base),
      urlPing: '${p.base}/api/conexao/ping',
      exigirHttps: false,
      shaEsperado: sha ?? sha256.convert(p.arquivo).toString(),
      limiteDownload: limite,
      tipoRede: () async => 'cabo',
    );

    test('mede tudo, envia 4 MB e pede para apagar; o token só vai ao painel', () async {
      final etapas = <EtapaTeste>{};
      final r = (await montar().executar(aoAndar: (e, _) => etapas.add(e)))!;
      expect(r.downloadMbps, greaterThan(0));
      expect(r.uploadMbps, greaterThan(0));
      expect(r.latenciaMs, greaterThan(0));
      expect(r.jitterMs, isNotNull);
      expect(r.requisicoes, greaterThanOrEqualTo(25));
      expect((r.falhas, r.tipoRede, r.resultado), (0, 'cabo', 'inconclusiva'));
      expect(p.recebidos, TesteConexao.bytesUpload);
      expect(p.concluidos, ['id-1']);
      expect(etapas, EtapaTeste.values.toSet());
      expect(p.cabecalhos['/api/conexao/teste']!.value('authorization'), 'Bearer token-de-teste');
      for (final c in ['/arquivo', '/envio', '/api/conexao/ping']) {
        expect(p.cabecalhos[c]!.value('authorization'), isNull);
        expect(p.cabecalhos[c]!.value('x-device-id'), isNull);
      }
    });

    test('arquivo diferente não vale como medida; envio recusado também não', () async {
      p.statusUpload = 403;
      final r = (await montar(sha: '0' * 64).executar())!;
      expect((r.downloadMbps, r.uploadMbps), (null, null));
      expect(p.concluidos, ['id-1']);
    });

    test('conexão lenta: para no limite e usa o que chegou; mede a latência em carga', () async {
      p.demoraDownload = const Duration(milliseconds: 150);
      final r = (await montar(limite: const Duration(milliseconds: 700)).executar())!;
      expect(r.downloadMbps, greaterThan(0));
      expect(r.latenciaCargaMs, isNotNull);
    });

    test('pedidos sem resposta são contados', () async {
      p.falharPingCada = 5;
      final r = (await montar().executar())!;
      expect(r.falhas, greaterThanOrEqualTo(5));
      expect(r.latenciaMs, isNotNull);
    });

    test('limite de testes por hora e servidor fora', () async {
      p.statusTeste = 429;
      p.erroTeste = 'muitos_testes';
      await expectLater(montar().executar(), throwsA(isA<ErroPainel>().having((e) => e.codigo, 'codigo', 'muitos_testes')));
      p.statusTeste = 500;
      p.erroTeste = 'indisponivel';
      await expectLater(montar().executar(), throwsA(isA<ErroPainel>().having((e) => e.codigo, 'codigo', 'indisponivel')));
      expect(p.recebidos, 0);
    });

    test('sem conexão', () async {
      final t = montar();
      await p.s.close(force: true);
      final r = (await t.executar())!;
      expect((r.semConexao, r.resultado), (true, 'sem_conexao'));
    });

    test('não roda com o player aberto', () async {
      ReproducaoAberta.abriu();
      addTearDown(ReproducaoAberta.fechou);
      await expectLater(montar().executar(), throwsA(isA<AppException>()));
      expect(p.pings, 0);
    });

    test('cancelar no meio não devolve resultado e não envia mais nada', () async {
      p.demoraDownload = const Duration(milliseconds: 100);
      final t = montar();
      final r = await t.executar(aoAndar: (e, f) {
        if (e == EtapaTeste.download && (f ?? 0) > .001) t.cancelar();
      });
      expect(r, isNull);
      expect(p.recebidos, 0);
    });
  });

  group('Envio (desligado de fábrica)', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });
    Map<String, Object?> med(int h) => {'p_medido_em': DateTime.utc(2026, 12, 24, h).toIso8601String()};
    DateTime agora() => DateTime.utc(2026, 12, 24, 23);

    test('a chave nasce desligada: não envia nem guarda', () async {
      expect(envioConexaoLigado, isFalse);
      var n = 0;
      final e = EnvioConexao(prefs: prefs, rpc: (_) async => n++);
      await e.registrar(med(1));
      await e.enviar();
      expect(n, 0);
      expect(prefs.getKeys(), isEmpty);
    });

    test('ligada: ok tira da fila mesmo sem guardar; erro espera; 20 por dia; 90 dias', () async {
      Object? resposta;
      var n = 0;
      final e = EnvioConexao(prefs: prefs, ligado: true, agora: agora, rpc: (_) async {
        n++;
        return resposta;
      });
      for (var i = 0; i < 22; i++) {
        await e.registrar(med(i));
      }
      expect(prefs.getStringList('conexao.fila'), hasLength(20));
      await prefs.setStringList('conexao.fila', [
        jsonEncode({'p_medido_em': '2026-08-01T00:00:00Z'}), ...prefs.getStringList('conexao.fila')!,
      ]);
      resposta = {'ok': true, 'guardado': false, 'motivo': 'limite_diario'};
      n = 0;
      await e.enviar();
      expect(n, 20);
      expect(prefs.getStringList('conexao.fila'), isNull);
    });
  });

  group('Falhas: causa provável e travamentos', () {
    test('causa de cada classificação', () {
      String de(SinaisFalha s) => causaProvavel(classificarFalha(s));
      expect(de(const SinaisFalha(semRede: true)), 'conexao');
      expect(de(const SinaisFalha(neutraOk: false, erroRede: ErroRede.dns)), 'conexao');
      expect(de(const SinaisFalha(neutraOk: true, httpStatus: 401)), 'conta_ou_acesso');
      expect(de(const SinaisFalha(neutraOk: true, httpStatus: 403)), 'conta_ou_acesso');
      expect(de(const SinaisFalha(neutraOk: true, limiteConexoes: true)), 'conta_ou_acesso');
      expect(de(const SinaisFalha(neutraOk: true, httpStatus: 404)), 'lista_ou_servidor');
      expect(de(const SinaisFalha(neutraOk: true, erroRede: ErroRede.dns)), 'lista_ou_servidor');
      expect(de(const SinaisFalha(neutraOk: true, httpStatus: 206, bytesRecebidos: 1024, textoPlayer: 'demux')), 'nao_identificada');
      expect(de(const SinaisFalha(neutraOk: false)), 'nao_identificada');
    });

    test('conta só parada de verdade', () {
      final t0 = DateTime(2026);
      DateTime s(num x) => t0.add(Duration(milliseconds: (x * 1000).round()));
      final c = ContadorTravamentos()
        ..carregando(true, s(0), valendo: false) // abertura
        ..carregando(false, s(4), valendo: true)
        ..carregando(true, s(10), valendo: true)
        ..carregando(false, s(10.4), valendo: true) // piscada
        ..carregando(true, s(20), valendo: true)
        ..carregando(false, s(23), valendo: true)
        ..pulou(s(30))
        ..carregando(true, s(30.2), valendo: true) // a pessoa pulou
        ..carregando(false, s(33), valendo: true)
        ..carregando(true, s(40), valendo: true);
      expect(c.valores(s(45)), (vezes: 2, paradoMs: 8000));
      expect(c.valores(s(40 + 5000)), (vezes: 2, paradoMs: 3600000));
      c.zerar();
      expect(c.valores(s(50)), (vezes: 0, paradoMs: 0));
    });

    RegistroFalha reg() => RegistroFalha(
      ocorridoEm: DateTime.utc(2026, 12, 24), categoria: CategoriaFalha.servidor, codigo: 'http_401', detalhe: '',
      tipoConteudo: 'filme', titulo: 'T', conteudoId: '1', tentativas: 5, versaoApp: '1', buildApp: 1, plataforma: 'android',
      modeloAparelho: '', versaoAndroid: '', deviceId: 'd', causaProvavel: 'conta_ou_acesso', travamentos: 2, tempoParadoMs: 8000,
    );

    test('ficam na fila, mas só são enviados com a chave ligada', () async {
      final memoria = ArmazemFalhasMemoria();
      Future<Map<String, Object?>> enviado({bool? ligada}) async {
        final f = ligada == null ? FilaFalhas(memoria) : FilaFalhas(memoria, comConexao: ligada);
        late Map<String, Object?> m;
        await f.enviar((l) async {
          m = l.single;
          return null; // não confirma: continua na fila
        }, agora: DateTime.utc(2026, 12, 24));
        return m;
      }

      await FilaFalhas(memoria).adicionar(reg());
      final desligada = await enviado();
      expect(desligada.keys, isNot(anyOf(contains('causa_provavel'), contains('travamentos'), contains('tempo_parado_ms'))));
      final ligada = await enviado(ligada: true);
      expect((ligada['causa_provavel'], ligada['travamentos'], ligada['tempo_parado_ms']), ('conta_ou_acesso', 2, 8000));
    });
  });
}
