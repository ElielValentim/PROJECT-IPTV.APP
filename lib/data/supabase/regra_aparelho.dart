import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'modelos_acesso.dart';

/// Quando o app registra o aparelho e quando entende que ele foi removido
/// (PROMPT K, item 3). Sem provedores, para testar.
class RegraAparelho {
  const RegraAparelho._();

  /// Pode inserir a linha em `aparelhos`? Só logo depois de um login, ou
  /// enquanto este aparelho ainda não foi visto registrado para este usuário
  /// (primeira entrada, limite de telas, quem veio de uma versão antiga).
  /// Depois de registrado, o app só atualiza: nunca recria uma linha removida.
  static bool podeInserir({required String uid, String? registradoPara, bool loginPendente = false}) =>
      loginPendente || registradoPara != uid;

  /// O aparelho já esteve registrado para este usuário e o servidor diz que
  /// não está mais: foi desconectado (pelo cliente em outro aparelho ou pelo
  /// admin). É logout.
  static bool foiRemovido({
    required String uid,
    String? registradoPara,
    required bool aparelhoRegistrado,
    bool loginPendente = false,
  }) =>
      !loginPendente && registradoPara == uid && !aparelhoRegistrado;

  /// UPDATE do tempo real em `aparelhos` muda algo que o app usa? O servidor
  /// manda a linha nova sem a antiga, então a comparação é com a última resposta
  /// do `verificar_acesso`. Último acesso, versão e "assistindo" não contam: cada
  /// verificação gravava, a gravação gerava um evento e o evento verificava (APP-20).
  static bool updateImporta(Map<String, dynamic> novo, List<AparelhoInfo> conhecidos) {
    if (novo['id'] == null || !novo.containsKey('ativo')) return true;
    final n = AparelhoInfo.fromMap(novo);
    for (final a in conhecidos) {
      if (a.id == n.id) return a.ativo != n.ativo || a.nome != n.nome || a.plataforma != n.plataforma || a.modelo != n.modelo;
    }
    return true;
  }

  /// DELETE do tempo real em `aparelhos` é deste aparelho? Sem `REPLICA IDENTITY
  /// FULL` o registro antigo traz só o `id`; com ela, traz também o `device_id`.
  static bool deleteEhDeste(Map<String, dynamic> antigo, {String? meuAparelhoId, required String deviceId}) {
    final id = antigo['id']?.toString();
    final dev = antigo['device_id']?.toString();
    if (meuAparelhoId != null && id != null && id == meuAparelhoId) return true;
    return dev != null && dev.isNotEmpty && dev == deviceId;
  }

  /// Erro do PostgREST de função que não existe (a RPC ainda não foi criada).
  static bool funcaoInexistente(String? codigo, String mensagem) {
    final m = mensagem.toLowerCase();
    return codigo == 'PGRST202' || codigo == '42883' || m.contains('could not find the function') || (m.contains('function') && m.contains('does not exist'));
  }

  /// O botão "Desconectar" pode aparecer? Só quando o `verificar_acesso` traz o
  /// `id` de cada aparelho (contrato do painel, prompt 10 dele): é sinal de que
  /// a RPC `remover_aparelho` também existe.
  static bool remocaoDisponivel(InfoAcesso? info) =>
      info != null && info.aparelhos.isNotEmpty && info.aparelhos.every((a) => a.id != null);
}

/// Resultado do registro deste aparelho.
class ResultadoRegistro {
  const ResultadoRegistro({this.aparelhoId, this.limite = false, this.motivo, this.viaRpc = false});

  /// `aparelhos.id` deste aparelho, quando o servidor devolveu.
  final String? aparelhoId;

  /// Sem vaga: `permitido: false` ou `motivo: 'limite_aparelhos'`. O app segue
  /// para a tela de limite de telas pelo `verificar_acesso`, como já fazia.
  final bool limite;

  /// `motivo` de uma resposta `ok: false` da RPC.
  final String? motivo;
  final bool viaRpc;
}

/// Registro do aparelho pelo contrato do painel (PROMPT K2):
/// `registrar_aparelho` quando a RPC existe; até lá, update + insert direto.
/// A RPC só é chamada quando o app pode inserir ([RegraAparelho.podeInserir]);
/// nas verificações comuns o app só atualiza `nome`, `ultimo_acesso` e
/// `versao_app` direto (o trigger `proteger_aparelho` deixa).
class RegistroAparelho {
  /// `null` = ainda não sabe; `false` = o banco não tem a RPC (`PGRST202`).
  bool? rpcExiste;

  Future<ResultadoRegistro> registrar({
    required bool podeInserir,
    required Future<Object?> Function() rpc,
    required Future<String?> Function({required bool inserir}) direto,
  }) async {
    if (!podeInserir) return ResultadoRegistro(aparelhoId: await direto(inserir: false));
    if (rpcExiste != false) {
      try {
        final r = await rpc();
        rpcExiste = true;
        return interpretar(r);
      } on PostgrestException catch (e) {
        if (!RegraAparelho.funcaoInexistente(e.code, e.message)) rethrow;
        rpcExiste = false;
      }
    }
    return ResultadoRegistro(aparelhoId: await direto(inserir: true));
  }

  /// Lê `{ ok, aparelho_id, permitido, telas_permitidas, aparelhos_ativos }`
  /// ou `{ ok: false, motivo }`.
  static ResultadoRegistro interpretar(Object? r) {
    final m = r is Map ? r : const {};
    final ok = m['ok'] == true;
    final motivo = m['motivo']?.toString();
    final id = m['aparelho_id']?.toString();
    return ResultadoRegistro(
      aparelhoId: ok && id != null && id.isNotEmpty ? id : null,
      limite: motivo == 'limite_aparelhos' || (ok && m['permitido'] == false),
      motivo: ok ? null : motivo,
      viaRpc: true,
    );
  }
}
