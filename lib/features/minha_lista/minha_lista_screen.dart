import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../router/rotas.dart';
import '../conteudo/providers.dart';
import '../conteudo/vn_dados.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';

class DadosMinhaLista {
  const DadosMinhaLista({
    this.canais = const [],
    this.agora = const {},
    this.filmes = const [],
    this.series = const [],
    this.continuar = const [],
  });

  final List<CanalRow> canais;
  final Map<String, ProgramaEpg> agora;
  final List<FilmeRow> filmes;
  final List<SerieRow> series;
  final List<ProgressoRow> continuar;
}

final dadosMinhaListaProvider = FutureProvider.autoDispose<DadosMinhaLista>((ref) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(versaoCatalogoProvider);
  if (lista == null) return const DadosMinhaLista();
  final repo = ref.read(catalogoRepositoryProvider);
  final id = lista.id;
  final canais = await repo.canaisPorIds(id, await repo.favoritos(id, 'canal'));
  final agoraUtc = DateTime.now().toUtc();
  final m = await repo.programas(id, [for (final c in canais) ?c.epgChave],
      de: agoraUtc, ate: agoraUtc.add(const Duration(minutes: 1)));
  final agora = <String, ProgramaEpg>{
    for (final e in m.entries)
      for (final p in e.value)
        if (p.emExibicao(agoraUtc)) e.key: p,
  };
  return DadosMinhaLista(
    canais: canais,
    agora: agora,
    filmes: await repo.filmesPorIds(id, await repo.favoritos(id, 'filme')),
    series: await repo.seriesPorIds(id, await repo.favoritos(id, 'serie')),
    continuar: await repo.continuarAssistindo(id),
  );
});

/// `V.favorites` — Minha lista: Canais, Filmes, Séries e Continuar.
class MinhaListaScreen extends ConsumerStatefulWidget {
  const MinhaListaScreen({super.key});

  @override
  ConsumerState<MinhaListaScreen> createState() => _MinhaListaScreenState();
}

class _MinhaListaScreenState extends ConsumerState<MinhaListaScreen> {
  int _aba = 0;

  Future<void> _desfavoritar(String tipo, String id) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, tipo, id);
    ref.invalidate(dadosMinhaListaProvider);
  }

  @override
  Widget build(BuildContext context) {
    final tv = ref.watch(isTvProvider);
    final dados = ref.watch(dadosMinhaListaProvider).value ?? const DadosMinhaLista();
    return MinhaListaView(
      dados: dados,
      tv: tv,
      aba: _aba,
      onAba: (i) => setState(() => _aba = i),
      onBuscar: () => context.go(Rotas.busca),
      onPerfil: () => context.go(Rotas.config),
      onCanal: (c) => abrirCanal(context, ref, c, fila: dados.canais),
      onFilme: (f) => vnAbrirFilme(context, f.extId),
      onSerie: (s) => vnAbrirSerie(context, s.extId),
      onDesfavoritar: _desfavoritar,
      onContinuar: (p) => vnContinuar(context, ref, p),
    );
  }
}

/// Parte visual (sem provedores), usada também nos testes de imagem.
class MinhaListaView extends StatelessWidget {
  const MinhaListaView({
    super.key,
    required this.dados,
    required this.aba,
    required this.onAba,
    this.tv = false,
    this.onBuscar,
    this.onPerfil,
    this.onCanal,
    this.onFilme,
    this.onSerie,
    this.onDesfavoritar,
    this.onContinuar,
    this.agoraRef,
  });

  /// Hora de referência do EPG (fixa nos testes de imagem).
  final DateTime? agoraRef;
  final DadosMinhaLista dados;
  final bool tv;
  final int aba;
  final ValueChanged<int> onAba;
  final VoidCallback? onBuscar;
  final VoidCallback? onPerfil;
  final ValueChanged<CanalRow>? onCanal;
  final ValueChanged<FilmeRow>? onFilme;
  final ValueChanged<SerieRow>? onSerie;
  final void Function(String tipo, String id)? onDesfavoritar;
  final ValueChanged<ProgressoRow>? onContinuar;

  static const abas = ['Canais', 'Filmes', 'Séries', 'Continuar'];

