import 'indice_busca.dart' show palavrasBusca;

/// "Buscas populares" como filtro (APP-19, fora do protótipo). O que é de cada
/// filtro vem só do nome das categorias da lista, nunca do nome do título.
enum FiltroBusca {
  lancamentos('Lançamentos', [['lancamento'], ['lancamentos']]),
  netflix('Netflix', [['netflix']]),
  hboMax('HBO Max', [['hbo'], ['hbomax'], ['max']]),
  amazonPrime('Amazon Prime', [['amazon'], ['amazonprime'], ['prime', 'video'], ['primevideo']]),
  disney('Disney', [['disney'], ['disneyplus']]),
  globoPlay('GloboPlay', [['globoplay'], ['globo', 'play']]);

  const FiltroBusca(this.nome, this.termos);
  final String nome;

  /// Palavras inteiras e seguidas, já sem maiúsculas, acentos e símbolos.
  final List<List<String>> termos;

  bool aceita(String categoria) {
    final ps = palavrasBusca(categoria);
    for (final t in termos) {
      for (var i = 0; i + t.length <= ps.length; i++) {
        var igual = true;
        for (var k = 0; k < t.length && igual; k++) {
          igual = ps[i + k] == t[k];
        }
        // "Cine Max" é o Cinemax escrito separado.
        if (igual && !(t.first == 'max' && i > 0 && ps[i - 1] == 'cine')) return true;
      }
    }
    return false;
  }
}

/// Filtro → tipo (1 filme, 2 série) → ids das categorias.
typedef CategoriasDosFiltros = Map<FiltroBusca, Map<int, Set<String>>>;

/// Só entram os filtros com categoria em [porTipo] (tipo → (id, nome)).
CategoriasDosFiltros filtrosDasCategorias(Map<int, List<(String, String)>> porTipo) {
  final r = <FiltroBusca, Map<int, Set<String>>>{};
  for (final f in FiltroBusca.values) {
    final m = {
      for (final e in porTipo.entries) e.key: {for (final (id, nome) in e.value) if (f.aceita(nome)) id},
    }..removeWhere((_, ids) => ids.isEmpty);
    if (m.isNotEmpty) r[f] = m;
  }
  return r;
}
