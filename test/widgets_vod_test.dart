import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/features/player/widgets_vod.dart';

Widget _app(Widget filho) => MaterialApp(
  theme: construirTema(CorDestaque.magenta.cor),
  home: Scaffold(body: Center(child: filho)),
);

void main() {
  group('Cartão Próximo episódio', () {
    testWidgets('inicia sozinho quando a contagem zera', (t) async {
      bool? automatico;
      await t.pumpWidget(_app(CartaoProximoEpisodio(
        titulo: 'T1:E5 · Contra o Tempo',
        contagem: 5,
        onProximo: (a) => automatico = a,
        onAssistirCreditos: () {},
      )));
      expect(find.text('Próximo em 5'), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
      expect(find.text('Próximo em 3'), findsOneWidget);
      await t.pump(const Duration(seconds: 4));
      expect(automatico, isTrue);
    });

    testWidgets('"Assistir créditos" cancela', (t) async {
      var creditos = false;
      var proximo = false;
      var mostrar = true;
      await t.pumpWidget(StatefulBuilder(
        builder: (ctx, set) => _app(mostrar
            ? CartaoProximoEpisodio(
                titulo: 'T1:E5 · X',
                contagem: 5,
                onProximo: (_) => proximo = true,
                onAssistirCreditos: () => set(() {
                  creditos = true;
                  mostrar = false;
                }),
              )
            : const SizedBox()),
      ));
      await t.tap(find.text('Assistir créditos'));
      await t.pump();
      await t.pump(const Duration(seconds: 6));
      expect(creditos, isTrue);
      expect(proximo, isFalse);
    });

    testWidgets('sem reprodução automática: botão sem contagem', (t) async {
      bool? automatico;
      await t.pumpWidget(_app(CartaoProximoEpisodio(
        titulo: 'T1:E5 · X',
        onProximo: (a) => automatico = a,
        onAssistirCreditos: () {},
      )));
      expect(find.text('Próximo episódio'), findsWidgets);
      await t.pump(const Duration(seconds: 20));
      expect(automatico, isNull);
      await t.tap(find.text('Próximo episódio').last);
      expect(automatico, isFalse);
    });
  });

  testWidgets('Pular abertura recebe o foco na TV', (t) async {
    var pulou = false;
    await t.pumpWidget(_app(BotaoPularAbertura(rotulo: 'Pular abertura', focar: true, onTap: () => pulou = true)));
    await t.pump();
    final foco = FocusManager.instance.primaryFocus;
    expect(foco?.debugLabel, 'pular-abertura');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    expect(pulou, isTrue);
  });

  testWidgets('Painel de episódios: abas, atual destacado e escolha', (t) async {
    int? escolhido;
    final eps = [
      for (var n = 1; n <= 3; n++) EpisodioPainel(temporada: 1, numero: n, titulo: 'Ep $n', concluido: n == 1),
      const EpisodioPainel(temporada: 2, numero: 1, titulo: 'Volta', progresso: 0.4),
    ];
    await t.pumpWidget(_app(SizedBox(
      width: 400,
      height: 600,
      child: PainelEpisodios(episodios: eps, atual: 3, onEscolher: (i) => escolhido = i),
    )));
    // Abre na temporada do episódio atual (T2).
    expect(find.text('1. Volta'), findsOneWidget);
    expect(find.text('1. Ep 1'), findsNothing);
    await t.tap(find.text('Temporada 1'));
    await t.pump();
    expect(find.text('2. Ep 2'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await t.tap(find.text('2. Ep 2'));
    expect(escolhido, 1);
  });

  testWidgets('Bloqueio de tela: dois toques para liberar', (t) async {
    var liberou = false;
    await t.pumpWidget(_app(SizedBox(width: 600, height: 400, child: CamadaBloqueio(onDesbloquear: () => liberou = true))));
    expect(find.textContaining('Tela bloqueada'), findsOneWidget);
    await t.tap(find.byType(CamadaBloqueio));
    await t.pump(const Duration(milliseconds: 400)); // espera descartar toque duplo
    expect(find.textContaining('Desbloquear controles?'), findsOneWidget);
    expect(liberou, isFalse);
    await t.tap(find.byType(CamadaBloqueio));
    await t.pump(const Duration(milliseconds: 400));
    expect(liberou, isTrue);
    await t.pump(const Duration(seconds: 4));
  });
}
