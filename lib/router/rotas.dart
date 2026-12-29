/// Caminhos de todas as telas do app.
class Rotas {
  Rotas._();

  // Acesso
  static const splash = '/splash';
  static const manutencao = '/manutencao';
  static const atualizacao = '/atualizacao';
  static const login = '/login';
  static const cadastro = '/cadastro';
  static const esqueciSenha = '/esqueci-senha';
  static const aguardando = '/aguardando';
  static const bloqueado = '/bloqueado';
  static const vencido = '/vencido';
  static const limiteTelas = '/limite-telas';
  static const offline = '/offline';
  static const naoConfigurado = '/nao-configurado';
  static const nomeAparelho = '/nome-aparelho';

  // Listas
  static const conectarLista = '/listas/conectar';
  static const preparandoLista = '/listas/preparando';

  // Conteúdo (dentro do menu)
  static const inicio = '/inicio';
  static const aoVivo = '/ao-vivo';
  static const filmes = '/filmes';
  static const series = '/series';
  static const guia = '/guia';
  static const busca = '/busca';
  static const config = '/config';
  static const minhaLista = '/minha-lista';
  static const ajustes = '/ajustes';

  // Telas cheias
  static const filme = '/filme';
  static const serie = '/serie';
  static const player = '/player';

  /// Telas de controle de acesso (o app redireciona automaticamente entre elas).
  static const telasDeAcesso = {
    splash,
    manutencao,
    atualizacao,
    login,
    cadastro,
    esqueciSenha,
    aguardando,
    bloqueado,
    vencido,
    limiteTelas,
    offline,
    naoConfigurado,
    nomeAparelho,
  };
}
