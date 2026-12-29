import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants.dart';
import '../../core/device/device_profile.dart';
import '../../core/tv/entrada_windows.dart';
import '../../core/tv/vizinhos_foco.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/suporte_whatsapp.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/supabase/acesso_controller.dart';

/// Moldura das telas de acesso, nos dois estilos do protótipo:
/// - **formulário** (`.ob`, sem [icone]): login, cadastro — alinhado à esquerda;
///   na TV, o cartão de QR Code do WhatsApp fica ao lado (`.qrcard`);
/// - **cartão** (`.st-card`, com [icone]): aguardando, vencido, bloqueado…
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
    this.corIcone = VnCor.ambar,
    this.mostrarAviso = true,
    this.botaoNoWindows = false,
    this.rodape = const [],
  });

  final IconData? icone;
  final String titulo;
  final String? mensagem;
  final List<Widget> filhos;
  final bool mostrarSuporte;
  final String? mensagemWhatsapp;
  final String rotuloWhatsapp;
  final bool mostrarLogo;
  final Color corIcone;

  /// "O VNEXUS TV é apenas um reprodutor…" no rodapé do formulário.
  final bool mostrarAviso;

  /// No Windows, mostra o botão do WhatsApp: no formulário, no lugar do QR Code;
  /// no cartão, junto com ele.
  final bool botaoNoWindows;

  /// Itens do formulário depois do WhatsApp.
  final List<Widget> rodape;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tv = ref.watch(isTvProvider);
    final numero = ref.watch(whatsappSuporteProvider);
    final fundo = BoxDecoration(
      color: VnCor.app,
      gradient: RadialGradient(
        // radial-gradient(50% 60% at 0% 0%, rgba(255,61,200,.18), transparent)
        center: const Alignment(-1, -1),
        radius: .75,
        colors: [VnCor.acc.withValues(alpha: .18), VnCor.app],
      ),
    );
    final corpo = icone == null ? _formulario(context, tv, numero) : _cartao(context, tv, numero);
    return Scaffold(
      backgroundColor: VnCor.app,
      body: DecoratedBox(
        decoration: fundo,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(1, 1),
              radius: .75,
              colors: [VnCor.ciano.withValues(alpha: .10), Colors.transparent],
            ),
          ),
          // O fundo cobre a tela toda mesmo com pouco conteúdo.
          child: SizedBox.expand(child: SafeArea(child: corpo)),
        ),
      ),
    );
  }

  Widget _whatsBotao(BuildContext context, String numero, {String? rotulo}) => _BotaoWhats(
    rotulo: rotulo ?? 'Fale com a VNEXUS TV',
    onTap: () async {
      final ok = await abrirWhatsapp(numero, mensagem: mensagemWhatsapp);
      if (!ok && context.mounted) {
        VnToast.mostrar(context, 'WhatsApp: ${formatarWhatsapp(numero)}');
      }
    },
  );

  Widget _aviso() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(Icons.shield_outlined, size: 20, color: VnCor.mu),
      const SizedBox(width: 12),
      Expanded(child: Text(AppConst.avisoLegal, style: VnTipo.sora(12, cor: VnCor.mu, altura: 1.6))),
    ],
  );

  Widget _formulario(BuildContext context, bool tv, String numero) {
    final qr = tv && !(botaoNoWindows && entradaWindows);
    final esquerda = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mostrarLogo) Align(alignment: Alignment.centerLeft, child: LogoVnexus(altura: tv ? 70 : 66)),
        SizedBox(height: tv ? 26 : 22),
        Text(titulo, style: VnTipo.unbounded(tv ? 34 : 25, peso: 700, altura: 1.05)),
        if (mensagem != null) ...[
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text(mensagem!, style: VnTipo.sora(14, cor: const Color(0xFFC6C0DC), altura: 1.6)),
          ),
        ],
        const SizedBox(height: 18),
        ...filhos,
        if (mostrarSuporte && !qr) ...[
          const SizedBox(height: 16),
          Align(alignment: Alignment.centerLeft, child: VizinhosFoco.marca('whatsapp', _whatsBotao(context, numero))),
          const SizedBox(height: 10),
          Text('WhatsApp ${formatarWhatsapp(numero)}', style: VnTipo.sora(13, cor: VnCor.mu)),
        ],
        ...rodape,
        if (mostrarAviso) ...[
          const SizedBox(height: 22),
          _aviso(),
        ],
      ],
    );
    if (!tv) {
      return SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 30), child: esquerda);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 30, 56, 30),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(flex: 11, child: SingleChildScrollView(child: FocusTraversalGroup(child: esquerda))),
          const SizedBox(width: 40),
          Expanded(flex: 10, child: mostrarSuporte && qr ? Center(child: SingleChildScrollView(child: _CartaoQr(numero: numero, mensagem: mensagemWhatsapp))) : const SizedBox()),
        ],
      ),
    );
  }

  Widget _cartao(BuildContext context, bool tv, String numero) {
    final card = Container(
      constraints: const BoxConstraints(maxWidth: 560),
      padding: tv ? const EdgeInsets.all(34) : const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x14FFFFFF), Color(0x05FFFFFF)],
        ),
        border: Border.all(color: VnCor.linha),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: corIcone.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: corIcone.withValues(alpha: .25), blurRadius: 40)],
              ),
              child: Icon(icone, size: 34, color: corIcone),
            ),
          ),
          const SizedBox(height: 16),
          Text(titulo, textAlign: TextAlign.center, style: VnTipo.unbounded(tv ? 24 : 20, peso: 700)),
          if (mensagem != null) ...[
            const SizedBox(height: 10),
            Text(mensagem!, textAlign: TextAlign.center, style: VnTipo.sora(13.5, cor: const Color(0xFFC9C4E0), altura: 1.6)),
          ],
          const SizedBox(height: 18),
          ...filhos,
          if (mostrarSuporte && (!tv || (botaoNoWindows && entradaWindows))) ...[
            const SizedBox(height: 12),
            Center(
              child: VnBotao(
                texto: rotuloWhatsapp,
                icone: Icons.chat_rounded,
                onTap: () async {
                  final ok = await abrirWhatsapp(numero, mensagem: mensagemWhatsapp);
                  if (!ok && context.mounted) {
                    VnToast.mostrar(context, 'WhatsApp: ${formatarWhatsapp(numero)}');
                  }
                },
              ),
            ),
          ],
        ],
      ),
    );
    if (!tv) {
      return Center(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: card));
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(40),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(width: 560, child: FocusTraversalGroup(child: card)),
            if (mostrarSuporte) ...[
              const SizedBox(width: 40),
              SizedBox(width: 380, child: _CartaoQr(numero: numero, mensagem: mensagemWhatsapp)),
            ],
          ],
        ),
      ),
    );
  }
}

