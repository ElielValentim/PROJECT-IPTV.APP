import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

/// Erro com mensagem amigável em português, pronta para mostrar ao usuário.
class AppException implements Exception {
  const AppException(this.mensagem, {this.detalhe});

  final String mensagem;

  /// Detalhe técnico (nunca contém senha).
  final String? detalhe;

  @override
  String toString() => mensagem;
}

/// Converte qualquer erro em uma mensagem amigável em português.
String mensagemAmigavel(Object erro) {
  if (erro is AppException) return erro.mensagem;
  if (erro is DioException) {
    switch (erro.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'O servidor demorou demais para responder. Tente novamente.';
      case DioExceptionType.badResponse:
        final code = erro.response?.statusCode ?? 0;
        if (code == 401 || code == 403) {
          return 'Acesso negado pelo servidor. Confira usuário e senha.';
        }
        if (code == 404) return 'Endereço não encontrado no servidor.';
        if (code >= 500) {
          return 'O servidor está com problemas agora. Tente mais tarde.';
        }
        return 'O servidor respondeu com erro ($code).';
      case DioExceptionType.connectionError:
        return 'Não foi possível conectar ao servidor. Confira o endereço e a sua internet.';
      case DioExceptionType.cancel:
        return 'Operação cancelada.';
      case DioExceptionType.badCertificate:
        return 'O certificado de segurança do servidor é inválido.';
      default:
        if (erro.error is SocketException) {
          return 'Sem conexão com o servidor. Confira a sua internet.';
        }
        final d = detalheTecnico(erro.error ?? erro.message);
        if (d.toLowerCase().contains('connection closed')) {
          return 'O servidor fechou a conexão no meio da resposta (comum quando a lista é muito '
              'grande ou o provedor limita o acesso). Tente de novo em instantes. ($d)';
        }
        return d.isEmpty ? 'Falha de comunicação com o servidor.' : 'Falha de comunicação com o servidor ($d).';
    }
  }
  if (erro is SocketException) {
    return 'Sem conexão com a internet ou servidor fora do ar.';
  }
  if (erro is TimeoutException) {
    return 'A operação demorou demais. Tente novamente.';
  }
  if (erro is FormatException) {
    return 'O servidor enviou dados em um formato inesperado.';
  }
  if (erro is FileSystemException) {
    return 'Não foi possível ler o arquivo.';
  }
  return 'Algo deu errado. Tente novamente.';
}

/// Detalhe técnico curto, sem URLs (que podem conter usuário e senha).
String detalheTecnico(Object? e) {
  if (e == null) return '';
  var s = e.toString();
  s = s.replaceAll(RegExp(r'(uri|url)\s*=\s*\S+', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'[a-z]+://\S+', caseSensitive: false), '[endereço]');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.endsWith(',')) s = s.substring(0, s.length - 1);
  return s.length > 140 ? '${s.substring(0, 140)}…' : s;
}
