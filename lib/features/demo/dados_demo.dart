import 'dart:convert';

import '../../data/iptv/modelos.dart';
import '../../data/local/database.dart';

/// Modo demonstração: dados de exemplo parecidos com os do protótipo
/// (nenhum conteúdo real). Usados nos testes de imagem (golden) e no
/// comparativo visual com o protótipo.
class DadosDemo {
  DadosDemo._();

  static const lista = 'demo';

  static FilmeRow _f(int i, String nome, int ano, double nota, String cat) => FilmeRow(
    id: i,
    listaId: lista,
    extId: 'f$i',
    nome: nome,
    nomeNorm: nome.toLowerCase(),
    categoriaId: cat,
    nota: nota,
    ano: ano,
    ordem: i,
  );

  static SerieRow _s(int i, String nome, int ano, double nota, String cat, String sinopse) => SerieRow(
    id: i,
    listaId: lista,
    extId: 's$i',
    nome: nome,
    nomeNorm: nome.toLowerCase(),
    categoriaId: cat,
    nota: nota,
    ano: ano,
    sinopse: sinopse,
    ordem: i,
  );

  static final filmes = [
    _f(1, 'Órbita Silenciosa', 2024, 7.9, 'scifi'),
    _f(2, 'Neon Distrito', 2025, 8.4, 'acao'),
    _f(3, 'A Última Maré', 2025, 8.1, 'drama'),
    _f(4, 'Sertão Elétrico', 2023, 7.2, 'faroeste'),
    _f(5, 'Código Âmbar', 2024, 7.6, 'suspense'),
    _f(6, 'Eclipse 9', 2025, 8.6, 'aventura'),
    _f(7, 'Raízes do Norte', 2022, 7.4, 'documentario'),
    _f(8, 'Turno da Noite', 2024, 7.0, 'suspense'),
    _f(9, 'Bolhas & Cia', 2023, 6.9, 'animacao'),
  ];

  static final series = [
    _s(1, 'Fronteira Zero', 2025, 7.5, 'ficcao', 'Na última cidade antes do vazio, uma patrulha descobre que a fronteira está se movendo.'),
    _s(2, 'Casa Aurora', 2024, 8.0, 'drama', 'Três gerações dividem uma casa e um segredo.'),
    _s(3, 'Sinal Perdido', 2025, 7.8, 'misterio', 'Uma rádio pirata capta mensagens do futuro.'),
    _s(4, 'Turno da Noite', 2023, 7.1, 'policial', 'Plantões que ninguém quer.'),
  ];

  static const categoriasFilmes = {
    'scifi': 'Ficção científica',
    'acao': 'Ação',
    'drama': 'Drama',
    'faroeste': 'Faroeste',
    'suspense': 'Suspense',
    'aventura': 'Aventura',
    'documentario': 'Documentário',
    'animacao': 'Animação',
  };

  static const categoriasSeries = {
    'ficcao': 'Ficção',
    'drama': 'Drama',
    'misterio': 'Mistério',
    'policial': 'Policial',
  };

  static CanalRow _c(int n, String nome, String cat, {bool catchup = false}) => CanalRow(
    id: n,
    listaId: lista,
    extId: 'c$n',
    nome: nome,
    nomeNorm: nome.toLowerCase(),
    numero: n,
    categoriaId: cat,
    epgChave: 'c$n',
    catchup: catchup ? 'xc' : null,
    ordem: n,
  );

  static final canais = [
    _c(1, 'Nexus News 24', 'noticias', catchup: true),
    _c(2, 'Arena Esportes 1', 'esportes', catchup: true),
    _c(3, 'Arena Esportes 2', 'esportes', catchup: true),
    _c(4, 'Cine Nexus', 'filmes'),
    _c(5, 'Ação HD', 'filmes'),
    _c(6, 'Planeta Kids', 'infantil'),
    _c(7, 'Toon Mix', 'infantil'),
    _c(8, 'Doc Mundo', 'documentarios', catchup: true),
    _c(9, 'Terra Natureza', 'documentarios', catchup: true),
    _c(10, 'Hits FM TV', 'musica'),
  ];

