import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/data/atualizacao/atualizacao_controller.dart';
import 'package:vnexus_tv/data/atualizacao/versao_publicada.dart';
import 'package:vnexus_tv/data/supabase/acesso_controller.dart';
import 'package:vnexus_tv/data/supabase/regras_acesso.dart';
import 'package:vnexus_tv/features/acesso/telas_acesso.dart';
import 'package:vnexus_tv/features/atualizacao/telas_atualizacao.dart';

import 'golden/golden_utils.dart';

/// Verificação de atualização do app (PROMPT_LIGACAO_PAINEL §5).
void main() {
  VersaoPublicada v({
    bool disponivel = true,
    int? build = 9,
    String? minima,
    String versao = '1.0.8',
  }) => VersaoPublicada.fromMap({
    'plataforma': 'android',
    'forma_principal': 'arquivo',
    'disponivel': disponivel,
    'versao': disponivel ? versao : null,
    'codigo_build': disponivel ? build : null,
    'notas': 'Correções e melhorias',
    'obrigatoria': minima != null,
    'versao_minima': minima,
    'tamanho': 10,
    'sha256': 'ab' * 32,
    'link': 'https://admintv.vnexustec.com.br/baixar/android',
    'formas': [
      {'tipo': 'arquivo', 'rotulo': 'Baixar o APK', 'url': 'https://admintv.vnexustec.com.br/baixar/android', 'principal': true},
    ],
  });

  group('Comparação de versões', () {
    test('por partes numéricas (1.10.0 > 1.9.0)', () {
      expect(RegrasAcesso.compararVersoes('1.10.0', '1.9.0'), greaterThan(0));
      expect(RegrasAcesso.compararVersoes('1.9.0', '1.10.0'), lessThan(0));
      expect(RegrasAcesso.compararVersoes('1.0.7', '1.0.7'), 0);
      expect(RegrasAcesso.compararVersoes('1.0', '1.0.0'), 0);
    });
  });

  group('Decisão nada / disponível / obrigatória', () {
    TipoAtualizacao d(VersaoPublicada? p, {int build = 8, String versao = '1.0.7', int? dispensado}) =>
        decidirAtualizacao(publicada: p, buildInstalado: build, versaoInstalada: versao, buildDispensado: dispensado);

    test('sem resposta ou disponivel = false → nada', () {
      expect(d(null), TipoAtualizacao.nada);
      expect(d(v(disponivel: false)), TipoAtualizacao.nada);
    });

    test('build maior → disponível; igual ou menor → nada', () {
      expect(d(v(build: 9)), TipoAtualizacao.disponivel);
      expect(d(v(build: 8)), TipoAtualizacao.nada);
      expect(d(v(build: 7)), TipoAtualizacao.nada);
    });

    test('"Agora não" esconde até a próxima versão', () {
      expect(d(v(build: 9), dispensado: 9), TipoAtualizacao.nada);
      expect(d(v(build: 10), dispensado: 9), TipoAtualizacao.disponivel);
    });

    test('versão mínima maior que a instalada → obrigatória (nem o "Agora não" esconde)', () {
      expect(d(v(build: 12, minima: '1.0.8')), TipoAtualizacao.obrigatoria);
      expect(d(v(build: 12, minima: '1.0.8'), dispensado: 12), TipoAtualizacao.obrigatoria);
      expect(d(v(build: 12, minima: '1.10.0'), versao: '1.9.0'), TipoAtualizacao.obrigatoria);
      expect(d(v(build: 12, minima: '1.9.0'), versao: '1.10.0', build: 11), TipoAtualizacao.disponivel);
    });

    test('já com o build publicado: nunca pede de novo, mesmo com versão mínima errada no painel', () {
      // Caso real de 09/12/2026: publicado 1.8.0 (em vez de 1.0.8), build 9, obrigatória, mínima 1.8.0.
      expect(d(v(build: 9, minima: '1.8.0'), versao: '1.0.8', build: 9), TipoAtualizacao.nada);
      expect(d(v(build: 9, minima: '1.8.0'), versao: '1.0.9', build: 10), TipoAtualizacao.nada);
      // Quem ainda está no build 8 continua obrigado a atualizar.
      expect(d(v(build: 9, minima: '1.8.0'), versao: '1.0.7', build: 8), TipoAtualizacao.obrigatoria);
    });

    test('versao_minima nula nunca bloqueia', () {
      expect(d(v(build: 50)), TipoAtualizacao.disponivel);
    });
  });

  group('Resposta da API', () {
    test('lê os campos do contrato', () {
      final p = v(minima: '1.0.5');
      expect(p.disponivel, isTrue);
      expect(p.porArquivo, isTrue);
      expect(p.codigoBuild, 9);
      expect(p.versaoMinima, '1.0.5');
      expect(p.link, endsWith('/baixar/android'));
      expect(p.formas.first.principal, isTrue);
    });

    test('sem versão publicada', () {
      final p = VersaoPublicada.fromMap({
        'disponivel': false,
        'mensagem': 'Nenhuma versão disponível no momento',
        'versao': null,
        'codigo_build': null,
      });
      expect(p.disponivel, isFalse);
      expect(p.codigoBuild, isNull);
    });

    test('plataforma: Fire TV → firetv; resto → android', () {
      expect(plataformaDaApi('fire_tv'), 'firetv');
      expect(plataformaDaApi('android_tv'), 'android');
      expect(plataformaDaApi('tv_box'), 'android');
      expect(plataformaDaApi('celular'), 'android');
      expect(plataformaDaApi('windows'), 'windows');
    });
  });

  group('Conferência do APK (tamanho e sha256)', () {
    late Directory pasta;
    setUp(() => pasta = Directory.systemTemp.createTempSync('vn_apk'));
    tearDown(() => pasta.deleteSync(recursive: true));

    test('confere quando tamanho e sha256 batem; recusa quando não', () async {
      final f = File('${pasta.path}/a.apk')..writeAsBytesSync(utf8.encode('VNEXUS-APK'));
      final certo = sha256.convert(utf8.encode('VNEXUS-APK')).toString();
      expect(await arquivoConfere(f, tamanho: 10, sha256: certo), isTrue);
      expect(await arquivoConfere(f, tamanho: 10, sha256: certo.toUpperCase()), isTrue);
      expect(await arquivoConfere(f, tamanho: 11, sha256: certo), isFalse);
      expect(await arquivoConfere(f, tamanho: 10, sha256: 'ab' * 32), isFalse);
      expect(await arquivoConfere(File('${pasta.path}/nao.apk'), tamanho: 10), isFalse);
    });
  });

  group('Telas (fora do protótipo)', () {
    for (final tv in [false, true]) {
      final nome = tv ? 'TV' : 'celular';

      Widget comEstado(Widget filho, EstadoAtualizacao e) => ProviderScope(
        key: UniqueKey(),
        overrides: [
          isTvProvider.overrideWithValue(tv),
          whatsappSuporteProvider.overrideWithValue('5591986161990'),
          atualizacaoProvider.overrideWith(() => _AtualizacaoFixa(e)),
        ],
        child: appDemo(filho, tv: tv),
      );

      testWidgets('$nome — Atualização disponível', (t) async {
        await prepararTela(t, tv: tv);
        var fechou = false;
        await t.pumpWidget(
          comEstado(
            Scaffold(body: CaixaAtualizacaoDisponivel(aoFechar: () => fechou = true)),
            EstadoAtualizacao(tipo: TipoAtualizacao.disponivel, publicada: v()),
          ),
        );
        await t.pump();
        expect(find.text('Atualização disponível'), findsOneWidget);
        expect(find.text('Versão 1.0.8'), findsOneWidget);
        expect(find.text('Correções e melhorias'), findsOneWidget);
        expect(find.text('Atualizar'), findsOneWidget);
        await t.tap(find.text('Agora não'));
        await t.pump();
        expect(fechou, isTrue);
      });

      testWidgets('$nome — Atualização obrigatória (sem "Agora não", Voltar não sai)', (t) async {
        await prepararTela(t, tv: tv);
        await t.pumpWidget(
          comEstado(
            const AtualizacaoScreen(),
            EstadoAtualizacao(tipo: TipoAtualizacao.obrigatoria, publicada: v(minima: '1.0.8')),
          ),
        );
        await t.pump();
        expect(find.text('Atualização obrigatória'), findsOneWidget);
        expect(find.textContaining('instale a versão 1.0.8'), findsOneWidget);
        expect(find.text('Atualizar'), findsOneWidget);
        expect(find.text('Agora não'), findsNothing);
        expect(find.byWidgetPredicate((w) => w is PopScope && !w.canPop), findsOneWidget);
      });

      testWidgets('$nome — baixando e erro', (t) async {
        await prepararTela(t, tv: tv);
        await t.pumpWidget(
          comEstado(
            const Scaffold(body: Center(child: PainelBaixarAtualizacao())),
            EstadoAtualizacao(tipo: TipoAtualizacao.disponivel, publicada: v(), baixando: true, progresso: .42),
          ),
        );
        await t.pump();
        expect(find.text('Baixando… 42%'), findsOneWidget);
        await t.pumpWidget(
          comEstado(
            const Scaffold(body: Center(child: PainelBaixarAtualizacao())),
            EstadoAtualizacao(tipo: TipoAtualizacao.disponivel, publicada: v(), erro: msgFalhaDownload),
          ),
        );
        await t.pump();
        expect(find.text('Não foi possível baixar a atualização. Tente de novo.'), findsOneWidget);
      });
    }
  });

  // Prints celular + TV para docs/comparacao/atualizacao (fora do Git).
  // Gerar: flutter test --run-skipped --tags comparacao --update-goldens test/atualizacao_test.dart
  group('Capturas', () {
    for (final tv in [false, true]) {
      final nome = tv ? 'tv' : 'celular';
      Widget comEstado(Widget filho, EstadoAtualizacao e) => ProviderScope(
        key: UniqueKey(),
        overrides: [
          isTvProvider.overrideWithValue(tv),
          whatsappSuporteProvider.overrideWithValue('5591986161990'),
          atualizacaoProvider.overrideWith(() => _AtualizacaoFixa(e)),
        ],
        child: appDemo(filho, tv: tv),
      );

      testWidgets('$nome — capturas das telas de atualização', tags: ['comparacao'], (t) async {
        await prepararTela(t, tv: tv);
        await t.pumpWidget(
          comEstado(
            const AtualizacaoScreen(),
            EstadoAtualizacao(tipo: TipoAtualizacao.obrigatoria, publicada: v(minima: '1.0.8')),
          ),
        );
        await t.pump(const Duration(milliseconds: 500));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../docs/comparacao/atualizacao/$nome-atualizacao-obrigatoria.png'),
        );
        await t.pumpWidget(
          comEstado(
            Scaffold(
              body: Stack(
                children: [
                  const ColoredBox(color: Color(0xB3000000), child: SizedBox.expand()),
                  CaixaAtualizacaoDisponivel(aoFechar: () {}),
                ],
              ),
            ),
            EstadoAtualizacao(tipo: TipoAtualizacao.disponivel, publicada: v(), baixando: true, progresso: .42),
          ),
        );
        await t.pump(const Duration(milliseconds: 500));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../docs/comparacao/atualizacao/$nome-atualizacao-disponivel.png'),
        );
      });
    }
  });
}

class _AtualizacaoFixa extends AtualizacaoController {
  _AtualizacaoFixa(this._e);
  final EstadoAtualizacao _e;

  @override
  EstadoAtualizacao build() => _e;

  @override
  Future<void> agoraNao() async {}
}
