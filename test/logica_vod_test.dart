import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/features/player/logica_vod.dart';

PosicaoEpisodio e(int t, int n) => (temporada: t, numero: n);

void main() {
  group('proximoEpisodio', () {
    test('mesma temporada', () {
      expect(indiceProximoEpisodio([e(1, 1), e(1, 2), e(1, 3)], 0), 1);
    });
    test('virada de temporada', () {
      expect(indiceProximoEpisodio([e(1, 1), e(1, 2), e(2, 1)], 1), 2);
    });
    test('último episódio', () {
      expect(indiceProximoEpisodio([e(1, 1), e(2, 1)], 1), isNull);
    });
    test('fora de ordem e com números/temporadas faltando', () {
      final eps = [e(3, 1), e(1, 5), e(1, 2), e(3, 4)];
      expect(indiceProximoEpisodio(eps, 2), 1); // T1E2 → T1E5
      expect(indiceProximoEpisodio(eps, 1), 0); // T1E5 → T3E1 (sem T2)
      expect(indiceProximoEpisodio(eps, 0), 3); // T3E1 → T3E4
      expect(indiceProximoEpisodio(eps, 3), isNull);
    });
  });

  group('Aprendizado da abertura', () {
    test('salto válido e inválido', () {
      expect(AprendizadoAbertura.avaliarSalto(30, 100), const Trecho(30, 100));
      expect(AprendizadoAbertura.avaliarSalto(30, 40), isNull); // curto demais
      expect(AprendizadoAbertura.avaliarSalto(30, 300), isNull); // longo demais
      expect(AprendizadoAbertura.avaliarSalto(400, 460), isNull); // depois dos 6 min
      expect(AprendizadoAbertura.avaliarSalto(5, 40, resumo: true), const Trecho(5, 40));
      expect(AprendizadoAbertura.avaliarSalto(70, 120, resumo: true), isNull);
    });

    test('média das 3 últimas', () {
      var l = <Trecho>[];
      for (final t in [const Trecho(0, 0), const Trecho(30, 90), const Trecho(32, 92), const Trecho(34, 94)]) {
        l = AprendizadoAbertura.adicionar(l, t);
      }
      expect(l, hasLength(3));
      expect(AprendizadoAbertura.media(l), const Trecho(32, 92));
    });

    test('botão aparece 5 s antes e some no fim', () {
      const t = Trecho(30, 90);
      expect(AprendizadoAbertura.mostrarBotao(24, t), isFalse);
      expect(AprendizadoAbertura.mostrarBotao(25, t), isTrue);
      expect(AprendizadoAbertura.mostrarBotao(89, t), isTrue);
      expect(AprendizadoAbertura.mostrarBotao(90, t), isFalse);
      expect(AprendizadoAbertura.mostrarBotao(50, null), isFalse);
    });

    test('ajuste depois de voltar alguns segundos', () {
      expect(AprendizadoAbertura.ajusteAposVoltar(const Trecho(30, 90), 82), const Trecho(30, 82));
      expect(AprendizadoAbertura.ajusteAposVoltar(const Trecho(30, 90), 89), isNull);
      expect(AprendizadoAbertura.ajusteAposVoltar(const Trecho(30, 90), 20), isNull);
    });

    test('toques de +10 s seguidos viram um salto só', () {
      final a = AcumuladorSalto();
      final t0 = DateTime(2026);
      a.registrar(30, 40, t0);
      a.registrar(40, 50, t0.add(const Duration(milliseconds: 500)));
      a.registrar(50, 60, t0.add(const Duration(milliseconds: 900)));
      expect(a.fechar(t0.add(const Duration(seconds: 1))), isNull);
      expect(a.fechar(t0.add(const Duration(seconds: 3))), const Trecho(30, 60));
    });
  });

  group('Início dos créditos', () {
    test('série: 40 s antes do fim', () {
      expect(
        InicioCreditos.calcular(duracao: const Duration(minutes: 45), serie: true),
        const Duration(minutes: 44, seconds: 20),
      );
    });
    test('filme: 2 min ou 4% (o maior)', () {
      expect(InicioCreditos.calcular(duracao: const Duration(minutes: 30), serie: false),
          const Duration(minutes: 28));
      // 4% de 120 min = 4,8 min
      expect(InicioCreditos.calcular(duracao: const Duration(minutes: 120), serie: false),
          const Duration(minutes: 115, seconds: 12));
    });
    test('duração desconhecida', () {
      expect(InicioCreditos.calcular(duracao: Duration.zero, serie: true), isNull);
    });
    test('aprendido: média das 3 últimas entre 15 s e 5 min', () {
      expect(InicioCreditos.mediaAntecedencia([10, 400, 60, 90, 120]), 90);
      expect(
        InicioCreditos.calcular(duracao: const Duration(minutes: 45), serie: true, aprendido: [90]),
        const Duration(minutes: 43, seconds: 30),
      );
      expect(InicioCreditos.amostraAntecipacao(const Duration(minutes: 43), const Duration(minutes: 45)), 120);
      expect(InicioCreditos.amostraAntecipacao(const Duration(minutes: 30), const Duration(minutes: 45)), isNull);
    });
  });

  group('Ainda está assistindo?', () {
    test('dispara no 3º episódio automático', () {
      final c = ContadorAindaAssistindo();
      expect(c.aoIniciarAutomatico(), isFalse);
      expect(c.aoIniciarAutomatico(), isFalse);
      expect(c.aoIniciarAutomatico(), isTrue);
    });
    test('zera com interação', () {
      final c = ContadorAindaAssistindo();
      c.aoIniciarAutomatico();
      c.aoIniciarAutomatico();
      c.interacao();
      expect(c.aoIniciarAutomatico(), isFalse);
    });
    test('na TV, 90 min sem interação', () {
      final t0 = DateTime(2026, 1, 1, 20);
      final c = ContadorAindaAssistindo(agora: t0);
      expect(c.aoIniciarAutomatico(agora: t0.add(const Duration(minutes: 91)), isTv: true), isTrue);
      final c2 = ContadorAindaAssistindo(agora: t0);
      expect(c2.aoIniciarAutomatico(agora: t0.add(const Duration(minutes: 91))), isFalse);
    });
  });

  group('Concluído e Continuar assistindo', () {
    const dur = Duration(minutes: 45);
    final creditos = InicioCreditos.calcular(duracao: dur, serie: true);
    test('concluído nos créditos ou em 95%', () {
      expect(RegrasProgresso.concluido(const Duration(minutes: 44, seconds: 30), dur, creditos), isTrue);
      expect(RegrasProgresso.concluido(const Duration(minutes: 40), dur, creditos), isFalse);
      expect(RegrasProgresso.concluido(const Duration(minutes: 43), dur, null), isTrue);
    });
    test('retomar só entre 2% e os créditos', () {
      expect(RegrasProgresso.perguntarRetomar(const Duration(seconds: 30), dur, creditos), isFalse);
      expect(RegrasProgresso.perguntarRetomar(const Duration(minutes: 20), dur, creditos), isTrue);
      expect(RegrasProgresso.perguntarRetomar(const Duration(minutes: 44, seconds: 30), dur, creditos), isFalse);
    });
    test('série aponta para o próximo episódio; fim da série sai da fileira', () {
      final itens = [
        const ItemProgresso(chave: 'ep:1', tipo: 'episodio', concluido: true, posicaoMs: 2700000, atualizadoEm: 1, serieId: 'A'),
        const ItemProgresso(chave: 'ep:2', tipo: 'episodio', concluido: false, posicaoMs: 0, atualizadoEm: 2, serieId: 'A', proximoDaSerie: true),
        const ItemProgresso(chave: 'ep:9', tipo: 'episodio', concluido: false, posicaoMs: 600000, atualizadoEm: 3, serieId: 'B'),
        const ItemProgresso(chave: 'ep:10', tipo: 'episodio', concluido: true, posicaoMs: 2700000, atualizadoEm: 4, serieId: 'B'),
        const ItemProgresso(chave: 'filme:1', tipo: 'filme', concluido: false, posicaoMs: 120000, atualizadoEm: 5),
        const ItemProgresso(chave: 'filme:2', tipo: 'filme', concluido: true, posicaoMs: 7000000, atualizadoEm: 6),
      ];
      final r = selecionarContinuar(itens, (i) => i).map((i) => i.chave).toList();
      expect(r, ['filme:1', 'ep:2']);
    });
  });
}
