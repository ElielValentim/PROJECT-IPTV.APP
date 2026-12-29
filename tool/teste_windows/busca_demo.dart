import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/tv/garantir_foco.dart';
import 'package:vnexus_tv/core/tv/voltar_desktop.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/data/iptv/modelos.dart';
import 'package:vnexus_tv/data/local/catalogo_repository.dart';
import 'package:vnexus_tv/data/local/database.dart';
import 'package:vnexus_tv/data/local/listas_store.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/features/ao_vivo/ao_vivo_screen.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';
import 'package:vnexus_tv/features/busca/escopo_busca.dart';
import 'package:vnexus_tv/features/filmes/vod_screen.dart';
import 'package:vnexus_tv/features/listas/listas_controller.dart';
import 'package:vnexus_tv/features/shell/app_shell.dart';
import 'package:vnexus_tv/router/rotas.dart';

/// Teste manual do APP-18 numa janela real do Windows: telas do app, banco em
/// memória com 50 mil itens fictícios, sem conta e sem rede. Não vai para o APK
/// nem o instalador. `flutter build windows --profile -t tool/teste_windows/busca_demo.dart`
/// Preferências em memória: nada do app instalado é lido nem gravado.
void anotar(String s) {
  final p = Platform.environment['ENTRADA_LOG'];
  if (p != null) File(p).writeAsStringSync('$s\n', mode: FileMode.append);
}

/// Netflix com cerca de metade dos itens, para ver o filtro grande (APP-19).
String _cat(int i, String outra) => i.isEven ? 'net' : ['hbo', 'lan', 'dis', outra][i ~/ 2 % 4];

class _Listas extends ListasController {
  @override
  EstadoListas build() => const EstadoListas(
    carregado: true,
    contaLida: true,
    ativaId: 'L',
    listas: [ListaConfig(id: 'L', nome: 'Lista de teste', tipo: TipoLista.m3u, origem: OrigemLista.admin)],
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({'cfg.previaAutomatica': false});
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase(NativeDatabase.memory());
  const nomes = ['Homem-Aranha', 'Homem Aranha 2', 'Homem de Ferro', 'Rocky 2', 'Rocky 3', 'Coração de Aço'];
  const a = ['Sombra', 'Fronteira', 'Estrela', 'Caminho', 'Segredo', 'Noite', 'Cidade', 'Reino', 'Viagem', 'Tempestade'];
  const b = ['Perdida', 'Dourado', 'Infinita', 'Selvagem', 'Vermelha', 'Distante', 'Proibido', 'Eterna', 'Gelada'];
  List<String> gerar(int n) => [...nomes, for (var i = 0; i < n; i++) '${a[i % 10]} ${b[i % 9]} ${i ~/ 90}'];
  await CatalogoRepository(db).substituirCatalogo('L', Catalogo(
    categorias: [
      const CategoriaItem(tipo: TipoConteudo.filme, id: 'cf', nome: 'Ação'),
      for (final t in [TipoConteudo.filme, TipoConteudo.serie])
        for (final (id, n) in [('net', 'Netflix'), ('hbo', 'HBO Max'), ('lan', 'Lançamentos'), ('dis', 'Disney+')]) CategoriaItem(tipo: t, id: id, nome: n),
      const CategoriaItem(tipo: TipoConteudo.serie, id: 'cs', nome: 'Drama'),
      const CategoriaItem(tipo: TipoConteudo.aoVivo, id: 'ca', nome: 'Abertos'),
    ],
    canais: [for (final (i, n) in ['ESPN', 'SBT', 'Esporte Teste', ...gerar(5000)].indexed) CanalItem(id: 'c$i', nome: n, categoriaId: 'ca', numero: i + 1, ordem: i)],
    filmes: [for (final (i, n) in gerar(35000).indexed) FilmeItem(id: 'f$i', nome: n, categoriaId: _cat(i, 'cf'), ordem: i)],
    series: [for (final (i, n) in gerar(10000).indexed) SerieItem(id: 's$i', nome: n, categoriaId: _cat(i, 'cs'), ordem: i)],
  ));
  NoTransitionPage<void> pag(Widget w) => NoTransitionPage(child: w);
  final rotas = GoRouter(initialLocation: Rotas.filmes, routes: [
    ShellRoute(
      builder: (_, s, child) => AppShell(local: s.uri.path, child: child),
      routes: [
        GoRoute(path: Rotas.filmes, pageBuilder: (_, _) => pag(const VodScreen(key: ValueKey('f'), tipo: TipoConteudo.filme))),
        GoRoute(path: Rotas.series, pageBuilder: (_, _) => pag(const VodScreen(key: ValueKey('s'), tipo: TipoConteudo.serie))),
        GoRoute(path: Rotas.aoVivo, pageBuilder: (_, _) => pag(const AoVivoScreen())),
        for (final r in [Rotas.inicio, Rotas.guia, Rotas.config, Rotas.minhaLista])
          GoRoute(path: r, pageBuilder: (_, _) => pag(Center(child: VnBotao(texto: 'Tela de teste', onTap: () {})))),
        for (final r in [Rotas.filme, Rotas.serie])
          GoRoute(path: '$r/:id', pageBuilder: (_, s) => pag(Center(child: VnBotao(texto: 'Abriu ${s.pathParameters['id']}', autofocus: true, onTap: () {})))),
        GoRoute(path: Rotas.busca, pageBuilder: (_, s) {
          final e = EscopoBusca.de(s.uri.queryParameters['escopo']);
          return pag(BuscaScreen(key: ValueKey(e), escopo: e));
        }),
      ],
    ),
  ]);
  String? antes;
  FocusManager.instance.addListener(() {
    final f = FocusManager.instance.primaryFocus;
    final agora = '${f.runtimeType} ${f?.rect}';
    if (agora != antes) anotar('${DateTime.now().toIso8601String().substring(14)} foco: $agora');
    antes = agora;
  });
  // Quadros lentos enquanto se digita: mostra se a interface trava.
  WidgetsBinding.instance.addTimingsCallback((l) {
    for (final q in l) {
      if (q.buildDuration.inMilliseconds > 32) anotar('quadro lento: ${q.buildDuration.inMilliseconds} ms');
    }
  });
  runApp(ProviderScope(
    overrides: [
      isTvProvider.overrideWithValue(true),
      sharedPrefsProvider.overrideWithValue(prefs),
      databaseProvider.overrideWithValue(db),
      listasProvider.overrideWith(_Listas.new),
      sincronizacaoAutomaticaProvider.overrideWithValue(null),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: construirTema(CorDestaque.magenta.cor),
      scrollBehavior: const VnRolagem(),
      routerConfig: rotas,
      builder: (_, c) => VnModo(
        tv: true,
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: .9,
          maxScaleFactor: 1.2,
          child: VoltarDesktop(child: GarantirFocoTv(ativo: true, mudancas: rotas.routerDelegate, child: c!)),
        ),
      ),
    ),
  ));
}
