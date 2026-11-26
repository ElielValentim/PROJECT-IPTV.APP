import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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
  );

  /// Linha da tabela `listas` do Supabase.
  static ListaConfig? doSupabase(Map<String, dynamic> m) {
    final id = m['id']?.toString();
    final tipo = m['tipo']?.toString();
    final servidor = m['url_servidor']?.toString();
    if (id == null || servidor == null || servidor.isEmpty) return null;
    final ehXtream = tipo == 'xtream';
    return ListaConfig(
      id: 'admin-$id',
      nome: (m['nome']?.toString().trim().isNotEmpty ?? false) ? m['nome'].toString() : 'Minha lista',
      tipo: switch (tipo) {
        'xtream' => TipoLista.xtream,
        'mac' => TipoLista.mac,
        _ => TipoLista.m3u,
      },
      origem: OrigemLista.admin,
      servidor: ehXtream ? servidor : null,
      usuario: m['login']?.toString(),
      senha: m['senha']?.toString(),
      url: ehXtream ? null : servidor,
      epgUrl: (m['epg_url']?.toString().isEmpty ?? true) ? null : m['epg_url'].toString(),
      atualizadoEm: DateTime.tryParse(m['atualizado_em']?.toString() ?? ''),
    );
  }

  /// Muda o necessário para precisar baixar a lista de novo?
  bool mesmaFonte(ListaConfig o) =>
      tipo == o.tipo &&
      servidor == o.servidor &&
      usuario == o.usuario &&
      senha == o.senha &&
      url == o.url &&
      caminhoArquivo == o.caminhoArquivo;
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

  /// Cópia local das listas do admin (para funcionar offline).
  Future<List<ListaConfig>> listasDoAdminEmCache() => _ler(_chaveAdmin);
  Future<void> salvarListasDoAdmin(List<ListaConfig> l) => _gravar(_chaveAdmin, l);
}

final listasStoreProvider = Provider<ListasStore>(
  (ref) => ListasStore(ref.watch(armazenamentoSeguroProvider)),
);