/// `.btn.wa` — botão verde do WhatsApp.
class _BotaoWhats extends StatelessWidget {
  const _BotaoWhats({required this.rotulo, required this.onTap});
  final String rotulo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => VnFoco(
    raio: VnRaio.botao,
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFF25D366),
        borderRadius: BorderRadius.circular(VnRaio.botao),
        boxShadow: const [BoxShadow(color: Color(0x5925D366), blurRadius: 26, offset: Offset(0, 8))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.chat_rounded, size: 20, color: Color(0xFF04210F)),
          const SizedBox(width: 10),
          Text(rotulo, style: VnTipo.sora(14, peso: 600, cor: const Color(0xFF04210F))),
        ],
      ),
    ),
  );
}

/// `.qrcard` — "Fale com a VNEXUS TV" com QR Code do WhatsApp (TV).
class _CartaoQr extends StatelessWidget {
  const _CartaoQr({required this.numero, this.mensagem});
  final String numero;
  final String? mensagem;

  @override
  Widget build(BuildContext context) {
    const verde = Color(0xFF25D366);
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x14FFFFFF), Color(0x05FFFFFF)],
        ),
        border: Border.all(color: VnCor.linha),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: verde)),
            child: Text('FALE CONOSCO', style: VnTipo.sora(11, peso: 600, cor: verde)),
          ),
          const SizedBox(height: 18),
          Container(
            width: 200,
            height: 200,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: QrImageView(data: linkWhatsapp(numero, mensagem: mensagem), backgroundColor: Colors.white, padding: EdgeInsets.zero),
          ),
          const SizedBox(height: 18),
          Text('Fale com a VNEXUS TV', style: VnTipo.unbounded(18, peso: 700)),
          const SizedBox(height: 6),
          Text(
            'Aponte a câmera do celular para o código e abra nossa conversa no WhatsApp.',
            textAlign: TextAlign.center,
            style: VnTipo.sora(13, cor: const Color(0xFFC2BCD8), altura: 1.55),
          ),
          const SizedBox(height: 8),
          Text(formatarWhatsapp(numero), style: VnTipo.unbounded(24, peso: 600, cor: verde, espacamento: 1)),
          const SizedBox(height: 6),
          Text('Cadastro, liberação, renovação e suporte', style: VnTipo.sora(11.5, cor: VnCor.mu)),
        ],
      ),
    );
  }
}

/// `.st-row` — linha "rótulo: valor" das telas de conta e mensalidade.
class LinhaInfo extends StatelessWidget {
  const LinhaInfo(this.rotulo, this.valor, {super.key, this.corValor, this.ponto = false});
  final String rotulo;
  final String valor;
  final Color? corValor;

  /// Bolinha colorida antes do valor ("● Aguardando liberação").
  final bool ponto;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(color: const Color(0x40000000), borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        Expanded(child: Text(rotulo, style: VnTipo.sora(13, cor: VnCor.mu))),
        if (ponto) ...[
          Container(width: 9, height: 9, decoration: BoxDecoration(color: corValor ?? Colors.white, shape: BoxShape.circle)),
          const SizedBox(width: 7),
        ],
        Flexible(
          child: Text(valor, textAlign: TextAlign.right, style: VnTipo.sora(13, peso: 600, cor: corValor ?? Colors.white)),
        ),
      ],
    ),
  );
}

String formatarData(DateTime? d) {
  if (d == null) return '—';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}
