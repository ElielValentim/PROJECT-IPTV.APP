import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tv/tv_text_field.dart';
import '../../core/tv/vizinhos_foco.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/armazenamento_seguro.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/preferences.dart';
import '../listas/listas_controller.dart';

/// Versão do catálogo: muda quando a lista é atualizada (as telas recarregam).
final versaoCatalogoProvider = Provider<int>((ref) {
  ref.watch(listaAtivaProvider.select((l) => l?.id));
  return ref.watch(syncProvider.select((s) => s.versao));
});

// ---------------------------------------------------------------------------
// Controle parental
// ---------------------------------------------------------------------------

class EstadoParental {
  const EstadoParental({this.temPin = false, this.marcadas = const {}, this.desbloqueadoAte});
  final bool temPin;

  /// "tipo:extId" das categorias bloqueadas manualmente (lista ativa).
  final Set<String> marcadas;
  final DateTime? desbloqueadoAte;

  bool get desbloqueado => desbloqueadoAte != null && DateTime.now().isBefore(desbloqueadoAte!);
}

class ParentalController extends Notifier<EstadoParental> {
  static const _chavePin = 'parental.pin';

  String get _chaveMarcadas => 'parental.bloqueadas.${ref.read(listaAtivaProvider)?.id ?? ''}';

  @override
  EstadoParental build() {
    ref.watch(listaAtivaProvider.select((l) => l?.id));
    final prefs = ref.read(sharedPrefsProvider);
    final marcadas = prefs.getStringList(_chaveMarcadas)?.toSet() ?? {};
    Future.microtask(() async {
      final pin = await _lerPin();
      state = EstadoParental(temPin: pin != null, marcadas: state.marcadas, desbloqueadoAte: state.desbloqueadoAte);
    });
    return EstadoParental(marcadas: marcadas);
  }

  Future<String?> _lerPin() async {
    try {
      return await ref.read(armazenamentoSeguroProvider).read(key: _chavePin);
    } catch (_) {
      return ref.read(sharedPrefsProvider).getString(_chavePin);
    }
  }

  Future<bool> conferirPin(String pin) async {
    final salvo = await _lerPin();
    final ok = salvo != null && salvo == pin;
    if (ok) {
      state = EstadoParental(
        temPin: true,
        marcadas: state.marcadas,
        desbloqueadoAte: DateTime.now().add(const Duration(minutes: 10)),
      );
    }
    return ok;
  }

  Future<void> definirPin(String? pin) async {
    final s = ref.read(armazenamentoSeguroProvider);
    try {
      if (pin == null) {
        await s.delete(key: _chavePin);
      } else {
        await s.write(key: _chavePin, value: pin);
      }
    } catch (_) {
      final p = ref.read(sharedPrefsProvider);
      pin == null ? await p.remove(_chavePin) : await p.setString(_chavePin, pin);
    }
    state = EstadoParental(temPin: pin != null, marcadas: state.marcadas, desbloqueadoAte: state.desbloqueadoAte);
  }

  Future<void> alternarCategoria(TipoConteudo tipo, String extId) async {
    final chave = '${tipo.codigo}:$extId';
    final novas = {...state.marcadas};
    novas.contains(chave) ? novas.remove(chave) : novas.add(chave);
    await ref.read(sharedPrefsProvider).setStringList(_chaveMarcadas, novas.toList());
    state = EstadoParental(temPin: state.temPin, marcadas: novas, desbloqueadoAte: state.desbloqueadoAte);
  }

  void bloquearDeNovo() =>
      state = EstadoParental(temPin: state.temPin, marcadas: state.marcadas);
}

final parentalProvider = NotifierProvider<ParentalController, EstadoParental>(ParentalController.new);

/// Ids das categorias bloqueadas (marcadas + adultas, se a opção estiver ligada).
final categoriasBloqueadasProvider = FutureProvider.family<Set<String>, TipoConteudo>((ref, tipo) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(versaoCatalogoProvider);
  final marcadas = ref.watch(parentalProvider.select((p) => p.marcadas));
  final adulto = ref.watch(settingsProvider.select((s) => s.bloquearAdulto));
  if (lista == null) return {};
  return ref.read(catalogoRepositoryProvider).categoriasBloqueadas(
    lista.id,
    tipo,
    marcadas: marcadas,
    bloquearAdulto: adulto,
  );
});

