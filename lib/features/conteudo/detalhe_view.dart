import 'package:flutter/material.dart';

import '../../core/widgets/vn/vn.dart';

class EpisodioDetalhe {
  const EpisodioDetalhe({
    required this.numero,
    required this.titulo,
    this.sinopse,
    this.duracao,
    this.capa,
    this.progresso = 0,
    this.concluido = false,
  });

  final int numero;
  final String titulo;
  final String? sinopse;
  final Duration? duracao;
  final String? capa;
  final double progresso;
  final bool concluido;
}

class SimilarDetalhe {
  const SimilarDetalhe({required this.id, required this.titulo, this.capa, this.favorito = false});
  final String id;
  final String titulo;
  final String? capa;
  final bool favorito;
}

/// `V.details` — detalhe de filme ou série no padrão do protótipo.
class DetalheView extends StatelessWidget {
  const DetalheView({
    super.key,
    required this.serie,
    required this.titulo,
    required this.textoPrincipal,
    required this.onPrincipal,
    this.capa,
    this.ano,
    this.genero,
    this.infoExtra,
    this.qualidade,
    this.nota,
    this.sinopse,
    this.favorito = false,
    this.onFavoritar,
    this.onTrailer,
    this.temporadas = const [],
    this.temporada,
    this.onTemporada,
    this.episodios = const [],
    this.onEpisodio,
    this.elenco = const [],
    this.diretor,
    this.similares = const [],
    this.onSimilar,
    this.onFavoritarSimilar,
    this.progressoPrincipal,
    this.tv = false,
    this.onVoltar,
  });

  final bool serie;
  final String titulo;
  final String? capa;
  final int? ano;
  final String? genero;

  /// "2h 01" ou "3 temporadas".
  final String? infoExtra;
  final String? qualidade;
  final double? nota;
  final String? sinopse;
  final String textoPrincipal;
  final VoidCallback onPrincipal;
  final double? progressoPrincipal;
  final bool favorito;
  final VoidCallback? onFavoritar;
  final VoidCallback? onTrailer;
  final List<int> temporadas;
  final int? temporada;
  final ValueChanged<int>? onTemporada;
  final List<EpisodioDetalhe> episodios;
  final ValueChanged<int>? onEpisodio;
  final List<String> elenco;
  final String? diretor;
  final List<SimilarDetalhe> similares;
  final ValueChanged<SimilarDetalhe>? onSimilar;
  final ValueChanged<SimilarDetalhe>? onFavoritarSimilar;
  final bool tv;
  final VoidCallback? onVoltar;

  Widget _secao(String t) => Padding(
    padding: const EdgeInsets.only(top: 30, bottom: 12),
    child: Text(t, style: VnTipo.sora(16, peso: 600)),
  );

