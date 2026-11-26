/// Versão e build do app instalado (preenchidos na abertura do app).
///
/// O build aumenta a cada APK gerado (`version: x.y.z+BUILD` no pubspec.yaml).
class AppVersao {
  static String versao = '1.0.0';
  static String build = '';

  /// Ex.: `v1.0.1 (build 2)`.
  static String get rotulo => build.isEmpty ? 'v$versao' : 'v$versao (build $build)';
}
