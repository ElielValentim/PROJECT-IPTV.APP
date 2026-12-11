import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/falhas/classificacao_falha.dart';
import 'package:vnexus_tv/data/falhas/fila_falhas.dart';
import 'package:vnexus_tv/data/falhas/sonda_falha.dart';

ClassificacaoFalha c(CategoriaFalha cat, String cod) => ClassificacaoFalha(cat, cod);

RegistroFalha reg({
  DateTime? em,
  String conteudo = '12345',
  String tipo = 'filme',
  CategoriaFalha cat = CategoriaFalha.servidor,
  String codigo = 'http_404',
}) =>
    RegistroFalha(
      ocorridoEm: em ?? DateTime.utc(2026, 12, 10, 15),
      categoria: cat,
      codigo: codigo,
      detalhe: 'HTTP 404',
      tipoConteudo: tipo,
      titulo: 'Filme de teste',
      conteudoId: conteudo,
      extensao: 'mp4',
      tentativas: 2,
      versaoApp: '1.0.8',
      buildApp: 9,
      plataforma: 'android',
      modeloAparelho: 'POCO X6 Pro',
      versaoAndroid: '16 (SDK 36)',
      deviceId: 'aparelho-teste',
    );

void main() {
  group('Classificação (tabela do PROMPT I)', () {
    test('internet: sem rede', () {
      expect(classificarFalha(const SinaisFalha(semRede: true)), c(CategoriaFalha.internet, 'sem_rede'));
    });
    test('internet: DNS ou tempo esgotado e a checagem neutra também falha', () {
      expect(classificarFalha(const SinaisFalha(neutraOk: false, erroRede: ErroRede.dns)), c(CategoriaFalha.internet, 'dns'));
      expect(classificarFalha(const SinaisFalha(neutraOk: false, erroRede: ErroRede.tempoEsgotado)),
          c(CategoriaFalha.internet, 'tempo_esgotado'));
    });
    test('servidor: códigos HTTP', () {
      for (final (s, cod) in [(401, 'http_401'), (403, 'http_403'), (451, 'http_403'), (404, 'http_404'), (410, 'http_404'), (500, 'http_5xx'), (503, 'http_5xx')]) {
        expect(classificarFalha(SinaisFalha(neutraOk: true, httpStatus: s)), c(CategoriaFalha.servidor, cod), reason: '$s');
      }
    });
    test('servidor: recusa, tempo esgotado e DNS com a internet funcionando', () {
      expect(classificarFalha(const SinaisFalha(neutraOk: true, erroRede: ErroRede.conexaoRecusada)),
          c(CategoriaFalha.servidor, 'conexao_recusada'));
      expect(classificarFalha(const SinaisFalha(neutraOk: true, erroRede: ErroRede.tempoEsgotado)),
          c(CategoriaFalha.servidor, 'tempo_esgotado'));
      expect(classificarFalha(const SinaisFalha(neutraOk: true, erroRede: ErroRede.dns)), c(CategoriaFalha.servidor, 'dns'));
    });
    test('servidor: arquivo vazio ou cortado', () {
      expect(classificarFalha(const SinaisFalha(neutraOk: true, httpStatus: 200)), c(CategoriaFalha.servidor, 'arquivo_vazio'));
      expect(classificarFalha(const SinaisFalha(neutraOk: true, httpStatus: 206, bytesRecebidos: 100, erroRede: ErroRede.corte)),
          c(CategoriaFalha.servidor, 'arquivo_vazio'));
    });
    test('servidor: limite de conexões', () {
      expect(classificarFalha(const SinaisFalha(neutraOk: true, httpStatus: 403, limiteConexoes: true)),
          c(CategoriaFalha.servidor, 'limite_conexoes'));
      expect(classificarFalha(const SinaisFalha(neutraOk: true, httpStatus: 458)), c(CategoriaFalha.servidor, 'limite_conexoes'));
      expect(classificarFalha(const SinaisFalha(neutraOk: true, httpStatus: 509)), c(CategoriaFalha.servidor, 'limite_conexoes'));
    });
    test('app: servidor entrega dados e o player falha', () {
      SinaisFalha ok(String t, {bool travou = false}) =>
          SinaisFalha(neutraOk: true, httpStatus: 206, bytesRecebidos: 1024, textoPlayer: t, travou: travou);
      expect(classificarFalha(ok('ffmpeg/video error: Could not open codec')), c(CategoriaFalha.app, 'codec_nao_suportado'));
      expect(classificarFalha(ok('ffmpeg/video error: hevc_mediacodec: Both surface and native_window are NULL')),
          c(CategoriaFalha.app, 'decodificador'));
      expect(classificarFalha(ok('ffmpeg/demuxer error: moov atom not found')), c(CategoriaFalha.app, 'demuxer'));
      expect(classificarFalha(ok('', travou: true)), c(CategoriaFalha.app, 'travou'));
      expect(classificarFalha(ok('erro qualquer')), c(CategoriaFalha.app, 'erro_player'));
    });
    test('indeterminado quando nada fecha', () {
      expect(classificarFalha(const SinaisFalha()), c(CategoriaFalha.indeterminado, 'desconhecido'));
      expect(classificarFalha(const SinaisFalha(neutraOk: false, erroRede: ErroRede.conexaoRecusada)),
          c(CategoriaFalha.indeterminado, 'desconhecido'));
    });
    test('erro de socket vira DNS / recusa / tempo esgotado', () {
      expect(erroDeSocket(const SocketException('Failed host lookup: x')), ErroRede.dns);
      expect(erroDeSocket(const SocketException('x', osError: OSError('Connection refused', 111))), ErroRede.conexaoRecusada);
      expect(erroDeSocket(const SocketException('x', osError: OSError('Connection timed out', 110))), ErroRede.tempoEsgotado);
      expect(erroDeSocket(const SocketException('x', osError: OSError('O computador remoto recusou a conexão', 1225))), ErroRede.conexaoRecusada);
    });
  });

  group('Detalhe mascarado', () {
    test('sem URL, servidor, usuário ou senha; no máximo 300 caracteres', () {
      final d = mascararDetalhe(
        'HTTP 404 · Failed to open http://srv.exemplo:8080/movie/joao/s3nh4/12345.mp4 user joao',
        segredos: ['srv.exemplo', 'joao', 's3nh4'],
      );
      expect(d, isNot(contains('srv.exemplo')));
      expect(d, isNot(contains('joao')));
      expect(d, isNot(contains('s3nh4')));
      expect(d, contains('[url]'));
      expect(mascararDetalhe('x' * 1000).length, 300);
    });

    test('nada que faça o banco anular o campo: ://, @ com :, user=, pass=', () {
      final d = mascararDetalhe('erro em rtmp://a:b@h/x · user=fulano&password=123 · ftp://x · e-mail a@b: c · PASS=9');
      expect(d, isNot(contains('://')));
      expect(d, isNot(contains('@')));
      expect(RegExp(r'(user|pass|username|password)=', caseSensitive: false).hasMatch(d), isFalse);
    });
  });

  group('Fila local (contrato do painel)', () {
    test('o item enviado tem exatamente os campos do contrato', () {
      final m = reg().paraRpc();
      expect(m.keys.toSet(), {
        'ocorrido_em', 'categoria', 'codigo', 'detalhe', 'tipo_conteudo', 'titulo', 'conteudo_id', 'extensao', //
        'codec_video', 'codec_audio', 'tentativas', 'versao_app', 'build_app', 'plataforma', 'modelo_aparelho',
        'versao_android', 'device_id',
      });
      expect(m['device_id'], 'aparelho-teste');
      expect(m['build_app'], isA<int>());
      expect(m['ocorrido_em'], '2026-12-10T15:00:00.000Z');
    });

    test('cada ocorrência é um item completo (o banco junta e soma)', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      await f.adicionar(reg());
      await f.adicionar(reg(em: DateTime.utc(2026, 12, 10, 20)));
      final itens = await f.itens();
      expect(itens.length, 2);
      expect(itens.every((r) => r.titulo.isNotEmpty && r.deviceId.isNotEmpty), isTrue);
    });

    test('até 50 falhas diferentes por dia; repetição de uma delas ainda entra', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      for (var i = 0; i < 60; i++) {
        await f.adicionar(reg(conteudo: '$i'));
      }
      expect((await f.itens()).length, 50);
      expect(await f.adicionar(reg(conteudo: 'outro')), isFalse);
      expect(await f.adicionar(reg(conteudo: '7')), isTrue);
      expect(await f.adicionar(reg(conteudo: 'outro', em: DateTime.utc(2026, 12, 11))), isTrue);
    });

    test('no máximo 200 itens na fila', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      for (var i = 0; i < 230; i++) {
        await f.adicionar(reg(conteudo: '${i % 5}'));
      }
      expect((await f.itens()).length, 200);
    });

    test('item com 16 dias sai da fila (também ao reabrir do armazém)', () async {
      final a = ArmazemFalhasMemoria();
      final f = FilaFalhas(a);
      await f.adicionar(reg(em: DateTime.utc(2026, 11, 26)));
      await f.adicionar(reg(em: DateTime.utc(2026, 12, 9), conteudo: '2'));
      final relida = FilaFalhas(a);
      expect((await relida.itens()).length, 2);
      await relida.limpar(DateTime.utc(2026, 12, 12)); // 16 dias depois do primeiro
      expect((await relida.itens()).map((r) => r.conteudoId), ['2']);
      expect((jsonDecode(a.conteudo!) as List).length, 1);
    });

    test('120 itens viram 3 lotes (50, 50, 20) e ok: true esvazia a fila', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      for (var i = 0; i < 120; i++) {
        await f.adicionar(reg(conteudo: '${i % 40}'));
      }
      final lotes = <int>[];
      final n = await f.enviar((lote) async {
        lotes.add(lote.length);
        return {'ok': true, 'guardados': lote.length, 'juntados': 0, 'descartados': 0};
      }, agora: DateTime.utc(2026, 12, 10, 21));
      expect(lotes, [50, 50, 20]);
      expect(n, 120);
      expect(await f.itens(), isEmpty);
    });

    test('ok: true tira até os descartados; erro ou resposta sem ok mantém', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      await f.adicionar(reg());
      await f.adicionar(reg(conteudo: '2'));
      final agora = DateTime.utc(2026, 12, 10, 21);
      expect(await f.enviar((_) async => throw const RpcIndisponivel('sem login'), agora: agora), 0);
      expect((await f.itens()).length, 2);
      expect(await f.enviar((_) async => {'ok': false}, agora: agora), 0);
      expect(await f.enviar((_) async => null, agora: agora), 0);
      expect((await f.itens()).length, 2);
      expect(await f.enviar((_) async => {'ok': true, 'guardados': 0, 'juntados': 0, 'descartados': 2}, agora: agora), 2);
      expect(await f.itens(), isEmpty);
    });

    test('erro no 2º lote mantém o 2º e o 3º na fila', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      for (var i = 0; i < 120; i++) {
        await f.adicionar(reg(conteudo: '${i % 40}'));
      }
      var chamadas = 0;
      final n = await f.enviar((lote) async {
        if (++chamadas == 2) throw const RpcIndisponivel('rede');
        return {'ok': true};
      }, agora: DateTime.utc(2026, 12, 10, 21));
      expect(n, 50);
      expect((await f.itens()).length, 70);
    });

    test('fila antiga: vira um item por registro, sem o contador, com device_id', () async {
      final a = ArmazemFalhasMemoria()
        ..conteudo = jsonEncode([
          {
            'id': 'x1', 'ocorrido_em': '2026-12-10T15:00:00.000Z', 'categoria': 'servidor', 'codigo': 'http_404', //
            'detalhe': 'HTTP 404 · http://***/movie/***/***/1.mp4', 'tipo_conteudo': 'filme', 'titulo': 'T',
            'conteudo_id': '1', 'tentativas': 2, 'repeticoes': 3, 'enviado_repeticoes': 0, 'versao_app': '1.0.8',
            'build_app': '9', 'plataforma': 'android', 'modelo_aparelho': 'M', 'versao_android': '16',
            'aparelho_id': 'dev-antigo',
          },
        ]);
      final itens = await FilaFalhas(a).itens();
      expect(itens.length, 1);
      final m = itens.single.paraRpc();
      expect(m['device_id'], 'dev-antigo');
      expect(m['build_app'], 9);
      expect(m.containsKey('repeticoes'), isFalse);
      expect(m['detalhe'] as String, isNot(contains('://')));
    });
  });
}
