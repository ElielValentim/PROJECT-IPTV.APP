import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/supabase/modelos_acesso.dart';
import 'package:vnexus_tv/data/supabase/regras_acesso.dart';

/// Monta uma resposta de `verificar_acesso()` para os testes.
InfoAcesso info({
  String status = 'ativo',
  String papel = 'usuario',
  String statusMens = 'em_dia',
  DateTime? vencimento,
  int tolerancia = 0,
  bool temMens = true,
  bool registrado = true,
  bool aparelhoAtivo = true,
  bool permitido = true,
  DateTime? agora,
  AppConfig config = const AppConfig(versaoMinima: '1.0.0'),
}) => InfoAcesso(
  autenticado: true,
  perfilEncontrado: true,
  servidorAgora: agora ?? DateTime.utc(2026, 11, 25, 15),
  config: config,
  statusPerfil: status,
  papel: papel,
  temMensalidade: temMens,
  vencimento: vencimento ?? DateTime.utc(2026, 12, 25),
  toleranciaDias: tolerancia,
  statusMensalidade: statusMens,
  aparelhoRegistrado: registrado,
  aparelhoAtivo: aparelhoAtivo,
  aparelhoPermitido: permitido,
);

void main() {
  const v = '1.0.0';

  group('Status do perfil', () {
    test('pendente vai para "Aguardando liberação"', () {
      expect(
        RegrasAcesso.avaliar(info(status: 'pendente'), versaoApp: v).decisao,
        DecisaoAcesso.pendente,
      );
    });
    test('bloqueado', () {
      expect(
        RegrasAcesso.avaliar(info(status: 'bloqueado'), versaoApp: v).decisao,
        DecisaoAcesso.bloqueado,
      );
    });
    test('ativo e em dia é liberado sem aviso', () {
      final e = RegrasAcesso.avaliar(info(), versaoApp: v);
      expect(e.decisao, DecisaoAcesso.liberado);
      expect(e.avisoVencimento, isFalse);
    });
    test('admin sempre entra (pendente, sem mensalidade, aparelho desativado, sem tela, manutenção, versão antiga)', () {
      final e = RegrasAcesso.avaliar(
        InfoAcesso(
          autenticado: true,
          perfilEncontrado: true,
          servidorAgora: DateTime.utc(2026, 11, 25),
          config: const AppConfig(manutencao: true, versaoMinima: '9.0.0'),
          statusPerfil: 'pendente',
          papel: 'admin',
          temMensalidade: false,
          aparelhoRegistrado: true,
          aparelhoAtivo: false,
          aparelhoPermitido: false,
        ),
        versaoApp: v,
      );
      expect(e.decisao, DecisaoAcesso.liberado);
      expect(e.avisoVencimento, isFalse);
    });
    test('admin entra mesmo com mensalidade vencida', () {
      expect(
        RegrasAcesso.avaliar(
          info(papel: 'admin', statusMens: 'vencida'),
          versaoApp: v,
        ).decisao,
        DecisaoAcesso.liberado,
      );
    });
  });

  group('Mensalidade', () {
    test('vencendo mostra aviso', () {
      final e = RegrasAcesso.avaliar(
        info(statusMens: 'vencendo', vencimento: DateTime.utc(2026, 11, 27)),
        versaoApp: v,
      );
      expect(e.decisao, DecisaoAcesso.liberado);
      expect(e.avisoVencimento, isTrue);
      expect(e.diasParaVencer, 2);
    });
    test('vencida bloqueia', () {
      expect(
        RegrasAcesso.avaliar(
          info(statusMens: 'vencida', vencimento: DateTime.utc(2026, 11, 1)),
          versaoApp: v,
        ).decisao,
        DecisaoAcesso.vencido,
      );
    });
    test('em tolerância continua liberado com aviso', () {
      final e = RegrasAcesso.avaliar(
        info(
          statusMens: 'vencendo',
          vencimento: DateTime.utc(2026, 11, 23),
          tolerancia: 5,
        ),
        versaoApp: v,
      );
      expect(e.decisao, DecisaoAcesso.liberado);
      expect(e.emTolerancia, isTrue);
    });
    test('sem mensalidade cadastrada é tratado como vencida', () {
      expect(
        RegrasAcesso.avaliar(
          InfoAcesso(
            autenticado: true,
            perfilEncontrado: true,
            servidorAgora: DateTime.utc(2026, 11, 25),
            config: const AppConfig(),
            statusPerfil: 'ativo',
            temMensalidade: false,
            aparelhoRegistrado: true,
            aparelhoAtivo: true,
            aparelhoPermitido: true,
          ),
          versaoApp: v,
        ).decisao,
        DecisaoAcesso.vencido,
      );
    });
  });

  group('Aparelhos', () {
    test('ativo = false não é mais "desconectado" (desconectar apaga a linha)', () {
      expect(
        RegrasAcesso.avaliar(info(aparelhoAtivo: false, permitido: false), versaoApp: v).decisao,
        DecisaoAcesso.limiteTelas,
      );
    });
    test('limite de telas atingido', () {
      expect(
        RegrasAcesso.avaliar(info(permitido: false), versaoApp: v).decisao,
        DecisaoAcesso.limiteTelas,
      );
    });
  });

  group('Manutenção e versão', () {
    test('manutenção ligada', () {
      expect(
        RegrasAcesso.avaliar(
          info(config: const AppConfig(manutencao: true)),
          versaoApp: v,
        ).decisao,
        DecisaoAcesso.manutencao,
      );
    });
    test('versão abaixo da mínima exige atualização', () {
      expect(
        RegrasAcesso.avaliar(
          info(config: const AppConfig(versaoMinima: '1.2.0')),
          versaoApp: '1.1.9',
        ).decisao,
        DecisaoAcesso.atualizacao,
      );
    });
    test('comparação de versões', () {
      expect(RegrasAcesso.compararVersoes('1.0.0', '1.0'), 0);
      expect(RegrasAcesso.compararVersoes('1.10.0', '1.9.9'), greaterThan(0));
      expect(RegrasAcesso.compararVersoes('2.0.0+5', '2.0.1'), lessThan(0));
    });
  });

  group('Offline', () {
    final base = info(
      agora: DateTime.utc(2026, 11, 25, 12),
      vencimento: DateTime.utc(2026, 12, 25),
    );

    test('sem cache bloqueia pedindo internet', () {
      expect(
        RegrasAcesso.avaliarOffline(
          null,
          agoraLocal: DateTime.utc(2026, 11, 25),
          versaoApp: v,
        ).decisao,
        DecisaoAcesso.offlineExpirado,
      );
    });

    test('até 48 h depois da última verificação continua liberado', () {
      final cache = CacheAcesso(
        info: base,
        verificadoEmLocal: DateTime.utc(2026, 11, 25, 12),
      );
      final e = RegrasAcesso.avaliarOffline(
        cache,
        agoraLocal: DateTime.utc(2026, 11, 27, 11),
        versaoApp: v,
      );
      expect(e.decisao, DecisaoAcesso.liberado);
      expect(e.offline, isTrue);
    });

    test('mais de 48 h offline bloqueia', () {
      final cache = CacheAcesso(
        info: base,
        verificadoEmLocal: DateTime.utc(2026, 11, 25, 12),
      );
      expect(
        RegrasAcesso.avaliarOffline(
          cache,
          agoraLocal: DateTime.utc(2026, 11, 27, 13),
          versaoApp: v,
        ).decisao,
        DecisaoAcesso.offlineExpirado,
      );
    });

    test('relógio do aparelho voltado para trás exige internet', () {
      final cache = CacheAcesso(
        info: base,
        verificadoEmLocal: DateTime.utc(2026, 11, 25, 12),
      );
      expect(
        RegrasAcesso.avaliarOffline(
          cache,
          agoraLocal: DateTime.utc(2026, 11, 20),
          versaoApp: v,
        ).decisao,
        DecisaoAcesso.offlineExpirado,
      );
    });

    test('vencimento conta pela hora estimada do servidor, não do aparelho', () {
      // Vence amanhã; offline por 47 h → já venceu pela hora do servidor.
      final vencendo = info(
        agora: DateTime.utc(2026, 11, 25, 12),
        vencimento: DateTime.utc(2026, 11, 26),
        statusMens: 'vencendo',
      );
      final cache = CacheAcesso(
        info: vencendo,
        verificadoEmLocal: DateTime.utc(2026, 11, 25, 12),
      );
      expect(
        RegrasAcesso.avaliarOffline(
          cache,
          agoraLocal: DateTime.utc(2026, 11, 27, 11),
          versaoApp: v,
        ).decisao,
        DecisaoAcesso.vencido,
      );
    });

    test('cache é salvo e lido sem perder dados', () {
      final cache = CacheAcesso(
        info: base,
        verificadoEmLocal: DateTime.utc(2026, 11, 25, 12),
      );
      final lido = CacheAcesso.fromMap(cache.toMap());
      expect(lido.info.vencimento, DateTime.parse('2026-12-25'));
      expect(lido.info.statusPerfil, 'ativo');
      expect(lido.info.config.horasOffline, 48);
    });
  });

  test('InfoAcesso tolera tipos misturados vindos do servidor', () {
    final i = InfoAcesso.fromMap({
      'autenticado': 'true',
      'perfil_encontrado': 1,
      'servidor_agora': '2026-11-25T12:00:00Z',
      'telas_permitidas': '3',
      'aparelhos': [
        {'nome': 'TV da Sala', 'ativo': 't', 'atual': true},
        'lixo',
      ],
      'config': {'horas_offline': '72', 'manutencao': 'false'},
    });
    expect(i.autenticado, isTrue);
    expect(i.telasPermitidas, 3);
    expect(i.aparelhos.length, 1);
    expect(i.config.horasOffline, 72);
  });
}
