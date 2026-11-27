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
    this.idiomaAudio = '',
    this.idiomaLegenda = '',
    this.userAgent = '',
    this.fusoEpgHoras = 0,
    this.bloquearAdulto = true,
    this.previaComSom = false,
    this.reduzirAnimacoes = false,
  });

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
      idiomaAudio: p.getString('${_p}idiomaAudio') ?? '',
      idiomaLegenda: p.getString('${_p}idiomaLegenda') ?? '',
      userAgent: p.getString('${_p}userAgent') ?? '',
      fusoEpgHoras: p.getInt('${_p}fusoEpgHoras') ?? 0,
      bloquearAdulto: p.getBool('${_p}bloquearAdulto') ?? true,
      previaComSom: p.getBool('${_p}previaComSom') ?? false,
      reduzirAnimacoes: p.getBool('${_p}reduzirAnimacoes') ?? DeviceProfile.aparelhoFraco,
    );
  }

  Future<void> atualizar(AppSettings novo) async {
    state = novo;
    await _prefs.setString('${_p}destaque', novo.destaque.name);
    await _prefs.setString('${_p}buffer', novo.buffer.name);
    await _prefs.setString('${_p}formatoXtream', novo.formatoXtream);
    await _prefs.setString('${_p}proporcao', novo.proporcao.name);
    await _prefs.setString('${_p}idiomaAudio', novo.idiomaAudio);
    await _prefs.setString('${_p}idiomaLegenda', novo.idiomaLegenda);
    await _prefs.setString('${_p}userAgent', novo.userAgent);
    await _prefs.setInt('${_p}fusoEpgHoras', novo.fusoEpgHoras);
    await _prefs.setBool('${_p}bloquearAdulto', novo.bloquearAdulto);
    await _prefs.setBool('${_p}previaComSom', novo.previaComSom);
    await _prefs.setBool('${_p}reduzirAnimacoes', novo.reduzirAnimacoes);
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);
