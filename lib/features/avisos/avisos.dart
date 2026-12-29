import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/preferences.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/auth_repository.dart';
import '../../data/supabase/modelos_acesso.dart';
import '../../data/supabase/regras_acesso.dart';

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

/// Aviso mostrado na faixa do Início (`.notice` do protótipo).
class AvisoInicio {
  const AvisoInicio({required this.id, required this.titulo, required this.texto, this.renovar = false, this.rotuloAcao});
  final String id;
  final String titulo;
  final String texto;

  /// Mostra "Renovar" (abre o WhatsApp do suporte).
  final bool renovar;

  /// Texto do botão (padrão: "Renovar").
  final String? rotuloAcao;
}

/// Avisos que o usuário fechou nesta sessão.
final avisosDispensadosProvider = StateProvider<Set<String>>((ref) => {});

/// Primeiro aviso a mostrar no Início: vencimento, sem conexão ou aviso do admin.
final avisoInicioProvider = Provider<AvisoInicio?>((ref) {
  final acesso = ref.watch(acessoProvider);
  final dispensados = ref.watch(avisosDispensadosProvider);
  final avisos = ref.watch(avisosProvider);
  final lista = <AvisoInicio>[];
  if (acesso.avisoVencimento) {
    final d = acesso.diasParaVencer;
    final v = acesso.info?.vencimento;
    final data = v == null ? '' : ' (${v.day.toString().padLeft(2, '0')}/${v.month.toString().padLeft(2, '0')})';
    if (acesso.info?.testeAte != null) {
      final n = d ?? 0;
      lista.add(AvisoInicio(
        id: 'vencimento',
        titulo: n <= 0 ? 'Seu teste grátis termina hoje' : 'Seu teste grátis termina em $n dia${n == 1 ? '' : 's'}',
        texto: '(${RegrasAcesso.dataHoraBr(acesso.info!.testeAte!)}). Assine com o suporte para não perder o acesso.',
        renovar: true,
        rotuloAcao: 'Assinar',
      ));
    } else if (acesso.emTolerancia) {
      lista.add(const AvisoInicio(
        id: 'vencimento',
        titulo: 'Sua mensalidade venceu.',
        texto: 'Você está no período de tolerância. Renove com o suporte para não perder o acesso.',
        renovar: true,
      ));
    } else if (d != null) {
      lista.add(AvisoInicio(
        id: 'vencimento',
        titulo: d == 0 ? 'Sua mensalidade vence hoje' : 'Sua mensalidade vence em $d dia${d == 1 ? '' : 's'}',
        texto: '$data. Renove com o suporte para não perder o acesso.'.trimLeft(),
        renovar: true,
      ));
    }
  }
  if (acesso.offline && acesso.decisao == DecisaoAcesso.liberado) {
    lista.add(const AvisoInicio(
      id: 'offline',
      titulo: 'Sem conexão com o servidor.',
      texto: 'O app continua funcionando por tempo limitado.',
    ));
  }
  for (final a in avisos.where((a) => !a.urgente)) {
    lista.add(AvisoInicio(id: 'aviso:${a.id}', titulo: a.titulo, texto: a.mensagem));
  }
  for (final a in lista) {
    if (!dispensados.contains(a.id)) return a;
  }
  return null;
});

/// Fecha o aviso (avisos do administrador ficam marcados como lidos).
void dispensarAvisoInicio(WidgetRef ref, AvisoInicio a) {
  ref.read(avisosDispensadosProvider.notifier).state = {...ref.read(avisosDispensadosProvider), a.id};
  if (a.id.startsWith('aviso:')) ref.read(avisosProvider.notifier).marcarLido(a.id.substring(6));
}

/// Camada sobre o conteúdo: diálogo para avisos urgentes. Os demais avisos
/// (vencimento, sem conexão, recados) aparecem na faixa do Início.
class CamadaAvisos extends ConsumerStatefulWidget {
  const CamadaAvisos({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<CamadaAvisos> createState() => _CamadaAvisosState();
}

class _CamadaAvisosState extends ConsumerState<CamadaAvisos> {
  final _mostrados = <String>{};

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
    _mostrarUrgentes(ref.watch(avisosProvider));
    return widget.child;
  }
}
