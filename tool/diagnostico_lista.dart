// Diagnóstico de conexão com uma lista IPTV real, usando o MESMO código de
// rede do app (lib/data/iptv/net/).
//
// Uso (na raiz do projeto):
//   dart run tool/diagnostico_lista.dart
//
// Lê `credenciais_teste.local.json` (fora do git) e grava
// `docs/DIAGNOSTICO_LISTA.md` com usuário e senha mascarados.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:vnexus_tv/data/iptv/net/analise_resposta.dart';
import 'package:vnexus_tv/data/iptv/net/http_lista.dart';
import 'package:vnexus_tv/data/iptv/net/m3u_net.dart';
import 'package:vnexus_tv/data/iptv/net/xtream_net.dart';
import 'package:vnexus_tv/data/iptv/xtream_client.dart';
import 'package:vnexus_tv/features/player/logica_vod.dart';

const _versaoApp = '1.0.0';

late String _usuario;
late String _senha;
String m(String s) => mascarar(s, usuario: _usuario, senha: _senha);

final _out = StringBuffer();
void linha([String s = '']) => _out.writeln(m(s));

Future<void> main(List<String> args) async {
  final arq = File('credenciais_teste.local.json');
  if (!arq.existsSync()) {
    stderr.writeln('Crie o arquivo credenciais_teste.local.json (veja credenciais_teste.example.json).');
    exit(2);
  }
  final cfg = jsonDecode(arq.readAsStringSync()) as Map<String, dynamic>;
  final servidorDigitado = (cfg['servidor'] ?? '').toString();
  final usuarioBruto = (cfg['usuario'] ?? '').toString();
  final senhaBruta = (cfg['senha'] ?? '').toString();
  final m3uUrl = (cfg['m3u_url'] ?? '').toString().trim();
  _usuario = usuarioBruto.trim();
  _senha = senhaBruta.trim();

  final soApp = args.contains('--app');

  linha('# Diagnóstico da lista IPTV');
  linha();
  linha('Gerado em ${DateTime.now().toIso8601String()} por `tool/diagnostico_lista.dart`. '
      'Usuário e senha mascarados.');
  linha();
  linha('<!-- CAUSA -->');
  linha();
  linha('## Entrada');
  linha();
  linha('- Servidor digitado: `${servidorDigitado.replaceAll(' ', '␠')}`');
  linha('- Espaços no começo/fim: servidor ${_temEspaco(servidorDigitado)}, '
      'usuário ${_temEspaco(usuarioBruto)}, senha ${_temEspaco(senhaBruta)}');
  linha('- Usuário: ${usuarioBruto.length} caracteres; senha: ${senhaBruta.length} caracteres; '
      'senha tem caracteres especiais (@#&+% etc.): ${RegExp(r'[^A-Za-z0-9]').hasMatch(_senha) ? 'sim' : 'não'}');
  final ent = EntradaXtream.interpretar(servidor: servidorDigitado, usuario: usuarioBruto, senha: senhaBruta);
  linha('- Servidor normalizado: `${ent.servidor}`');
  linha();

  final http = ClienteHttpLista();

  // ---------------------------------------------------------------------
  // 1. O código do app (camada nova), do jeito que o app usa.
  // ---------------------------------------------------------------------
  linha('## 1. Código do app (lib/data/iptv/net)');
  linha();
  final cliente = XtreamNet(http: http, versaoApp: _versaoApp);
  try {
    final r = await cliente.conectar(ent, registrar: (p) => linha('- $p'));
    linha();
    linha('**Login OK** — base final `${r.sessao.base}`, User-Agent vencedor: '
        '`${UserAgents.rotulo(r.sessao.userAgent)}`, status da conta `${r.conta.status}`, '
        'expira ${r.conta.expiraEm?.toIso8601String() ?? '—'}, conexões ${r.conta.conexoesAtivas}/${r.conta.maxConexoes}.');
    if (r.aviso != null) linha('Aviso: ${r.aviso}');
    linha();
    for (final acao in [
      'get_live_categories',
      'get_live_streams',
      'get_vod_categories',
      'get_vod_streams',
      'get_series_categories',
      'get_series',
    ]) {
      final sw = Stopwatch()..start();
      try {
        final dados = await cliente.acaoParaJson(r.sessao, acao);
        final n = dados is List ? dados.length : (dados is Map ? dados.length : 0);
        linha('- `$acao`: ✅ $n itens em ${sw.elapsedMilliseconds} ms');
      } catch (e) {
        linha('- `$acao`: ❌ ${e.toString()}');
      }
    }
    await _testarReproducao(http, r.sessao);
    await _testarTemporadas(http, r.sessao);
  } catch (e) {
    linha();
    linha('**Login falhou:** ${e.toString()}');
  }
  linha();

  if (m3uUrl.isNotEmpty) {
    linha('### Download da URL M3U com o código do app');
    linha();
    final destino = '${Directory.systemTemp.path}${Platform.pathSeparator}diag_lista.m3u';
    try {
      final r = await M3uNet(http: http, versaoApp: _versaoApp)
          .baixar(m3uUrl, destino, registrar: (p) => linha('- $p'));
      final n = RegExp('#EXTINF').allMatches(File(destino).readAsStringSync()).length;
      linha();
      linha('**Download OK** — ${File(destino).lengthSync()} bytes, $n itens #EXTINF, '
          'User-Agent `${UserAgents.rotulo(r.userAgent)}`${r.incompleta ? ', **incompleta**' : ''}.');
    } catch (e) {
      linha();
      linha('**Download falhou:** $e');
    } finally {
      try {
        File(destino).deleteSync();
      } catch (_) {}
    }
    linha();
  }

  if (!soApp) {
    await _matriz(http, ent, m3uUrl);
  }

  // Grava o relatório.
  final docs = Directory('docs')..createSync(recursive: true);
  final destino = File('${docs.path}/DIAGNOSTICO_LISTA.md');
  var texto = _out.toString();
  if (destino.existsSync()) {
    // Mantém a causa escrita à mão no topo, se já existir.
    final antigo = destino.readAsStringSync();
    final i = antigo.indexOf('<!-- CAUSA -->');
    final f = antigo.indexOf('<!-- /CAUSA -->');
    if (i >= 0 && f > i) {
      texto = texto.replaceFirst('<!-- CAUSA -->', antigo.substring(i, f + '<!-- /CAUSA -->'.length));
    }
  }
  destino.writeAsStringSync(texto);
  print(m(texto));
  print('\nRelatório gravado em ${destino.path}');
}

