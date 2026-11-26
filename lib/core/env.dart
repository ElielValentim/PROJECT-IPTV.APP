/// Variáveis de ambiente lidas em tempo de compilação.
///
/// Nunca grave a URL nem a chave do Supabase no código. Compile com:
/// `flutter run --dart-define-from-file=env.json`
class Env {
  Env._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// `true` quando o app foi compilado com as chaves do Supabase.
  static bool get supabaseConfigurado =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
