import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/sincronizador.dart';
import '../../data/local/listas_store.dart';
import '../../router/rotas.dart';
import 'listas_controller.dart';

/// "Preparando sua lista…" com o progresso real de cada etapa.
class PreparandoListaScreen extends ConsumerStatefulWidget {
  const PreparandoListaScreen({super.key});

  @override
  ConsumerState<PreparandoListaScreen> createState() => _PreparandoListaScreenState();
}

class _PreparandoListaScreenState extends ConsumerState<PreparandoListaScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _iniciar());
  }

  void _iniciar({bool forcar = false}) {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) {
      context.go(Rotas.conectarLista);
      return;
    }
    ref.read(syncProvider.notifier).limparErro();
    ref.read(syncProvider.notifier).sincronizar(lista, forcar: forcar);
  }

  List<(EtapaSync, String)> _etapas(ListaConfig? l) => [
    if (l?.tipo == TipoLista.m3u) (EtapaSync.baixando, 'Baixando a lista'),
    if (l?.tipo == TipoLista.xtream) (EtapaSync.conectando, 'Conectando ao servidor'),
    if (l?.tipo != TipoLista.xtream) (EtapaSync.lendo, 'Lendo canais, filmes e séries'),
    if (l?.tipo == TipoLista.xtream) ...[
      (EtapaSync.canais, 'Lendo canais'),
      (EtapaSync.filmes, 'Lendo filmes'),
      (EtapaSync.series, 'Lendo séries'),
    ],
    (EtapaSync.salvando, 'Organizando o catálogo'),
    (EtapaSync.guia, 'Carregando o guia de programação'),
  ];

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(syncProvider);
    final lista = ref.watch(listaAtivaProvider);
    final etapaAtual = sync.progresso?.etapa;
    final destaque = Theme.of(context).colorScheme.primary;
    final etapas = _etapas(lista);
    final idxAtual = etapaAtual == EtapaSync.concluido
        ? etapas.length
        : etapas.indexWhere((e) => e.$1 == etapaAtual);

    ref.listen(syncProvider, (antes, depois) {
      if (antes?.rodando == true && !depois.rodando && depois.erro == null) {
        context.go(Rotas.inicio);
      }
    });

    return Scaffold(
      body: FundoMarca(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const LogoVnexus(altura: 80),
                    const SizedBox(height: 22),
                    Text(
                      sync.erro == null ? 'Preparando sua lista…' : 'Não foi possível carregar a lista',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    if (lista != null) ...[
                      const SizedBox(height: 6),
                      Text(lista.nome, textAlign: TextAlign.center, style: AppText.sora(14, cor: AppColors.mu)),
                    ],
                    const SizedBox(height: 26),
                    if (sync.erro != null) ...[
                      Text(
                        sync.erro!,
                        textAlign: TextAlign.center,
                        style: AppText.sora(15, cor: AppColors.erro, altura: 1.5),
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        autofocus: true,
                        onPressed: () => _iniciar(forcar: true),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Tentar novamente'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: () => context.go(Rotas.conectarLista),
                        child: const Text('Usar outra lista'),
                      ),
                    ] else ...[
                      for (var i = 0; i < etapas.length; i++)
                        _LinhaEtapa(
                          texto: etapas[i].$2,
                          estado: i < idxAtual
                              ? 1
                              : i == idxAtual
                              ? 0
                              : -1,
                          fracao: i == idxAtual ? sync.progresso?.fracao : null,
                          cor: destaque,
                        ),
                      if (sync.progresso?.resumo != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          sync.progresso!.resumo!,
                          textAlign: TextAlign.center,
                          style: AppText.sora(13, cor: AppColors.mu),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinhaEtapa extends StatelessWidget {
  const _LinhaEtapa({required this.texto, required this.estado, this.fracao, required this.cor});
  final String texto;

  /// 1 = feito, 0 = em andamento, -1 = aguardando.
  final int estado;
  final double? fracao;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: switch (estado) {
              1 => Icon(Icons.check_circle_rounded, color: cor),
              0 => CircularProgressIndicator(strokeWidth: 2.5, value: fracao),
              _ => const Icon(Icons.radio_button_unchecked, color: AppColors.line),
            },
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              texto,
              style: AppText.sora(15, peso: estado == 0 ? 700 : 500, cor: estado == -1 ? AppColors.mu : AppColors.tx),
            ),
          ),
          if (estado == 0 && fracao != null)
            Text('${(fracao! * 100).round()}%', style: AppText.sora(13, cor: AppColors.mu)),
        ],
      ),
    );
  }
}
