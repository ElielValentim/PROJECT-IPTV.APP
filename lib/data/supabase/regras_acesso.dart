import 'modelos_acesso.dart';

/// Regras de acesso ao app (lógica pura, sem rede — coberta por testes).
class RegrasAcesso {
  RegrasAcesso._();

  /// Compara versões "1.2.3". Retorna <0 se [a] < [b], 0 se iguais, >0 se maior.
  static int compararVersoes(String a, String b) {
    List<int> partes(String v) => v
        .split('+')
        .first
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'\D'), '')) ?? 0)
        .toList();
    final pa = partes(a);
    final pb = partes(b);
    for (var i = 0; i < 3; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }

  /// Data de hoje no fuso de Brasília (UTC-3) a partir de um instante UTC.
  static DateTime dataBr(DateTime instanteUtc) {
    final br = instanteUtc.toUtc().subtract(const Duration(hours: 3));
    return DateTime.utc(br.year, br.month, br.day);
  }

  /// "dd/mm, hh:mm" no fuso de Brasília (o mesmo das contas de vencimento).
  static String dataHoraBr(DateTime instante) {
    final br = instante.toUtc().subtract(const Duration(hours: 3));
    String d2(int n) => n.toString().padLeft(2, '0');
    return '${d2(br.day)}/${d2(br.month)}, ${d2(br.hour)}:${d2(br.minute)}';
  }

  /// Avalia a resposta do servidor.
  ///
  /// [agoraServidor] permite recalcular a mensalidade no modo offline
  /// usando a hora estimada do servidor (nunca só o relógio do aparelho).
  static EstadoAcesso avaliar(
    InfoAcesso info, {
    required String versaoApp,
    DateTime? agoraServidor,
    bool offline = false,
  }) {
    final cfg = info.config;
    EstadoAcesso estado(DecisaoAcesso d, {bool aviso = false, bool tol = false, int? dias}) =>
        EstadoAcesso(
          decisao: d,
          info: info,
          config: cfg,
          offline: offline,
          avisoVencimento: aviso,
          emTolerancia: tol,
          diasParaVencer: dias,
        );

    if (!info.autenticado || !info.perfilEncontrado) {
      return estado(DecisaoAcesso.semSessao);
    }
    // Admin sempre entra: não depende de status, mensalidade, telas, aparelho,
    // manutenção nem versão mínima. No app ele usa as telas normais de usuário.
    if (info.isAdmin) return estado(DecisaoAcesso.liberado);
    if (cfg.manutencao) return estado(DecisaoAcesso.manutencao);
    if (compararVersoes(versaoApp, cfg.versaoMinima) < 0) {
      return estado(DecisaoAcesso.atualizacao);
    }

    switch (info.statusPerfil) {
      case 'pendente':
        return estado(DecisaoAcesso.pendente);
      case 'bloqueado':
        return estado(DecisaoAcesso.bloqueado);
      case 'ativo':
        break;
      default:
        return estado(DecisaoAcesso.pendente);
    }

    // Mensalidade: usa o status do servidor ou recalcula pela hora estimada do servidor.
    var status = info.statusMensalidade;
    int? dias;
    var tolerancia = false;
    final teste = info.testeAte;
    if (teste != null) {
      // Teste grátis: sem tolerância e termina na hora exata, não no fim do dia.
      final agora = (agoraServidor ?? info.servidorAgora).toUtc();
      dias = dataBr(teste).difference(dataBr(agora)).inDays;
      if (agoraServidor != null) {
        status = !agora.isBefore(teste)
            ? 'vencida'
            : (teste.difference(agora) <= Duration(days: cfg.diasAvisoVencimento) ? 'vencendo' : 'em_dia');
      }
    } else if (info.vencimento != null) {
      final hoje = dataBr(agoraServidor ?? info.servidorAgora);
      final venc = DateTime.utc(
        info.vencimento!.year,
        info.vencimento!.month,
        info.vencimento!.day,
      );
      dias = venc.difference(hoje).inDays;
      if (dias < 0) {
        tolerancia = -dias <= info.toleranciaDias;
        if (agoraServidor != null) {
          status = tolerancia ? 'vencendo' : 'vencida';
        }
      } else if (agoraServidor != null) {
        status = dias <= cfg.diasAvisoVencimento ? 'vencendo' : 'em_dia';
      }
    } else if (!info.temMensalidade) {
      status = 'vencida';
    }

    if (status == 'vencida') return estado(DecisaoAcesso.vencido, dias: dias);
    if (!info.aparelhoPermitido) return estado(DecisaoAcesso.limiteTelas);
    return estado(
      DecisaoAcesso.liberado,
      aviso: status == 'vencendo',
      tol: tolerancia,
      dias: dias,
    );
  }

  /// Sem resposta do servidor: usa a última verificação OK por até
  /// `horas_offline`. Se o relógio do aparelho voltou no tempo, exige internet.
  static EstadoAcesso avaliarOffline(
    CacheAcesso? cache, {
    required DateTime agoraLocal,
    required String versaoApp,
  }) {
    if (cache == null) {
      return const EstadoAcesso(decisao: DecisaoAcesso.offlineExpirado, offline: true);
    }
    final decorrido = agoraLocal.toUtc().difference(cache.verificadoEmLocal.toUtc());
    final limite = Duration(hours: cache.info.config.horasOffline);
    if (decorrido.isNegative || decorrido > limite) {
      return EstadoAcesso(
        decisao: DecisaoAcesso.offlineExpirado,
        info: cache.info,
        config: cache.info.config,
        offline: true,
      );
    }
    final agoraServidorEstimado = cache.info.servidorAgora.add(decorrido);
    return avaliar(
      cache.info,
      versaoApp: versaoApp,
      agoraServidor: agoraServidorEstimado,
      offline: true,
    );
  }
}
