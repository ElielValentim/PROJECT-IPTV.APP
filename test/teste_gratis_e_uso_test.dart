import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide LocalStorage;
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/data/local/armazenamento_seguro.dart';
import 'package:vnexus_tv/data/local/id_aparelho.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/data/supabase/acesso_controller.dart';
import 'package:vnexus_tv/data/supabase/auth_repository.dart';
import 'package:vnexus_tv/data/supabase/modelos_acesso.dart';
import 'package:vnexus_tv/data/supabase/presenca_controller.dart';
import 'package:vnexus_tv/data/supabase/regra_aparelho.dart';
import 'package:vnexus_tv/data/supabase/regras_acesso.dart';
import 'package:vnexus_tv/features/acesso/telas_acesso.dart';
import 'package:vnexus_tv/features/avisos/avisos.dart';
import 'package:vnexus_tv/features/configuracoes/configuracoes_screen.dart';

import 'golden/golden_utils.dart';

/// APP-21 (teste grátis) e APP-20 (sinal de uso). Servidor simulado.
const _dev = 'aparelho-de-teste';

/// Resposta do `verificar_acesso` no contrato de 29/12/2026.
Map<String, dynamic> resposta({
  DateTime? agora,
  DateTime? teste,
  String status = 'em_dia',
  String venc = '2027-01-05',
  bool registrado = true,
  String nome = 'TV da Sala',
}) => {
  'autenticado': true,
  'perfil_encontrado': true,
  'servidor_agora': (agora ?? DateTime.now().toUtc()).toIso8601String(),
  'usuario': 'joao',
  'status_perfil': 'ativo',
  'papel': 'usuario',
  'tem_mensalidade': true,
  'plano_nome': teste == null ? 'Mensal' : 'Teste grátis',
  'teste_ate': teste?.toIso8601String(),
  'vencimento': venc,
  'tolerancia_dias': 0,
  'status_mensalidade': status,
  'telas_permitidas': 2,
  'aparelhos_ativos': 1,
  'aparelho_registrado': registrado,
  'aparelho_ativo': true,
  'aparelho_permitido': true,
  'aparelho_id': 'a1',
  'aparelhos': [
    {'id': 'a1', 'nome': nome, 'plataforma': 'android_tv', 'modelo': 'X', 'ultimo_acesso': null, 'ativo': true, 'atual': true},
  ],
  'config': {'versao_minima': '1.0.0', 'dias_aviso_vencimento': '3', 'horas_offline': '24'},
};

class _Acesso extends AcessoController {
  _Acesso(this.e);
  final EstadoAcesso e;
  @override
  EstadoAcesso build() => e;
  @override
  Future<void> verificar() async {}
}

class _Avisos extends AvisosController {
  @override
  List<Aviso> build() => const [];
}

