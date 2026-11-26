/// Regras do player de filmes e séries no estilo Netflix (Dart puro, testável).
///
/// Listas IPTV não trazem marcação de abertura nem de créditos, então:
/// - a abertura é **aprendida** com o próprio usuário (saltos no começo do episódio);
/// - o início dos créditos usa um padrão (série: 40 s; filme: 2 min ou 4%) e
///   também aprende quando a pessoa costuma pular para o próximo antes disso.
library;

// ---------------------------------------------------------------------------
// Próximo episódio
// ---------------------------------------------------------------------------

typedef PosicaoEpisodio = ({int temporada, int numero});

/// Índice do próximo episódio: o seguinte da mesma temporada; senão o 1º da
/// próxima temporada; senão `null` (fim da série). Funciona com a lista fora
/// de ordem e com números/temporadas faltando.
int? indiceProximoEpisodio(List<PosicaoEpisodio> eps, int atual) {
  if (atual < 0 || atual >= eps.length) return null;
  final a = eps[atual];
  int? melhor;
  for (var i = 0; i < eps.length; i++) {
    if (i == atual) continue;
    final e = eps[i];
    final depois = e.temporada > a.temporada || (e.temporada == a.temporada && e.numero > a.numero);
    if (!depois) continue;
    if (melhor == null) {
      melhor = i;
      continue;
    }
    final m = eps[melhor];
    if (e.temporada < m.temporada || (e.temporada == m.temporada && e.numero < m.numero)) melhor = i;
  }
  return melhor;
}

// ---------------------------------------------------------------------------
// Abertura e resumo (aprendidos)
// ---------------------------------------------------------------------------

/// Um trecho em segundos (início e fim).
class Trecho {
  const Trecho(this.inicio, this.fim);
  final double inicio;
  final double fim;

  List<double> toJson() => [inicio, fim];
  static Trecho? fromJson(Object? j) {
    if (j is List && j.length == 2 && j[0] is num && j[1] is num) {
      return Trecho((j[0] as num).toDouble(), (j[1] as num).toDouble());
    }
    return null;
  }

  @override
  bool operator ==(Object other) => other is Trecho && other.inicio == inicio && other.fim == fim;
  @override
  int get hashCode => Object.hash(inicio, fim);
  @override
  String toString() => 'Trecho($inicio–$fim)';
}

class AprendizadoAbertura {
  AprendizadoAbertura._();

  /// A abertura precisa começar nos primeiros 6 minutos.
  static const limiteInicioAbertura = 360.0;

  /// O resumo, no 1º minuto (episódio 2 em diante).
  static const limiteInicioResumo = 60.0;
  static const saltoMinimo = 20.0;
  static const saltoMaximo = 150.0;

  /// Antecedência com que o botão aparece.
  static const antecedencia = 5.0;

  /// Um salto (seek ou toques de +10 s seguidos) vira amostra se começou no
  /// limite e tem entre 20 e 150 s.
  static Trecho? avaliarSalto(double antes, double depois, {bool resumo = false}) {
    final limite = resumo ? limiteInicioResumo : limiteInicioAbertura;
    final d = depois - antes;
    if (antes < 0 || antes > limite) return null;
    if (d < saltoMinimo || d > saltoMaximo) return null;
    return Trecho(antes, depois);
  }

  /// Média das últimas 3 amostras.
  static Trecho? media(List<Trecho> amostras) {
    if (amostras.isEmpty) return null;
    final u = amostras.length > 3 ? amostras.sublist(amostras.length - 3) : amostras;
    final i = u.map((e) => e.inicio).reduce((a, b) => a + b) / u.length;
    final f = u.map((e) => e.fim).reduce((a, b) => a + b) / u.length;
    return Trecho(i, f);
  }

  /// Guarda no máximo as 3 últimas.
  static List<Trecho> adicionar(List<Trecho> amostras, Trecho nova) {
    final l = [...amostras, nova];
    return l.length > 3 ? l.sublist(l.length - 3) : l;
  }

