import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../iptv/net/xtream_net.dart';
import '../local/armazenamento_seguro.dart';
import '../local/listas_store.dart';
import 'auth_repository.dart';

/// Endereço do painel (rotas `/api/app` e `/api/conexao`).
const urlPainel = 'https://admintv.vnexustec.com.br';

/// Erro das rotas do painel: [codigo] é o `erro` da resposta (contrato §9 e
/// §10) ou `sem_internet`. Nunca leva dados da lista.
class ErroPainel extends AppException {
  const ErroPainel(this.codigo, super.mensagem, {this.campo}) : super(detalhe: codigo);
  final String codigo;
  final String? campo;

  /// Falha passageira: o que está no aparelho continua valendo.
  bool get passageiro =>
      const {'sem_internet', 'indisponivel', 'sem_login', 'muitas_gravacoes'}.contains(codigo);
}

/// Chamada autenticada ao painel, com o token do Supabase e o id do aparelho.
/// Sem registro de URL, corpo ou cabeçalho em lugar nenhum.
class ClientePainel {
  ClientePainel({required this.token, required this.deviceId, Dio? dio, this.base = urlPainel})
    : _dio = dio ?? Dio(BaseOptions(connectTimeout: _limite, receiveTimeout: _limite, sendTimeout: _limite));

  static const _limite = Duration(seconds: 15);

  /// Token da sessão; com `renovar`, pede um novo ao Supabase.
  final Future<String?> Function({bool renovar}) token;
  final Future<String> Function() deviceId;
  final String base;
  final Dio _dio;

  /// Status e corpo da resposta. No `401`, renova o token e tenta mais uma vez.
  Future<({int status, Map<String, dynamic> corpo})> chamar(
    String metodo,
    String caminho, {
    Map<String, Object?>? corpo,
    CancelToken? cancelar,
  }) async {
    var r = await _uma(metodo, caminho, corpo, cancelar, renovar: false);
    if (r.status == 401) r = await _uma(metodo, caminho, corpo, cancelar, renovar: true);
    return r;
  }

  Future<({int status, Map<String, dynamic> corpo})> _uma(
    String metodo,
    String caminho,
    Map<String, Object?>? corpo,
    CancelToken? cancelar, {
    required bool renovar,
  }) async {
    try {
      final t = await token(renovar: renovar);
      if (t == null) return (status: 401, corpo: const <String, dynamic>{'erro': 'sem_login'});
      final r = await _dio.request<String>(
        '$base$caminho',
        data: corpo == null ? null : jsonEncode(corpo),
        cancelToken: cancelar,
        options: Options(
          method: metodo,
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          followRedirects: false, // o token só vai para o painel
          headers: {
            'Authorization': 'Bearer $t',
            'X-Device-Id': await deviceId(),
            if (corpo != null) 'Content-Type': 'application/json; charset=utf-8',
          },
        ),
      );
      Object? j;
      try {
        j = jsonDecode(r.data ?? '');
      } catch (_) {}
      return (status: r.statusCode ?? 0, corpo: j is Map<String, dynamic> ? j : const <String, dynamic>{});
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw const ErroPainel('sem_internet', 'Sem conexão com o servidor. Confira a sua internet e tente de novo.');
    }
  }
}

final clientePainelProvider = Provider<ClientePainel>((ref) {
  return ClientePainel(
    token: ({bool renovar = false}) async {
      final auth = ref.read(supabaseProvider)?.auth;
      final s = auth?.currentSession;
      if (auth == null || s == null) return null;
      if (!renovar && !s.isExpired) return s.accessToken;
      final r = await auth.refreshSession().timeout(const Duration(seconds: 15));
      return r.session?.accessToken;
    }.comoRede,
    deviceId: () => ref.read(deviceIdProvider.future),
  );
});

extension on Future<String?> Function({bool renovar}) {
  /// Falha ao renovar o token vira "sem internet": a sessão é assunto do acesso.
  Future<String?> Function({bool renovar}) get comoRede => ({bool renovar = false}) async {
    try {
      return await this(renovar: renovar);
    } catch (_) {
      throw const ErroPainel('sem_internet', 'Sem conexão com o servidor. Confira a sua internet e tente de novo.');
    }
  };
}

/// Lista da conta (`/api/app/lista`, contrato §10): uma por conta, id fixo.
class ListaContaApi {
  ListaContaApi(this._c);
  final ClientePainel _c;

  static const _rota = '/api/app/lista';

  /// A lista da conta, ou `null` quando a conta não tem lista (`sem_lista`).
  Future<ListaConfig?> ler() async {
    final r = await _c.chamar('GET', _rota);
    if (r.status == 200) {
      final l = ListaConfig.daConta(r.corpo);
      if (l == null) throw _erro(503, const {'erro': 'indisponivel'});
      return l;
    }
    if (r.status == 404 && r.corpo['erro'] == 'sem_lista') return null;
    throw _erro(r.status, r.corpo);
  }

