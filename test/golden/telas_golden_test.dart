@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/data/supabase/acesso_controller.dart';
import 'package:vnexus_tv/features/acesso/layout_acesso.dart';
import 'package:vnexus_tv/features/auth/login_screen.dart';
import 'package:vnexus_tv/features/demo/dados_demo.dart';
import 'package:vnexus_tv/features/ao_vivo/ao_vivo_screen.dart';
import 'package:vnexus_tv/features/avisos/avisos.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';
import 'package:vnexus_tv/features/configuracoes/configuracoes_screen.dart';
import 'package:vnexus_tv/features/conteudo/detalhe_view.dart';
import 'package:vnexus_tv/features/conteudo/vn_dados.dart';
import 'package:vnexus_tv/features/filmes/vod_screen.dart';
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

    for (final filme in [true, false]) {
      testWidgets('$nome — ${filme ? 'Filmes' : 'Séries'}', (t) async {
        await prepararTela(t, tv: tv);
        final cats = filme ? DadosDemo.categoriasFilmes : DadosDemo.categoriasSeries;
        final itens = filme
            ? [for (final f in DadosDemo.filmes) ItemVod(f.extId, f.nome, f.capa, f.nota, f.ano, f.categoriaId)]
            : [for (final s in DadosDemo.series) ItemVod(s.extId, s.nome, s.capa, s.nota, s.ano, s.categoriaId)];
        await t.pumpWidget(appDemo(
          comNavegacao(
            VodView(
              titulo: filme ? 'Filmes' : 'Séries',
              filme: filme,
              tv: tv,
              autoplay: false,
              categorias: [(catTodosVod, 'Todos'), ...cats.entries.map((e) => (e.key, e.value))],
              categoria: catTodosVod,
              itens: itens,
              favoritos: filme ? DadosDemo.favoritosFilmes.map((e) => e.substring(0)).toSet() : DadosDemo.favoritosSeries,
              destaques: [
                if (filme)
                  for (final f in DadosDemo.filmes.take(7)) vnDestaqueFilme(f, categoria: cats[f.categoriaId])
                else
                  for (final s in DadosDemo.series) vnDestaqueSerie(s, categoria: cats[s.categoriaId]),
              ],
              onBuscar: () {},
              onPerfil: () {},
            ),
            tv: tv,
            aba: filme ? 2 : 3,
          ),
          tv: tv,
        ));
        await assentar(t);
        await expectLater(
            find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-${filme ? '11-filmes' : '12-series'}.png'));
      });
    }

    testWidgets('$nome — Detalhes', (t) async {
      await prepararTela(t, tv: tv);
      final s = DadosDemo.series.first;
      final eps = DadosDemo.episodios.where((e) => e.temporada == 1).toList();
      await t.pumpWidget(appDemo(
        comNavegacao(
          DetalheView(
            serie: true,
            tv: tv,
            titulo: s.nome,
            ano: s.ano,
            genero: 'Ficção',
            infoExtra: '3 temporadas',
            nota: s.nota,
            sinopse: s.sinopse,
            textoPrincipal: 'Continuar · T1:E4',
            onPrincipal: () {},
            onTrailer: () {},
            favorito: true,
            onFavoritar: () {},
            temporadas: const [1, 2, 3],
            temporada: 1,
            episodios: [
              for (final e in eps)
                EpisodioDetalhe(
                  numero: e.numero,
                  titulo: e.titulo,
                  sinopse: e.sinopse,
                  duracao: Duration(seconds: e.duracaoSeg!),
                  progresso: DadosDemo.progressoEpisodios['ep:${e.id}']?.$1 ?? 0,
                  concluido: DadosDemo.progressoEpisodios['ep:${e.id}']?.$2 ?? false,
                ),
            ],
            elenco: const ['Lia Moraes', 'Davi Nunes', 'Ana Ferraz', 'Caio Brandão', 'Rita Sol'],
            onVoltar: () {},
          ),
          tv: tv,
          aba: 3,
        ),
        tv: tv,
      ));
      await assentar(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-13-detalhes.png'));
    });

    testWidgets('$nome — Busca', (t) async {
      await prepararTela(t, tv: tv);
      await t.pumpWidget(appDemo(
        comNavegacao(
          BuscaView(
            tv: tv,
            controller: TextEditingController(),
            vozDisponivel: true, // o protótipo desenha o mic
            populares: const ['Futebol', 'Eclipse 9', 'Notícias', 'Fronteira Zero', 'Infantil', 'Documentário'],
            aoVivo: DadosDemo.canais.take(3).toList(),
            agora: DadosDemo.agora(base),
            agoraRef: base,
            onPerfil: () {},
          ),
          tv: tv,
          aba: tv ? 5 : -1,
        ),
        tv: tv,
      ));
      await assentar(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-16-busca.png'));
    });

    testWidgets('$nome — Configurações', (t) async {
      await prepararTela(t, tv: tv);
      await t.pumpWidget(appDemo(
        comNavegacao(
          ConfiguracoesView(
            tv: tv,
            secao: SecaoConfig.conta,
            onSecao: (_) {},
            onBuscar: () {},
            corpo: ContaView(
              tv: tv,
              usuario: 'joao.silva',
              nome: 'João Silva',
              status: 'ATIVO',
              plano: 'Mensal',
              vencimento: '28/11',
              venceTexto: 'vence em 3 dias',
              telasEmUso: 1,
              telas: 2,
              listas: 2,
              aparelhos: const [('TV da Sala · Android TV', 'Este aparelho · agora', true), ('Celular · Android', 'Último acesso ontem, 21:40', false)],
              onRenovar: () {},
              onSair: () {},
            ),
          ),
          tv: tv,
          aba: tv ? 7 : -1,
        ),
        tv: tv,
      ));
      await assentar(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-18-configuracoes.png'));
    });

    Widget comProvedores(Widget filho) => ProviderScope(
      overrides: [
        isTvProvider.overrideWithValue(tv),
        whatsappSuporteProvider.overrideWithValue('5591986161990'),
      ],
      child: filho,
    );

    testWidgets('$nome — Login', (t) async {
      await prepararTela(t, tv: tv);
      await t.pumpWidget(comProvedores(appDemo(const LoginScreen(), tv: tv)));
      await assentar(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-02-login.png'));
    });

    testWidgets('$nome — Aguardando liberação', (t) async {
      await prepararTela(t, tv: tv);
      await t.pumpWidget(comProvedores(appDemo(
        LayoutAcesso(
          icone: Icons.notifications_none_rounded,
          titulo: 'Cadastro enviado!',
          mensagem: 'O usuário @joao.silva está aguardando liberação do administrador.\n'
              'Assim que for liberado, o app entra sozinho, sem precisar fazer nada.',
          filhos: [
            const LinhaInfo('Status', 'Aguardando liberação', corValor: VnCor.ambar, ponto: true),
            const SizedBox(height: 12),
            Center(child: VnBotao(texto: 'Verificar agora', icone: Icons.refresh_rounded, primario: true, onTap: () {})),
            const SizedBox(height: 10),
            Center(child: VnBotao(texto: 'Sair', onTap: () {})),
          ],
        ),
        tv: tv,
      )));
      await assentar(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-04-aguardando-liberacao.png'));
    });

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
