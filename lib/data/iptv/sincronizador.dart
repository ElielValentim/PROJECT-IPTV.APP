import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/errors.dart';
import '../local/catalogo_repository.dart';
import '../local/listas_store.dart';
import 'm3u_parser.dart';
import 'modelos.dart';
import 'net/analise_resposta.dart';
import 'net/http_lista.dart';
import 'net/m3u_net.dart';
import 'net/xtream_net.dart';
import 'xmltv_parser.dart';
import 'xtream_client.dart';

enum EtapaSync { conectando, baixando, lendo, canais, filmes, series, salvando, guia, concluido }

class ProgressoSync {
  const ProgressoSync(this.etapa, this.texto, {this.fracao, this.resumo});
  final EtapaSync etapa;
  final String texto;

  /// 0 a 1 quando dá para medir; `null` = indeterminado.
  final double? fracao;

  /// Preenchido no fim: totais lidos.
  final String? resumo;
}

/// Baixa, lê e grava o catálogo de uma lista (e o guia de programação).
class Sincronizador {
  Sincronizador({
    required this.repo,
    this.userAgent = '',
    this.versaoApp = '1.0.0',
    this.ajusteFusoHoras = 0,
    this.formatoXtream = 'ts',
    this.aoDetectarConexao,
    ClienteHttpLista? http,
  }) : http = http ?? ClienteHttpLista();

  final CatalogoRepository repo;

  /// User-Agent escolhido em Configurações (vazio = automático).
  final String userAgent;
  final String versaoApp;
  final int ajusteFusoHoras;
  final String formatoXtream;
  final ClienteHttpLista http;

  /// Guarda o User-Agent vencedor e o endereço final junto com a lista.
  final void Function(ListaConfig lista, {String? ua, String? base})? aoDetectarConexao;

  String? _uaConfigurado(ListaConfig l) {
    final m = l.userAgentManual?.trim();
    if (m != null && m.isNotEmpty) return m;
    return userAgent.trim().isEmpty ? null : userAgent.trim();
  }

  XtreamClient clienteXtream(ListaConfig l) => XtreamClient(
    XtreamCredenciais(servidor: l.servidor ?? '', usuario: l.usuario ?? '', senha: l.senha ?? ''),
    userAgent: _uaConfigurado(l) ?? '',
    versaoApp: versaoApp,
    uaDetectado: l.uaDetectado,
    baseDetectada: l.baseDetectada,
    http: http,
    aoConectar: (s) => aoDetectarConexao?.call(l, ua: s.userAgent, base: s.base),
  );

  /// Cliente Xtream a partir de uma URL M3U de painel Xtream (get.php).
  XtreamClient? clienteXtreamDaUrl(ListaConfig l) {
    final e = EntradaXtream.extrairDeUrl(l.url ?? '');
    if (e == null) return null;
    return XtreamClient(
      XtreamCredenciais(servidor: e.servidor, usuario: e.usuario, senha: e.senha),
      userAgent: _uaConfigurado(l) ?? '',
      versaoApp: versaoApp,
      uaDetectado: l.uaDetectado,
      http: http,
    );
  }

  M3uNet _m3u(ListaConfig l) =>
      M3uNet(http: http, versaoApp: versaoApp, userAgentConfigurado: _uaConfigurado(l));

