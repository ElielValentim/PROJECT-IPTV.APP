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
}
