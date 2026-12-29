import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/device/device_profile.dart';
import '../../core/device/janela.dart';
import '../../core/device/orientacao.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/tv_keys.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/conexao/teste_conexao.dart' show ReproducaoAberta;
import '../../data/falhas/travamentos.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/preferencias_vod.dart';
import '../../data/local/preferences.dart';
import '../../data/supabase/presenca_controller.dart';
import '../../router/rotas.dart';
import '../listas/listas_controller.dart';
import '../../data/falhas/falhas_controller.dart';
import 'diagnostico_player.dart';
import 'item_reproducao.dart';
import 'regra_reconexao.dart';
import 'logica_vod.dart';
import 'widgets_vod.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key, required this.pedido});
  final PedidoReproducao pedido;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  /// "Assistindo agora" no painel. Só o player em tela cheia conta (a prévia não).
  late final PresencaController _presenca;
  bool _viuPrimeiroQuadro = false;

  int get _maxTentativas => RegraReconexao.maxTentativas(aoVivo: _item.aoVivo);

  late final Player _player;
  late final VideoController _video;
  final _foco = FocusNode(debugLabel: 'player');
  final _focoPlay = FocusNode(debugLabel: 'botao-play');
  final _subs = <StreamSubscription<Object?>>[];

  late int _indice;
  late ItemReproducao _item;
  late Proporcao _proporcao;
  bool _usandoAlternativa = false;

  // Interface
  bool _controles = true;
  bool _painelCanais = false;
  Timer? _timerControles;
  String? _aviso; // "Reconectando…", "+10 s"...
  Timer? _timerAviso;
  String? _erroFinal;
  String _numeroDigitado = '';
  Timer? _timerNumero;
  bool _mostrarNumeroCanal = false;
  Timer? _timerNumeroCanal;

  // Estado do player
  bool _tocando = false;
  bool _carregando = true;
  Duration _posicao = Duration.zero;
  Duration _duracao = Duration.zero;
  Duration _buffer = Duration.zero;
  Tracks _faixas = const Tracks();
  Track _faixaAtual = const Track();

  // Reconexão / travamento
  int _tentativas = 0;
  /// Últimas mensagens do mpv (mascaradas) e se travou, para o registro de falhas.
  final _ultimasMpv = <String>[];
  bool _travouNoBuffer = false;
  final _travamentos = ContadorTravamentos();
  /// Posição em que o player foi reaberto na última reconexão.
  Duration _reabertoEm = Duration.zero;
  Timer? _timerReconexao;
  DateTime? _bufferDesde;
  DateTime _ultimoAvanco = DateTime.now();
  Duration _ultimaPosicao = Duration.zero;
  DateTime? _erroEm;
  Timer? _vigia;

  // Progresso
  Timer? _timerProgresso;

  // EPG (ao vivo)
  ProgramaEpg? _agora;
  ProgramaEpg? _proximo;

  // Filmes e séries (estilo Netflix) --------------------------------------
  late PreferenciasVod _pv;
  final _contador = ContadorAindaAssistindo();
  bool _aindaAssistindo = false;
  Timer? _timerAindaAssistindo;
  int? _pendenteAuto;
  Trecho? _abertura;
  Trecho? _resumo;
  List<Trecho> _amostrasAbertura = [];
  List<Trecho> _amostrasResumo = [];
  List<int> _amostrasCreditos = [];
  final _acum = AcumuladorSalto();
  Trecho? _aberturaUsada;
  DateTime? _aberturaUsadaEm;
  bool _puladaAuto = false;

  // Padrões automáticos (estilo Netflix)
  String? _serieAnterior;

  /// "Começar do início" por 6 s depois de retomar sozinho.
  bool _mostrarDoInicio = false;
  Timer? _timerDoInicio;

  /// "Abertura pulada · Voltar" por 5 s depois do pulo automático.
  Trecho? _aberturaPuladaAuto;
  Timer? _timerPuloAuto;

  /// Faixas da série a aplicar quando as faixas do episódio chegarem.
  FaixasSerie? _faixasPendentes;
  bool _fimMostrado = false;
  bool _assistindoCreditos = false;
  bool _modoPos = false;
  List<SugestaoVod> _sugestoes = const [];
  bool _concluidoMarcado = false;
  bool _bloqueado = false;
  bool _carregandoTitulo = false;
  bool? _rippleEsquerda;
  int _rippleSeg = 0;
  Timer? _timerRipple;
  int _repeticoesSeta = 0;
  Duration? _alvoSeek;
  DateTime? _alvoSeekEm;
  bool _sonoFimEpisodio = false;
  double _escalaLegenda = 1.0;

  // Gestos (celular)
  String? _gestoTexto;
  double _volume = 0.5;
  double _brilho = 0.5;

  // Lidos uma vez: não se usa `ref` no dispose.
  late final bool _isTv;
  late final CatalogoRepository _repo;
  bool _telaRestaurada = false;

  @override
  void initState() {
    super.initState();
    _isTv = ref.read(isTvProvider);
    _presenca = ref.read(presencaProvider.notifier);
    _repo = ref.read(catalogoRepositoryProvider);
    _pv = ref.read(preferenciasVodProvider(widget.pedido.listaId));
    final cfg = ref.read(settingsProvider);
    _proporcao = cfg.proporcao;
    _indice = widget.pedido.indice.clamp(0, widget.pedido.fila.length - 1);
    _item = widget.pedido.fila[_indice];

    ReproducaoAberta.abriu();
    _player = Player(
      configuration: PlayerConfiguration(
        title: 'VNEXUS TV',
        // Avisos e erros do mpv/FFmpeg vão para o logcat (mascarados) para diagnóstico.
        logLevel: MPVLogLevel.warn,
        bufferSize: cfg.buffer.megas * 1024 * 1024,
        protocolWhitelist: const [
          'udp',
          'rtp',
          'rtsp',
          'rtmp',
          'tcp',
          'tls',
          'data',
          'file',
          'http',
          'https',
          'crypto',
          'hls',
        ],
      ),
    );
    _video = VideoController(_player);
    _ouvir();
    _configurarTela();
    WakelockPlus.enable();
    _vigia = Timer.periodic(const Duration(seconds: 1), (_) => _verificarTravamento());
    _timerProgresso = Timer.periodic(const Duration(seconds: 10), (_) => _salvarProgresso());
    WidgetsBinding.instance.addPostFrameCallback((_) => _abrir(_item, perguntarRetomar: true));
  }

  Future<void> _configurarTela() async {
    // Windows (modo TV): tela cheia da janela no lugar da orientação.
    await Janela.telaCheia(true);
    if (!_isTv) {
      await Orientacao.player();
      try {
        VolumeController.instance.showSystemUI = false;
        _volume = await VolumeController.instance.getVolume();
        _brilho = await ScreenBrightness.instance.application;
      } catch (_) {}
    }
  }

  /// Volta para a vertical e devolve as barras do sistema (qualquer saída:
  /// Voltar, gesto, fim do vídeo, erro, timer).
  Future<void> _restaurarTela() async {
    if (_telaRestaurada) return;
    _telaRestaurada = true;
    await Janela.telaCheia(false);
    if (!_isTv) {
      await Orientacao.navegacao();
      try {
        await ScreenBrightness.instance.resetApplicationScreenBrightness();
        VolumeController.instance.showSystemUI = true;
      } catch (_) {}
    }
  }

  void _ouvir() {
    final s = _player.stream;
    _subs.addAll([
      s.playing.listen((v) {
        setState(() => _tocando = v);
        if (_viuPrimeiroQuadro) v ? _presenca.tocando() : _presenca.pausado();
      }),
      s.position.listen((v) {
        if (v != _ultimaPosicao) {
          _ultimaPosicao = v;
          _ultimoAvanco = DateTime.now();
          if (_tentativas > 0 && RegraReconexao.recuperou(posicao: v, reabertoEm: _reabertoEm)) {
            _tentativas = 0;
            _mostrarAviso(null);
          }
        }
        if (mounted && (_controles || !_item.aoVivo)) setState(() => _posicao = v);
        if (_carregandoTitulo && v > Duration.zero && mounted) setState(() => _carregandoTitulo = false);
        if (!_viuPrimeiroQuadro && v > Duration.zero) {
          _viuPrimeiroQuadro = true;
          _presenca.tocando();
        }
        if (!_item.aoVivo) _marcos(v);
      }),
      s.duration.listen((v) => setState(() => _duracao = v)),
      s.buffer.listen((v) {
        if (mounted && _controles) setState(() => _buffer = v);
      }),
      s.height.listen((_) {
        if (mounted && _controles) setState(() {});
      }),
      s.buffering.listen((v) {
        _bufferDesde = v ? (_bufferDesde ?? DateTime.now()) : null;
        _travamentos.carregando(v, DateTime.now(), valendo: _viuPrimeiroQuadro && !_carregandoTitulo && _tocando);
        setState(() => _carregando = v);
      }),
      s.tracks.listen((v) {
        setState(() => _faixas = v);
        _aplicarFaixasPendentes(v);
      }),
      s.track.listen((v) => setState(() => _faixaAtual = v)),
      s.error.listen((e) {
        debugPrint('Player: erro de reprodução: ${mascararTexto(e)}');
        _ultimasMpv.add('erro: ${mascararTexto(e)}');
        if (_ultimasMpv.length > 8) _ultimasMpv.removeAt(0);
        _erroEm = DateTime.now();
      }),
      // Mensagens do mpv/FFmpeg (aviso ou pior), sem credenciais, para o logcat.
      s.log.listen((l) {
        final linha = '${l.prefix} ${l.level}: ${mascararTexto(l.text.trim())}';
        debugPrint('Player[mpv] $linha');
        _ultimasMpv.add(linha);
        if (_ultimasMpv.length > 8) _ultimasMpv.removeAt(0);
      }),
      s.completed.listen((fim) {
        if (!fim) return;
        if (_item.aoVivo) {
          _reconectar(motivo: 'fim do stream');
        } else {
          _aoTerminarVod();
        }
      }),
    ]);
  }

  // ---------------------------------------------------------------------------
  // Abrir / reconectar
  // ---------------------------------------------------------------------------

  /// `''` = a lista funciona sem User-Agent; `null` = padrão do app.
  String _uaDe(ItemReproducao i) => i.userAgent ?? ref.read(userAgentProvider);

  Map<String, String> _cabecalhos(ItemReproducao i) => {
    if (_uaDe(i).isNotEmpty) 'User-Agent': _uaDe(i),
    if (i.referrer?.isNotEmpty ?? false) 'Referer': i.referrer!,
  };

  Future<void> _aplicarPreferencias(ItemReproducao i) async {
    final cfg = ref.read(settingsProvider);
    final nativo = _player.platform;
    if (nativo is! NativePlayer) return;
    try {
      // Mesmo User-Agent e cabeçalhos da conexão com a lista.
      await nativo.setProperty('user-agent', _uaDe(i));
      await nativo.setProperty('referrer', i.referrer ?? '');
      await nativo.setProperty(
        'http-header-fields',
        (i.referrer?.isNotEmpty ?? false) ? 'Referer: ${i.referrer!.replaceAll(',', r'\,')}' : '',
      );
      await nativo.setProperty('network-timeout', '20');
      // Velocidade diferente de 1x sem mudar o tom da voz.
      await nativo.setProperty('audio-pitch-correction', 'yes');
      await nativo.setProperty('cache', 'yes');
      await nativo.setProperty('cache-secs', switch (cfg.buffer) {
        ModoBuffer.curto => '10',
        ModoBuffer.normal => '30',
        ModoBuffer.longo => '90',
      });
      if (cfg.idiomaAudio.isNotEmpty) await nativo.setProperty('alang', cfg.idiomaAudio);
      if (cfg.idiomaLegenda.isNotEmpty) await nativo.setProperty('slang', cfg.idiomaLegenda);
      // Reconexão do FFmpeg em quedas (ao vivo e VOD).
      const reconexao = 'reconnect=1,reconnect_streamed=1,reconnect_on_network_error=1,reconnect_delay_max=5';
      await nativo.setProperty('stream-lavf-o', reconexao);
      await nativo.setProperty('demuxer-lavf-o', reconexao);
      if (i.aoVivo) {
        await nativo.setProperty('demuxer-max-back-bytes', '${8 * 1024 * 1024}');
        await nativo.setProperty('demuxer-readahead-secs', '20');
      }
    } catch (_) {}
  }

  Future<void> _abrir(ItemReproducao i, {bool perguntarRetomar = false, bool alternativa = false}) async {
    _timerReconexao?.cancel();
    setState(() {
      _item = i;
      _erroFinal = null;
      _carregando = true;
      _usandoAlternativa = alternativa;
      if (!alternativa) {
        _tentativas = 0;
        _ultimasMpv.clear();
        _travouNoBuffer = false;
        _travamentos.zerar();
      }
      _agora = _proximo = null;
      if (!alternativa) {
        _fimMostrado = false;
        _assistindoCreditos = false;
        _modoPos = false;
        _sugestoes = const [];
        _concluidoMarcado = false;
        _puladaAuto = false;
        _aberturaUsada = null;
        _aindaAssistindo = false;
        _carregandoTitulo = true;
      }
    });
    // Velocidade vale só para o título; em séries, continua entre episódios da mesma sessão.
    final mesmaSerie =
        i.tipo == TipoReproducao.episodio &&
        i.extra['serieId'] != null &&
        i.extra['serieId']?.toString() == _serieAnterior;
    if (!alternativa && _velocidade != 1.0 && !mesmaSerie) {
      _velocidade = 1.0;
      _player.setRate(1.0);
    }
    if (!alternativa) {
      _serieAnterior = i.tipo == TipoReproducao.episodio ? i.extra['serieId']?.toString() : null;
      _timerDoInicio?.cancel();
      _timerPuloAuto?.cancel();
      _mostrarDoInicio = false;
      _aberturaPuladaAuto = null;
      // Áudio e legenda escolhidos antes nesta série.
      final sid = i.extra['serieId']?.toString();
      _faixasPendentes = (i.tipo == TipoReproducao.episodio && sid != null && _pv.lembrarFaixas)
          ? ref.read(preferenciasVodProvider(widget.pedido.listaId).notifier).faixas(sid)
          : null;
    }
    if (!i.aoVivo && !alternativa) await _carregarMarcacoes(i);
    _ultimoAvanco = DateTime.now();
    _erroEm = null;

    Duration? inicio;
    if (!i.aoVivo && perguntarRetomar) {
      final p = await _repo.progresso(widget.pedido.listaId, i.chaveProgresso);
      final durSalva = Duration(milliseconds: p?.duracaoMs ?? 0);
      final credSalvo = InicioCreditos.calcular(
        duracao: durSalva,
        serie: i.tipo == TipoReproducao.episodio,
        aprendido: _amostrasCreditos,
      );
      if (p != null &&
          !p.concluido &&
          mounted &&
          RegrasProgresso.perguntarRetomar(Duration(milliseconds: p.posicaoMs), durSalva, credSalvo)) {
        final pos = Duration(milliseconds: p.posicaoMs);
        if (_pv.retomarAuto) {
          // Como na Netflix: retoma direto e oferece "Começar do início" por 6 s.
          inicio = pos;
          _mostrarDoInicio = true;
          _timerDoInicio = Timer(const Duration(seconds: 6), () {
            if (mounted) setState(() => _mostrarDoInicio = false);
          });
        } else {
          final continuar = await _perguntarRetomar(pos);
          if (!mounted) return;
          if (continuar) inicio = pos;
        }
      }
    }

    await _aplicarPreferencias(i);
    final url = alternativa && i.urlAlternativa != null ? i.urlAlternativa! : i.url;
    if (url.isEmpty) {
      setState(() => _erroFinal = 'Endereço de reprodução inválido.');
      return;
    }
    _reabertoEm = inicio ?? Duration.zero;
    debugPrint('Player: abrindo ${i.tipo.name} ${mascararUrl(url)}${alternativa ? ' (formato alternativo)' : ''}');
    try {
      await _player.open(Media(url, httpHeaders: _cabecalhos(i), start: inicio));
    } catch (_) {
      _reconectar(motivo: 'falha ao abrir');
      return;
    }
    if (i.aoVivo) {
      _repo.registrarCanalRecente(widget.pedido.listaId, i.id);
      _carregarEpg();
      _mostrarNumero();
    }
    _mostrarControles();
  }

  Future<bool> _perguntarRetomar(Duration pos) async {
    final r = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Continuar assistindo?'),
        content: Text('Você parou em ${formatarDuracao(pos)}.'),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Começar do início')),
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Continuar de ${formatarDuracao(pos)}'),
          ),
        ],
      ),
    );
    return r ?? true;
  }

  /// Pulo de posição: o carregamento logo depois não conta como travamento.
  Future<void> _buscar(Duration posicao) {
    _travamentos.pulou(DateTime.now());
    return _player.seek(posicao);
  }

  void _verificarTravamento() {
    if (!mounted || _erroFinal != null || _aindaAssistindo) return;
    final agora = DateTime.now();
    final travadoBuffer = _bufferDesde != null && agora.difference(_bufferDesde!) > const Duration(seconds: 10);
    final erroSemAvanco =
        _erroEm != null &&
        agora.difference(_erroEm!) > const Duration(seconds: 4) &&
        agora.difference(_ultimoAvanco) > const Duration(seconds: 4);
    final pausadoPeloUsuario = !_tocando && !_carregando;
    if ((travadoBuffer || erroSemAvanco) && !pausadoPeloUsuario && _timerReconexao == null) {
      _reconectar(motivo: travadoBuffer ? 'buffer' : 'erro');
    }
  }

  /// Tenta de novo até 5 vezes (1 s, 2 s, 4 s…). Antes de desistir, tenta o
  /// outro formato no Xtream (.ts ↔ .m3u8).
  void _reconectar({required String motivo}) {
    if (!mounted || _timerReconexao != null) return;
    debugPrint('Player: reconectar ($motivo), tentativa ${_tentativas + 1}/$_maxTentativas');
    if (motivo == 'buffer') _travouNoBuffer = true;
    _erroEm = null;
    _bufferDesde = null;
    if (_tentativas >= _maxTentativas) {
      if (!_usandoAlternativa && _item.urlAlternativa != null) {
        _tentativas = 0;
        _mostrarAviso('Tentando outro formato…');
        _abrir(_item, alternativa: true);
        return;
      }
      _player.stop();
      debugPrint('Player: desistiu depois de $_maxTentativas tentativas ($motivo)');
      _registrarFalha();
      setState(
        () => _erroFinal = _item.aoVivo
            ? 'Não foi possível reproduzir. O canal pode estar fora do ar ou a sua internet instável.'
            // Fora do protótipo (não há texto para conteúdo indisponível): DECISOES.
            : 'Não foi possível abrir este título. Ele pode estar indisponível na sua lista ou a sua internet instável.',
      );
      _mostrarAviso(null);
      return;
    }
    final espera = Duration(seconds: 1 << _tentativas);
    _tentativas++;
    _mostrarAviso('Reconectando… ($_tentativas/$_maxTentativas)', fixo: true);
    final posicao = _item.aoVivo ? null : _posicao;
    _reabertoEm = posicao ?? Duration.zero;
    _timerReconexao = Timer(espera, () async {
      _timerReconexao = null;
      if (!mounted) return;
      final url = _usandoAlternativa && _item.urlAlternativa != null ? _item.urlAlternativa! : _item.url;
      try {
        await _player.open(Media(url, httpHeaders: _cabecalhos(_item), start: posicao));
        _ultimoAvanco = DateTime.now();
      } catch (_) {
        _reconectar(motivo: 'falha');
      }
    });
  }

  /// Registro de falhas (fora do protótipo): só quando desiste; em segundo plano.
  void _registrarFalha() {
    String? codec(Iterable<String?> codecs) {
      for (final c in codecs) {
        if (c != null && c.isNotEmpty) return c;
      }
      return null;
    }

    final url = _usandoAlternativa && _item.urlAlternativa != null ? _item.urlAlternativa! : _item.url;
    final parado = _travamentos.valores(DateTime.now());
    ref.read(falhasProvider).registrar(
          item: _item,
          url: url,
          cabecalhos: _cabecalhos(_item),
          tentativas: _maxTentativas,
          textoPlayer: _ultimasMpv.join(' | '),
          travou: _travouNoBuffer,
          travamentos: parado.vezes,
          tempoParadoMs: parado.paradoMs,
          codecVideo: codec(_faixas.video.map((f) => f.codec)),
          codecAudio: codec(_faixas.audio.map((f) => f.codec)),
        );
  }

  void _tentarNovamente() {
    _tentativas = 0;
    _abrir(_item);
  }

  // ---------------------------------------------------------------------------
  // EPG, progresso e próximo episódio
  // ---------------------------------------------------------------------------

  Future<void> _carregarEpg() async {
    final ap = await _repo.agoraProximo(widget.pedido.listaId, _item.epgChave);
    if (mounted) {
      setState(() {
        _agora = ap.agora;
        _proximo = ap.proximo;
      });
    }
  }

  Future<void> _salvarProgresso() async {
    if (_item.aoVivo || _duracao.inSeconds < 60 || _posicao.inSeconds < 5) return;
    await _repo.salvarProgresso(
      listaId: widget.pedido.listaId,
      chave: _item.chaveProgresso,
      tipo: _item.tipoProgresso,
      titulo: _item.subtitulo == null ? _item.titulo : '${_item.titulo} • ${_item.subtitulo}',
      capa: _item.capa,
      posicao: _posicao,
      duracao: _duracao,
      extra: _item.extra,
      concluido: RegrasProgresso.concluido(_posicao, _duracao, _inicioCreditos),
    );
  }

  // ---------------------------------------------------------------------------
  // Filmes e séries: créditos, próximo episódio, abertura aprendida
  // ---------------------------------------------------------------------------

  bool get _ehSerie => _item.tipo == TipoReproducao.episodio;

  String _chaveMarcacao(ItemReproducao i) =>
      i.tipo == TipoReproducao.episodio ? 'serie:${i.extra['serieId'] ?? i.titulo}' : 'filmes';

  Duration? get _inicioCreditos =>
      _item.aoVivo ? null : InicioCreditos.calcular(duracao: _duracao, serie: _ehSerie, aprendido: _amostrasCreditos);

  static int _int(Object? v) => v is int ? v : int.tryParse('$v') ?? 0;

  /// Índice do próximo episódio na fila (mesma temporada; senão a próxima).
  int? get _proximoIndice {
    if (!_ehSerie) return null;
    final fila = widget.pedido.fila;
    return indiceProximoEpisodio([
      for (final f in fila) (temporada: _int(f.extra['temporada']), numero: _int(f.extra['numero'])),
    ], _indice);
  }

  String _tituloEpisodio(ItemReproducao i) => i.subtitulo ?? i.titulo;

  Future<void> _carregarMarcacoes(ItemReproducao i) async {
    final lista = widget.pedido.listaId;
    final chave = _chaveMarcacao(i);
    try {
      final cr = await _repo.amostras(lista, chave, 'creditos');
      _amostrasCreditos = [
        for (final v in cr)
          if (v is num) v.toInt(),
      ];
      if (i.tipo == TipoReproducao.episodio) {
        _amostrasAbertura = [for (final v in await _repo.amostras(lista, chave, 'abertura')) ?Trecho.fromJson(v)];
        _amostrasResumo = [for (final v in await _repo.amostras(lista, chave, 'resumo')) ?Trecho.fromJson(v)];
      } else {
        _amostrasAbertura = [];
        _amostrasResumo = [];
      }
    } catch (_) {}
    _abertura = AprendizadoAbertura.media(_amostrasAbertura);
    // O resumo só vale do episódio 2 em diante.
    _resumo = _int(i.extra['numero']) >= 2 ? AprendizadoAbertura.media(_amostrasResumo) : null;
  }

  Future<void> _salvarAmostra(String tipo, Trecho t) async {
    if (tipo == 'abertura') {
      _amostrasAbertura = AprendizadoAbertura.adicionar(_amostrasAbertura, t);
      _abertura = AprendizadoAbertura.media(_amostrasAbertura);
    } else {
      _amostrasResumo = AprendizadoAbertura.adicionar(_amostrasResumo, t);
      _resumo = AprendizadoAbertura.media(_amostrasResumo);
    }
    final l = tipo == 'abertura' ? _amostrasAbertura : _amostrasResumo;
    await _repo.salvarAmostras(widget.pedido.listaId, _chaveMarcacao(_item), tipo, [for (final x in l) x.toJson()]);
  }

  Future<void> _salvarAmostraCreditos(int segundosAntes) async {
    final l = [..._amostrasCreditos, segundosAntes];
    _amostrasCreditos = l.length > 3 ? l.sublist(l.length - 3) : l;
    await _repo.salvarAmostras(widget.pedido.listaId, _chaveMarcacao(_item), 'creditos', _amostrasCreditos);
  }

  /// Qualquer interação do usuário (zera o "Ainda está assistindo?").
  void _interagiu() => _contador.interacao();

  /// Seek feito pelo usuário: alimenta o aprendizado da abertura.
  void _registrarSalto(Duration antes, Duration depois) {
    _interagiu();
    if (!_ehSerie) return;
    final a = antes.inMilliseconds / 1000;
    final d = depois.inMilliseconds / 1000;
    final usada = _aberturaUsada;
    if (usada != null &&
        _aberturaUsadaEm != null &&
        DateTime.now().difference(_aberturaUsadaEm!) < const Duration(seconds: 20) &&
        d < a) {
      final ajuste = AprendizadoAbertura.ajusteAposVoltar(usada, d);
      if (ajuste != null) _salvarAmostra('abertura', ajuste);
      _aberturaUsada = null;
      return;
    }
    if (d > a) _acum.registrar(a, d, DateTime.now());
  }

  void _aprenderSalto(Trecho t) {
    if (!_ehSerie) return;
    final numero = _int(_item.extra['numero']);
    final ab = _abertura;
    final ehResumo =
        numero >= 2 && t.inicio < AprendizadoAbertura.limiteInicioResumo && ab != null && t.fim <= ab.inicio + 5;
    if (ehResumo) {
      final r = AprendizadoAbertura.avaliarSalto(t.inicio, t.fim, resumo: true);
      if (r != null) _salvarAmostra('resumo', r);
      return;
    }
    final r = AprendizadoAbertura.avaliarSalto(t.inicio, t.fim);
    if (r != null) _salvarAmostra('abertura', r);
  }

  /// Trecho com botão "Pular" visível agora (resumo tem prioridade).
  (String, Trecho)? get _segmentoPular {
    if (_item.aoVivo || _fimMostrado || _modoPos || !_ehSerie) return null;
    final s = _posicao.inMilliseconds / 1000;
    if (AprendizadoAbertura.mostrarBotao(s, _resumo)) return ('Pular resumo', _resumo!);
    if (AprendizadoAbertura.mostrarBotao(s, _abertura)) return ('Pular abertura', _abertura!);
    return null;
  }

  void _pular((String, Trecho) seg) {
    _interagiu();
    final alvo = Duration(milliseconds: (seg.$2.fim * 1000).round());
    _buscar(alvo);
    if (seg.$1 == 'Pular abertura') {
      _aberturaUsada = seg.$2;
      _aberturaUsadaEm = DateTime.now();
    }
    _foco.requestFocus();
  }

  /// Verificado a cada atualização de posição (filmes e séries).
  void _marcos(Duration v) {
    final salto = _acum.fechar(DateTime.now());
    if (salto != null) _aprenderSalto(salto);

    final ab = _abertura;
    final s = v.inMilliseconds / 1000;
    if (_ehSerie &&
        !_puladaAuto &&
        ab != null &&
        _pv.puloAutomatico(_item.extra['serieId']?.toString()) &&
        s >= ab.inicio &&
        s < ab.fim - 2) {
      _puladaAuto = true;
      _buscar(Duration(milliseconds: (ab.fim * 1000).round()));
      setState(() => _aberturaPuladaAuto = ab);
      _timerPuloAuto?.cancel();
      _timerPuloAuto = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _aberturaPuladaAuto = null);
      });
    }

    final cred = _inicioCreditos;
    if (cred == null) return;
    if (v >= cred) {
      if (!_concluidoMarcado) {
        _concluidoMarcado = true;
        _marcarConcluido();
      }
      if (!_fimMostrado && !_assistindoCreditos) _mostrarFim();
    } else if (_fimMostrado || _assistindoCreditos || _concluidoMarcado) {
      // Voltou a barra para antes dos créditos: o cartão some.
      if (v < cred - const Duration(seconds: 2)) {
        setState(() {
          _fimMostrado = false;
          _assistindoCreditos = false;
          _modoPos = false;
          _concluidoMarcado = false;
        });
      }
    }
  }

  Future<void> _marcarConcluido() async {
    await _salvarProgresso();
    final n = _proximoIndice;
    if (n == null) return;
    final prox = widget.pedido.fila[n];
    await _repo.apontarProximoEpisodio(
      listaId: widget.pedido.listaId,
      chave: prox.chaveProgresso,
      titulo: prox.subtitulo == null ? prox.titulo : '${prox.titulo} • ${prox.subtitulo}',
      capa: prox.capa,
      extra: prox.extra,
    );
  }

  /// "Começar do início" (depois da retomada automática).
  void _comecarDoInicio() {
    _interagiu();
    _timerDoInicio?.cancel();
    setState(() => _mostrarDoInicio = false);
    _buscar(Duration.zero);
  }

  /// "Voltar" depois do pulo automático: desfaz e desliga o pulo só para esta série.
  void _desfazerPuloAuto() {
    final ab = _aberturaPuladaAuto;
    _interagiu();
    _timerPuloAuto?.cancel();
    setState(() => _aberturaPuladaAuto = null);
    if (ab != null) _buscar(Duration(milliseconds: (ab.inicio * 1000).round()));
    final sid = _item.extra['serieId']?.toString();
    if (sid != null) {
      ref.read(preferenciasVodProvider(widget.pedido.listaId).notifier).desligarPuloAutomatico(sid);
      _pv = ref.read(preferenciasVodProvider(widget.pedido.listaId));
    }
    _mostrarAviso('Pulo automático desligado para esta série');
  }

  static String? _idFaixa(String id, String? idioma, String? titulo) {
    if (id == 'no') return 'no';
    if (id == 'auto') return null;
    final l = (idioma ?? '').trim();
    if (l.isNotEmpty) return 'lang:$l';
    final t = (titulo ?? '').trim();
    if (t.isNotEmpty) return 'title:$t';
    return 'id:$id';
  }

  void _lembrarFaixa({AudioTrack? audio, SubtitleTrack? legenda}) {
    final sid = _item.extra['serieId']?.toString();
    if (!_ehSerie || sid == null || !_pv.lembrarFaixas) return;
    final ctrl = ref.read(preferenciasVodProvider(widget.pedido.listaId).notifier);
    final atual = ctrl.faixas(sid) ?? const FaixasSerie();
    ctrl.salvarFaixas(
      sid,
      FaixasSerie(
        audio: audio == null ? atual.audio : _idFaixa(audio.id, audio.language, audio.title),
        legenda: legenda == null ? atual.legenda : _idFaixa(legenda.id, legenda.language, legenda.title),
      ),
    );
  }

  /// Aplica nos próximos episódios o áudio/legenda escolhidos antes na série.
  void _aplicarFaixasPendentes(Tracks t) {
    final f = _faixasPendentes;
    if (f == null || (t.audio.length <= 2 && t.subtitle.length <= 2)) return;
    _faixasPendentes = null;
    bool bate(String? alvo, String id, String? idioma, String? titulo) =>
        alvo != null && alvo == _idFaixa(id, idioma, titulo);
    if (f.audio != null) {
      for (final a in t.audio) {
        if (bate(f.audio, a.id, a.language, a.title)) {
          _player.setAudioTrack(a);
          break;
        }
      }
    }
    if (f.legenda == 'no') {
      _player.setSubtitleTrack(SubtitleTrack.no());
    } else if (f.legenda != null) {
      for (final l in t.subtitle) {
        if (bate(f.legenda, l.id, l.language, l.title)) {
          _player.setSubtitleTrack(l);
          break;
        }
      }
    }
  }

  void _mostrarFim() {
    if (_proximoIndice != null) {
      setState(() => _fimMostrado = true);
    } else {
      _entrarModoPos();
    }
  }

  void _assistirCreditos() {
    _interagiu();
    setState(() {
      _assistindoCreditos = true;
      _modoPos = false;
    });
    _foco.requestFocus();
    _mostrarAviso('Assistindo os créditos');
  }

  /// Próximo episódio: automático (fim da contagem / fim do vídeo) ou pedido.
  void _iniciarProximo({required bool auto}) {
    final n = _proximoIndice;
    if (n == null) {
      _entrarModoPos();
      return;
    }
    if (!auto) {
      _interagiu();
    } else if (_pv.perguntarAssistindo && _contador.aoIniciarAutomatico(isTv: _isTv)) {
      _perguntarAindaAssistindo(n);
      return;
    }
    _irPara(n);
  }

  /// Botão "Próximo ep." antes dos créditos: ensina quando os créditos começam.
  void _proximoManual() {
    final cred = _inicioCreditos;
    if (cred != null && _posicao < cred) {
      final a = InicioCreditos.amostraAntecipacao(_posicao, _duracao);
      if (a != null) _salvarAmostraCreditos(a);
    }
    _iniciarProximo(auto: false);
  }

  void _perguntarAindaAssistindo(int indice) {
    _player.pause();
    _salvarProgresso();
    _timerControles?.cancel();
    setState(() {
      _aindaAssistindo = true;
      _pendenteAuto = indice;
      _controles = false;
      _fimMostrado = false;
    });
    _timerAindaAssistindo?.cancel();
    _timerAindaAssistindo = Timer(const Duration(minutes: 5), () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  void _continuarAssistindo() {
    _timerAindaAssistindo?.cancel();
    _interagiu();
    final n = _pendenteAuto;
    setState(() {
      _aindaAssistindo = false;
      _pendenteAuto = null;
    });
    if (n != null) _irPara(n);
  }

  /// Fim de filme ou da série: créditos em janela pequena + 3 sugestões.
  Future<void> _entrarModoPos() async {
    if (_modoPos) return;
    _timerControles?.cancel();
    setState(() {
      _modoPos = true;
      _fimMostrado = true;
      _controles = false;
    });
    final lista = widget.pedido.listaId;
    final cat = _item.extra['categoriaId']?.toString();
    final r = <SugestaoVod>[];
    try {
      if (_ehSerie) {
        final atual = _item.extra['serieId']?.toString();
        for (final s in await _repo.series(lista, categoriaId: cat, limite: 30)) {
          if (s.extId == atual) continue;
          r.add(SugestaoVod(id: s.extId, titulo: s.nome, capa: s.capa, info: s.ano?.toString(), serie: true));
          if (r.length == 3) break;
        }
      } else {
        final cands = (await _repo.filmes(
          lista,
          categoriaId: cat,
          limite: 40,
        )).where((f) => f.extId != _item.id).toList();
        final prog = await _repo.progressosPorChaves(lista, [for (final f in cands) 'filme:${f.extId}']);
        for (final f in cands) {
          if (prog['filme:${f.extId}']?.concluido ?? false) continue;
          r.add(SugestaoVod(id: f.extId, titulo: f.nome, capa: f.capa, info: f.ano?.toString()));
          if (r.length == 3) break;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _sugestoes = r);
  }

  void _abrirSugestao(SugestaoVod s) {
    final router = GoRouter.of(context);
    _sair();
    router.push('${s.serie ? Rotas.serie : Rotas.filme}/${Uri.encodeComponent(s.id)}');
  }

  /// Sai do player. Num filme, sair pouco antes do fim ensina onde começam os créditos.
  void _sair() {
    if (!_item.aoVivo && !_ehSerie && !_fimMostrado) {
      final a = InicioCreditos.amostraAntecipacao(_posicao, _duracao);
      if (a != null) _salvarAmostraCreditos(a);
    }
    Navigator.of(context).pop();
  }

  void _aoTerminarVod() {
    _salvarProgresso();
    if (_sonoFimEpisodio) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    if (_proximoIndice != null) {
      _iniciarProximo(auto: true);
      return;
    }
    if (!_modoPos && !_assistindoCreditos) {
      _entrarModoPos();
      return;
    }
    if (_assistindoCreditos && mounted) Navigator.of(context).maybePop();
  }

  Future<void> _abrirEpisodios() async {
    _interagiu();
    _timerControles?.cancel();
    final fila = widget.pedido.fila;
    final prog = await _repo.progressosPorChaves(widget.pedido.listaId, [for (final f in fila) f.chaveProgresso]);
    final eps = [
      for (final f in fila)
        EpisodioPainel(
          temporada: _int(f.extra['temporada']),
          numero: _int(f.extra['numero']),
          titulo: f.extra['episodioTitulo']?.toString() ?? _tituloEpisodio(f),
          sinopse: f.extra['sinopse']?.toString(),
          duracao: _int(f.extra['duracaoSeg']) > 0 ? Duration(seconds: _int(f.extra['duracaoSeg'])) : null,
          progresso: () {
            final p = prog[f.chaveProgresso];
            if (p == null || p.duracaoMs <= 0) return 0.0;
            return p.posicaoMs / p.duracaoMs;
          }(),
          concluido: prog[f.chaveProgresso]?.concluido ?? false,
        ),
    ];
    if (!mounted) return;
    final painel = PainelEpisodios(
      titulo: _item.titulo,
      episodios: eps,
      atual: _indice,
      onEscolher: (i) {
        Navigator.of(context).pop();
        _interagiu();
        if (i != _indice) _irPara(i);
      },
    );
    await mostrarGaveta<void>(context, tv: _isTv, desfoque: !_reduzir, builder: (_) => painel);
    if (mounted) _mostrarControles();
  }

  void _irPara(int i) {
    final fila = widget.pedido.fila;
    if (fila.isEmpty) return;
    _salvarProgresso();
    final n = (i % fila.length + fila.length) % fila.length;
    _indice = n;
    _abrir(fila[n], perguntarRetomar: !fila[n].aoVivo);
  }

  // ---------------------------------------------------------------------------
  // Interface: controles, avisos e número do canal
  // ---------------------------------------------------------------------------

  /// "Reduzir animações": tira só o desfoque das gavetas (tempos iguais).
  bool get _reduzir => ref.read(settingsProvider).reduzirAnimacoes;

  bool get _cartaoVisivel =>
      _fimMostrado && !_modoPos && !_assistindoCreditos && !_aindaAssistindo && _proximoIndice != null;

  void _mostrarControles() {
    if (_bloqueado || _modoPos || _aindaAssistindo) return;
    _timerControles?.cancel();
    if (!_controles) setState(() => _controles = true);
    // Somem após 4 s sem interação (`setTimeout(…,4000)`), nunca com gaveta aberta.
    _timerControles = Timer(VnAnim.osdOcioso, () {
      if (mounted && !_painelCanais) {
        setState(() => _controles = false);
        // O cartão de próximo episódio e o "Pular abertura" ficam com o foco.
        if (!_cartaoVisivel && _segmentoPular == null) _foco.requestFocus();
      }
    });
    if (_isTv && !_focoPlay.hasFocus && !_painelCanais && !_cartaoVisivel) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controles) _focoPlay.requestFocus();
      });
    }
  }

  void _esconderControles() {
    _timerControles?.cancel();
    setState(() {
      _controles = false;
      _painelCanais = false;
    });
    _foco.requestFocus();
  }

  void _mostrarAviso(String? texto, {bool fixo = false}) {
    _timerAviso?.cancel();
    if (!mounted) return;
    setState(() => _aviso = texto);
    if (texto != null && !fixo) {
      _timerAviso = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _aviso = null);
      });
    }
  }

  void _mostrarNumero() {
    _timerNumeroCanal?.cancel();
    setState(() => _mostrarNumeroCanal = true);
    _timerNumeroCanal = Timer(VnAnim.zapNaTela, () {
      if (mounted) setState(() => _mostrarNumeroCanal = false);
    });
  }

  void _digitar(int d) {
    _timerNumero?.cancel();
    final novo = '$_numeroDigitado$d';
    setState(() => _numeroDigitado = novo.length > 5 ? novo.substring(novo.length - 5) : novo);
    _timerNumero = Timer(const Duration(milliseconds: 1600), () async {
      final n = int.tryParse(_numeroDigitado);
      setState(() => _numeroDigitado = '');
      if (n == null) return;
      final fila = widget.pedido.fila;
      final i = fila.indexWhere((c) => c.numero == n);
      if (i >= 0) {
        _irPara(i);
        return;
      }
      final item = await widget.pedido.porNumero?.call(n);
      if (item != null && mounted) {
        _abrir(item);
      } else {
        _mostrarAviso('Canal $n não encontrado');
      }
    });
  }

  void _seek(int segundos, {bool balao = false}) {
    if (_item.aoVivo || _duracao == Duration.zero) return;
    final agora = DateTime.now();
    final base =
        (_alvoSeek != null &&
            _alvoSeekEm != null &&
            agora.difference(_alvoSeekEm!) < const Duration(milliseconds: 1200))
        ? _alvoSeek!
        : _posicao;
    var alvo = base + Duration(seconds: segundos);
    if (alvo < Duration.zero) alvo = Duration.zero;
    if (alvo > _duracao) alvo = _duracao - const Duration(seconds: 1);
    _registrarSalto(base, alvo);
    _alvoSeek = alvo;
    _alvoSeekEm = agora;
    _buscar(alvo);
    if (_rippleEsquerda != null) return;
    final sinal = segundos > 0 ? '+$segundos s' : '$segundos s';
    _mostrarAviso(balao ? '${formatarDuracao(alvo)}   ($sinal)' : sinal);
  }

  KeyEventResult _tecla(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (e is KeyDownEvent) _interagiu();
    // Um botão em foco (Pular abertura, Próximo episódio...) recebe o OK.
    if (TvKeys.isOk(k) && FocusManager.instance.primaryFocus != _foco) return KeyEventResult.ignored;

    final digito = TvKeys.digito(k);
    if (digito != null && _item.aoVivo && e is KeyDownEvent) {
      _digitar(digito);
      return KeyEventResult.handled;
    }
    if (TvKeys.isPlayPause(k) && e is KeyDownEvent) {
      _player.playOrPause();
      _mostrarControles();
      return KeyEventResult.handled;
    }
    if (TvKeys.isMenu(k) && e is KeyDownEvent) {
      _abrirOpcoes();
      return KeyEventResult.handled;
    }
    if (_item.aoVivo && TvKeys.isCanalMais(k)) {
      _irPara(_indice + 1);
      return KeyEventResult.handled;
    }
    if (_item.aoVivo && TvKeys.isCanalMenos(k)) {
      _irPara(_indice - 1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaFastForward) {
      _seek(30);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaRewind) {
      _seek(-30);
      return KeyEventResult.handled;
    }

    // Com controles visíveis, as setas navegam entre os botões.
    if (_controles || _painelCanais) {
      _mostrarControles();
      return KeyEventResult.ignored;
    }

    if (TvKeys.isOk(k)) {
      _mostrarControles();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowRight) {
      final direita = k == LogicalKeyboardKey.arrowRight;
      if (_item.aoVivo) {
        if (!direita) _abrirPainelCanais();
        return KeyEventResult.handled;
      }
      // Segurar acelera: 10 s → 30 s → 60 s por passo.
      _repeticoesSeta = e is KeyDownEvent ? 0 : _repeticoesSeta + 1;
      final passo = _repeticoesSeta < 4 ? 10 : (_repeticoesSeta < 10 ? 30 : 60);
      _seek(direita ? passo : -passo, balao: true);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp) {
      _item.aoVivo ? _irPara(_indice - 1) : _mostrarControles();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowDown) {
      _item.aoVivo ? _irPara(_indice + 1) : _mostrarControles();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _voltar() {
    if (_bloqueado) return;
    if (_aindaAssistindo) {
      Navigator.of(context).pop();
      return;
    }
    // Voltar cancela o cartão de próximo episódio (continua nos créditos).
    if (_fimMostrado && !_modoPos && !_assistindoCreditos && _proximoIndice != null) {
      _assistirCreditos();
      return;
    }
    if (_painelCanais || _controles) {
      _esconderControles();
      return;
    }
    _sair();
  }

  void _abrirPainelCanais() {
    if (widget.pedido.fila.length < 2) return;
    _timerControles?.cancel();
    setState(() {
      _painelCanais = true;
      _controles = false;
    });
  }

  // ---------------------------------------------------------------------------
  // Opções: áudio, legenda, proporção, qualidade
  // ---------------------------------------------------------------------------

  Future<void> _abrirOpcoes() async {
    _interagiu();
    _timerControles?.cancel();
    await mostrarGaveta<void>(
      context,
      tv: _isTv,
      desfoque: !_reduzir,
      builder: (ctx) => _PainelOpcoes(
        faixas: _faixas,
        atual: _faixaAtual,
        proporcao: _proporcao,
        onAudio: (a) {
          _lembrarFaixa(audio: a);
          return _player.setAudioTrack(a);
        },
        onLegenda: (l) {
          _lembrarFaixa(legenda: l);
          return _player.setSubtitleTrack(l);
        },
        onVideo: _player.setVideoTrack,
        onProporcao: (p) => setState(() => _proporcao = p),
        escalaLegenda: _escalaLegenda,
        onEscalaLegenda: (v) => setState(() => _escalaLegenda = v),
      ),
    );
    if (mounted) _mostrarControles();
  }

  // ---------------------------------------------------------------------------
  // Gestos no celular
  // ---------------------------------------------------------------------------

  void _toqueDuplo(TapDownDetails d, double largura) {
    if (_item.aoVivo || _bloqueado) return;
    final esquerda = d.localPosition.dx < largura / 2;
    final emSequencia = _rippleEsquerda == esquerda && (_timerRipple?.isActive ?? false);
    setState(() {
      _rippleEsquerda = esquerda;
      _rippleSeg = emSequencia ? _rippleSeg + 10 : 10;
    });
    _seek(esquerda ? -10 : 10);
    _timerRipple?.cancel();
    _timerRipple = Timer(VnAnim.rippleNaTela, () {
      if (mounted) setState(() => _rippleEsquerda = null);
    });
  }

  void _arrastoVertical(DragUpdateDetails d, double largura, double altura) {
    final delta = -d.delta.dy / (altura * 0.8);
    if (d.localPosition.dx > largura / 2) {
      _volume = (_volume + delta).clamp(0.0, 1.0);
      VolumeController.instance.setVolume(_volume);
      setState(() => _gestoTexto = 'Volume ${(_volume * 100).round()}%');
    } else {
      _brilho = (_brilho + delta).clamp(0.0, 1.0);
      ScreenBrightness.instance.setApplicationScreenBrightness(_brilho);
      setState(() => _gestoTexto = 'Brilho ${(_brilho * 100).round()}%');
    }
  }

  @override
  void dispose() {
    _salvarProgresso();
    _presenca.parou();
    ReproducaoAberta.fechou();
    for (final s in _subs) {
      s.cancel();
    }
    for (final t in [
      _timerControles,
      _timerAviso,
      _timerNumero,
      _timerNumeroCanal,
      _timerReconexao,
      _vigia,
      _timerProgresso,
      _timerSono,
      _timerAindaAssistindo,
      _timerRipple,
      _timerDoInicio,
      _timerPuloAuto,
    ]) {
      t?.cancel();
    }
    _player.dispose();
    _foco.dispose();
    _focoPlay.dispose();
    WakelockPlus.disable();
    _restaurarTela();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Construção da tela
  // ---------------------------------------------------------------------------

  Widget _videoComProporcao() {
    final fit = switch (_proporcao) {
      Proporcao.preencher => BoxFit.cover,
      Proporcao.esticar || Proporcao.p16x9 || Proporcao.p4x3 => BoxFit.fill,
      Proporcao.ajustar => BoxFit.contain,
    };
    final v = Video(
      controller: _video,
      controls: NoVideoControls,
      fit: fit,
      wakelock: true,
      fill: Colors.black,
      subtitleViewConfiguration: SubtitleViewConfiguration(
        style: AppText.sora(
          (_isTv ? 30 : 22) * _escalaLegenda,
          peso: 600,
          cor: Colors.white,
        ).copyWith(backgroundColor: const Color(0x99000000)),
      ),
    );
    final ratio = switch (_proporcao) {
      Proporcao.p16x9 => 16 / 9,
      Proporcao.p4x3 => 4 / 3,
      _ => null,
    };
    final video = ratio == null
        ? v
        : Center(
            child: AspectRatio(aspectRatio: ratio, child: v),
          );
    // Antes do primeiro quadro, a capa como no `.fakevid` (Ken Burns + brilho).
    if (!_carregandoTitulo || (_item.capa ?? '').isEmpty) return video;
    return Stack(
      fit: StackFit.expand,
      children: [
        video,
        VnVideoFalso(
          child: ImagemRede(url: _item.capa, nome: _item.titulo, larguraCache: 1280),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _restaurarTela();
        } else {
          _voltar();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Focus(
          focusNode: _foco,
          autofocus: true,
          onKeyEvent: _tecla,
          child: LayoutBuilder(
            builder: (context, c) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _bloqueado || _modoPos || _aindaAssistindo
                  ? null
                  : () {
                      _interagiu();
                      _controles ? _esconderControles() : _mostrarControles();
                    },
              onDoubleTapDown: _isTv || _bloqueado ? null : (d) => _toqueDuplo(d, c.maxWidth),
              onDoubleTap: _isTv || _bloqueado ? null : () {},
              onVerticalDragUpdate: _isTv || _bloqueado ? null : (d) => _arrastoVertical(d, c.maxWidth, c.maxHeight),
              onVerticalDragEnd: _isTv || _bloqueado
                  ? null
                  : (_) => Future.delayed(const Duration(milliseconds: 700), () {
                      if (mounted) setState(() => _gestoTexto = null);
                    }),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_modoPos)
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(-0.6, -0.4),
                          radius: 1.1,
                          colors: [Color(0x2E8B5CF6), Color(0xEB05040A)],
                        ),
                      ),
                    ),
                  _videoNaJanela(c),
                  if (_erroFinal == null && _carregandoTitulo && !_modoPos)
                    CarregandoTitulo(titulo: _item.aoVivo ? _item.titulo : _tituloEpisodioCarregando())
                  else if (_carregando && _erroFinal == null && !_modoPos)
                    const CarregandoTitulo(),
                  if (_rippleEsquerda != null) RippleSalto(esquerda: _rippleEsquerda!, segundos: _rippleSeg),
                  if (_aviso != null || _gestoTexto != null) Center(child: _Balao(texto: _gestoTexto ?? _aviso!)),
                  if (_numeroDigitado.isNotEmpty)
                    Positioned(
                      top: 32,
                      right: 40,
                      child: _NumeroCanal(texto: _numeroDigitado, cor: destaque),
                    ),
                  // `.zap`: entra/sai em .3s e fica 2,2 s.
                  if (_item.aoVivo)
                    Positioned(
                      top: _isTv ? 96 : 60,
                      right: _isTv ? 34 : 16,
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          opacity: _mostrarNumeroCanal && _numeroDigitado.isEmpty && !_controles ? 1 : 0,
                          duration: VnAnim.zap,
                          curve: Curves.ease,
                          child: _CaixaZap(numero: _item.numero, nome: _item.titulo, logo: _item.capa, cor: destaque),
                        ),
                      ),
                    ),
                  AnimatedOpacity(
                    opacity: _controles && !_bloqueado && !_modoPos ? 1 : 0,
                    duration: VnAnim.osd, // `.osd{transition:opacity .35s}`
                    curve: Curves.ease,
                    child: IgnorePointer(
                      ignoring: !_controles || _bloqueado || _modoPos,
                      child: ExcludeFocus(
                        excluding: !_controles || _bloqueado || _modoPos,
                        child: _controlesWidget(destaque),
                      ),
                    ),
                  ),
                  if (_painelCanais) _painelCanaisWidget(destaque),
                  ..._camadasVod(c),
                  if (_erroFinal != null)
                    Container(
                      color: Colors.black87,
                      child: EstadoMensagem.erro(_erroFinal!, onTentarNovamente: _tentarNovamente),
                    ),
                  if (_bloqueado)
                    CamadaBloqueio(
                      onDesbloquear: () {
                        setState(() => _bloqueado = false);
                        _mostrarControles();
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _tituloEpisodioCarregando() => _ehSerie ? '${_item.titulo} · ${_tituloEpisodio(_item)}' : _item.titulo;

  /// Vídeo em tela cheia ou, no fim do filme/série, numa janela pequena.
  Widget _videoNaJanela(BoxConstraints c) {
    final janela = _modoPos;
    final larg = c.maxWidth * 0.36;
    return AnimatedPositioned(
      duration: VnAnim.posEncolher, // `transition:all .6s cubic-bezier(.2,.8,.2,1)`
      curve: VnAnim.curvaMarca,
      left: janela ? (_isTv ? 34 : 16) : 0,
      top: janela ? (_isTv ? 46 : 24) : 0,
      width: janela ? larg : c.maxWidth,
      height: janela ? larg * 9 / 16 : c.maxHeight,
      child: GestureDetector(
        onTap: janela ? _assistirCreditos : null,
        child: AnimatedContainer(
          duration: VnAnim.posEncolher,
          curve: VnAnim.curvaMarca,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(janela ? 14 : 0),
            boxShadow: janela
                ? const [BoxShadow(color: Color(0x99000000), blurRadius: 60, offset: Offset(0, 20))]
                : null,
          ),
          child: _videoComProporcao(),
        ),
      ),
    );
  }

  /// Pular abertura, cartão de próximo episódio, pós-vídeo e "Ainda está assistindo?".
  List<Widget> _camadasVod(BoxConstraints c) {
    if (_item.aoVivo) return const [];
    final w = <Widget>[];
    final seg = _segmentoPular;
    if (seg != null && !_bloqueado && !_aindaAssistindo && _aberturaPuladaAuto == null) {
      w.add(
        Positioned(
          right: _isTv ? 34 : 16,
          bottom: _controles ? (_isTv ? 150 : 120) : (_isTv ? 60 : 40),
          child: BotaoPularAbertura(
            key: ValueKey('pular-${seg.$1}-$_indice'),
            rotulo: seg.$1,
            focar: _isTv && !_painelCanais,
            onTap: () => _pular(seg),
          ),
        ),
      );
    }
    if (_mostrarDoInicio && !_bloqueado && !_aindaAssistindo) {
      w.add(
        Positioned(
          left: _isTv ? 34 : 16,
          bottom: _controles ? (_isTv ? 150 : 120) : (_isTv ? 60 : 40),
          child: BotaoDiscreto(
            key: const ValueKey('do-inicio'),
            icone: Icons.replay_rounded,
            rotulo: 'Começar do início',
            onTap: _comecarDoInicio,
          ),
        ),
      );
    }
    final pulada = _aberturaPuladaAuto;
    if (pulada != null && !_bloqueado && !_aindaAssistindo) {
      w.add(
        Positioned(
          right: _isTv ? 34 : 16,
          bottom: _controles ? (_isTv ? 150 : 120) : (_isTv ? 60 : 40),
          child: AvisoPuloAutomatico(key: const ValueKey('pulo-auto'), onVoltar: _desfazerPuloAuto, focar: _isTv),
        ),
      );
    }
    final n = _proximoIndice;
    if (_fimMostrado && !_modoPos && !_assistindoCreditos && !_aindaAssistindo && n != null && !_bloqueado) {
      final prox = widget.pedido.fila[n];
      w.add(
        Positioned(
          right: _isTv ? 34 : 12,
          left: _isTv ? null : 12,
          bottom: _isTv ? 120 : 24,
          child: Align(
            alignment: Alignment.bottomRight,
            child: CartaoProximoEpisodio(
              key: ValueKey('prox-$_indice'),
              compacto: !_isTv,
              titulo: _tituloEpisodio(prox),
              sinopse: prox.extra['sinopse']?.toString(),
              capa: prox.capa,
              contagem: _pv.autoProximo ? _pv.contagem : null,
              onProximo: (auto) => _iniciarProximo(auto: auto),
              onAssistirCreditos: _assistirCreditos,
            ),
          ),
        ),
      );
    }
    if (_modoPos) {
      final esquerda = (_isTv ? 34.0 : 16.0) + c.maxWidth * 0.36 + (_isTv ? 36 : 20);
      w.add(
        Positioned(
          left: esquerda,
          right: _isTv ? 34 : 16,
          top: _isTv ? 46 : 20,
          bottom: 12,
          child: SingleChildScrollView(
            child: PainelPosVideo(
              chamada: _ehSerie ? 'Você terminou ${_item.titulo}' : 'A seguir',
              sugestoes: _sugestoes,
              onSugestao: _abrirSugestao,
              onAssistirCreditos: _assistirCreditos,
              onVoltar: _sair,
            ),
          ),
        ),
      );
    }
    if (_aindaAssistindo) {
      w.add(
        Positioned.fill(
          child: CamadaAindaAssistindo(
            serie: _item.titulo,
            episodios: _contador.automaticos,
            onContinuar: _continuarAssistindo,
            onVoltar: () => Navigator.of(context).pop(),
          ),
        ),
      );
    }
    return w;
  }

  /// Controles no padrão do protótipo (Catálogo Virtual): topo com voltar
  /// redondo + título, botões redondos no centro, barra de progresso fina e
  /// botões em pílula embaixo.
  Widget _controlesWidget(Color destaque) {
    final vod = !_item.aoVivo;
    final rotulos = _isTv; // no celular as pílulas mostram só o ícone
    final qualidade = _rotuloQualidade();
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xBF000000), Color(0x00000000), Color(0x00000000), Color(0xD9000000)],
          stops: [0, 0.28, 0.58, 1],
        ),
      ),
      child: SafeArea(
        child: Stack(
          children: [
            // Topo ------------------------------------------------------------
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: EdgeInsets.fromLTRB(_isTv ? 34 : 16, _isTv ? 26 : 10, _isTv ? 34 : 16, 0),
                child: Row(
                  children: [
                    _BotaoRedondo(
                      icone: Icons.arrow_back_rounded,
                      dica: 'Voltar',
                      tamanho: 42,
                      tamanhoIcone: 20,
                      borda: true,
                      onTap: _sair,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _item.aoVivo && _agora != null ? _agora!.titulo : _item.titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.unbounded(18, peso: 700, cor: Colors.white),
                          ),
                          Text(
                            _subtituloTopo(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.sora(12, cor: const Color(0xFFCFC9E6)),
                          ),
                        ],
                      ),
                    ),
                    if (_item.aoVivo) const _SeloAoVivo() else if (qualidade != null) _SeloQualidade(texto: qualidade),
                  ],
                ),
              ),
            ),
            // Centro ----------------------------------------------------------
            Center(
              child: FocusTraversalGroup(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_item.aoVivo)
                      _BotaoRedondo(
                        icone: Icons.keyboard_arrow_up_rounded,
                        dica: 'Canal anterior',
                        onTap: () => _irPara(_indice - 1),
                      )
                    else
                      _BotaoRedondo(icone: Icons.replay_10_rounded, dica: 'Voltar 10 s', onTap: () => _seek(-10)),
                    const SizedBox(width: 34),
                    _BotaoRedondo(
                      focusNode: _focoPlay,
                      grande: true,
                      icone: _tocando ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      dica: _tocando ? 'Pausar' : 'Reproduzir',
                      onTap: () {
                        _interagiu();
                        _player.playOrPause();
                        _mostrarControles();
                      },
                    ),
                    const SizedBox(width: 34),
                    if (_item.aoVivo)
                      _BotaoRedondo(
                        icone: Icons.keyboard_arrow_down_rounded,
                        dica: 'Próximo canal',
                        onTap: () => _irPara(_indice + 1),
                      )
                    else
                      _BotaoRedondo(icone: Icons.forward_10_rounded, dica: 'Avançar 10 s', onTap: () => _seek(10)),
                  ],
                ),
              ),
            ),
            // Rodapé ----------------------------------------------------------
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Padding(
                padding: EdgeInsets.fromLTRB(_isTv ? 34 : 16, 0, _isTv ? 34 : 16, _isTv ? 26 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (vod) _barraProgresso(destaque) else _barraAoVivo(destaque),
                    const SizedBox(height: 16),
                    _barraBotoes(destaque, rotulos, qualidade),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _subtituloTopo() {
    if (_item.aoVivo) {
      return [if (_item.numero != null) '${_item.numero}', _item.titulo].join(' · ');
    }
    return _item.subtitulo ?? '';
  }

  String? _rotuloQualidade() {
    final h = _player.state.height ?? 0;
    if (h <= 0) return null;
    if (h >= 2000) return '4K';
    if (h >= 1000) return 'FHD';
    if (h >= 700) return 'HD';
    return 'SD';
  }

  /// Botões embaixo, com rótulo (no celular só o ícone).
  Widget _barraBotoes(Color destaque, bool rotulos, String? qualidade) {
    final vod = !_item.aoVivo;
    final n = _proximoIndice;
    _BotaoPilula pil(IconData i, String r, VoidCallback f, {bool ativo = false, bool sempreRotulo = false}) =>
        _BotaoPilula(
          icone: i,
          rotulo: r,
          mostrarRotulo: rotulos || sempreRotulo,
          destaque: destaque,
          ativo: ativo,
          onTap: f,
        );
    return FocusTraversalGroup(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                pil(Icons.subtitles_outlined, 'Áudio e legendas', _abrirOpcoes),
                if (qualidade != null) pil(Icons.hd_outlined, qualidade, _abrirOpcoes),
                if (_item.aoVivo && widget.pedido.fila.length > 1)
                  pil(Icons.format_list_bulleted_rounded, 'Canais', _abrirPainelCanais),
                if (_ehSerie) pil(Icons.video_library_outlined, 'Episódios', _abrirEpisodios),
                if (vod) pil(Icons.speed_rounded, 'Velocidade · ${_rotuloVelocidade()}', _escolherVelocidade),
                pil(Icons.aspect_ratio_rounded, _proporcao.rotulo, () {
                  _interagiu();
                  final v = Proporcao.values;
                  setState(() => _proporcao = v[(v.indexOf(_proporcao) + 1) % v.length]);
                  _mostrarAviso(_proporcao.rotulo);
                  _mostrarControles();
                }),
                if (!_isTv)
                  pil(Icons.lock_outline_rounded, 'Bloquear', () {
                    _timerControles?.cancel();
                    setState(() {
                      _bloqueado = true;
                      _controles = false;
                    });
                  }),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Wrap(
            spacing: 8,
            children: [
              if (n != null) pil(Icons.skip_next_rounded, 'Próximo ep.', _proximoManual, sempreRotulo: true),
              pil(
                Icons.bedtime_outlined,
                _rotuloTimer(),
                _trocarTimer,
                ativo: _sonoMinutos != null || _sonoFimEpisodio,
                sempreRotulo: _sonoMinutos != null || _sonoFimEpisodio,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Velocidade (vale só para o título atual) ------------------------------------
  static const _velocidades = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
  double _velocidade = 1.0;

  String _rotuloVelocidade() {
    final v = _velocidade;
    return v == v.roundToDouble() ? '${v.toInt()}x' : '${v}x';
  }

  Future<void> _escolherVelocidade() async {
    _interagiu();
    _timerControles?.cancel();
    final escolha = await mostrarGaveta<double>(
      context,
      tv: _isTv,
      desfoque: !_reduzir,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Velocidade', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final v in _velocidades)
                    ChoiceChip(
                      autofocus: v == _velocidade,
                      label: Text(v == v.roundToDouble() ? '${v.toInt()}x' : '${v}x'),
                      selected: v == _velocidade,
                      onSelected: (_) => Navigator.pop(ctx, v),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (escolha != null && mounted) {
      setState(() => _velocidade = escolha);
      await _player.setRate(escolha);
      _mostrarAviso('Velocidade ${_rotuloVelocidade()}');
    }
    if (mounted) _mostrarControles();
  }

  // Timer para dormir: 15/30/60 min ou fim do episódio -------------------------------
  static const _opcoesSono = [15, 30, 60];
  int? _sonoMinutos;
  Timer? _timerSono;

  String _rotuloTimer() {
    if (_sonoFimEpisodio) return 'Timer · fim do ${_ehSerie ? 'episódio' : 'filme'}';
    if (_sonoMinutos != null) return 'Timer · $_sonoMinutos min';
    return 'Timer';
  }

  void _trocarTimer() {
    _interagiu();
    _timerSono?.cancel();
    final vod = !_item.aoVivo;
    if (_sonoFimEpisodio) {
      setState(() => _sonoFimEpisodio = false);
      _mostrarAviso('Timer desligado');
      _mostrarControles();
      return;
    }
    final atual = _sonoMinutos;
    int? prox;
    var fim = false;
    if (atual == null) {
      prox = _opcoesSono.first;
    } else {
      final i = _opcoesSono.indexOf(atual);
      if (i + 1 < _opcoesSono.length) {
        prox = _opcoesSono[i + 1];
      } else {
        fim = vod;
      }
    }
    setState(() {
      _sonoMinutos = prox;
      _sonoFimEpisodio = fim;
    });
    if (prox != null) {
      _timerSono = Timer(Duration(minutes: prox), () {
        if (!mounted) return;
        _player.pause();
        Navigator.of(context).maybePop();
      });
      _mostrarAviso('O player fecha em $prox min');
    } else if (fim) {
      _mostrarAviso('O player fecha no fim do ${_ehSerie ? 'episódio' : 'filme'}');
    } else {
      _mostrarAviso('Timer desligado');
    }
    _mostrarControles();
  }

  Widget _barraAoVivo(Color destaque) {
    final a = _agora;
    if (a == null) return const SizedBox.shrink();
    final estilo = AppText.sora(12, cor: const Color(0xFFDDDDDD));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(formatarHora(a.inicio), style: estilo),
            const SizedBox(width: 14),
            Expanded(
              child: _Trilha(valor: a.progresso(DateTime.now().toUtc()), buffer: 1, destaque: destaque),
            ),
            const SizedBox(width: 14),
            Text(formatarHora(a.fim), style: estilo),
          ],
        ),
        if (_proximo != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'A SEGUIR • ${formatarHora(_proximo!.inicio)}  ${_proximo!.titulo}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.sora(12, cor: AppColors.mu),
            ),
          ),
      ],
    );
  }

  Widget _barraProgresso(Color destaque) {
    final total = _duracao.inMilliseconds;
    final valor = total == 0 ? 0.0 : (_posicao.inMilliseconds / total).clamp(0.0, 1.0);
    final buffer = total == 0 ? 0.0 : (_buffer.inMilliseconds / total).clamp(0.0, 1.0);
    final estilo = AppText.sora(12, cor: const Color(0xFFDDDDDD));
    return Row(
      children: [
        Text(formatarDuracao(_posicao), style: estilo),
        const SizedBox(width: 14),
        Expanded(
          child: ExcludeFocus(
            excluding: _isTv,
            child: _Trilha(
              totalMs: total,
              valor: valor,
              buffer: buffer,
              destaque: destaque,
              onSeek: total == 0
                  ? null
                  : (v) {
                      final alvo = Duration(milliseconds: (v * total).round());
                      _registrarSalto(_posicao, alvo);
                      _buscar(alvo);
                      _mostrarAviso(formatarDuracao(alvo));
                      _mostrarControles();
                    },
            ),
          ),
        ),
        const SizedBox(width: 14),
        Text(
          _duracao == Duration.zero
              ? '--:--'
              : '-${formatarDuracao(_duracao - _posicao < Duration.zero ? Duration.zero : _duracao - _posicao)}',
          style: estilo,
        ),
      ],
    );
  }

  Widget _painelCanaisWidget(Color destaque) {
    final fila = widget.pedido.fila;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 380,
        color: const Color(0xEE0E0B1A),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Text('Canais', style: AppText.unbounded(18, cor: Colors.white)),
              ),
              Expanded(
                child: FocusTraversalGroup(
                  child: ListView.builder(
                    itemCount: fila.length,
                    itemExtent: 58,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    controller: ScrollController(initialScrollOffset: (_indice * 58.0 - 200).clamp(0, double.infinity)),
                    itemBuilder: (ctx, i) {
                      final c = fila[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: ListTile(
                          autofocus: i == _indice,
                          selected: i == _indice,
                          focusColor: destaque.withValues(alpha: 0.25),
                          leading: SizedBox(
                            width: 44,
                            height: 32,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: ImagemRede(url: c.capa, nome: c.titulo, fit: BoxFit.contain, larguraCache: 120),
                            ),
                          ),
                          title: Text('${c.numero ?? ''}  ${c.titulo}', maxLines: 1, overflow: TextOverflow.ellipsis),
                          onTap: () {
                            setState(() => _painelCanais = false);
                            _foco.requestFocus();
                            _irPara(i);
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botão redondo do centro do player (58 px; o de play, 84 px).
class _BotaoRedondo extends StatefulWidget {
  const _BotaoRedondo({
    required this.icone,
    required this.dica,
    required this.onTap,
    this.grande = false,
    this.focusNode,
    this.tamanho,
    this.tamanhoIcone,
    this.borda = false,
  });

  final IconData icone;
  final String dica;
  final VoidCallback onTap;
  final bool grande;
  final FocusNode? focusNode;
  final double? tamanho;
  final double? tamanhoIcone;
  final bool borda;

  @override
  State<_BotaoRedondo> createState() => _BotaoRedondoState();
}

class _BotaoRedondoState extends State<_BotaoRedondo> {
  bool _foco = false;

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    final lado = widget.tamanho ?? (widget.grande ? 84.0 : 58.0);
    final fundo = widget.borda ? AppColors.card : Colors.white.withValues(alpha: widget.grande ? 0.20 : 0.12);
    return Tooltip(
      message: widget.dica,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          focusNode: widget.focusNode,
          customBorder: const CircleBorder(),
          onTap: widget.onTap,
          onFocusChange: (f) => setState(() => _foco = f),
          child: VnAnelFoco(
            ativo: _foco && FocusManager.instance.highlightMode == FocusHighlightMode.traditional,
            tv: VnModo.ehTv(context),
            raio: lado / 2,
            cor: destaque,
            child: Container(
              width: lado,
              height: lado,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fundo,
                border: widget.borda ? Border.all(color: AppColors.line) : null,
              ),
              child: Icon(widget.icone, color: Colors.white, size: widget.tamanhoIcone ?? (widget.grande ? 42 : 28)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botão em pílula da barra inferior (ícone + texto; no celular só o ícone).
class _BotaoPilula extends StatefulWidget {
  const _BotaoPilula({
    required this.icone,
    required this.rotulo,
    required this.onTap,
    required this.destaque,
    this.mostrarRotulo = true,
    this.ativo = false,
  });

  final IconData icone;
  final String rotulo;
  final VoidCallback onTap;
  final Color destaque;
  final bool mostrarRotulo;
  final bool ativo;

  @override
  State<_BotaoPilula> createState() => _BotaoPilulaState();
}

class _BotaoPilulaState extends State<_BotaoPilula> {
  bool _foco = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.destaque;
    final conteudo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(widget.icone, size: 18, color: widget.ativo ? d : Colors.white),
        if (widget.mostrarRotulo) ...[
          const SizedBox(width: 7),
          Text(widget.rotulo, style: AppText.sora(12.5, cor: Colors.white)),
        ],
      ],
    );
    return Tooltip(
      message: widget.rotulo,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.onTap,
          onFocusChange: (f) => setState(() => _foco = f),
          child: VnAnelFoco(
            ativo: _foco && FocusManager.instance.highlightMode == FocusHighlightMode.traditional,
            tv: VnModo.ehTv(context),
            raio: 12,
            cor: d,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: widget.ativo ? d.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.10),
              ),
              child: conteudo,
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra de progresso do protótipo: 6 px, buffer claro, preenchimento na cor
/// de destaque e bolinha branca com brilho.
class _Trilha extends StatefulWidget {
  const _Trilha({required this.valor, required this.buffer, required this.destaque, this.onSeek, this.totalMs = 0});
  final double valor;
  final double buffer;
  final Color destaque;
  final ValueChanged<double>? onSeek;

  /// Duração total (para o balão `.p-tip` com o tempo do ponto tocado).
  final int totalMs;

  @override
  State<_Trilha> createState() => _TrilhaState();
}

class _TrilhaState extends State<_Trilha> {
  /// Posição do dedo/ponteiro (0–1) enquanto mostra o balão.
  double? _ponto;
  double _ultimo = 0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final w = c.maxWidth;
      final valor = widget.valor;
      final buffer = widget.buffer;
      final destaque = widget.destaque;
      final onSeek = widget.onSeek;
      void ir(double x) {
        final v = (x / w).clamp(0.0, 1.0);
        setState(() => _ponto = _ultimo = v);
        onSeek?.call(v);
      }

      void soltar() => setState(() => _ponto = null);
      final tip = widget.totalMs > 0
          ? Positioned(
              left: w * _ultimo,
              bottom: 16 + 8,
              child: FractionalTranslation(
                translation: const Offset(-.5, 0),
                // `.p-tip{transition:opacity .15s}`
                child: AnimatedOpacity(
                  opacity: _ponto == null ? 0 : 1,
                  duration: VnAnim.balaoTempo,
                  curve: Curves.ease,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xE60A0912),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: VnCor.linha),
                    ),
                    child: Text(
                      formatarDuracao(Duration(milliseconds: (_ultimo * widget.totalMs).round())),
                      style: VnTipo.sora(11, peso: 600),
                    ),
                  ),
                ),
              ),
            )
          : null;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: onSeek == null ? null : (d) => ir(d.localPosition.dx),
        onTapUp: onSeek == null ? null : (_) => soltar(),
        onTapCancel: onSeek == null ? null : soltar,
        onHorizontalDragUpdate: onSeek == null ? null : (d) => ir(d.localPosition.dx),
        onHorizontalDragEnd: onSeek == null ? null : (_) => soltar(),
        onHorizontalDragCancel: onSeek == null ? null : soltar,
        child: SizedBox(
          height: 22,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              Container(
                width: w * buffer.clamp(0.0, 1.0),
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              Container(
                width: w * valor.clamp(0.0, 1.0),
                height: 6,
                decoration: BoxDecoration(color: destaque, borderRadius: BorderRadius.circular(6)),
              ),
              Positioned(
                left: (w * valor.clamp(0.0, 1.0)) - 7,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: destaque, blurRadius: 12)],
                  ),
                ),
              ),
              ?tip,
            ],
          ),
        ),
      );
    },
  );
}

class _SeloAoVivo extends StatelessWidget {
  const _SeloAoVivo();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFFF3B4E).withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(color: Color(0xFFFF3B4E), shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text('AO VIVO', style: AppText.sora(11, peso: 700, cor: Colors.white)),
      ],
    ),
  );
}

