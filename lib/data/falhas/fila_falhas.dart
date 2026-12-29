import 'dart:convert';

import '../../features/player/diagnostico_player.dart';
import '../conexao/medidas.dart';
import 'classificacao_falha.dart';

/// Uma ocorrência de falha de reprodução (só falhas; o que funciona não gera nada).
/// Sempre completa: o banco junta repetições e fica com os campos do último envio.
/// Nada sensível: sem URL, servidor, usuário ou senha da lista.
class RegistroFalha {
  RegistroFalha({
    required this.ocorridoEm,
    required this.categoria,
    required this.codigo,
    required this.detalhe,
    required this.tipoConteudo,
    required this.titulo,
    required this.conteudoId,
    this.extensao,
    this.codecVideo,
    this.codecAudio,
    required this.tentativas,
    required this.versaoApp,
    required this.buildApp,
    required this.plataforma,
    required this.modeloAparelho,
    required this.versaoAndroid,
    required this.deviceId,
    this.causaProvavel,
    this.travamentos,
    this.tempoParadoMs,
  });

  /// Hora do servidor estimada (decisão 13), em UTC.
  final DateTime ocorridoEm;
  final CategoriaFalha categoria;
  final String codigo;
  final String detalhe;

  /// `filme`, `serie` ou `canal`.
  final String tipoConteudo;
  final String titulo;
  final String conteudoId;
  final String? extensao;
  final String? codecVideo;
  final String? codecAudio;
  final int tentativas;
  final String versaoApp;
  final int? buildApp;

  /// `android`, `firetv` ou `windows`.
  final String plataforma;
  final String modeloAparelho;
  final String versaoAndroid;

  /// O mesmo `device_id` de `verificar_acesso`.
  final String deviceId;

  /// Contrato §9.2 (APP-16). Guardados na fila, mas só enviados com
  /// [envioConexaoLigado].
  final String? causaProvavel;
  final int? travamentos;
  final int? tempoParadoMs;

  /// Campos do contrato (O-QUE-O-APP-PRECISA-LER §6), e só eles.
  Map<String, Object?> paraRpc({bool comConexao = false}) => {
        'ocorrido_em': ocorridoEm.toUtc().toIso8601String(),
        'categoria': categoria.name,
        'codigo': codigo,
        'detalhe': detalhe,
        'tipo_conteudo': tipoConteudo,
        'titulo': titulo,
        'conteudo_id': conteudoId,
        'extensao': extensao,
        'codec_video': codecVideo,
        'codec_audio': codecAudio,
        'tentativas': tentativas,
        'versao_app': versaoApp,
        'build_app': buildApp,
        'plataforma': plataforma,
        'modelo_aparelho': modeloAparelho,
        'versao_android': versaoAndroid,
        'device_id': deviceId,
        if (comConexao) ...{
          'causa_provavel': ?causaProvavel,
          'travamentos': ?travamentos,
          'tempo_parado_ms': ?tempoParadoMs,
        },
      };

  /// Lê também o formato antigo da fila (com `aparelho_id`, `repeticoes`,
  /// `enviado_repeticoes` e `id`): vira uma ocorrência nova, sem o contador.
  static RegistroFalha deJson(Map<String, Object?> m) => RegistroFalha(
        ocorridoEm: DateTime.parse(m['ocorrido_em']! as String).toUtc(),
        categoria: CategoriaFalha.values.firstWhere((c) => c.name == m['categoria'], orElse: () => CategoriaFalha.indeterminado),
        codigo: (m['codigo'] as String?) ?? 'desconhecido',
        detalhe: mascararDetalhe((m['detalhe'] as String?) ?? ''),
        tipoConteudo: (m['tipo_conteudo'] as String?) ?? '',
        titulo: (m['titulo'] as String?) ?? '',
        conteudoId: (m['conteudo_id'] as String?) ?? '',
        extensao: m['extensao'] as String?,
        codecVideo: m['codec_video'] as String?,
        codecAudio: m['codec_audio'] as String?,
        tentativas: (m['tentativas'] as num?)?.toInt() ?? 0,
        versaoApp: (m['versao_app'] as String?) ?? '',
        buildApp: switch (m['build_app']) { final num n => n.toInt(), final String s => int.tryParse(s), _ => null },
        plataforma: (m['plataforma'] as String?) ?? 'android',
        modeloAparelho: (m['modelo_aparelho'] as String?) ?? '',
        versaoAndroid: (m['versao_android'] as String?) ?? '',
        deviceId: (m['device_id'] as String?) ?? (m['aparelho_id'] as String?) ?? '',
        causaProvavel: m['causa_provavel'] as String?,
        travamentos: (m['travamentos'] as num?)?.toInt(),
        tempoParadoMs: (m['tempo_parado_ms'] as num?)?.toInt(),
      );
}

final _reUrl = RegExp(r'''[a-zA-Z][a-zA-Z0-9+.-]*://\S*''');
final _reCampoSecreto = RegExp(r'(user(name)?|pass(word)?)\s*=\S*', caseSensitive: false);

