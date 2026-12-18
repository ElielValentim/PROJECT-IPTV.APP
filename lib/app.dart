import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/aviso_global.dart';
import 'data/falhas/falhas_controller.dart';
import 'data/atualizacao/atualizacao_controller.dart';
import 'data/atualizacao/versao_publicada.dart';
import 'features/atualizacao/telas_atualizacao.dart';
import 'router/rotas.dart';
import 'core/device/device_profile.dart';
import 'core/theme/app_theme.dart';
import 'core/tv/garantir_foco.dart';
import 'core/tv/voltar_desktop.dart';
import 'data/local/preferences.dart';
import 'l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'router/app_router.dart';
import 'core/widgets/vn/vn.dart';

class VnexusApp extends ConsumerWidget {
  const VnexusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final destaque = ref.watch(settingsProvider.select((s) => s.destaque));
    final isTv = ref.watch(isTvProvider);
    // Registro de falhas de reprodução: envia a fila ao abrir, ao voltar a rede e a cada 15 min.
    ref.watch(falhasProvider);

    return MaterialApp.router(
      title: 'VNEXUS TV',
      debugShowCheckedModeBanner: false,
      theme: construirTema(destaque.cor),
      darkTheme: construirTema(destaque.cor),
      themeMode: ThemeMode.dark,
      scrollBehavior: const VnRolagem(),
      routerConfig: router,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Na TV o OK do controle (select) também ativa botões e itens.
      shortcuts: isTv
          ? {
              ...WidgetsApp.defaultShortcuts,
              const SingleActivator(LogicalKeyboardKey.select):
                  const ActivateIntent(),
            }
          : null,
      builder: (context, child) {
        // Mantém o tamanho do texto sob controle em TVs com escala exagerada.
        final mq = MediaQuery.of(context);
        final escala = mq.textScaler.clamp(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.2,
        );
        // `disableAnimations: false`: widgets que leem o MediaQuery também não
        // obedecem ao "Remover animações" do sistema (DECISOES; ver VnBinding).
        return MediaQuery(
          data: mq.copyWith(textScaler: escala, disableAnimations: false),
          child: VnModo(
            tv: isTv,
            child: _AvisosGlobais(
              overlay: () => router.routerDelegate.navigatorKey.currentState?.overlay,
              tv: isTv,
              child: _AtualizacaoDisponivel(
                router: router,
                child: GarantirFocoTv(
                  ativo: isTv,
                  mudancas: router.routerDelegate,
                  // Esc como Voltar só no computador (Windows).
                  child: VoltarDesktop(child: child ?? const SizedBox.shrink()),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Mostra com o `VnToast` os avisos de [avisoGlobalProvider].
class _AvisosGlobais extends ConsumerStatefulWidget {
  const _AvisosGlobais({required this.overlay, required this.tv, required this.child});
  final OverlayState? Function() overlay;
  final bool tv;
  final Widget child;

  @override
  ConsumerState<_AvisosGlobais> createState() => _AvisosGlobaisState();
}

class _AvisosGlobaisState extends ConsumerState<_AvisosGlobais> {
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = ref.read(avisoGlobalProvider).stream.listen((texto) {
      final o = widget.overlay();
      if (o != null && o.mounted) VnToast.mostrarEm(o, texto, tv: widget.tv);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Mostra "Atualização disponível" (fora do protótipo) quando o painel publica
/// uma versão nova. Nunca por cima do player: espera a pessoa sair dele.
class _AtualizacaoDisponivel extends ConsumerStatefulWidget {
  const _AtualizacaoDisponivel({required this.router, required this.child});
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<_AtualizacaoDisponivel> createState() => _AtualizacaoDisponivelState();
}

class _AtualizacaoDisponivelState extends ConsumerState<_AtualizacaoDisponivel> {
  bool _aberta = false;
  bool _pendente = false;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_rotaMudou);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_rotaMudou);
    super.dispose();
  }

  String get _local => widget.router.routerDelegate.currentConfiguration.uri.path;

  void _rotaMudou() {
    if (_pendente) _tentar();
  }

  void _tentar() {
    if (_aberta || ref.read(atualizacaoProvider).tipo != TipoAtualizacao.disponivel) return;
    final nav = widget.router.routerDelegate.navigatorKey.currentState;
    // Sem tela pronta, no player ou na splash: mostra depois.
    if (nav == null || _local == Rotas.player || _local == Rotas.splash || _local == Rotas.atualizacao) {
      _pendente = true;
      return;
    }
    _pendente = false;
    _aberta = true;
    mostrarAtualizacaoDisponivel(nav).whenComplete(() => _aberta = false);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(atualizacaoProvider.select((a) => a.tipo), (_, tipo) {
      if (tipo == TipoAtualizacao.disponivel) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _tentar());
      } else {
        _pendente = false;
      }
    });
    return widget.child;
  }
}
