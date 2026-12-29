import 'dart:convert';
import 'dart:io';

/// Login, aparelhos e lista da conta de mentira (contrato §7 e §10), para
/// ensaiar o teste sem tocar no painel.
class PainelSimulado {
  PainelSimulado._(this._s);
  final HttpServer _s;
  Map<String, Object?>? _lista;
  final _aparelhos = <String, String>{}; // device_id → id, na ordem de entrada
  var _versao = 0;
  var _gravacoes = 0;
  var _pedido = false;
  static const _telas = 2;

  String get base => 'http://127.0.0.1:${_s.port}';
  Future<void> fechar() => _s.close(force: true);

  static Future<PainelSimulado> abrir({required bool listaDoAdmin}) async {
    final p = PainelSimulado._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    if (listaDoAdmin) {
      p._lista = {
        'nome': 'Do admin', 'tipo': 'xtream', 'origem': 'admin', 'atualizado_em': p._agora(),
        'dados': {'servidor': 'http://do-admin.invalid', 'usuario': 'usuario', 'senha': 'segredo'},
      };
    }
    p._s.listen(p._atender);
    return p;
  }

  String _agora() => '2026-12-24T00:00:${(++_versao).toString().padLeft(2, '0')}+00:00';

  static String _jwt() {
    String b(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
    return '${b({'alg': 'HS256', 'typ': 'JWT'})}.${b({'sub': _uid, 'exp': 4102444800})}.${base64Url.encode([1, 2, 3])}';
  }

  static const _uid = '00000000-0000-4000-8000-000000000001';

  Future<void> _atender(HttpRequest r) async {
    final corpo = await utf8.decodeStream(r);
    final (int status, Object? j) = _responder(r, corpo);
    r.response.statusCode = status;
    r.response.headers.contentType = ContentType.json;
    r.response.write(jsonEncode(j));
    await r.response.close();
  }

  (int, Object?) _responder(HttpRequest r, String texto) {
    final corpo = texto.isEmpty ? const <String, dynamic>{} : jsonDecode(texto) as Map<String, dynamic>;
    final rota = r.uri.path;
    if (rota == '/auth/v1/token') {
      return (200, {
        'access_token': _jwt(), 'token_type': 'bearer', 'expires_in': 3600, 'refresh_token': 'r',
        'user': {'id': _uid, 'aud': 'authenticated', 'app_metadata': {}, 'user_metadata': {}, 'created_at': '2026-12-24T00:00:00Z'},
      });
    }
    if (rota == '/auth/v1/logout') return (200, {});
    if (rota.endsWith('/registrar_aparelho')) {
      final id = _aparelhos.putIfAbsent(corpo['p_device_id'] as String, () => 'linha-${_aparelhos.length}');
      return (200, {'ok': true, 'aparelho_id': id, 'permitido': _permitido(corpo['p_device_id'] as String), 'telas_permitidas': _telas, 'aparelhos_ativos': _aparelhos.length});
    }
    if (rota.endsWith('/remover_aparelho')) {
      final n = _aparelhos.length;
      _aparelhos.removeWhere((_, id) => id == corpo['p_aparelho_id']);
      return (200, {'ok': _aparelhos.length < n});
    }
    if (r.headers.value('authorization') != 'Bearer ${_jwt()}') return (401, {'erro': 'sem_login'});
    final dev = r.headers.value('x-device-id');
    if (!_aparelhos.containsKey(dev)) return (403, {'erro': 'aparelho_nao_registrado'});
    if (!_permitido(dev!)) return (403, {'erro': 'fora_das_vagas'});
    final l = _lista;
    final doAdmin = l?['origem'] == 'admin';
    if (rota.endsWith('/pedido-remocao')) {
      if (l == null) return (404, {'erro': 'sem_lista'});
      if (!doAdmin) return (400, {'erro': 'nao_e_do_admin'});
      final antes = _pedido;
      _pedido = true;
      return (200, {'ok': true, 'pedido': antes ? 'ja_existia' : 'novo'});
    }
    switch (r.method) {
      case 'GET':
        return l == null ? (404, {'erro': 'sem_lista'}) : (200, {'id': 'id-fixo-da-conta', ...l});
      case 'PUT':
        if ('${corpo['nome']}'.trim().isEmpty) return (400, {'erro': 'dados_invalidos', 'campo': 'nome'});
        if (corpo['tipo'] != 'xtream') return (400, {'erro': 'dados_invalidos', 'campo': 'tipo'});
        if (!'${(corpo['dados'] as Map)['servidor']}'.startsWith('http')) return (400, {'erro': 'dados_invalidos', 'campo': 'servidor'});
        if (doAdmin) return (403, {'erro': 'lista_do_admin'});
        final se = corpo['se_atualizado_em'];
        if (se != null && se != l?['atualizado_em']) return (409, {'erro': 'conflito'});
        if (_gravacoes >= 30) return (429, {'erro': 'muitas_gravacoes'});
        _gravacoes++;
        _lista = {'nome': corpo['nome'], 'tipo': 'xtream', 'origem': 'usuario', 'atualizado_em': _agora(), 'dados': corpo['dados']};
        return (200, {'id': 'id-fixo-da-conta', 'atualizado_em': _lista!['atualizado_em']});
      default:
        if (l == null) return (404, {'erro': 'sem_lista'});
        if (doAdmin) return (403, {'erro': 'lista_do_admin'});
        if (_gravacoes >= 30) return (429, {'erro': 'muitas_gravacoes'});
        _gravacoes++;
        _lista = null;
        return (200, {'ok': true});
    }
  }

  bool _permitido(String dev) => _aparelhos.keys.toList().indexOf(dev) < _telas;
}
