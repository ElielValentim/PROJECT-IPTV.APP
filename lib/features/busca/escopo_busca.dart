import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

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
        filmes => 'Buscar em Filmes',
        series => 'Buscar em Séries',
        canais => 'Buscar em Ao vivo',
      };

  /// Texto do campo com um filtro ativo (APP-19).
  String dicaFiltro(String filtro) => this == geral ? 'Filmes e séries · $filtro' : '$dica · $filtro';

  /// Botão que desliga o filtro quando nada foi encontrado nele.
  String get semFiltro => switch (this) { filmes => 'Buscar em todos os filmes', series => 'Buscar em todas as séries', _ => 'Buscar em tudo' };

  /// Nome da aba na mensagem de nada encontrado (vazio na busca geral).
  String get aba => switch (this) { geral => '', filmes => 'Filmes', series => 'Séries', canais => 'Ao vivo' };

  bool get incluiCanais => this == geral || this == canais;
  bool get incluiFilmes => this == geral || this == filmes;
  bool get incluiSeries => this == geral || this == series;
}

/// Lupa da aba. Na TV e no Windows a aba continua montada por baixo: o Voltar
/// cai na mesma posição. No celular, como sempre foi.
void abrirBuscaDaAba(BuildContext context, EscopoBusca escopo, {required bool tv}) {
  if (tv) {
    context.push(escopo.rota);
  } else {
    context.go(escopo.rota);
  }
}