class _SeloQualidade extends StatelessWidget {
  const _SeloQualidade({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.white.withValues(alpha: 0.6)),
    ),
    child: Text(texto, style: AppText.sora(11, peso: 700, cor: Colors.white)),
  );
}

class _Balao extends StatelessWidget {
  const _Balao({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
    decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(16)),
    child: Text(texto, style: AppText.sora(18, peso: 700, cor: Colors.white)),
  );
}

/// `.zap`: número do canal na cor de destaque, logo e nome.
class _CaixaZap extends StatelessWidget {
  const _CaixaZap({required this.numero, required this.nome, required this.cor, this.logo});
  final int? numero;
  final String nome;
  final String? logo;
  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xCC0A0912), // rgba(10,9,18,.8)
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: VnCor.linha),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (numero != null) ...[Text('$numero', style: VnTipo.unbounded(28, cor: cor)), const SizedBox(width: 14)],
        VnLogoCanal(nome: nome, logo: logo, tamanho: 44),
        const SizedBox(width: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.sora(14, peso: 700)),
        ),
      ],
    ),
  );
}

class _NumeroCanal extends StatelessWidget {
  const _NumeroCanal({required this.texto, required this.cor});
  final String texto;
  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xCC000000),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: cor, width: 2),
    ),
    child: Text(texto, style: AppText.unbounded(26, cor: Colors.white)),
  );
}

