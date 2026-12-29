import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vnexus_tv/core/errors.dart';
import 'package:vnexus_tv/data/iptv/modelos.dart';
import 'package:vnexus_tv/data/iptv/sincronizador.dart';
import 'package:vnexus_tv/data/local/catalogo_repository.dart';
import 'package:vnexus_tv/data/local/database.dart';
import 'package:vnexus_tv/data/local/listas_store.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/data/supabase/acesso_controller.dart';
import 'package:vnexus_tv/data/supabase/lista_conta_api.dart';
import 'package:vnexus_tv/data/supabase/modelos_acesso.dart';
import 'package:vnexus_tv/features/listas/listas_controller.dart';

/// Servidor de mentira: uma lista por conta, como no contrato §10.
class _Servidor implements ListaContaApi {
  final contas = <String, ListaConfig?>{};
  String uid = 'conta-a';
  ErroPainel? falha;
  int leituras = 0;
  int _versao = 0;
  final versoesRecebidas = <String?>[];

  void _falhar() {
    if (falha != null) throw falha!;
  }

  String novaVersao() => '2026-12-24T00:00:${(++_versao).toString().padLeft(2, '0')}+00:00';

  void doAdmin(String servidor, {String conta = 'conta-a'}) => contas[conta] = ListaConfig.daConta({
    'id': 'id-$conta', 'nome': 'Do admin', 'tipo': 'xtream', 'origem': 'admin', 'atualizado_em': novaVersao(),
    'dados': {'servidor': servidor, 'usuario': 'u', 'senha': 's'},
  });

  @override
  Future<ListaConfig?> ler() async {
    leituras++;
    final de = uid;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    _falhar();
    return contas[de];
  }

  @override
  Future<ListaConfig> gravar(ListaConfig l, {String? versao}) async {
    _falhar();
    versoesRecebidas.add(versao);
    final atual = contas[uid];
    if (atual?.doAdmin ?? false) throw const ErroPainel('lista_do_admin', 'x');
    if (versao != null && versao != atual?.versaoConta) throw const ErroPainel('conflito', 'x');
    return contas[uid] = l.naContaCom(id: 'id-$uid', versao: novaVersao());
  }

  @override
  Future<void> remover() async {
    _falhar();
    if (contas[uid]?.doAdmin ?? false) throw const ErroPainel('lista_do_admin', 'x');
    contas[uid] = null;
  }

  @override
  Future<bool> pedirRemocao({required String plataforma, required String versaoApp}) async => true;
}

class _Acesso extends AcessoController {
  _Acesso(this.inicial);
  final EstadoAcesso inicial;
  @override
  EstadoAcesso build() => inicial;
  void mudar(EstadoAcesso e) => state = e;
}

class _Sincronizador extends Sincronizador {
  _Sincronizador(CatalogoRepository repo) : super(repo: repo, userAgent: '', versaoApp: '1');
  final pedidos = <(String?, bool)>[];
  Catalogo catalogo = const Catalogo();

  @override
  Stream<ProgressoSync> sincronizar(ListaConfig lista, {bool incluirEpg = true, bool fonteMudou = false}) async* {
    pedidos.add((lista.servidor, fonteMudou));
    await repo.substituirCatalogo(lista.id, catalogo, fonteMudou: fonteMudou);
    yield const ProgressoSync(EtapaSync.guia, '');
    yield const ProgressoSync(EtapaSync.concluido, '');
  }
}

EstadoAcesso liberado(String usuario) => EstadoAcesso(
  decisao: DecisaoAcesso.liberado,
  info: InfoAcesso.fromMap({'autenticado': true, 'perfil_encontrado': true, 'usuario': usuario}),
);

const _semSessao = EstadoAcesso(decisao: DecisaoAcesso.semSessao);

