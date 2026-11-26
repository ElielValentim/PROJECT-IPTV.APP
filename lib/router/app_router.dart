import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/comum/tela_em_construcao.dart';
import '../features/shell/app_shell.dart';
import '../features/splash/splash_screen.dart';
import 'rotas.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: Rotas.splash,
    routes: [
      GoRoute(path: Rotas.splash, builder: (_, _) => const SplashScreen()),
      for (final r in [
        Rotas.login,
        Rotas.cadastro,
        Rotas.aguardando,
        Rotas.bloqueado,
        Rotas.vencido,
        Rotas.manutencao,
        Rotas.atualizacao,
        Rotas.limiteTelas,
        Rotas.conectarLista,
      ])
        GoRoute(path: r, builder: (_, _) => TelaEmConstrucao(titulo: r)),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(local: state.uri.path, child: child),
        routes: [
          for (final (rota, titulo) in [
            (Rotas.inicio, 'Início'),
            (Rotas.aoVivo, 'TV ao vivo'),
            (Rotas.filmes, 'Filmes'),
            (Rotas.series, 'Séries'),
            (Rotas.guia, 'Guia de programação'),
            (Rotas.busca, 'Busca'),
            (Rotas.config, 'Configurações'),
            (Rotas.mais, 'Mais'),
          ])
            GoRoute(
              path: rota,
              pageBuilder: (_, _) =>
                  NoTransitionPage(child: TelaEmConstrucao(titulo: titulo)),
            ),
        ],
      ),
    ],
    errorBuilder: (_, _) =>
        const TelaEmConstrucao(titulo: 'Página não encontrada'),
  );
});

/// Transição padrão (fade curto, leve em TV Box).
CustomTransitionPage<void> paginaFade(Widget child, GoRouterState state) =>
    CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 180),
      transitionsBuilder: (_, a, _, c) => FadeTransition(opacity: a, child: c),
    );
