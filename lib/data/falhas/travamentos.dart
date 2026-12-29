/// Travamentos durante a reprodução (APP-16): quantas vezes a imagem parou para
/// carregar e por quanto tempo. O carregamento inicial, o pulo de posição e a
/// pausa da pessoa não contam.
class ContadorTravamentos {
  static const _minimo = Duration(seconds: 1);
  static const _depoisDoPulo = Duration(seconds: 5);

  int _vezes = 0;
  Duration _parado = Duration.zero;
  DateTime? _desde;
  DateTime? _pulo;

  void zerar() {
    _vezes = 0;
    _parado = Duration.zero;
    _desde = _pulo = null;
  }

  void pulou(DateTime agora) => _pulo = agora;

  /// Mudou o estado "carregando". [valendo] = já houve imagem e não está em pausa.
  void carregando(bool sim, DateTime agora, {required bool valendo}) {
    if (sim) {
      final recente = _pulo != null && agora.difference(_pulo!) < _depoisDoPulo;
      if (valendo && !recente) _desde ??= agora;
      return;
    }
    final d = _desde;
    _desde = null;
    if (d == null || agora.difference(d) < _minimo) return;
    _vezes++;
    _parado += agora.difference(d);
  }

  /// Inclui a parada que ainda está acontecendo. Nos limites do contrato §9.2.
  ({int vezes, int paradoMs}) valores(DateTime agora) {
    final aberta = _desde == null ? Duration.zero : agora.difference(_desde!);
    final conta = aberta >= _minimo;
    return (
      vezes: (_vezes + (conta ? 1 : 0)).clamp(0, 999),
      paradoMs: (_parado + (conta ? aberta : Duration.zero)).inMilliseconds.clamp(0, 3600000),
    );
  }
}
