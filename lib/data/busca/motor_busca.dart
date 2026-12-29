import 'dart:async';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'indice_busca.dart';

/// Busca fora da thread da interface (APP-18). Um isolate guarda os nomes já
/// preparados; cada busca nova faz a anterior parar no meio.
/// O texto digitado não sai do aparelho nem vai para registro nenhum.
class MotorBusca {
  Isolate? _isolate;
  ReceivePort? _porta;
  SendPort? _envio;
  int _numero = 0;
  final _espera = <int, Completer<Object?>>{};
  String? _chave;
  Future<void>? _preparo;

  /// Prepara os nomes uma vez por [chave] (lista + versão do catálogo).
  Future<void> preparar(String chave, Stream<(int, String)> Function() partes) {
    if (chave == _chave && _preparo != null) return _preparo!;
    _chave = chave;
    return _preparo = _montar(chave, partes).catchError((Object e, StackTrace s) {
      if (_chave == chave) _chave = _preparo = null; // tenta de novo na próxima letra
      Error.throwWithStackTrace(e, s);
    });
  }

  Future<void> _montar(String chave, Stream<(int, String)> Function() partes) async {
    await _ligar();
    _envio!.send(const _Novo());
    await for (final (tipo, texto) in partes()) {
      if (_chave != chave) return;
      _envio!.send(_Parte(tipo, texto));
    }
    if (_chave == chave) await _pedir((n) => _Fim(n));
  }

  /// `null` = chegou uma busca mais nova e esta foi descartada.
  Future<RespostaBusca?> buscar(ConsultaBusca c) async => await _pedir((n) => _Pedido(n, c), busca: true) as RespostaBusca?;

  int? _buscaAtual;

  Future<Object?> _pedir(Object Function(int n) msg, {bool busca = false}) {
    final n = ++_numero;
    final r = _espera[n] = Completer<Object?>();
    if (busca) {
      _espera.remove(_buscaAtual)?.complete(null);
      _buscaAtual = n;
    }
    final envio = _envio;
    if (envio == null) {
      _espera.remove(n);
      return Future.error(StateError('busca desligada'));
    }
    envio.send(msg(n));
    return r.future;
  }

  Future<void> _ligar() async {
    if (_envio != null) return;
    final porta = _porta = ReceivePort();
    final pronto = Completer<SendPort>();
    porta.listen((m) {
      if (m is SendPort) {
        pronto.complete(m);
      } else if (m is (int, Object?)) {
        _espera.remove(m.$1)?.complete(m.$2);
      } else {
        // O isolate caiu: quem espera recebe o erro e a próxima letra recomeça.
        if (!pronto.isCompleted) pronto.completeError(StateError('busca indisponível'));
        fechar();
      }
    });
    _isolate = await Isolate.spawn(_trabalho, porta.sendPort, onError: porta.sendPort, debugName: 'busca');
    _envio = await pronto.future;
  }

  void fechar() {
    _isolate?.kill(priority: Isolate.immediate);
    _porta?.close();
    _isolate = null;
    _porta = null;
    _envio = null;
    _chave = _preparo = null;
    final pendentes = _espera.values.toList();
    _espera.clear();
    for (final p in pendentes) {
      p.completeError(StateError('busca interrompida'));
    }
  }
}

final motorBuscaProvider = Provider<MotorBusca>((ref) {
  final m = MotorBusca();
  ref.onDispose(m.fechar);
  return m;
});

class _Novo {
  const _Novo();
}

class _Parte {
  const _Parte(this.tipo, this.texto);
  final int tipo;
  final String texto;
}

class _Fim {
  const _Fim(this.n);
  final int n;
}

class _Pedido {
  const _Pedido(this.n, this.consulta);
  final int n;
  final ConsultaBusca consulta;
}

void _trabalho(SendPort saida) {
  final entrada = ReceivePort();
  saida.send(entrada.sendPort);
  var indice = IndiceBusca()..fechar();
  var novo = IndiceBusca();
  var atual = 0;
  entrada.listen((m) {
    switch (m) {
      case _Novo():
        novo = IndiceBusca();
      case _Parte():
        novo.acrescentar(m.tipo, m.texto);
      case _Fim():
        indice = novo..fechar();
        saida.send((m.n, true));
      case _Pedido():
        atual = m.n;
        // Deixa as letras que já chegaram passarem na frente.
        Future<bool> ceder() => Future.delayed(Duration.zero, () => atual == m.n);
        ceder().then((vale) async {
          final r = vale ? await indice.consultar(m.consulta, ceder: ceder) : null;
          saida.send((m.n, r));
        });
    }
  });
}
