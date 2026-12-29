import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/atualizacao/atualizacao_controller.dart';
import '../data/atualizacao/versao_publicada.dart';
import '../data/iptv/modelos.dart';
import '../data/local/listas_store.dart';
import '../data/supabase/acesso_controller.dart';
import '../data/supabase/modelos_acesso.dart';
import '../features/acesso/telas_acesso.dart';
import '../features/ao_vivo/ao_vivo_screen.dart';
import '../features/auth/cadastro_screen.dart';
import '../features/auth/esqueci_senha_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/busca/busca_screen.dart';
import '../features/busca/escopo_busca.dart';
import '../features/comum/tela_nao_encontrada.dart';
import '../features/configuracoes/configuracoes_screen.dart';
import '../features/filmes/filme_detalhe_screen.dart';
import '../features/filmes/vod_screen.dart';
import '../features/guia/guia_screen.dart';
import '../features/inicio/inicio_screen.dart';
import '../features/minha_lista/minha_lista_screen.dart';
import '../features/listas/adicionar_lista_screen.dart';
import '../features/listas/listas_controller.dart';
import '../features/listas/preparando_lista_screen.dart';
import '../features/player/item_reproducao.dart';
import '../features/player/abrir_player.dart';
import '../features/player/player_screen.dart';
import '../features/series/serie_detalhe_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/splash/splash_screen.dart';
import 'rotas.dart';

/// Rota de cada decisão de acesso (`null` = liberado).
String? rotaDaDecisao(DecisaoAcesso d) => switch (d) {
  DecisaoAcesso.carregando => Rotas.splash,
  DecisaoAcesso.naoConfigurado => Rotas.naoConfigurado,
  DecisaoAcesso.manutencao => Rotas.manutencao,
  DecisaoAcesso.atualizacao => Rotas.atualizacao,
  DecisaoAcesso.semSessao => Rotas.login,
  DecisaoAcesso.pendente => Rotas.aguardando,
  DecisaoAcesso.bloqueado => Rotas.bloqueado,
  DecisaoAcesso.vencido => Rotas.vencido,
  DecisaoAcesso.limiteTelas => Rotas.limiteTelas,
  DecisaoAcesso.offlineExpirado => Rotas.offline,
  DecisaoAcesso.liberado => null,
};

