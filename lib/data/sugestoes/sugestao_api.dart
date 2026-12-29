import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase/lista_conta_api.dart';

/// Envio de "Enviar sugestão ou problema" (APP-11, contrato §11:
/// `POST /api/app/sugestao`). Vai só o texto da pessoa, a plataforma e a versão;
/// nada da lista. Sem fila e sem reenvio: se a resposta se perdeu, a sugestão
/// pode já estar gravada.
class SugestaoApi {
  SugestaoApi(this._c);
  final ClientePainel _c;

  static const limite = 1000;

  /// Tamanho como o servidor conta: caracteres Unicode, sem os espaços das
  /// pontas e com `\r\n` valendo um.
  static int tamanho(String texto) => _limpo(texto).runes.length;

  static String _limpo(String t) => t.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();

  /// Envia uma vez. `true` = o servidor trocou por `[removido]` um trecho que
  /// parecia endereço ou senha.
  Future<bool> enviar(String texto, {required String plataforma, required String versaoApp}) async {
    final t = _limpo(texto);
    if (t.isEmpty) throw _erro('texto_vazio');
    if (t.runes.length > limite) throw _erro('texto_longo');
    String ate20(String s) => s.length > 20 ? s.substring(0, 20) : s;
    final r = await _c.chamar('POST', '/api/app/sugestao', corpo: {
      'texto': t,
      'plataforma': ate20(plataforma),
      'versao_app': ate20(versaoApp),
    }).onError<ErroPainel>((_, _) => throw _erro('sem_internet'));
    if (r.status == 200 && r.corpo['ok'] == true) return r.corpo['removeu_dados'] == true;
    throw _erro(r.corpo['erro']?.toString() ?? (r.status == 401 ? 'sem_login' : ''));
  }

  static ErroPainel _erro(String codigo) {
    final c = _mensagens.containsKey(codigo) ? codigo : 'indisponivel';
    return ErroPainel(c, _mensagens[c]!);
  }

  static const _mensagens = {
    'texto_vazio': 'Escreva a sua sugestão ou o problema antes de enviar.',
    'texto_longo': 'O texto passou de $limite caracteres. Encurte um pouco e envie de novo.',
    'dados_invalidos': 'Não foi possível enviar este texto. Confira e tente de novo.',
    'sem_login': 'Sua sessão terminou. Entre na conta de novo para enviar.',
    'conta_pendente': 'Sua conta ainda não foi aprovada. Depois da aprovação você já pode enviar.',
    'limite_diario': 'Você já enviou 10 mensagens hoje. Tente de novo amanhã.',
    'indisponivel': 'O servidor não respondeu agora. Tente de novo em alguns minutos.',
    'sem_internet': 'Não foi possível confirmar o envio. Confira a sua internet antes de tentar de novo.',
  };
}

final sugestaoApiProvider = Provider<SugestaoApi>((ref) => SugestaoApi(ref.watch(clientePainelProvider)));
