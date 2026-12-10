/// Log de diagnóstico do player **sem credenciais**: servidor, usuário, senha e
/// tokens nunca vão para o logcat.
///
/// `http://srv:80/movie/joao/1234/12345.mkv` → `http://***/movie/***/***/12345.mkv`.
String mascararUrl(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return '***';
  final partes = uri.pathSegments.where((p) => p.isNotEmpty).toList();
  if (partes.isEmpty) return '${uri.scheme}://***';
  final ultimo = partes.last;
  final tipo = partes.length >= 4 && const {'movie', 'series', 'live'}.contains(partes[partes.length - 4])
      ? '${partes[partes.length - 4]}/***/***/'
      : '';
  // O último trecho só fica se for o ID (`12345.mkv`); nomes e tokens não.
  final arquivo = RegExp(r'^\d+(\.[A-Za-z0-9]{1,5})?$').hasMatch(ultimo) ? ultimo : '***';
  return '${uri.scheme}://***/$tipo$arquivo';
}

// A pontuação do fim da frase não faz parte da URL.
final _url = RegExp(r'''[a-zA-Z][a-zA-Z0-9+.-]*://[^\s"'<>]*[^\s"'<>.,;:)\]]''');

/// Troca toda URL dentro de [texto] (mensagens do mpv/FFmpeg) pela versão mascarada.
String mascararTexto(String texto) => texto.replaceAllMapped(_url, (m) => mascararUrl(m.group(0)!));