  /// Grava [l] como a lista da conta. [versao] é o `atualizado_em` lido.
  Future<ListaConfig> gravar(ListaConfig l, {String? versao}) async {
    final dados = dadosParaConta(l);
    final nome = l.nome.trim();
    final r = await _c.chamar('PUT', _rota, corpo: {
      'nome': nome.length > 60 ? nome.substring(0, 60).trim() : nome,
      'tipo': l.tipo.name,
      'dados': dados,
      'se_atualizado_em': ?versao,
    });
    final id = r.corpo['id']?.toString();
    if (r.status != 200 || id == null) throw _erro(r.status, r.corpo);
    return l.naContaCom(id: id, versao: r.corpo['atualizado_em']?.toString());
  }

  /// Remove a lista do próprio cliente. Já não ter lista também é sucesso.
  Future<void> remover() async {
    final r = await _c.chamar('DELETE', _rota);
    if (r.status == 200 || (r.status == 404 && r.corpo['erro'] == 'sem_lista')) return;
    throw _erro(r.status, r.corpo);
  }

  /// Pede ao admin para remover a lista dele. `true` = pedido novo; `false` =
  /// já havia um aberto.
  Future<bool> pedirRemocao({required String plataforma, required String versaoApp}) async {
    String ate30(String s) => s.length > 30 ? s.substring(0, 30) : s;
    final r = await _c.chamar('POST', '$_rota/pedido-remocao', corpo: {
      'plataforma': ate30(plataforma),
      'versao_app': ate30(versaoApp),
    });
    if (r.status == 200) return r.corpo['pedido'] != 'ja_existia';
    throw _erro(r.status, r.corpo);
  }

  /// `dados` do contrato para cada tipo.
  static Map<String, String> dadosParaConta(ListaConfig l) {
    String url(String? v) {
      final t = v?.trim() ?? '';
      return t.isEmpty || t.contains('://') ? t : 'http://$t';
    }

    final epg = url(l.epgUrl);
    return {
      ...switch (l.tipo) {
        TipoLista.xtream => {
          'servidor': EntradaXtream.normalizarServidor(l.servidor ?? ''),
          'usuario': l.usuario?.trim() ?? '',
          'senha': l.senha?.trim() ?? '',
        },
        TipoLista.m3u => {'url': url(l.url)},
        TipoLista.mac => {'portal': url(l.url), 'mac': l.usuario?.trim() ?? ''},
        TipoLista.arquivo => throw const ErroPainel(
          'dados_invalidos',
          'Lista de arquivo fica só neste aparelho e não pode ser guardada na conta.',
          campo: 'tipo',
        ),
      },
      if (epg.isNotEmpty) 'epg': epg,
    };
  }

  static ErroPainel _erro(int status, Map<String, dynamic> corpo) {
    var codigo = corpo['erro']?.toString() ?? '';
    final campo = corpo['campo']?.toString();
    if (!_mensagens.containsKey(codigo)) codigo = status == 401 ? 'sem_login' : 'indisponivel';
    final msg = codigo == 'dados_invalidos' ? (_campos[campo] ?? _mensagens[codigo]!) : _mensagens[codigo]!;
    return ErroPainel(codigo, msg, campo: campo);
  }

  static const _mensagens = {
    'sem_login': 'Sua sessão terminou. Entre na conta de novo.',
    'aparelho_nao_registrado': 'Este aparelho não está conectado à sua conta. Saia e entre de novo.',
    'fora_das_vagas': 'Sua conta já usa todas as telas do plano. Desconecte um aparelho para usar a lista aqui.',
    'acesso_bloqueado': 'O acesso da sua conta não está liberado. Fale com o suporte.',
    'lista_do_admin': 'A lista da sua conta foi enviada pelo administrador. Para usar outra, peça a remoção dela.',
    'dados_invalidos': 'Confira os dados da lista e tente de novo.',
    'conflito': 'A lista foi alterada em outro aparelho. Confira os dados e tente de novo.',
    'muitas_gravacoes': 'Muitas alterações em pouco tempo. Tente de novo daqui a uma hora.',
    'muitos_pedidos': 'Você já fez vários pedidos hoje. Tente de novo amanhã.',
    'sem_lista': 'Sua conta não tem mais essa lista.',
    'nao_e_do_admin': 'Esta lista é sua: você mesmo pode remover.',
    'indisponivel': 'O servidor não respondeu agora. Tente de novo em alguns minutos.',
  };

  static const _campos = {
    'nome': 'O nome da lista precisa ter de 1 a 60 caracteres.',
    'servidor': 'Confira a URL do servidor. Ela começa com http:// ou https://.',
    'usuario': 'Confira o usuário da lista.',
    'senha': 'Confira a senha da lista.',
    'url': 'Confira a URL da lista. Ela começa com http:// ou https://.',
    'portal': 'Confira o endereço do portal.',
    'mac': 'Confira o endereço MAC.',
    'epg': 'Confira a URL do guia (EPG). Ela começa com http:// ou https://.',
  };
}

final listaContaApiProvider = Provider<ListaContaApi>((ref) => ListaContaApi(ref.watch(clientePainelProvider)));
