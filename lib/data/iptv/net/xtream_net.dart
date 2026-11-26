import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../../../core/errors.dart';
import 'analise_resposta.dart';
import 'http_lista.dart';

/// Erro de lista com mensagem em pt-BR e o código técnico (vai embaixo, pequeno).
class ErroLista extends AppException {
  const ErroLista(super.mensagem, {required this.codigo, this.podeTentarOutroUa = false})
    : super(detalhe: codigo);

  /// Código técnico curto (ex.: `INVALID_CREDENTIALS`, `DNS`, `HTTP_403`).
  final String codigo;

  /// Outro User-Agent pode resolver (bloqueio por app, corpo vazio, Cloudflare).
  final bool podeTentarOutroUa;

  @override
  String toString() => '$mensagem [$codigo]';
}

/// Servidor, usuário e senha já limpos.
class EntradaXtream {
  const EntradaXtream({required this.servidor, required this.usuario, required this.senha});

  final String servidor;
  final String usuario;
  final String senha;

  /// Remove espaços, `http://` faltando, `/player_api.php`, `/get.php`, `/c/`,
  /// `/index.php`, barras finais e query strings. Se o servidor for uma URL
  /// `get.php?username=..&password=..`, usuário e senha vêm dela quando os
  /// campos estiverem vazios.
  factory EntradaXtream.interpretar({
    required String servidor,
    required String usuario,
    required String senha,
  }) {
    final daUrl = extrairDeUrl(servidor);
    var u = usuario.trim();
    var s = senha.trim();
    if (daUrl != null) {
      if (u.isEmpty) u = daUrl.usuario;
      if (s.isEmpty) s = daUrl.senha;
    }
    return EntradaXtream(servidor: normalizarServidor(servidor), usuario: u, senha: s);
  }

  /// Detecta uma URL de Xtream (`get.php` / `player_api.php` com username e password).
  static EntradaXtream? extrairDeUrl(String texto) {
    final t = texto.trim();
    if (t.isEmpty) return null;
    final uri = Uri.tryParse(t.contains('://') ? t : 'http://$t');
    if (uri == null || uri.host.isEmpty) return null;
    final q = uri.queryParameters;
    final u = q['username']?.trim();
    final p = q['password']?.trim();
    if (u == null || u.isEmpty || p == null || p.isEmpty) return null;
    final caminho = uri.path.toLowerCase();
    if (!(caminho.endsWith('get.php') || caminho.endsWith('player_api.php') ||
        caminho.endsWith('xmltv.php') || caminho.endsWith('panel_api.php'))) {
      return null;
    }
    return EntradaXtream(servidor: normalizarServidor(t), usuario: u, senha: p);
  }

  static String normalizarServidor(String s) {
    var v = s.trim().replaceAll(RegExp(r'\s'), '');
    if (v.isEmpty) return v;
    if (!v.contains('://')) v = 'http://$v';
    final uri = Uri.tryParse(v);
    if (uri == null || uri.host.isEmpty) {
      return v.split('?').first.replaceAll(RegExp(r'/+$'), '');
    }
    var caminho = uri.path;
    for (final sufixo in [
      'player_api.php',
      'get.php',
      'xmltv.php',
      'panel_api.php',
      'index.php',
      '/c/',
      '/live/',
      '/movie/',
      '/series/',
    ]) {
      final i = caminho.toLowerCase().indexOf(sufixo);
      if (i >= 0) caminho = caminho.substring(0, i);
    }
    if (caminho.toLowerCase().endsWith('/c')) caminho = caminho.substring(0, caminho.length - 2);
    caminho = caminho.replaceAll(RegExp(r'/+$'), '');
    final esquema = uri.scheme.toLowerCase() == 'https' ? 'https' : 'http';
    final porta = uri.hasPort ? ':${uri.port}' : '';
    return '$esquema://${uri.host.toLowerCase()}$porta$caminho';
  }
}

