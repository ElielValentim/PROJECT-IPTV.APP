import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/local/listas_store.dart';
import 'package:vnexus_tv/data/supabase/lista_conta_api.dart';

/// Respostas simuladas do contrato §10. Nenhuma conta nem lista real.
class _Adaptador implements HttpClientAdapter {
  _Adaptador(this.responder);
  final (int, Object?) Function(RequestOptions o) responder;
  final pedidos = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    pedidos.add(o);
    final (status, corpo) = responder(o);
    if (status == 0) throw DioException.connectionError(requestOptions: o, reason: 'sem rede');
    return ResponseBody.fromString(corpo is String ? corpo : jsonEncode(corpo), status);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late List<bool> renovacoes;

  (ListaContaApi, _Adaptador) montar((int, Object?) Function(RequestOptions) f, {bool semToken = false}) {
    renovacoes = [];
    final a = _Adaptador(f);
    final c = ClientePainel(
      token: ({bool renovar = false}) async {
        renovacoes.add(renovar);
        return semToken ? null : (renovar ? 'token-novo' : 'token-velho');
      },
      deviceId: () async => 'aparelho-de-teste',
      dio: Dio()..httpClientAdapter = a,
    );
    return (ListaContaApi(c), a);
  }

  Matcher erro(String codigo) => throwsA(isA<ErroPainel>().having((e) => e.codigo, 'codigo', codigo));

  const xtream = ListaConfig(
    id: 'u-1',
    nome: 'Minha',
    tipo: TipoLista.xtream,
    origem: OrigemLista.usuario,
    servidor: 'exemplo.invalid:8080/player_api.php',
    usuario: 'usuario-teste',
    senha: 'senha-teste',
  );

  test('GET: endereço, cabeçalhos e os três tipos', () async {
    var tipo = 'xtream';
    Map<String, Object?> dados = {'servidor': 'http://exemplo.invalid', 'usuario': 'u', 'senha': 's', 'epg': 'http://guia.invalid'};
    final (api, a) = montar((_) => (200, {
      'id': 'abc', 'nome': 'Lista', 'tipo': tipo, 'origem': 'usuario', 'atualizado_em': '2026-12-22T10:00:00.123456+00:00', 'dados': dados,
    }));
    final x = (await api.ler())!;
    expect(a.pedidos.single.method, 'GET');
    expect(a.pedidos.single.uri.toString(), 'https://admintv.vnexustec.com.br/api/app/lista');
    expect(a.pedidos.single.headers['Authorization'], 'Bearer token-velho');
    expect(a.pedidos.single.headers['X-Device-Id'], 'aparelho-de-teste');
    expect(a.pedidos.single.followRedirects, isFalse);
    expect((x.id, x.tipo, x.origem, x.servidor, x.epgUrl), ('admin-abc', TipoLista.xtream, OrigemLista.usuario, 'http://exemplo.invalid', 'http://guia.invalid'));
    expect(x.versaoConta, '2026-12-22T10:00:00.123456+00:00');
    expect(x.naConta && !x.doAdmin, isTrue);
    expect(ListaConfig.fromMap(x.toMap()).versaoConta, x.versaoConta);

    (tipo, dados) = ('m3u', {'url': 'http://exemplo.invalid/l.m3u'});
    final m = (await api.ler())!;
    expect((m.tipo, m.url, m.epgUrl), (TipoLista.m3u, 'http://exemplo.invalid/l.m3u', null));

    (tipo, dados) = ('mac', {'portal': 'http://exemplo.invalid/c', 'mac': '00:1A:79:AB:CD:EF'});
    final p = (await api.ler())!;
    expect((p.tipo, p.url, p.usuario), (TipoLista.mac, 'http://exemplo.invalid/c', '00:1A:79:AB:CD:EF'));
  });

  test('GET 404 sem_lista é "não tem lista"; outro 404 é erro', () async {
    expect(await montar((_) => (404, {'erro': 'sem_lista'})).$1.ler(), isNull);
    await expectLater(montar((_) => (404, '<html>')).$1.ler(), erro('indisponivel'));
  });

  test('401 renova o token e tenta uma vez só', () async {
    final (api, a) = montar((o) => o.headers['Authorization'] == 'Bearer token-novo' ? (404, {'erro': 'sem_lista'}) : (401, {'erro': 'sem_login'}));
    expect(await api.ler(), isNull);
    expect(renovacoes, [false, true]);
    expect(a.pedidos, hasLength(2));

    final (api2, a2) = montar((_) => (401, {'erro': 'sem_login'}));
    await expectLater(api2.ler(), erro('sem_login'));
    expect(a2.pedidos, hasLength(2));
  });

