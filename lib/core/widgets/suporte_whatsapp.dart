import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/supabase/acesso_controller.dart';
import '../constants.dart';
import '../device/device_profile.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'vn/vn_animacoes.dart';

/// Abre o WhatsApp de suporte (no celular). Retorna `false` se não conseguir.
Future<bool> abrirWhatsapp(String numero, {String? mensagem}) async {
  final uri = Uri.parse(linkWhatsapp(numero, mensagem: mensagem));
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// "Renovar": abre o WhatsApp do suporte (na TV, mostra o número).
Future<void> abrirWhatsappSuporte(BuildContext context, WidgetRef ref) async {
  final numero = ref.read(whatsappSuporteProvider);
  final teste = ref.read(acessoProvider).info?.testeAte != null;
  final ok = !ref.read(isTvProvider) &&
      await abrirWhatsapp(
        numero,
        mensagem: teste ? 'Olá! Estou no teste grátis do VNEXUS TV e quero assinar.' : 'Olá! Quero renovar minha mensalidade do VNEXUS TV.',
      );
  if (!ok && context.mounted) {
    VnToast.mostrar(context, 'Fale com o suporte no WhatsApp: ${formatarWhatsapp(numero)}');
  }
}

/// Suporte por WhatsApp: botão no celular e QR Code (com o número) na TV.
class SuporteWhatsapp extends ConsumerWidget {
  const SuporteWhatsapp({
    super.key,
    this.mensagem,
    this.rotulo = 'Falar no WhatsApp',
    this.tamanhoQr = 150,
  });

  final String? mensagem;
  final String rotulo;
  final double tamanhoQr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isTvProvider);
    final numero = ref.watch(whatsappSuporteProvider);

    if (isTv) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: QrImageView(
              data: linkWhatsapp(numero, mensagem: mensagem),
              size: tamanhoQr,
              backgroundColor: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Suporte no WhatsApp',
            style: AppText.sora(12, cor: AppColors.mu),
          ),
          Text(
            formatarWhatsapp(numero),
            style: AppText.sora(18, peso: 700, cor: AppColors.tx),
          ),
        ],
      );
    }

    return OutlinedButton.icon(
      onPressed: () async {
        final ok = await abrirWhatsapp(numero, mensagem: mensagem);
        if (!ok && context.mounted) {
          VnToast.mostrar(context, 'Não foi possível abrir o WhatsApp. Número: ${formatarWhatsapp(numero)}');
        }
      },
      icon: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
      label: Text(rotulo),
    );
  }
}
