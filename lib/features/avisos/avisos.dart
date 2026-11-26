import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/local/preferences.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/auth_repository.dart';
import '../../data/supabase/modelos_acesso.dart';

class Aviso {
  const Aviso({required this.id, required this.titulo, required this.mensagem, required this.urgente});
  final String id;
  final String titulo;
  final String mensagem;
  final bool urgente;
}

/// Avisos ativos para todos ou para o usuário (recarrega em tempo real).
class AvisosController extends Notifier<List<Aviso>> {
  static const _chaveLidos = 'avisos.lidos';
  StreamSubscription<String>? _sub;

  @override
  List<Aviso> build() {
    _sub = ref.read(eventosTempoRealProvider).stream.listen((t) {
      if (t == 'avisos') carregar();
    });
    ref.onDispose(() => _sub?.cancel());
    ref.listen(acessoProvider.select((a) => a.decisao), (_, d) {
      if (d == DecisaoAcesso.liberado) carregar();
    });
    Future.microtask(carregar);
    return const [];
  }

  Set<String> get _lidos => ref.read(sharedPrefsProvider).getStringList(_chaveLidos)?.toSet() ?? {};

  Future<void> carregar() async {
    final sb = ref.read(supabaseProvider);
    if (sb == null || sb.auth.currentUser == null) return;
    try {
      final agora = DateTime.now().toUtc().toIso8601String();
      final linhas = await sb
          .from('avisos')
          .select('id, titulo, mensagem, tipo, inicio, fim')
          .lte('inicio', agora)
          .or('fim.is.null,fim.gt.$agora')
          .order('inicio', ascending: false)
          .limit(20)
          .timeout(const Duration(seconds: 15));
      final lidos = _lidos;
      state = [
        for (final l in linhas)
          if (!lidos.contains(l['id'].toString()))
            Aviso(
              id: l['id'].toString(),
              titulo: (l['titulo'] ?? '').toString(),
              mensagem: (l['mensagem'] ?? '').toString(),
              urgente: l['tipo'] == 'urgente',
            ),
      ];
    } catch (_) {}
  }

  Future<void> marcarLido(String id) async {
    final lidos = _lidos..add(id);
    await ref.read(sharedPrefsProvider).setStringList(_chaveLidos, lidos.toList());
    state = state.where((a) => a.id != id).toList();
  }
}

final avisosProvider = NotifierProvider<AvisosController, List<Aviso>>(AvisosController.new);

/// Camada sobre o conteúdo: diálogo para avisos urgentes, faixa para info
/// e faixa de vencimento próximo da mensalidade.
class CamadaAvisos extends ConsumerStatefulWidget {
  const CamadaAvisos({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<CamadaAvisos> createState() => _CamadaAvisosState();
}

class _CamadaAvisosState extends ConsumerState<CamadaAvisos> {
  final _mostrados = <String>{};
  bool _vencimentoDispensado = false;

  void _mostrarUrgentes(List<Aviso> avisos) {
    for (final a in avisos.where((a) => a.urgente && !_mostrados.contains(a.id))) {
      _mostrados.add(a.id);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.campaign_rounded, size: 40),
            title: Text(a.titulo),
            content: Text(a.mensagem),
            actions: [
              FilledButton(autofocus: true, onPressed: () => Navigator.pop(ctx), child: const Text('Entendi')),
            ],
          ),
        );
        ref.read(avisosProvider.notifier).marcarLido(a.id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final avisos = ref.watch(avisosProvider);
    final acesso = ref.watch(acessoProvider);
    _mostrarUrgentes(avisos);
    final info = avisos.where((a) => !a.urgente).toList();
    final destaque = Theme.of(context).colorScheme.primary;

    String? textoVencimento;
    if (acesso.avisoVencimento && !_vencimentoDispensado) {
      final d = acesso.diasParaVencer;
      if (acesso.emTolerancia) {
        textoVencimento = 'Sua mensalidade venceu. Você está no período de tolerância — renove para não perder o acesso.';
      } else if (d != null) {
        textoVencimento = d == 0
            ? 'Sua mensalidade vence hoje. Renove pelo WhatsApp do suporte.'
            : 'Sua mensalidade vence em $d dia${d == 1 ? '' : 's'}. Renove pelo WhatsApp do suporte.';
      }
    }

    return Column(
      children: [
        if (textoVencimento != null)
          _Faixa(
            icone: Icons.event_rounded,
            cor: AppColors.ambar,
            texto: textoVencimento,
            onFechar: () => setState(() => _vencimentoDispensado = true),
          ),
        if (acesso.offline && acesso.decisao == DecisaoAcesso.liberado)
          const _Faixa(
            icone: Icons.cloud_off_rounded,
            cor: AppColors.mu,
            texto: 'Sem conexão com o servidor. O app continua funcionando por tempo limitado.',
          ),
        for (final a in info.take(1))
          _Faixa(
            icone: Icons.info_outline_rounded,
            cor: destaque,
            texto: a.titulo.isEmpty ? a.mensagem : '${a.titulo}: ${a.mensagem}',
            onFechar: () => ref.read(avisosProvider.notifier).marcarLido(a.id),
          ),
        Expanded(child: widget.child),
      ],
    );
  }
}

class _Faixa extends StatelessWidget {
  const _Faixa({required this.icone, required this.cor, required this.texto, this.onFechar});
  final IconData icone;
  final Color cor;
  final String texto;
  final VoidCallback? onFechar;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.14),
      border: Border(bottom: BorderSide(color: cor.withValues(alpha: 0.4))),
    ),
    child: Row(
      children: [
        Icon(icone, color: cor, size: 20),
        const SizedBox(width: 12),
        Expanded(child: Text(texto, style: AppText.sora(13, cor: AppColors.tx))),
        if (onFechar != null)
          IconButton(
            tooltip: 'Fechar',
            iconSize: 18,
            onPressed: onFechar,
            icon: const Icon(Icons.close_rounded),
          ),
      ],
    ),
  );
}