  /// Atualiza a lista inteira, informando o progresso. Com [fonteMudou], os
  /// favoritos e o progresso são procurados pelo nome no catálogo novo.
  Stream<ProgressoSync> sincronizar(ListaConfig lista, {bool incluirEpg = true, bool fonteMudou = false}) async* {
    if (lista.tipo == TipoLista.mac) {
      throw const AppException('Listas do tipo Portal MAC chegam na próxima versão.');
    }
    yield const ProgressoSync(EtapaSync.conectando, 'Conectando…');

    final pasta = await getTemporaryDirectory();
    final caixa = _Caixa();
    String? avisoFinal;
    var incompleta = false;
    if (lista.tipo == TipoLista.xtream) {
      yield* _lerXtream(clienteXtream(lista), pasta, caixa);
    } else {
      var caminho = '';
      if (lista.tipo == TipoLista.m3u) {
        final destino = p.join(pasta.path, 'lista_${_seguro(lista.id)}.m3u');
        final ctrl = StreamController<ProgressoSync>();
        final download = _m3u(lista)
            .baixar(
              lista.url ?? '',
              destino,
              uaPreferido: lista.uaDetectado,
              progresso: (f) =>
                  ctrl.add(ProgressoSync(EtapaSync.baixando, 'Baixando a lista…', fracao: f)),
            )
            .then<ResultadoDownloadM3u?>((r) => r)
            .catchError((Object e) {
              if (e is ErroLista) {
                caixa.falha = e;
                return null;
              }
              throw e;
            })
            .whenComplete(ctrl.close);
        yield const ProgressoSync(EtapaSync.baixando, 'Baixando a lista…');
        yield* ctrl.stream;
        final r = await download;
        if (r == null) {
          // URL de painel Xtream: tenta pela API, que é mais leve e completa.
          final x = clienteXtreamDaUrl(lista);
          if (x == null) throw caixa.falha!;
          yield const ProgressoSync(
            EtapaSync.conectando,
            'A URL é de um servidor Xtream. Conectando pela API…',
          );
          yield* _lerXtream(x, pasta, caixa);
          avisoFinal =
              'O download do M3U falhou (${caixa.falha!.codigo}); a lista foi carregada pelo modo Xtream.';
        } else {
          aoDetectarConexao?.call(lista, ua: r.userAgent);
          caminho = r.arquivo;
          incompleta = r.incompleta;
        }
      } else {
        caminho = lista.caminhoArquivo ?? '';
        if (caminho.isEmpty || !File(caminho).existsSync()) {
          throw const AppException('O arquivo da lista não foi encontrado. Adicione a lista de novo.');
        }
      }
      if (caminho.isNotEmpty) {
        await _validarM3u(caminho);
        yield const ProgressoSync(EtapaSync.lendo, 'Lendo canais, filmes e séries…');
        final c = caminho;
        caixa.catalogo = await Isolate.run(() => M3uParser.lerArquivo(c));
        if (lista.tipo == TipoLista.m3u) {
          try {
            await File(caminho).delete();
          } catch (_) {}
        }
      }
    }

    final catalogo = caixa.catalogo!;
    if (catalogo.vazio) {
      throw const AppException('A lista está vazia ou não tem itens reconhecidos.');
    }
    if (incompleta) {
      final n = catalogo.canais.length + catalogo.filmes.length + catalogo.series.length;
      avisoFinal = 'A lista veio incompleta ($n itens). Tente atualizar depois.';
    }

    final ctrlSalvar = StreamController<ProgressoSync>();
    final salvar = repo
        .substituirCatalogo(
          lista.id,
          catalogo,
          fonteMudou: fonteMudou,
          progresso: (f) => ctrlSalvar.add(
            ProgressoSync(EtapaSync.salvando, 'Organizando o catálogo…', fracao: f),
          ),
        )
        .whenComplete(ctrlSalvar.close);
    yield* ctrlSalvar.stream;
    await salvar;

    final resumo =
        '${catalogo.canais.length} canais • ${catalogo.filmes.length} filmes • '
        '${catalogo.series.length} séries'
        '${catalogo.ignoradas > 0 ? ' • ${catalogo.ignoradas} linhas ignoradas' : ''}'
        '${avisoFinal != null ? '\n$avisoFinal' : ''}'
        '${caixa.aviso != null ? '\n${caixa.aviso}' : ''}';

    if (incluirEpg) {
      yield const ProgressoSync(EtapaSync.guia, 'Carregando o guia de programação…');
      try {
        await atualizarEpg(lista, epgUrlDaLista: catalogo.epgUrl);
      } catch (_) {
        // O guia é opcional: a lista funciona sem ele.
      }
    }
    yield ProgressoSync(EtapaSync.concluido, 'Pronto!', fracao: 1, resumo: resumo);
  }

