import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide LocalStorage;
import 'package:vnexus_tv/core/constants.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/errors.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/tv/garantir_foco.dart';
import 'package:vnexus_tv/core/tv/tv_text_field.dart';
import 'package:vnexus_tv/core/tv/voltar_desktop.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/data/atualizacao/atualizacao_controller.dart';
import 'package:vnexus_tv/data/local/database.dart';
import 'package:vnexus_tv/data/local/listas_store.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/data/supabase/acesso_controller.dart';
import 'package:vnexus_tv/data/supabase/auth_repository.dart';
import 'package:vnexus_tv/data/supabase/modelos_acesso.dart';
import 'package:vnexus_tv/features/acesso/layout_acesso.dart';
import 'package:vnexus_tv/features/auth/alterar_senha_screen.dart';
import 'package:vnexus_tv/features/auth/esqueci_senha_screen.dart';
import 'package:vnexus_tv/features/auth/login_screen.dart';
import 'package:vnexus_tv/features/listas/listas_controller.dart';
import 'package:vnexus_tv/router/app_router.dart';
import 'package:vnexus_tv/router/rotas.dart';

import 'golden/golden_utils.dart';

/// APP-22: "Esqueci minha senha" e "Alterar senha". Nada sai para a rede.
const _numero = '5591986161990';

class _Acesso extends AcessoController {
  _Acesso(this.inicial);
  final EstadoAcesso inicial;
  int verificacoes = 0;
  @override
  EstadoAcesso build() => inicial;
  @override
  Future<void> atualizarConfig() async => mudar(state);
  @override
  Future<void> verificar() async => verificacoes++;

  /// Estado novo com o mesmo conteúdo: o roteador reavalia o redirecionamento.
  void mudar(EstadoAcesso e) => state = EstadoAcesso(
    decisao: e.decisao,
    info: e.info,
    config: e.config,
    offline: e.offline,
    modoDesenvolvedor: e.modoDesenvolvedor,
  );
}

class _Atualizacao extends AtualizacaoController {
  @override
  EstadoAtualizacao build() => const EstadoAtualizacao();
}

class _Listas extends ListasController {
  @override
  EstadoListas build() => const EstadoListas(
    carregado: true,
    contaLida: true,
    ativaId: 'L',
    listas: [ListaConfig(id: 'L', nome: 'Teste', tipo: TipoLista.m3u, origem: OrigemLista.admin)],
  );
}

class _Repo extends AuthRepository {
  _Repo({this.conectado = true}) : super(null);
  final bool conectado;
  String? erro;
  Duration demora = Duration.zero;
  final trocas = <(String, String)>[];
  int saidas = 0;
  @override
  String? get uid => conectado ? 'u1' : null;
  @override
  Future<void> alterarSenha(String atual, String nova) async {
    trocas.add((atual, nova));
    if (demora > Duration.zero) await Future<void>.delayed(demora);
    if (erro != null) throw AppException(erro!);
  }

  @override
  Future<void> sair() async => saidas++;
}

enum Aparelho { celular, tv, windows }

InfoAcesso _info() => InfoAcesso.fromMap({
  'autenticado': true,
  'perfil_encontrado': true,
  'usuario': 'joao',
  'status_perfil': 'ativo',
  'plano_nome': 'Mensal',
  'telas_permitidas': 2,
  'servidor_agora': '2026-12-29T12:00:00Z',
});

