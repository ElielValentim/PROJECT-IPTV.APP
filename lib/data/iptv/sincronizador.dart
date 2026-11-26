import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/errors.dart';
import '../local/catalogo_repository.dart';
import '../local/listas_store.dart';
import 'm3u_parser.dart';
import 'modelos.dart';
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
    required this.userAgent,
    this.ajusteFusoHoras = 0,
    this.formatoXtream = 'ts',
  });

  final CatalogoRepository repo;
  final String userAgent;
  final int ajusteFusoHoras;
  final String formatoXtream;

  late final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(minutes: 5),
      followRedirects: true,
      maxRedirects: 8,
      headers: {'User-Agent': userAgent},
    ),
  );

  XtreamClient clienteXtream(ListaConfig l) => XtreamClient(
    XtreamCredenciais(servidor: l.servidor ?? '', usuario: l.usuario ?? '', senha: l.senha ?? ''),
    userAgent: userAgent,
  );

  /// Atualiza a lista inteira, informando o progresso.
  Stream<ProgressoSync> sincronizar(ListaConfig lista, {bool incluirEpg = true}) async* {
    if (lista.tipo == TipoLista.mac) {
      throw const AppException('Listas do tipo Portal MAC chegam na próxima versão.');
    }
    yield const ProgressoSync(EtapaSync.conectando, 'Conectando…');

    late Catalogo catalogo;
    if (lista.tipo == TipoLista.xtream) {
      final x = clienteXtream(lista);
      await x.autenticar();
      yield const ProgressoSync(EtapaSync.canais, 'Lendo canais…', fracao: 0.1);
      final cl = await x.categorias(TipoConteudo.aoVivo);
      final canais = await x.canais();
      yield const ProgressoSync(EtapaSync.filmes, 'Lendo filmes…', fracao: 0.35);
      final cf = await _seguro(() => x.categorias(TipoConteudo.filme), <CategoriaItem>[]);
      final filmes = await _seguro(x.filmes, <FilmeItem>[]);
      yield const ProgressoSync(EtapaSync.series, 'Lendo séries…', fracao: 0.6);
      final cs = await _seguro(() => x.categorias(TipoConteudo.serie), <CategoriaItem>[]);
      final series = await _seguro(x.series, <SerieItem>[]);
      catalogo = Catalogo(
        categorias: [...cl, ...cf, ...cs],
        canais: canais,
        filmes: filmes,
        series: series,
      );
    } else {
      String caminho;
      if (lista.tipo == TipoLista.m3u) {
        final ctrl = StreamController<ProgressoSync>();
        final download = baixarParaArquivo(
          lista.url ?? '',
          nome: 'lista_${lista.id}.m3u',
          progresso: (f) => ctrl.add(
            ProgressoSync(EtapaSync.baixando, 'Baixando a lista…', fracao: f),
          ),
        ).whenComplete(ctrl.close);
        yield const ProgressoSync(EtapaSync.baixando, 'Baixando a lista…');
        yield* ctrl.stream;
        caminho = await download;
      } else {
        caminho = lista.caminhoArquivo ?? '';
        if (caminho.isEmpty || !File(caminho).existsSync()) {
          throw const AppException('O arquivo da lista não foi encontrado. Adicione a lista de novo.');
        }
      }
      await _validarM3u(caminho);
      yield const ProgressoSync(EtapaSync.lendo, 'Lendo canais, filmes e séries…');
      catalogo = await Isolate.run(() => M3uParser.lerArquivo(caminho));
    }

    if (catalogo.vazio) {
      throw const AppException('A lista está vazia ou não tem itens reconhecidos.');
    }

    final ctrlSalvar = StreamController<ProgressoSync>();
    final salvar = repo
        .substituirCatalogo(
          lista.id,
          catalogo,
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
        '${catalogo.ignoradas > 0 ? ' • ${catalogo.ignoradas} linhas ignoradas' : ''}';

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

  Future<T> _seguro<T>(Future<T> Function() f, T padrao) async {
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
    return null;
  }

  /// Baixa e lê o XMLTV, guardando só de 6 h atrás até 24 h à frente.
  Future<int> atualizarEpg(ListaConfig lista, {String? epgUrlDaLista}) async {
    final url = await urlEpg(lista, epgUrlDaLista: epgUrlDaLista);
    if (url == null) return 0;
    final caminho = await baixarParaArquivo(url, nome: 'epg_${lista.id}.xml');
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

  /// Baixa em fluxo direto para um arquivo temporário.
  Future<String> baixarParaArquivo(
    String url, {
    required String nome,
    void Function(double? fracao)? progresso,
  }) async {
    final u = url.trim();
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      throw const AppException('Endereço inválido. Ele precisa começar com http:// ou https://');
    }
    final dir = await getTemporaryDirectory();
    final destino = p.join(dir.path, nome.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_'));
    // Até 2 tentativas: servidores atrás do Cloudflare às vezes fecham a
    // conexão no meio de listas grandes.
    for (var tentativa = 1; ; tentativa++) {
      try {
        await _dio.download(
          u,
          destino,
          onReceiveProgress: (rec, total) {
            progresso?.call(total > 0 ? rec / total : null);
          },
        );
        break;
      } on DioException catch (e) {
        final queda = e.type == DioExceptionType.unknown ||
            e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.receiveTimeout;
        if (queda && tentativa < 2) {
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }
        _erroDownload(e);
      }
    }
    return destino;
  }

  Never _erroDownload(DioException e) {
    {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        throw const AppException('O servidor recusou o acesso à lista (usuário/senha errados ou conta vencida).');
      }
      if (code == 404) throw const AppException('Lista não encontrada nesse endereço.');
      throw AppException(mensagemAmigavel(e));
    }
  }

  Future<void> _validarM3u(String caminho) async {
    final f = File(caminho);
    if (!f.existsSync() || f.lengthSync() == 0) {
      throw const AppException('A lista está vazia.');
    }
    final inicio = await f
        .openRead(0, 4096)
        .fold<List<int>>([], (a, b) => a..addAll(b));
    final texto = String.fromCharCodes(inicio);
    if (!M3uParser.pareceM3u(texto)) {
      final erroPainel = erroDoPainel(texto);
      if (erroPainel != null) throw erroPainel;
      final t = texto.trimLeft().toLowerCase();
      if (t.startsWith('<')) {
        throw const AppException('O endereço respondeu uma página, não uma lista M3U. Confira a URL.');
      }
      if (t.startsWith('{') || t.startsWith('[')) {
        throw const AppException('O endereço respondeu dados de servidor, não uma lista M3U.');
      }
      throw const AppException('O conteúdo não parece uma lista M3U válida.');
    }
  }

  /// Testa a conexão antes de salvar a lista.
  /// Retorna um texto curto para mostrar (ex.: validade da conta do provedor).
  Future<String> testarConexao(ListaConfig lista) async {
    switch (lista.tipo) {
      case TipoLista.xtream:
        final conta = await clienteXtream(lista).autenticar();
        final exp = conta.expiraEm;
        return exp == null
            ? 'Conexão OK.'
            : 'Conexão OK. Conta do provedor válida até '
                  '${exp.toLocal().day.toString().padLeft(2, '0')}/'
                  '${exp.toLocal().month.toString().padLeft(2, '0')}/${exp.toLocal().year}.';
      case TipoLista.m3u:
        final caminho = await baixarParaArquivo(lista.url ?? '', nome: 'teste_${lista.id}.m3u');
        await _validarM3u(caminho);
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
