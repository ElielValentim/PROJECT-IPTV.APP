import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/data/local/preferencias_vod.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/features/player/widgets_vod.dart';

Future<ProviderContainer> _container() async {
  final p = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(p)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('Padrões de fábrica', () {
    test('instalação nova = tudo automático', () async {
      SharedPreferences.setMockInitialValues({});
      final c = await _container();
      final pv = c.read(preferenciasVodProvider('L1'));
      expect(pv.autoProximo, isTrue);
      expect(pv.contagem, 10);
      expect(pv.pularAberturaAuto, isTrue);
      expect(pv.retomarAuto, isTrue);
      expect(pv.lembrarFaixas, isTrue);
      expect(pv.perguntarAssistindo, isTrue);
      final cfg = c.read(settingsProvider);
      expect(cfg.previaAutomatica, isTrue);
      expect(cfg.idiomaAudio, AppSettings.idiomaAudioPadrao);
    });

    test('atualização com valores antigos false migra uma vez para os novos padrões', () async {
      SharedPreferences.setMockInitialValues({
        'vod.L1.autoProximo': false,
        'vod.L1.pularAberturaAuto': false,
        'vod.L1.perguntarAssistindo': false,
        'vod.L1.contagem': 5,
        'cfg.idiomaAudio': '',
        'cfg.destaque': 'ciano', // escolha visual não é mexida
      });
      final p = await SharedPreferences.getInstance();
      expect(await migrarPreferencias(p), isTrue);
      final c = await _container();
      final pv = c.read(preferenciasVodProvider('L1'));
      expect(pv.autoProximo, isTrue);
      expect(pv.pularAberturaAuto, isTrue);
      expect(pv.perguntarAssistindo, isTrue);
      expect(pv.contagem, 10);
      expect(c.read(settingsProvider).idiomaAudio, AppSettings.idiomaAudioPadrao);
      expect(p.getString('cfg.destaque'), 'ciano');
      // Só uma vez.
      expect(await migrarPreferencias(p), isFalse);
    });

    test('depois que o usuário desliga, continua desligado após reiniciar', () async {
      SharedPreferences.setMockInitialValues({'prefs_version': versaoPreferencias});
      final c = await _container();
      final ctrl = c.read(preferenciasVodProvider('L1').notifier);
      await ctrl.atualizar(c.read(preferenciasVodProvider('L1')).copyWith(autoProximo: false));
      final p = await SharedPreferences.getInstance();
      expect(await migrarPreferencias(p), isFalse); // não apaga a escolha
      final c2 = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(p)]);
      addTearDown(c2.dispose);
      expect(c2.read(preferenciasVodProvider('L1')).autoProximo, isFalse);
    });

    test('abrir as Configurações (só ler) não grava nada', () async {
      SharedPreferences.setMockInitialValues({});
      final c = await _container();
      c.read(preferenciasVodProvider('L1'));
      c.read(settingsProvider);
      final p = await SharedPreferences.getInstance();
      expect(p.getKeys(), isEmpty);
    });

    test('mudar uma opção grava só ela', () async {
      SharedPreferences.setMockInitialValues({});
      final c = await _container();
      final ctrl = c.read(preferenciasVodProvider('L1').notifier);
      await ctrl.atualizar(c.read(preferenciasVodProvider('L1')).copyWith(contagem: 15));
      final p = await SharedPreferences.getInstance();
      expect(p.getKeys(), {'vod.L1.contagem'});
    });

    test('"Restaurar padrões" volta tudo ao de fábrica', () async {
      SharedPreferences.setMockInitialValues({'prefs_version': versaoPreferencias});
      final c = await _container();
      final ctrl = c.read(preferenciasVodProvider('L1').notifier);
      await ctrl.atualizar(const PreferenciasVod(
        autoProximo: false,
        contagem: 5,
        pularAberturaAuto: false,
        retomarAuto: false,
        lembrarFaixas: false,
        perguntarAssistindo: false,
      ));
      await ctrl.desligarPuloAutomatico('s1');
      await ctrl.restaurar();
      final pv = c.read(preferenciasVodProvider('L1'));
      expect(pv.autoProximo && pv.pularAberturaAuto && pv.retomarAuto && pv.lembrarFaixas && pv.perguntarAssistindo, isTrue);
      expect(pv.contagem, 10);
      expect(pv.seriesSemPuloAuto, isEmpty);
    });

    test('pulo automático desligado só para a série do "Voltar"', () async {
      SharedPreferences.setMockInitialValues({});
      final c = await _container();
      await c.read(preferenciasVodProvider('L1').notifier).desligarPuloAutomatico('s1');
      final pv = c.read(preferenciasVodProvider('L1'));
      expect(pv.puloAutomatico('s1'), isFalse);
      expect(pv.puloAutomatico('s2'), isTrue);
    });

    test('áudio e legenda lembrados por série', () async {
      SharedPreferences.setMockInitialValues({});
      final c = await _container();
      final ctrl = c.read(preferenciasVodProvider('L1').notifier);
      await ctrl.salvarFaixas('s1', const FaixasSerie(audio: 'lang:eng', legenda: 'lang:por'));
      final f = ctrl.faixas('s1')!;
      expect(f.audio, 'lang:eng');
      expect(f.legenda, 'lang:por');
      expect(ctrl.faixas('s2'), isNull);
    });
  });

  group('Componentes automáticos', () {
    Widget app(Widget w) => MaterialApp(
      theme: construirTema(CorDestaque.magenta.cor),
      home: Scaffold(body: Center(child: w)),
    );

    testWidgets('sem mexer em nada: cartão aparece e o próximo começa ao zerar', (t) async {
      const pv = PreferenciasVod.fabrica;
      bool? automatico;
      await t.pumpWidget(app(CartaoProximoEpisodio(
        titulo: 'T1:E2 · Ponto Cego',
        contagem: pv.autoProximo ? pv.contagem : null,
        onProximo: (a) => automatico = a,
        onAssistirCreditos: () {},
      )));
      expect(find.text('Próximo em 10'), findsOneWidget);
      await t.pump(const Duration(seconds: 11));
      expect(automatico, isTrue);
    });

    testWidgets('retomada automática com o botão "Começar do início"', (t) async {
      var doInicio = false;
      await t.pumpWidget(app(BotaoDiscreto(rotulo: 'Começar do início', icone: Icons.replay_rounded, onTap: () => doInicio = true)));
      await t.tap(find.text('Começar do início'));
      expect(doInicio, isTrue);
    });

    testWidgets('pulo automático com "Voltar" desfazendo', (t) async {
      var voltou = false;
      await t.pumpWidget(app(AvisoPuloAutomatico(onVoltar: () => voltou = true)));
      expect(find.text('Abertura pulada'), findsOneWidget);
      await t.tap(find.text('Voltar'));
      expect(voltou, isTrue);
    });
  });
}