  /// Mostrar "Pular abertura" de `inicio − 5 s` até `fim`.
  static bool mostrarBotao(double posicao, Trecho? t) =>
      t != null && posicao >= t.inicio - antecedencia && posicao < t.fim;

  /// Depois de usar "Pular abertura", voltar de 3 a 30 s indica que o fim
  /// estava adiantado: devolve uma amostra corrigida.
  static Trecho? ajusteAposVoltar(Trecho usado, double posicaoDepoisDeVoltar) {
    final volta = usado.fim - posicaoDepoisDeVoltar;
    if (volta < 3 || volta > 30) return null;
    return Trecho(usado.inicio, posicaoDepoisDeVoltar);
  }
}

/// Junta toques seguidos de +10 s num único salto (para o aprendizado).
class AcumuladorSalto {
  AcumuladorSalto({this.intervalo = const Duration(milliseconds: 1800)});
  final Duration intervalo;

  double? _origem;
  double? _destino;
  DateTime? _ultimo;

  /// Registra um salto. Se o anterior terminou há pouco, eles se somam.
  void registrar(double antes, double depois, DateTime agora) {
    final emSequencia = _ultimo != null &&
        agora.difference(_ultimo!) <= intervalo &&
        _destino != null &&
        (antes - _destino!).abs() < 4;
    if (!emSequencia) _origem = antes;
    _destino = depois;
    _ultimo = agora;
  }

  /// Salto fechado (sem novos toques por [intervalo]) ou `null`.
  Trecho? fechar(DateTime agora) {
    if (_ultimo == null || agora.difference(_ultimo!) < intervalo) return null;
    final t = (_origem != null && _destino != null) ? Trecho(_origem!, _destino!) : null;
    _origem = _destino = null;
    _ultimo = null;
    return t;
  }
}

// ---------------------------------------------------------------------------
// Início dos créditos
// ---------------------------------------------------------------------------

class InicioCreditos {
  InicioCreditos._();

  static const padraoSerie = Duration(seconds: 40);
  static const minimoFilme = Duration(minutes: 2);
  static const antecedenciaMin = 15;
  static const antecedenciaMax = 300;

  /// Posição em que começam os créditos, ou `null` se a duração é desconhecida.
  /// [aprendido]: segundos antes do fim em que a pessoa costuma pular.
  static Duration? calcular({
    required Duration duracao,
    required bool serie,
    List<int> aprendido = const [],
  }) {
    if (duracao <= Duration.zero) return null;
    Duration antes;
    final media = mediaAntecedencia(aprendido);
    if (media != null) {
      antes = Duration(seconds: media);
    } else if (serie) {
      antes = padraoSerie;
    } else {
      final pct = Duration(milliseconds: (duracao.inMilliseconds * 0.04).round());
      antes = pct > minimoFilme ? pct : minimoFilme;
    }
    // Vídeos curtos: nunca antes da metade.
    if (antes * 2 > duracao) antes = Duration(milliseconds: duracao.inMilliseconds ~/ 2);
    return duracao - antes;
  }

  static int? mediaAntecedencia(List<int> amostras) {
    final v = amostras.where((s) => s >= antecedenciaMin && s <= antecedenciaMax).toList();
    if (v.isEmpty) return null;
    final u = v.length > 3 ? v.sublist(v.length - 3) : v;
    return (u.reduce((a, b) => a + b) / u.length).round();
  }

  /// A pessoa apertou "Próximo" em [posicao]: vira amostra se estiver entre
  /// 15 s e 5 min antes do fim.
  static int? amostraAntecipacao(Duration posicao, Duration duracao) {
    if (duracao <= Duration.zero) return null;
    final antes = (duracao - posicao).inSeconds;
    if (antes < antecedenciaMin || antes > antecedenciaMax) return null;
    return antes;
  }
}

