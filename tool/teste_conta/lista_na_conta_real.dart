// Teste da lista na conta (APP-10) com a conta de teste e o painel real.
// Rode só pelo tool\teste_conta\testar_lista_na_conta.ps1: a senha é digitada
// lá, oculta, e chega aqui pela memória do processo. Nada é gravado em arquivo
// e tudo o que aparece na tela sai mascarado.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vnexus_tv/core/env.dart';
import 'package:vnexus_tv/data/iptv/modelos.dart';
import 'package:vnexus_tv/data/iptv/sincronizador.dart';
import 'package:vnexus_tv/data/local/armazenamento_seguro.dart';
import 'package:vnexus_tv/data/local/catalogo_repository.dart';
import 'package:vnexus_tv/data/local/database.dart';
import 'package:vnexus_tv/data/local/listas_store.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/data/supabase/acesso_controller.dart';
import 'package:vnexus_tv/data/supabase/auth_repository.dart';
import 'package:vnexus_tv/data/supabase/lista_conta_api.dart';
import 'package:vnexus_tv/data/supabase/modelos_acesso.dart';
import 'package:vnexus_tv/features/listas/listas_controller.dart';

import 'painel_simulado.dart';

typedef Resposta = ({int status, Map<String, dynamic> corpo});

const _rota = '/api/app/lista';

// ------------------------------------------------------------------ máscara
String mascara(Object? v) {
  final s = '$v';
  return s.length <= 2 ? '***' : '${s.substring(0, 2)}***';
}

/// Só passam inteiros os campos que não identificam ninguém.
Object? mascarar(Object? v, [String chave = '']) => switch (v) {
  final Map m => {for (final e in m.entries) '${e.key}': mascarar(e.value, '${e.key}')},
  final List l => [for (final x in l) mascarar(x, chave)],
  null || bool() || num() => v,
  _ => const {'erro', 'campo', 'tipo', 'origem', 'atualizado_em', 'pedido', 'motivo'}.contains(chave)
      ? v
      : chave == 'senha'
      ? '***'
      : mascara(v),
};

String trecho(Resposta r) => '${r.status} ${jsonEncode(mascarar(r.corpo))}';

// ---------------------------------------------------------------- relatório
var _falhas = 0;
void dizer(String s) => stdout.writeln(s);
void item(String nome, bool? ok, [String detalhe = '']) {
  if (ok == false) _falhas++;
  dizer('[${ok == null ? 'NAO TESTADO' : ok ? 'OK' : 'FALHOU'}] $nome${detalhe.isEmpty ? '' : '\n      $detalhe'}');
}

