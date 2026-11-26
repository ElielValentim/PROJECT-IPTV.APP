import 'package:flutter/material.dart';

import '../../core/widgets/comuns.dart';

/// Tela provisória usada enquanto a funcionalidade não fica pronta.
class TelaEmConstrucao extends StatelessWidget {
  const TelaEmConstrucao({super.key, required this.titulo});
  final String titulo;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: EstadoMensagem(
      icone: Icons.construction_rounded,
      titulo: titulo,
      mensagem: 'Esta tela está em construção.',
    ),
  );
}
