import '../../core/constants.dart';

// Conversores tolerantes (o servidor pode mandar número como texto e vice-versa).
bool _bool(Object? v, [bool padrao = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.trim().toLowerCase();
    if (['true', '1', 'sim', 'yes', 't'].contains(s)) return true;
    if (['false', '0', 'nao', 'não', 'no', 'f'].contains(s)) return false;
  }
  return padrao;
}

int _int(Object? v, [int padrao = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim()) ?? padrao;
  return padrao;
}

String? _str(Object? v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

DateTime? _data(Object? v) {
  if (v is DateTime) return v;
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v);
  return null;
}

/// Valores de `config_app`.
class AppConfig {
  const AppConfig({
    this.manutencao = false,
    this.mensagemManutencao = '',
    this.versaoMinima = '0.0.0',
    this.whatsappSuporte = AppConst.whatsappPadrao,
    this.diasAvisoVencimento = 3,
    this.horasOffline = 48,
    this.mensagemAguardando = mensagemAguardandoPadrao,
    this.novosCadastros = true,
  });

  /// Texto da tela "Aguardando liberação" quando o painel não definiu outro.
  static const mensagemAguardandoPadrao = 'Seu cadastro foi enviado! Aguarde a liberação do administrador.';

  final bool manutencao;
  final String mensagemManutencao;
  final String versaoMinima;
  final String whatsappSuporte;
  final int diasAvisoVencimento;
  final int horasOffline;

  /// `config_app.mensagem_aguardando` (o admin edita no painel).
  final String mensagemAguardando;

  /// `config_app.novos_cadastros`: `false` esconde "Criar conta".
  final bool novosCadastros;

  factory AppConfig.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const AppConfig();
    return AppConfig(
      manutencao: _bool(m['manutencao']),
      mensagemManutencao: _str(m['mensagem_manutencao']) ?? '',
      versaoMinima: _str(m['versao_minima']) ?? '0.0.0',
      whatsappSuporte: _str(m['whatsapp_suporte']) ?? AppConst.whatsappPadrao,
      diasAvisoVencimento: _int(m['dias_aviso_vencimento'], 3),
      horasOffline: _int(m['horas_offline'], 48).clamp(1, 24 * 30),
      mensagemAguardando: _str(m['mensagem_aguardando']) ?? mensagemAguardandoPadrao,
      // Só `'false'` desliga (padrão do banco: ligado).
      novosCadastros: m['novos_cadastros']?.toString().trim().toLowerCase() != 'false',
    );
  }

  Map<String, dynamic> toMap() => {
    'manutencao': manutencao.toString(),
    'mensagem_manutencao': mensagemManutencao,
    'versao_minima': versaoMinima,
    'whatsapp_suporte': whatsappSuporte,
    'dias_aviso_vencimento': '$diasAvisoVencimento',
    'horas_offline': '$horasOffline',
    'mensagem_aguardando': mensagemAguardando,
    'novos_cadastros': novosCadastros.toString(),
  };
}

class AparelhoInfo {
  const AparelhoInfo({
    this.id,
    required this.nome,
    required this.plataforma,
    this.modelo,
    this.ultimoAcesso,
    required this.ativo,
    required this.atual,
  });

  /// `aparelhos.id` (para `remover_aparelho`), quando o `verificar_acesso` devolver.
  final String? id;
  final String nome;
  final String plataforma;
  final String? modelo;
  final DateTime? ultimoAcesso;
  final bool ativo;
  final bool atual;

  factory AparelhoInfo.fromMap(Map<String, dynamic> m) => AparelhoInfo(
    id: _str(m['id']) ?? _str(m['aparelho_id']),
    nome: _str(m['nome']) ?? 'Aparelho',
    plataforma: _str(m['plataforma']) ?? 'celular',
    modelo: _str(m['modelo']),
    ultimoAcesso: _data(m['ultimo_acesso']),
    ativo: _bool(m['ativo']),
    atual: _bool(m['atual']),
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'nome': nome,
    'plataforma': plataforma,
    'modelo': modelo,
    'ultimo_acesso': ultimoAcesso?.toIso8601String(),
    'ativo': ativo,
    'atual': atual,
  };