  /// Login e catálogo pela API Xtream, uma requisição por vez (anti-flood).
  Stream<ProgressoSync> _lerXtream(XtreamClient x, Directory pasta, _Caixa caixa) async* {
    final conta = await x.autenticar();
    caixa.aviso = conta.aviso;
    yield const ProgressoSync(EtapaSync.canais, 'Lendo canais…', fracao: 0.1);
    final cl = await x.categorias(TipoConteudo.aoVivo);
    final canais = await x.canais(pastaTemp: pasta);
    yield const ProgressoSync(EtapaSync.filmes, 'Lendo filmes…', fracao: 0.35);
    final cf = await _ouPadrao(() => x.categorias(TipoConteudo.filme), <CategoriaItem>[]);
    final filmes = await _ouPadrao(() => x.filmes(pastaTemp: pasta), <FilmeItem>[]);
    yield const ProgressoSync(EtapaSync.series, 'Lendo séries…', fracao: 0.6);
    final cs = await _ouPadrao(() => x.categorias(TipoConteudo.serie), <CategoriaItem>[]);
    final series = await _ouPadrao(() => x.series(pastaTemp: pasta), <SerieItem>[]);
    caixa.catalogo = Catalogo(
      categorias: [...cl, ...cf, ...cs],
      canais: canais,
      filmes: filmes,
      series: series,
    );
  }