void main() {
  group('alterarSenha no servidor simulado', () {
    late List<http.Request> pedidos;
    late SupabaseClient sb;

    Map<String, Object?> sessao(String token) => {
      'access_token': token,
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'r-$token',
      'user': {'id': 'u1', 'aud': 'authenticated', 'email': 'joao@interno.teste', 'app_metadata': {}, 'user_metadata': {}, 'created_at': '2026-01-01T00:00:00Z'},
    };
    String jwt(String n) {
      String b(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
      return '${b({'alg': 'none', 'typ': 'JWT'})}.${b({'sub': 'u1', 'n': n, 'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600})}.x';
    }

    http.Response resp(int s, Object corpo) => http.Response(jsonEncode(corpo), s, headers: {'content-type': 'application/json', 'x-supabase-api-version': '2024-01-01'});

    /// Entra com 'velha1' e devolve o repositório; depois disso valem as respostas dadas.
    Future<AuthRepository> conectado({http.Response Function()? login, http.Response Function()? troca}) async {
      pedidos = [];
      var entrou = false;
      sb = SupabaseClient(
        'https://exemplo.test',
        'chave-publica',
        authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
        httpClient: MockClient((r) async {
          pedidos.add(r);
          if (r.url.path.endsWith('/token')) {
            if (!entrou) {
              entrou = true;
              return resp(200, sessao(jwt('antiga')));
            }
            final senha = (jsonDecode(r.body) as Map)['password'];
            if (login != null) return login();
            return senha == 'velha1' ? resp(200, sessao(jwt('nova'))) : resp(400, {'code': 'invalid_credentials', 'message': 'Invalid login credentials'});
          }
          if (r.url.path.endsWith('/user')) return troca?.call() ?? resp(200, sessao('')['user']!);
          return resp(404, {'message': 'nada'});
        }),
      );
      addTearDown(sb.dispose);
      await sb.auth.signInWithPassword(email: 'joao@interno.teste', password: 'velha1');
      pedidos.clear();
      return AuthRepository(sb);
    }

    Matcher erro(String m) => throwsA(isA<AppException>().having((e) => e.mensagem, 'mensagem', m));

    test('confere a atual com o e-mail da sessão e só depois troca', () async {
      final repo = await conectado();
      await repo.alterarSenha('velha1', 'novinha');
      expect(pedidos.map((p) => '${p.method} ${p.url.path}'), ['POST /auth/v1/token', 'PUT /auth/v1/user']);
      expect((jsonDecode(pedidos[0].body) as Map)['email'], 'joao@interno.teste');
      expect(jsonDecode(pedidos[1].body), {'password': 'novinha'});
      expect(sb.auth.currentSession, isNotNull);
      expect(sb.auth.currentUser?.id, 'u1');
    });

    test('senha atual errada: avisa, não troca e a sessão continua a mesma', () async {
      final repo = await conectado();
      final antes = sb.auth.currentSession!.accessToken;
      final eventos = <AuthChangeEvent>[];
      final sub = sb.auth.onAuthStateChange.listen((e) => eventos.add(e.event));
      await expectLater(repo.alterarSenha('errada', 'novinha'), erro('A senha atual está incorreta.'));
      await Future<void>.delayed(Duration.zero);
      expect(pedidos, hasLength(1));
      expect(sb.auth.currentSession?.accessToken, antes);
      expect(eventos, isNot(contains(AuthChangeEvent.signedOut)));
      await sub.cancel();
    });

    test('recusas na troca viram mensagem e a pessoa continua conectada', () async {
      for (final (status, codigo, msg, texto) in const [
        (422, 'same_password', 'New password should be different from the old password.', 'A nova senha precisa ser diferente da atual.'),
        (401, 'insufficient_aal', 'AAL2 session is required to update email or password when MFA is enabled.', 'Altere a senha desta conta pelo suporte.'),
        (429, 'over_request_rate_limit', 'Request rate limit reached', 'Muitas tentativas. Aguarde alguns minutos e tente de novo.'),
        (422, 'weak_password', 'Password is known to be weak', 'Esta senha é fácil de adivinhar. Escolha outra.'),
      ]) {
        final repo = await conectado(troca: () => resp(status, {'code': codigo, 'message': msg}));
        await expectLater(repo.alterarSenha('velha1', 'novinha'), erro(texto));
        expect(sb.auth.currentSession, isNotNull, reason: codigo);
      }
      final repo = await conectado(login: () => resp(429, {'code': 'x', 'message': 'espere'}));
      await expectLater(repo.alterarSenha('velha1', 'novinha'), erro('Muitas tentativas. Aguarde alguns minutos e tente de novo.'));
    });

    test('sem internet: antes de trocar, pede conexão; na troca, não afirma que falhou', () async {
      Never cai() => throw http.ClientException('sem rede');
      var repo = await conectado(login: cai);
      await expectLater(repo.alterarSenha('velha1', 'novinha'), erro('Conecte-se à internet para alterar a senha.'));
      expect(pedidos, hasLength(1));
      expect(sb.auth.currentSession, isNotNull);
      repo = await conectado(troca: cai);
      await expectLater(repo.alterarSenha('velha1', 'novinha'), throwsA(isA<AppException>().having((e) => e.mensagem, 'mensagem', contains('a nova já está valendo'))));
    });

    test('nenhum erro nem log leva as senhas', () async {
      final log = <String>[];
      final antes = debugPrint;
      debugPrint = (m, {wrapWidth}) => log.add(m ?? '');
      addTearDown(() => debugPrint = antes);
      final repo = await conectado(troca: () => resp(400, {'code': 'x', 'message': 'senha novinha recusada'}));
      Object? e;
      try {
        await repo.alterarSenha('velha1', 'novinha');
      } catch (x) {
        e = x;
      }
      final a = e! as AppException;
      expect('${a.mensagem} ${a.detalhe} ${log.join()}', isNot(anyOf(contains('novinha'), contains('velha1'))));
    });
  });

  test('mensagem do WhatsApp com e sem usuário', () {
    expect(mensagemEsqueciSenha(' Joao.Silva '), 'Olá! Esqueci a senha do VNEXUS TV. Meu usuário é: joao.silva.');
    expect(mensagemEsqueciSenha('  '), 'Olá! Esqueci a senha do VNEXUS TV.');
  });

  // Telas, com as rotas de verdade do app ------------------------------------
  late _Acesso acesso;
  late _Repo repo;
  final abertos = <String>[];
  late SharedPreferences prefs;
  late GoRouter rotas;

  Future<void> pausa(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  void testar(String nome, Aparelho a, EstadoAcesso estado, Future<void> Function(WidgetTester t) corpo, {String? rota, _Repo Function()? comRepo, Size? tam}) =>
      testWidgets('${a.name}: $nome', (t) async {
        debugDefaultTargetPlatformOverride = a == Aparelho.windows ? TargetPlatform.windows : TargetPlatform.android;
        final db = AppDatabase(NativeDatabase.memory());
        try {
          final tv = a != Aparelho.celular;
          await prepararTela(t, tv: tv);
          if (tam != null) t.view.physicalSize = tam * t.view.devicePixelRatio;
          SharedPreferences.setMockInitialValues({'aparelho.nome_definido': true});
          prefs = await SharedPreferences.getInstance();
          acesso = _Acesso(estado);
          repo = comRepo?.call() ?? _Repo();
          abertos.clear();
          t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (c) async {
            if (c.method == 'launch') abertos.add((c.arguments as Map)['url'] as String);
            return true;
          });
          await t.pumpWidget(ProviderScope(
            overrides: [
              isTvProvider.overrideWithValue(tv),
              deviceProfileProvider.overrideWithValue(DeviceProfile(
                isTv: tv,
                plataforma: a == Aparelho.windows ? 'windows' : (tv ? 'android_tv' : 'celular'),
                modelo: 'Teste',
                marca: '',
                versaoApp: '1.0.15',
              )),
              sharedPrefsProvider.overrideWithValue(prefs),
              databaseProvider.overrideWithValue(db),
              acessoProvider.overrideWith(() => acesso),
              atualizacaoProvider.overrideWith(_Atualizacao.new),
              authRepositoryProvider.overrideWithValue(repo),
              whatsappSuporteProvider.overrideWithValue(_numero),
              listasProvider.overrideWith(_Listas.new),
              catalogoProntoProvider.overrideWith((ref) async => true),
              sincronizacaoAutomaticaProvider.overrideWithValue(null),
            ],
            child: Consumer(builder: (_, ref, _) {
              rotas = ref.watch(routerProvider);
              return MaterialApp.router(
                theme: construirTema(CorDestaque.magenta.cor),
                scrollBehavior: const VnRolagem(),
                routerConfig: rotas,
                builder: (_, c) => VnModo(tv: tv, child: VoltarDesktop(child: GarantirFocoTv(ativo: tv, mudancas: rotas.routerDelegate, child: c!))),
              );
            }),
          ));
          await pausa(t);
          if (rota != null) {
            rotas.go(rota);
            await pausa(t);
            // O menu lateral já não cabia em 540 px antes do APP-22 (faltam 78 px).
            if (tam?.height == 540) expect('${t.takeException()}', contains('overflowed by 78 pixels'));
          }
          await corpo(t);
          expect(t.takeException(), isNull);
        } finally {
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 1));
          await t.runAsync(db.close);
          debugDefaultTargetPlatformOverride = null;
        }
      });

  Finder campo(String rotulo) => find.ancestor(of: find.text(rotulo), matching: find.byType(TvTextField)).first;
  Finder caixa(String rotulo) => find.descendant(of: campo(rotulo), matching: find.byType(TextFormField));

  Future<void> tocar(WidgetTester t, String texto) async {
    await t.ensureVisible(find.text(texto));
    await t.pump();
    await t.tap(find.text(texto));
    await pausa(t);
  }

  Future<void> tecla(WidgetTester t, LogicalKeyboardKey k, [int n = 1]) async {
    for (var i = 0; i < n; i++) {
      await t.sendKeyEvent(k);
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  /// Texto do botão, ou rótulo do campo, que está com o foco; confere que está na tela.
  String onde(WidgetTester t) {
    final f = FocusManager.instance.primaryFocus!;
    final ctx = f.context!;
    final h = t.view.physicalSize.height / t.view.devicePixelRatio;
    expect(f.rect.top >= -1 && f.rect.bottom <= h + 1, isTrue, reason: 'foco fora da tela: ${f.rect}');
    final c = ctx.findAncestorWidgetOfExactType<TvTextField>();
    if (c != null) return c.rotulo;
    final b = ctx.findAncestorWidgetOfExactType<VnBotao>();
    if (b != null) return b.texto;
    return find.descendant(of: find.byWidget(ctx.findAncestorWidgetOfExactType<VnFoco>()!), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data).join('|');
  }

  const baixo = LogicalKeyboardKey.arrowDown;
  const cima = LogicalKeyboardKey.arrowUp;
  const dir = LogicalKeyboardKey.arrowRight;
  const esq = LogicalKeyboardKey.arrowLeft;
  const ok = LogicalKeyboardKey.select;
  const whats = 'Fale com a VNEXUS TV';

  const semSessao = EstadoAcesso(decisao: DecisaoAcesso.semSessao);
  final liberado = EstadoAcesso(decisao: DecisaoAcesso.liberado, info: _info());

  // Esqueci minha senha -------------------------------------------------------
  final esqueci = find.byType(EsqueciSenhaScreen);
  final qr = find.byType(QrImageView);

  Future<void> abrirEsqueci(WidgetTester t, {String usuario = ''}) async {
    if (usuario.isNotEmpty) await t.enterText(caixa('Nome de usuário'), usuario);
    await tocar(t, 'Esqueci minha senha');
    expect(esqueci, findsOneWidget);
  }

  for (final a in Aparelho.values) {
    testar('esqueci a senha: usuário do login, WhatsApp certo e volta', a, semSessao, (t) async {
      expect(find.byType(LoginScreen), findsOneWidget);
      await abrirEsqueci(t, usuario: 'Joao');
      expect(find.text('Esqueceu a senha?'), findsOneWidget);
      expect(t.widget<TvTextField>(campo('Nome de usuário')).controller.text, 'Joao');
      expect(find.byWidgetPredicate((w) => w is TvTextField && w.senha), findsNothing);

      if (a == Aparelho.tv) {
        expect(qr, findsOneWidget);
        expect(find.byIcon(Icons.chat_rounded), findsNothing);
        String? mensagem() => t.widget<LayoutAcesso>(find.byType(LayoutAcesso)).mensagemWhatsapp;
        expect(mensagem(), endsWith('Meu usuário é: joao.'));
        await t.enterText(caixa('Nome de usuário'), 'maria');
        await t.pump();
        expect(mensagem(), endsWith('Meu usuário é: maria.'), reason: 'o QR acompanha o campo');
      } else {
        expect(qr, findsNothing);
        await tocar(t, whats);
        await t.enterText(caixa('Nome de usuário'), '');
        await t.pump();
        await tocar(t, whats);
        expect(abertos, [
          linkWhatsapp(_numero, mensagem: 'Olá! Esqueci a senha do VNEXUS TV. Meu usuário é: joao.'),
          linkWhatsapp(_numero, mensagem: 'Olá! Esqueci a senha do VNEXUS TV.'),
        ]);
      }
      await tocar(t, 'Voltar ao login');
      expect(esqueci, findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testar('esqueci a senha: o redirecionamento não fecha a tela; Voltar fecha', a, semSessao, (t) async {
      await abrirEsqueci(t);
      for (var i = 0; i < 3; i++) {
        acesso.mudar(semSessao);
        await pausa(t, 2);
      }
      expect(esqueci, findsOneWidget);
      await t.binding.handlePopRoute();
      await pausa(t);
      expect(esqueci, findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
      // Aberta direto pela rota também fica.
      rotas.go(Rotas.esqueciSenha);
      await pausa(t);
      acesso.mudar(semSessao);
      await pausa(t, 2);
      expect(esqueci, findsOneWidget);
      // Quem entra sai das telas de acesso.
      acesso.mudar(liberado);
      await pausa(t);
      expect(esqueci, findsNothing);
    });
  }

  for (final tam in const [Size(960, 540), Size(1280, 720)]) {
    testar('esqueci a senha pelas setas ($tam)', Aparelho.windows, semSessao, tam: tam, (t) async {
      await tecla(t, baixo, 2);
      expect(onde(t), 'Entrar');
      await tecla(t, baixo);
      expect(onde(t), 'Esqueci minha senha');
      await tecla(t, dir);
      expect(onde(t), 'Esqueci minha senha');
      await tecla(t, cima);
      expect(onde(t), 'Entrar');
      await tecla(t, dir);
      await tecla(t, baixo);
      expect(onde(t), 'Esqueci minha senha');
      await tecla(t, LogicalKeyboardKey.enter);
      await pausa(t);
      expect(onde(t), 'Nome de usuário');
      await tecla(t, baixo);
      expect(onde(t), whats);
      await tecla(t, dir);
      expect(onde(t), whats);
      await tecla(t, baixo);
      expect(onde(t), 'Voltar ao login');
      await tecla(t, baixo);
      expect(onde(t), 'Voltar ao login');
      await tecla(t, cima, 2);
      expect(onde(t), 'Nome de usuário');
      await tecla(t, LogicalKeyboardKey.tab);
      expect(onde(t), whats);
      await tecla(t, LogicalKeyboardKey.enter);
      expect(abertos, hasLength(1));
      await tecla(t, LogicalKeyboardKey.escape);
      await pausa(t);
      expect(esqueci, findsNothing);
    });

    testar('esqueci a senha pelo controle ($tam)', Aparelho.tv, semSessao, tam: tam, (t) async {
      for (var i = 0; i < 6 && onde(t) != 'Esqueci minha senha'; i++) {
        await tecla(t, baixo);
      }
      expect(onde(t), 'Esqueci minha senha');
      await tecla(t, ok);
      await pausa(t);
      expect(onde(t), 'Nome de usuário');
      await tecla(t, baixo);
      expect(onde(t), 'Voltar ao login');
      await tecla(t, ok);
      await pausa(t);
      expect(esqueci, findsNothing);
    });
  }

  // Alterar senha -------------------------------------------------------------
  final alterar = find.byType(AlterarSenhaScreen);

  Future<void> preencher(WidgetTester t, String atual, String nova, String confirma) async {
    await t.enterText(caixa('Senha atual'), atual);
    await t.enterText(caixa('Nova senha'), nova);
    await t.enterText(caixa('Confirme a nova senha'), confirma);
    await t.pump();
  }

  for (final a in Aparelho.values) {
    testar('alterar senha: valida, mostra o erro do servidor e troca sem sair da conta', a, liberado, rota: Rotas.config, (t) async {
      final chaves = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      await tocar(t, 'Alterar senha');
      expect(alterar, findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is TvTextField && w.senha), findsNWidgets(3));
      for (final (x, y, z, msg) in const [
        ('', 'novinha', 'novinha', 'Informe a senha atual.'),
        ('velha1', '12345', '12345', 'A senha precisa ter pelo menos 6 caracteres.'),
        ('velha1', 'velha1', 'velha1', 'A nova senha precisa ser diferente da atual.'),
        ('velha1', 'novinha', 'novinho', 'As senhas não conferem.'),
      ]) {
        await preencher(t, x, y, z);
        await tocar(t, 'Salvar nova senha');
        expect(find.text(msg), findsOneWidget);
      }
      expect(repo.trocas, isEmpty);

      repo.erro = 'A senha atual está incorreta.';
      await preencher(t, 'errada', 'novinha', 'novinha');
      await tocar(t, 'Salvar nova senha');
      expect(find.text('A senha atual está incorreta.'), findsOneWidget);
      expect(alterar, findsOneWidget);

      repo.erro = null;
      await preencher(t, 'velha1', 'novinha', 'novinha');
      await tocar(t, 'Salvar nova senha');
      expect(repo.trocas.last, ('velha1', 'novinha'));
      expect(find.text('Senha alterada. Nos outros aparelhos, entre de novo com a nova senha.'), findsOneWidget);
      expect(find.byType(TvTextField), findsNothing);
      expect(repo.saidas, 0);
      expect(acesso.state.decisao, DecisaoAcesso.liberado);
      final depois = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      expect(depois, chaves, reason: 'nada gravado nas preferências');
      await tocar(t, 'Voltar');
      expect(alterar, findsNothing);
      expect(find.text('Sair da conta'), findsOneWidget);
    });
  }

  testar('sem internet avisa ao abrir e confere de novo', Aparelho.tv,
      EstadoAcesso(decisao: DecisaoAcesso.liberado, info: _info(), offline: true), rota: Rotas.config, (t) async {
    final antes = acesso.verificacoes;
    await tocar(t, 'Alterar senha');
    expect(find.text('Conecte-se à internet para alterar a senha.'), findsOneWidget);
    expect(acesso.verificacoes, greaterThan(antes));
    acesso.mudar(liberado);
    await t.pump();
    expect(find.text('Conecte-se à internet para alterar a senha.'), findsNothing);
  });

  testar('durante a troca, Voltar espera o resultado e um segundo OK não repete', Aparelho.tv, liberado, rota: Rotas.config, (t) async {
    await tocar(t, 'Alterar senha');
    repo.demora = const Duration(seconds: 5);
    await preencher(t, 'velha1', 'novinha', 'novinha');
    await tocar(t, 'Salvar nova senha');
    await tocar(t, 'Salvando…');
    await t.binding.handlePopRoute();
    await t.pump();
    expect(alterar, findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await pausa(t);
    expect(repo.trocas, hasLength(1));
    expect(find.textContaining('Senha alterada.'), findsOneWidget);
    expect(onde(t), 'Voltar');
    await t.binding.handlePopRoute();
    await pausa(t);
    expect(alterar, findsNothing);
  });

  testar('sem login o botão não aparece', Aparelho.celular, liberado, rota: Rotas.config, comRepo: () => _Repo(conectado: false), (t) async {
    expect(find.text('Sair da conta'), findsOneWidget);
    expect(find.text('Alterar senha'), findsNothing);
  });
  testar('no modo de desenvolvedor o botão não aparece', Aparelho.celular,
      EstadoAcesso(decisao: DecisaoAcesso.liberado, info: _info(), modoDesenvolvedor: true), rota: Rotas.config, (t) async {
    expect(find.text('Renovar mensalidade'), findsOneWidget);
    expect(find.text('Alterar senha'), findsNothing);
  });

  for (final a in [Aparelho.tv, Aparelho.windows]) {
    for (final tam in const [Size(960, 540), Size(1280, 720)]) {
      testar('alterar senha pelas setas ($tam)', a, liberado, rota: Rotas.config, tam: tam, (t) async {
        // Das abas das Configurações até o botão, só com as setas.
        await tecla(t, dir);
        for (var i = 0; i < 6 && onde(t) != 'Alterar senha'; i++) {
          await tecla(t, onde(t) == 'Renovar mensalidade' ? dir : cima);
        }
        expect(onde(t), 'Alterar senha');
        await tecla(t, a == Aparelho.windows ? LogicalKeyboardKey.enter : ok);
        await pausa(t);
        const ordem = ['Senha atual', 'Nova senha', 'Confirme a nova senha', 'Salvar nova senha', 'Voltar'];
        for (final (i, item) in ordem.indexed) {
          if (i > 0) await tecla(t, baixo);
          expect(onde(t), item);
        }
        if (a == Aparelho.windows) {
          await tecla(t, dir);
          expect(onde(t), 'Voltar');
        }
        for (final item in ordem.reversed.skip(1)) {
          await tecla(t, cima);
          expect(onde(t), item);
        }
        if (a == Aparelho.windows) {
          for (final item in ordem.skip(1)) {
            await tecla(t, LogicalKeyboardKey.tab);
            expect(onde(t), item);
          }
          await tecla(t, cima, 4);
        }
        // Tudo preenchido: OK em "Salvar" troca; o Voltar fecha.
        await preencher(t, 'velha1', 'novinha', 'novinha');
        await t.testTextInput.receiveAction(TextInputAction.done);
        await pausa(t);
        expect(repo.trocas, [('velha1', 'novinha')]);
        expect(onde(t), 'Voltar');
        a == Aparelho.windows ? await tecla(t, LogicalKeyboardKey.escape) : await t.binding.handlePopRoute();
        await pausa(t);
        expect(alterar, findsNothing);
      });
    }
  }

  testar('o teclado da TV não cobre o campo em uso', Aparelho.tv, liberado, rota: Rotas.config, tam: const Size(960, 540), (t) async {
    await tocar(t, 'Alterar senha');
    for (final (i, r) in ['Senha atual', 'Nova senha', 'Confirme a nova senha'].indexed) {
      if (i > 0) await tecla(t, baixo);
      expect(onde(t), r);
      await tecla(t, ok);
      t.view.viewInsets = const FakeViewPadding(bottom: 280);
      await pausa(t);
      expect(t.getRect(caixa(r)).bottom, lessThanOrEqualTo(260), reason: r);
      expect(t.getRect(caixa(r)).top, greaterThanOrEqualTo(0), reason: r);
      t.view.viewInsets = FakeViewPadding.zero;
      await t.testTextInput.receiveAction(TextInputAction.next);
      await pausa(t, 2);
    }
    await tecla(t, esq);
  });

  testar('o teclado da TV não cobre o usuário na tela "Esqueceu a senha?"', Aparelho.tv, semSessao, tam: const Size(960, 540), (t) async {
    await abrirEsqueci(t);
    await tecla(t, ok);
    t.view.viewInsets = const FakeViewPadding(bottom: 280);
    await pausa(t);
    expect(t.getRect(caixa('Nome de usuário')).bottom, lessThanOrEqualTo(260));
  });
}
