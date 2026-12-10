import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:vnexus_tv/data/atualizacao/versao_publicada.dart';
import 'package:vnexus_tv/data/rede/texto_utf8.dart';

/// Responde sempre os mesmos bytes, com `Content-Type: application/json` SEM charset.
class _AdaptadorSemCharset implements HttpClientAdapter {
  _AdaptadorSemCharset(this.bytes, {this.status = 200});
  final List<int> bytes;
  final int status;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromBytes(
    bytes,
    status,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );

  @override
  void close({bool force = false}) {}
}

const _versaoJson =
    '{"plataforma":"android","forma_principal":"arquivo","disponivel":true,'
    '"versao":"1.0.8","codigo_build":9,"notas":"Animações melhores","obrigatoria":false,'
    '"versao_minima":null,"tamanho":115004145,"sha256":"E4A0","link":"https://x/baixar/android","formas":[]}';

/// Supabase de mentira: devolve linhas em UTF-8 sem charset no [tipo].
/// `application/json` sem charset o pacote http já lê como UTF-8; `text/plain`
/// (ou um proxy que troca o tipo) cairia em Latin-1.
MockClient _servidorSemCharset({
  String tipo = 'application/json',
}) => MockClient((req) async {
  final tabela = req.url.pathSegments.last;
  final linhas = tabela == 'config_app'
      ? [
          {
            'chave': 'mensagem_aguardando',
            'valor':
                'Seu cadastro foi enviado! Aguarde a liberação do administrador.',
          },
          {
            'chave': 'mensagem_manutencao',
            'valor': 'Estamos melhorando o VNEXUS TV. Volte em alguns minutos.',
          },
        ]
      : [
          {
            'id': 1,
            'titulo': 'Atenção',
            'mensagem': 'Manutenção às 22h. Ação necessária: não.',
          },
        ];
  return http.Response.bytes(
    utf8.encode(jsonEncode(linhas)),
    200,
    headers: {'content-type': tipo},
    request: req,
  );
});

void main() {
  group('Rota de versões sem charset', () {
    test('as notas chegam com acento ("Animações")', () async {
      final dio = Dio()
        ..httpClientAdapter = _AdaptadorSemCharset(utf8.encode(_versaoJson));
      final v = await buscarVersaoPublicada(
        dio,
        'https://painel/api/publico/versoes/android',
      );
      expect(v, isNotNull);
      expect(v!.notas, 'Animações melhores');
      expect(v.versao, '1.0.8');
      expect(v.codigoBuild, 9);
      expect(v.sha256, 'e4a0');
    });

    test('404 ou corpo que não é objeto → nada', () async {
      final d404 = Dio()
        ..httpClientAdapter = _AdaptadorSemCharset(
          utf8.encode('{"erro":"x"}'),
          status: 404,
        );
      expect(await buscarVersaoPublicada(d404, 'https://painel/x'), isNull);
      final lista = Dio()
        ..httpClientAdapter = _AdaptadorSemCharset(utf8.encode('[]'));
      expect(await buscarVersaoPublicada(lista, 'https://painel/x'), isNull);
    });

    test('BOM no começo não atrapalha', () {
      expect(jsonUtf8([0xEF, 0xBB, 0xBF, ...utf8.encode('{"a":"ção"}')]), {
        'a': 'ção',
      });
    });
  });

  group('Supabase (config_app e avisos) sem charset', () {
    test(
      'sem o ClienteUtf8, texto sem charset cai em Latin-1 (o defeito)',
      () async {
        final r = await _servidorSemCharset(
          tipo: 'text/plain',
        ).get(Uri.parse('https://sb/rest/v1/config_app'));
        expect(r.body, contains('liberaÃ§Ã£o'));
      },
    );

    test('com o ClienteUtf8, o texto chega certo', () async {
      final r = await ClienteUtf8(
        _servidorSemCharset(tipo: 'text/plain'),
      ).get(Uri.parse('https://sb/rest/v1/config_app'));
      expect(r.headers['content-type'], 'text/plain; charset=utf-8');
      expect(r.body, contains('liberação'));
    });

    for (final tipo in ['application/json', 'text/plain']) {
      test(
        'config_app e avisos pelo SupabaseClient (postgrest) com o ClienteUtf8 ($tipo sem charset)',
        () async {
          final sb = SupabaseClient(
            'https://sb.exemplo',
            'chave-anon-de-teste',
            httpClient: ClienteUtf8(_servidorSemCharset(tipo: tipo)),
          );
          final cfg = await sb.from('config_app').select('chave, valor');
          expect(
            cfg.firstWhere((l) => l['chave'] == 'mensagem_aguardando')['valor'],
            contains('liberação'),
          );
          final avisos = await sb.from('avisos').select();
          expect(avisos.first['titulo'], 'Atenção');
          expect(
            avisos.first['mensagem'],
            'Manutenção às 22h. Ação necessária: não.',
          );
          await sb.dispose();
        },
      );
    }

    test('charset que já veio é mantido', () {
      expect(
        tipoComUtf8('application/json; charset=utf-8'),
        'application/json; charset=utf-8',
      );
      expect(tipoComUtf8('text/plain'), 'text/plain; charset=utf-8');
      expect(tipoComUtf8(null), 'application/octet-stream; charset=utf-8');
    });
  });
}