  String get plataformaRotulo => switch (plataforma) {
    'android_tv' => 'Android TV',
    'fire_tv' => 'Fire TV',
    'tv_box' => 'TV Box',
    'windows' => 'Windows',
    'ios' => 'iPhone/iPad',
    _ => 'Celular',
  };
}

/// Resposta da RPC `verificar_acesso()`.
class InfoAcesso {
  const InfoAcesso({
    required this.autenticado,
    required this.perfilEncontrado,
    required this.servidorAgora,
    required this.config,
    this.usuario,
    this.nome,
    this.statusPerfil,
    this.motivoBloqueio,
    this.papel = 'usuario',
    this.temMensalidade = false,
    this.planoNome,
    this.vencimento,
    this.toleranciaDias = 0,
    this.statusMensalidade = 'vencida',
    this.testeAte,
    this.telasPermitidas = 1,
    this.aparelhosAtivos = 0,
    this.aparelhoRegistrado = false,
    this.aparelhoAtivo = false,
    this.aparelhoPermitido = false,
    this.aparelhoId,
    this.aparelhos = const [],
  });

  final bool autenticado;
  final bool perfilEncontrado;
  final DateTime servidorAgora;
  final AppConfig config;
  final String? usuario;
  final String? nome;

  /// pendente | ativo | bloqueado
  final String? statusPerfil;
  final String? motivoBloqueio;
  final String papel;
  final bool temMensalidade;
  final String? planoNome;

  /// Data de vencimento (somente a data, sem hora).
  final DateTime? vencimento;
  final int toleranciaDias;

  /// em_dia | vencendo | vencida
  final String statusMensalidade;

  /// Fim exato do teste grátis, em UTC (`teste_ate`). Nulo = mensalidade comum.
  final DateTime? testeAte;
  final int telasPermitidas;
  final int aparelhosAtivos;
  final bool aparelhoRegistrado;
  final bool aparelhoAtivo;
  final bool aparelhoPermitido;

  /// `aparelhos.id` deste aparelho (contrato do painel; nulo se não registrado).
  final String? aparelhoId;
  final List<AparelhoInfo> aparelhos;

  bool get isAdmin => papel == 'admin';

  factory InfoAcesso.fromMap(Map<String, dynamic> m) {
    final cfg = m['config'];
    final lista = m['aparelhos'];
    return InfoAcesso(
      autenticado: _bool(m['autenticado']),
      perfilEncontrado: _bool(m['perfil_encontrado']),
      servidorAgora: _data(m['servidor_agora'])?.toUtc() ?? DateTime.now().toUtc(),
      config: AppConfig.fromMap(cfg is Map ? Map<String, dynamic>.from(cfg) : null),
      usuario: _str(m['usuario']),
      nome: _str(m['nome']),
      statusPerfil: _str(m['status_perfil']),
      motivoBloqueio: _str(m['motivo_bloqueio']),
      papel: _str(m['papel']) ?? 'usuario',
      temMensalidade: _bool(m['tem_mensalidade']),
      planoNome: _str(m['plano_nome']),
      vencimento: _data(m['vencimento']),
      toleranciaDias: _int(m['tolerancia_dias']),
      statusMensalidade: _str(m['status_mensalidade']) ?? 'vencida',
      testeAte: _data(m['teste_ate'])?.toUtc(),
      telasPermitidas: _int(m['telas_permitidas'], 1),
      aparelhosAtivos: _int(m['aparelhos_ativos']),
      aparelhoRegistrado: _bool(m['aparelho_registrado']),
      aparelhoAtivo: _bool(m['aparelho_ativo']),
      aparelhoPermitido: _bool(m['aparelho_permitido']),
      aparelhoId: _str(m['aparelho_id']),
      aparelhos: lista is List
          ? lista
                .whereType<Map>()
                .map((e) => AparelhoInfo.fromMap(Map<String, dynamic>.from(e)))
                .toList()
          : const [],
    );
  }

