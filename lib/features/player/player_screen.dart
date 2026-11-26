import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/device/device_profile.dart';
import '../../core/device/orientacao.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/tv_keys.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/preferences.dart';
import '../listas/listas_controller.dart';
import 'item_reproducao.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key, required this.pedido});
  final PedidoReproducao pedido;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  static const _maxTentativas = 5;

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

  // Próximo episódio
  int? _contagemProximo;
  Timer? _timerProximo;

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
    _repo = ref.read(catalogoRepositoryProvider);
    final cfg = ref.read(settingsProvider);
    _proporcao = cfg.proporcao;
    _indice = widget.pedido.indice.clamp(0, widget.pedido.fila.length - 1);
    _item = widget.pedido.fila[_indice];

    _player = Player(
      configuration: PlayerConfiguration(
        title: 'VNEXUS TV',
        bufferSize: cfg.buffer.megas * 1024 * 1024,
        protocolWhitelist: const [
          'udp', 'rtp', 'rtsp', 'rtmp', 'tcp', 'tls', 'data', 'file', 'http', 'https', 'crypto', 'hls',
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
      s.playing.listen((v) => setState(() => _tocando = v)),
      s.position.listen((v) {
        if (v != _ultimaPosicao) {
          _ultimaPosicao = v;
          _ultimoAvanco = DateTime.now();
          if (_tentativas > 0 && v > Duration.zero) {
            _tentativas = 0;
            _mostrarAviso(null);
          }
        }
        if (mounted && (_controles || !_item.aoVivo)) setState(() => _posicao = v);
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
        setState(() => _carregando = v);
      }),
      s.tracks.listen((v) => setState(() => _faixas = v)),
      s.track.listen((v) => setState(() => _faixaAtual = v)),
      s.error.listen((e) {
        debugPrint('Player: erro de reprodução');
        _erroEm = DateTime.now();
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
    _cancelarProximo();
    setState(() {
      _item = i;
      _erroFinal = null;
      _carregando = true;
      _usandoAlternativa = alternativa;
      if (!alternativa) _tentativas = 0;
      _agora = _proximo = null;
    });
    _ultimoAvanco = DateTime.now();
    _erroEm = null;

    Duration? inicio;
    if (!i.aoVivo && perguntarRetomar) {
      final p = await _repo.progresso(widget.pedido.listaId, i.chaveProgresso);
      if (p != null && !p.concluido && p.posicaoMs > 30000 && mounted) {
        final pos = Duration(milliseconds: p.posicaoMs);
        final continuar = await _perguntarRetomar(pos);
        if (!mounted) return;
        if (continuar) inicio = pos;
      }
    }

    await _aplicarPreferencias(i);
    final url = alternativa && i.urlAlternativa != null ? i.urlAlternativa! : i.url;
    if (url.isEmpty) {
      setState(() => _erroFinal = 'Endereço de reprodução inválido.');
      return;
    }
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

  void _verificarTravamento() {
    if (!mounted || _erroFinal != null || _contagemProximo != null) return;
    final agora = DateTime.now();
    final travadoBuffer = _bufferDesde != null && agora.difference(_bufferDesde!) > const Duration(seconds: 10);
    final erroSemAvanco = _erroEm != null &&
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
      setState(() => _erroFinal =
          'Não foi possível reproduzir. O canal pode estar fora do ar ou a sua internet instável.');
      _mostrarAviso(null);
      return;
    }
    final espera = Duration(seconds: 1 << _tentativas);
    _tentativas++;
    _mostrarAviso('Reconectando… ($_tentativas/$_maxTentativas)', fixo: true);
    final posicao = _item.aoVivo ? null : _posicao;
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
    );
  }

  void _aoTerminarVod() {
    _salvarProgresso();
    final temProximo = _item.tipo == TipoReproducao.episodio && _indice + 1 < widget.pedido.fila.length;
    if (!temProximo) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    setState(() => _contagemProximo = 10);
    _timerProximo = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      final n = (_contagemProximo ?? 1) - 1;
      if (n <= 0) {
        _irPara(_indice + 1);
      } else {
        setState(() => _contagemProximo = n);
      }
    });
  }

  void _cancelarProximo() {
    _timerProximo?.cancel();
    _timerProximo = null;
    if (_contagemProximo != null && mounted) setState(() => _contagemProximo = null);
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

  void _mostrarControles() {
    _timerControles?.cancel();
    if (!_controles) setState(() => _controles = true);
    _timerControles = Timer(const Duration(seconds: 5), () {
      if (mounted && !_painelCanais) {
        setState(() => _controles = false);
        _foco.requestFocus();
      }
    });
    if (_isTv && !_focoPlay.hasFocus && !_painelCanais) {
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
    _timerNumeroCanal = Timer(const Duration(seconds: 3), () {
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

  void _seek(int segundos) {
    if (_item.aoVivo || _duracao == Duration.zero) return;
    var alvo = _posicao + Duration(seconds: segundos);
    if (alvo < Duration.zero) alvo = Duration.zero;
    if (alvo > _duracao) alvo = _duracao - const Duration(seconds: 1);
    _player.seek(alvo);
    _mostrarAviso(segundos > 0 ? '+$segundos s' : '$segundos s');
  }

  KeyEventResult _tecla(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;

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
      if (_contagemProximo != null) {
        _irPara(_indice + 1);
      } else {
        _mostrarControles();
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft) {
      if (_item.aoVivo) {
        _abrirPainelCanais();
      } else {
        _seek(-10);
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowRight) {
      if (!_item.aoVivo) _seek(10);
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
    if (_painelCanais || _controles) {
      _esconderControles();
      return;
    }
    Navigator.of(context).pop();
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
    _timerControles?.cancel();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bgElevado,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 720),
      builder: (ctx) => _PainelOpcoes(
        faixas: _faixas,
        atual: _faixaAtual,
        proporcao: _proporcao,
        onAudio: _player.setAudioTrack,
        onLegenda: _player.setSubtitleTrack,
        onVideo: _player.setVideoTrack,
        onProporcao: (p) => setState(() => _proporcao = p),
      ),
    );
    if (mounted) _mostrarControles();
  }

  // ---------------------------------------------------------------------------
  // Gestos no celular
  // ---------------------------------------------------------------------------

  void _toqueDuplo(TapDownDetails d, double largura) {
    if (_item.aoVivo) return;
    final x = d.localPosition.dx;
    if (x < largura / 3) {
      _seek(-10);
    } else if (x > largura * 2 / 3) {
      _seek(10);
    } else {
      _player.playOrPause();
    }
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
    for (final s in _subs) {
      s.cancel();
    }
    for (final t in [
      _timerControles, _timerAviso, _timerNumero, _timerNumeroCanal,
      _timerReconexao, _vigia, _timerProgresso, _timerProximo, _timerSono,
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
        style: AppText.sora(_isTv ? 30 : 22, peso: 600, cor: Colors.white).copyWith(
          backgroundColor: const Color(0x99000000),
        ),
      ),
    );
    final ratio = switch (_proporcao) {
      Proporcao.p16x9 => 16 / 9,
      Proporcao.p4x3 => 4 / 3,
      _ => null,
    };
    if (ratio == null) return v;
    return Center(child: AspectRatio(aspectRatio: ratio, child: v));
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
              onTap: () => _controles ? _esconderControles() : _mostrarControles(),
              onDoubleTapDown: _isTv ? null : (d) => _toqueDuplo(d, c.maxWidth),
              onDoubleTap: _isTv ? null : () {},
              onVerticalDragUpdate: _isTv ? null : (d) => _arrastoVertical(d, c.maxWidth, c.maxHeight),
              onVerticalDragEnd: _isTv
                  ? null
                  : (_) => Future.delayed(const Duration(milliseconds: 700), () {
                      if (mounted) setState(() => _gestoTexto = null);
                    }),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _videoComProporcao(),
                  if (_carregando && _erroFinal == null)
                    const Center(child: CircularProgressIndicator()),
                  if (_aviso != null || _gestoTexto != null)
                    Center(child: _Balao(texto: _gestoTexto ?? _aviso!)),
                  if (_numeroDigitado.isNotEmpty)
                    Positioned(top: 32, right: 40, child: _NumeroCanal(texto: _numeroDigitado, cor: destaque)),
                  if (_mostrarNumeroCanal && _item.aoVivo && _numeroDigitado.isEmpty && !_controles)
                    Positioned(
                      top: 32,
                      right: 40,
                      child: _NumeroCanal(
                        texto: '${_item.numero ?? ''}  ${_item.titulo}',
                        cor: destaque,
                      ),
                    ),
                  AnimatedOpacity(
                    opacity: _controles ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: IgnorePointer(
                      ignoring: !_controles,
                      child: ExcludeFocus(excluding: !_controles, child: _controlesWidget(destaque)),
                    ),
                  ),
                  if (_painelCanais) _painelCanaisWidget(destaque),
                  if (_contagemProximo != null) _cartaoProximo(destaque),
                  if (_erroFinal != null)
                    Container(
                      color: Colors.black87,
                      child: EstadoMensagem.erro(_erroFinal!, onTentarNovamente: _tentarNovamente),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Controles no padrão do protótipo (Catálogo Virtual): topo com voltar
  /// redondo + título, botões redondos no centro, barra de progresso fina e
  /// botões em pílula embaixo.
  Widget _controlesWidget(Color destaque) {
    final vod = !_item.aoVivo;
    final ehEpisodio = _item.tipo == TipoReproducao.episodio;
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
                      onTap: () => Navigator.of(context).pop(),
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
                    if (_item.aoVivo)
                      const _SeloAoVivo()
                    else if (qualidade != null)
                      _SeloQualidade(texto: qualidade),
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
                    FocusTraversalGroup(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _BotaoPilula(
                                  icone: Icons.graphic_eq_rounded,
                                  rotulo: 'Áudio · ${_rotuloAudio()}',
                                  mostrarRotulo: rotulos,
                                  destaque: destaque,
                                  onTap: _abrirOpcoes,
                                ),
                                _BotaoPilula(
                                  icone: Icons.closed_caption_outlined,
                                  rotulo: 'Legendas',
                                  mostrarRotulo: rotulos,
                                  destaque: destaque,
                                  onTap: _abrirOpcoes,
                                ),
                                _BotaoPilula(
                                  icone: Icons.hd_outlined,
                                  rotulo: qualidade ?? 'Qualidade',
                                  mostrarRotulo: rotulos,
                                  destaque: destaque,
                                  onTap: _abrirOpcoes,
                                ),
                                if (_item.aoVivo && widget.pedido.fila.length > 1)
                                  _BotaoPilula(
                                    icone: Icons.format_list_bulleted_rounded,
                                    rotulo: 'Canais',
                                    mostrarRotulo: rotulos,
                                    destaque: destaque,
                                    onTap: _abrirPainelCanais,
                                  ),
                                if (ehEpisodio)
                                  _BotaoPilula(
                                    icone: Icons.video_library_outlined,
                                    rotulo: 'Episódios',
                                    mostrarRotulo: rotulos,
                                    destaque: destaque,
                                    onTap: () => Navigator.of(context).pop(),
                                  ),
                                if (ehEpisodio && _indice + 1 < widget.pedido.fila.length)
                                  _BotaoPilula(
                                    icone: Icons.skip_next_rounded,
                                    rotulo: 'Próximo episódio',
                                    mostrarRotulo: rotulos,
                                    destaque: destaque,
                                    onTap: () => _irPara(_indice + 1),
                                  ),
                                if (vod)
                                  _BotaoPilula(
                                    icone: Icons.speed_rounded,
                                    rotulo: 'Velocidade · ${_rotuloVelocidade()}',
                                    mostrarRotulo: rotulos,
                                    destaque: destaque,
                                    onTap: _trocarVelocidade,
                                  ),
                                _BotaoPilula(
                                  icone: Icons.aspect_ratio_rounded,
                                  rotulo: _proporcao.rotulo,
                                  mostrarRotulo: rotulos,
                                  destaque: destaque,
                                  onTap: () {
                                    final v = Proporcao.values;
                                    setState(() => _proporcao = v[(v.indexOf(_proporcao) + 1) % v.length]);
                                    _mostrarAviso(_proporcao.rotulo);
                                    _mostrarControles();
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _BotaoPilula(
                            icone: Icons.bedtime_outlined,
                            rotulo: _sonoMinutos == null ? 'Timer' : 'Timer · $_sonoMinutos min',
                            mostrarRotulo: rotulos || _sonoMinutos != null,
                            destaque: destaque,
                            ativo: _sonoMinutos != null,
                            onTap: _trocarTimer,
                          ),
                        ],
                      ),
                    ),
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

  String _rotuloAudio() {
    final a = _faixaAtual.audio;
    final l = (a.language ?? a.title ?? '').trim();
    if (l.isEmpty || a.id == 'auto' || a.id == 'no') return 'Auto';
    return l.length > 12 ? l.substring(0, 12).toUpperCase() : l.toUpperCase();
  }

  // Velocidade (filmes e séries) -----------------------------------------
  static const _velocidades = [1.0, 1.25, 1.5, 2.0, 0.75];
  double _velocidade = 1.0;

  String _rotuloVelocidade() {
    final v = _velocidade;
    return v == v.roundToDouble() ? '${v.toInt()}x' : '${v}x';
  }

  void _trocarVelocidade() {
    final i = _velocidades.indexOf(_velocidade);
    setState(() => _velocidade = _velocidades[(i + 1) % _velocidades.length]);
    _player.setRate(_velocidade);
    _mostrarAviso('Velocidade ${_rotuloVelocidade()}');
    _mostrarControles();
  }

  // Timer para dormir -----------------------------------------------------
  static const _opcoesSono = [30, 60, 90];
  int? _sonoMinutos;
  Timer? _timerSono;

  void _trocarTimer() {
    final atual = _sonoMinutos;
    int? prox;
    if (atual == null) {
      prox = _opcoesSono.first;
    } else {
      final i = _opcoesSono.indexOf(atual);
      prox = i + 1 < _opcoesSono.length ? _opcoesSono[i + 1] : null;
    }
    _timerSono?.cancel();
    setState(() => _sonoMinutos = prox);
    if (prox != null) {
      _timerSono = Timer(Duration(minutes: prox), () {
        if (!mounted) return;
        _player.pause();
        Navigator.of(context).maybePop();
      });
      _mostrarAviso('O player fecha em $prox min');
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
            Expanded(child: _Trilha(valor: a.progresso(DateTime.now().toUtc()), buffer: 1, destaque: destaque)),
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
              valor: valor,
              buffer: buffer,
              destaque: destaque,
              onSeek: total == 0
                  ? null
                  : (v) {
                      _player.seek(Duration(milliseconds: (v * total).round()));
                      _mostrarControles();
                    },
            ),
          ),
        ),
        const SizedBox(width: 14),
        Text(formatarDuracao(_duracao), style: estilo),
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

  Widget _cartaoProximo(Color destaque) {
    final prox = widget.pedido.fila[_indice + 1];
    return Positioned(
      right: 40,
      bottom: 40,
      child: Container(
        width: 380,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.bgElevado,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: destaque, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Próximo episódio em ${_contagemProximo}s', style: AppText.sora(13, peso: 700, cor: destaque)),
            const SizedBox(height: 6),
            Text(prox.subtitulo ?? prox.titulo, style: AppText.sora(16, peso: 600, cor: Colors.white)),
            const SizedBox(height: 14),
            Row(
              children: [
                FilledButton(autofocus: true, onPressed: () => _irPara(_indice + 1), child: const Text('Assistir agora')),
                const SizedBox(width: 10),
                TextButton(onPressed: () {
                  _cancelarProximo();
                  Navigator.of(context).maybePop();
                }, child: const Text('Cancelar')),
              ],
            ),
          ],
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
    final fundo = widget.borda
        ? AppColors.card
        : Colors.white.withValues(alpha: widget.grande ? 0.20 : 0.12);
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
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: lado,
            height: lado,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _foco ? destaque.withValues(alpha: 0.35) : fundo,
              border: _foco
                  ? Border.all(color: destaque, width: 3)
                  : widget.borda
                  ? Border.all(color: AppColors.line)
                  : null,
              boxShadow: _foco ? [BoxShadow(color: destaque.withValues(alpha: 0.5), blurRadius: 18)] : null,
            ),
            child: Icon(
              widget.icone,
              color: Colors.white,
              size: widget.tamanhoIcone ?? (widget.grande ? 42 : 28),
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
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: _foco
                  ? d.withValues(alpha: 0.30)
                  : widget.ativo
                  ? d.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.10),
              border: Border.all(color: _foco ? d : Colors.transparent, width: 2),
            ),
            child: conteudo,
          ),
        ),
      ),
    );
  }
}

/// Barra de progresso do protótipo: 6 px, buffer claro, preenchimento na cor
/// de destaque e bolinha branca com brilho.
class _Trilha extends StatelessWidget {
  const _Trilha({required this.valor, required this.buffer, required this.destaque, this.onSeek});
  final double valor;
  final double buffer;
  final Color destaque;
  final ValueChanged<double>? onSeek;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final w = c.maxWidth;
      void ir(double x) => onSeek?.call((x / w).clamp(0.0, 1.0));
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: onSeek == null ? null : (d) => ir(d.localPosition.dx),
        onHorizontalDragUpdate: onSeek == null ? null : (d) => ir(d.localPosition.dx),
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
  });

  final Tracks faixas;
  final Track atual;
  final Proporcao proporcao;
  final Future<void> Function(AudioTrack) onAudio;
  final Future<void> Function(SubtitleTrack) onLegenda;
  final Future<void> Function(VideoTrack) onVideo;
  final ValueChanged<Proporcao> onProporcao;

  @override
  State<_PainelOpcoes> createState() => _PainelOpcoesState();
}

