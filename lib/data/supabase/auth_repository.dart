import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants.dart';
import '../../core/env.dart';
import '../../core/errors.dart';

/// Cliente do Supabase, ou `null` quando o app foi compilado sem as chaves.
final supabaseProvider = Provider<SupabaseClient?>((ref) {
  if (!Env.supabaseConfigurado) return null;
  try {
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
});

/// Texto exato quando o admin desligou "Novos cadastros" no painel.
const msgCadastrosDesativados = 'Novos cadastros estão desativados no momento.';

const msgSenhaSemInternet = 'Conecte-se à internet para alterar a senha.';
const msgSenhaIgual = 'A nova senha precisa ser diferente da atual.';

/// Regras do nome de usuário: minúsculas, letras/números/ponto/sublinhado, 3 a 24.
final regexUsuario = RegExp(r'^[a-z0-9._]{3,24}$');

String emailInterno(String usuario) =>
    '${usuario.trim().toLowerCase()}@${AppConst.dominioEmailInterno}';

class AuthRepository {
  AuthRepository(this._sb);
  final SupabaseClient? _sb;

  SupabaseClient get _c {
    final c = _sb;
    if (c == null) {
      throw const AppException(
        'O app não está configurado com o servidor. Fale com o suporte.',
      );
    }
    return c;
  }

  Session? get sessao => _sb?.auth.currentSession;
  String? get uid => _sb?.auth.currentUser?.id;

  Future<void> entrar(String usuario, String senha) async {
    try {
      await _c.auth.signInWithPassword(
        email: emailInterno(usuario),
        password: senha,
      );
    } on AuthException catch (e) {
      throw AppException(_traduzirAuth(e));
    } catch (e) {
      throw AppException(mensagemAmigavel(e));
    }
  }

  /// Cria a conta. Retorna `true` se já entrou (confirmação de e-mail desativada).
  Future<bool> cadastrar({
    required String nome,
    required String usuario,
    required String whatsapp,
    required String senha,
  }) async {
    final u = usuario.trim().toLowerCase();
    // "Novos cadastros" desligado: avisa antes de tentar (o banco recusaria).
    if (await novosCadastrosLigados() == false) throw const AppException(msgCadastrosDesativados);
    try {
      final r = await _c.auth.signUp(
        email: emailInterno(u),
        password: senha,
        data: {
          'usuario': u,
          'nome': nome.trim(),
          'whatsapp': whatsapp.replaceAll(RegExp(r'\D'), ''),
        },
      );
      if (r.session == null) {
        // Confirmação de e-mail ligada no painel: tenta entrar direto.
        try {
          await entrar(u, senha);
        } catch (_) {
          throw const AppException(
            'Conta criada, mas o servidor exige confirmação de e-mail. '
            'Peça ao administrador para desativar essa opção.',
          );
        }
      }
      return true;
    } on AuthException catch (e) {
      // O trigger do banco recusa com P0001, mas o Auth só devolve
      // "Database error saving new user": confere a chave para dar o motivo certo.
      if (e.message.toLowerCase().contains('database error saving new user') ||
          e.message.contains(msgCadastrosDesativados)) {
        if (await novosCadastrosLigados() == false || e.message.contains(msgCadastrosDesativados)) {
          throw const AppException(msgCadastrosDesativados);
        }
      }
      throw AppException(_traduzirAuth(e));
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException(mensagemAmigavel(e));
    }
  }

  /// `config_app.novos_cadastros` (legível sem login). `null` se não deu para ler.
  Future<bool?> novosCadastrosLigados() async {
    final c = _sb;
    if (c == null) return null;
    try {
      final r = await c
          .from('config_app')
          .select('valor')
          .eq('chave', 'novos_cadastros')
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      if (r == null) return true;
      return r['valor']?.toString().trim().toLowerCase() != 'false';
    } catch (_) {
      return null;
    }
  }

  /// `true` se o nome de usuário pode ser usado.
  Future<bool> usuarioDisponivel(String usuario) async {
    final u = usuario.trim().toLowerCase();
    if (!regexUsuario.hasMatch(u)) return false;
    final r = await _c.rpc('usuario_disponivel', params: {'p_usuario': u});
    return r == true;
  }

  /// Troca a senha de quem está conectado, conferindo antes a [atual]. Com a
  /// senha atual errada o servidor recusa e a sessão existente continua.
  Future<void> alterarSenha(String atual, String nova) async {
    const prazo = Duration(seconds: 15);
    final email = _c.auth.currentUser?.email;
    if (email == null) throw const AppException('Entre de novo na sua conta para alterar a senha.');
    try {
      await _c.auth.signInWithPassword(email: email, password: atual).timeout(prazo);
    } on AuthException catch (e) {
      if (_semRede(e)) throw const AppException(msgSenhaSemInternet);
      final m = e.message.toLowerCase();
      if (e.code == 'invalid_credentials' || m.contains('invalid login') || m.contains('invalid credentials')) {
        throw const AppException('A senha atual está incorreta.');
      }
      throw AppException(_traduzirAuth(e));
    } on Exception catch (e) {
      throw AppException(_semRede(e) ? msgSenhaSemInternet : mensagemAmigavel(e));
    }
    try {
      await _c.auth.updateUser(UserAttributes(password: nova)).timeout(prazo);
    } on AuthException catch (e) {
      if (_semRede(e)) throw const AppException(_msgSenhaSemConfirmacao);
      if (e is AuthWeakPasswordException) throw const AppException('Esta senha é fácil de adivinhar. Escolha outra.');
      throw AppException(_traduzirAuth(e));
    } on Exception catch (e) {
      throw AppException(_semRede(e) ? _msgSenhaSemConfirmacao : mensagemAmigavel(e));
    }
  }

  /// O pedido da troca saiu, mas a resposta não chegou: ela pode ter valido.
  static const _msgSenhaSemConfirmacao =
      'A conexão caiu antes da confirmação. Tente de novo. Se a senha atual não for aceita, a nova já está valendo.';

  /// Sem resposta do servidor (o gotrue embrulha a falha de rede sem código HTTP).
  static bool _semRede(Object e) =>
      e is SocketException || e is TimeoutException || (e is AuthRetryableFetchException && e.statusCode == null);

  Future<void> sair() async {
    try {
      await _sb?.auth.signOut();
    } catch (_) {
      // Mesmo sem internet a sessão local é apagada.
    }
  }

  String _traduzirAuth(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login') || m.contains('invalid credentials')) {
      return 'Usuário ou senha incorretos.';
    }
    if (e.code == 'same_password' || m.contains('different from the old password')) return msgSenhaIgual;
    // Conta com verificação em 2 etapas (administrador): o app não faz a 2ª etapa.
    if (e.code == 'insufficient_aal' || m.contains('aal2')) return 'Altere a senha desta conta pelo suporte.';
    if (m.contains('already registered') || m.contains('already been registered') ||
        m.contains('user already exists')) {
      return 'Este nome de usuário já está em uso.';
    }
    if (m.contains('database error saving new user')) {
      return 'Não foi possível criar a conta. O nome de usuário pode já existir.';
    }
    if (m.contains('password') && (m.contains('6') || m.contains('short') || m.contains('weak'))) {
      return 'A senha precisa ter pelo menos 6 caracteres.';
    }
    if (m.contains('signups are disabled') || m.contains('signup is disabled') ||
        m.contains('logins are disabled') || m.contains('provider is disabled') ||
        m.contains('provider_disabled')) {
      return 'O cadastro e o login estão desativados no servidor. Fale com o suporte.';
    }
    if (m.contains('email address') && m.contains('invalid')) {
      return 'Nome de usuário não aceito pelo servidor. Tente outro.';
    }
    if (m.contains('email not confirmed')) {
      return 'Conta aguardando confirmação no servidor. Fale com o suporte.';
    }
    if (e.statusCode == '429' || m.contains('rate limit') || m.contains('too many') || m.contains('for security purposes')) {
      return 'Muitas tentativas. Aguarde alguns minutos e tente de novo.';
    }
    if (m.contains('network') || m.contains('socket') || m.contains('failed host lookup')) {
      return 'Sem conexão com o servidor. Confira a sua internet.';
    }
    return 'Não foi possível concluir. Tente novamente.';
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(supabaseProvider)),
);
