import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/conexao/envio_conexao.dart';
import '../../data/conexao/medidas.dart';
import '../../data/conexao/teste_conexao.dart';
import '../acesso/layout_acesso.dart';

/// Configurações → Sobre → Testar conexão (**fora do protótipo**, APP-15).
/// Só começa quando a pessoa pede, depois do aviso de gasto de dados.
class TesteConexaoScreen extends ConsumerStatefulWidget {
  const TesteConexaoScreen({super.key});

  static Future<void> abrir(BuildContext context) => Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => const TesteConexaoScreen(),
    ),
  );

  @override
  ConsumerState<TesteConexaoScreen> createState() => _TesteConexaoScreenState();
}

class _TesteConexaoScreenState extends ConsumerState<TesteConexaoScreen> {
  TesteConexao? _teste;
  EtapaTeste? _etapa;
  double? _fracao;
  ResultadoConexao? _r;
  String? _erro;

  @override
  void dispose() {
    _teste?.cancelar();
    super.dispose();
  }

  Future<void> _comecar() async {
    if (_etapa != null) return;
    final t = _teste = ref.read(testeConexaoProvider)();
    setState(() {
      _etapa = EtapaTeste.preparando;
      _fracao = null;
      _r = null;
      _erro = null;
    });
    try {
      final r = await t.executar(aoAndar: (e, f) {
        // Um quadro a cada 2% já basta (TV Box fraca).
        if (!mounted || (e == _etapa && f != null && _fracao != null && (f - _fracao!).abs() < .02)) return;
        setState(() {
          _etapa = e;
          _fracao = f;
        });
      });
      if (!mounted) return;
      setState(() => _r = r);
      if (r != null) unawaited(registrarResultado(ref, r));
    } catch (e) {
      if (mounted) setState(() => _erro = mensagemAmigavel(e));
    } finally {
      if (mounted) setState(() => _etapa = null);
    }
  }

  static String _n(double? v, String unidade, {int casas = 0}) =>
      v == null ? 'Não foi possível medir' : '${v.toStringAsFixed(casas).replaceAll('.', ',')} $unidade';

  @override
  Widget build(BuildContext context) {
    final r = _r;
    final rodando = _etapa != null;
    final texto = AppText.sora(14, cor: AppColors.tx, altura: 1.5);
    return Scaffold(
      body: FundoMarca(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Testar conexão', style: VnTipo.unbounded(24, peso: 700)),
                    const SizedBox(height: 12),
                    Text(
                      'O teste mede a internet deste aparelho e gasta cerca de ${TesteConexao.megasGastos} MB. '
                      'Se você usa dados móveis, isso sai do seu pacote.',
                      style: texto,
                    ),
                    const SizedBox(height: 20),
                    if (rodando) ...[
                      Text(
                        switch (_etapa!) {
                          EtapaTeste.preparando => 'Preparando o teste…',
                          EtapaTeste.latencia => 'Medindo o tempo de resposta…',
                          EtapaTeste.download => 'Medindo o download…',
                          EtapaTeste.upload => 'Medindo o envio…',
                          EtapaTeste.terminando => 'Terminando…',
                        },
                        style: texto,
                      ),
                      const SizedBox(height: 12),
                      if (_fracao != null)
                        VnPbar(valor: _fracao!)
                      else
                        const Align(alignment: Alignment.centerLeft, child: VnGiro(tamanho: 28, espessura: 3)),
                    ],
                    if (_erro != null) Text(_erro!, style: AppText.sora(14, cor: AppColors.erro, altura: 1.5)),
                    if (r != null && r.semConexao)
                      Text('Este aparelho está sem conexão com a internet. Confira o Wi-Fi ou o cabo.', style: AppText.sora(14, cor: AppColors.erro, altura: 1.5)),
                    if (r != null && !r.semConexao) ...[
                      LinhaInfo('Download', _n(r.downloadMbps, 'Mbps', casas: 1)),
                      LinhaInfo('Envio', _n(r.uploadMbps, 'Mbps', casas: 1)),
                      LinhaInfo('Tempo de resposta', _n(r.latenciaMs, 'ms')),
                      LinhaInfo('Variação', _n(r.jitterMs, 'ms')),
                      LinhaInfo('Resposta durante o download', _n(r.latenciaCargaMs, 'ms')),
                      LinhaInfo('Pedidos sem resposta', '${r.falhas} de ${r.requisicoes}'),
                      const SizedBox(height: 10),
                      Text('Os números valem para este aparelho, neste momento.', style: AppText.sora(12, cor: AppColors.mu)),
                    ],
                    const SizedBox(height: 24),
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      if (!rodando)
                        VnBotao(texto: r == null && _erro == null ? 'Começar o teste' : 'Testar de novo', primario: true, autofocus: true, onTap: _comecar),
                      VnBotao(texto: rodando ? 'Cancelar' : 'Voltar', onTap: () => Navigator.of(context).pop()),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