  static String _seguro(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  Future<T> _ouPadrao<T>(Future<T> Function() f, T padrao) async {
    try {
      return await f();
    } catch (_) {
      return padrao;
    }
  }

  /// Endereço do guia: o da configuração, o da própria lista ou o do Xtream.
  Future<String?> urlEpg(ListaConfig lista, {String? epgUrlDaLista}) async {
    if (lista.epgUrl != null && lista.epgUrl!.trim().isNotEmpty) return lista.epgUrl!.trim();
    final daLista = epgUrlDaLista ?? (await repo.sync(lista.id))?.epgUrl;
    if (daLista != null && daLista.isNotEmpty) return daLista;
    if (lista.tipo == TipoLista.xtream) return clienteXtream(lista).urlXmltv;
    return clienteXtreamDaUrl(lista)?.urlXmltv;
  }

  /// Baixa e lê o XMLTV, guardando só de 6 h atrás até 24 h à frente.
  Future<int> atualizarEpg(ListaConfig lista, {String? epgUrlDaLista}) async {
    final url = await urlEpg(lista, epgUrlDaLista: epgUrlDaLista);
    if (url == null) return 0;
    final dir = await getTemporaryDirectory();
    final caminho = p.join(dir.path, 'epg_${_seguro(lista.id)}.xml');
    await baixarParaArquivo(
      url,
      caminho,
      userAgent: lista.uaEfetivo ?? _uaConfigurado(lista) ?? UserAgents.app(versaoApp),
    );
    final agora = DateTime.now().toUtc();
    final ini = agora.subtract(const Duration(hours: 6));
    final fim = agora.add(const Duration(hours: 24));
    final ajuste = ajusteFusoHoras;
    final r = await Isolate.run(
      () => XmltvParser.lerArquivo(caminho, inicioJanela: ini, fimJanela: fim, ajusteHoras: ajuste),
    );
    await repo.substituirEpg(lista.id, r.programas, r.canaisPorNome);
    try {
      await File(caminho).delete();
    } catch (_) {}
    return r.programas.length;
  }

  /// Download genérico (EPG) em fluxo, com novas tentativas em quedas.
  Future<void> baixarParaArquivo(String url, String destino, {required String userAgent}) async {
    final u = Uri.tryParse(url.trim());
    if (u == null || !(u.scheme == 'http' || u.scheme == 'https')) {
      throw const AppException('Endereço inválido. Ele precisa começar com http:// ou https://');
    }
    for (var tentativa = 0; ; tentativa++) {
      try {
        final r = await http.get(
          u,
          userAgent: userAgent,
          destino: destino,
          timeoutResposta: const Duration(seconds: 180),
          timeoutInatividade: const Duration(seconds: 90),
        );
        if (r.incompleta && tentativa < 3) {
          await Future<void>.delayed(Duration(seconds: 1 << tentativa));
          continue;
        }
        if (r.status >= 400) {
          throw ErroLista('O servidor respondeu com erro (HTTP ${r.status}).', codigo: 'HTTP_${r.status}');
        }
        return;
      } on FalhaRede catch (f) {
        final repetir = f.tipo == TipoFalhaRede.quedaConexao || f.tipo == TipoFalhaRede.timeout;
        if (!repetir || tentativa >= 3) throw erroDeRede(f);
        await Future<void>.delayed(Duration(seconds: 1 << tentativa));
      }
    }
  }

  Future<void> _validarM3u(String caminho) async {
    final f = File(caminho);
    if (!f.existsSync() || f.lengthSync() == 0) {
      throw const AppException('A lista está vazia.');
    }
    final inicio = await f.openRead(0, 4096).fold<List<int>>([], (a, b) => a..addAll(b));
    final a = analisarCorpo(inicio);
    if (a.tipo == TipoCorpo.m3u || M3uParser.pareceM3u(decodificarTexto(inicio))) return;
    if (a.tipo == TipoCorpo.json) {
      throw const AppException('O arquivo tem dados de servidor, não uma lista M3U.');
    }
    if (a.tipo == TipoCorpo.html || a.tipo == TipoCorpo.xuiDebug || a.tipo == TipoCorpo.cloudflare) {
      throw erroDoCorpo(a, 200);
    }
    throw const AppException('O conteúdo não parece uma lista M3U válida.');
  }

  /// Testa a conexão antes de salvar a lista.
  /// Retorna um texto curto para mostrar (ex.: validade da conta do provedor).
  Future<String> testarConexao(ListaConfig lista) async {
    switch (lista.tipo) {
      case TipoLista.xtream:
        final conta = await clienteXtream(lista).autenticar();
        final exp = conta.expiraEm;
        final base = exp == null
            ? 'Conexão OK.'
            : 'Conexão OK. Conta do provedor válida até '
                  '${exp.toLocal().day.toString().padLeft(2, '0')}/'
                  '${exp.toLocal().month.toString().padLeft(2, '0')}/${exp.toLocal().year}.';
        return conta.aviso == null ? base : '$base\n${conta.aviso}';
      case TipoLista.m3u:
        // Servidor Xtream: um login confirma tudo sem baixar a lista inteira.
        final x = clienteXtreamDaUrl(lista);
        if (x != null) {
          final conta = await x.autenticar();
          return 'Conexão OK (servidor Xtream).${conta.aviso == null ? '' : '\n${conta.aviso}'}';
        }
        final dir = await getTemporaryDirectory();
        final destino = p.join(dir.path, 'teste_${_seguro(lista.id)}.m3u');
        final r = await _m3u(lista).baixar(lista.url ?? '', destino, uaPreferido: lista.uaDetectado);
        await _validarM3u(r.arquivo);
        try {
          await File(r.arquivo).delete();
        } catch (_) {}
        return 'Conexão OK.';
      case TipoLista.arquivo:
        final c = lista.caminhoArquivo ?? '';
        await _validarM3u(c);
        final cat = await Isolate.run(() => M3uParser.lerArquivo(c));
        if (cat.vazio) throw const AppException('A lista está vazia ou não tem itens reconhecidos.');
        return 'Lista OK: ${cat.canais.length} canais, ${cat.filmes.length} filmes, ${cat.series.length} séries.';
      case TipoLista.mac:
        throw const AppException('Portal MAC chega na próxima versão.');
    }
  }

  /// Pasta permanente para cópias de arquivos M3U.
  static Future<String> pastaListas() async {
    final dir = await getApplicationSupportDirectory();
    final d = Directory(p.join(dir.path, 'listas'));
    if (!d.existsSync()) d.createSync(recursive: true);
    return d.path;
  }
}

class _Caixa {
  Catalogo? catalogo;
  String? aviso;
  ErroLista? falha;
}
