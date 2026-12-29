import '../../core/utils/texto.dart';

/// Reconhece o mesmo item em outra lista pelo nome (APP-10): o endereço e o id
/// mudam de provedor para provedor, o nome e o ano quase não.
final _entreMarcas = RegExp(r'[\[({][^\])}]*[\])}]');
final _anoFinal = RegExp(r'[\s\-–(\[]+((?:19|20)\d{2})[)\]]?\s*$');
final _anoMarcado = RegExp(r'[(\[]((?:19|20)\d{2})[)\]]');
final _qualidade = RegExp(r'\b(4k|uhd|fhd|hd|sd|h264|h265|hevc|1080p|720p|2160p)\b');
final _naoLetra = RegExp(r'[^\p{L}\p{N}+]+', unicode: true);

/// Nome sem acento, ano, qualidade e pontuação: "Sing 2 (2021) [4K]" → "sing 2".
/// [L] e "legendado" ficam, porque são outra cópia do mesmo filme.
String chaveNomeItem(String nome) {
  final n = normalizar(nome);
  final legendado = n.contains('[l]') || n.contains('(l)') || n.contains('[leg]') || n.contains('(leg)') || n.contains('legendad');
  var s = n.replaceAll(_entreMarcas, ' ');
  // "Blade Runner 2049": número maior que o ano atual faz parte do nome.
  final m = _anoFinal.firstMatch(s);
  final semAno = m != null && _anoPossivel(int.parse(m.group(1)!)) ? s.substring(0, m.start) : s;
  if (semAno.trim().isNotEmpty) s = semAno;
  s = s.replaceAll(_qualidade, ' ').replaceAll(RegExp(r'\blegendad[oa]\b'), ' ').replaceAll(_naoLetra, ' ').trim();
  if (s.isEmpty) s = n;
  return legendado ? '$s|l' : s;
}

/// Ano do item: o informado pela lista ou o que vem no nome.
int? anoDoItem(String nome, int? ano) {
  if (ano != null && ano > 1900) return ano;
  final m = _anoMarcado.firstMatch(nome) ?? _anoFinal.firstMatch(nome);
  final a = m == null ? null : int.tryParse(m.group(1)!);
  return a != null && _anoPossivel(a) ? a : null;
}

bool _anoPossivel(int a) => a <= DateTime.now().year + 1;

/// Item procurado na lista nova.
class ItemProcurado {
  ItemProcurado({required this.extId, required this.nome, int? ano})
    : nomeNorm = normalizar(nome),
      chave = chaveNomeItem(nome),
      ano = anoDoItem(nome, ano);

  final String extId;
  final String nome;
  final String nomeNorm;
  final String chave;
  final int? ano;
}

/// Acha cada [procurados] em [itens] e devolve id antigo → id novo.
///
/// Regras: mesmo nome (sem qualidade nem pontuação); ano diferente nunca casa;
/// com mais de um candidato, vale o nome idêntico e depois o mesmo ano. Se os
/// candidatos têm anos diferentes e o ano procurado não é conhecido, não chuta.
Map<String, String> casarPorNome<T>(
  List<ItemProcurado> procurados,
  Iterable<T> itens, {
  required String Function(T) id,
  required String Function(T) nome,
  int? Function(T)? ano,
}) {
  if (procurados.isEmpty) return const {};
  final querias = {for (final p in procurados) p.chave};
  // Filtro barato antes da limpeza do nome (a lista pode ter 100 mil itens).
  final inicios = {for (final p in procurados) _inicio(p.chave)};
  final candidatos = <String, List<({String id, String norm, int? ano})>>{};
  for (final x in itens) {
    final n = nome(x);
    final norm = normalizar(n);
    if (!inicios.contains(_inicio(norm)) && !norm.startsWith(RegExp(r'[\[({]'))) continue;
    final k = chaveNomeItem(n);
    if (!querias.contains(k)) continue;
    (candidatos[k] ??= []).add((id: id(x), norm: norm, ano: anoDoItem(n, ano?.call(x))));
  }
  final mapa = <String, String>{};
  for (final p in procurados) {
    final c = [
      for (final x in candidatos[p.chave] ?? const <({String id, String norm, int? ano})>[])
        if (p.ano == null || x.ano == null || p.ano == x.ano) x,
    ];
    if (c.isEmpty) continue;
    if (p.ano == null && c.map((x) => x.ano).whereType<int>().toSet().length > 1) continue;
    int nota(({String id, String norm, int? ano}) x) =>
        (x.id == p.extId ? 4 : 0) + (x.norm == p.nomeNorm ? 2 : 0) + (p.ano != null && x.ano == p.ano ? 1 : 0);
    var melhor = c.first;
    for (final x in c.skip(1)) {
      if (nota(x) > nota(melhor)) melhor = x;
    }
    mapa[p.extId] = melhor.id;
  }
  return mapa;
}

/// Primeira letra ou número do nome.
String _inicio(String s) {
  final m = RegExp(r'[\p{L}\p{N}]', unicode: true).firstMatch(s);
  return m?.group(0) ?? '';
}
