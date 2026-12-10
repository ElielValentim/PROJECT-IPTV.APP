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
      buildApp: '9',
      plataforma: 'android',
      modeloAparelho: 'POCO X6 Pro',
      versaoAndroid: '16 (SDK 36)',
      aparelhoId: 'aparelho-teste',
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
      expect(d, contains('12345.mp4'));
      expect(mascararDetalhe('x' * 1000).length, 300);
    });
  });

  group('Fila local', () {
    test('mesma falha no mesmo dia vira um registro com contador', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      await f.adicionar(reg());
      await f.adicionar(reg(em: DateTime.utc(2026, 12, 10, 20)));
      expect((await f.itens()).single.repeticoes, 2);
      await f.adicionar(reg(conteudo: '999'));
      await f.adicionar(reg(em: DateTime.utc(2026, 12, 11, 1)));
      expect((await f.itens()).length, 3);
    });

    test('internet: uma vez por código no dia, mesmo trocando de canal', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      for (final canal in ['1', '2', '3']) {
        await f.adicionar(reg(conteudo: canal, tipo: 'canal', cat: CategoriaFalha.internet, codigo: 'sem_rede'));
      }
      final itens = await f.itens();
      expect(itens.length, 1);
      expect(itens.single.repeticoes, 3);
    });

    test('no máximo 50 registros novos por dia', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      for (var i = 0; i < 60; i++) {
        await f.adicionar(reg(conteudo: '$i'));
      }
      expect((await f.itens()).length, 50);
      expect(await f.adicionar(reg(conteudo: 'outro')), isFalse);
      expect(await f.adicionar(reg(conteudo: 'outro', em: DateTime.utc(2026, 12, 11))), isTrue);
    });

    test('apaga o que tem mais de 15 dias (também ao reabrir do armazém)', () async {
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

    test('RPC ausente: fica na fila; quando existir, envia e reenvia só o que mudou', () async {
      final f = FilaFalhas(ArmazemFalhasMemoria());
      await f.adicionar(reg());
      await f.adicionar(reg(conteudo: '2'));
      final agora = DateTime.utc(2026, 12, 10, 21);
      final n0 = await f.enviar((_) async => throw const RpcIndisponivel('PGRST202: função não existe'), agora: agora);
      expect(n0, 0);
      expect((await f.itens()).every((r) => r.pendente), isTrue);

      final enviados = <Map<String, Object?>>[];
      expect(await f.enviar((d) async => enviados.add(d), agora: agora), 2);
      expect(enviados.first['categoria'], 'servidor');
      expect(enviados.first['codigo'], 'http_404');
      expect(enviados.first.keys, containsAll(['id', 'ocorrido_em', 'tipo_conteudo', 'aparelho_id', 'repeticoes', 'versao_android']));
      expect(await f.enviar((d) async => enviados.add(d), agora: agora), 0);

      await f.adicionar(reg()); // repetiu: reenvia com o contador novo (mesmo id)
      expect(await f.enviar((d) async => enviados.add(d), agora: agora), 1);
      expect(enviados.last['repeticoes'], 2);
      expect(enviados.last['id'], enviados.first['id']);
    });
  });
}