/// Painel de opções: faixas de áudio, legendas, qualidade e proporção.
class _PainelOpcoes extends StatefulWidget {
  const _PainelOpcoes({
    required this.faixas,
    required this.atual,
    required this.proporcao,
    required this.onAudio,
    required this.onLegenda,
    required this.onVideo,
    required this.onProporcao,
    required this.escalaLegenda,
    required this.onEscalaLegenda,
  });

  final Tracks faixas;
  final Track atual;
  final Proporcao proporcao;
  final Future<void> Function(AudioTrack) onAudio;
  final Future<void> Function(SubtitleTrack) onLegenda;
  final Future<void> Function(VideoTrack) onVideo;
  final ValueChanged<Proporcao> onProporcao;
  final double escalaLegenda;
  final ValueChanged<double> onEscalaLegenda;

  @override
  State<_PainelOpcoes> createState() => _PainelOpcoesState();
}

class _PainelOpcoesState extends State<_PainelOpcoes> {
  late Track _atual = widget.atual;
  late Proporcao _prop = widget.proporcao;
  late double _escala = widget.escalaLegenda;

  String _rotulo(String id, String? titulo, String? idioma, {String? extra}) {
    final partes = [
      if (titulo != null && titulo.isNotEmpty) titulo,
      if (idioma != null && idioma.isNotEmpty) idioma.toUpperCase(),
      ?extra,
    ];
    return partes.isEmpty ? 'Faixa $id' : partes.join(' • ');
  }