class _PainelOpcoesState extends State<_PainelOpcoes> {
  late Track _atual = widget.atual;
  late Proporcao _prop = widget.proporcao;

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
    child: ChoiceChip(
      autofocus: autofocus,
      label: Text(texto),
      selected: sel,
      onSelected: (_) => onTap(),
    ),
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
              Text('Áudio', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 10),
              Wrap(children: [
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
              ]),
              const SizedBox(height: 16),
              Text('Legenda', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 10),
              Wrap(children: [
                _opcao('Desligada', _atual.subtitle.id == 'no', () {
                  widget.onLegenda(SubtitleTrack.no());
                  setState(() => _atual = _atual.copyWith(subtitle: SubtitleTrack.no()));
                }, autofocus: audios.isEmpty),
                for (final s in legendas)
                  _opcao(_rotulo(s.id, s.title, s.language), _atual.subtitle.id == s.id, () {
                    widget.onLegenda(s);
                    setState(() => _atual = _atual.copyWith(subtitle: s));
                  }),
              ]),
              if (videos.length > 1) ...[
                const SizedBox(height: 16),
                Text('Qualidade', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
                const SizedBox(height: 10),
                Wrap(children: [
                  _opcao('Automática', _atual.video.id == 'auto', () {
                    widget.onVideo(VideoTrack.auto());
                    setState(() => _atual = _atual.copyWith(video: VideoTrack.auto()));
                  }),
                  for (final v in videos)
                    _opcao('${v.h}p${v.bitrate != null ? ' • ${(v.bitrate! / 1000000).toStringAsFixed(1)} Mbps' : ''}',
                        _atual.video.id == v.id, () {
                      widget.onVideo(v);
                      setState(() => _atual = _atual.copyWith(video: v));
                    }),
                ]),
              ],
              const SizedBox(height: 16),
              Text('Proporção', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 10),
              Wrap(children: [
                for (final p in Proporcao.values)
                  _opcao(p.rotulo, _prop == p, () {
                    widget.onProporcao(p);
                    setState(() => _prop = p);
                  }),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
