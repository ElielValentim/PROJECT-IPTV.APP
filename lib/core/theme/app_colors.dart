import 'package:flutter/material.dart';

/// Paleta oficial do VNEXUS TV (tirada do logo e do protótipo aprovado).
class AppColors {
  AppColors._();

  static const Color bg = Color(0xFF05040A);
  static const Color bgElevado = Color(0xFF0E0B1A);
  static const Color tx = Color(0xFFF4F2FF);
  static const Color mu = Color(0xFF9D97B8);
  static const Color card = Color(0x0DFFFFFF); // branco 5%
  static const Color line = Color(0x17FFFFFF); // branco 9%

  static const Color magenta = Color(0xFFFF3DC8);
  static const Color violeta = Color(0xFF8B5CF6);
  static const Color ciano = Color(0xFF22D3EE);
  static const Color ambar = Color(0xFFFFB020);

  static const Color erro = Color(0xFFFF5C7A);
  static const Color sucesso = Color(0xFF34D399);

  static const List<Color> gradienteMarca = [
    Color(0xFFFF4FD8),
    Color(0xFF8B5CF6),
    Color(0xFF22D3EE),
    Color(0xFFFFB020),
  ];

  static const LinearGradient gradiente = LinearGradient(
    colors: gradienteMarca,
  );
}

/// Opções de cor de destaque (Configurações → Aparência).
enum CorDestaque {
  magenta('Magenta', AppColors.magenta),
  ciano('Ciano', AppColors.ciano),
  ambar('Âmbar', AppColors.ambar),
  violeta('Violeta', AppColors.violeta);

  const CorDestaque(this.rotulo, this.cor);
  final String rotulo;
  final Color cor;

  static CorDestaque porNome(String? nome) => CorDestaque.values.firstWhere(
    (c) => c.name == nome,
    orElse: () => CorDestaque.magenta,
  );
}
