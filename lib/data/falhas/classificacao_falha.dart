/// Classificação de uma falha de reprodução (decisão do Eliel, 10/12/2026 —
/// **fora do protótipo**, DECISOES): de quem é a culpa e um código curto.
library;

enum CategoriaFalha { internet, servidor, app, indeterminado }

/// Erro de rede ao falar com o servidor da lista (sem a URL).
enum ErroRede { dns, tempoEsgotado, conexaoRecusada, corte, outro }

/// O que se sabe no momento da falha (sondagem em segundo plano + player).
class SinaisFalha {
  const SinaisFalha({
    this.semRede = false,
    this.neutraOk,
    this.httpStatus,
    this.bytesRecebidos = 0,
    this.erroRede,
    this.limiteConexoes = false,
    this.textoPlayer = '',
    this.travou = false,
  });

  /// `connectivity_plus` = none.
  final bool semRede;

  /// Checagem neutra (`/api/publico/saude` do painel): `null` = não feita.
  final bool? neutraOk;

  /// Status final da sondagem do conteúdo (Range 0–1023, seguindo redirecionamentos).
  final int? httpStatus;
  final int bytesRecebidos;
  final ErroRede? erroRede;

  /// Xtream: `max_connections` ≤ `active_cons`, ou 458/509.
  final bool limiteConexoes;

  /// Erros/avisos do mpv/FFmpeg (já mascarados).
  final String textoPlayer;

  /// O player ficou carregando sem andar (buffer > 10 s) até desistir.
  final bool travou;
}

class ClassificacaoFalha {
  const ClassificacaoFalha(this.categoria, this.codigo);
  final CategoriaFalha categoria;
  final String codigo;

  @override
  bool operator ==(Object other) => other is ClassificacaoFalha && other.categoria == categoria && other.codigo == codigo;
  @override
  int get hashCode => Object.hash(categoria, codigo);
  @override
  String toString() => '${categoria.name}/$codigo';
}

String _codigoRede(ErroRede e) => switch (e) {
      ErroRede.dns => 'dns',
      ErroRede.tempoEsgotado => 'tempo_esgotado',
      ErroRede.conexaoRecusada => 'conexao_recusada',
      ErroRede.corte => 'arquivo_vazio',
      ErroRede.outro => 'desconhecido',
    };

String? _codigoHttp(int s) {
  if (s == 401) return 'http_401';
  if (s == 403 || s == 451) return 'http_403';
  if (s == 404 || s == 410) return 'http_404';
  if (s >= 500 && s <= 599 && s != 509) return 'http_5xx';
  return null;
}

final _reCodec = RegExp(
  r'codec not supported|unsupported codec|no decoder|could not open codec|decoder not found|failed to initialize a decoder|unknown codec',
  caseSensitive: false,
);
final _reDecodificador = RegExp(r'mediacodec|hwdec|hardware decod|decoder|decoding error|error while decoding', caseSensitive: false);
final _reDemuxer = RegExp(
  r'demux|invalid data found|moov atom not found|failed to recognize file format|no streams|could not find codec parameters',
  caseSensitive: false,
);

/// Regra da tabela do PROMPT I (vale para filme, episódio e canal).
ClassificacaoFalha classificarFalha(SinaisFalha s) {
  // internet: aparelho sem rede, ou DNS/tempo esgotado e a checagem neutra também falhou.
  if (s.semRede) return const ClassificacaoFalha(CategoriaFalha.internet, 'sem_rede');
  final rede = s.erroRede;
  if (s.neutraOk == false && (rede == ErroRede.dns || rede == ErroRede.tempoEsgotado)) {
    return ClassificacaoFalha(CategoriaFalha.internet, _codigoRede(rede!));
  }
  if (s.neutraOk == false && s.httpStatus == null) {
    // Nem o painel nem a lista respondem: provavelmente a internet, mas sem prova.
    return const ClassificacaoFalha(CategoriaFalha.indeterminado, 'desconhecido');
  }

  // servidor: a internet funciona e a lista recusa, some ou entrega vazio.
  if (s.limiteConexoes || s.httpStatus == 458 || s.httpStatus == 509) {
    return const ClassificacaoFalha(CategoriaFalha.servidor, 'limite_conexoes');
  }
  final status = s.httpStatus;
  if (status != null) {
    final c = _codigoHttp(status);
    if (c != null) return ClassificacaoFalha(CategoriaFalha.servidor, c);
  }
  if (rede != null && status == null && s.neutraOk == true) {
    return ClassificacaoFalha(CategoriaFalha.servidor, _codigoRede(rede));
  }
  final respondeuCerto = status == 200 || status == 206;
  if (respondeuCerto && (s.bytesRecebidos <= 0 || rede == ErroRede.corte)) {
    return const ClassificacaoFalha(CategoriaFalha.servidor, 'arquivo_vazio');
  }

  // app: o servidor entrega dados, mas o player não toca.
  if (respondeuCerto) {
    final t = s.textoPlayer;
    if (_reCodec.hasMatch(t)) return const ClassificacaoFalha(CategoriaFalha.app, 'codec_nao_suportado');
    if (_reDemuxer.hasMatch(t)) return const ClassificacaoFalha(CategoriaFalha.app, 'demuxer');
    if (_reDecodificador.hasMatch(t)) return const ClassificacaoFalha(CategoriaFalha.app, 'decodificador');
    if (s.travou) return const ClassificacaoFalha(CategoriaFalha.app, 'travou');
    return const ClassificacaoFalha(CategoriaFalha.app, 'erro_player');
  }
  return const ClassificacaoFalha(CategoriaFalha.indeterminado, 'desconhecido');
}

/// `causa_provavel` do contrato §9.2 (APP-16): um indício para o suporte, nunca
/// uma certeza. Na dúvida, `nao_identificada`.
String causaProvavel(ClassificacaoFalha c) => switch (c.categoria) {
  CategoriaFalha.internet => 'conexao',
  CategoriaFalha.servidor => switch (c.codigo) {
    'http_401' || 'http_403' || 'limite_conexoes' => 'conta_ou_acesso',
    _ => 'lista_ou_servidor',
  },
  // O arquivo chega e o aparelho não toca (formato), ou não há prova.
  CategoriaFalha.app || CategoriaFalha.indeterminado => 'nao_identificada',
};
