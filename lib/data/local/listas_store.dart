import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../iptv/net/xtream_net.dart';
import 'armazenamento_seguro.dart';

enum TipoLista { xtream, m3u, arquivo, mac }

enum OrigemLista { admin, usuario }

/// Configuração de uma lista IPTV (credenciais incluídas — guardada criptografada).
class ListaConfig {
  const ListaConfig({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.origem,
    this.servidor,
    this.usuario,
    this.senha,
    this.url,
    this.epgUrl,
    this.caminhoArquivo,
    this.atualizadoEm,
    this.userAgentManual,
    this.uaDetectado,
    this.baseDetectada,
    this.versaoConta,
  });

  final String id;
  final String nome;
  final TipoLista tipo;
  final OrigemLista origem;

  // Xtream
  final String? servidor;
  final String? usuario;
  final String? senha;

  // M3U por URL
  final String? url;
  final String? epgUrl;

  // Arquivo / texto colado (cópia local)
  final String? caminhoArquivo;

  /// Última alteração no servidor (listas do admin).
  final DateTime? atualizadoEm;

  /// User-Agent escolhido à mão nesta lista (`null` = automático).
  final String? userAgentManual;

  /// User-Agent que funcionou no último login (`''` = sem User-Agent).
  final String? uaDetectado;

  /// Endereço final do servidor depois dos redirecionamentos.
  final String? baseDetectada;

  /// `atualizado_em` da lista da conta, no texto exato do servidor (volta em
  /// `se_atualizado_em` ao editar).
  final String? versaoConta;

  /// Lista guardada na conta (do admin ou do cliente). O `admin-` vem da 1.0.10
  /// e é mantido: favoritos e progresso estão ligados a este id.
  bool get naConta => id.startsWith('admin-');

  /// UA usado em API, M3U, EPG e no player.
  String? get uaEfetivo =>
      (userAgentManual != null && userAgentManual!.trim().isNotEmpty) ? userAgentManual!.trim() : uaDetectado;

  /// Grava o que foi descoberto na conexão (UA vencedor e endereço final).
  ListaConfig comConexao({String? ua, String? base}) => ListaConfig(
    id: id,
    nome: nome,
    tipo: tipo,
    origem: origem,
    servidor: servidor,
    usuario: usuario,
    senha: senha,
    url: url,
    epgUrl: epgUrl,
    caminhoArquivo: caminhoArquivo,
    atualizadoEm: atualizadoEm,
    userAgentManual: userAgentManual,
    uaDetectado: ua ?? uaDetectado,
    baseDetectada: base ?? baseDetectada,
    versaoConta: versaoConta,
  );

  /// Troca o User-Agent manual (`null`/vazio = automático).
  ListaConfig comUserAgentManual(String? ua) => ListaConfig(
    id: id,
    nome: nome,
    tipo: tipo,
    origem: origem,
    servidor: servidor,
    usuario: usuario,
    senha: senha,
    url: url,
    epgUrl: epgUrl,
    caminhoArquivo: caminhoArquivo,
    atualizadoEm: atualizadoEm,
    userAgentManual: (ua == null || ua.trim().isEmpty) ? null : ua.trim(),
    uaDetectado: uaDetectado,
    baseDetectada: baseDetectada,
    versaoConta: versaoConta,
  );

  bool get doAdmin => origem == OrigemLista.admin;

  String get tipoRotulo => switch (tipo) {
    TipoLista.xtream => 'Xtream Codes',
    TipoLista.m3u => 'URL M3U',
    TipoLista.arquivo => 'Arquivo M3U',
    TipoLista.mac => 'Portal MAC',
  };

  ListaConfig copyWith({
    String? nome,
    String? servidor,
    String? usuario,
    String? senha,
    String? url,
    String? epgUrl,
    String? caminhoArquivo,
  }) => ListaConfig(
    id: id,
    nome: nome ?? this.nome,
    tipo: tipo,
    origem: origem,
    servidor: servidor ?? this.servidor,
    usuario: usuario ?? this.usuario,
    senha: senha ?? this.senha,
    url: url ?? this.url,
    epgUrl: epgUrl ?? this.epgUrl,
    caminhoArquivo: caminhoArquivo ?? this.caminhoArquivo,
    atualizadoEm: atualizadoEm,
    userAgentManual: userAgentManual,
    uaDetectado: uaDetectado,
    baseDetectada: (servidor == null || servidor == this.servidor) ? baseDetectada : null,
    versaoConta: versaoConta,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'nome': nome,
    'tipo': tipo.name,
    'origem': origem.name,
    'servidor': servidor,
    'usuario': usuario,
    'senha': senha,
    'url': url,
    'epgUrl': epgUrl,
    'caminhoArquivo': caminhoArquivo,
    'atualizadoEm': atualizadoEm?.toIso8601String(),
    'userAgentManual': userAgentManual,
    'uaDetectado': uaDetectado,
    'baseDetectada': baseDetectada,
    'versaoConta': versaoConta,
  };

