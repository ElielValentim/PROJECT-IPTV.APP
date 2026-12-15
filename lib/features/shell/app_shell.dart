import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/tv/foco_rail.dart';
import '../../core/widgets/vn/vn.dart';
import '../../router/rotas.dart';
import '../avisos/avisos.dart';
import '../listas/listas_controller.dart';

class _ItemMenu {
  const _ItemMenu(this.rota, this.nav);
  final String rota;
  final VnItemNav nav;
}

/// `NAV` do protótipo (menu lateral da TV).
const _menuTv = [
  _ItemMenu(Rotas.busca, VnItemNav('Busca', Icons.search_rounded)),
  _ItemMenu(Rotas.inicio, VnItemNav('Início', Icons.home_outlined, iconeAtivo: Icons.home_rounded)),
  _ItemMenu(Rotas.aoVivo, VnItemNav('TV ao vivo', Icons.live_tv_outlined, iconeAtivo: Icons.live_tv_rounded)),
  _ItemMenu(Rotas.guia, VnItemNav('Guia', Icons.event_note_outlined)),
  _ItemMenu(Rotas.filmes, VnItemNav('Filmes', Icons.theaters_outlined, iconeAtivo: Icons.theaters_rounded)),
  _ItemMenu(Rotas.series, VnItemNav('Séries', Icons.video_library_outlined, iconeAtivo: Icons.video_library_rounded)),
  _ItemMenu(Rotas.minhaLista, VnItemNav('Minha lista', Icons.favorite_border_rounded, iconeAtivo: Icons.favorite_rounded)),
  _ItemMenu(Rotas.config, VnItemNav('Configurações', Icons.settings_outlined)),
];

/// `TABS` do protótipo (barra inferior do celular).
const _menuCelular = [
  _ItemMenu(Rotas.inicio, VnItemNav('Início', Icons.home_outlined, iconeAtivo: Icons.home_rounded)),
  _ItemMenu(Rotas.aoVivo, VnItemNav('Ao vivo', Icons.live_tv_outlined, iconeAtivo: Icons.live_tv_rounded)),
  _ItemMenu(Rotas.filmes, VnItemNav('Filmes', Icons.theaters_outlined, iconeAtivo: Icons.theaters_rounded)),
  _ItemMenu(Rotas.series, VnItemNav('Séries', Icons.video_library_outlined, iconeAtivo: Icons.video_library_rounded)),
  _ItemMenu(Rotas.minhaLista, VnItemNav('Minha lista', Icons.favorite_border_rounded, iconeAtivo: Icons.favorite_rounded)),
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
    // Detalhe de filme/série acende a aba correspondente.
    if (local.startsWith('${Rotas.filme}/')) return itens.indexWhere((m) => m.rota == Rotas.filmes);
    if (local.startsWith('${Rotas.serie}/')) return itens.indexWhere((m) => m.rota == Rotas.series);
    // Busca/Configurações/Guia no celular ficam no cabeçalho: nenhuma aba muda.
    if (local.startsWith(Rotas.guia)) return 1;
    return -1;
  }

  Future<void> _voltar(BuildContext context) async {
    // Detalhe aberto por cima: Voltar volta para a tela anterior.
    if (GoRouter.of(context).canPop()) {
      GoRouter.of(context).pop();
      return;
    }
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
        backgroundColor: VnCor.app,
        body: VnFundo(
          // Setas entre o menu lateral e o conteúdo (o conteúdo fica num
          // Navigator aninhado, com FocusScope próprio): DECISOES 56.
          child: FocoRailTv(
            rail: VnRail(
              itens: [for (final m in _menuTv) m.nav],
              selecionado: _indice(_menuTv),
              onSelecionar: (i) => context.go(_menuTv[i].rota),
              onPerfil: () => context.go(Rotas.config),
            ),
            conteudo: FocusTraversalGroup(child: corpo),
          ),
        ),
      );
    }

    final idx = _indice(_menuCelular);
    return Scaffold(
      backgroundColor: VnCor.app,
      body: VnFundo(child: SafeArea(bottom: false, child: corpo)),
      bottomNavigationBar: VnBottomNav(
        itens: [for (final m in _menuCelular) m.nav],
        selecionado: idx,
        onSelecionar: (i) => context.go(_menuCelular[i].rota),
      ),
    );
  }
}
