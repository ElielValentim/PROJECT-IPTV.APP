/// Quantas vezes o player tenta de novo e quando a reprodução conta como "voltou".
///
/// Ao vivo: até 5 tentativas (1 s, 2 s, 4 s…), quedas são normais.
/// Filme/episódio (arquivo): no máximo 2. Erro definitivo (404, 403, codec)
/// não melhora tentando de novo; antes o player ficava em "Reconectando" sem fim.
class RegraReconexao {
  const RegraReconexao._();

  static int maxTentativas({required bool aoVivo}) => aoVivo ? 5 : 2;

  /// Ao reabrir um filme em `start: posicao`, o player já emite essa posição
  /// antes de tocar qualquer quadro. Só conta como recuperado quando o vídeo
  /// andou [avancoMinimo] além do ponto de reabertura (zerava as tentativas
  /// e a reconexão nunca terminava).
  static const avancoMinimo = Duration(seconds: 3);

  static bool recuperou({required Duration posicao, required Duration reabertoEm}) =>
      posicao - reabertoEm >= avancoMinimo;
}
