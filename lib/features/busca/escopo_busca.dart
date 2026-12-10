import '../../router/rotas.dart';

/// De onde a busca foi aberta (decisão do Eliel, 10/12/2026 — fora do
/// protótipo): o Início busca tudo; Filmes, Séries e Ao vivo buscam só o seu tipo.
enum EscopoBusca {
  geral,
  filmes,
  series,
  canais;

  static EscopoBusca de(String? valor) => values.firstWhere((e) => e.name == valor, orElse: () => geral);

  /// Rota da busca com o escopo (`/busca?escopo=filmes`).
  String get rota => this == geral ? Rotas.busca : '${Rotas.busca}?escopo=$name';

  /// Texto do campo: no Início, o do protótipo; nas abas, fora do protótipo.
  String get dica => switch (this) {
        geral => 'Canais, filmes, séries…',
        filmes => 'Buscar filmes…',
        series => 'Buscar séries…',
        canais => 'Buscar canais…',
      };

  bool get incluiCanais => this == geral || this == canais;
  bool get incluiFilmes => this == geral || this == filmes;
  bool get incluiSeries => this == geral || this == series;
}
