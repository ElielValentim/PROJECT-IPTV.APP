import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/comuns.dart';
import '../../router/rotas.dart';

/// "Mais" (celular): atalhos para Busca, Guia e Configurações.
class MaisScreen extends StatelessWidget {
  const MaisScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(IconData i, String t, String rota) => Card(
      child: ListTile(
        leading: Icon(i),
        title: Text(t),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.go(rota),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const LogoVnexus(altura: 34)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          item(Icons.search_rounded, 'Busca', Rotas.busca),
          item(Icons.grid_view_rounded, 'Guia de programação', Rotas.guia),
          item(Icons.settings_rounded, 'Configurações', Rotas.config),
        ],
      ),
    );
  }
}
