import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../features/player/diagnostico_player.dart';
import 'classificacao_falha.dart';

/// Um registro de falha de reprodução (só falhas; o que funciona não gera nada).
/// Nada sensível: sem URL, servidor, usuário ou senha da lista.
class RegistroFalha {
  RegistroFalha({
    String? id,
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
    required this.aparelhoId,
    this.repeticoes = 1,
    this.enviadoRepeticoes = 0,
  }) : id = id ?? const Uuid().v4();

  /// Gerado no aparelho: a RPC usa para não duplicar (reenvio atualiza `repeticoes`).
  final String id;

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
  final String buildApp;

  /// `android` ou `firetv`.
  final String plataforma;
  final String modeloAparelho;
  final String versaoAndroid;
  final String aparelhoId;
  int repeticoes;

  /// Quantas repetições o painel já conhece (0 = nunca enviado).
  int enviadoRepeticoes;

  bool get pendente => enviadoRepeticoes != repeticoes;

  /// Dados da RPC `registrar_falha_reproducao(dados jsonb)` (pedido nº 3).
  Map<String, Object?> paraRpc() => {
        'id': id,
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
        'repeticoes': repeticoes,
        'versao_app': versaoApp,
        'build_app': buildApp,
        'plataforma': plataforma,
        'modelo_aparelho': modeloAparelho,
        'versao_android': versaoAndroid,
        'aparelho_id': aparelhoId,
      };

  Map<String, Object?> paraJson() => {...paraRpc(), 'enviado_repeticoes': enviadoRepeticoes};

  static RegistroFalha deJson(Map<String, Object?> m) => RegistroFalha(
        id: m['id'] as String?,
        ocorridoEm: DateTime.parse(m['ocorrido_em']! as String).toUtc(),
        categoria: CategoriaFalha.values.firstWhere((c) => c.name == m['categoria'], orElse: () => CategoriaFalha.indeterminado),
        codigo: (m['codigo'] as String?) ?? 'desconhecido',
        detalhe: (m['detalhe'] as String?) ?? '',
        tipoConteudo: (m['tipo_conteudo'] as String?) ?? '',
        titulo: (m['titulo'] as String?) ?? '',
        conteudoId: (m['conteudo_id'] as String?) ?? '',
        extensao: m['extensao'] as String?,
        codecVideo: m['codec_video'] as String?,
        codecAudio: m['codec_audio'] as String?,
        tentativas: (m['tentativas'] as num?)?.toInt() ?? 0,
        versaoApp: (m['versao_app'] as String?) ?? '',
        buildApp: (m['build_app'] as String?) ?? '',
        plataforma: (m['plataforma'] as String?) ?? 'android',
        modeloAparelho: (m['modelo_aparelho'] as String?) ?? '',
        versaoAndroid: (m['versao_android'] as String?) ?? '',
        aparelhoId: (m['aparelho_id'] as String?) ?? '',
        repeticoes: (m['repeticoes'] as num?)?.toInt() ?? 1,
        enviadoRepeticoes: (m['enviado_repeticoes'] as num?)?.toInt() ?? 0,
      );
}

/// Detalhe para o painel: até 300 caracteres, sem URL e sem os [segredos]
/// (servidor, usuário e senha da lista).
String mascararDetalhe(String texto, {Iterable<String> segredos = const []}) {
  var t = mascararTexto(texto);
  for (final s in segredos) {
    if (s.trim().length >= 3) t = t.replaceAll(s, '***');
  }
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

/// A RPC ainda não existe no banco (pedido nº 3) ou falhou: fica na fila.
class RpcIndisponivel implements Exception {
  const RpcIndisponivel(this.motivo);
  final String motivo;
  @override
  String toString() => 'RpcIndisponivel: $motivo';
}

/// Fila local das falhas dos últimos 15 dias.
class FilaFalhas {
  FilaFalhas(this._armazem);
  final ArmazemFalhas _armazem;

  static const validade = Duration(days: 15);
  static const maxPorDia = 50;

  List<RegistroFalha>? _itens;

  Future<List<RegistroFalha>> itens() async {
    if (_itens != null) return _itens!;
    try {
      final bruto = await _armazem.ler();
      final lista = bruto == null || bruto.isEmpty ? const [] : jsonDecode(bruto) as List;
      _itens = [for (final m in lista) RegistroFalha.deJson(Map<String, Object?>.from(m as Map))];
    } catch (_) {
      _itens = [];
    }
    return _itens!;
  }

  Future<void> _salvar() async => _armazem.gravar(jsonEncode([for (final r in _itens!) r.paraJson()]));

  static String _dia(DateTime d) => d.toUtc().toIso8601String().substring(0, 10);

  /// Junta repetições: mesmo conteúdo + mesmo código no mesmo dia vira um registro
  /// com contador. Falha de **internet** conta por código no dia, não por conteúdo
  /// (trocar de canal sem rede não gera um registro por canal). No máximo 50
  /// registros novos por dia. Devolve `false` quando descartou pelo limite.
  Future<bool> adicionar(RegistroFalha novo) async {
    final lista = await itens();
    _limpar(lista, novo.ocorridoEm);
    final dia = _dia(novo.ocorridoEm);
    final internet = novo.categoria == CategoriaFalha.internet;
    for (final r in lista) {
      if (_dia(r.ocorridoEm) != dia || r.codigo != novo.codigo || r.categoria != novo.categoria) continue;
      if (internet || (r.conteudoId == novo.conteudoId && r.tipoConteudo == novo.tipoConteudo)) {
        r.repeticoes++;
        await _salvar();
        return true;
      }
    }
    if (lista.where((r) => _dia(r.ocorridoEm) == dia).length >= maxPorDia) return false;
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

  /// Envia os pendentes pela [rpc]. Se ela não existir ou falhar, para e guarda
  /// tudo para a próxima vez. Devolve quantos foram enviados.
  Future<int> enviar(Future<void> Function(Map<String, Object?> dados) rpc, {required DateTime agora}) async {
    await limpar(agora);
    var enviados = 0;
    for (final r in List.of(await itens())) {
      if (!r.pendente) continue;
      try {
        await rpc(r.paraRpc());
      } catch (_) {
        break;
      }
      r.enviadoRepeticoes = r.repeticoes;
      enviados++;
    }
    if (enviados > 0) await _salvar();
    return enviados;
  }
}
