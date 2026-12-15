import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/supabase/modelos_acesso.dart';
import 'package:vnexus_tv/data/supabase/regra_aparelho.dart';
import 'package:vnexus_tv/features/configuracoes/configuracoes_screen.dart';

import 'golden/golden_utils.dart';

void main() {
  group('DELETE no tempo real', () {
    test('a linha deste aparelho (pelo id ou pelo device_id) → logout', () {
      expect(RegraAparelho.deleteEhDeste({'id': 'a1'}, meuAparelhoId: 'a1', deviceId: 'dev'), isTrue);
      expect(RegraAparelho.deleteEhDeste({'id': 'a9', 'device_id': 'dev'}, meuAparelhoId: 'a1', deviceId: 'dev'), isTrue);
    });
    test('DELETE de outro aparelho não faz nada', () {
      expect(RegraAparelho.deleteEhDeste({'id': 'a2'}, meuAparelhoId: 'a1', deviceId: 'dev'), isFalse);
      expect(RegraAparelho.deleteEhDeste({'id': 'a2', 'device_id': 'outro'}, meuAparelhoId: 'a1', deviceId: 'dev'), isFalse);
      expect(RegraAparelho.deleteEhDeste({}, meuAparelhoId: null, deviceId: 'dev'), isFalse);
      expect(RegraAparelho.deleteEhDeste({'id': 'a1'}, meuAparelhoId: null, deviceId: 'dev'), isFalse);
    });
  });

  group('aparelho_registrado = false', () {
    test('já registrado para este usuário → foi removido (logout)', () {
      expect(RegraAparelho.foiRemovido(uid: 'u1', registradoPara: 'u1', aparelhoRegistrado: false), isTrue);
    });
    test('logo depois do login, ou nunca visto registrado (limite de telas) → não é logout', () {
      expect(RegraAparelho.foiRemovido(uid: 'u1', registradoPara: 'u1', aparelhoRegistrado: false, loginPendente: true), isFalse);
      expect(RegraAparelho.foiRemovido(uid: 'u1', registradoPara: null, aparelhoRegistrado: false), isFalse);
      expect(RegraAparelho.foiRemovido(uid: 'u1', registradoPara: 'u2', aparelhoRegistrado: false), isFalse);
      expect(RegraAparelho.foiRemovido(uid: 'u1', registradoPara: 'u1', aparelhoRegistrado: true), isFalse);
    });
  });

  group('o app não recria o aparelho fora do login', () {
    test('depois de registrado, só atualiza', () {
      expect(RegraAparelho.podeInserir(uid: 'u1', registradoPara: 'u1'), isFalse);
    });
    test('insere logo depois do login ou enquanto nunca foi visto registrado', () {
      expect(RegraAparelho.podeInserir(uid: 'u1', registradoPara: 'u1', loginPendente: true), isTrue);
      expect(RegraAparelho.podeInserir(uid: 'u1', registradoPara: null), isTrue);
      expect(RegraAparelho.podeInserir(uid: 'u1', registradoPara: 'u2'), isTrue);
    });
  });

  test('RPC inexistente (PostgREST) → sem botão', () {
    expect(RegraAparelho.funcaoInexistente('PGRST202', 'Could not find the function public.remover_aparelho'), isTrue);
    expect(RegraAparelho.funcaoInexistente('42883', 'function remover_aparelho(uuid) does not exist'), isTrue);
    expect(RegraAparelho.funcaoInexistente('P0001', 'Aparelho não encontrado'), isFalse);
    expect(RegraAparelho.funcaoInexistente('P0001', 'aparelho does not exist'), isFalse);
  });

  test('id do aparelho vem do verificar_acesso', () {
    expect(AparelhoInfo.fromMap({'id': 'x1', 'nome': 'TV'}).id, 'x1');
    expect(AparelhoInfo.fromMap({'aparelho_id': 'x2'}).id, 'x2');
    expect(AparelhoInfo.fromMap({'nome': 'TV'}).id, isNull);
  });

  group('Minha conta', () {
    Widget tela({List<VoidCallback?> desconectar = const []}) => appDemo(
          Scaffold(
            body: SingleChildScrollView(
              child: ContaView(
                usuario: 'joao',
                status: 'ATIVO',
                plano: 'Mensal',
                vencimento: '28/11',
                venceTexto: 'vence em 3 dias',
                telasEmUso: 1,
                telas: 2,
                listas: 1,
                aparelhos: const [('TV · Android TV', 'Este aparelho · agora', true), ('Celular · Android', 'Último acesso ontem', false)],
                desconectar: desconectar,
              ),
            ),
          ),
          tv: false,
        );

    testWidgets('sem a RPC: nenhum "Desconectar"; o atual continua marcado', (t) async {
      await prepararTela(t, tv: false);
      await t.pumpWidget(tela());
      expect(find.text('Desconectar'), findsNothing);
      expect(find.text('ESTE'), findsOneWidget);
    });

    testWidgets('com a RPC: "Desconectar" em cada aparelho, e o toque chama a ação certa', (t) async {
      await prepararTela(t, tv: false);
      final tocados = <int>[];
      await t.pumpWidget(tela(desconectar: [() => tocados.add(0), () => tocados.add(1)]));
      expect(find.text('Desconectar'), findsNWidgets(2));
      expect(find.text('ESTE'), findsOneWidget);
      await t.tap(find.text('Desconectar').last);
      expect(tocados, [1]);
    });
  });
}
