import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/suporte_whatsapp.dart';

/// Moldura das telas de acesso (login, aguardando, vencido...).
/// Na TV, o QR Code do WhatsApp fica ao lado; no celular, um botão embaixo.
class LayoutAcesso extends ConsumerWidget {
  const LayoutAcesso({
    super.key,
    this.icone,
    required this.titulo,
    this.mensagem,
    this.filhos = const [],
    this.mostrarSuporte = true,
    this.mensagemWhatsapp,
    this.rotuloWhatsapp = 'Falar no WhatsApp',
    this.mostrarLogo = true,
  });

  final IconData? icone;
  final String titulo;
  final String? mensagem;
  final List<Widget> filhos;
  final bool mostrarSuporte;
  final String? mensagemWhatsapp;
  final String rotuloWhatsapp;
  final bool mostrarLogo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isTvProvider);
    final destaque = Theme.of(context).colorScheme.primary;

    final conteudo = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mostrarLogo) ...[
          LogoVnexus(altura: isTv ? 90 : 100),
          const SizedBox(height: 24),
        ],
        if (icone != null) ...[
          Icon(icone, size: 48, color: destaque),
          const SizedBox(height: 14),
        ],
        Text(
          titulo,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        if (mensagem != null) ...[
          const SizedBox(height: 12),
          Text(
            mensagem!,
            textAlign: TextAlign.center,
            style: AppText.sora(15, cor: AppColors.mu, altura: 1.5),
          ),
        ],
        const SizedBox(height: 24),
        ...filhos,
        if (mostrarSuporte && !isTv) ...[
          const SizedBox(height: 16),
          SuporteWhatsapp(mensagem: mensagemWhatsapp, rotulo: rotuloWhatsapp),
        ],
      ],
    );

    return Scaffold(
      body: FundoMarca(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isTv ? 48 : 24,
                vertical: 24,
              ),
              child: isTv
                  ? ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 980),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            flex: 3,
                            child: FocusTraversalGroup(child: conteudo),
                          ),
                          if (mostrarSuporte) ...[
                            const SizedBox(width: 56),
                            Container(width: 1, height: 260, color: AppColors.line),
                            const SizedBox(width: 56),
                            SuporteWhatsapp(mensagem: mensagemWhatsapp),
                          ],
                        ],
                      ),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: conteudo,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha "rótulo: valor" usada nas telas de conta e mensalidade.
class LinhaInfo extends StatelessWidget {
  const LinhaInfo(this.rotulo, this.valor, {super.key});
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(rotulo, style: AppText.sora(14, cor: AppColors.mu))),
        Flexible(
          child: Text(
            valor,
            textAlign: TextAlign.right,
            style: AppText.sora(14, peso: 600, cor: AppColors.tx),
          ),
        ),
      ],
    ),
  );
}

String formatarData(DateTime? d) {
  if (d == null) return '—';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}