String _temEspaco(String s) => s != s.trim() ? '**SIM**' : 'não';

Future<void> _matriz(ClienteHttpLista http, EntradaXtream ent, String m3uUrl) async {
  final base = Uri.parse(ent.servidor);
  final uas = UserAgents.ordem(versaoApp: _versaoApp);

  Uri ep(Uri b, String caminho, Map<String, String> q) => b.replace(
    path: '${b.path}/$caminho'.replaceAll('//', '/'),
    queryParameters: {'username': _usuario, 'password': _senha, ...q},
  );

  final endpoints = <String, Uri Function(Uri)>{
    'player_api.php': (b) => ep(b, 'player_api.php', {}),
    'player_api.php?action=get_live_categories': (b) => ep(b, 'player_api.php', {'action': 'get_live_categories'}),
    'get.php?type=m3u_plus&output=ts': (b) => ep(b, 'get.php', {'type': 'm3u_plus', 'output': 'ts'}),
    'xmltv.php': (b) => ep(b, 'xmltv.php', {}),
  };

  linha('## 2. Matriz de endpoints × User-Agent (endereço normalizado)');
  linha();
  linha('| Endpoint | User-Agent | HTTP | Redirecionamentos → URL final | content-type | enc. | bytes | ms | Corpo | Código/título | user_info |');
  linha('|---|---|---|---|---|---|---|---|---|---|---|');
  final amostras = <String, String>{};
  Map<String, dynamic>? serverInfo;
  for (final e in endpoints.entries) {
    for (final ua in uas) {
      final res = await _testar(http, e.value(base), ua);
      linha('| `${e.key}` | ${UserAgents.rotulo(ua)} | ${res.colunas} |');
      amostras.putIfAbsent('${res.tipo}', () => '${e.key} / ${UserAgents.rotulo(ua)}: ${res.inicio}');
      serverInfo ??= res.serverInfo;
      await Future<void>.delayed(const Duration(milliseconds: 1200));
    }
  }
  linha();

  // Endereços alternativos.
  final alternativos = <Uri>{};
  Uri troca({String? esquema, int? porta}) => Uri(
    scheme: esquema ?? base.scheme,
    host: base.host,
    port: porta,
    path: base.path,
  );
  alternativos.add(troca(esquema: base.scheme == 'http' ? 'https' : 'http'));
  alternativos.add(troca(porta: 80, esquema: 'http'));
  alternativos.add(troca(porta: 8080, esquema: 'http'));
  if (serverInfo != null) {
    final porta = int.tryParse('${serverInfo['port'] ?? ''}');
    final portaHttps = int.tryParse('${serverInfo['https_port'] ?? ''}');
    final host = '${serverInfo['url'] ?? ''}'.trim();
    if (porta != null) alternativos.add(troca(porta: porta, esquema: 'http'));
    if (portaHttps != null) alternativos.add(troca(porta: portaHttps, esquema: 'https'));
    if (host.isNotEmpty && host != base.host) {
      alternativos.add(Uri(scheme: 'http', host: host, port: porta, path: base.path));
    }
  }
  alternativos.remove(base);

  linha('## 3. Endereços alternativos (`player_api.php`)');
  linha();
  linha('| Endereço | User-Agent | HTTP | Redirecionamentos → URL final | content-type | enc. | bytes | ms | Corpo | Código/título | user_info |');
  linha('|---|---|---|---|---|---|---|---|---|---|---|');
  for (final a in alternativos) {
    for (final ua in [UserAgents.app(_versaoApp), UserAgents.smarters]) {
      final res = await _testar(http, endpoints['player_api.php']!(a), ua);
      linha('| `${a.toString()}` | ${UserAgents.rotulo(ua)} | ${res.colunas} |');
      await Future<void>.delayed(const Duration(milliseconds: 1200));
    }
  }
  linha();

  if (serverInfo != null) {
    linha('### server_info informado pelo painel');
    linha();
    linha('```');
    for (final k in ['url', 'port', 'https_port', 'server_protocol', 'rtmp_port', 'timezone']) {
      linha('$k: ${serverInfo[k]}');
    }
    linha('```');
    linha();
  }

  if (m3uUrl.isNotEmpty) {
    linha('## 4. URL M3U informada');
    linha();
    linha('| User-Agent | HTTP | Redirecionamentos → URL final | content-type | enc. | bytes | ms | Corpo | Código/título | user_info |');
    linha('|---|---|---|---|---|---|---|---|---|---|');
    for (final ua in uas) {
      final res = await _testar(http, Uri.parse(m3uUrl), ua);
      linha('| ${UserAgents.rotulo(ua)} | ${res.colunas} |');
      await Future<void>.delayed(const Duration(milliseconds: 1200));
    }
    linha();
  }

  // Comparação com o curl.exe do Windows.
  linha('## 5. Comparação com curl.exe');
  linha();
  linha('| Endpoint | User-Agent | Resultado do curl |');
  linha('|---|---|---|');
  for (final ua in [UserAgents.app(_versaoApp), UserAgents.smarters, '']) {
    for (final nome in ['player_api.php', 'get.php?type=m3u_plus&output=ts']) {
      final r = await _curl(endpoints[nome]!(base), ua);
      linha('| `$nome` | ${UserAgents.rotulo(ua)} | $r |');
    }
  }
  if (m3uUrl.isNotEmpty) {
    linha('| URL M3U | ${UserAgents.app(_versaoApp)} | ${await _curl(Uri.parse(m3uUrl), UserAgents.app(_versaoApp))} |');
  }
  linha();

  linha('## 6. Amostras do corpo (200 primeiros caracteres, mascarados)');
  linha();
  for (final a in amostras.entries) {
    linha('- **${a.key}** — ${a.value}');
  }
  linha();
}

