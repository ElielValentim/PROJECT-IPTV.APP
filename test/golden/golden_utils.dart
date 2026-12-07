import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';

/// Utilidades dos testes de imagem (golden): fontes embutidas (Sora,
/// Unbounded e ícones Material) e molduras de celular (390×844) e TV (1280×720).

bool _fontesCarregadas = false;

Future<ByteData> _ler(String caminho) async {
  final b = await File(caminho).readAsBytes();
  return ByteData.view(Uint8List.fromList(b).buffer);
}

Future<void> carregarFontes() async {
  if (_fontesCarregadas) return;
  _fontesCarregadas = true;
  for (final (familia, arquivo) in const [
    ('Sora', 'assets/fonts/Sora.ttf'),
    ('Unbounded', 'assets/fonts/Unbounded.ttf'),
  ]) {
    await (FontLoader(familia)..addFont(_ler(arquivo))).load();
  }
  // Ícones Material do próprio SDK do Flutter (procura subindo a partir do executável).
  var d = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    for (final nome in ['MaterialIcons-Regular.otf', 'materialicons-regular.otf']) {
      final f = File('${d.path}/bin/cache/artifacts/material_fonts/$nome');
      if (f.existsSync()) {
        await (FontLoader('MaterialIcons')..addFont(_ler(f.path))).load();
        return;
      }
    }
    d = d.parent;
  }
}

/// Tamanhos das capturas (iguais às do protótipo).
const tamCelular = Size(390, 844);
const tamTv = Size(1280, 720);

Future<void> prepararTela(WidgetTester t, {required bool tv}) async {
  // Leitura de arquivo real precisa sair do relógio falso do teste.
  await t.runAsync(carregarFontes);
  final tam = tv ? tamTv : tamCelular;
  VnRelogio.horaFixa = DateTime(2026, 11, 26, 21, 38);
  // TV: foco do controle remoto visível; celular: toque (sem anel).
  FocusManager.instance.highlightStrategy =
      tv ? FocusHighlightStrategy.alwaysTraditional : FocusHighlightStrategy.alwaysTouch;
  addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
  t.view.devicePixelRatio = tv ? 1.0 : 2.0;
  t.view.physicalSize = Size(tam.width * t.view.devicePixelRatio, tam.height * t.view.devicePixelRatio);
  addTearDown(t.view.reset);
}

/// App com o tema do VNEXUS TV. No celular, reserva a área do topo como num
/// aparelho com câmera (44 px) para comparar com as capturas do protótipo.
Widget appDemo(Widget filho, {required bool tv}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: construirTema(CorDestaque.magenta.cor),
  scrollBehavior: const VnRolagem(),
  home: MediaQuery(
    data: MediaQueryData(
      size: tv ? tamTv : tamCelular,
      padding: tv ? EdgeInsets.zero : const EdgeInsets.only(top: 44, bottom: 20),
      devicePixelRatio: tv ? 1 : 2,
    ),
    child: VnModo(tv: tv, child: filho),
  ),
);

/// Moldura com a navegação do app: barra inferior (celular) ou menu lateral (TV).
Widget comNavegacao(Widget tela, {required bool tv, required int aba}) {
  const tabs = [
    VnItemNav('Início', Icons.home_outlined, iconeAtivo: Icons.home_rounded),
    VnItemNav('Ao vivo', Icons.live_tv_outlined, iconeAtivo: Icons.live_tv_rounded),
    VnItemNav('Filmes', Icons.theaters_outlined, iconeAtivo: Icons.theaters_rounded),
    VnItemNav('Séries', Icons.video_library_outlined, iconeAtivo: Icons.video_library_rounded),
    VnItemNav('Minha lista', Icons.favorite_border_rounded, iconeAtivo: Icons.favorite_rounded),
  ];
  const nav = [
    VnItemNav('Busca', Icons.search_rounded),
    VnItemNav('Início', Icons.home_outlined, iconeAtivo: Icons.home_rounded),
    VnItemNav('TV ao vivo', Icons.live_tv_outlined, iconeAtivo: Icons.live_tv_rounded),
    VnItemNav('Guia', Icons.event_note_outlined),
    VnItemNav('Filmes', Icons.theaters_outlined, iconeAtivo: Icons.theaters_rounded),
    VnItemNav('Séries', Icons.video_library_outlined, iconeAtivo: Icons.video_library_rounded),
    VnItemNav('Minha lista', Icons.favorite_border_rounded, iconeAtivo: Icons.favorite_rounded),
    VnItemNav('Configurações', Icons.settings_outlined),
  ];
  if (tv) {
    // aba no índice do celular → índice do menu da TV
    const mapa = [1, 2, 4, 5, 6, 0, 3, 7];
    return Scaffold(
      backgroundColor: VnCor.app,
      body: VnFundo(
        child: Row(
          children: [
            VnRail(itens: nav, selecionado: aba < 0 ? -1 : mapa[aba], onSelecionar: (_) {}, onPerfil: () {}),
            Expanded(child: tela),
          ],
        ),
      ),
    );
  }
  return Scaffold(
    backgroundColor: VnCor.app,
    body: VnFundo(child: SafeArea(bottom: false, child: tela)),
    bottomNavigationBar: VnBottomNav(itens: tabs, selecionado: aba, onSelecionar: (_) {}),
  );
}

/// Espera imagens, animações e timers curtos assentarem.
Future<void> assentar(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 50));
  // Deixa as imagens dos assets (logo) decodificarem de verdade.
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await t.pump(const Duration(milliseconds: 50));
  await t.pump(const Duration(seconds: 1));
}
