import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/device_profile.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/atualizacao/atualizacao_controller.dart';
import '../../data/atualizacao/versao_publicada.dart';

// Fora do protótipo (pedido do PROMPT_LIGACAO_PAINEL §5): "Atualização
// disponível" e "Atualização obrigatória", montadas com os componentes e
// tokens do protótipo (`.st-card`, `.btn`, Sora/Unbounded).

/// Progresso, erro e aviso de permissão do download (usado nas duas telas).
class PainelBaixarAtualizacao extends ConsumerWidget {
  const PainelBaixarAtualizacao({super.key, this.agoraNao, this.autofocus = true});

  /// `null` na obrigatória (não há "Agora não").
  final VoidCallback? agoraNao;
  final bool autofocus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(atualizacaoProvider);
    final ctrl = ref.read(atualizacaoProvider.notifier);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (e.baixando) ...[
          VnBarraProgresso(valor: e.progresso, altura: 6),
          const SizedBox(height: 8),
          Text(
            e.progresso == null ? 'Baixando…' : 'Baixando… ${((e.progresso ?? 0) * 100).round()}%',
            textAlign: TextAlign.center,
            style: VnTipo.sora(12.5, cor: VnCor.mu),
          ),
          const SizedBox(height: 14),
        ],
        if (e.erro != null) ...[
          Text(
            e.erro!,
            textAlign: TextAlign.center,
            style: VnTipo.sora(13, cor: VnCor.erro),
          ),
          const SizedBox(height: 12),
        ],
        if (e.precisaPermissao) ...[
          Text(
            'Para instalar, ligue "Permitir desta fonte" (instalar apps desconhecidos) para o VNEXUS TV e volte para cá.',
            textAlign: TextAlign.center,
            style: VnTipo.sora(13, cor: VnCor.avisoTx, altura: 1.5),
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            VnBotao(
              texto: e.baixando ? 'Baixando…' : 'Atualizar',
              icone: Icons.system_update_rounded,
              primario: true,
              autofocus: autofocus,
              onTap: e.baixando ? () {} : ctrl.atualizar,
            ),
            if (agoraNao != null) VnBotao(texto: 'Agora não', onTap: agoraNao!),
          ],
        ),
      ],
    );
  }
}

/// Cartão "Atualização disponível" (versão, notas, Atualizar / Agora não).
class CaixaAtualizacaoDisponivel extends ConsumerWidget {
  const CaixaAtualizacaoDisponivel({super.key, required this.aoFechar});
  final VoidCallback aoFechar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tv = ref.watch(isTvProvider);
    final v = ref.watch(atualizacaoProvider.select((e) => e.publicada));
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          constraints: BoxConstraints(maxWidth: tv ? 560 : 420),
          margin: const EdgeInsets.all(20),
          padding: tv ? const EdgeInsets.all(34) : const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
          // `.st-card`
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1A1726), Color(0xFF0E0C18)],
            ),
            border: Border.all(color: VnCor.linha),
          ),
          child: _ConteudoAtualizacao(
            titulo: 'Atualização disponível',
            versao: v,
            filho: PainelBaixarAtualizacao(
              agoraNao: () async {
                await ref.read(atualizacaoProvider.notifier).agoraNao();
                aoFechar();
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ConteudoAtualizacao extends StatelessWidget {
  const _ConteudoAtualizacao({required this.titulo, required this.versao, required this.filho});
  final String titulo;
  final VersaoPublicada? versao;
  final Widget filho;

  @override
  Widget build(BuildContext context) {
    final notas = versao?.notas;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: VnIconeAtualizacao(cor: vnAcc(context))),
          const SizedBox(height: 16),
          Text(titulo, textAlign: TextAlign.center, style: VnTipo.unbounded(20, peso: 700)),
          if (versao?.versao != null) ...[
            const SizedBox(height: 8),
            Text(
              'Versão ${versao!.versao}',
              textAlign: TextAlign.center,
              style: VnTipo.sora(13.5, cor: VnCor.mu),
            ),
          ],
          if (notas != null) ...[
            const SizedBox(height: 14),
            Text(
              notas,
              textAlign: TextAlign.center,
              style: VnTipo.sora(13.5, cor: const Color(0xFFC9C4E0), altura: 1.6),
            ),
          ],
          const SizedBox(height: 20),
          filho,
        ],
      ),
    );
  }
}

/// Ícone no quadrado arredondado das telas de acesso (`.st-card .ic`).
class VnIconeAtualizacao extends StatelessWidget {
  const VnIconeAtualizacao({super.key, required this.cor});
  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
    width: 74,
    height: 74,
    decoration: BoxDecoration(
      color: cor.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(24),
      boxShadow: [BoxShadow(color: cor.withValues(alpha: .25), blurRadius: 40)],
    ),
    child: Icon(Icons.system_update_rounded, size: 34, color: cor),
  );
}

/// Mostra a caixa "Atualização disponível" por cima da tela atual.
Future<void> mostrarAtualizacaoDisponivel(NavigatorState nav) {
  return nav.push(
    RawDialogRoute<void>(
      barrierDismissible: false,
      barrierColor: const Color(0xB3000000),
      transitionDuration: Duration.zero,
      pageBuilder: (ctx, _, _) => PopScope(
        // Voltar = "Agora não" só fecha; não dispensa a versão.
        child: CaixaAtualizacaoDisponivel(aoFechar: () => Navigator.of(ctx).pop()),
      ),
    ),
  );
}
