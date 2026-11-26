import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/comuns.dart';
import '../../router/rotas.dart';

/// Endereço interno que não existe (link antigo, seção removida...).
class TelaNaoEncontrada extends StatelessWidget {
  const TelaNaoEncontrada({super.key, required this.titulo});
  final String titulo;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FundoMarca(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EstadoMensagem(
              icone: Icons.search_off_rounded,
              titulo: titulo,
              mensagem: 'Este conteúdo não está disponível.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              autofocus: true,
              onPressed: () => context.canPop() ? context.pop() : context.go(Rotas.inicio),
              icon: const Icon(Icons.home_rounded),
              label: const Text('Voltar'),
            ),
          ],
        ),
      ),
    ),
  );
}
