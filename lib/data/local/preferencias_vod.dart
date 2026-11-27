import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'preferences.dart';

/// Configurações → Player → "Filmes e séries". Guardadas **por lista**.
///
/// Regra: todo recurso de conforto vem **ligado de fábrica**; o usuário só
/// mexe nas Configurações para desligar. Um valor ausente sempre vale o padrão.
class PreferenciasVod {
  const PreferenciasVod({
    this.autoProximo = true,
    this.contagem = 10,
    this.pularAberturaAuto = true,
    this.retomarAuto = true,
    this.lembrarFaixas = true,
    this.perguntarAssistindo = true,
    this.seriesSemPuloAuto = const {},
  });

  /// Padrões de fábrica.
  static const fabrica = PreferenciasVod();

  /// Reproduzir o próximo episódio automaticamente.
  final bool autoProximo;

  /// Contagem do cartão "Próximo episódio": 5, 10 ou 15 s.
  final int contagem;

  /// Pular a abertura sozinho depois que o app aprendeu onde ela fica.
  final bool pularAberturaAuto;

  /// Continuar de onde parou sem perguntar (com "Começar do início" por 6 s).
  final bool retomarAuto;

  /// Lembrar áudio e legenda escolhidos, por série.
  final bool lembrarFaixas;
  final bool perguntarAssistindo;

  /// Séries em que o usuário apertou "Voltar" depois do pulo automático.
  final Set<String> seriesSemPuloAuto;

  bool puloAutomatico(String? serieId) => pularAberturaAuto && (serieId == null || !seriesSemPuloAuto.contains(serieId));

  PreferenciasVod copyWith({
    bool? autoProximo,
    int? contagem,
    bool? pularAberturaAuto,
    bool? retomarAuto,
    bool? lembrarFaixas,
    bool? perguntarAssistindo,
    Set<String>? seriesSemPuloAuto,
  }) => PreferenciasVod(
    autoProximo: autoProximo ?? this.autoProximo,
    contagem: contagem ?? this.contagem,
    pularAberturaAuto: pularAberturaAuto ?? this.pularAberturaAuto,
    retomarAuto: retomarAuto ?? this.retomarAuto,
    lembrarFaixas: lembrarFaixas ?? this.lembrarFaixas,
    perguntarAssistindo: perguntarAssistindo ?? this.perguntarAssistindo,
    seriesSemPuloAuto: seriesSemPuloAuto ?? this.seriesSemPuloAuto,
  );

  static PreferenciasVod ler(SharedPreferences p, String listaId) {
    final k = 'vod.$listaId.';
    final c = p.getInt('${k}contagem') ?? fabrica.contagem;
    return PreferenciasVod(
      autoProximo: p.getBool('${k}autoProximo') ?? fabrica.autoProximo,
      contagem: const [5, 10, 15].contains(c) ? c : fabrica.contagem,
      pularAberturaAuto: p.getBool('${k}pularAberturaAuto') ?? fabrica.pularAberturaAuto,
      retomarAuto: p.getBool('${k}retomarAuto') ?? fabrica.retomarAuto,
      lembrarFaixas: p.getBool('${k}lembrarFaixas') ?? fabrica.lembrarFaixas,
      perguntarAssistindo: p.getBool('${k}perguntarAssistindo') ?? fabrica.perguntarAssistindo,
      seriesSemPuloAuto: (p.getStringList('${k}seriesSemPuloAuto') ?? const <String>[]).toSet(),
    );
  }
}

/// Faixas escolhidas numa série (para aplicar nos próximos episódios).
class FaixasSerie {
  const FaixasSerie({this.audio, this.legenda});

  /// Identificação da faixa: idioma, senão título, senão id. Legenda `'no'` = desligada.
  final String? audio;
  final String? legenda;

  Map<String, String?> toJson() => {'a': audio, 'l': legenda};
  static FaixasSerie? fromJson(String? s) {
    if (s == null) return null;
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return FaixasSerie(audio: m['a'] as String?, legenda: m['l'] as String?);
    } catch (_) {
      return null;
    }
  }
}

