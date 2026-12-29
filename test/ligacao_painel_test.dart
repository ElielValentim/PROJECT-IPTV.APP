import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vnexus_tv/data/local/listas_store.dart';
import 'package:vnexus_tv/data/supabase/acesso_controller.dart';
import 'package:vnexus_tv/data/supabase/modelos_acesso.dart';
import 'package:vnexus_tv/data/supabase/presenca_controller.dart';
import 'package:vnexus_tv/data/supabase/regras_acesso.dart';
import 'package:vnexus_tv/features/listas/listas_controller.dart';

/// Ligação com as funções novas do painel (PROMPT_LIGACAO_PAINEL).
void main() {
  group('Presença (assistindo_agora)', () {
    late List<bool> gravados;
    late LogicaPresenca p;
    var falhar = false;

    void criar() {
      gravados = [];
      falhar = false;
      p = LogicaPresenca(
        gravar: (v) async {
          if (falhar) throw Exception('sem internet');
          gravados.add(v);
        },
      );
    }

    testWidgets('tocar grava true após 2 s e renova a cada 5 min', (t) async {
      criar();
      p.tocando();
      await t.pump(const Duration(seconds: 1));
      expect(gravados, isEmpty);
      await t.pump(const Duration(seconds: 1));
      expect(gravados, [true]);
      await t.pump(const Duration(minutes: 5));
      expect(gravados, [true, true]);
      p.parou();
      await t.pump(const Duration(seconds: 2));
      expect(gravados, [true, true, false]);
      await t.pump(const Duration(minutes: 10));
      expect(gravados, [true, true, false], reason: 'parado não renova');
      p.dispose();
    });

    testWidgets('troca rápida de canal não grava false no meio', (t) async {
      criar();
      p.tocando();
      await t.pump(const Duration(seconds: 3));
      expect(gravados, [true]);
      // Sai do player e abre outro canal em menos de 2 s.
      p.parou();
      await t.pump(const Duration(milliseconds: 800));
      p.tocando();
      await t.pump(const Duration(seconds: 3));
      expect(gravados, [true]);
      p.dispose();
    });

    testWidgets('pausado conta até 10 min; depois grava false; voltar grava true', (t) async {
      criar();
      p.tocando();
      await t.pump(const Duration(seconds: 2));
      p.pausado();
      await t.pump(const Duration(minutes: 9));
      expect(gravados.last, true);
      expect(gravados.contains(false), isFalse);
      await t.pump(const Duration(minutes: 1, seconds: 1));
      expect(gravados.last, false);
      p.tocando();
      await t.pump(const Duration(seconds: 2));
      expect(gravados.last, true);
      p.dispose();
    });

    testWidgets('segundo plano grava false na hora e volta ao primeiro plano', (t) async {
      criar();
      p.tocando();
      await t.pump(const Duration(seconds: 2));
      p.primeiroPlano(false);
      await t.pump();
      expect(gravados, [true, false]);
      p.primeiroPlano(true);
      await t.pump(const Duration(seconds: 2));
      expect(gravados, [true, false, true]);
      p.dispose();
    });

    testWidgets('sem internet guarda o estado e tenta de novo', (t) async {
      criar();
      falhar = true;
      p.tocando();
      await t.pump(const Duration(seconds: 2));
      expect(gravados, isEmpty);
      falhar = false;
      await t.pump(const Duration(minutes: 1));
      expect(gravados, [true]);
      p.dispose();
    });

    testWidgets('logout grava false sem esperar', (t) async {
      criar();
      p.tocando();
      await t.pump(const Duration(seconds: 2));
      p.deslogado();
      await t.pump();
      expect(gravados, [true, false]);
      p.dispose();
    });

    testWidgets('sair sem ter tocado não grava nada', (t) async {
      criar();
      p.parou();
      p.primeiroPlano(false);
      await t.pump(const Duration(seconds: 5));
      expect(gravados, isEmpty);
      p.dispose();
    });
  });

  group('Conta excluída / recusada', () {
    test('perfil_encontrado = false manda para o login (vence o cache offline)', () {
      final info = InfoAcesso.fromMap({
        'autenticado': true,
        'perfil_encontrado': false,
        'servidor_agora': '2026-12-07T12:00:00Z',
      });
      expect(RegrasAcesso.avaliar(info, versaoApp: '1.0.7').decisao, DecisaoAcesso.semSessao);
    });

    test('reconhece "usuário não existe" do Supabase Auth', () {
      expect(AcessoController.usuarioInexistente(const AuthException('User not found', code: 'user_not_found')), isTrue);
      expect(
        AcessoController.usuarioInexistente(const AuthException('User from sub claim in JWT does not exist')),
        isTrue,
      );
      expect(AcessoController.usuarioInexistente(const AuthException('Invalid Refresh Token: Already Used')), isFalse);
    });
  });

  group('Textos do painel (config_app)', () {
    test('mensagem_aguardando e novos_cadastros', () {
      final c = AppConfig.fromMap({'mensagem_aguardando': 'Aguarde, já já liberamos.', 'novos_cadastros': 'false'});
      expect(c.mensagemAguardando, 'Aguarde, já já liberamos.');
      expect(c.novosCadastros, isFalse);
      final volta = AppConfig.fromMap(c.toMap());
      expect(volta.mensagemAguardando, c.mensagemAguardando);
      expect(volta.novosCadastros, isFalse);
    });

    test('padrões quando vazio ou ausente', () {
      final c = AppConfig.fromMap({'mensagem_aguardando': '  ', 'novos_cadastros': null});
      expect(c.mensagemAguardando, 'Seu cadastro foi enviado! Aguarde a liberação do administrador.');
      expect(c.novosCadastros, isTrue);
      expect(AppConfig.fromMap({'novos_cadastros': 'true'}).novosCadastros, isTrue);
    });
  });

  group('Lista atualizada pelo painel (atualizado_em)', () {
    ListaConfig lista(String? quando) => ListaConfig.daConta({
      'id': '1',
      'nome': 'Teste',
      'tipo': 'xtream',
      'origem': 'admin',
      'atualizado_em': quando,
      'dados': {'servidor': 'http://exemplo.invalid', 'usuario': 'u', 'senha': 's'},
    })!;

    test('muda só quando as duas datas existem e são diferentes', () {
      final a = lista('2026-12-01T10:00:00Z');
      final b = lista('2026-12-07T10:00:00Z');
      expect(a.mesmaFonte(b), isTrue);
      expect(listaAtualizadaPeloPainel(a, b), isTrue);
      expect(listaAtualizadaPeloPainel(a, lista('2026-12-01T10:00:00Z')), isFalse);
      expect(listaAtualizadaPeloPainel(lista(null), b), isFalse);
    });

    test('atualizado_em fica guardado junto com a lista', () {
      final a = lista('2026-12-07T10:00:00Z');
      final volta = ListaConfig.fromMap(a.toMap());
      expect(volta.atualizadoEm, a.atualizadoEm);
      expect(volta.tipo, TipoLista.xtream);
    });
  });
}
