import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/tv/vizinhos_foco.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/auth_repository.dart';

/// Configurações → Minha conta → Alterar senha (**fora do protótipo**, APP-22).
/// As senhas ficam só nos campos desta tela: nada é gravado.
class AlterarSenhaScreen extends ConsumerStatefulWidget {
  const AlterarSenhaScreen({super.key});

  /// Por cima do menu: na TV, o teclado aberto não aperta o menu lateral.
  static Future<void> abrir(BuildContext context) => Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => const AlterarSenhaScreen(),
    ),
  );

  @override
  ConsumerState<AlterarSenhaScreen> createState() => _AlterarSenhaScreenState();
}

class _AlterarSenhaScreenState extends ConsumerState<AlterarSenhaScreen> {
  final _form = GlobalKey<FormState>();
  final _atual = TextEditingController();
  final _nova = TextEditingController();
  final _confirma = TextEditingController();
  bool _enviando = false;
  bool _pronto = false;
  String? _erro;

  /// Setas no Windows, de cima para baixo.
  static const _vizinhos = <String, Map<TraversalDirection, String?>>{
    'atual': {TraversalDirection.down: 'nova'},
    'nova': {TraversalDirection.up: 'atual', TraversalDirection.down: 'confirma'},
    'confirma': {TraversalDirection.up: 'nova', TraversalDirection.down: 'salvar'},
    'salvar': {TraversalDirection.up: 'confirma', TraversalDirection.down: 'voltar', TraversalDirection.right: null},
    'voltar': {TraversalDirection.up: 'salvar', TraversalDirection.down: null, TraversalDirection.right: null},
  };

  @override
  void initState() {
    super.initState();
    // O aviso de "sem internet" pode ser antigo: confere de novo ao abrir.
    if (ref.read(acessoProvider).offline) {
      Future.microtask(() {
        if (mounted) ref.read(acessoProvider.notifier).verificar();
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_atual, _nova, _confirma]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_enviando || _pronto) return;
    setState(() => _erro = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _enviando = true);
    try {
      await ref.read(authRepositoryProvider).alterarSenha(_atual.text, _nova.text);
      if (!mounted) return;
      for (final c in [_atual, _nova, _confirma]) {
        c.clear();
      }
      setState(() => _pronto = true);
    } catch (e) {
      if (mounted) setState(() => _erro = mensagemAmigavel(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texto = AppText.sora(14, cor: AppColors.tx, altura: 1.5);
    // Durante a troca a tela fica aberta, para o resultado sempre aparecer.
    return PopScope(
      canPop: !_enviando,
      child: Scaffold(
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
                        Text('Alterar senha', style: VnTipo.unbounded(24, peso: 700)),
                        const SizedBox(height: 12),
                        ...(_pronto ? _depois(texto) : _formulario(texto)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _formulario(TextStyle texto) {
    final erro = _erro ?? (ref.watch(acessoProvider.select((a) => a.offline)) ? msgSenhaSemInternet : null);
    return [
      Text('Digite a senha atual e escolha a nova, com pelo menos 6 caracteres.', style: texto),
      const SizedBox(height: 16),
      Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VizinhosFoco.marca('atual', TvTextField(
              controller: _atual,
              rotulo: 'Senha atual',
              rotuloAcima: true,
              senha: true,
              autofocus: true,
              validador: (v) => (v ?? '').isEmpty ? 'Informe a senha atual.' : null,
            )),
            const SizedBox(height: 14),
            VizinhosFoco.marca('nova', TvTextField(
              controller: _nova,
              rotulo: 'Nova senha',
              rotuloAcima: true,
              senha: true,
              validador: (v) {
                if ((v ?? '').length < 6) return 'A senha precisa ter pelo menos 6 caracteres.';
                return v == _atual.text ? msgSenhaIgual : null;
              },
            )),
            const SizedBox(height: 14),
            VizinhosFoco.marca('confirma', TvTextField(
              controller: _confirma,
              rotulo: 'Confirme a nova senha',
              rotuloAcima: true,
              senha: true,
              acao: TextInputAction.done,
              onSubmitted: (_) => _salvar(),
              validador: (v) => v != _nova.text ? 'As senhas não conferem.' : null,
            )),
          ],
        ),
      ),
      if (erro != null) ...[
        const SizedBox(height: 14),
        Text(erro, style: AppText.sora(14, cor: AppColors.erro, altura: 1.5)),
      ],
      const SizedBox(height: 20),
      // Um botão por linha: a seta para baixo sempre chega primeiro em "Salvar".
      Align(
        alignment: Alignment.centerLeft,
        child: VizinhosFoco.marca('salvar', VnBotao(texto: _enviando ? 'Salvando…' : 'Salvar nova senha', primario: true, onTap: _salvar)),
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: VizinhosFoco.marca('voltar', VnBotao(texto: 'Voltar', onTap: () => Navigator.of(context).maybePop())),
      ),
    ];
  }

  List<Widget> _depois(TextStyle texto) => [
    Text('Senha alterada. Nos outros aparelhos, entre de novo com a nova senha.', style: texto),
    const SizedBox(height: 20),
    Align(
      alignment: Alignment.centerLeft,
      child: VnBotao(key: const ValueKey('fim'), texto: 'Voltar', primario: true, autofocus: true, onTap: () => Navigator.of(context).maybePop()),
    ),
  ];
}