ListaConfig propria(String id, String servidor, {TipoLista tipo = TipoLista.xtream}) => ListaConfig(
  id: id, nome: 'Minha', tipo: tipo, origem: OrigemLista.usuario, servidor: servidor, usuario: 'u', senha: 's',
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Servidor servidor;
  late AppDatabase db;
  late SharedPreferences prefs;
  late _Sincronizador sinc;
  late ProviderContainer c;
  String? uid;

  /// Espera o que está em andamento. Com o computador ocupado, a leitura da
  /// conta pode passar dos 60 ms: aí espera até ela terminar.
  Future<void> calma() async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    for (var i = 0; i < 150 && !c.read(listasProvider).contaLida; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<void> abrir({EstadoAcesso? acesso, bool esperar = true}) async {
    prefs = await SharedPreferences.getInstance();
    final repo = CatalogoRepository(db);
    sinc = _Sincronizador(repo);
    c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      databaseProvider.overrideWithValue(db),
      catalogoRepositoryProvider.overrideWithValue(repo),
      sincronizadorProvider.overrideWithValue(sinc),
      listaContaApiProvider.overrideWithValue(servidor),
      uidContaProvider.overrideWithValue(() => uid),
      acessoProvider.overrideWith(() => _Acesso(acesso ?? liberado('a'))),
    ]);
    addTearDown(c.dispose);
    c.listen(listasProvider, (_, _) {});
    if (esperar) await calma();
  }

  EstadoListas estado() => c.read(listasProvider);
  ListasController ctrl() => c.read(listasProvider.notifier);
  _Acesso acesso() => c.read(acessoProvider.notifier) as _Acesso;
  Future<List<ListaConfig>> guardadas() => c.read(listasStoreProvider).listasDaConta();
  CatalogoRepository repo() => c.read(catalogoRepositoryProvider);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    servidor = _Servidor();
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    uid = 'conta-a';
  });

  test('a lista da conta aparece no aparelho novo; sem lista, só depois da resposta', () async {
    servidor.doAdmin('http://um.invalid');
    await abrir(esperar: false);
    expect(estado().contaLida, isFalse);
    await calma();
    expect(estado().contaLida, isTrue);
    expect(estado().ativa!.id, 'admin-id-conta-a');
    expect((await guardadas()).single.servidor, 'http://um.invalid');
  });

  test('cadastrar grava na conta com id da conta; segunda lista é recusada', () async {
    await abrir();
    final l = await ctrl().adicionar(propria('u-1', 'http://um.invalid'));
    expect(l.id, 'admin-id-conta-a');
    expect(estado().ativaId, l.id);
    expect(servidor.contas['conta-a']!.origem, OrigemLista.usuario);
    await expectLater(ctrl().adicionar(propria('u-2', 'http://dois.invalid')), throwsA(isA<AppException>()));
    await expectLater(ctrl().adicionar(propria('u-3', '', tipo: TipoLista.arquivo)), throwsA(isA<AppException>()));
    expect(servidor.contas['conta-a']!.servidor, 'http://um.invalid');
  });

  test('outro aparelho cadastrou antes: a lista dele não é trocada', () async {
    await abrir();
    servidor.contas['conta-a'] = propria('u-9', 'http://dele.invalid').naContaCom(id: 'id-conta-a', versao: servidor.novaVersao());
    await expectLater(ctrl().adicionar(propria('u-1', 'http://meu.invalid')), throwsA(isA<AppException>()));
    expect(estado().daConta!.servidor, 'http://dele.invalid');
    expect(servidor.versoesRecebidas, isEmpty);
  });

  test('arquivo fica só no aparelho', () async {
    await abrir();
    await ctrl().adicionar(propria('u-3', '', tipo: TipoLista.arquivo));
    expect(servidor.contas['conta-a'], isNull);
    expect(estado().ativaId, 'u-3');
  });

  test('lista do admin não é editada nem removida pelo cliente', () async {
    servidor.doAdmin('http://um.invalid');
    await abrir();
    final l = estado().daConta!;
    await expectLater(ctrl().editar(l), throwsA(isA<AppException>()));
    await expectLater(ctrl().editar(propria(l.id, 'http://x.invalid')), throwsA(isA<AppException>()));
    await expectLater(ctrl().remover(l.id), throwsA(isA<AppException>()));
    expect(await ctrl().pedirRemocao(), isTrue);
    expect(servidor.contas['conta-a']!.servidor, 'http://um.invalid');
  });

  test('editar manda a versão lida; no conflito mostra a que está valendo', () async {
    await abrir();
    final l = await ctrl().adicionar(propria('u-1', 'http://um.invalid'));
    await ctrl().editar(propria(l.id, 'http://dois.invalid'));
    await calma();
    expect(servidor.versoesRecebidas.last, l.versaoConta);
    expect(sinc.pedidos.last, ('http://dois.invalid', true));

    servidor.contas['conta-a'] = propria('x', 'http://outro.invalid').naContaCom(id: 'id-conta-a', versao: servidor.novaVersao());
    await expectLater(ctrl().editar(propria(l.id, 'http://tres.invalid')), throwsA(isA<ErroPainel>()));
    expect(estado().daConta!.servidor, 'http://outro.invalid');
    await calma();
  });

  test('sem internet: a cópia continua e gravar é recusado', () async {
    servidor.doAdmin('http://um.invalid');
    await abrir();
    c.dispose();
    servidor.falha = const ErroPainel('sem_internet', 'Sem conexão');
    await abrir();
    expect(estado().ativa!.servidor, 'http://um.invalid');
    expect(estado().erroConta, 'Sem conexão');
    expect(estado().contaLida, isTrue);
  });

  test('sem internet e sem lista: cadastrar falha e nada fica pela metade', () async {
    servidor.falha = const ErroPainel('sem_internet', 'Sem conexão');
    await abrir();
    await expectLater(ctrl().adicionar(propria('u-1', 'http://um.invalid')), throwsA(isA<ErroPainel>()));
    expect(estado().listas, isEmpty);
  });

  test('outra conta entra no mesmo aparelho: a lista da anterior some na hora e não sobe', () async {
    servidor.doAdmin('http://de-a.invalid');
    await abrir();
    acesso().mudar(_semSessao);
    uid = servidor.uid = 'conta-b';
    acesso().mudar(liberado('b'));
    expect(estado().listas, isEmpty);
    expect(estado().contaLida, isFalse);
    await calma();
    expect(estado().listas, isEmpty);
    expect(estado().contaLida, isTrue);
    expect(await guardadas(), isEmpty);
    expect(servidor.contas['conta-b'], isNull);
  });

  test('app aberto já com outra conta: a cópia da anterior não aparece', () async {
    servidor.doAdmin('http://de-a.invalid');
    await abrir();
    c.dispose();
    uid = servidor.uid = 'conta-b';
    servidor.falha = const ErroPainel('sem_internet', 'Sem conexão');
    await abrir(acesso: liberado('b'));
    expect(estado().listas, isEmpty);
    expect(await guardadas(), isEmpty);
  });

  test('aparelho desconectado: a cópia sai; ao entrar de novo, volta com os favoritos', () async {
    servidor.doAdmin('http://um.invalid');
    await abrir();
    final id = estado().ativaId!;
    sinc.catalogo = const Catalogo(filmes: [FilmeItem(id: '1', nome: 'Sing 2', categoriaId: 'c', ano: 2021)]);
    await c.read(syncProvider.notifier).sincronizar(estado().ativa!);
    await repo().alternarFavorito(id, 'filme', '1');

    c.read(eventosTempoRealProvider).add(eventoAparelhoRemovido);
    acesso().mudar(_semSessao);
    await calma();
    expect(estado().listas, isEmpty);
    expect(await guardadas(), isEmpty);
    expect(await repo().sync(id), isNull);

    acesso().mudar(liberado('a'));
    await calma();
    expect(estado().ativaId, id);
    await c.read(syncProvider.notifier).sincronizar(estado().ativa!);
    expect(await repo().favoritos(id, 'filme'), ['1']);
  });

  test('admin remove e o cliente adiciona outra: favoritos e bloqueios acham o item novo', () async {
    servidor.doAdmin('http://um.invalid');
    await abrir();
    final id = estado().ativaId!;
    sinc.catalogo = const Catalogo(
      categorias: [CategoriaItem(tipo: TipoConteudo.filme, id: '7', nome: 'Terror')],
      filmes: [FilmeItem(id: '1', nome: 'Sing 2', categoriaId: '7', ano: 2021)],
    );
    await c.read(syncProvider.notifier).sincronizar(estado().ativa!);
    await repo().alternarFavorito(id, 'filme', '1');
    await prefs.setStringList('parental.bloqueadas.$id', ['movie:7']);

    servidor.contas['conta-a'] = null;
    c.read(eventosTempoRealProvider).add('listas');
    // Espera acontecer (até 5 s): com a máquina ocupada, um tempo fixo falhava.
    for (var i = 0; i < 50 && estado().listas.isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(estado().listas, isEmpty);

    final nova = await ctrl().adicionar(propria('u-1', 'http://dois.invalid'));
    expect(nova.id, id);
    sinc.catalogo = const Catalogo(
      categorias: [CategoriaItem(tipo: TipoConteudo.filme, id: '7', nome: 'Comédia'), CategoriaItem(tipo: TipoConteudo.filme, id: '30', nome: 'TERROR')],
      filmes: [FilmeItem(id: '1', nome: 'Outro', categoriaId: '7'), FilmeItem(id: '55', nome: 'Sing 2 (2021) FHD', categoriaId: '30')],
    );
    await c.read(syncProvider.notifier).sincronizar(nova);
    expect(await repo().favoritos(id, 'filme'), ['55']);
    expect(prefs.getStringList('parental.bloqueadas.$id'), ['movie:30']);
  });

  test('tempo real: só senha nova baixa de novo sem procurar por nome; "Atualizar" também', () async {
    servidor.doAdmin('http://um.invalid');
    await abrir();
    final l = estado().daConta!;
    servidor.contas['conta-a'] = ListaConfig.fromMap({...l.toMap(), 'senha': 'nova', 'versaoConta': 'v2'});
    await ctrl().recarregarConta();
    await calma();
    expect(sinc.pedidos, [('http://um.invalid', false)]);
    servidor.doAdmin('http://um.invalid'); // só atualizado_em e a senha de antes
    await ctrl().recarregarConta();
    await calma();
    expect(sinc.pedidos, hasLength(2));
    await ctrl().recarregarConta();
    await calma();
    expect(sinc.pedidos, hasLength(2));
  });

  test('lista do aparelho nunca sobe sozinha; com a confirmação, leva os favoritos', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await abrir();
    await c.read(listasStoreProvider).salvarListasDoUsuario([propria('u-velha', 'http://um.invalid')]);
    c.dispose();
    await abrir();
    expect(estado().ativaId, 'u-velha');
    expect(servidor.contas['conta-a'], isNull);
    sinc.catalogo = const Catalogo(filmes: [FilmeItem(id: '1', nome: 'Sing 2', categoriaId: 'c')]);
    await c.read(syncProvider.notifier).sincronizar(estado().ativa!);
    await repo().alternarFavorito('u-velha', 'filme', '1');
    await prefs.setBool('vod.u-velha.autoProximo', false);

    await ctrl().guardarNaConta('u-velha');
    expect(estado().listas.single.id, 'admin-id-conta-a');
    expect(estado().ativaId, 'admin-id-conta-a');
    expect(await repo().favoritos('admin-id-conta-a', 'filme'), ['1']);
    expect(prefs.getBool('vod.admin-id-conta-a.autoProximo'), isFalse);
    expect(await c.read(listasStoreProvider).listasDoUsuario(), isEmpty);
  });

  test('acesso negado (sem vaga) e depois liberado: lê a conta de novo', () async {
    servidor.doAdmin('http://um.invalid');
    servidor.falha = const ErroPainel('fora_das_vagas', 'Sem vaga');
    await abrir(acesso: EstadoAcesso(decisao: DecisaoAcesso.limiteTelas, info: liberado('a').info));
    expect(estado().listas, isEmpty);
    servidor.falha = null;
    acesso().mudar(liberado('a'));
    expect(estado().contaLida, isFalse);
    await calma();
    expect(estado().ativa, isNotNull);
  });

  test('conta excluída: apaga tudo, inclusive o que estava guardado', () async {
    servidor.doAdmin('http://um.invalid');
    await abrir();
    c.read(eventosTempoRealProvider).add(eventoContaRemovida);
    await calma();
    expect(estado().listas, isEmpty);
    expect(await guardadas(), isEmpty);
  });
}