  static const categoriasCanais = {
    'noticias': 'Notícias',
    'esportes': 'Esportes',
    'filmes': 'Filmes',
    'infantil': 'Infantil',
    'documentarios': 'Documentários',
    'musica': 'Música',
  };

  static const favoritosCanais = {'c1', 'c2', 'c4'};
  static const favoritosFilmes = {'f1'};
  static const favoritosSeries = {'s1'};

  /// Programa atual de cada canal, com hora fixa (imagens estáveis nos testes).
  static Map<String, ProgramaEpg> agora(DateTime base) {
    const titulos = [
      'Previsão & Trânsito',
      'Estadual — Rodada 12',
      'Estadual — Rodada 12',
      'Marés de Fogo',
      'Neon Distrito',
      'Bolhas & Cia',
      'Robôs de Papel',
      'Civilizações Perdidas',
      'Civilizações Perdidas',
      'Top 20 da Semana',
    ];
    const pct = [.55, .12, .5, .67, .64, .64, .08, .55, .1, .3];
    return {
      for (var i = 0; i < canais.length; i++)
        'c${i + 1}': ProgramaEpg(
          canalId: 'c${i + 1}',
          inicio: base.subtract(Duration(minutes: (60 * pct[i]).round())),
          fim: base.add(Duration(minutes: (60 * (1 - pct[i])).round())),
          titulo: titulos[i],
        ),
    };
  }

  static ProgressoRow _p(String chave, String tipo, String titulo, int pos, int dur, Map<String, Object?> extra) => ProgressoRow(
    listaId: lista,
    chave: chave,
    tipo: tipo,
    titulo: titulo,
    posicaoMs: pos * 60000,
    duracaoMs: dur * 60000,
    concluido: false,
    atualizadoEm: 0,
    extra: jsonEncode(extra),
  );

  static final continuar = [
    _p('filme:f2', 'filme', 'Neon Distrito', 80, 114, {}),
    _p('ep:e4', 'episodio', 'Fronteira Zero • T1:E4 · Maré Alta', 25, 54,
        {'serieId': 's1', 'serieNome': 'Fronteira Zero', 'temporada': 1, 'numero': 4}),
    _p('filme:f7', 'filme', 'Raízes do Norte', 40, 95, {}),
    _p('ep:e9', 'episodio', 'Turno da Noite • T2:E7', 10, 48,
        {'serieId': 's4', 'serieNome': 'Turno da Noite', 'temporada': 2, 'numero': 7}),
  ];

  static final episodios = [
    for (var n = 1; n <= 6; n++)
      EpisodioItem(
        id: 'e$n',
        serieId: 's1',
        temporada: 1,
        numero: n,
        titulo: const ['O Começo', 'Ponto Cego', 'Sinais', 'Maré Alta', 'Contra o Tempo', 'Ruptura'][n - 1],
        sinopse: const [
          'Tudo muda quando uma mensagem antiga reaparece.',
          'Uma decisão errada coloca o grupo em risco.',
          'Pistas apontam para alguém de dentro.',
          'A verdade vem à tona no pior momento.',
          'Uma corrida contra o relógio.',
          'Nada mais será como antes.',
        ][n - 1],
        duracaoSeg: (42 + n * 3) * 60,
      ),
    for (var t = 2; t <= 3; t++)
      for (var n = 1; n <= 4; n++)
        EpisodioItem(id: 't${t}e$n', serieId: 's1', temporada: t, numero: n, titulo: 'Episódio $n', duracaoSeg: 2700),
  ];

  /// Progresso dos episódios da T1 (para a tela de detalhes).
  static final progressoEpisodios = {
    'ep:e1': (1.0, true),
    'ep:e2': (1.0, true),
    'ep:e3': (1.0, true),
    'ep:e4': (.35, false),
  };
}
