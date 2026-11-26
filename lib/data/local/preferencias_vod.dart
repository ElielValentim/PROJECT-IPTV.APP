import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'preferences.dart';

/// Configurações → Player → "Filmes e séries". Guardadas **por lista**
/// (e por perfil quando os perfis existirem).
class PreferenciasVod {
  const PreferenciasVod({
    this.autoProximo = true,
    this.contagem = 10,
    this.pularAberturaAuto = false,
    this.perguntarAssistindo = true,
  });

  /// Reproduzir o próximo episódio automaticamente.
  final bool autoProximo;

  /// Contagem do cartão "Próximo episódio": 5, 10 ou 15 s.
  final int contagem;
  final bool pularAberturaAuto;
  final bool perguntarAssistindo;

  PreferenciasVod copyWith({bool? autoProximo, int? contagem, bool? pularAberturaAuto, bool? perguntarAssistindo}) =>
      PreferenciasVod(
        autoProximo: autoProximo ?? this.autoProximo,
        contagem: contagem ?? this.contagem,
        pularAberturaAuto: pularAberturaAuto ?? this.pularAberturaAuto,
        perguntarAssistindo: perguntarAssistindo ?? this.perguntarAssistindo,
      );
}

class PreferenciasVodController extends FamilyNotifier<PreferenciasVod, String> {
  String get _p => 'vod.$arg.';

  @override
  PreferenciasVod build(String listaId) {
    final p = ref.watch(sharedPrefsProvider);
    final c = p.getInt('${_p}contagem') ?? 10;
    return PreferenciasVod(
      autoProximo: p.getBool('${_p}autoProximo') ?? true,
      contagem: const [5, 10, 15].contains(c) ? c : 10,
      pularAberturaAuto: p.getBool('${_p}pularAberturaAuto') ?? false,
      perguntarAssistindo: p.getBool('${_p}perguntarAssistindo') ?? true,
    );
  }

  Future<void> atualizar(PreferenciasVod n) async {
    state = n;
    final p = ref.read(sharedPrefsProvider);
    await p.setBool('${_p}autoProximo', n.autoProximo);
    await p.setInt('${_p}contagem', n.contagem);
    await p.setBool('${_p}pularAberturaAuto', n.pularAberturaAuto);
    await p.setBool('${_p}perguntarAssistindo', n.perguntarAssistindo);
  }
}

final preferenciasVodProvider =
    NotifierProvider.family<PreferenciasVodController, PreferenciasVod, String>(PreferenciasVodController.new);