  Widget _vazio(String t) => Padding(
    padding: const EdgeInsets.all(40),
    child: Text(t, textAlign: TextAlign.center, style: VnTipo.sora(14, cor: VnCor.mu)),
  );

  @override
  Widget build(BuildContext context) {
    final lateral = tv ? VnEsp.lateralTv : VnEsp.lateralCel;
    Widget corpo;
    switch (aba) {
      case 0:
        corpo = dados.canais.isEmpty
            ? _vazio('Nenhum canal favorito ainda.')
            : Wrap(
                spacing: tv ? VnEsp.gapFileiraTv : VnEsp.gapFileiraCel,
                runSpacing: tv ? VnEsp.gapFileiraTv : VnEsp.gapFileiraCel,
                children: [
                  for (final c in dados.canais)
                    vnCartaoAoVivo(c, c.epgChave == null ? null : dados.agora[c.epgChave], tv: tv, agoraRef: agoraRef, onTap: () => onCanal?.call(c)),
                ],
              );
      case 1:
      case 2:
        final filmes = aba == 1;
        final n = filmes ? dados.filmes.length : dados.series.length;
        corpo = n == 0
            ? _vazio('Nada por aqui. Toque no ♥ de uma capa.')
            : _Grade(
                tv: tv,
                itens: [
                  if (filmes)
                    for (final f in dados.filmes)
                      VnPosterCard(
                        titulo: f.nome,
                        capa: f.capa,
                        rotulo: 'Filme',
                        tv: tv,
                        favorito: true,
                        onTap: () => onFilme?.call(f),
                        onFavoritar: () => onDesfavoritar?.call('filme', f.extId),
                      )
                  else
                    for (final s in dados.series)
                      VnPosterCard(
                        titulo: s.nome,
                        capa: s.capa,
                        rotulo: 'Série',
                        tv: tv,
                        favorito: true,
                        onTap: () => onSerie?.call(s),
                        onFavoritar: () => onDesfavoritar?.call('serie', s.extId),
                      ),
                ],
              );
      default:
        corpo = dados.continuar.isEmpty
            ? _vazio('Você ainda não começou nada.')
            : Wrap(
                spacing: tv ? VnEsp.gapFileiraTv : VnEsp.gapFileiraCel,
                runSpacing: tv ? VnEsp.gapFileiraTv : VnEsp.gapFileiraCel,
                children: [
                  for (final p in dados.continuar) vnCartaoContinuar(p, tv: tv, onTap: () => onContinuar?.call(p)),
                ],
              );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        VnHeader(titulo: 'Minha lista', tv: tv, onBuscar: tv ? null : onBuscar, onPerfil: onPerfil),
        VnChipBar(
          lateral: lateral,
          children: [
            for (var i = 0; i < abas.length; i++)
              VnChip(texto: abas[i], ativo: i == aba, autofocus: tv && i == aba, onTap: () => onAba(i)),
          ],
        ),
        const SizedBox(height: 10),
        Padding(padding: EdgeInsets.symmetric(horizontal: aba == 1 || aba == 2 ? 0 : lateral), child: corpo),
      ],
    );
  }
}

/// `.grid` — 3 colunas no celular; largura fixa de 150 px na TV.
class _Grade extends StatelessWidget {
  const _Grade({required this.itens, required this.tv});
  final List<Widget> itens;
  final bool tv;

  @override
  Widget build(BuildContext context) => VnGradePosteres(itens: itens, tv: tv);
}

/// Grade de pôsteres reutilizável (Filmes, Séries, Minha lista, Busca).
class VnGradePosteres extends StatelessWidget {
  const VnGradePosteres({super.key, required this.itens, this.tv = false});
  final List<Widget> itens;
  final bool tv;

  @override
  Widget build(BuildContext context) {
    if (tv) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(VnEsp.lateralTv, 12, VnEsp.lateralTv, 40),
        child: Wrap(spacing: 18, runSpacing: 22, children: itens),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(VnEsp.lateralCel, 10, VnEsp.lateralCel, 30),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = (c.maxWidth - 20) / 3;
          return Wrap(
            spacing: 10,
            runSpacing: 16,
            children: [for (final i in itens) SizedBox(width: w, child: i)],
          );
        },
      ),
    );
  }
}
