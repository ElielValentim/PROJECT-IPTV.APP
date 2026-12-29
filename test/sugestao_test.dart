import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/tv/tv_text_field.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/data/sugestoes/sugestao_api.dart';
import 'package:vnexus_tv/data/supabase/lista_conta_api.dart';
import 'package:vnexus_tv/features/sugestoes/sugestao_screen.dart';

import 'golden/golden_utils.dart';

/// Respostas simuladas do contrato §11; nada sai para a rede.
class _Adaptador implements HttpClientAdapter {
  _Adaptador(this.responder);
  (int, Object?) Function(RequestOptions o) responder;
  final pedidos = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    pedidos.add(o);
    final (status, corpo) = responder(o);
    if (status == 0) throw DioException.connectionError(requestOptions: o, reason: 'sem rede');
    return ResponseBody.fromString(jsonEncode(corpo), status);
  }

  @override
  void close({bool force = false}) {}
}

DeviceProfile _perfil(String plataforma, {required bool tv}) =>
    DeviceProfile(isTv: tv, plataforma: plataforma, modelo: 'Teste', marca: '', versaoApp: '1.0.11');

void main() {
  (SugestaoApi, _Adaptador) montar((int, Object?) Function(RequestOptions) f) {
    final a = _Adaptador(f);
    return (
      SugestaoApi(ClientePainel(
        token: ({bool renovar = false}) async => renovar ? 'novo' : 'velho',
        deviceId: () async => 'aparelho-de-teste',
        dio: Dio()..httpClientAdapter = a,
      )),
      a,
    );
  }

  const ok = {'ok': true, 'id': 'x', 'removeu_dados': false};
  Matcher erro(String codigo) => throwsA(isA<ErroPainel>().having((e) => e.codigo, 'codigo', codigo));
  Future<bool> enviar(SugestaoApi api, String t) => api.enviar(t, plataforma: 'celular', versaoApp: '1.0.11');

  test('rota, cabeçalhos e só os três campos do contrato', () async {
    final (api, a) = montar((_) => (200, ok));
    expect(await enviar(api, '  Linha 1\r\nLinha 2 \n'), isFalse);
    final p = a.pedidos.single;
    expect(p.method, 'POST');
    expect(p.uri.toString(), 'https://admintv.vnexustec.com.br/api/app/sugestao');
    expect(p.headers['Authorization'], 'Bearer velho');
    expect(p.headers['X-Device-Id'], 'aparelho-de-teste');
    expect(jsonDecode(p.data as String), {'texto': 'Linha 1\nLinha 2', 'plataforma': 'celular', 'versao_app': '1.0.11'});
  });

  test('limite de 1000 como o servidor conta; vazio e longo nem saem do aparelho', () async {
    final (api, a) = montar((_) => (200, {...ok, 'removeu_dados': true}));
    expect(SugestaoApi.limite, 1000);
    expect(await enviar(api, '😀' * 1000), isTrue);
    expect(a.pedidos, hasLength(1));
    await expectLater(enviar(api, 'a' * 1001), erro('texto_longo'));
    await expectLater(enviar(api, ' \n '), erro('texto_vazio'));
    expect(a.pedidos, hasLength(1));
  });

  test('erros do contrato viram mensagem em português', () async {
    for (final (status, codigo) in const [
      (400, 'texto_vazio'), (400, 'texto_longo'), (400, 'dados_invalidos'), (401, 'sem_login'),
      (403, 'conta_pendente'), (429, 'limite_diario'), (503, 'indisponivel'),
    ]) {
      final (api, _) = montar((_) => (status, {'erro': codigo}));
      await expectLater(enviar(api, 'oi'), erro(codigo));
    }
    final (api, _) = montar((_) => (500, 'x'));
    await expectLater(enviar(api, 'oi'), erro('indisponivel'));
  });

  test('não reenvia: rede caída e erro do servidor fazem um pedido só', () async {
    for (final status in [0, 400, 429, 503]) {
      final (api, a) = montar((_) => (status, {'erro': 'indisponivel'}));
      await expectLater(enviar(api, 'oi'), throwsA(isA<ErroPainel>()));
      expect(a.pedidos, hasLength(1), reason: 'status $status');
    }
    // 401 é recusa antes de gravar: renova o token e tenta uma vez.
    final (api, a) = montar((o) => o.headers['Authorization'] == 'Bearer novo' ? (200, ok) : (401, {'erro': 'sem_login'}));
    await enviar(api, 'oi');
    expect(a.pedidos, hasLength(2));
  });

  test('a opção aparece no celular e no Windows; na TV, não', () {
    expect(SugestaoScreen.disponivel(_perfil('celular', tv: false)), isTrue);
    expect(SugestaoScreen.disponivel(_perfil('windows', tv: true)), isTrue);
    for (final p in ['android_tv', 'tv_box', 'fire_tv']) {
      expect(SugestaoScreen.disponivel(_perfil(p, tv: true)), isFalse);
    }
  });

  Future<void> abrir(WidgetTester t, SugestaoApi api, Size tam, {required bool windows}) async {
    await t.runAsync(carregarFontes);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = tam;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        isTvProvider.overrideWithValue(windows),
        deviceProfileProvider.overrideWithValue(_perfil(windows ? 'windows' : 'celular', tv: windows)),
        sugestaoApiProvider.overrideWithValue(api),
      ],
      child: MaterialApp(
        theme: construirTema(CorDestaque.magenta.cor),
        builder: (_, c) => VnModo(tv: windows, child: c!),
        home: Builder(builder: (c) => Center(child: TextButton(onPressed: () => SugestaoScreen.abrir(c), child: const Text('abrir')))),
      ),
    ));
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  Future<void> tocar(WidgetTester t, String texto) async {
    await t.ensureVisible(find.text(texto));
    await t.pump();
    await t.tap(find.text(texto));
    for (var i = 0; i < 5; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (tam, windows) in const [(Size(360, 740), false), (Size(820, 1180), false), (Size(960, 540), true), (Size(1280, 720), true)]) {
    testWidgets('avisa sobre senha, só envia no toque, guarda o texto no erro ($tam)', (t) async {
      final (api, a) = montar((_) => (0, null));
      await abrir(t, api, tam, windows: windows);
      expect(find.text('Não escreva usuário, senha nem o endereço da sua lista.'), findsOneWidget);
      await t.enterText(find.byType(TextFormField), 'O guia some às vezes');
      await t.pump(const Duration(seconds: 5));
      expect(find.text('20 de 1000 caracteres'), findsOneWidget);
      expect(a.pedidos, isEmpty);

      await tocar(t, 'Enviar');
      expect(a.pedidos, hasLength(1));
      expect(find.textContaining('Não foi possível confirmar o envio'), findsOneWidget);
      expect(find.text('O guia some às vezes'), findsOneWidget);
      await t.pump(const Duration(minutes: 5));
      expect(a.pedidos, hasLength(1));

      a.responder = (_) => (200, {...ok, 'removeu_dados': true});
      await tocar(t, 'Enviar');
      expect(a.pedidos, hasLength(2));
      expect(find.text('Mensagem enviada. Obrigado!'), findsOneWidget);
      expect(find.textContaining('parecia endereço ou senha'), findsOneWidget);
      expect(t.takeException(), isNull);
      await tocar(t, 'Voltar');
      expect(find.text('abrir'), findsOneWidget);
    });
  }

  testWidgets('texto longo não é cortado nem enviado', (t) async {
    final (api, a) = montar((_) => (200, ok));
    await abrir(t, api, const Size(360, 740), windows: false);
    await t.enterText(find.byType(TextFormField), 'a' * 1005);
    await t.pump();
    expect(find.text('1005 de 1000 caracteres'), findsOneWidget);
    await tocar(t, 'Enviar');
    expect(find.textContaining('passou de 1000'), findsOneWidget);
    expect(a.pedidos, isEmpty);
  });

  testWidgets('Windows: do campo, a seta para baixo vai para Enviar', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      final (api, _) = montar((_) => (200, ok));
      await abrir(t, api, const Size(1280, 720), windows: true);
      bool foco(Finder f) => FocusManager.instance.primaryFocus!.context!
          .findAncestorWidgetOfExactType<VnBotao>()?.texto == (t.widget(f) as VnBotao).texto;
      expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<TvTextField>(), isNotNull);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pump(const Duration(milliseconds: 300));
      expect(foco(find.widgetWithText(VnBotao, 'Enviar')), isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pump(const Duration(milliseconds: 300));
      expect(foco(find.widgetWithText(VnBotao, 'Voltar')), isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.pump(const Duration(milliseconds: 300));
      expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<TvTextField>(), isNotNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
