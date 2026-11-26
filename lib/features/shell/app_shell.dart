import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/focus_card.dart';
import '../../core/widgets/comuns.dart';
import '../../router/rotas.dart';
import '../avisos/avisos.dart';
import '../listas/listas_controller.dart';

class _ItemMenu {
  const _ItemMenu(this.rota, this.rotulo, this.icone);
  final String rota;
  final String rotulo;
  final IconData icone;
}

const _menuTv = [
  _ItemMenu(Rotas.inicio, 'Início', Icons.home_rounded),
  _ItemMenu(Rotas.aoVivo, 'TV ao vivo', Icons.live_tv_rounded),
  _ItemMenu(Rotas.filmes, 'Filmes', Icons.movie_rounded),
  _ItemMenu(Rotas.series, 'Séries', Icons.video_library_rounded),
  _ItemMenu(Rotas.guia, 'Guia', Icons.grid_view_rounded),
  _ItemMenu(Rotas.busca, 'Busca', Icons.search_rounded),
  _ItemMenu(Rotas.config, 'Configurações', Icons.settings_rounded),
];

const _menuCelular = [
  _ItemMenu(Rotas.inicio, 'Início', Icons.home_rounded),
  _ItemMenu(Rotas.aoVivo, 'Ao vivo', Icons.live_tv_rounded),
  _ItemMenu(Rotas.filmes, 'Filmes', Icons.movie_rounded),
  _ItemMenu(Rotas.series, 'Séries', Icons.video_library_rounded),
  _ItemMenu(Rotas.mais, 'Mais', Icons.menu_rounded),
];

/// Estrutura com menu: lateral na TV, barra inferior no celular.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child, required this.local});

  final Widget child;
  final String local;

  int _indice(List<_ItemMenu> itens) {
    for (var i = 0; i < itens.length; i++) {
      if (local.startsWith(itens[i].rota)) return i;
    }
    if (local.startsWith(Rotas.busca) ||
        local.startsWith(Rotas.config) ||
        local.startsWith(Rotas.guia)) {
      return itens.length - 1;
    }
    return 0;
  }

  Future<void> _voltar(BuildContext context) async {
    if (!local.startsWith(Rotas.inicio)) {
      context.go(Rotas.inicio);
      return;
    }
    final sair = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sair do VNEXUS TV?'),
        content: const Text('Deseja fechar o aplicativo?'),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (sair == true) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isTvProvider);
    // Atualiza a lista em segundo plano quando tem mais de 24 h (e o guia, 12 h).
    ref.watch(sincronizacaoAutomaticaProvider);

    final corpo = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _voltar(context);
      },
      child: CamadaAvisos(child: child),
    );

    if (isTv) {
      return Scaffold(
        body: Row(
          children: [
            _MenuLateral(itens: _menuTv, selecionado: _indice(_menuTv)),
            Expanded(
              child: FocusTraversalGroup(child: corpo),
            ),
          ],
        ),
      );
    }

    final idx = _indice(_menuCelular);
    return Scaffold(
      body: SafeArea(bottom: false, child: corpo),
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (i) => context.go(_menuCelular[i].rota),
        destinations: [
          for (final item in _menuCelular)
            NavigationDestination(icon: Icon(item.icone), label: item.rotulo),
        ],
      ),
    );
  }
}

/// Menu lateral da TV: recolhido (só ícones) e expande quando recebe foco.
class _MenuLateral extends StatefulWidget {
  const _MenuLateral({required this.itens, required this.selecionado});
  final List<_ItemMenu> itens;
  final int selecionado;

  @override
  State<_MenuLateral> createState() => _MenuLateralState();
}

class _MenuLateralState extends State<_MenuLateral> {
  bool _aberto = false;

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) => setState(() => _aberto = f),
      child: FocusTraversalGroup(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: _aberto ? 240 : 84,
          decoration: BoxDecoration(
            color: _aberto ? AppColors.bgElevado : AppColors.bg,
            border: const Border(right: BorderSide(color: AppColors.line)),
            boxShadow: _aberto
                ? [const BoxShadow(color: Colors.black54, blurRadius: 30)]
                : null,
          ),
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: LogoVnexus(altura: _aberto ? 52 : 34),
              ),
              const SizedBox(height: 24),
              for (var i = 0; i < widget.itens.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: FocusCard(
                    escala: 1.03,
                    raio: 12,
                    corFundoFoco: destaque.withValues(alpha: 0.18),
                    selecionado: i == widget.selecionado && !_aberto,
                    mostrarBorda: true,
                    onTap: () => context.go(widget.itens[i].rota),
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Icon(
                            widget.itens[i].icone,
                            color: i == widget.selecionado
                                ? destaque
                                : AppColors.mu,
                          ),
                          if (_aberto) ...[
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                widget.itens[i].rotulo,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.sora(
                                  15,
                                  peso: i == widget.selecionado ? 700 : 500,
                                  cor: AppColors.tx,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