  factory ListaConfig.fromMap(Map<String, dynamic> m) => ListaConfig(
    id: m['id'] as String,
    nome: (m['nome'] as String?) ?? 'Lista',
    tipo: TipoLista.values.firstWhere(
      (t) => t.name == m['tipo'],
      orElse: () => TipoLista.m3u,
    ),
    origem: m['origem'] == 'admin' ? OrigemLista.admin : OrigemLista.usuario,
    servidor: m['servidor'] as String?,
    usuario: m['usuario'] as String?,
    senha: m['senha'] as String?,
    url: m['url'] as String?,
    epgUrl: m['epgUrl'] as String?,
    caminhoArquivo: m['caminhoArquivo'] as String?,
    atualizadoEm: DateTime.tryParse((m['atualizadoEm'] as String?) ?? ''),
    userAgentManual: m['userAgentManual'] as String?,
    uaDetectado: m['uaDetectado'] as String?,
    baseDetectada: m['baseDetectada'] as String?,
    versaoConta: m['versaoConta'] as String?,
  );

  /// Resposta do `GET /api/app/lista` (contrato §10).
  static ListaConfig? daConta(Map<String, dynamic> m) {
    final id = m['id']?.toString();
    final d = m['dados'];
    if (id == null || id.isEmpty || d is! Map) return null;
    String? txt(String k) {
      final v = d[k]?.toString().trim() ?? '';
      return v.isEmpty ? null : v;
    }

    final tipo = switch (m['tipo']?.toString()) {
      'xtream' => TipoLista.xtream,
      'm3u' => TipoLista.m3u,
      'mac' => TipoLista.mac,
      _ => null,
    };
    if (tipo == null) return null;
    final nome = m['nome']?.toString().trim() ?? '';
    final versao = m['atualizado_em']?.toString();
    return ListaConfig(
      id: 'admin-$id',
      nome: nome.isEmpty ? 'Minha lista' : nome,
      tipo: tipo,
      origem: m['origem'] == 'usuario' ? OrigemLista.usuario : OrigemLista.admin,
      servidor: txt('servidor'),
      usuario: tipo == TipoLista.mac ? txt('mac') : txt('usuario'),
      senha: txt('senha'),
      url: tipo == TipoLista.mac ? txt('portal') : txt('url'),
      epgUrl: txt('epg'),
      atualizadoEm: DateTime.tryParse(versao ?? ''),
      versaoConta: versao,
    );
  }

  /// Esta lista depois de gravada na conta, com o id e a data do servidor.
  ListaConfig naContaCom({required String id, String? versao}) => ListaConfig(
    id: 'admin-$id',
    nome: nome,
    tipo: tipo,
    origem: OrigemLista.usuario,
    servidor: servidor,
    usuario: usuario,
    senha: senha,
    url: url,
    epgUrl: epgUrl,
    atualizadoEm: DateTime.tryParse(versao ?? ''),
    userAgentManual: userAgentManual,
    uaDetectado: uaDetectado,
    baseDetectada: baseDetectada,
    versaoConta: versao,
  );

  /// Muda o necessário para precisar baixar a lista de novo?
  bool mesmaFonte(ListaConfig o) =>
      tipo == o.tipo &&
      servidor == o.servidor &&
      usuario == o.usuario &&
      senha == o.senha &&
      url == o.url &&
      caminhoArquivo == o.caminhoArquivo;

  /// É outro conteúdo (outro servidor, outra URL)? Nesse caso os ids dos itens
  /// mudam e os favoritos são procurados pelo nome. Trocar só o usuário ou a
  /// senha no mesmo servidor Xtream mantém os ids.
  bool outroConteudo(ListaConfig o) {
    if (tipo != o.tipo) return true;
    if (tipo == TipoLista.xtream) {
      return EntradaXtream.normalizarServidor(servidor ?? '').toLowerCase() !=
          EntradaXtream.normalizarServidor(o.servidor ?? '').toLowerCase();
    }
    return !mesmaFonte(o);
  }
}

/// Guarda as listas no armazenamento criptografado.
class ListasStore {
  ListasStore(this._s);
  final FlutterSecureStorage _s;

  static const _chaveUsuario = 'listas.usuario';
  static const _chaveAdmin = 'listas.admin';

  Future<List<ListaConfig>> _ler(String chave) async {
    try {
      final t = await _s.read(key: chave);
      if (t == null || t.isEmpty) return [];
      return (jsonDecode(t) as List)
          .whereType<Map>()
          .map((e) => ListaConfig.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _gravar(String chave, List<ListaConfig> l) =>
      _s.write(key: chave, value: jsonEncode(l.map((e) => e.toMap()).toList()));

  Future<List<ListaConfig>> listasDoUsuario() => _ler(_chaveUsuario);
  Future<void> salvarListasDoUsuario(List<ListaConfig> l) => _gravar(_chaveUsuario, l);

  /// Cópia local da lista da conta (para funcionar offline). A chave é a mesma
  /// da 1.0.10.
  Future<List<ListaConfig>> listasDaConta() => _ler(_chaveAdmin);
  Future<void> salvarListasDaConta(List<ListaConfig> l) => _gravar(_chaveAdmin, l);
}

final listasStoreProvider = Provider<ListasStore>(
  (ref) => ListasStore(ref.watch(armazenamentoSeguroProvider)),
);