/// Dados da conta do provedor.
class ContaProvedor {
  const ContaProvedor({
    required this.status,
    this.expiraEm,
    this.maxConexoes,
    this.conexoesAtivas,
    this.teste = false,
  });

  final String status;
  final DateTime? expiraEm;
  final int? maxConexoes;
  final int? conexoesAtivas;
  final bool teste;

  bool get emUsoNoLimite =>
      maxConexoes != null && maxConexoes! > 0 && conexoesAtivas != null && conexoesAtivas! >= maxConexoes!;
}

/// Sessão aberta: base final (depois de redirecionamentos) e o User-Agent que funcionou.
class SessaoXtream {
  const SessaoXtream({
    required this.base,
    required this.usuario,
    required this.senha,
    required this.userAgent,
    this.baseServidorInfo,
  });

  /// Ex.: `http://servidor.com:8080` (sem barra final).
  final String base;
  final String usuario;
  final String senha;

  /// `''` = sem User-Agent.
  final String userAgent;

  /// Base montada com `server_info` (url/porta/protocolo), quando diferente.
  final String? baseServidorInfo;

  Uri api([Map<String, String> extra = const {}]) => Uri.parse('$base/player_api.php').replace(
    queryParameters: {'username': usuario, 'password': senha, ...extra},
  );
}

class ResultadoLogin {
  const ResultadoLogin({required this.sessao, required this.conta, this.aviso, this.passos = const []});
  final SessaoXtream sessao;
  final ContaProvedor conta;

  /// Ex.: conta já em uso no limite de conexões.
  final String? aviso;

  /// O que foi tentado (para o diagnóstico).
  final List<String> passos;
}

/// Cliente Xtream/XUI.one robusto (o mesmo no app e no script de diagnóstico).
class XtreamNet {
  XtreamNet({ClienteHttpLista? http, required this.versaoApp, this.userAgentConfigurado})
    : http = http ?? ClienteHttpLista();

  final ClienteHttpLista http;
  final String versaoApp;

  /// UA escolhido pelo usuário (lista ou configurações). Vazio = automático.
  final String? userAgentConfigurado;