// ---------------------------------------------------------------------------
// Concluído / retomar
// ---------------------------------------------------------------------------

class RegrasProgresso {
  RegrasProgresso._();

  /// Concluído ao chegar nos créditos ou em 95%.
  static bool concluido(Duration posicao, Duration duracao, Duration? inicioCreditos) {
    if (duracao <= Duration.zero) return false;
    if (inicioCreditos != null && posicao >= inicioCreditos) return true;
    return posicao.inMilliseconds >= duracao.inMilliseconds * 0.95;
  }

  /// "Continuar de 00:42:10?" só entre 2% e o início dos créditos.
  static bool perguntarRetomar(Duration posicao, Duration duracao, Duration? inicioCreditos) {
    if (duracao <= Duration.zero) return posicao > const Duration(seconds: 30);
    if (posicao.inMilliseconds < duracao.inMilliseconds * 0.02) return false;
    final limite = inicioCreditos ?? Duration(milliseconds: (duracao.inMilliseconds * 0.95).round());
    return posicao < limite;
  }
}

/// Uma linha de progresso, só com o que a regra do "Continuar assistindo" usa.
class ItemProgresso {
  const ItemProgresso({
    required this.chave,
    required this.tipo,
    required this.concluido,
    required this.posicaoMs,
    required this.atualizadoEm,
    this.serieId,
    this.proximoDaSerie = false,
  });

  final String chave;
  final String tipo; // filme | episodio
  final bool concluido;
  final int posicaoMs;
  final int atualizadoEm;
  final String? serieId;

  /// Criado ao concluir o episódio anterior (começa do início).
  final bool proximoDaSerie;
}

/// Regra do "Continuar assistindo":
/// - filme: aparece se começado (≥ 30 s) e não concluído;
/// - série: vale só o registro mais recente da série; se ele estiver
///   concluído (fim da série), a série sai da fileira; o "próximo episódio"
///   criado ao concluir o anterior aparece mesmo na posição zero.
List<T> selecionarContinuar<T>(List<T> itens, ItemProgresso Function(T) ler, {int limite = 20}) {
  final ordenados = [...itens]..sort((a, b) => ler(b).atualizadoEm.compareTo(ler(a).atualizadoEm));
  final series = <String>{};
  final r = <T>[];
  for (final it in ordenados) {
    final p = ler(it);
    if (p.tipo == 'filme') {
      if (!p.concluido && p.posicaoMs >= 30000) r.add(it);
    } else if (p.tipo == 'episodio') {
      final s = p.serieId ?? p.chave;
      if (!series.add(s)) continue; // já decidimos pelo registro mais recente
      if (p.concluido) continue;
      if (p.posicaoMs >= 30000 || p.proximoDaSerie) r.add(it);
    }
    if (r.length >= limite) break;
  }
  return r;
}

// ---------------------------------------------------------------------------
// "Ainda está assistindo?"
// ---------------------------------------------------------------------------

class ContadorAindaAssistindo {
  ContadorAindaAssistindo({DateTime? agora}) : _ultimaInteracao = agora ?? DateTime.now();

  static const episodiosSeguidos = 3;
  static const limiteTv = Duration(minutes: 90);

  int _automaticos = 0;
  DateTime _ultimaInteracao;

  int get automaticos => _automaticos;

  /// Qualquer interação (tecla, toque, seek, pausa, menu) zera o contador.
  void interacao([DateTime? agora]) {
    _automaticos = 0;
    _ultimaInteracao = agora ?? DateTime.now();
  }

  /// Chamado ao iniciar um episódio automaticamente. `true` = perguntar antes.
  bool aoIniciarAutomatico({DateTime? agora, bool isTv = false}) {
    _automaticos++;
    if (_automaticos >= episodiosSeguidos) return true;
    final t = agora ?? DateTime.now();
    return isTv && t.difference(_ultimaInteracao) >= limiteTv;
  }
}
