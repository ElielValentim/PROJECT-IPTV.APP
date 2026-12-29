import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/tv/vizinhos_foco.dart';
import '../../core/widgets/vn/vn.dart';
import '../../router/rotas.dart';
import '../acesso/layout_acesso.dart';

/// Texto que vai para o WhatsApp do suporte (nunca leva senha).
String mensagemEsqueciSenha(String usuario) {
  final u = usuario.trim().toLowerCase();
  return u.isEmpty ? 'Olá! Esqueci a senha do VNEXUS TV.' : 'Olá! Esqueci a senha do VNEXUS TV. Meu usuário é: $u.';
}

/// Login → Esqueci minha senha (**fora do protótipo**, APP-22). Só leva ao
/// suporte: não consulta o servidor nem diz se o usuário existe.
class EsqueciSenhaScreen extends ConsumerStatefulWidget {
  const EsqueciSenhaScreen({super.key, this.usuario = ''});

  /// O que a pessoa já digitou no login.
  final String usuario;

  @override
  ConsumerState<EsqueciSenhaScreen> createState() => _EsqueciSenhaScreenState();
}

class _EsqueciSenhaScreenState extends ConsumerState<EsqueciSenhaScreen> {
  late final _usuario = TextEditingController(text: widget.usuario);

  /// Setas no Windows, de cima para baixo.
  static const _vizinhos = <String, Map<TraversalDirection, String?>>{
    'usuario': {TraversalDirection.down: 'whatsapp'},
    'whatsapp': {
      TraversalDirection.up: 'usuario',
      TraversalDirection.down: 'voltar',
      TraversalDirection.left: null,
      TraversalDirection.right: null,
    },
    'voltar': {
      TraversalDirection.up: 'whatsapp',
      TraversalDirection.down: null,
      TraversalDirection.left: null,
      TraversalDirection.right: null,
    },
  };

  @override
  void dispose() {
    _usuario.dispose();
    super.dispose();
  }

  void _voltar() => context.canPop() ? context.pop() : context.go(Rotas.login);

  @override
  Widget build(BuildContext context) => VizinhosFoco(
    vizinhos: _vizinhos,
    child: ValueListenableBuilder(
      valueListenable: _usuario,
      builder: (context, v, _) => LayoutAcesso(
        titulo: 'Esqueceu a senha?',
        mensagem:
            'Fale com o suporte pelo WhatsApp cadastrado na sua conta. Depois de confirmar que a conta é sua, '
            'enviamos uma senha provisória para esse número.',
        mensagemWhatsapp: mensagemEsqueciSenha(v.text),
        botaoNoWindows: true,
        filhos: [
          VizinhosFoco.marca('usuario', TvTextField(
            controller: _usuario,
            rotulo: 'Nome de usuário',
            rotuloAcima: true,
            textoAjuda: 'Opcional',
            dica: 'seu.usuario',
            // No celular o teclado cobriria o botão do WhatsApp logo na abertura.
            autofocus: ref.watch(isTvProvider),
            acao: TextInputAction.done,
            formatadores: [
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9._]')),
              LengthLimitingTextInputFormatter(24),
            ],
          )),
        ],
        rodape: [
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: VizinhosFoco.marca('voltar', VnBotao(texto: 'Voltar ao login', onTap: _voltar)),
          ),
        ],
      ),
    ),
  );
}
