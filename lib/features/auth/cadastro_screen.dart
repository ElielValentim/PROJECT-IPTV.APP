import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/tv/vizinhos_foco.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/auth_repository.dart';
import '../acesso/layout_acesso.dart';

class CadastroScreen extends ConsumerStatefulWidget {
  const CadastroScreen({super.key});

  @override
  ConsumerState<CadastroScreen> createState() => _CadastroScreenState();
}

enum _Disp { vazio, invalido, verificando, disponivel, emUso, erro }

class _CadastroScreenState extends ConsumerState<CadastroScreen> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _usuario = TextEditingController();
  final _whatsapp = TextEditingController();
  final _senha = TextEditingController();
  final _confirma = TextEditingController();
  Timer? _debounce;
  _Disp _disp = _Disp.vazio;
  bool _enviando = false;
  String? _erro;

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_nome, _usuario, _whatsapp, _senha, _confirma]) {
      c.dispose();
    }
    super.dispose();
  }

  void _usuarioMudou(String v) {
    _debounce?.cancel();
    final u = v.trim().toLowerCase();
    if (u.isEmpty) {
      setState(() => _disp = _Disp.vazio);
      return;
    }
    if (!regexUsuario.hasMatch(u)) {
      setState(() => _disp = _Disp.invalido);
      return;
    }
    setState(() => _disp = _Disp.verificando);
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      try {
        final ok = await ref.read(authRepositoryProvider).usuarioDisponivel(u);
        if (mounted && _usuario.text.trim().toLowerCase() == u) {
          setState(() => _disp = ok ? _Disp.disponivel : _Disp.emUso);
        }
      } catch (_) {
        if (mounted) setState(() => _disp = _Disp.erro);
      }
    });
  }

  String? get _textoDisp => switch (_disp) {
    _Disp.vazio => '3 a 24 caracteres: letras minúsculas, números, ponto ou sublinhado.',
    _Disp.invalido => 'Use só letras minúsculas, números, ponto ou sublinhado (3 a 24).',
    _Disp.verificando => 'Verificando…',
    _Disp.disponivel => 'Disponível ✓',
    _Disp.emUso => 'Este nome de usuário já existe.',
    _Disp.erro => 'Não foi possível verificar agora.',
  };

  Color get _corDisp => switch (_disp) {
    _Disp.disponivel => AppColors.sucesso,
    _Disp.emUso || _Disp.invalido => AppColors.erro,
    _ => AppColors.mu,
  };

  Future<void> _criar() async {
    setState(() => _erro = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_disp == _Disp.emUso || _disp == _Disp.invalido) {
      setState(() => _erro = 'Escolha outro nome de usuário.');
      return;
    }
    setState(() => _enviando = true);
    try {
      await ref.read(authRepositoryProvider).cadastrar(
        nome: _nome.text,
        usuario: _usuario.text,
        whatsapp: _whatsapp.text,
        senha: _senha.text,
      );
      await ref.read(acessoProvider.notifier).aposLogin();
    } catch (e) {
      if (mounted) setState(() => _erro = mensagemAmigavel(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  /// Setas no Windows: Confirme a senha ↓ Criar conta; nos botões, → não volta aos campos.
  static const _vizinhos = <String, Map<TraversalDirection, String?>>{
    'confirma': {TraversalDirection.down: 'criar'},
    'criar': {TraversalDirection.up: 'confirma', TraversalDirection.right: 'ja-tenho', TraversalDirection.down: null},
    'ja-tenho': {TraversalDirection.up: 'confirma', TraversalDirection.left: 'criar', TraversalDirection.right: null, TraversalDirection.down: null},
  };

  @override
  Widget build(BuildContext context) {
    return VizinhosFoco(
      vizinhos: _vizinhos,
      child: LayoutAcesso(
      titulo: 'Crie seu usuário VNEXUS.',
      mensagem: 'Um usuário por pessoa. Depois do cadastro, o administrador '
          'precisa liberar o seu acesso.',
      filhos: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TvTextField(
                controller: _nome,
                rotulo: 'Seu nome',
                rotuloAcima: true,
                autofocus: true,
                capitalizacao: TextCapitalization.words,
                validador: (v) => (v == null || v.trim().length < 2)
                    ? 'Informe o seu nome.'
                    : null,
              ),
              const SizedBox(height: 14),
              TvTextField(
                controller: _usuario,
                rotulo: 'Nome de usuário',
                rotuloAcima: true,
                onChanged: _usuarioMudou,
                formatadores: [
                  _MinusculasFormatter(),
                  FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9._]')),
                  LengthLimitingTextInputFormatter(24),
                ],
                validador: (v) => regexUsuario.hasMatch((v ?? '').trim())
                    ? null
                    : 'Nome de usuário inválido.',
              ),
              Padding(
                padding: const EdgeInsets.only(left: 6, top: 6),
                child: Text(_textoDisp ?? '', style: AppText.sora(12, cor: _corDisp)),
              ),
              const SizedBox(height: 14),
              TvTextField(
                controller: _whatsapp,
                rotulo: 'WhatsApp (com DDD)',
                rotuloAcima: true,
                teclado: TextInputType.phone,
                formatadores: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9 ()+-]')),
                  LengthLimitingTextInputFormatter(20),
                ],
                validador: (v) =>
                    (v ?? '').replaceAll(RegExp(r'\D'), '').length < 10
                    ? 'Informe o WhatsApp com DDD.'
                    : null,
              ),
              const SizedBox(height: 14),
              TvTextField(
                controller: _senha,
                rotulo: 'Senha',
                rotuloAcima: true,
                senha: true,
                validador: (v) => (v ?? '').length < 6
                    ? 'A senha precisa ter pelo menos 6 caracteres.'
                    : null,
              ),
              const SizedBox(height: 14),
              VizinhosFoco.marca('confirma', TvTextField(
                controller: _confirma,
                rotulo: 'Confirme a senha',
                rotuloAcima: true,
                senha: true,
                acao: TextInputAction.done,
                onSubmitted: (_) => _criar(),
                validador: (v) =>
                    v != _senha.text ? 'As senhas não conferem.' : null,
              )),
            ],
          ),
        ),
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
                : VizinhosFoco.marca('criar', VnBotao(texto: 'Criar conta', primario: true, onTap: _criar, sufixo: Icons.chevron_right_rounded)),
            VizinhosFoco.marca('ja-tenho', VnBotao(texto: 'Já tenho conta', onTap: () => Navigator.of(context).maybePop())),
          ],
        ),
      ],
    ));
  }
}

class _MinusculasFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue a, TextEditingValue b) =>
      b.copyWith(text: b.text.toLowerCase());
}
