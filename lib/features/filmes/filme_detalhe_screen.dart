import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/texto.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../data/local/listas_store.dart';
import '../conteudo/providers.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';
import '../player/logica_vod.dart';

class DadosFilme {
  const DadosFilme(this.filme, this.detalhe, this.progresso, this.favorito);
  final FilmeRow filme;
  final DetalheFilme? detalhe;
  final ProgressoRow? progresso;
  final bool favorito;
}

final dadosFilmeProvider = FutureProvider.autoDispose.family<DadosFilme?, String>((ref, id) async {
  final lista = ref.watch(listaAtivaProvider);
  if (lista == null) return null;
  final repo = ref.read(catalogoRepositoryProvider);
  final f = await repo.filme(lista.id, id);
  if (f == null) return null;
  DetalheFilme? det;
  if (lista.tipo == TipoLista.xtream) {
    try {
      det = await ref.read(sincronizadorProvider).clienteXtream(lista).infoFilme(id);
    } catch (_) {}
  }
  return DadosFilme(
    f,
    det,
    await repo.progresso(lista.id, 'filme:$id'),
    await repo.ehFavorito(lista.id, 'filme', id),
  );
});

/// Abre o trailer (YouTube) no app/navegador.
Future<void> abrirTrailer(BuildContext context, String trailer) async {
  final url = trailer.startsWith('http') ? trailer : 'https://www.youtube.com/watch?v=$trailer';
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) mostrarMensagem(context, 'Não foi possível abrir o trailer.', erro: true);
}

class FilmeDetalheScreen extends ConsumerWidget {
  const FilmeDetalheScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(dadosFilmeProvider(id));
    return Scaffold(
      body: dados.when(
        loading: () => const Carregando(),
        error: (_, _) => EstadoMensagem.erro('Não foi possível abrir o filme.',
            onTentarNovamente: () => ref.invalidate(dadosFilmeProvider(id))),
        data: (d) => d == null
            ? const EstadoMensagem(icone: Icons.movie_outlined, titulo: 'Filme não encontrado')
            : _Conteudo(dados: d),
      ),
    );
  }
}

class _Conteudo extends ConsumerWidget {
  const _Conteudo({required this.dados});
  final DadosFilme dados;

  Future<void> _assistir(BuildContext context, WidgetRef ref) async {
    if (!await liberarConteudo(context, ref, tipo: TipoConteudo.filme, categoriaId: dados.filme.categoriaId)) return;
    if (!context.mounted) return;
    await abrirFilme(context, ref, dados.filme, extensao: dados.detalhe?.extensao);
    ref.invalidate(dadosFilmeProvider(dados.filme.extId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isTvProvider);
    final f = dados.filme;
    final d = dados.detalhe;
    final p = dados.progresso;
    final continuar = p != null &&
        !p.concluido &&
        RegrasProgresso.perguntarRetomar(
          Duration(milliseconds: p.posicaoMs),
          Duration(milliseconds: p.duracaoMs),
          InicioCreditos.calcular(duracao: Duration(milliseconds: p.duracaoMs), serie: false),
        );
    final ano = d?.ano ?? f.ano;
    final nota = d?.nota ?? f.nota;

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FaixaGradiente(),
        const SizedBox(height: 12),
        Text(f.nome, style: AppText.unbounded(isTv ? 32 : 24, peso: 700, cor: Colors.white)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (ano != null) Text('$ano', style: AppText.sora(14, cor: AppColors.mu)),
            if (nota != null && nota > 0)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.star_rounded, size: 16, color: AppColors.ambar),
                Text(' ${nota.toStringAsFixed(1)}', style: AppText.sora(14, cor: AppColors.mu)),
              ]),
            if (d?.duracao != null) Text(formatarDuracaoCurta(d!.duracao!), style: AppText.sora(14, cor: AppColors.mu)),
            if (d?.genero != null) Text(d!.genero!, style: AppText.sora(14, cor: AppColors.mu)),
          ],
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              autofocus: true,
              onPressed: () => _assistir(context, ref),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(continuar ? 'Continuar de ${formatarDuracao(Duration(milliseconds: p.posicaoMs))}' : 'Assistir'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final lista = ref.read(listaAtivaProvider);
                if (lista == null) return;
                await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, 'filme', f.extId);
                ref.invalidate(dadosFilmeProvider(f.extId));
              },
              icon: Icon(dados.favorito ? Icons.favorite_rounded : Icons.add_rounded),
              label: Text(dados.favorito ? 'Na minha lista' : 'Minha lista'),
            ),
            if (d?.trailer != null)
              OutlinedButton.icon(
                onPressed: () => abrirTrailer(context, d!.trailer!),
                icon: const Icon(Icons.smart_display_outlined),
                label: const Text('Trailer'),
              ),
          ],
        ),
        if (continuar) ...[
          const SizedBox(height: 14),
          SizedBox(
            width: 320,
            child: LinearProgressIndicator(
              value: p.duracaoMs == 0 ? 0 : p.posicaoMs / p.duracaoMs,
              minHeight: 4,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
        if (d?.sinopse != null) ...[
          const SizedBox(height: 22),
          Text(d!.sinopse!, style: AppText.sora(15, cor: AppColors.tx, altura: 1.55)),
        ],
        if (d?.elenco != null) ...[
          const SizedBox(height: 14),
          Text('Elenco: ${d!.elenco}', style: AppText.sora(13, cor: AppColors.mu, altura: 1.5)),
        ],
        if (d?.diretor != null) ...[
          const SizedBox(height: 6),
          Text('Direção: ${d!.diretor}', style: AppText.sora(13, cor: AppColors.mu)),
        ],
      ],
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(opacity: 0.35, child: ImagemRede(url: d?.capaFundo ?? f.capa, nome: f.nome, larguraCache: 800)),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [AppColors.bg, Color(0xE605040A), Color(0x9905040A)],
            ),
          ),
        ),
        SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isTv ? 48 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isTv)
                  IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
                Flex(
                  direction: isTv ? Axis.horizontal : Axis.vertical,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: isTv ? 230 : 150,
                        child: AspectRatio(aspectRatio: 2 / 3, child: ImagemRede(url: f.capa, nome: f.nome, larguraCache: 460)),
                      ),
                    ),
                    SizedBox(width: isTv ? 40 : 0, height: isTv ? 0 : 20),
                    if (isTv) Expanded(child: info) else info,
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
