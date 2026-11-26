import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/versao.dart';
import '../../core/tv/tv_text_field.dart';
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
  final _usuario = TextEditingController();
  final _senha = TextEditingController();
  bool _enviando = false;
  String? _erro;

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
    return LayoutAcesso(
      titulo: 'Entre com seu usuário',
      filhos: [
        TvTextField(
          controller: _usuario,
          rotulo: 'Nome de usuário',
          icone: Icons.person_outline,
          autofocus: true,
          formatadores: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9._]')),
            LengthLimitingTextInputFormatter(24),
          ],
        ),
        const SizedBox(height: 14),
        TvTextField(
          controller: _senha,
          rotulo: 'Senha',
          icone: Icons.lock_outline,
          senha: true,
          acao: TextInputAction.done,
          onSubmitted: (_) => _entrar(),
        ),
        if (_erro != null) ...[
          const SizedBox(height: 12),
          Text(
            _erro!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.erro),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _enviando ? null : _entrar,
          child: _enviando
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Entrar'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _enviando ? null : () => context.push(Rotas.cadastro),
          child: const Text('Criar conta'),
        ),
        const SizedBox(height: 16),
        Text(
          AppVersao.rotulo,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.mu, fontSize: 12),
        ),
      ],
    );
  }
}