class _Res {
  _Res(this.colunas, this.tipo, this.inicio, {this.serverInfo});
  final String colunas;
  final Object tipo;
  final String inicio;
  final Map<String, dynamic>? serverInfo;
}

String _celula(String s) => s.replaceAll('|', '\\|').replaceAll('\n', ' ').replaceAll('\r', '');

Future<_Res> _testar(ClienteHttpLista http, Uri url, String ua) async {
  try {
    final r = await http.get(
      url,
      userAgent: ua,
      timeoutResposta: const Duration(seconds: 120),
      timeoutInatividade: const Duration(seconds: 30),
      maxBytes: 256 * 1024,
    );
    final a = analisarCorpo(r.bytes, cabecalhos: r.cabecalhos);
    final redir = r.redirecionamentos.isEmpty
        ? '—'
        : '${r.redirecionamentos.map((p) => '${p.status}').join('→')} → `${r.urlFinal.replace(query: '')}`';
    String ui = '—';
    Map<String, dynamic>? si;
    if (a.json is Map) {
      final mapa = Map<String, dynamic>.from(a.json! as Map);
      final u = mapa['user_info'];
      if (u is Map) {
        ui = 'auth=${u['auth']} status=${u['status']} exp=${u['exp_date']} '
            'cons=${u['active_cons']}/${u['max_connections']}';
      }
      if (mapa['server_info'] is Map) si = Map<String, dynamic>.from(mapa['server_info'] as Map);
    }
    final cod = a.codigo ?? (a.titulo == null ? '' : 'title: ${a.titulo}');
    final corpo = switch (a.tipo) {
      TipoCorpo.json => 'JSON',
      TipoCorpo.xuiDebug => 'XUI Debug',
      TipoCorpo.cloudflare => 'Cloudflare',
      TipoCorpo.vazio => 'VAZIO',
      TipoCorpo.m3u => 'M3U',
      TipoCorpo.xml => 'XML',
      TipoCorpo.html => 'HTML',
      TipoCorpo.outro => 'outro',
    };
    final ini = a.textoInicio.length > 200 ? a.textoInicio.substring(0, 200) : a.textoInicio;
    final cols = '${r.status} | $redir | ${r.contentType} | ${r.cabecalho('content-encoding') ?? '—'} | '
        '${r.bytes.length}${r.incompleta ? ' (cortado)' : ''} | ${r.tempo.inMilliseconds} | $corpo | '
        '${_celula(cod)}${a.descricao == null ? '' : ' — ${_celula(a.descricao!)}'} | $ui';
    return _Res(_celula(cols).replaceAll('\\|', '|'), a.tipo, _celula(ini), serverInfo: si);
  } on FalhaRede catch (e) {
    return _Res('ERRO | — | — | — | — | — | ${e.tipo.name} | ${_celula(e.detalhe)} | —', 'erro ${e.tipo.name}', e.detalhe);
  } catch (e) {
    return _Res('ERRO | — | — | — | — | — | exceção | ${_celula(e.toString())} | —', 'exceção', e.toString());
  }
}