  @override
  Widget build(BuildContext context) {
    final lateral = tv ? VnEsp.lateralTv : VnEsp.lateralCel;
    final alturaFundo = tv ? 560.0 : 420.0;
    final epArte = tv ? VnTam.epArteTv : VnTam.epArteCel;
    return Stack(
      children: [
        // .det .bd — capa de fundo com degradês
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: alturaFundo,
          child: Stack(
            fit: StackFit.expand,
            children: [
              VnImagem(url: capa, nome: titulo, tituloNoFallback: false, larguraCache: 1100),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: tv
                        ? const [VnCor.app, Color(0x6608070F), Color(0x0008070F)]
                        : const [Color(0x9908070F), Color(0x4008070F), Color(0x0008070F)],
                    stops: tv ? const [.25, .65, 1] : const [0, .5, 1],
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [VnCor.app, Color(0x0008070F)],
                    stops: [.05, .5],
                  ),
                ),
              ),
            ],
          ),
        ),
        ListView(
          padding: EdgeInsets.fromLTRB(lateral, tv ? 40 : 14, lateral, 40),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: VnBotao(texto: 'Voltar', icone: Icons.chevron_left_rounded, autofocus: false, onTap: onVoltar ?? () {}),
            ),
            SizedBox(height: tv ? 40 : 150),
            // etiquetas
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                VnTag(serie ? 'SÉRIE' : 'FILME'),
                if (ano != null) Text('$ano', style: VnTipo.meta()),
                if (genero != null) VnTag(genero!),
                if (infoExtra != null) Text(infoExtra!, style: VnTipo.meta()),
                if (qualidade != null) VnTag(qualidade!, qualidade: true),
                if (tv && nota != null && nota! > 0) VnNota(nota!, sufixo: '/10'),
              ],
            ),
            if (!tv && nota != null && nota! > 0) ...[
              const SizedBox(height: 6),
              Align(alignment: Alignment.centerLeft, child: VnNota(nota!, sufixo: '/10')),
            ],
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Text(titulo.toUpperCase(), style: tv ? VnTipo.detalheTv() : VnTipo.detalheCel()),
            ),
            if (sinopse != null && sinopse!.isNotEmpty) ...[
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Text(sinopse!, maxLines: tv ? 4 : 6, overflow: TextOverflow.ellipsis,
                    style: VnTipo.sora(14, cor: VnCor.sinopse, altura: 1.65)),
              ),
            ],
            const SizedBox(height: 22),
            FocusTraversalGroup(
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  VnBotao(texto: textoPrincipal, icone: Icons.play_arrow_rounded, primario: true, autofocus: true, onTap: onPrincipal),
                  if (onTrailer != null) VnBotao(texto: 'Trailer', icone: Icons.theaters_outlined, onTap: onTrailer!),
                  if (onFavoritar != null)
                    VnBotao(
                      texto: favorito ? 'Na minha lista' : 'Minha lista',
                      icone: favorito ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      onTap: onFavoritar!,
                    ),
                ],
              ),
            ),
            if (progressoPrincipal != null && progressoPrincipal! > 0) ...[
              const SizedBox(height: 14),
              SizedBox(width: 320, child: VnPbar(valor: progressoPrincipal!)),
            ],
            if (serie) ...[
              _secao('Episódios'),
              if (temporadas.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: temporadas.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => Center(
                        child: VnChip(
                          texto: 'Temporada ${temporadas[i]}',
                          ativo: temporadas[i] == temporada,
                          onTap: () => onTemporada?.call(temporadas[i]),
                        ),
                      ),
                    ),
                  ),
                ),
              if (episodios.isEmpty)
                Text('Nenhum episódio disponível.', style: VnTipo.sora(13, cor: VnCor.mu))
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: FocusTraversalGroup(
                    child: Column(
                      children: [
                        for (var i = 0; i < episodios.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: VnFoco(
                              raio: VnRaio.ep,
                              onTap: () => onEpisodio?.call(i),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(color: VnCor.ep, borderRadius: BorderRadius.circular(VnRaio.ep)),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(VnRaio.epArte),
                                      child: SizedBox(
                                        width: epArte.width,
                                        height: epArte.height,
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            VnImagem(url: episodios[i].capa ?? capa, nome: '$titulo ${episodios[i].numero}', tituloNoFallback: false),
                                            const ColoredBox(color: Color(0x40000000)),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('${episodios[i].numero}. ${episodios[i].titulo}',
                                              maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.sora(14, peso: 700)),
                                          if (episodios[i].sinopse != null && episodios[i].sinopse!.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(episodios[i].sinopse!,
                                                maxLines: tv ? 1 : 3,
                                                overflow: TextOverflow.ellipsis,
                                                style: VnTipo.sora(12, cor: VnCor.mu, altura: 1.5)),
                                          ],
                                          if (episodios[i].progresso > 0 || episodios[i].concluido) ...[
                                            const SizedBox(height: 8),
                                            SizedBox(
                                              width: 120,
                                              child: VnPbar(valor: episodios[i].concluido ? 1 : episodios[i].progresso),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (episodios[i].duracao != null) ...[
                                      const SizedBox(width: 12),
                                      Text('${episodios[i].duracao!.inMinutes} min', style: VnTipo.sora(12, cor: VnCor.mu)),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
            if (elenco.isNotEmpty) ...[
              _secao('Elenco'),
              SizedBox(
                height: 96,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: elenco.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 18),
                  itemBuilder: (_, i) => SizedBox(
                    width: 78,
                    child: Column(
                      children: [
                        _CirculoElenco(nome: elenco[i]),
                        const SizedBox(height: 6),
                        Text(elenco[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: VnTipo.sora(11.5, cor: const Color(0xFFC9C3DE))),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (diretor != null) ...[
              const SizedBox(height: 8),
              Text('Direção: $diretor', style: VnTipo.sora(12.5, cor: VnCor.mu)),
            ],
            if (similares.isNotEmpty) ...[
              _secao('Mais como este'),
              SizedBox(
                height: vnAlturaPoster(tv: tv) + 20,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.only(top: 6, bottom: 14),
                  itemCount: similares.length,
                  separatorBuilder: (_, _) => SizedBox(width: tv ? VnEsp.gapFileiraTv : VnEsp.gapFileiraCel),
                  itemBuilder: (_, i) => VnPosterCard(
                    titulo: similares[i].titulo,
                    capa: similares[i].capa,
                    rotulo: serie ? 'Série' : 'Filme',
                    tv: tv,
                    largura: tv ? VnTam.posterTv.width : VnTam.posterCel.width,
                    favorito: similares[i].favorito,
                    onFavoritar: onFavoritarSimilar == null ? null : () => onFavoritarSimilar!(similares[i]),
                    onTap: () => onSimilar?.call(similares[i]),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// `.cast i` — círculo com as iniciais em gradiente.
class _CirculoElenco extends StatelessWidget {
  const _CirculoElenco({required this.nome});
  final String nome;

  @override
  Widget build(BuildContext context) {
    final h = vnMatiz(nome).toDouble();
    final partes = nome.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final ini = partes.isEmpty ? '?' : (partes.first[0] + (partes.length > 1 ? partes.last[0] : '')).toUpperCase();
    return Container(
      width: 64,
      height: 64,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [HSLColor.fromAHSL(1, h, .6, .55).toColor(), HSLColor.fromAHSL(1, (h + 60) % 360, .6, .25).toColor()],
        ),
      ),
      child: Text(ini, style: VnTipo.sora(18, peso: 700)),
    );
  }
}