  /// Faz login tentando os User-Agents em ordem até um funcionar.
  ///
  /// [uaPreferido]: o UA que já funcionou antes com esta lista (testado primeiro).
  Future<ResultadoLogin> conectar(
    EntradaXtream e, {
    String? uaPreferido,
    void Function(String passo)? registrar,
  }) async {
    final passos = <String>[];
    void log(String s) {
      final t = mascarar(s, usuario: e.usuario, senha: e.senha);
      passos.add(t);
      registrar?.call(t);
    }

    if (e.servidor.isEmpty) {
      throw const ErroLista('Informe o endereço do servidor.', codigo: 'SEM_SERVIDOR');
    }
    if (e.usuario.isEmpty || e.senha.isEmpty) {
      throw const ErroLista('Usuário ou senha não foram preenchidos.', codigo: 'NO_CREDENTIALS');
    }
    final base = Uri.tryParse(e.servidor);
    if (base == null || base.host.isEmpty) {
      throw const ErroLista('O endereço do servidor é inválido.', codigo: 'URL_INVALIDA');
    }

    final ordem = <String>[];
    if (uaPreferido != null) ordem.add(uaPreferido);
    for (final ua in UserAgents.ordem(versaoApp: versaoApp, configurado: userAgentConfigurado)) {
      if (!ordem.contains(ua)) ordem.add(ua);
    }

    ErroLista? ultimo;
    var vazios = 0;
    var tentativas = 0;
    for (final ua in ordem) {
      tentativas++;
      final url = Uri.parse('${e.servidor}/player_api.php').replace(
        queryParameters: {'username': e.usuario, 'password': e.senha},
      );
      RespostaHttp r;
      try {
        r = await _comNovasTentativas(
          () => http.get(url, userAgent: ua, timeoutResposta: const Duration(seconds: 30)),
        );
      } on FalhaRede catch (f) {
        log('❌ ${UserAgents.rotulo(ua)}: ${f.tipo.name} (${f.detalhe})');
        final erro = erroDeRede(f);
        // Queda de conexão pode ser bloqueio por app; o resto não depende do UA.
        if (f.tipo != TipoFalhaRede.quedaConexao) throw erro;
        ultimo = erro;
        continue;
      }
      final a = analisarCorpo(r.bytes, cabecalhos: r.cabecalhos);
      final redir = r.redirecionamentos.isEmpty
          ? ''
          : ' • ${r.redirecionamentos.length} redirecionamento(s) → ${r.urlFinal.replace(query: '')}';
      log('${UserAgents.rotulo(ua)}: HTTP ${r.status} • ${a.tipo.name}${a.codigo != null ? ' ${a.codigo}' : ''}'
          ' • ${r.bytes.length} bytes • ${r.tempo.inMilliseconds} ms$redir');

      try {
        final conta = validarLogin(a, status: r.status);
        final baseFinal = _baseDe(r.urlFinal);
        final sessao = SessaoXtream(
          base: baseFinal,
          usuario: e.usuario,
          senha: e.senha,
          userAgent: ua,
          baseServidorInfo: _baseServerInfo(a.json, baseFinal),
        );
        final aviso = conta.emUsoNoLimite
            ? 'Sua conta do provedor já está em uso em outro aparelho '
                  '(${conta.conexoesAtivas}/${conta.maxConexoes} conexões). '
                  'Feche o outro app ou aguarde um minuto.'
            : null;
        log('✅ Login aceito com ${UserAgents.rotulo(ua)}');
        return ResultadoLogin(sessao: sessao, conta: conta, aviso: aviso, passos: passos);
      } on ErroLista catch (err) {
        ultimo = err;
        if (a.tipo == TipoCorpo.vazio) vazios++;
        if (!err.podeTentarOutroUa) rethrow;
      }
      // Pausa curta: painéis XUI têm proteção contra flood.
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (vazios == tentativas) {
      throw const ErroLista(
        'Usuário ou senha recusados pelo servidor (ele respondeu vazio para todos os aplicativos testados).',
        codigo: 'EMPTY_BODY',
      );
    }
    throw ultimo ?? const ErroLista('Não foi possível conectar ao servidor.', codigo: 'DESCONHECIDO');
  }

  /// Baixa uma ação pequena (categorias, info) e devolve o JSON.
  Future<Object?> acaoParaJson(SessaoXtream s, String acao, [Map<String, String> extra = const {}]) async {
    final r = await _comNovasTentativas(
      () => http.get(
        s.api({'action': acao, ...extra}),
        userAgent: s.userAgent,
        timeoutResposta: const Duration(seconds: 60),
        timeoutInatividade: const Duration(seconds: 60),
      ),
      repetirSeIncompleta: true,
    );
    final a = analisarCorpo(r.bytes, cabecalhos: r.cabecalhos);
    return _exigirJson(a, r.status);
  }

  /// Baixa uma ação grande (get_live_streams, get_vod_streams, get_series) em
  /// fluxo para um arquivo e converte em outro Isolate com [mapear].
  Future<T> acaoMapeada<T>(
    SessaoXtream s,
    String acao,
    T Function(Object? json) mapear, {
    Directory? pastaTemp,
  }) async {
    final dir = pastaTemp ?? Directory.systemTemp;
    final arq = '${dir.path}${Platform.pathSeparator}xt_${acao}_${DateTime.now().microsecondsSinceEpoch}.json';
    try {
      final r = await _comNovasTentativas(
        () => http.get(
          s.api({'action': acao}),
          userAgent: s.userAgent,
          timeoutResposta: const Duration(seconds: 90),
          timeoutInatividade: const Duration(seconds: 60),
          destino: arq,
        ),
        repetirSeIncompleta: true,
      );
      final status = r.status;
      return await Isolate.run(() {
        final bytes = File(arq).readAsBytesSync();
        final a = analisarCorpo(bytes);
        return mapear(_exigirJson(a, status));
      });
    } finally {
      try {
        File(arq).deleteSync();
      } catch (_) {}
    }
  }

  // -------------------------------------------------------------------------

  static String _baseDe(Uri u) {
    var caminho = u.path;
    final i = caminho.toLowerCase().indexOf('player_api.php');
    if (i >= 0) caminho = caminho.substring(0, i);
    caminho = caminho.replaceAll(RegExp(r'/+$'), '');
    final porta = u.hasPort ? ':${u.port}' : '';
    return '${u.scheme}://${u.host}$porta$caminho';
  }

  static String? _baseServerInfo(Object? json, String baseFinal) {
    if (json is! Map) return null;
    final si = json['server_info'];
    if (si is! Map) return null;
    final host = '${si['url'] ?? ''}'.trim();
    if (host.isEmpty) return null;
    final proto = '${si['server_protocol'] ?? 'http'}'.trim().toLowerCase() == 'https' ? 'https' : 'http';
    final porta = '${proto == 'https' ? si['https_port'] ?? '' : si['port'] ?? ''}'.trim();
    final padrao = proto == 'https' ? '443' : '80';
    final b = '$proto://$host${porta.isEmpty || porta == padrao ? '' : ':$porta'}';
    return b == baseFinal ? null : b;
  }

  /// Repete em quedas de conexão (até 3 novas tentativas, espera crescente).
  static Future<RespostaHttp> _comNovasTentativas(
    Future<RespostaHttp> Function() f, {
    bool repetirSeIncompleta = false,
  }) async {
    for (var tentativa = 0; ; tentativa++) {
      try {
        final r = await f();
        if (repetirSeIncompleta && r.incompleta && tentativa < 3) {
          await Future<void>.delayed(Duration(seconds: 1 << tentativa));
          continue;
        }
        return r;
      } on FalhaRede catch (e) {
        final repetir = e.tipo == TipoFalhaRede.quedaConexao || e.tipo == TipoFalhaRede.timeout;
        if (!repetir || tentativa >= 3) rethrow;
        await Future<void>.delayed(Duration(seconds: 1 << tentativa));
      }
    }
  }
}

/// Confere a resposta do `player_api.php` sem action.
ContaProvedor validarLogin(AnaliseCorpo a, {int status = 200}) {
  if (a.tipo != TipoCorpo.json) throw erroDoCorpo(a, status);
  final j = a.json;
  if (j is! Map || j['user_info'] is! Map) {
    if (j is Map && (j['user_info'] == null) && status == 200 && j.isEmpty) {
      throw const ErroLista('Usuário ou senha incorretos. Confira com seu provedor.', codigo: 'AUTH_0');
    }
    throw const ErroLista(
      'O endereço respondeu, mas não como um servidor Xtream. Confira o servidor.',
      codigo: 'SEM_USER_INFO',
    );
  }
  final ui = Map<String, dynamic>.from(j['user_info'] as Map);
  final auth = int.tryParse('${ui['auth'] ?? ''}'.trim());
  if (auth == null || auth == 0) {
    throw const ErroLista('Usuário ou senha incorretos. Confira com seu provedor.', codigo: 'AUTH_0');
  }
  final st = '${ui['status'] ?? 'Active'}'.trim();
  final expN = int.tryParse('${ui['exp_date'] ?? ''}'.trim());
  final exp = expN == null || expN == 0 ? null : DateTime.fromMillisecondsSinceEpoch(expN * 1000, isUtc: true);
  final conta = ContaProvedor(
    status: st,
    expiraEm: exp,
    maxConexoes: int.tryParse('${ui['max_connections'] ?? ''}'.trim()),
    conexoesAtivas: int.tryParse('${ui['active_cons'] ?? ''}'.trim()),
    teste: '${ui['is_trial']}' == '1',
  );
  final s = st.toLowerCase();
  final data = exp == null ? '' : ' (vencimento: ${_data(exp)})';
  if (s == 'expired') {
    throw ErroLista('Sua assinatura do provedor está vencida$data. Fale com o seu provedor.', codigo: 'EXPIRED');
  }
  if (s == 'banned') {
    throw ErroLista('Sua assinatura do provedor está bloqueada$data. Fale com o seu provedor.', codigo: 'BANNED');
  }
  if (s == 'disabled') {
    throw ErroLista('Sua assinatura do provedor está desativada$data. Fale com o seu provedor.', codigo: 'DISABLED');
  }
  return conta;
}

String _data(DateTime d) {
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
}

Object? _exigirJson(AnaliseCorpo a, int status) {
  if (a.tipo == TipoCorpo.json) return a.json;
  throw erroDoCorpo(a, status);
}

/// Mensagem para um corpo que não é o JSON esperado.
ErroLista erroDoCorpo(AnaliseCorpo a, int status) {
  switch (a.tipo) {
    case TipoCorpo.xuiDebug:
      return erroDoCodigoPainel(a.codigo ?? 'XUI_DESCONHECIDO', a.descricao);
    case TipoCorpo.cloudflare:
      return ErroLista(
        'A proteção do servidor (Cloudflare) bloqueou o app.',
        codigo: a.codigo ?? 'CLOUDFLARE',
        podeTentarOutroUa: true,
      );
    case TipoCorpo.vazio:
      if (status == 401 || status == 403) {
        return ErroLista(
          'O servidor recusou o acesso (HTTP $status).',
          codigo: 'HTTP_$status',
          podeTentarOutroUa: true,
        );
      }
      if (status == 404) {
        return const ErroLista('Endereço não encontrado no servidor. Confira o servidor.', codigo: 'HTTP_404');
      }
      return ErroLista(
        'O servidor respondeu vazio (comum com usuário/senha errados ou app bloqueado).',
        codigo: status == 200 ? 'EMPTY_BODY' : 'HTTP_$status',
        podeTentarOutroUa: true,
      );
    case TipoCorpo.html:
      if (a.codigo != null) return erroDoCodigoPainel(a.codigo!, a.descricao);
      if (status == 401 || status == 403) {
        return ErroLista('O servidor recusou o acesso (HTTP $status).', codigo: 'HTTP_$status', podeTentarOutroUa: true);
      }
      if (status == 404) {
        return const ErroLista('Endereço não encontrado no servidor. Confira o servidor.', codigo: 'HTTP_404');
      }
      if (status >= 500) {
        return ErroLista('O servidor do provedor está com problemas agora (HTTP $status). Tente mais tarde.',
            codigo: 'HTTP_$status');
      }
      final t = a.titulo == null || a.titulo!.isEmpty ? '' : ' (página: "${a.titulo}")';
      return ErroLista('O endereço não é de um servidor de listas$t. Confira o servidor.', codigo: 'HTML_$status');
    case TipoCorpo.m3u:
      return const ErroLista(
        'O endereço respondeu uma lista M3U, não a API Xtream. Use o tipo "URL M3U".',
        codigo: 'M3U_NA_API',
      );
    case TipoCorpo.xml:
    case TipoCorpo.outro:
      return ErroLista('O servidor enviou uma resposta inesperada (HTTP $status).', codigo: 'FORMATO_$status');
    case TipoCorpo.json:
      final j = a.json;
      if (j is Map) {
        final cod = '${j['error'] ?? j['message'] ?? j['status'] ?? ''}'.trim();
        if (RegExp(r'^[A-Z0-9_]{3,}$').hasMatch(cod)) return erroDoCodigoPainel(cod, null);
      }
      return ErroLista('O servidor enviou dados em formato inesperado.', codigo: 'JSON_$status');
  }
}

/// Códigos do XUI.one / Xtream UI (tabela 2.6 do prompt).
ErroLista erroDoCodigoPainel(String codigo, [String? descricao]) {
  final c = codigo.toUpperCase();
  final d = descricao == null || descricao.isEmpty ? '' : ' Servidor: "$descricao".';
  if (c.contains('INVALID_CREDENTIALS') || c.contains('INVALID_LOGIN') || c == 'AUTH_FAILED' ||
      c.contains('WRONG_PASSWORD') || c.contains('INVALID_USER')) {
    return ErroLista('Usuário ou senha incorretos. Confira com seu provedor.$d', codigo: c);
  }
  if (c.contains('NO_CREDENTIALS') || c.contains('MISSING')) {
    return ErroLista('Usuário ou senha não foram enviados.$d', codigo: c);
  }
  if (c.contains('EXPIRED')) {
    return ErroLista('Sua assinatura do provedor está vencida. Fale com o seu provedor.$d', codigo: c);
  }
  if (c.contains('BANNED') || c.contains('DISABLED') || c.contains('BLOCKED_LINE') || c.contains('LINE_')) {
    return ErroLista('Sua assinatura do provedor está bloqueada ou desativada.$d', codigo: c);
  }
  if (c.contains('USER_AGENT') || c.contains('_UA')) {
    return ErroLista(
      'O provedor bloqueou este aplicativo (User-Agent). Escolha outro User-Agent na lista ou fale com o provedor.$d',
      codigo: c,
      podeTentarOutroUa: true,
    );
  }
  if (c.contains('ASN') || c.contains('ISP')) {
    return ErroLista('O provedor bloqueou a sua operadora de internet (ISP/ASN). Teste em outra rede (Wi-Fi/4G).$d',
        codigo: c);
  }
  if (c.contains('COUNTRY') || c.contains('GEO')) {
    return ErroLista('O provedor bloqueou conexões do seu país/região.$d', codigo: c);
  }
  if (c.contains('IP') || c.contains('FLOOD') || c.contains('BRUTE')) {
    return ErroLista(
      'O provedor bloqueou o seu IP (bloqueio de IP ou excesso de tentativas). '
      'Aguarde alguns minutos ou teste em outra rede (Wi-Fi/4G).$d',
      codigo: c,
    );
  }
  if (c.contains('CONNECTION') || c.contains('MAX_')) {
    return ErroLista('A conta do provedor atingiu o limite de conexões. Feche o outro app ou aguarde um minuto.$d',
        codigo: c);
  }
  if (c.contains('RESTREAM') || c.contains('DEVICE') || c.contains('MAG') || c.contains('E2')) {
    return ErroLista('O provedor não permite este tipo de aparelho/aplicativo.$d', codigo: c);
  }
  return ErroLista('O servidor recusou o acesso.$d', codigo: c);
}

/// Falhas de rede → mensagem (tabela 2.6).
ErroLista erroDeRede(FalhaRede f) => switch (f.tipo) {
  TipoFalhaRede.dns => const ErroLista(
    'Não foi possível encontrar o servidor. Verifique o endereço ou teste em outra rede (Wi-Fi/4G).',
    codigo: 'DNS',
  ),
  TipoFalhaRede.recusada => const ErroLista(
    'O servidor não aceitou a conexão nessa porta. Confira se o endereço tem porta (ex.: :8080).',
    codigo: 'CONNECTION_REFUSED',
  ),
  TipoFalhaRede.timeout => const ErroLista('O servidor demorou demais para responder. Tente de novo.', codigo: 'TIMEOUT'),
  TipoFalhaRede.tls => const ErroLista(
    'Falha na conexão segura (https) com o servidor. Tente o endereço com http://.',
    codigo: 'TLS',
  ),
  TipoFalhaRede.quedaConexao => const ErroLista(
    'O servidor fechou a conexão no meio da resposta. Tente de novo em instantes.',
    codigo: 'CONNECTION_CLOSED',
  ),
  TipoFalhaRede.redirecionamentos => const ErroLista(
    'O servidor redirecionou vezes demais. Confira o endereço.',
    codigo: 'TOO_MANY_REDIRECTS',
  ),
  TipoFalhaRede.outra => ErroLista('Falha de rede: ${f.detalhe}', codigo: 'NET'),
};
