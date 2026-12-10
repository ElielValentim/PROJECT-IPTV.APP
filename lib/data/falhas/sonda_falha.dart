import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

import 'classificacao_falha.dart';

/// Checagem neutra: responde sempre que a internet do aparelho funciona.
const urlSaudePainel = 'https://admintv.vnexustec.com.br/api/publico/saude';

/// Credenciais Xtream tiradas da URL do conteúdo (`/movie/u/p/id.ext`), para
/// consultar o limite de conexões. Nunca vão para log ou registro.
class _Xtream {
  const _Xtream(this.base, this.usuario, this.senha);
  final Uri base;
  final String usuario;
  final String senha;

  static _Xtream? de(Uri u) {
    final p = u.pathSegments.where((s) => s.isNotEmpty).toList();
    if (p.length < 4 || !const {'movie', 'series', 'live'}.contains(p[p.length - 4])) return null;
    return _Xtream(u.replace(path: '', query: null), p[p.length - 3], p[p.length - 2]);
  }
}

/// Sondagem rápida em segundo plano, feita quando a reprodução falha.
class SondaFalha {
  SondaFalha({this.limite = const Duration(seconds: 8)});
  final Duration limite;

  Future<SinaisFalha> sondar({
    required String url,
    required Map<String, String> cabecalhos,
    required String textoPlayer,
    required bool travou,
  }) async {
    var semRede = false;
    try {
      final r = await Connectivity().checkConnectivity().timeout(const Duration(seconds: 2));
      semRede = r.isEmpty || r.every((c) => c == ConnectivityResult.none);
    } catch (_) {}
    if (semRede) return SinaisFalha(semRede: true, textoPlayer: textoPlayer, travou: travou);

    final resultados = await Future.wait([_neutra(), _conteudo(url, cabecalhos)]);
    final neutraOk = resultados[0] as bool;
    final c = resultados[1] as _ResultadoConteudo;
    var limite = false;
    if (c.status == 401 || c.status == 403 || c.status == 458 || c.status == 509) {
      limite = await _noLimite(url, cabecalhos);
    }
    return SinaisFalha(
      neutraOk: neutraOk,
      httpStatus: c.status,
      bytesRecebidos: c.bytes,
      erroRede: c.erro,
      limiteConexoes: limite,
      textoPlayer: textoPlayer,
      travou: travou,
    );
  }

  Future<bool> _neutra() async {
    final cli = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await cli.getUrl(Uri.parse(urlSaudePainel)).timeout(const Duration(seconds: 5));
      final r = await req.close().timeout(const Duration(seconds: 5));
      await r.drain<void>().timeout(const Duration(seconds: 5));
      return true; // qualquer resposta HTTP prova que há internet
    } catch (_) {
      return false;
    } finally {
      cli.close(force: true);
    }
  }

  /// GET com Range 0–1023, seguindo até 5 redirecionamentos.
  Future<_ResultadoConteudo> _conteudo(String url, Map<String, String> cabecalhos) async {
    final cli = HttpClient()..connectionTimeout = limite;
    try {
      var alvo = Uri.parse(url);
      for (var i = 0; i < 6; i++) {
        final req = await cli.getUrl(alvo).timeout(limite);
        req.followRedirects = false;
        cabecalhos.forEach(req.headers.set);
        req.headers.set(HttpHeaders.rangeHeader, 'bytes=0-1023');
        final r = await req.close().timeout(limite);
        if (r.isRedirect || (r.statusCode >= 300 && r.statusCode < 400)) {
          final loc = r.headers.value(HttpHeaders.locationHeader);
          await r.drain<void>();
          if (loc == null) return _ResultadoConteudo(r.statusCode, 0, null);
          alvo = alvo.resolve(loc);
          continue;
        }
        var bytes = 0;
        try {
          await for (final pedaco in r.timeout(limite)) {
            bytes += pedaco.length;
            if (bytes >= 1024) break;
          }
        } on TimeoutException {
          return _ResultadoConteudo(r.statusCode, bytes, ErroRede.corte);
        } on HttpException {
          return _ResultadoConteudo(r.statusCode, bytes, ErroRede.corte);
        }
        return _ResultadoConteudo(r.statusCode, bytes, null);
      }
      return const _ResultadoConteudo(null, 0, ErroRede.outro);
    } on TimeoutException {
      return const _ResultadoConteudo(null, 0, ErroRede.tempoEsgotado);
    } on SocketException catch (e) {
      return _ResultadoConteudo(null, 0, erroDeSocket(e));
    } on HandshakeException {
      return const _ResultadoConteudo(null, 0, ErroRede.outro);
    } on HttpException {
      return const _ResultadoConteudo(null, 0, ErroRede.corte);
    } catch (_) {
      return const _ResultadoConteudo(null, 0, ErroRede.outro);
    } finally {
      cli.close(force: true);
    }
  }

  /// Xtream: `active_cons` ≥ `max_connections`.
  Future<bool> _noLimite(String url, Map<String, String> cabecalhos) async {
    final x = _Xtream.de(Uri.parse(url));
    if (x == null) return false;
    final cli = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final api = x.base.replace(path: '/player_api.php', queryParameters: {'username': x.usuario, 'password': x.senha});
      final req = await cli.getUrl(api).timeout(const Duration(seconds: 5));
      cabecalhos.forEach(req.headers.set);
      final r = await req.close().timeout(const Duration(seconds: 5));
      final corpo = await r.transform(utf8.decoder).join().timeout(const Duration(seconds: 5));
      final ui = (jsonDecode(corpo) as Map)['user_info'] as Map?;
      final max = int.tryParse('${ui?['max_connections']}');
      final ativas = int.tryParse('${ui?['active_cons']}');
      return max != null && max > 0 && ativas != null && ativas >= max;
    } catch (_) {
      return false;
    } finally {
      cli.close(force: true);
    }
  }
}

/// DNS, recusa ou tempo esgotado a partir do erro de socket.
ErroRede erroDeSocket(SocketException e) {
  final m = '${e.message} ${e.osError?.message ?? ''}'.toLowerCase();
  final codigo = e.osError?.errorCode;
  if (m.contains('host lookup') || m.contains('no address') || m.contains('nodename') || codigo == 7 || codigo == 11001) {
    return ErroRede.dns;
  }
  // Android/Linux: 111; Windows: 10061 e 1225 (mensagem traduzida pelo sistema).
  if (m.contains('refused') || codigo == 111 || codigo == 10061 || codigo == 1225) return ErroRede.conexaoRecusada;
  if (m.contains('timed out') || codigo == 110 || codigo == 10060) return ErroRede.tempoEsgotado;
  if (m.contains('reset') || m.contains('broken pipe')) return ErroRede.corte;
  return ErroRede.outro;
}

class _ResultadoConteudo {
  const _ResultadoConteudo(this.status, this.bytes, this.erro);
  final int? status;
  final int bytes;
  final ErroRede? erro;
}