  test('sem sessão não chama o servidor; sem rede vira sem_internet', () async {
    final (api, a) = montar((_) => (200, {}), semToken: true);
    await expectLater(api.ler(), erro('sem_login'));
    expect(a.pedidos, isEmpty);
    await expectLater(montar((_) => (0, null)).$1.ler(), erro('sem_internet'));
  });

  test('todos os códigos do contrato têm mensagem própria, sem dados da lista', () async {
    for (final (status, codigo) in [
      (403, 'aparelho_nao_registrado'), (403, 'fora_das_vagas'), (403, 'acesso_bloqueado'), (403, 'lista_do_admin'),
      (400, 'dados_invalidos'), (409, 'conflito'), (429, 'muitas_gravacoes'), (503, 'indisponivel'),
    ]) {
      try {
        await montar((_) => (status, {'erro': codigo})).$1.gravar(xtream);
        fail('devia falhar: $codigo');
      } on ErroPainel catch (e) {
        expect(e.codigo, codigo);
        expect(e.mensagem, isNotEmpty);
        expect('$e ${e.detalhe}', isNot(contains('senha-teste')));
        expect('$e ${e.detalhe}', isNot(contains('usuario-teste')));
      }
    }
    await expectLater(
      montar((_) => (400, {'erro': 'dados_invalidos', 'campo': 'senha'})).$1.gravar(xtream),
      throwsA(isA<ErroPainel>().having((e) => e.mensagem, 'mensagem', 'Confira a senha da lista.')),
    );
  });

  test('PUT: corpo do contrato, se_atualizado_em exato e id devolvido', () async {
    final (api, a) = montar((_) => (200, {'id': 'abc', 'atualizado_em': '2026-12-24T01:00:00+00:00'}));
    final g = await api.gravar(xtream);
    expect(jsonDecode(a.pedidos.single.data as String), {
      'nome': 'Minha',
      'tipo': 'xtream',
      'dados': {'servidor': 'http://exemplo.invalid:8080', 'usuario': 'usuario-teste', 'senha': 'senha-teste'},
    });
    expect((g.id, g.origem, g.versaoConta), ('admin-abc', OrigemLista.usuario, '2026-12-24T01:00:00+00:00'));

    await api.gravar(g, versao: g.versaoConta);
    final corpo = jsonDecode(a.pedidos.last.data as String) as Map;
    expect(a.pedidos.last.method, 'PUT');
    expect(corpo['se_atualizado_em'], '2026-12-24T01:00:00+00:00');
  });

  test('lista de arquivo nunca é enviada', () async {
    final (api, a) = montar((_) => (200, {}));
    const arq = ListaConfig(id: 'u-2', nome: 'A', tipo: TipoLista.arquivo, origem: OrigemLista.usuario, caminhoArquivo: 'x.m3u');
    await expectLater(api.gravar(arq), erro('dados_invalidos'));
    expect(a.pedidos, isEmpty);
  });

  test('DELETE e pedido de remoção', () async {
    final (api, a) = montar((_) => (200, {'ok': true}));
    await api.remover();
    expect(a.pedidos.single.method, 'DELETE');
    await montar((_) => (404, {'erro': 'sem_lista'})).$1.remover();
    await expectLater(montar((_) => (403, {'erro': 'lista_do_admin'})).$1.remover(), erro('lista_do_admin'));

    final (p, ap) = montar((_) => (200, {'ok': true, 'pedido': 'novo'}));
    expect(await p.pedirRemocao(plataforma: 'x' * 40, versaoApp: '1.0.11'), isTrue);
    expect(ap.pedidos.single.uri.path, '/api/app/lista/pedido-remocao');
    expect(jsonDecode(ap.pedidos.single.data as String), {'plataforma': 'x' * 30, 'versao_app': '1.0.11'});
    expect(await montar((_) => (200, {'ok': true, 'pedido': 'ja_existia'})).$1.pedirRemocao(plataforma: '', versaoApp: ''), isFalse);
    await expectLater(montar((_) => (429, {'erro': 'muitos_pedidos'})).$1.pedirRemocao(plataforma: '', versaoApp: ''), erro('muitos_pedidos'));
  });
}
