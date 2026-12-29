/// Medidas do teste de conexão (APP-15). Só contas, sem rede.
library;

/// Envio de medições de conexão e dos campos novos das falhas (contrato §9).
///
/// DESLIGADO de fábrica. Só liga depois de a Política de Privacidade nova estar
/// publicada (PAI-11) e com o OK do Eliel: `--dart-define=ENVIO_CONEXAO=true`.
const envioConexaoLigado = bool.fromEnvironment('ENVIO_CONEXAO');

double mediana(List<num> v) {
  if (v.isEmpty) return 0;
  final o = [...v]..sort();
  final m = o.length ~/ 2;
  return o.length.isOdd ? o[m].toDouble() : (o[m - 1] + o[m]) / 2;
}

/// Variação da latência: média da diferença entre uma requisição e a seguinte.
double variacao(List<num> v) {
  if (v.length < 2) return 0;
  var soma = 0.0;
  for (var i = 1; i < v.length; i++) {
    soma += (v[i] - v[i - 1]).abs();
  }
  return soma / (v.length - 1);
}

/// Megabits por segundo.
double mbps(int bytes, Duration tempo) =>
    bytes <= 0 || tempo.inMicroseconds <= 0 ? 0 : bytes * 8 / tempo.inMicroseconds;

class ResultadoConexao {
  const ResultadoConexao({
    required this.medidoEm,
    this.downloadMbps,
    this.uploadMbps,
    this.latenciaMs,
    this.jitterMs,
    this.latenciaCargaMs,
    this.requisicoes = 0,
    this.falhas = 0,
    this.tipoRede = 'desconhecido',
    this.semConexao = false,
  });

  final DateTime medidoEm;

  /// `null` = não deu para medir.
  final double? downloadMbps;
  final double? uploadMbps;
  final double? latenciaMs;
  final double? jitterMs;

  /// Latência enquanto o arquivo era baixado.
  final double? latenciaCargaMs;
  final int requisicoes;

  /// Requisições sem resposta: aproxima a perda, não é perda de pacotes.
  final int falhas;

  /// `wifi`, `cabo`, `dados_moveis` ou `desconhecido`.
  final String tipoRede;
  final bool semConexao;

  /// Os limites de qualidade (HD, 4K…) só entram depois de medir numa TV e num
  /// celular de verdade. Até lá o app mostra os números, sem dar nota.
  String get resultado => semConexao ? 'sem_conexao' : 'inconclusiva';

  /// Parâmetros de `registrar_conexao`, ou `null` quando falta medida obrigatória.
  Map<String, Object?>? paraRpc({required String deviceId, required String versaoApp, required String plataforma}) {
    if (!semConexao && (downloadMbps == null || uploadMbps == null || latenciaMs == null)) return null;
    String ate20(String s) => s.length > 20 ? s.substring(0, 20) : s;
    double casas(double v, int n, double max) => double.parse(v.clamp(0, max).toStringAsFixed(n));
    return {
      'p_device_id': deviceId,
      'p_download_mbps': casas(downloadMbps ?? 0, 2, 10000),
      'p_upload_mbps': casas(uploadMbps ?? 0, 2, 10000),
      'p_latencia_ms': (latenciaMs ?? 0).round().clamp(0, 60000),
      'p_jitter_ms': casas(jitterMs ?? 0, 1, 60000),
      'p_falhas_requisicao': falhas.clamp(0, 1000),
      'p_resultado': resultado,
      'p_medido_em': medidoEm.toUtc().toIso8601String(),
      'p_latencia_carga_ms': latenciaCargaMs?.round().clamp(0, 60000),
      'p_requisicoes': requisicoes < falhas ? falhas : requisicoes,
      'p_origem': 'manual',
      'p_tipo_rede': tipoRede,
      'p_versao_app': ate20(versaoApp),
      'p_plataforma': ate20(plataforma),
    };
  }
}
