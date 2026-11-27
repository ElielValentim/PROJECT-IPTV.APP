/// Utilitários de texto: normalização para busca, hash estável e formatação.
library;

const _acentos = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n', 'ý': 'y', 'ÿ': 'y',
};

/// Minúsculo, sem acentos e com espaços simples — usado na busca.
String normalizar(String? s) {
  if (s == null || s.isEmpty) return '';
  final buf = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    buf.write(_acentos[ch] ?? ch);
  }
  return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Hash FNV-1a de 64 bits em hexadecimal: id estável a partir de uma URL.
String hashEstavel(String s) {
  // Usa dois acumuladores de 32 bits para funcionar igual em qualquer plataforma.
  var h1 = 0x811c9dc5;
  var h2 = 0x050c5d1f;
  for (final c in s.codeUnits) {
    h1 = ((h1 ^ c) * 0x01000193) & 0xFFFFFFFF;
    h2 = ((h2 ^ c) * 0x01000193 + 0x9e37) & 0xFFFFFFFF;
  }
  return h1.toRadixString(16).padLeft(8, '0') + h2.toRadixString(16).padLeft(8, '0');
}

/// 00:42:10 ou 42:10.
String formatarDuracao(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '${h.toString().padLeft(2, '0')}:$m:$s' : '$m:$s';
}

/// "1h 52min" / "45min".
String formatarDuracaoCurta(Duration d) {
  if (d.inMinutes < 1) return '';
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  if (h == 0) return '${m}min';
  return m == 0 ? '${h}h' : '${h}h ${m}min';
}

/// 14:05
String formatarHora(DateTime d) {
  final l = d.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// Contém alguma palavra de conteúdo adulto?
bool pareceAdulto(String? nome, List<String> palavras) {
  final n = normalizar(nome);
  if (n.isEmpty) return false;
  return palavras.any(n.contains);
}

/// Nome de categoria para mostrar nos chips: sem símbolos decorativos
/// ("♦ Netflix ♦" → "Netflix", "Ação ✔✔" → "Ação", "|| FILMES ||" → "FILMES").
/// O nome original continua sendo usado no filtro.
String limparNomeCategoria(String nome) {
  var s = nome
      // Símbolos e pictogramas (♦ ✔ ★ ● emojis…), traços decorativos e barras.
      .replaceAll(RegExp(r'[\p{So}\p{Sk}\p{Co} -⁯←-⯿️‍|•·~=_*#]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  // Pontuação solta nas pontas: "- Ação -", ": Filmes", "[4K]" fica.
  s = s.replaceAll(RegExp(r'^[\s\-–—:;.,!»«>]+|[\s\-–—:;.,!»«<]+$'), '').trim();
  return s.isEmpty ? nome.trim() : s;
}