class PreferenciasVodController extends FamilyNotifier<PreferenciasVod, String> {
  String get _p => 'vod.$arg.';

  @override
  PreferenciasVod build(String listaId) => PreferenciasVod.ler(ref.watch(sharedPrefsProvider), listaId);

  /// Grava só o que o usuário mudou (abrir a tela não grava nada).
  Future<void> atualizar(PreferenciasVod n) async {
    final antes = state;
    state = n;
    final p = ref.read(sharedPrefsProvider);
    if (n.autoProximo != antes.autoProximo) await p.setBool('${_p}autoProximo', n.autoProximo);
    if (n.contagem != antes.contagem) await p.setInt('${_p}contagem', n.contagem);
    if (n.pularAberturaAuto != antes.pularAberturaAuto) await p.setBool('${_p}pularAberturaAuto', n.pularAberturaAuto);
    if (n.retomarAuto != antes.retomarAuto) await p.setBool('${_p}retomarAuto', n.retomarAuto);
    if (n.lembrarFaixas != antes.lembrarFaixas) await p.setBool('${_p}lembrarFaixas', n.lembrarFaixas);
    if (n.perguntarAssistindo != antes.perguntarAssistindo) {
      await p.setBool('${_p}perguntarAssistindo', n.perguntarAssistindo);
    }
    if (n.seriesSemPuloAuto != antes.seriesSemPuloAuto) {
      await p.setStringList('${_p}seriesSemPuloAuto', n.seriesSemPuloAuto.toList());
    }
  }

  /// Desliga o pulo automático só para esta série ("Voltar" depois do pulo).
  Future<void> desligarPuloAutomatico(String serieId) =>
      atualizar(state.copyWith(seriesSemPuloAuto: {...state.seriesSemPuloAuto, serieId}));

  /// "Restaurar padrões": apaga as escolhas desta lista.
  Future<void> restaurar() async {
    final p = ref.read(sharedPrefsProvider);
    for (final k in p.getKeys().where((k) => k.startsWith(_p) && !k.startsWith('${_p}faixas.')).toList()) {
      await p.remove(k);
    }
    state = PreferenciasVod.fabrica;
  }

  FaixasSerie? faixas(String serieId) => FaixasSerie.fromJson(ref.read(sharedPrefsProvider).getString('${_p}faixas.$serieId'));

  Future<void> salvarFaixas(String serieId, FaixasSerie f) =>
      ref.read(sharedPrefsProvider).setString('${_p}faixas.$serieId', jsonEncode(f.toJson()));
}

final preferenciasVodProvider =
    NotifierProvider.family<PreferenciasVodController, PreferenciasVod, String>(PreferenciasVodController.new);

// ---------------------------------------------------------------------------
// Versão das preferências: aplica os novos padrões uma única vez.
// ---------------------------------------------------------------------------

const versaoPreferencias = 2;
const _chaveVersao = 'prefs_version';

/// Na primeira abertura depois da atualização, apaga os valores antigos dos
/// recursos de conforto (que podiam estar `false` por padrão antigo ou por a
/// tela de Configurações ter gravado ao abrir) para valerem os padrões de
/// fábrica. Depois disso, o que o usuário escolher é respeitado.
Future<bool> migrarPreferencias(SharedPreferences p) async {
  final atual = p.getInt(_chaveVersao) ?? 0;
  if (atual >= versaoPreferencias) return false;
  const conforto = ['autoProximo', 'contagem', 'pularAberturaAuto', 'retomarAuto', 'lembrarFaixas', 'perguntarAssistindo'];
  for (final k in p.getKeys().toList()) {
    if (k.startsWith('vod.') && conforto.any((c) => k.endsWith('.$c'))) await p.remove(k);
  }
  await p.remove('cfg.previaAutomatica');
  // Idioma preferido vazio → padrão Português.
  if ((p.getString('cfg.idiomaAudio') ?? '').isEmpty) await p.remove('cfg.idiomaAudio');
  await p.setInt(_chaveVersao, versaoPreferencias);
  return true;
}