final routerProvider = Provider<GoRouter>((ref) {
  // O roteador reavalia o redirecionamento sempre que algo do acesso/lista muda.
  final aviso = ValueNotifier<int>(0);
  void cutucar(Object? _, Object? _) => aviso.value++;
  ref.listen(acessoProvider, cutucar);
  ref.listen(nomeAparelhoDefinidoProvider, cutucar);
  ref.listen(listasProvider, cutucar);
  ref.listen(catalogoProntoProvider, cutucar);
  ref.listen(atualizacaoProvider.select((a) => a.tipo), cutucar);
  ref.onDispose(aviso.dispose);

  String? redirecionar(BuildContext context, GoRouterState state) {
    final local = state.uri.path;
    // Versão publicada no painel abaixo da mínima: bloqueia tudo até atualizar.
    if (ref.read(atualizacaoProvider).tipo == TipoAtualizacao.obrigatoria) {
      return local == Rotas.atualizacao ? null : Rotas.atualizacao;
    }
    final acesso = ref.read(acessoProvider);
    final destino = rotaDaDecisao(acesso.decisao);

    if (destino != null) {
      if (acesso.decisao == DecisaoAcesso.semSessao && (local == Rotas.login || local == Rotas.cadastro || local == Rotas.esqueciSenha)) {
        return null;
      }
      return local == destino ? null : destino;
    }

    // Liberado ----------------------------------------------------------
    if (!acesso.modoDesenvolvedor && !ref.read(nomeAparelhoDefinidoProvider)) {
      return local == Rotas.nomeAparelho ? null : Rotas.nomeAparelho;
    }
    final listas = ref.read(listasProvider);
    if (!listas.carregado) return local == Rotas.splash ? null : Rotas.splash;
    if (listas.ativa == null) {
      // A conta pode ter uma lista: espera a resposta antes de pedir uma.
      if (!listas.contaLida) return local == Rotas.splash ? null : Rotas.splash;
      return local == Rotas.conectarLista ? null : Rotas.conectarLista;
    }
    final pronto = ref.read(catalogoProntoProvider);
    if (pronto.hasValue && pronto.value == false && local != Rotas.conectarLista) {
      return local == Rotas.preparandoLista ? null : Rotas.preparandoLista;
    }
    if (pronto.value == true && local == Rotas.preparandoLista) return Rotas.inicio;
    if (Rotas.telasDeAcesso.contains(local)) {
      return pronto.value == true ? Rotas.inicio : (pronto.hasValue ? Rotas.preparandoLista : null);
    }
    return null;
  }

  return GoRouter(
    initialLocation: Rotas.splash,
    refreshListenable: aviso,
    redirect: redirecionar,
    routes: [
      GoRoute(path: Rotas.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Rotas.login, pageBuilder: (_, s) => paginaSemTransicao(const LoginScreen(), s)),
      GoRoute(path: Rotas.cadastro, pageBuilder: (_, s) => paginaSemTransicao(const CadastroScreen(), s)),
      GoRoute(
        path: Rotas.esqueciSenha,
        pageBuilder: (_, s) => paginaSemTransicao(EsqueciSenhaScreen(usuario: s.extra is String ? s.extra! as String : ''), s),
      ),
      GoRoute(path: Rotas.aguardando, pageBuilder: (_, s) => paginaSemTransicao(const AguardandoScreen(), s)),
      GoRoute(path: Rotas.bloqueado, pageBuilder: (_, s) => paginaSemTransicao(const BloqueadoScreen(), s)),
      GoRoute(path: Rotas.vencido, pageBuilder: (_, s) => paginaSemTransicao(const VencidoScreen(), s)),
      GoRoute(path: Rotas.manutencao, pageBuilder: (_, s) => paginaSemTransicao(const ManutencaoScreen(), s)),
      GoRoute(path: Rotas.atualizacao, pageBuilder: (_, s) => paginaSemTransicao(const AtualizacaoScreen(), s)),
      GoRoute(path: Rotas.limiteTelas, pageBuilder: (_, s) => paginaSemTransicao(const LimiteTelasScreen(), s)),
      GoRoute(path: Rotas.offline, pageBuilder: (_, s) => paginaSemTransicao(const OfflineScreen(), s)),
      GoRoute(path: Rotas.naoConfigurado, pageBuilder: (_, s) => paginaSemTransicao(const NaoConfiguradoScreen(), s)),
      GoRoute(path: Rotas.nomeAparelho, pageBuilder: (_, s) => paginaSemTransicao(const NomeAparelhoScreen(), s)),
      GoRoute(
        path: Rotas.conectarLista,
        pageBuilder: (_, s) => paginaSemTransicao(AdicionarListaScreen(editar: s.extra is ListaConfig ? s.extra! as ListaConfig : null), s),
      ),
      GoRoute(path: Rotas.preparandoLista, pageBuilder: (_, s) => paginaSemTransicao(const PreparandoListaScreen(), s)),
      GoRoute(
        path: '${Rotas.ajustes}/:secao',
        pageBuilder: (_, s) {
          final secao = SecaoConfig.values.where((e) => e.name == s.pathParameters['secao']).firstOrNull;
          return paginaSemTransicao(
            secao == null ? const TelaNaoEncontrada(titulo: 'Seção não encontrada') : SecaoConfigScreen(secao: secao),
            s,
          );
        },
      ),
      GoRoute(
        path: Rotas.player,
        pageBuilder: (_, s) {
          final extra = s.extra;
          final pedido = extra is PedidoReproducao ? extra : ref.read(ultimoPedidoProvider);
          return paginaSemTransicao(
            pedido != null ? PlayerScreen(pedido: pedido) : const _PlayerSemPedido(),
            s,
          );
        },
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(local: state.uri.path, child: child),
        routes: [
          GoRoute(path: Rotas.inicio, pageBuilder: (_, _) => const NoTransitionPage(child: InicioScreen())),
          GoRoute(path: Rotas.aoVivo, pageBuilder: (_, _) => const NoTransitionPage(child: AoVivoScreen())),
          GoRoute(
            path: Rotas.filmes,
            pageBuilder: (_, _) => const NoTransitionPage(child: VodScreen(key: ValueKey('filmes'), tipo: TipoConteudo.filme)),
          ),
          GoRoute(
            path: Rotas.series,
            pageBuilder: (_, _) => const NoTransitionPage(child: VodScreen(key: ValueKey('series'), tipo: TipoConteudo.serie)),
          ),
          GoRoute(path: Rotas.guia, pageBuilder: (_, _) => const NoTransitionPage(child: GuiaScreen())),
          GoRoute(
            path: Rotas.busca,
            pageBuilder: (_, s) {
              final escopo = EscopoBusca.de(s.uri.queryParameters['escopo']);
              return NoTransitionPage(child: BuscaScreen(key: ValueKey(escopo), escopo: escopo));
            },
          ),
          GoRoute(path: Rotas.config, pageBuilder: (_, _) => const NoTransitionPage(child: ConfiguracoesScreen())),
          GoRoute(
            path: '${Rotas.filme}/:id',
            pageBuilder: (_, s) => paginaSemTransicao(FilmeDetalheScreen(id: s.pathParameters['id']!), s),
          ),
          GoRoute(
            path: '${Rotas.serie}/:id',
            pageBuilder: (_, s) => paginaSemTransicao(SerieDetalheScreen(id: s.pathParameters['id']!), s),
          ),
          GoRoute(path: Rotas.minhaLista, pageBuilder: (_, _) => const NoTransitionPage(child: MinhaListaScreen())),
        ],
      ),
    ],
    errorBuilder: (_, _) => const TelaNaoEncontrada(titulo: 'Página não encontrada'),
  );
});

/// Troca de tela instantânea, como no protótipo (`go()` só redesenha).
NoTransitionPage<void> paginaSemTransicao(Widget child, GoRouterState state) => NoTransitionPage(key: state.pageKey, child: child);

/// Sem nada para tocar: volta sozinho em vez de mostrar uma tela vazia.
class _PlayerSemPedido extends StatefulWidget {
  const _PlayerSemPedido();

  @override
  State<_PlayerSemPedido> createState() => _PlayerSemPedidoState();
}

class _PlayerSemPedidoState extends State<_PlayerSemPedido> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(Rotas.inicio);
      }
    });
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.black);
}