/// Detalhe para o painel: até 300 caracteres, sem URL e sem os [segredos]
/// (servidor, usuário e senha da lista). O banco anula o campo inteiro se
/// achar `://`, `@` com `:`, `user=`, `pass=`…; por isso nem a URL mascarada
/// fica: vira `[url]`.
String mascararDetalhe(String texto, {Iterable<String> segredos = const []}) {
  var t = mascararTexto(texto);
  for (final s in segredos) {
    if (s.trim().length >= 3) t = t.replaceAll(s, '***');
  }
  t = t.replaceAll(_reUrl, '[url]').replaceAll(_reCampoSecreto, '[dado]').replaceAll('@', ' ');
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length <= 300 ? t : '${t.substring(0, 299)}…';
}

/// Lê e grava a fila (arquivo no aparelho; memória nos testes).
abstract class ArmazemFalhas {
  Future<String?> ler();
  Future<void> gravar(String conteudo);
}

class ArmazemFalhasMemoria implements ArmazemFalhas {
  String? conteudo;
  @override
  Future<String?> ler() async => conteudo;
  @override
  Future<void> gravar(String c) async => conteudo = c;
}

/// Sem login, sem rede ou erro do banco: a fila fica para a próxima vez.
class RpcIndisponivel implements Exception {
  const RpcIndisponivel(this.motivo);
  final String motivo;
  @override
  String toString() => 'RpcIndisponivel: $motivo';
}

/// Fila local das falhas (uma ocorrência por item) dos últimos 15 dias.
class FilaFalhas {
  FilaFalhas(this._armazem, {this.comConexao = envioConexaoLigado});
  final ArmazemFalhas _armazem;

  /// Envia também a causa provável e os travamentos.
  final bool comConexao;

  static const validade = Duration(days: 15);
  static const maxDiferentesPorDia = 50;
  static const maxItens = 200;
  static const tamanhoLote = 50;

  List<RegistroFalha>? _itens;

  Future<List<RegistroFalha>> itens() async {
    if (_itens != null) return _itens!;
    final lista = <RegistroFalha>[];
    try {
      final bruto = await _armazem.ler();
      for (final m in bruto == null || bruto.isEmpty ? const [] : jsonDecode(bruto) as List) {
        try {
          lista.add(RegistroFalha.deJson(Map<String, Object?>.from(m as Map)));
        } catch (_) {}
      }
    } catch (_) {}
    return _itens = lista;
  }

  Future<void> _salvar() async => _armazem.gravar(jsonEncode([for (final r in _itens!) r.paraRpc(comConexao: true)]));

  static String _dia(DateTime d) => d.toUtc().toIso8601String().substring(0, 10);
  static String _chave(RegistroFalha r) => '${_dia(r.ocorridoEm)}|${r.tipoConteudo}|${r.conteudoId}|${r.codigo}';

  /// Guarda a ocorrência. Não entra (devolve `false`) se a fila já tem 200
  /// itens ou se é a 51ª falha diferente (conteúdo + código) do dia.
  Future<bool> adicionar(RegistroFalha novo) async {
    final lista = await itens();
    _limpar(lista, novo.ocorridoEm);
    if (lista.length >= maxItens) return false;
    final dia = _dia(novo.ocorridoEm);
    final chave = _chave(novo);
    final doDia = {for (final r in lista) if (_dia(r.ocorridoEm) == dia) _chave(r)};
    if (!doDia.contains(chave) && doDia.length >= maxDiferentesPorDia) return false;
    lista.add(novo);
    await _salvar();
    return true;
  }

  void _limpar(List<RegistroFalha> lista, DateTime agora) =>
      lista.removeWhere((r) => agora.toUtc().difference(r.ocorridoEm) > validade);

  /// Apaga do aparelho o que tem mais de 15 dias.
  Future<void> limpar(DateTime agora) async {
    final lista = await itens();
    final antes = lista.length;
    _limpar(lista, agora);
    if (lista.length != antes) await _salvar();
  }

  /// Envia em lotes de até 50. Resposta com `ok: true` tira o lote inteiro da
  /// fila (até os descartados); erro ou resposta sem `ok` para e guarda o resto.
  /// Devolve quantos itens saíram da fila.
  Future<int> enviar(Future<Object?> Function(List<Map<String, Object?>> lote) rpc, {required DateTime agora}) async {
    await limpar(agora);
    final lista = await itens();
    var enviados = 0;
    while (lista.isNotEmpty) {
      final lote = lista.take(tamanhoLote).toList();
      Object? resposta;
      try {
        resposta = await rpc([for (final r in lote) r.paraRpc(comConexao: comConexao)]);
      } catch (_) {
        break;
      }
      if (resposta is! Map || resposta['ok'] != true) break;
      lista.removeRange(0, lote.length);
      enviados += lote.length;
      await _salvar();
    }
    return enviados;
  }
}
