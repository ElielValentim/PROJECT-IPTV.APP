import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../rede/texto_utf8.dart';
import '../supabase/regras_acesso.dart';

/// Endereço público do painel (sem login, sem chave).
const urlVersoes = 'https://admintv.vnexustec.com.br/api/publico/versoes';

/// Uma forma de instalar (`formas[]` da API).
class FormaInstalacao {
  const FormaInstalacao({required this.tipo, this.rotulo, this.url, this.tutorial, this.principal = false});

  final String tipo;
  final String? rotulo;
  final String? url;
  final String? tutorial;
  final bool principal;

  factory FormaInstalacao.fromMap(Map<String, dynamic> m) => FormaInstalacao(
    tipo: m['tipo']?.toString() ?? '',
    rotulo: _txt(m['rotulo']),
    url: _txt(m['url']),
    tutorial: _txt(m['tutorial']),
    principal: m['principal'] == true,
  );
}

/// Resposta de `GET /api/publico/versoes/{plataforma}` (O-QUE-O-APP-PRECISA-LER §5).
class VersaoPublicada {
  const VersaoPublicada({
    required this.disponivel,
    this.formaPrincipal,
    this.versao,
    this.codigoBuild,
    this.notas,
    this.obrigatoria = false,
    this.versaoMinima,
    this.tamanho,
    this.sha256,
    this.link,
    this.formas = const [],
    this.assinatura,
    this.chaveId,
  });

  final bool disponivel;
  final String? formaPrincipal;
  final String? versao;
  final int? codigoBuild;
  final String? notas;
  final bool obrigatoria;
  final String? versaoMinima;
  final int? tamanho;
  final String? sha256;

  /// `/baixar/{plataforma}`: fixo, sempre leva à versão publicada. O endereço
  /// final para onde ele redireciona expira em 1 h e nunca é guardado.
  final String? link;
  final List<FormaInstalacao> formas;

  /// Só no Windows (PAI-05): assinatura Ed25519 em base64 dos 32 bytes brutos
  /// do sha256 do instalador, e o id da chave que assinou. Nas outras
  /// plataformas vêm nulos e não são usados.
  final String? assinatura;
  final String? chaveId;

  bool get porArquivo => (formaPrincipal ?? 'arquivo') == 'arquivo';

  factory VersaoPublicada.fromMap(Map<String, dynamic> m) {
    final formas = m['formas'];
    return VersaoPublicada(
      disponivel: m['disponivel'] == true,
      formaPrincipal: _txt(m['forma_principal']),
      versao: _txt(m['versao']),
      codigoBuild: _int(m['codigo_build']),
      notas: _txt(m['notas']),
      obrigatoria: m['obrigatoria'] == true,
      versaoMinima: _txt(m['versao_minima']),
      tamanho: _int(m['tamanho']),
      sha256: _txt(m['sha256'])?.toLowerCase(),
      link: _txt(m['link']),
      formas: formas is List
          ? formas.whereType<Map>().map((e) => FormaInstalacao.fromMap(Map<String, dynamic>.from(e))).toList()
          : const [],
      assinatura: _txt(m['assinatura']),
      chaveId: _txt(m['chave_id']),
    );
  }
}

/// `GET /api/publico/versoes/{plataforma}`. Lê o corpo em **bytes** e decodifica
/// como UTF-8: o painel responde `application/json` sem `charset` e as notas
/// têm acentos. 404, 503, corpo que não é objeto ou erro → `null` (o app não mostra nada).
Future<VersaoPublicada?> buscarVersaoPublicada(Dio dio, String url, {Duration limite = const Duration(seconds: 10)}) async {
  final r = await dio
      .get<List<int>>(url, options: Options(responseType: ResponseType.bytes, validateStatus: (_) => true))
      .timeout(limite);
  final bytes = r.data;
  if (r.statusCode != 200 || bytes == null) return null;
  final dados = jsonUtf8(bytes);
  if (dados is! Map) return null;
  return VersaoPublicada.fromMap(Map<String, dynamic>.from(dados));
}

String? _txt(Object? v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse(v?.toString() ?? ''));

enum TipoAtualizacao { nada, disponivel, obrigatoria }

/// Decide o que mostrar (lógica pura, coberta por testes).
/// - `disponivel = false` ou sem resposta → nada;
/// - `versao_minima` maior que a instalada (por partes: 1.10.0 > 1.9.0) → obrigatória;
/// - `codigo_build` maior que o instalado → disponível, salvo se a pessoa já
///   dispensou este mesmo build ("Agora não").
TipoAtualizacao decidirAtualizacao({
  required VersaoPublicada? publicada,
  required int buildInstalado,
  required String versaoInstalada,
  int? buildDispensado,
}) {
  final v = publicada;
  if (v == null || !v.disponivel) return TipoAtualizacao.nada;
  final build = v.codigoBuild;
  // O aparelho já tem o build publicado (ou um mais novo): não há o que instalar.
  // Sem isto, um engano na "versão mínima" do painel (ex.: 1.8.0 no lugar de
  // 1.0.8) prendia o app pedindo a mesma atualização depois de instalada.
  if (build != null && buildInstalado > 0 && build <= buildInstalado) return TipoAtualizacao.nada;
  final minima = v.versaoMinima;
  if (minima != null && RegrasAcesso.compararVersoes(versaoInstalada, minima) < 0) {
    return TipoAtualizacao.obrigatoria;
  }
  if (build == null || build <= buildInstalado) return TipoAtualizacao.nada;
  if (buildDispensado != null && buildDispensado >= build) return TipoAtualizacao.nada;
  return TipoAtualizacao.disponivel;
}

/// Plataforma da API: Fire TV → `firetv`; Windows → `windows`; os demais
/// Android → `android`.
String plataformaDaApi(String plataformaAparelho) => switch (plataformaAparelho) {
  'fire_tv' => 'firetv',
  'windows' => 'windows',
  _ => 'android',
};

/// Confere o APK baixado: tamanho e sha256 da resposta (quando vierem).
Future<bool> arquivoConfere(File arquivo, {int? tamanho, String? sha256}) async {
  if (!await arquivo.exists()) return false;
  if (tamanho != null && await arquivo.length() != tamanho) return false;
  if (sha256 != null) {
    final digest = await arquivo.openRead().transform(_sha256).first;
    if (digest.toString().toLowerCase() != sha256.toLowerCase()) return false;
  }
  return true;
}

/// `crypto.sha256` como transformador de fluxo (não carrega o APK inteiro na memória).
final _sha256 = sha256;
