/// Constantes gerais do VNEXUS TV.
class AppConst {
  AppConst._();

  static const String nomeApp = 'VNEXUS TV';
  static const String logo = 'assets/images/logo_vnexus_tv.png';
  static const String demoM3u = 'assets/demo/lista_demo.m3u';

  /// WhatsApp de suporte padrão. `config_app.whatsapp_suporte` tem prioridade.
  static const String whatsappPadrao = '5591986161990';

  /// Domínio interno usado para transformar o nome de usuário em e-mail no Supabase Auth.
  static const String dominioEmailInterno = 'usuarios.vnexustv.app';

  static const String avisoLegal =
      'O VNEXUS TV é apenas um reprodutor. Não fornecemos, hospedamos nem '
      'vendemos canais, filmes ou listas. O conteúdo é de responsabilidade do '
      'provedor da lista do usuário.';

  /// Palavras que identificam categorias de conteúdo adulto.
  static const List<String> palavrasAdulto = [
    'adult',
    'xxx',
    '+18',
    '18+',
    'adulto',
    'porn',
  ];

  static const Duration timeoutRede = Duration(seconds: 25);
}

/// Formata um número de WhatsApp brasileiro para exibição: (91) 9 8616-1990.
String formatarWhatsapp(String numero) {
  var d = numero.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('55') && d.length >= 12) d = d.substring(2);
  if (d.length == 11) {
    return '(${d.substring(0, 2)}) ${d.substring(2, 3)} '
        '${d.substring(3, 7)}-${d.substring(7)}';
  }
  if (d.length == 10) {
    return '(${d.substring(0, 2)}) ${d.substring(2, 6)}-${d.substring(6)}';
  }
  return numero;
}

/// Link `wa.me` a partir de um número em qualquer formato.
String linkWhatsapp(String numero, {String? mensagem}) {
  var d = numero.replaceAll(RegExp(r'\D'), '');
  if (!d.startsWith('55') && d.length <= 11) d = '55$d';
  final texto = mensagem == null
      ? ''
      : '?text=${Uri.encodeComponent(mensagem)}';
  return 'https://wa.me/$d$texto';
}