// ------------------------------------------------- um aparelho independente
class _Prefs implements SharedPreferences {
  final _m = <String, Object>{};
  @override
  Object? get(String key) => _m[key];
  @override
  String? getString(String key) => _m[key] as String?;
  @override
  bool? getBool(String key) => _m[key] as bool?;
  @override
  int? getInt(String key) => _m[key] as int?;
  @override
  List<String>? getStringList(String key) => _m[key] as List<String>?;
  @override
  bool containsKey(String key) => _m.containsKey(key);
  @override
  Set<String> getKeys() => _m.keys.toSet();
  @override
  Future<bool> setString(String key, String value) async => (_m[key] = value) == value;
  @override
  Future<bool> setBool(String key, bool value) async => (_m[key] = value) == value;
  @override
  Future<bool> setInt(String key, int value) async => (_m[key] = value) == value;
  @override
  Future<bool> setStringList(String key, List<String> value) async => (_m[key] = value) == value;
  @override
  Future<bool> remove(String key) async {
    _m.remove(key);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Cofre do aparelho só na memória.
class _Cofre implements FlutterSecureStorage {
  final _m = <String, String?>{};
  @override
  dynamic noSuchMethod(Invocation i) {
    final k = i.namedArguments[#key] as String?;
    if (i.memberName == #read) return Future<String?>.value(_m[k]);
    if (i.memberName == #write) {
      _m[k!] = i.namedArguments[#value] as String?;
      return Future<void>.value();
    }
    return super.noSuchMethod(i);
  }
}

class _Acesso extends AcessoController {
  @override
  EstadoAcesso build() => EstadoAcesso(
    decisao: DecisaoAcesso.liberado,
    info: InfoAcesso.fromMap({'autenticado': true, 'perfil_encontrado': true, 'usuario': 'teste'}),
  );
}

/// Catálogo inventado conforme o servidor fictício; nada é baixado.
class _Sincronizador extends Sincronizador {
  _Sincronizador(CatalogoRepository repo) : super(repo: repo, userAgent: '', versaoApp: '1');

  static const um = Catalogo(
    canais: [CanalItem(id: '10', nome: 'Canal Um HD', categoriaId: 'c')],
    filmes: [FilmeItem(id: '1', nome: 'Filme Teste 2', categoriaId: 'c', ano: 2021), FilmeItem(id: '2', nome: 'So na antiga', categoriaId: 'c')],
    series: [SerieItem(id: '5', nome: 'Serie Teste', categoriaId: 'c', ano: 2020)],
  );

  /// Os mesmos ids com outros itens, como num outro provedor.
  static const dois = Catalogo(
    canais: [CanalItem(id: '10', nome: 'Outro canal', categoriaId: 'c'), CanalItem(id: '77', nome: 'Canal Um FHD', categoriaId: 'c')],
    filmes: [FilmeItem(id: '1', nome: 'Outro filme', categoriaId: 'c'), FilmeItem(id: '90', nome: 'Filme Teste 2 (2021)', categoriaId: 'c')],
    series: [SerieItem(id: '5', nome: 'Outra serie', categoriaId: 'c'), SerieItem(id: '60', nome: 'Serie Teste (2020)', categoriaId: 'c')],
  );

  @override
  Stream<ProgressoSync> sincronizar(ListaConfig lista, {bool incluirEpg = true, bool fonteMudou = false}) async* {
    await repo.substituirCatalogo(lista.id, lista.servidor!.contains('dois') ? dois : um, fonteMudou: fonteMudou);
    yield const ProgressoSync(EtapaSync.guia, '');
    yield const ProgressoSync(EtapaSync.concluido, '');
  }
}

class Aparelho {
  Aparelho(this.nome, this.sb, this.base) : deviceId = idDe(nome) {
    cliente = ClientePainel(token: ({bool renovar = false}) async => sb.auth.currentSession?.accessToken, deviceId: () async => deviceId, base: base);
    api = ListaContaApi(cliente);
  }
  final String nome;
  final SupabaseClient sb;
  final String base;
  final String deviceId;
  late final ClientePainel cliente;
  late final ListaContaApi api;
  final db = AppDatabase(NativeDatabase.memory());
  late final repo = CatalogoRepository(db);
  ProviderContainer? _c;
  RealtimeChannel? _canal;
  var avisos = 0;
  final aoVivo = Completer<bool>();

  /// O mesmo id em toda execução: o aparelho do primeiro login é o do teste.
  static String idDe(String nome) => sha256.convert(utf8.encode('vnexustv-teste-app10:$nome')).toString().substring(0, 32);

  static String _hex32() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  ProviderContainer get c => _c!;
  EstadoListas get estado => c.read(listasProvider);
  ListasController get ctrl => c.read(listasProvider.notifier);

  /// Abre o app de verdade (controlador, banco e cópia local) neste aparelho.
  Future<void> abrir({required bool tempoReal}) async {
    _c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(_Prefs()),
      armazenamentoSeguroProvider.overrideWithValue(_Cofre()),
      databaseProvider.overrideWithValue(db),
      catalogoRepositoryProvider.overrideWithValue(repo),
      sincronizadorProvider.overrideWithValue(_Sincronizador(repo)),
      supabaseProvider.overrideWithValue(sb),
      listaContaApiProvider.overrideWithValue(api),
      acessoProvider.overrideWith(_Acesso.new),
    ]);
    c.listen(listasProvider, (_, _) {});
    if (tempoReal) {
      // Mesma escuta do AcessoController: só avisa, o conteúdo vem pelo GET.
      _canal = sb.channel('teste-$nome')
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'listas',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'usuario_id', value: sb.auth.currentUser!.id),
          callback: (_) {
            avisos++;
            c.read(eventosTempoRealProvider).add('listas');
          },
        )
        ..subscribe((s, _) {
          if (!aoVivo.isCompleted && s != RealtimeSubscribeStatus.closed) aoVivo.complete(s == RealtimeSubscribeStatus.subscribed);
        });
    }
    await esperar(() => estado.contaLida);
  }

  /// Espera o aviso em tempo real; sem ele, faz a releitura que o app faz
  /// sozinho a cada 10 minutos. Devolve como chegou.
  Future<String> ate(bool Function() pronto) async {
    if (_canal != null && await esperar(pronto, segundos: 20)) return 'pelo aviso em tempo real';
    await ctrl.recarregarConta();
    return await esperar(pronto, segundos: 5) ? 'só na releitura (sem aviso em tempo real)' : 'não chegou';
  }

  Future<void> sincronizar() => c.read(syncProvider.notifier).sincronizar(estado.ativa!);

  Future<void> usar(String l) async {
    for (final (t, id) in [('canal', '10'), ('filme', '1'), ('serie', '5')]) {
      await repo.alternarFavorito(l, t, id);
    }
    await repo.salvarProgresso(listaId: l, chave: 'filme:1', tipo: 'filme', titulo: 'Filme Teste 2', posicao: const Duration(minutes: 30), duracao: const Duration(minutes: 100));
    await repo.salvarProgresso(
      listaId: l, chave: 'ep:500', tipo: 'episodio', titulo: 'Serie Teste', posicao: const Duration(minutes: 5),
      duracao: const Duration(minutes: 40), extra: {'serieId': '5', 'serieNome': 'Serie Teste', 'temporada': 1, 'numero': 3},
    );
  }

  /// Favoritos (canal, filme, série) e posições do filme e do episódio.
  Future<String> pessoais(String l, String serie, String ep1x3) async {
    await repo.religarEpisodios(l, serie, [EpisodioItem(id: ep1x3, serieId: serie, temporada: 1, numero: 3, titulo: 'E3')]);
    final fav = [for (final t in ['canal', 'filme', 'serie']) (await repo.favoritos(l, t)).join('+')].join(',');
    final cont = [for (final p in await repo.continuarAssistindo(l)) '${p.chave}@${p.posicaoMs ~/ 60000}min']..sort();
    return 'favoritos $fav; continuar ${cont.join(', ')}';
  }

  Future<void> fechar() async {
    if (_canal != null) await sb.removeChannel(_canal!).timeout(const Duration(seconds: 5), onTimeout: () => 'timed out');
    _c?.dispose();
    await db.close();
  }
}

Future<bool> esperar(bool Function() pronto, {int segundos = 20}) async {
  final fim = DateTime.now().add(Duration(seconds: segundos));
  while (!pronto()) {
    if (DateTime.now().isAfter(fim)) return false;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return true;
}

ListaConfig ficticia(String host, {String nome = 'Lista de teste'}) => ListaConfig(
  id: 'nova', nome: nome, tipo: TipoLista.xtream, origem: OrigemLista.usuario,
  servidor: 'http://$host.invalid', usuario: 'ficticio', senha: 'ficticia',
);

Map<String, Object?> corpoPut(ListaConfig l) => {'nome': l.nome, 'tipo': l.tipo.name, 'dados': ListaContaApi.dadosParaConta(l)};

void main() {
  test('lista na conta', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null; // rede de verdade
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final env = Platform.environment;
    final ensaio = env['VNX_TESTE_ENSAIO'];
    final usuario = ensaio != null ? 'ensaio' : env['VNX_TESTE_USUARIO'] ?? '';
    final senha = ensaio != null ? 'ensaio' : env['VNX_TESTE_SENHA'] ?? '';
    final soLimpar = env['VNX_TESTE_LIMPAR'] == '1';
    final soLogin = env['VNX_TESTE_PRIMEIRO_LOGIN'] == '1';
    if (usuario.isEmpty || senha.isEmpty) fail('Rode pelo testar_lista_na_conta.ps1.');

    final falso = ensaio == null ? null : await PainelSimulado.abrir(listaDoAdmin: ensaio == 'admin');
    final urlSb = falso?.base ?? Env.supabaseUrl;
    final base = falso?.base ?? urlPainel;
    dizer(ensaio != null ? '== ENSAIO com painel simulado ==' : '== Painel real, conta ${mascara(usuario)} ==');

    final sessoes = <SupabaseClient>[];
    final criados = <String>[]; // ids das linhas de aparelho que este teste criou
    Aparelho? a, b;
    var minhaLista = false;

    Future<SupabaseClient> entrar() async {
      final sb = SupabaseClient(urlSb, falso == null ? Env.supabaseAnonKey : 'x', authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit));
      sessoes.add(sb);
      await AuthRepository(sb).entrar(usuario, senha);
      return sb;
    }

    Future<Map> registrar(SupabaseClient sb, String id, String nome) async {
      final r = await sb.rpc<dynamic>('registrar_aparelho', params: {
        'p_device_id': id, 'p_nome': nome, 'p_plataforma': 'windows', 'p_modelo': 'Teste APP-10', 'p_versao_app': '1.0.11',
      }) as Map;
      if (r['aparelho_id'] != null) criados.add('${r['aparelho_id']}');
      return r;
    }

    try {
      // 1. Login
      try {
        a = Aparelho('Teste A', await entrar(), base);
        if (!soLogin) b = Aparelho('Teste B', await entrar(), base);
        item(soLogin ? '1. Login' : '1. Login em duas instâncias', true);
      } catch (e) {
        item('1. Login', false, '$e');
        return;
      }
      final rA = await registrar(a.sb, a.deviceId, a.nome);
      item('1. Aparelho A registrado e dentro das vagas', rA['ok'] == true && rA['permitido'] == true, jsonEncode(mascarar(rA)));
      if (soLogin) {
        dizer('      device_id: termina em ${a.deviceId.substring(28)}');
        dizer('      vagas: ${rA['permitido'] == true ? 'DENTRO' : 'FORA'} (${rA['aparelhos_ativos']} aparelho(s) de ${rA['telas_permitidas']} telas)');
        criados.clear(); // fica registrado para o painel conferir; sai no teste completo
        return;
      }
      if (rA['permitido'] != true) {
        dizer('Parei: sem vaga para o aparelho de teste. Desconecte um aparelho da conta ou aumente as telas.');
        return;
      }

      final inicial = await a.cliente.chamar('GET', _rota);
      final deTeste = Uri.tryParse('${(inicial.corpo['dados'] as Map?)?['servidor']}')?.host.endsWith('.invalid') ?? false;
      if (soLimpar) {
        if (inicial.status == 200 && inicial.corpo['origem'] == 'usuario' && deTeste) {
          final r = await a.cliente.chamar('DELETE', _rota);
          item('Limpeza da lista de teste', r.status == 200, trecho(r));
        } else {
          item('Limpeza: nada de teste para apagar', true, trecho(inicial));
        }
        return;
      }

      // 6 (parte 1). Sem login e aparelho desconhecido
      Future<Resposta> com(String? token, String id) =>
          ClientePainel(token: ({bool renovar = false}) async => token, deviceId: () async => id, base: base).chamar('GET', _rota);
      final rSem = await _semCabecalho('$base$_rota');
      item('6. Sem login: 401 sem_login', rSem.status == 401 && rSem.corpo['erro'] == 'sem_login', trecho(rSem));
      final rRuim = await com('token-invalido', a.deviceId);
      item('6. Token inválido: 401 sem_login', rRuim.status == 401 && rRuim.corpo['erro'] == 'sem_login', trecho(rRuim));
      final rDesc = await com(a.sb.auth.currentSession!.accessToken, Aparelho._hex32());
      item('6. Aparelho não registrado: 403', rDesc.status == 403 && rDesc.corpo['erro'] == 'aparelho_nao_registrado', trecho(rDesc));

      // 6 (parte 2). Fora das vagas: ocupa as telas que sobrarem
      final vagas = (rA['telas_permitidas'] as num?)?.toInt() ?? 1;
      b!;
      final rB = await registrar(b.sb, b.deviceId, b.nome);
      final bEntra = rB['permitido'] == true;
      String? fora = bEntra ? null : b.deviceId;
      for (var i = 0; fora == null && i < vagas && criados.length < 12; i++) {
        final id = Aparelho.idDe('Teste extra ${i + 1}');
        final r = await registrar(a.sb, id, 'Teste extra ${i + 1}');
        if (r['ok'] != true) break;
        if (r['permitido'] != true) fora = id;
      }
      if (fora == null) {
        item('6. Aparelho fora das vagas: 403', null, 'O plano tem $vagas telas; não deu para passar do limite.');
      } else {
        final r = await com(a.sb.auth.currentSession!.accessToken, fora);
        item('6. Aparelho fora das vagas: 403', r.status == 403 && r.corpo['erro'] == 'fora_das_vagas', trecho(r));
      }

      // 5 (parte 1). Lista do admin: pedido de remoção e recusas
      if (inicial.status == 200 && inicial.corpo['origem'] == 'admin') {
        dizer('A conta tem lista enviada pelo admin: ${trecho(inicial)}');
        Future<Resposta> pedir() => a!.cliente.chamar('POST', '$_rota/pedido-remocao', corpo: {'plataforma': 'windows', 'versao_app': '1.0.11'});
        final p1 = await pedir();
        item('5. Pedido de remoção aceito', p1.status == 200 && p1.corpo['ok'] == true, trecho(p1));
        final p2 = await pedir();
        item('5. Segundo pedido: já existia', p2.status == 200 && p2.corpo['pedido'] == 'ja_existia', trecho(p2));
        final g = await a.cliente.chamar('PUT', _rota, corpo: corpoPut(ficticia('lista-teste-um')));
        item('5. Trocar a lista do admin: 403 lista_do_admin', g.status == 403 && g.corpo['erro'] == 'lista_do_admin', trecho(g));
        final d = await a.cliente.chamar('DELETE', _rota);
        item('5. Apagar a lista do admin: 403 lista_do_admin', d.status == 403 && d.corpo['erro'] == 'lista_do_admin', trecho(d));
        dizer('Parei aqui: remova a lista desta conta no painel e rode de novo para os itens 2 a 6.');
        return;
      }
      if (inicial.status == 200 && !deTeste) {
        dizer('Parei: a conta já tem uma lista própria que não é de teste. Não mexi nela. ${trecho(inicial)}');
        item('2. Conta sem lista para começar', false);
        return;
      }
      if (inicial.status == 200) await a.cliente.chamar('DELETE', _rota);
      final vazia = await a.cliente.chamar('GET', _rota);
      item('2. Conta sem lista: 404 sem_lista', vazia.status == 404 && vazia.corpo['erro'] == 'sem_lista', trecho(vazia));
      if (vazia.status != 404) return;

      await a.abrir(tempoReal: false);
      if (bEntra) {
        await b.abrir(tempoReal: falso == null);
        if (falso == null) {
          final vivo = await b.aoVivo.future.timeout(const Duration(seconds: 15), onTimeout: () => false);
          item('3. Aparelho B ligado ao tempo real', vivo);
        }
      }
      var gravacoes = 0;

      // 2. Adicionar no aparelho A e conferir pelo GET
      minhaLista = true;
      final l1 = await a.ctrl.adicionar(ficticia('lista-teste-um'));
      gravacoes++;
      final g1 = await a.cliente.chamar('GET', _rota);
      item('2. Lista adicionada no aparelho A e lida no GET',
          g1.status == 200 && g1.corpo['origem'] == 'usuario' && (g1.corpo['dados'] as Map)['servidor'] == 'http://lista-teste-um.invalid', trecho(g1));
      await a.sincronizar();

      // 3. Aparelho B
      if (bEntra) {
        final b0 = b;
        final como = await b.ate(() => b0.estado.ativa?.servidor == 'http://lista-teste-um.invalid');
        item('3. A lista aparece no aparelho B', como != 'não chegou', como);
        if (como != 'não chegou') await b.sincronizar();
      } else {
        item('3. A lista aparece no aparelho B', null, 'O plano só tem vaga para um aparelho de teste.');
      }

      // 4. Favoritos e continuar assistindo com a troca de lista
      final aparelhos = [a, if (bEntra && b.estado.ativa != null) b];
      final antesIds = {for (final x in aparelhos) x: x.estado.ativa!.id};
      for (final x in aparelhos) {
        await x.usar(antesIds[x]!);
      }
      const esperado = 'favoritos 77,90,60; continuar ep:803@5min, filme:90@30min';
      Future<bool> catalogoDois(Aparelho x) async {
        for (var i = 0; i < 50; i++) {
          if (await x.repo.filme(x.estado.ativa!.id, '90') != null && !x.c.read(syncProvider).rodando) return true;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        return false;
      }

      final atual = a.estado.ativa!;
      await a.ctrl.editar(ListaConfig(
        id: atual.id, nome: atual.nome, tipo: atual.tipo, origem: atual.origem, servidor: 'http://lista-teste-dois.invalid',
        usuario: atual.usuario, senha: atual.senha, versaoConta: atual.versaoConta,
      ));
      gravacoes++;
      item('4. Trocar de lista mantém o mesmo id', a.estado.ativa!.id == l1.id);
      for (final x in aparelhos) {
        final como = identical(x, a) ? 'na hora' : await x.ate(() => x.estado.ativa?.servidor == 'http://lista-teste-dois.invalid');
        await catalogoDois(x);
        final p = await x.pessoais(x.estado.ativa!.id, '60', '803');
        item('4. Favoritos e "continuar assistindo" no aparelho ${x.nome.split(' ').last}', p == esperado, '$p (troca: $como)');
      }

      // Conflito: gravar com a versão antiga
      final conf = await a.cliente.chamar('PUT', _rota, corpo: {...corpoPut(ficticia('lista-teste-um')), 'se_atualizado_em': l1.versaoConta});
      item('6. Gravar por cima de versão antiga: 409 conflito', conf.status == 409 && conf.corpo['erro'] == 'conflito', trecho(conf));

      // 5 (parte 2). Pedido com lista própria e DELETE
      final ped = await a.cliente.chamar('POST', '$_rota/pedido-remocao', corpo: {'plataforma': 'windows', 'versao_app': '1.0.11'});
      item('5. Pedido de remoção com lista própria: 400 nao_e_do_admin', ped.status == 400 && ped.corpo['erro'] == 'nao_e_do_admin', trecho(ped));
      item('5. Pedido de remoção aceito (lista do admin)', null, 'Precisa que o painel envie uma lista fictícia para esta conta.');

      // 6. Dados inválidos (não contam como gravação)
      for (final (nome, campo, corpo) in [
        ('servidor sem http', 'servidor', {'nome': 'x', 'tipo': 'xtream', 'dados': {'servidor': 'ftp://a.invalid', 'usuario': 'u', 'senha': 's'}}),
        ('nome vazio', 'nome', {...corpoPut(ficticia('lista-teste-um')), 'nome': ' '}),
        ('tipo desconhecido', 'tipo', {'nome': 'x', 'tipo': 'outro', 'dados': <String, String>{}}),
      ]) {
        final r = await a.cliente.chamar('PUT', _rota, corpo: corpo);
        item('6. Dados inválidos ($nome): 400', r.status == 400 && r.corpo['erro'] == 'dados_invalidos' && r.corpo['campo'] == campo, trecho(r));
      }

      await a.ctrl.remover(a.estado.ativa!.id);
      gravacoes++;
      minhaLista = false;
      final g3 = await a.cliente.chamar('GET', _rota);
      item('5. DELETE da lista própria', g3.status == 404 && g3.corpo['erro'] == 'sem_lista', trecho(g3));
      if (bEntra) {
        final b0 = b;
        final como = await b.ate(() => b0.estado.daConta == null);
        item('5. A lista sai do aparelho B', como != 'não chegou', como);
      }

      // 4. Cadastrar de novo: tudo volta
      minhaLista = true;
      final l2 = await a.ctrl.adicionar(ficticia('lista-teste-dois'));
      gravacoes++;
      await a.sincronizar();
      await catalogoDois(a);
      final volta = await a.pessoais(l2.id, '60', '803');
      item('4. Remover e cadastrar de novo: mesmo id e tudo volta', l2.id == l1.id && volta == esperado, volta);

      // 6. Limite de 30 por hora. O DELETE também conta: a conta é feita para
      // o limite cair num PUT, com a lista já apagada.
      Resposta? limite;
      var acao = '';
      for (var tentativa = 0; tentativa < 40; tentativa++) {
        // Começa com lista. Com o total ímpar, um PUT a mais acerta o par.
        final put = tentativa == 0 ? gravacoes.isEven : !minhaLista;
        acao = put ? 'PUT' : 'DELETE';
        final r = await a.cliente.chamar(acao, _rota, corpo: put ? corpoPut(ficticia('lista-teste-um')) : null);
        if (r.status == 429) {
          limite = r;
          break;
        }
        if (r.status != 200) {
          item('6. Limite de gravações', false, 'Parou em $acao: ${trecho(r)}');
          return;
        }
        gravacoes++;
        minhaLista = put;
      }
      item('6. Limite de gravações: 429 muitas_gravacoes', limite?.corpo['erro'] == 'muitas_gravacoes',
          limite == null ? 'Não apareceu em $gravacoes gravações.' : '${trecho(limite)} (no $acao, depois de $gravacoes gravações deste teste)');
    } catch (e) {
      // Só o tipo: a mensagem de um erro inesperado poderia trazer um endereço.
      item('Erro inesperado', false, e is Exception || e is Error ? '${e.runtimeType}' : 'desconhecido');
    } finally {
      dizer('-- Limpeza --');
      if (a != null && b != null) {
        if (minhaLista) {
          try {
            final r = await a.cliente.chamar('DELETE', _rota);
            minhaLista = r.status != 200 && r.status != 404;
            item('7. Lista de teste apagada', !minhaLista, trecho(r));
          } catch (_) {}
          if (minhaLista) dizer('ATENÇÃO: a lista fictícia ficou na conta. Depois de 1 hora, rode de novo com -Limpar.');
        } else {
          try {
            final r = await a.cliente.chamar('GET', _rota);
            item('7. Estado final da lista', null, trecho(r));
          } catch (_) {}
        }
        for (final id in criados.toSet()) {
          try {
            final r = await a.sb.rpc<dynamic>('remover_aparelho', params: {'p_aparelho_id': id});
            item('7. Aparelho de teste removido', r is Map && r['ok'] == true, jsonEncode(mascarar(r)));
          } catch (e) {
            item('7. Aparelho de teste removido', false, '${e.runtimeType}');
          }
        }
      }
      await a?.fechar();
      await b?.fechar();
      for (final sb in sessoes) {
        try {
          await sb.auth.signOut(scope: SignOutScope.local);
        } catch (_) {}
        await sb.dispose();
      }
      await falso?.fechar();
      dizer('== Fim: $_falhas falha(s) ==');
    }
    expect(_falhas, 0, reason: 'Veja os itens [FALHOU] acima.');
  }, timeout: const Timeout(Duration(minutes: 6)));
}

/// GET sem nenhum cabeçalho de login.
Future<Resposta> _semCabecalho(String url) async {
  final c = HttpClient();
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close();
    final j = jsonDecode(await utf8.decodeStream(r));
    return (status: r.statusCode, corpo: j is Map<String, dynamic> ? j : const <String, dynamic>{});
  } finally {
    c.close();
  }
}
