import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/data/conexao/medidas.dart';
import 'package:vnexus_tv/data/conexao/teste_conexao.dart';
import 'package:vnexus_tv/data/supabase/lista_conta_api.dart';
import 'package:vnexus_tv/features/conexao/teste_conexao_screen.dart';

import 'golden/golden_utils.dart';

class _Falso extends TesteConexao {
  _Falso(this.resposta) : super(ClientePainel(token: ({bool renovar = false}) async => null, deviceId: () async => 'd'));
  final Future<ResultadoConexao?> resposta;
  int inicios = 0;
  bool cancelado = false;

  @override
  Future<ResultadoConexao?> executar({void Function(EtapaTeste etapa, double? fracao)? aoAndar}) {
    inicios++;
    aoAndar?.call(EtapaTeste.download, .5);
    return resposta;
  }

  @override
  void cancelar() => cancelado = true;
}

void main() {
  Future<void> abrir(WidgetTester t, _Falso f, Size tam) async {
    await t.runAsync(carregarFontes);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = tam;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [isTvProvider.overrideWithValue(true), testeConexaoProvider.overrideWithValue(() => f)],
      child: MaterialApp(
        theme: construirTema(CorDestaque.magenta.cor),
        builder: (_, c) => VnModo(tv: true, child: c!),
        home: Builder(builder: (c) => Center(child: TextButton(onPressed: () => TesteConexaoScreen.abrir(c), child: const Text('abrir')))),
      ),
    ));
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  for (final tam in const [Size(360, 740), Size(960, 540), Size(1280, 720)]) {
    testWidgets('avisa do gasto, só começa quando a pessoa pede e mostra os números ($tam)', (t) async {
      final espera = Completer<ResultadoConexao?>();
      final f = _Falso(espera.future);
      await abrir(t, f, tam);
      expect(find.textContaining('gasta cerca de 15 MB'), findsOneWidget);
      expect(f.inicios, 0);
      await t.tap(find.text('Começar o teste'));
      await t.pump();
      expect(find.text('Medindo o download…'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);
      espera.complete(ResultadoConexao(medidoEm: DateTime(2026), downloadMbps: 93.46, latenciaMs: 21, requisicoes: 40, falhas: 2));
      await t.pump();
      await t.pump();
      expect(find.text('93,5 Mbps'), findsOneWidget);
      expect(find.text('2 de 40'), findsOneWidget);
      expect(find.text('Não foi possível medir'), findsNWidgets(3));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('erro do painel aparece em português; sair da tela cancela', (t) async {
    final espera = Completer<ResultadoConexao?>();
    final f = _Falso(espera.future);
    await abrir(t, f, const Size(1280, 720));
    await t.tap(find.text('Começar o teste'));
    await t.pump();
    espera.completeError(const ErroPainel('muitos_testes', 'Você já fez vários testes nesta hora.'));
    await t.pump();
    await t.pump();
    expect(find.text('Você já fez vários testes nesta hora.'), findsOneWidget);
    expect(find.text('Testar de novo'), findsOneWidget);
    await t.tap(find.text('Voltar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(f.cancelado, isTrue);
  });
}