void main() {
  const v = '1.0.15';
  // 05/01/2027 às 14:30 em Brasília.
  final fim = DateTime.utc(2027, 1, 5, 17, 30);

  group('regra do teste grátis', () {
    EstadoAcesso em(DateTime agora, {String status = 'vencendo'}) =>
        RegrasAcesso.avaliar(InfoAcesso.fromMap(resposta(agora: agora, teste: fim, status: status)), versaoApp: v);

    test('dias que faltam pelo dia de Brasília', () {
      expect(em(DateTime.utc(2027, 1, 2, 18)).diasParaVencer, 3);
      expect(em(DateTime.utc(2027, 1, 5, 2, 59)).diasParaVencer, 1); // ainda 04/01, 23:59
      expect(em(DateTime.utc(2027, 1, 5, 3)).diasParaVencer, 0);
      expect(RegrasAcesso.dataHoraBr(fim), '05/01, 14:30');
    });

    test('com internet vale a situação que o servidor mandou', () {
      expect(em(fim.add(const Duration(minutes: 1)), status: 'vencida').decisao, DecisaoAcesso.vencido);
      expect(em(DateTime.utc(2027, 1, 2), status: 'em_dia').avisoVencimento, isFalse);
      expect(em(DateTime.utc(2027, 1, 4)).avisoVencimento, isTrue);
    });

    test('sem internet, bloqueia no segundo do fim, mesmo passando pelo cache gravado', () {
      final verificado = DateTime.utc(2027, 1, 5, 10);
      final cache = CacheAcesso.fromMap(jsonDecode(jsonEncode(CacheAcesso(
        info: InfoAcesso.fromMap(resposta(agora: verificado, teste: fim, status: 'vencendo')),
        // Relógio do aparelho 3 h adiantado: vale a hora do servidor.
        verificadoEmLocal: verificado.add(const Duration(hours: 3)),
      ).toMap())) as Map<String, dynamic>);
      expect(cache.info.testeAte, fim);
      EstadoAcesso off(Duration d) =>
          RegrasAcesso.avaliarOffline(cache, agoraLocal: cache.verificadoEmLocal.add(d), versaoApp: v);
      const ate = Duration(hours: 7, minutes: 30);
      expect(off(ate - const Duration(seconds: 1)).decisao, DecisaoAcesso.liberado);
      expect(off(ate).decisao, DecisaoAcesso.vencido);
    });

    test('mensalidade comum não muda: sem internet vale até o fim do dia', () {
      final m = resposta(agora: DateTime.utc(2027, 1, 5, 10))..remove('teste_ate');
      final cache = CacheAcesso(info: InfoAcesso.fromMap(m), verificadoEmLocal: DateTime.utc(2027, 1, 5, 10));
      expect(cache.info.testeAte, isNull);
      EstadoAcesso off(DateTime t) => RegrasAcesso.avaliarOffline(cache, agoraLocal: t, versaoApp: v);
      expect(off(DateTime.utc(2027, 1, 6, 2, 59)).decisao, DecisaoAcesso.liberado);
      expect(off(DateTime.utc(2027, 1, 6, 3)).decisao, DecisaoAcesso.vencido);
    });
  });

  group('textos', () {
    EstadoAcesso estado({DateTime? teste, required DateTime agora, String status = 'vencendo'}) =>
        RegrasAcesso.avaliar(InfoAcesso.fromMap(resposta(agora: agora, teste: teste, status: status)), versaoApp: v);

    AvisoInicio? aviso(EstadoAcesso e) {
      final c = ProviderContainer(overrides: [acessoProvider.overrideWith(() => _Acesso(e)), avisosProvider.overrideWith(_Avisos.new)]);
      addTearDown(c.dispose);
      return c.read(avisoInicioProvider);
    }

    test('aviso do Início', () {
      for (final (agora, titulo) in [
        (DateTime.utc(2027, 1, 2, 18), 'Seu teste grátis termina em 3 dias'),
        (DateTime.utc(2027, 1, 4, 18), 'Seu teste grátis termina em 1 dia'),
        (DateTime.utc(2027, 1, 5, 12), 'Seu teste grátis termina hoje'),
      ]) {
        final a = aviso(estado(teste: fim, agora: agora))!;
        expect(a.titulo, titulo);
        expect(a.texto, contains('05/01, 14:30'));
        expect(a.rotuloAcao, 'Assinar');
        expect('${a.titulo} ${a.texto}', isNot(contains('ensalidade')));
      }
      final comum = aviso(estado(agora: DateTime.utc(2027, 1, 3, 12)))!;
      expect(comum.titulo, 'Sua mensalidade vence em 2 dias');
      expect(comum.rotuloAcao, isNull);
      expect(aviso(estado(teste: fim, agora: DateTime.utc(2026, 12, 30), status: 'em_dia')), isNull);
    });

    Future<void> abrir(WidgetTester t, EstadoAcesso e, Widget tela, {required bool tv}) async {
      await prepararTela(t, tv: tv);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await t.pumpWidget(ProviderScope(
        overrides: [
          isTvProvider.overrideWithValue(tv),
          sharedPrefsProvider.overrideWithValue(prefs),
          acessoProvider.overrideWith(() => _Acesso(e)),
        ],
        child: appDemo(tela, tv: tv),
      ));
      await t.pump(const Duration(seconds: 1));
    }

    for (final tv in [false, true]) {
      testWidgets('tela de bloqueio (tv: $tv)', (t) async {
        final depois = fim.add(const Duration(minutes: 1));
        await abrir(t, estado(teste: fim, agora: depois, status: 'vencida'), const VencidoScreen(), tv: tv);
        expect(find.text('Seu teste grátis terminou'), findsOneWidget);
        expect(find.text('05/01, 14:30'), findsOneWidget);
        expect(find.text('Assinar pelo WhatsApp'), tv ? findsNothing : findsOneWidget);
        expect(find.textContaining('ensalidade'), findsNothing);
        await t.pumpWidget(const SizedBox());
        await abrir(t, estado(agora: depois, status: 'vencida'), const VencidoScreen(), tv: tv);
        expect(find.text('Mensalidade vencida'), findsOneWidget);
        expect(find.text('Renovar pelo WhatsApp'), tv ? findsNothing : findsOneWidget);
        expect(find.textContaining('teste grátis'), findsNothing);
      });
    }

    testWidgets('Windows: as setas chegam ao botão "Assinar pelo WhatsApp"', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await abrir(t, estado(teste: fim, agora: fim, status: 'vencida'), const VencidoScreen(), tv: true);
        expect(find.text('Assinar pelo WhatsApp'), findsOneWidget);
        bool focado() {
          final c = FocusManager.instance.primaryFocus?.context;
          return c != null && find.descendant(of: find.byElementPredicate((e) => e == c), matching: find.text('Assinar pelo WhatsApp')).evaluate().isNotEmpty;
        }

        for (var i = 0; i < 4 && !focado(); i++) {
          await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await t.pump(const Duration(milliseconds: 300));
        }
        expect(focado(), isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('Minha conta mostra data e hora do fim só no teste', (t) async {
      for (final teste in ['Teste grátis até 05/01, 14:30', null]) {
        await prepararTela(t, tv: false);
        await t.pumpWidget(appDemo(
          Scaffold(
            body: SingleChildScrollView(
              child: ContaView(
                usuario: 'joao', status: 'ATIVO', plano: 'Teste grátis', vencimento: '05/01', venceTexto: 'termina em 3 dias',
                telasEmUso: 1, telas: 2, listas: 1, teste: teste, onRenovar: () {},
              ),
            ),
          ),
          tv: false,
        ));
        expect(find.textContaining('Teste grátis até'), teste == null ? findsNothing : findsOneWidget);
        expect(find.text('Assinar'), teste == null ? findsNothing : findsOneWidget);
        expect(find.text('Renovar mensalidade'), teste == null ? findsOneWidget : findsNothing);
      }
    });
  });

  test('evento de aparelhos: último acesso, versão e "assistindo" não contam', () {
    final info = InfoAcesso.fromMap(resposta());
    final linha = {
      'id': 'a1', 'usuario_id': 'u1', 'device_id': _dev, 'nome': 'TV da Sala', 'plataforma': 'android_tv', 'modelo': 'X', 'ativo': true,
      'ultimo_acesso': '2026-12-29T10:00:00Z', 'versao_app': '1.0.14', 'assistindo_agora': false,
    };
    bool importa(Map<String, Object?> m) => RegraAparelho.updateImporta({...linha, ...m}, info.aparelhos);
    expect(importa({}), isFalse);
    expect(importa({'ultimo_acesso': '2027-01-01T00:00:00Z', 'versao_app': '9', 'assistindo_agora': true}), isFalse);
    expect(importa({'ativo': false}), isTrue, reason: 'desconectado pelo painel');
    expect(importa({'nome': 'Quarto'}), isTrue);
    expect(importa({'id': 'a2'}), isTrue, reason: 'aparelho que o app ainda não conhece');
    expect(RegraAparelho.updateImporta({'id': 'a1'}, info.aparelhos), isTrue, reason: 'evento incompleto');
  });

  group('controlador com o servidor simulado', () {
    late List<(String, Map<String, dynamic>)> chamadas;
    late ProviderContainer c;
    late SupabaseClient sb;
    late Map<String, dynamic> Function() acesso;
    var semRede = false;
    Completer<void>? segurar;

    String jwt() {
      String b(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
      return '${b({'alg': 'none', 'typ': 'JWT'})}.${b({'sub': 'u1', 'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600})}.x';
    }

    Iterable<Map<String, dynamic>> gravacoes() => chamadas.where((x) => x.$1 == 'PATCH aparelhos').map((x) => x.$2);
    int verificacoes() => chamadas.where((x) => x.$1 == 'POST verificar_acesso').length;

    Future<void> montar({bool jaRegistrado = true}) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({if (jaRegistrado) 'aparelho.registrado_para': 'u1', 'aparelho.nome': 'TV da Sala'});
      final prefs = await SharedPreferences.getInstance();
      chamadas = [];
      semRede = false;
      segurar = null;
      sb = SupabaseClient(
        'http://127.0.0.1:9',
        'chave-publica',
        authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
        httpClient: MockClient((r) async {
          final nome = '${r.method} ${r.url.pathSegments.last}';
          if (semRede) throw http.ClientException('sem rede');
          final corpo = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(r.body);
          chamadas.add((nome, corpo is Map<String, dynamic> ? corpo : {}));
          http.Response json(Object? o) => http.Response(jsonEncode(o), 200, headers: {'content-type': 'application/json; charset=utf-8'}, request: r);
          if (r.url.path.endsWith('/token')) {
            return json({
              'access_token': jwt(), 'token_type': 'bearer', 'expires_in': 3600, 'refresh_token': 'r',
              'user': {'id': 'u1', 'aud': 'authenticated', 'email': 'j@x.test', 'app_metadata': {}, 'user_metadata': {}, 'created_at': '2026-01-01T00:00:00Z'},
            });
          }
          if (nome == 'POST verificar_acesso') return json(acesso());
          if (nome == 'POST registrar_aparelho') return json({'ok': true, 'aparelho_id': 'a1', 'permitido': true});
          if (nome == 'PATCH aparelhos') {
            if (corpo['assistindo_agora'] == true) await segurar?.future;
            return json([{'id': 'a1'}]);
          }
          return json([]);
        }),
      );
      await sb.auth.signInWithPassword(email: 'j@x.test', password: 'x');
      chamadas.clear();
      c = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        supabaseProvider.overrideWithValue(sb),
        resolucaoDeviceIdProvider.overrideWith((ref) async => const ResolucaoId(_dev)),
        deviceProfileProvider.overrideWithValue(const DeviceProfile(isTv: true, plataforma: 'android_tv', modelo: 'X', marca: '', versaoApp: v)),
      ]);
      addTearDown(() async {
        c.dispose();
        await sb.dispose();
      });
    }

    Future<void> esperar(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
    AcessoController ctrl() => c.read(acessoProvider.notifier);

    test('grava o uso uma vez por verificação, com a hora do servidor', () async {
      // Aparelho com o relógio errado: o servidor está em 2030.
      final servidor = DateTime.utc(2030, 5, 1, 12);
      acesso = () => resposta(agora: servidor, venc: '2030-12-31');
      await montar();
      await ctrl().verificar();
      expect(chamadas.map((x) => x.$1).where((n) => !n.startsWith('GET')), ['POST verificar_acesso', 'PATCH aparelhos']);
      final hora = DateTime.parse(gravacoes().single['ultimo_acesso'] as String);
      expect(hora.difference(servidor).inSeconds.abs(), lessThan(5));
      expect(c.read(acessoProvider).decisao, DecisaoAcesso.liberado);
    });

    test('evento do servidor verifica sem gravar; o eco da gravação não verifica', () async {
      acesso = resposta;
      await montar();
      await ctrl().verificar();
      final antes = gravacoes().length;
      final eco = {'id': 'a1', 'nome': 'TV da Sala', 'plataforma': 'android_tv', 'modelo': 'X', 'ativo': true, 'ultimo_acesso': 'x'};
      for (var i = 0; i < 5; i++) {
        ctrl().aoAtualizarAparelho(eco);
      }
      await esperar(900);
      expect(verificacoes(), 1);
      ctrl().aoAtualizarAparelho({...eco, 'ativo': false});
      await esperar(900);
      expect(verificacoes(), 2);
      expect(gravacoes().length, antes);
    });

    test('desconectado pelo painel ou por outro aparelho: sai da conta na hora', () async {
      acesso = resposta;
      await montar();
      await ctrl().verificar();
      acesso = () => resposta(registrado: false);
      ctrl().aoAtualizarAparelho({'id': 'a1', 'nome': 'TV da Sala', 'plataforma': 'android_tv', 'modelo': 'X', 'ativo': false});
      await esperar(1000);
      expect(c.read(acessoProvider).decisao, DecisaoAcesso.semSessao);
      expect(sb.auth.currentSession, isNull);
    });

    test('primeiro acesso: registra antes de verificar e não grava duas vezes', () async {
      acesso = resposta;
      await montar(jaRegistrado: false);
      await ctrl().verificar();
      expect(chamadas.map((x) => x.$1).where((n) => !n.startsWith('GET')), ['POST registrar_aparelho', 'POST verificar_acesso']);
    });

    test('sair da conta desliga "assistindo" antes de encerrar a sessão, depois da gravação em curso', () async {
      acesso = resposta;
      await montar();
      await ctrl().verificar();
      segurar = Completer<void>();
      c.read(presencaProvider.notifier).tocando();
      await esperar(2200);
      expect(gravacoes().last['assistindo_agora'], isTrue);
      final saida = ctrl().sair();
      await esperar(50);
      expect(gravacoes().last['assistindo_agora'], isTrue, reason: 'espera a gravação em curso');
      segurar!.complete();
      await saida;
      final nomes = [for (final x in chamadas) x.$1];
      final i = chamadas.lastIndexWhere((x) => x.$2['assistindo_agora'] == false);
      expect(i, greaterThan(0));
      expect(i, lessThan(nomes.indexOf('POST logout')));
      expect(chamadas.sublist(i + 1).where((x) => x.$2['assistindo_agora'] == true), isEmpty);
      expect(c.read(acessoProvider).decisao, DecisaoAcesso.semSessao);
    });

    test('sair sem internet não trava', () async {
      acesso = resposta;
      await montar();
      await ctrl().verificar();
      semRede = true;
      await ctrl().sair().timeout(const Duration(seconds: 6));
      expect(c.read(acessoProvider).decisao, DecisaoAcesso.semSessao);
    });

    test('teste grátis: confere sozinho na hora do fim', () async {
      final fim = DateTime.now().toUtc().add(const Duration(milliseconds: 1500));
      acesso = () => resposta(teste: fim, status: DateTime.now().toUtc().isBefore(fim) ? 'vencendo' : 'vencida');
      await montar();
      await ctrl().verificar();
      expect(c.read(acessoProvider).decisao, DecisaoAcesso.liberado);
      await esperar(2600);
      expect(c.read(acessoProvider).decisao, DecisaoAcesso.vencido);
      expect(verificacoes(), 2);
    });

    test('teste grátis: sem internet também bloqueia na hora do fim', () async {
      final fim = DateTime.now().toUtc().add(const Duration(milliseconds: 1500));
      acesso = () => resposta(teste: fim, status: 'vencendo');
      await montar();
      await ctrl().verificar();
      semRede = true;
      await esperar(2600);
      final e = c.read(acessoProvider);
      expect(e.decisao, DecisaoAcesso.vencido);
      expect(e.offline, isTrue);
    });
  });
}
