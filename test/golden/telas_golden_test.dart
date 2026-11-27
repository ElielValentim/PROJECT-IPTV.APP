@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/features/demo/dados_demo.dart';
import 'package:vnexus_tv/features/ao_vivo/ao_vivo_screen.dart';
import 'package:vnexus_tv/features/avisos/avisos.dart';
import 'package:vnexus_tv/features/inicio/inicio_screen.dart';
import 'package:vnexus_tv/features/minha_lista/minha_lista_screen.dart';

import 'golden_utils.dart';

/// Capturas do app com os dados de demonstração, para comparar com
/// `docs/referencias/telas/*.jpg` (ver `docs/COMPARATIVO_VISUAL.md`).
///
/// Gerar/atualizar: `flutter test --update-goldens --tags golden`
void main() {
  final base = DateTime.utc(2026, 11, 26, 21, 30);

  final inicio = DadosInicio(
    filmes: DadosDemo.filmes,
    series: DadosDemo.series,
    continuar: DadosDemo.continuar,
    aoVivo: DadosDemo.canais.take(6).toList(),
    agora: DadosDemo.agora(base),
    favFilmes: DadosDemo.favoritosFilmes,
    favSeries: DadosDemo.favoritosSeries,
    categoriasFilmes: DadosDemo.categoriasFilmes,
    categoriasSeries: DadosDemo.categoriasSeries,
    categoriasAoVivo: DadosDemo.categoriasCanais.entries.map((e) => (e.key, e.value)).toList(),
  );
  const aviso = AvisoInicio(
    id: 'vencimento',
    titulo: 'Sua mensalidade vence em 3 dias',
    texto: '(28/11). Renove com o suporte para não perder o acesso.',
    renovar: true,
  );

  final cont = <String, int>{};
  for (final c in DadosDemo.canais) {
    cont[c.categoriaId] = (cont[c.categoriaId] ?? 0) + 1;
  }
  final categoriasAoVivo = [
    CategoriaContada(catTodos, 'Todos', DadosDemo.canais.length),
    CategoriaContada(catFavoritos, 'Favoritos', DadosDemo.favoritosCanais.length),
    for (final e in DadosDemo.categoriasCanais.entries) CategoriaContada(e.key, e.value, cont[e.key] ?? 0),
  ];
  final canaisEpg = CanaisComEpg(
    DadosDemo.canais,
    DadosDemo.agora(base),
    favoritos: DadosDemo.favoritosCanais,
    categorias: DadosDemo.categoriasCanais,
  );

  for (final tv in [false, true]) {
    final nome = tv ? 'tv' : 'mobile';

    testWidgets('$nome — TV ao vivo', (t) async {
      await prepararTela(t, tv: tv);
      await t.pumpWidget(appDemo(
        comNavegacao(
          AoVivoView(
            tv: tv,
            categorias: categoriasAoVivo,
            categoria: catTodos,
            dados: canaisEpg,
            nomeLista: 'Lista Principal',
            focado: DadosDemo.canais[1],
            agoraRef: base,
            onBuscar: () {},
            onPerfil: () {},
            onGuia: () {},
          ),
          tv: tv,
          aba: 1,
        ),
        tv: tv,
      ));
      await assentar(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-09-tv-ao-vivo.png'));
    });

    testWidgets('$nome — Início', (t) async {
      await prepararTela(t, tv: tv);
      await t.pumpWidget(appDemo(
        comNavegacao(
          InicioView(
            dados: inicio,
            tv: tv,
            aba: 0,
            autoplay: false,
            aviso: aviso,
            agoraRef: base,
            onBuscar: () {},
            onPerfil: () {},
            onFecharAviso: () {},
            onRenovar: () {},
          ),
          tv: tv,
          aba: 0,
        ),
        tv: tv,
      ));
      await assentar(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-08-inicio.png'));
    });

    testWidgets('$nome — Minha lista', (t) async {
      await prepararTela(t, tv: tv);
      await t.pumpWidget(appDemo(
        comNavegacao(
          MinhaListaView(
            tv: tv,
            aba: 0,
            onAba: (_) {},
            onBuscar: () {},
            onPerfil: () {},
            agoraRef: base,
            dados: DadosMinhaLista(
              canais: DadosDemo.canais.where((c) => DadosDemo.favoritosCanais.contains(c.extId)).toList(),
              agora: DadosDemo.agora(base),
              filmes: DadosDemo.filmes.take(3).toList(),
              series: DadosDemo.series.take(2).toList(),
              continuar: DadosDemo.continuar,
            ),
          ),
          tv: tv,
          aba: 4,
        ),
        tv: tv,
      ));
      await assentar(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-17-minha-lista.png'));
    });
  }
}
