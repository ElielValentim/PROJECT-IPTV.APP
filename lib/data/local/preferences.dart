import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';

/// Sobrescrito em `main.dart` com a instância real.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('SharedPreferences não inicializado'),
);

enum ModoBuffer {
  curto('Curto', 16),
  normal('Normal', 32),
  longo('Longo', 96);

  const ModoBuffer(this.rotulo, this.megas);
  final String rotulo;

  /// Tamanho do buffer de demux (MB) passado ao libmpv.
  final int megas;
}

enum Proporcao {
  ajustar('Ajustar'),
  preencher('Preencher'),
  esticar('Esticar'),
  p16x9('16:9'),
  p4x3('4:3');

  const Proporcao(this.rotulo);
  final String rotulo;
}

/// Configurações gerais do app (guardadas em shared_preferences).
class AppSettings {
  const AppSettings({
    this.destaque = CorDestaque.magenta,
    this.buffer = ModoBuffer.normal,
    this.formatoXtream = 'ts',
    this.proporcao = Proporcao.ajustar,
    this.idiomaAudio = idiomaAudioPadrao,
    this.idiomaLegenda = '',
    this.userAgent = '',
    this.fusoEpgHoras = 0,
    this.bloquearAdulto = true,
    this.previaComSom = false,
    this.reduzirAnimacoes = false,
    this.previaAutomatica = true,
    this.teclasNaBusca = false,
  });

  /// Português (mpv `alang`).
  static const idiomaAudioPadrao = 'por,pt,pob';

  final CorDestaque destaque;
  final ModoBuffer buffer;

  /// `ts` ou `m3u8` (formato do ao vivo no Xtream).
  final String formatoXtream;
  final Proporcao proporcao;
  final String idiomaAudio;
  final String idiomaLegenda;

  /// Vazio = padrão `VNEXUS TV/<versão>`.
  final String userAgent;
  final int fusoEpgHoras;
  final bool bloquearAdulto;
  final bool previaComSom;

  /// Troca o carrossel 3D por um deslize simples (padrão: ligado em aparelho fraco).
  final bool reduzirAnimacoes;

  /// O canal em foco toca na prévia da TV ao vivo (depois de 0,8 s parado).
  final bool previaAutomatica;

  /// Só no Windows: mostra as letras e os números na tela da busca.
  final bool teclasNaBusca;

  AppSettings copyWith({
    CorDestaque? destaque,
    ModoBuffer? buffer,
    String? formatoXtream,
    Proporcao? proporcao,
    String? idiomaAudio,
    String? idiomaLegenda,
    String? userAgent,
    int? fusoEpgHoras,
    bool? bloquearAdulto,
    bool? previaComSom,
    bool? reduzirAnimacoes,
    bool? previaAutomatica,
    bool? teclasNaBusca,
  }) => AppSettings(
    destaque: destaque ?? this.destaque,
    buffer: buffer ?? this.buffer,
    formatoXtream: formatoXtream ?? this.formatoXtream,
    proporcao: proporcao ?? this.proporcao,
    idiomaAudio: idiomaAudio ?? this.idiomaAudio,
    idiomaLegenda: idiomaLegenda ?? this.idiomaLegenda,
    userAgent: userAgent ?? this.userAgent,
    fusoEpgHoras: fusoEpgHoras ?? this.fusoEpgHoras,
    bloquearAdulto: bloquearAdulto ?? this.bloquearAdulto,
    previaComSom: previaComSom ?? this.previaComSom,
    reduzirAnimacoes: reduzirAnimacoes ?? this.reduzirAnimacoes,
    previaAutomatica: previaAutomatica ?? this.previaAutomatica,
    teclasNaBusca: teclasNaBusca ?? this.teclasNaBusca,
  );
}

class SettingsController extends Notifier<AppSettings> {
  static const _p = 'cfg.';

  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  AppSettings build() {
    final p = ref.watch(sharedPrefsProvider);
    T? enumPor<T extends Enum>(List<T> valores, String chave) {
      final n = p.getString('$_p$chave');
      for (final v in valores) {
        if (v.name == n) return v;
      }
      return null;
    }

    return AppSettings(
      destaque: CorDestaque.porNome(p.getString('${_p}destaque')),
      buffer: enumPor(ModoBuffer.values, 'buffer') ?? ModoBuffer.normal,
      formatoXtream: p.getString('${_p}formatoXtream') ?? 'ts',
      proporcao: enumPor(Proporcao.values, 'proporcao') ?? Proporcao.ajustar,
      idiomaAudio: p.getString('${_p}idiomaAudio') ?? AppSettings.idiomaAudioPadrao,
      idiomaLegenda: p.getString('${_p}idiomaLegenda') ?? '',
      userAgent: p.getString('${_p}userAgent') ?? '',
      fusoEpgHoras: p.getInt('${_p}fusoEpgHoras') ?? 0,
      bloquearAdulto: p.getBool('${_p}bloquearAdulto') ?? true,
      previaComSom: p.getBool('${_p}previaComSom') ?? false,
      reduzirAnimacoes: p.getBool('${_p}reduzirAnimacoes') ?? DeviceProfile.aparelhoFraco,
      previaAutomatica: p.getBool('${_p}previaAutomatica') ?? true,
      teclasNaBusca: p.getBool('${_p}teclasNaBusca') ?? false,
    );
  }

  /// Grava só o que mudou (abrir uma tela de Configurações não grava nada).
  Future<void> atualizar(AppSettings novo) async {
    final a = state;
    state = novo;
    final p = _prefs;
    if (novo.destaque != a.destaque) await p.setString('${_p}destaque', novo.destaque.name);
    if (novo.buffer != a.buffer) await p.setString('${_p}buffer', novo.buffer.name);
    if (novo.formatoXtream != a.formatoXtream) await p.setString('${_p}formatoXtream', novo.formatoXtream);
    if (novo.proporcao != a.proporcao) await p.setString('${_p}proporcao', novo.proporcao.name);
    if (novo.idiomaAudio != a.idiomaAudio) await p.setString('${_p}idiomaAudio', novo.idiomaAudio);
    if (novo.idiomaLegenda != a.idiomaLegenda) await p.setString('${_p}idiomaLegenda', novo.idiomaLegenda);
    if (novo.userAgent != a.userAgent) await p.setString('${_p}userAgent', novo.userAgent);
    if (novo.fusoEpgHoras != a.fusoEpgHoras) await p.setInt('${_p}fusoEpgHoras', novo.fusoEpgHoras);
    if (novo.bloquearAdulto != a.bloquearAdulto) await p.setBool('${_p}bloquearAdulto', novo.bloquearAdulto);
    if (novo.previaComSom != a.previaComSom) await p.setBool('${_p}previaComSom', novo.previaComSom);
    if (novo.reduzirAnimacoes != a.reduzirAnimacoes) await p.setBool('${_p}reduzirAnimacoes', novo.reduzirAnimacoes);
    if (novo.previaAutomatica != a.previaAutomatica) await p.setBool('${_p}previaAutomatica', novo.previaAutomatica);
    if (novo.teclasNaBusca != a.teclasNaBusca) await p.setBool('${_p}teclasNaBusca', novo.teclasNaBusca);
  }

  /// "Restaurar padrões" das preferências de player gerais.
  Future<void> restaurarPlayer() async {
    for (final k in ['idiomaAudio', 'idiomaLegenda', 'previaAutomatica', 'previaComSom']) {
      await _prefs.remove('$_p$k');
    }
    state = build();
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);
