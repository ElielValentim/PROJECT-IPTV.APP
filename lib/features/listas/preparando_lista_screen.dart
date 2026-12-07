import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';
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
                      // `.pbar` de 6 px com `--brand` (`transition:width .4s`).
                      const SizedBox(height: 10),
                      _BarraGeral(valor: etapas.isEmpty ? 0 : (idxAtual.clamp(0, etapas.length) + (sync.progresso?.fracao ?? 0).clamp(0.0, 1.0)) / etapas.length),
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

/// `.step` do protótipo: acende (opacidade .35 → 1, `transition:.3s`) quando começa.
class _LinhaEtapa extends StatelessWidget {
  const _LinhaEtapa({required this.texto, required this.estado, this.fracao, required this.cor});
  final String texto;

  /// 1 = feito, 0 = em andamento, -1 = aguardando.
  final int estado;
  final double? fracao;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: estado == -1 ? .35 : 1,
      duration: VnAnim.passo,
      curve: Curves.ease,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: const Color(0x0AFFFFFF), borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Expanded(child: Text(texto, style: VnTipo.sora(13.5))),
            const SizedBox(width: 12),
            switch (estado) {
              1 => const Icon(Icons.check_rounded, size: 16, color: Color(0xFF34D399)), // `.step.ok b{color:#34d399}`
              0 when fracao != null => Text('${(fracao! * 100).round()}%', style: VnTipo.unbounded(13, peso: 600)),
              0 => const VnGiro(tamanho: 16, espessura: 2),
              _ => const SizedBox(width: 16),
            },
          ],
        ),
      ),
    );
  }
}

class _BarraGeral extends StatelessWidget {
  const _BarraGeral({required this.valor});
  final double valor;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: Container(
      height: 6,
      color: VnCor.trilha,
      alignment: Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: valor.clamp(0.0, 1.0)),
        duration: VnAnim.barraPreparando,
        curve: Curves.ease,
        builder: (_, x, _) => FractionallySizedBox(
          widthFactor: x,
          heightFactor: 1,
          child: const DecoratedBox(decoration: BoxDecoration(gradient: VnCor.brand)),
        ),
      ),
    ),
  );
}