Future<String> _curl(Uri url, String ua) async {
  try {
    final args = [
      '-s',
      '-L',
      '--max-redirs', '5',
      '--max-time', '150',
      '-r', '0-65535',
      '-o', Platform.isWindows ? 'NUL' : '/dev/null',
      '-w', 'HTTP %{http_code} • %{num_redirects} redir • %{size_download} bytes • %{content_type} • %{time_total}s',
      '-A', ua,
      url.toString(),
    ];
    final p = await Process.run(Platform.isWindows ? 'curl.exe' : 'curl', args);
    final saida = '${p.stdout}'.trim();
    return _celula(saida.isEmpty ? 'falhou (código ${p.exitCode}) ${p.stderr}' : '$saida (saída ${p.exitCode})');
  } catch (e) {
    return 'curl indisponível';
  }
}


/// Monta as URLs de reprodução de 1 filme e 1 episódio com o MESMO código do
/// app (XtreamClient + FabricaReproducao usam estas funções) e confere se o
/// servidor responde vídeo, com o mesmo User-Agent do login.
Future<void> _testarReproducao(ClienteHttpLista http, SessaoXtream s) async {
  linha();
  linha('### URLs de reprodução (mesmo código do app)');
  linha();
  final x = XtreamClient(
    XtreamCredenciais(servidor: s.base, usuario: s.usuario, senha: s.senha),
    versaoApp: _versaoApp,
    uaDetectado: s.userAgent,
    baseDetectada: s.base,
    http: http,
  );
  try {
    final filmes = await x.filmes();
    final f = filmes.first;
    final det = await x.infoFilme(f.id);
    final ext = det.extensao ?? f.extensao;
    await _sondar(http, 'Filme "${f.nome}" (get_vod_streams=${f.extensao}, get_vod_info=${det.extensao})',
        x.urlFilme(f.id, ext), s.userAgent);
  } catch (e) {
    linha('- Filme: ❌ $e');
  }
  try {
    final series = await x.series();
    for (final se in series.take(5)) {
      final det = await x.infoSerie(se.id);
      if (det.episodios.isEmpty) continue;
      final ep = det.episodios.first;
      await _sondar(http, 'Episódio "${se.nome}" T${ep.temporada}E${ep.numero} (get_series_info=${ep.extensao})',
          x.urlEpisodio(ep.id, ep.extensao), s.userAgent);
      break;
    }
  } catch (e) {
    linha('- Episódio: ❌ $e');
  }
  try {
    final canais = await x.canais();
    await _sondar(http, 'Canal ao vivo "${canais.first.nome}" (.ts)', x.urlAoVivo(canais.first.id), s.userAgent);
  } catch (e) {
    linha('- Canal: ❌ $e');
  }
}

