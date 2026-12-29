import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors.dart';
import '../../core/versao.dart';
import '../../core/widgets/vn/vn.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/tv/vizinhos_foco.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/auth_repository.dart';
import '../../router/rotas.dart';
import '../acesso/layout_acesso.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  /// Setas no Windows: Senha ↓ Entrar; nos botões, → não volta aos campos.
  static const _vizinhos = <String, Map<TraversalDirection, String?>>{
    'senha': {TraversalDirection.down: 'entrar'},
    'entrar': {TraversalDirection.up: 'senha', TraversalDirection.right: 'criar', TraversalDirection.down: 'esqueci'},
    'criar': {TraversalDirection.up: 'senha', TraversalDirection.left: 'entrar', TraversalDirection.right: null, TraversalDirection.down: 'esqueci'},
    'esqueci': {TraversalDirection.up: 'entrar', TraversalDirection.left: null, TraversalDirection.right: null, TraversalDirection.down: null},
  };

  final _usuario = TextEditingController();
  final _senha = TextEditingController();
  bool _enviando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    // "Novos cadastros" pode ter mudado no painel: relê `config_app`.
    Future.microtask(() => ref.read(acessoProvider.notifier).atualizarConfig());
  }

  @override
  void dispose() {
    _usuario.dispose();
    _senha.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    final u = _usuario.text.trim().toLowerCase();
    if (u.isEmpty || _senha.text.isEmpty) {
      setState(() => _erro = 'Informe o nome de usuário e a senha.');
      return;
    }
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      await ref.read(authRepositoryProvider).entrar(u, _senha.text);
      await ref.read(acessoProvider.notifier).aposLogin();
    } catch (e) {
      if (mounted) setState(() => _erro = mensagemAmigavel(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cadastroLigado = ref.watch(acessoProvider.select((a) => a.config.novosCadastros));
    return VizinhosFoco(
      vizinhos: _vizinhos,
      child: LayoutAcesso(
      titulo: 'Entre com seu usuário VNEXUS.',
      mensagem: 'O acesso ao aplicativo é liberado pelo administrador. Use o usuário e a senha que você cadastrou.',
      filhos: [
        TvTextField(
          controller: _usuario,
          rotulo: 'Nome de usuário',
          rotuloAcima: true,
          dica: 'seu.usuario',
          autofocus: true,
          formatadores: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9._]')),
            LengthLimitingTextInputFormatter(24),
          ],
        ),
        const SizedBox(height: 14),
        VizinhosFoco.marca('senha', TvTextField(
          controller: _senha,
          rotulo: 'Senha',
          rotuloAcima: true,
          senha: true,
          acao: TextInputAction.done,
          onSubmitted: (_) => _entrar(),
        )),
        if (_erro != null) ...[
          const SizedBox(height: 12),
          Text(_erro!, style: VnTipo.sora(13, cor: VnCor.erro)),
        ],
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _enviando
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                    child: VnGiro(tamanho: 22, espessura: 2.5),
                  )
                : VizinhosFoco.marca('entrar', VnBotao(texto: 'Entrar', icone: null, primario: true, onTap: _entrar, sufixo: Icons.chevron_right_rounded)),
            if (cadastroLigado)
              VizinhosFoco.marca('criar', VnBotao(texto: 'Criar conta', onTap: _enviando ? () {} : () => context.push(Rotas.cadastro))),
          ],
        ),
        const SizedBox(height: 12),
        // Fora do protótipo (APP-22). Linha própria: na TV, as setas dos outros botões não mudam.
        Align(
          alignment: Alignment.centerLeft,
          child: VizinhosFoco.marca('esqueci', VnBotao(
            texto: 'Esqueci minha senha',
            pequeno: true,
            onTap: _enviando ? () {} : () => context.push(Rotas.esqueciSenha, extra: _usuario.text.trim()),
          )),
        ),
        const SizedBox(height: 14),
        Text(AppVersao.rotulo, style: VnTipo.sora(11.5, cor: VnCor.mu)),
      ],
    ));
  }
}