  Map<String, dynamic> toMap() => {
    'autenticado': autenticado,
    'perfil_encontrado': perfilEncontrado,
    'servidor_agora': servidorAgora.toIso8601String(),
    'config': config.toMap(),
    'usuario': usuario,
    'nome': nome,
    'status_perfil': statusPerfil,
    'motivo_bloqueio': motivoBloqueio,
    'papel': papel,
    'tem_mensalidade': temMensalidade,
    'plano_nome': planoNome,
    'vencimento': vencimento == null
        ? null
        : '${vencimento!.year.toString().padLeft(4, '0')}-'
              '${vencimento!.month.toString().padLeft(2, '0')}-'
              '${vencimento!.day.toString().padLeft(2, '0')}',
    'tolerancia_dias': toleranciaDias,
    'status_mensalidade': statusMensalidade,
    'teste_ate': testeAte?.toUtc().toIso8601String(),
    'telas_permitidas': telasPermitidas,
    'aparelhos_ativos': aparelhosAtivos,
    'aparelho_registrado': aparelhoRegistrado,
    'aparelho_ativo': aparelhoAtivo,
    'aparelho_permitido': aparelhoPermitido,
    'aparelho_id': aparelhoId,
    'aparelhos': aparelhos.map((a) => a.toMap()).toList(),
  };
}

/// Para onde o app deve ir depois de verificar o acesso.
enum DecisaoAcesso {
  carregando,
  naoConfigurado,
  manutencao,
  atualizacao,
  semSessao,
  pendente,
  bloqueado,
  vencido,
  limiteTelas,
  offlineExpirado,
  liberado,
}

/// Resultado final da verificação, usado pelas telas e pelo roteador.
class EstadoAcesso {
  const EstadoAcesso({
    required this.decisao,
    this.info,
    this.config = const AppConfig(),
    this.offline = false,
    this.avisoVencimento = false,
    this.emTolerancia = false,
    this.diasParaVencer,
    this.modoDesenvolvedor = false,
  });

  final DecisaoAcesso decisao;
  final InfoAcesso? info;
  final AppConfig config;

  /// `true` quando a decisão veio do cache local (servidor sem resposta).
  final bool offline;
  final bool avisoVencimento;
  final bool emTolerancia;
  final int? diasParaVencer;

  /// Debug sem Supabase configurado: libera o app para testar o resto.
  final bool modoDesenvolvedor;

  static const carregando = EstadoAcesso(decisao: DecisaoAcesso.carregando);

  EstadoAcesso copyWith({DecisaoAcesso? decisao, bool? offline}) => EstadoAcesso(
    decisao: decisao ?? this.decisao,
    info: info,
    config: config,
    offline: offline ?? this.offline,
    avisoVencimento: avisoVencimento,
    emTolerancia: emTolerancia,
    diasParaVencer: diasParaVencer,
    modoDesenvolvedor: modoDesenvolvedor,
  );
}

/// Última verificação bem-sucedida, guardada localmente.
class CacheAcesso {
  const CacheAcesso({required this.info, required this.verificadoEmLocal});

  final InfoAcesso info;

  /// Relógio do aparelho no momento da verificação OK.
  final DateTime verificadoEmLocal;

  factory CacheAcesso.fromMap(Map<String, dynamic> m) => CacheAcesso(
    info: InfoAcesso.fromMap(Map<String, dynamic>.from(m['info'] as Map)),
    verificadoEmLocal: DateTime.parse(m['local'] as String).toUtc(),
  );

  Map<String, dynamic> toMap() => {
    'info': info.toMap(),
    'local': verificadoEmLocal.toUtc().toIso8601String(),
  };
}