Future<void> _sondar(ClienteHttpLista http, String rotulo, String url, String ua) async {
  try {
    final r = await http.get(
      Uri.parse(url),
      userAgent: ua,
      cabecalhos: const {'Range': 'bytes=0-65535'},
      timeoutResposta: const Duration(seconds: 30),
      timeoutInatividade: const Duration(seconds: 20),
      maxBytes: 64 * 1024,
    );
    final b = r.bytes;
    String tipo = 'desconhecido';
    if (b.length > 8 && String.fromCharCodes(b.sublist(4, 8)) == 'ftyp') tipo = 'MP4';
    if (b.length > 4 && b[0] == 0x1A && b[1] == 0x45 && b[2] == 0xDF && b[3] == 0xA3) tipo = 'MKV/WebM';
    if (b.isNotEmpty && b[0] == 0x47) tipo = 'MPEG-TS';
    if (b.length > 4 && String.fromCharCodes(b.sublist(0, 4)) == 'RIFF') tipo = 'AVI';
    final ok = (r.status == 200 || r.status == 206) && tipo != 'desconhecido';
    final redir = r.redirecionamentos.isEmpty
        ? ''
        : ' • ${r.redirecionamentos.length} redirecionamento(s) → ${r.urlFinal.replace(query: '').host}';
    linha('- ${ok ? '✅' : '❌'} $rotulo');
    linha('  - URL: `$url`');
    linha('  - HTTP ${r.status} • ${r.contentType} • ${b.length} bytes lidos • vídeo: $tipo$redir');
  } on FalhaRede catch (e) {
    linha('- ❌ $rotulo — ${e.tipo.name}: ${e.detalhe}');
    linha('  - URL: `$url`');
  }
}


/// Série com 2+ temporadas: o próximo do último episódio da T1 deve ser o 1º
/// da T2 (regra do player) e as duas URLs devem responder vídeo.
Future<void> _testarTemporadas(ClienteHttpLista http, SessaoXtream s) async {
  linha();
  linha('### Virada de temporada (próximo episódio automático)');
  linha();
  final x = XtreamClient(
    XtreamCredenciais(servidor: s.base, usuario: s.usuario, senha: s.senha),
    versaoApp: _versaoApp,
    uaDetectado: s.userAgent,
    baseDetectada: s.base,
    http: http,
  );
  try {
    final series = await x.series();
    for (final se in series.take(60)) {
      final det = await x.infoSerie(se.id);
      final temps = {for (final e in det.episodios) e.temporada}.toList()..sort();
      if (temps.length < 2) continue;
      final eps = [...det.episodios]..sort((a, b) =>
          a.temporada != b.temporada ? a.temporada - b.temporada : a.numero - b.numero);
      final t1 = eps.where((e) => e.temporada == temps[0]).toList();
      final ultimoT1 = t1.last;
      final idx = eps.indexOf(ultimoT1);
      final prox = indiceProximoEpisodio([for (final e in eps) (temporada: e.temporada, numero: e.numero)], idx);
      final esperado = eps.firstWhere((e) => e.temporada == temps[1]);
      final ok = prox != null && eps[prox].id == esperado.id;
      linha('- Série "${se.nome}" (${temps.length} temporadas, ${eps.length} episódios)');
      linha('  - Próximo de T${ultimoT1.temporada}:E${ultimoT1.numero} → '
          '${prox == null ? 'nenhum' : 'T${eps[prox].temporada}:E${eps[prox].numero}'} ${ok ? '✅' : '❌'}');
      await _sondar(http, 'Último da T${ultimoT1.temporada} (E${ultimoT1.numero})',
          x.urlEpisodio(ultimoT1.id, ultimoT1.extensao), s.userAgent);
      await _sondar(http, '1º da T${esperado.temporada} (E${esperado.numero})',
          x.urlEpisodio(esperado.id, esperado.extensao), s.userAgent);
      return;
    }
    linha('- Nenhuma série com 2+ temporadas nas 60 primeiras.');
  } catch (e) {
    linha('- ❌ $e');
  }
}