/// Categorias ocultas nas fileiras e na busca (bloqueadas e ainda não desbloqueadas).
final categoriasOcultasProvider = FutureProvider.family<Set<String>, TipoConteudo>((ref, tipo) async {
  final desbloqueado = ref.watch(parentalProvider.select((p) => p.desbloqueado));
  if (desbloqueado) return {};
  return ref.watch(categoriasBloqueadasProvider(tipo).future);
});

/// Pede o PIN se o conteúdo estiver bloqueado. Retorna `true` se pode abrir.
Future<bool> liberarConteudo(
  BuildContext context,
  WidgetRef ref, {
  required TipoConteudo tipo,
  required String categoriaId,
}) async {
  final bloqueadas = await ref.read(categoriasBloqueadasProvider(tipo).future);
  if (!bloqueadas.contains(categoriaId)) return true;
  if (!context.mounted) return false;
  return pedirPin(context, ref);
}

/// Diálogo de PIN de 4 dígitos. Sem PIN cadastrado, oferece criar um.
Future<bool> pedirPin(BuildContext context, WidgetRef ref, {String titulo = 'Conteúdo bloqueado'}) async {
  final parental = ref.read(parentalProvider);
  if (parental.desbloqueado) return true;
  if (!parental.temPin) {
    final criado = await mostrarCriarPin(context, ref);
    return criado;
  }
  final ctrl = TextEditingController();
  String? erro;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => VizinhosFoco(vizinhos: VizinhosFoco.dialogo, child: AlertDialog(
        title: Text(titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Digite o PIN de 4 dígitos do controle parental.'),
            const SizedBox(height: 16),
            VizinhosFoco.marca('campo', TvTextField(
              controller: ctrl,
              rotulo: 'PIN',
              senha: true,
              autofocus: true,
              teclado: TextInputType.number,
              acao: TextInputAction.done,
              erro: erro,
              formatadores: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              onSubmitted: (_) async {
                if (await ref.read(parentalProvider.notifier).conferirPin(ctrl.text)) {
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } else {
                  setState(() => erro = 'PIN incorreto.');
                }
              },
            )),
          ],
        ),
        actions: [
          VizinhosFoco.marca('cancelar', TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar'))),
          VizinhosFoco.marca('principal', FilledButton(
            onPressed: () async {
              if (await ref.read(parentalProvider.notifier).conferirPin(ctrl.text)) {
                if (ctx.mounted) Navigator.pop(ctx, true);
              } else {
                setState(() => erro = 'PIN incorreto.');
              }
            },
            child: const Text('Desbloquear'),
          )),
        ],
      )),
    ),
  );
  ctrl.dispose();
  return ok ?? false;
}

Future<bool> mostrarCriarPin(BuildContext context, WidgetRef ref) async {
  final a = TextEditingController();
  final b = TextEditingController();
  String? erro;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        Future<void> salvar() async {
          if (a.text.length != 4) {
            setState(() => erro = 'O PIN precisa ter 4 dígitos.');
            return;
          }
          if (a.text != b.text) {
            setState(() => erro = 'Os PINs não conferem.');
            return;
          }
          await ref.read(parentalProvider.notifier).definirPin(a.text);
          await ref.read(parentalProvider.notifier).conferirPin(a.text);
          if (ctx.mounted) Navigator.pop(ctx, true);
        }

        final fmt = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)];
        return VizinhosFoco(vizinhos: VizinhosFoco.dialogo, child: AlertDialog(
          title: const Text('Criar PIN do controle parental'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TvTextField(controller: a, rotulo: 'Novo PIN (4 dígitos)', senha: true, autofocus: true,
                  teclado: TextInputType.number, formatadores: fmt),
              const SizedBox(height: 12),
              VizinhosFoco.marca('campo', TvTextField(controller: b, rotulo: 'Confirme o PIN', senha: true, teclado: TextInputType.number,
                  formatadores: fmt, acao: TextInputAction.done, erro: erro, onSubmitted: (_) => salvar())),
            ],
          ),
          actions: [
            VizinhosFoco.marca('cancelar', TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar'))),
            VizinhosFoco.marca('principal', FilledButton(onPressed: salvar, child: const Text('Salvar PIN'))),
          ],
        ));
      },
    ),
  );
  a.dispose();
  b.dispose();
  return ok ?? false;
}
