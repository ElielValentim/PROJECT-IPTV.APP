import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/device_profile.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/tv/vizinhos_foco.dart';
import '../../core/versao.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/sugestoes/sugestao_api.dart';

/// Configurações → Sobre → Enviar sugestão ou problema (**fora do protótipo**,
/// APP-11). Só envia no toque em "Enviar"; com erro, o texto continua na tela.
class SugestaoScreen extends ConsumerStatefulWidget {
  const SugestaoScreen({super.key});

  /// Celular, tablet e Windows. A TV fica como está (pedido do Eliel, 24/12/2026).
  static bool disponivel(DeviceProfile p) => !p.isTv || p.plataforma == 'windows';

  static Future<void> abrir(BuildContext context) => Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => const SugestaoScreen(),
    ),
  );

  @override
  ConsumerState<SugestaoScreen> createState() => _SugestaoScreenState();
}

class _SugestaoScreenState extends ConsumerState<SugestaoScreen> {
  final _texto = TextEditingController();
  bool _enviando = false;
  bool _enviada = false;
  bool _removeu = false;
  String? _erro;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_enviando || _enviada) return;
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      final removeu = await ref.read(sugestaoApiProvider).enviar(
        _texto.text,
        plataforma: ref.read(deviceProfileProvider).plataforma,
        versaoApp: AppVersao.versao,
      );
      if (!mounted) return;
      setState(() {
        _enviada = true;
        _removeu = removeu;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = mensagemAmigavel(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  static const _vizinhos = <String, Map<TraversalDirection, String?>>{
    'campo': {TraversalDirection.down: 'enviar'},
    'enviar': {TraversalDirection.up: 'campo', TraversalDirection.right: 'voltar', TraversalDirection.left: null},
    'voltar': {TraversalDirection.up: 'campo', TraversalDirection.left: 'enviar', TraversalDirection.right: null},
  };

  @override
  Widget build(BuildContext context) {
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
                child: VizinhosFoco(
                  vizinhos: _vizinhos,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Enviar sugestão ou problema', style: VnTipo.unbounded(24, peso: 700)),
                      const SizedBox(height: 12),
                      ...(_enviada ? _depois(texto) : _formulario(texto)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _formulario(TextStyle texto) => [
    Text('Conte o que podemos melhorar ou o que não funcionou.', style: texto),
    const SizedBox(height: 12),
    Text(
      'Não escreva usuário, senha nem o endereço da sua lista.',
      style: AppText.sora(14, cor: VnCor.ambar, peso: 600, altura: 1.5),
    ),
    const SizedBox(height: 16),
    VizinhosFoco.marca(
      'campo',
      TvTextField(
        controller: _texto,
        rotulo: 'Sua mensagem',
        rotuloAcima: true,
        teclado: TextInputType.multiline,
        acao: TextInputAction.newline,
        capitalizacao: TextCapitalization.sentences,
        maxLinhas: 6,
        autofocus: true,
      ),
    ),
    const SizedBox(height: 6),
    ValueListenableBuilder(
      valueListenable: _texto,
      builder: (_, v, _) {
        final n = SugestaoApi.tamanho(v.text);
        return Text(
          '$n de ${SugestaoApi.limite} caracteres',
          textAlign: TextAlign.end,
          style: AppText.sora(12, cor: n > SugestaoApi.limite ? AppColors.erro : AppColors.mu),
        );
      },
    ),
    const SizedBox(height: 10),
    Text(
      'Com a mensagem vão só a sua conta, este aparelho e a versão do app. Ela fica guardada por 90 dias.',
      style: AppText.sora(12, cor: AppColors.mu, altura: 1.5),
    ),
    if (_erro != null) ...[
      const SizedBox(height: 14),
      Text(_erro!, style: AppText.sora(14, cor: AppColors.erro, altura: 1.5)),
    ],
    const SizedBox(height: 20),
    Wrap(spacing: 12, runSpacing: 12, children: [
      VizinhosFoco.marca('enviar', VnBotao(texto: _enviando ? 'Enviando…' : 'Enviar', primario: true, onTap: _enviar)),
      VizinhosFoco.marca('voltar', VnBotao(texto: 'Voltar', onTap: () => Navigator.of(context).pop())),
    ]),
  ];

  List<Widget> _depois(TextStyle texto) => [
    Text('Mensagem enviada. Obrigado!', style: texto),
    if (_removeu) ...[
      const SizedBox(height: 12),
      Text('Tiramos do texto um trecho que parecia endereço ou senha.', style: texto),
    ],
    const SizedBox(height: 20),
    Align(
      alignment: Alignment.centerLeft,
      child: VnBotao(key: const ValueKey('fim'), texto: 'Voltar', primario: true, autofocus: true, onTap: () => Navigator.of(context).pop()),
    ),
  ];
}