  Widget _opcao(String texto, bool sel, VoidCallback onTap, {bool autofocus = false}) => Padding(
    padding: const EdgeInsets.only(right: 8, bottom: 8),
    child: ChoiceChip(autofocus: autofocus, label: Text(texto), selected: sel, onSelected: (_) => onTap()),
  );

  @override
  Widget build(BuildContext context) {
    final audios = widget.faixas.audio.where((a) => a.id != 'auto' && a.id != 'no').toList();
    final legendas = widget.faixas.subtitle.where((s) => s.id != 'auto' && s.id != 'no').toList();
    final videos = widget.faixas.video.where((v) => v.id != 'auto' && v.id != 'no' && (v.h ?? 0) > 0).toList();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: FocusTraversalGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Áudio e legendas', style: AppText.unbounded(16, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 14),
              Text('Áudio', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 10),
              Wrap(
                children: [
                  if (audios.isEmpty) Text('Faixa única', style: AppText.sora(13, cor: AppColors.mu)),
                  for (var i = 0; i < audios.length; i++)
                    _opcao(
                      _rotulo(audios[i].id, audios[i].title, audios[i].language, extra: audios[i].codec?.toUpperCase()),
                      _atual.audio.id == audios[i].id,
                      () {
                        widget.onAudio(audios[i]);
                        setState(() => _atual = _atual.copyWith(audio: audios[i]));
                      },
                      autofocus: i == 0,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Legenda', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 10),
              Wrap(
                children: [
                  _opcao('Desligada', _atual.subtitle.id == 'no', () {
                    widget.onLegenda(SubtitleTrack.no());
                    setState(() => _atual = _atual.copyWith(subtitle: SubtitleTrack.no()));
                  }, autofocus: audios.isEmpty),
                  for (final s in legendas)
                    _opcao(_rotulo(s.id, s.title, s.language), _atual.subtitle.id == s.id, () {
                      widget.onLegenda(s);
                      setState(() => _atual = _atual.copyWith(subtitle: s));
                    }),
                ],
              ),
              const SizedBox(height: 16),
              Text('Tamanho da legenda', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 10),
              Wrap(
                children: [
                  for (final (rotulo, v) in const [
                    ('Pequena', 0.8),
                    ('Média', 1.0),
                    ('Grande', 1.3),
                    ('Muito grande', 1.6),
                  ])
                    _opcao(rotulo, _escala == v, () {
                      widget.onEscalaLegenda(v);
                      setState(() => _escala = v);
                    }),
                ],
              ),
              if (videos.length > 1) ...[
                const SizedBox(height: 16),
                Text('Qualidade', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
                const SizedBox(height: 10),
                Wrap(
                  children: [
                    _opcao('Automática', _atual.video.id == 'auto', () {
                      widget.onVideo(VideoTrack.auto());
                      setState(() => _atual = _atual.copyWith(video: VideoTrack.auto()));
                    }),
                    for (final v in videos)
                      _opcao(
                        '${v.h}p${v.bitrate != null ? ' • ${(v.bitrate! / 1000000).toStringAsFixed(1)} Mbps' : ''}',
                        _atual.video.id == v.id,
                        () {
                          widget.onVideo(v);
                          setState(() => _atual = _atual.copyWith(video: v));
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text('Proporção', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 10),
              Wrap(
                children: [
                  for (final p in Proporcao.values)
                    _opcao(p.rotulo, _prop == p, () {
                      widget.onProporcao(p);
                      setState(() => _prop = p);
                    }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
