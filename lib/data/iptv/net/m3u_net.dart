import 'dart:async';
import 'dart:io';

import 'analise_resposta.dart';
import 'http_lista.dart';
import 'xtream_net.dart';

class ResultadoDownloadM3u {
  const ResultadoDownloadM3u({
    required this.arquivo,
    required this.userAgent,
    this.incompleta = false,
    this.passos = const [],
  });

  final String arquivo;
  final String userAgent;

  /// A conexão caiu no fim, mas o que veio é aproveitável.
  final bool incompleta;
  final List<String> passos;
}

/// Download de listas M3U do jeito dos players profissionais: em fluxo para
/// arquivo, timeout de inatividade, novas tentativas, continuação por `Range`
/// e troca de User-Agent quando o servidor recusa o app.
class M3uNet {
  M3uNet({ClienteHttpLista? http, required this.versaoApp, this.userAgentConfigurado})
    : http = http ?? ClienteHttpLista();

  final ClienteHttpLista http;
  final String versaoApp;
  final String? userAgentConfigurado;

  /// Mínimo de bytes para aceitar uma lista que veio cortada no fim.
  static const minimoParcial = 64 * 1024;

  Future<ResultadoDownloadM3u> baixar(
    String url,
    String destino, {
    String? uaPreferido,
    void Function(double? fracao)? progresso,
    void Function(String passo)? registrar,
  }) async {
    final u = Uri.tryParse(url.trim());
    if (u == null || !(u.scheme == 'http' || u.scheme == 'https') || u.host.isEmpty) {
      throw const ErroLista('Endereço inválido. Ele precisa começar com http:// ou https://', codigo: 'URL_INVALIDA');
    }
    final cred = EntradaXtream.extrairDeUrl(url);
    final passos = <String>[];
    void log(String s) {
      final t = mascarar(s, usuario: cred?.usuario ?? u.queryParameters['username'], senha: cred?.senha ?? u.queryParameters['password']);
      passos.add(t);
      registrar?.call(t);
    }

    final ordem = <String>[];
    if (uaPreferido != null) ordem.add(uaPreferido);
    for (final ua in UserAgents.ordem(versaoApp: versaoApp, configurado: userAgentConfigurado)) {
      if (!ordem.contains(ua)) ordem.add(ua);
    }

    ErroLista? ultimo;
    for (final ua in ordem) {
      try {
        final incompleta = await _baixarComUa(u, destino, ua, progresso, log);
        log('✅ Lista baixada com ${UserAgents.rotulo(ua)}${incompleta ? ' (incompleta)' : ''}');
        return ResultadoDownloadM3u(arquivo: destino, userAgent: ua, incompleta: incompleta, passos: passos);
      } on ErroLista catch (e) {
        ultimo = e;
        log('❌ ${UserAgents.rotulo(ua)}: ${e.codigo}');
        if (!e.podeTentarOutroUa) rethrow;
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    throw ultimo ?? const ErroLista('Não foi possível baixar a lista.', codigo: 'DESCONHECIDO');
  }

  /// Retorna `true` se o arquivo ficou incompleto (mas utilizável).
  Future<bool> _baixarComUa(
    Uri u,
    String destino,
    String ua,
    void Function(double? fracao)? progresso,
    void Function(String) log,
  ) async {
    var inicio = 0;
    for (var tentativa = 0; ; tentativa++) {
      RespostaHttp r;
      try {
        r = await http.get(
          u,
          userAgent: ua,
          // Painéis XUI geram listas grandes na hora: o primeiro byte pode
          // levar mais de 1 minuto (medido: 82 s numa lista de 141 MB).
          timeoutResposta: const Duration(seconds: 240),
          timeoutInatividade: const Duration(seconds: 90),
          destino: destino,
          inicioRange: inicio,
          progresso: (rec, total) {
            final t = total > 0 ? total + inicio : 0;
            progresso?.call(t > 0 ? (rec + inicio) / t : null);
          },
        );
      } on FalhaRede catch (f) {
        final repetir = f.tipo == TipoFalhaRede.quedaConexao || f.tipo == TipoFalhaRede.timeout;
        if (repetir && tentativa < 3) {
          log('${UserAgents.rotulo(ua)}: ${f.tipo.name}, nova tentativa ${tentativa + 1}');
          await Future<void>.delayed(Duration(seconds: 1 << tentativa));
          continue;
        }
        final e = erroDeRede(f);
        throw ErroLista(e.mensagem, codigo: e.codigo, podeTentarOutroUa: f.tipo == TipoFalhaRede.quedaConexao);
      }

      final arq = File(destino);
      _descompactarSeGzip(arq, r.incompleta);
      final tamanho = arq.existsSync() ? arq.lengthSync() : 0;
      log('${UserAgents.rotulo(ua)}: HTTP ${r.status} • ${r.contentType} • $tamanho bytes • '
          '${r.tempo.inMilliseconds} ms${r.redirecionamentos.isEmpty ? '' : ' • ${r.redirecionamentos.length} redirecionamento(s)'}'
          '${r.incompleta ? ' • conexão caiu' : ''}');

      // Cloudflare 520–524: origem lenta; na nova tentativa a lista costuma vir do cache.
      if (r.status >= 520 && r.status <= 524 && tentativa < 3) {
        log('${UserAgents.rotulo(ua)}: HTTP ${r.status} (Cloudflare), nova tentativa ${tentativa + 1}');
        await Future<void>.delayed(Duration(seconds: 3 << tentativa));
        continue;
      }
      if (r.status >= 400 && r.status != 416) {
        final a = analisarCorpo(_inicio(destino), cabecalhos: r.cabecalhos);
        throw erroDoCorpo(a, r.status);
      }
      final a = analisarCorpo(_inicio(destino), cabecalhos: r.cabecalhos);
      if (a.tipo != TipoCorpo.m3u) {
        if (a.tipo == TipoCorpo.json) {
          throw const ErroLista('O endereço respondeu dados de servidor, não uma lista M3U.', codigo: 'JSON_NA_M3U');
        }
        throw erroDoCorpo(a, r.status);
      }
      if (!r.incompleta) return false;

      // Caiu no meio: continua de onde parou se o servidor aceita Range.
      final aceitaRange = (r.cabecalho('accept-ranges') ?? '').contains('bytes') || r.status == 206;
      if (tentativa < 3) {
        inicio = aceitaRange ? tamanho : 0;
        log('${UserAgents.rotulo(ua)}: continuando ${aceitaRange ? 'do byte $inicio' : 'do começo'} '
            '(tentativa ${tentativa + 1})');
        await Future<void>.delayed(Duration(seconds: 1 << tentativa));
        continue;
      }
      if (tamanho >= minimoParcial) return true;
      throw const ErroLista(
        'O servidor fechou a conexão no meio da lista. Tente de novo em instantes.',
        codigo: 'CONNECTION_CLOSED',
      );
    }
  }

  /// Lista gzip servida sem `Content-Encoding`.
  static void _descompactarSeGzip(File arq, bool incompleta) {
    if (incompleta || !arq.existsSync()) return;
    final ini = _inicio(arq.path);
    if (ini.length < 2 || ini[0] != 0x1f || ini[1] != 0x8b) return;
    try {
      arq.writeAsBytesSync(gzip.decode(arq.readAsBytesSync()), flush: true);
    } catch (_) {}
  }

  static List<int> _inicio(String caminho) {
    final f = File(caminho);
    if (!f.existsSync()) return const [];
    final raf = f.openSync();
    try {
      return raf.readSync(4096);
    } finally {
      raf.closeSync();
    }
  }
}
