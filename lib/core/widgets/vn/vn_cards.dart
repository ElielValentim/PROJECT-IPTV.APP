import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../theme/vn_tokens.dart';
import 'vn_base.dart';

/// `.pcard` — pôster 2:3 com coração e o nome embaixo (nunca por cima da capa real).
class VnPosterCard extends StatelessWidget {
  const VnPosterCard({
    super.key,
    required this.titulo,
    required this.capa,
    required this.onTap,
    this.rotulo,
    this.largura,
    this.favorito = false,
    this.onFavoritar,
    this.autofocus = false,
    this.tv = false,
  });

  final String titulo;
  final String? capa;
  final String? rotulo;
  final VoidCallback onTap;

  /// Largura fixa (fileiras). `null` = largura do pai (grades).
  final double? largura;
  final bool favorito;
  final VoidCallback? onFavoritar;
  final bool autofocus;
  final bool tv;

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    final arte = AspectRatio(
      aspectRatio: 2 / 3,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(VnRaio.poster),
        child: Stack(
          fit: StackFit.expand,
          children: [
            VnImagem(url: capa, nome: titulo, rotulo: rotulo, larguraCache: tv ? 300 : 240),
            // `pcard`: o `.fav` aparece sempre (contorno branco ou cheio na cor de destaque).
            Positioned(
                top: 8,
                right: 8,
                child: GestureDetector(
                  onTap: onFavoritar,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(color: VnCor.fav, shape: BoxShape.circle),
                    child: Icon(
                      favorito ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      size: 15,
                      color: favorito ? acc : Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    // Sem [largura], ocupa a largura disponível (grade). Nas fileiras, passe
    // `VnTam.posterCel.width` / `VnTam.posterTv.width`.
    // O foco (anel, brilho e `scale(1.07)`) fica no `.pcard` inteiro: capa e título.
    return SizedBox(
      width: largura,
      child: VnFoco(
        raio: VnRaio.poster,
        escala: tv ? VnAnim.escalaFocoPoster : 1,
        autofocus: autofocus,
        onTap: onTap,
        onLongPress: onFavoritar,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            arte,
            const SizedBox(height: 8),
            Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.capa()),
          ],
        ),
      ),
    );
  }
}

/// Altura total de um pôster na fileira (arte + legenda).
double vnAlturaPoster({bool tv = false}) => (tv ? VnTam.posterTv.height : VnTam.posterCel.height) + 8 + 18;

/// `.lcard` de "Continuar assistindo": 16:9 com play, rótulo (T1:E4 / 1h 54) e progresso.
class VnContinueCard extends StatelessWidget {
  const VnContinueCard({
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.capa,
    required this.progresso,
    required this.onTap,
    this.rotulo,
    this.tv = false,
    this.autofocus = false,
  });

  final String titulo;
  final String subtitulo;
  final String? capa;
  final double progresso;
  final String? rotulo;
  final VoidCallback onTap;
  final bool tv;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final tam = tv ? VnTam.lcardTv : VnTam.lcardCel;
    return VnFoco(
      raio: VnRaio.lcard,
      escala: tv ? VnAnim.escalaFocoLcard : 1,
      autofocus: autofocus,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(VnRaio.lcard),
        child: Container(
          width: tam.width,
          color: VnCor.lcard,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: tam.height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VnImagem(url: capa, nome: titulo, tituloNoFallback: false, larguraCache: 480),
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 10,
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0x80000000),
                              shape: BoxShape.circle,
                              border: Border.all(color: VnCor.linha),
                            ),
                            child: const Icon(Icons.play_arrow_rounded, size: 20, color: Colors.white),
                          ),
                          const Spacer(),
                          if (rotulo != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0x66000000),
                                borderRadius: BorderRadius.circular(VnRaio.tag),
                                border: Border.all(color: const Color(0x38FFFFFF)),
                              ),
                              child: Text(rotulo!, style: VnTipo.tag()),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.cardTitulo()),
                    const SizedBox(height: 3),
                    Text(subtitulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.cardSub()),
                    const SizedBox(height: 8),
                    VnPbar(valor: progresso),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

double vnAlturaLcard({bool tv = false}) => (tv ? VnTam.lcardTv.height : VnTam.lcardCel.height) + 76;

/// `.chlogo` — logo do canal num bloco colorido (iniciais quando não há imagem).
class VnLogoCanal extends StatelessWidget {
  const VnLogoCanal({
    super.key,
    required this.nome,
    this.logo,
    this.tamanho = VnTam.logoCanal,
    this.raio = VnRaio.logoCanal,
  });
  final String nome;
  final String? logo;
  final double tamanho;
  final double raio;

  String get _sigla {
    final limpo = nome.replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), ' ').trim();
    final partes = limpo.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) return 'TV';
    if (partes.length == 1) return partes.first.substring(0, partes.first.length.clamp(0, 4)).toUpperCase();
    final s = partes.take(3).map((p) => RegExp(r'^\d+$').hasMatch(p) ? p : p[0]).join().toUpperCase();
    // "Nexus News 24" → "N24"; "Arena Esportes 1" → "AE1" (como no protótipo).
    if (s.length > 3 && RegExp(r'^\d+$').hasMatch(partes.last)) return '${partes.first[0]}${partes.last}'.toUpperCase();
    return s.substring(0, s.length.clamp(0, 4));
  }

  @override
  Widget build(BuildContext context) {
    final h1 = vnMatiz(nome).toDouble();
    final h2 = (h1 + 50) % 360;
    final fundo = BoxDecoration(
      borderRadius: BorderRadius.circular(raio),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [HSLColor.fromAHSL(1, h1, .85, .55).toColor(), HSLColor.fromAHSL(1, h2, .80, .35).toColor()],
      ),
    );
    final sigla = Center(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: FittedBox(
          child: Text(
            _sigla,
            style: VnTipo.unbounded(
              12,
              peso: 800,
            ).copyWith(shadows: const [Shadow(color: Color(0x66000000), blurRadius: 6)]),
          ),
        ),
      ),
    );
    final u = logo?.trim() ?? '';
    return Container(
      width: tamanho,
      height: tamanho,
      clipBehavior: Clip.antiAlias,
      decoration: fundo,
      child: u.startsWith('http')
          ? Container(
              color: const Color(0x11FFFFFF),
              child: CachedNetworkImage(
                imageUrl: u,
                fit: BoxFit.contain,
                memCacheWidth: (tamanho * 3).round(),
                placeholder: (_, _) => sigla,
                errorWidget: (_, _, _) => sigla,
              ),
            )
          : sigla,
    );
  }
}

/// `.chrow` — número, logo, nome, programa atual + progresso, favorito e catch-up.
class VnLinhaCanal extends StatelessWidget {
  const VnLinhaCanal({
    super.key,
    required this.nome,
    required this.onTap,
    this.numero,
    this.logo,
    this.programa,
    this.progresso,
    this.favorito = false,
    this.catchup = false,
    this.selecionado = false,
    this.autofocus = false,
    this.onFocado,
    this.onLongPress,
    this.focoNoClique = true,
  });

  final String nome;
  final int? numero;
  final String? logo;

  /// Programa atual (EPG) ou, sem EPG, o nome da categoria.
  final String? programa;

  /// `null` = sem EPG: esconde a barra.
  final double? progresso;
  final bool favorito;
  final bool catchup;
  final bool selecionado;
  final bool autofocus;
  final VoidCallback onTap;
  final VoidCallback? onFocado;
  final VoidCallback? onLongPress;

  /// Ver [VnFoco.focoNoClique].
  final bool focoNoClique;

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    return VnFoco(
      raio: VnRaio.linhaCanal,
      autofocus: autofocus,
      focoNoClique: focoNoClique,
      onTap: onTap,
      onLongPress: onLongPress,
      onFocusChange: (f) {
        if (f) onFocado?.call();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selecionado ? VnCor.linhaSel : Colors.transparent,
          borderRadius: BorderRadius.circular(VnRaio.linhaCanal),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                numero?.toString() ?? '',
                textAlign: TextAlign.right,
                style: VnTipo.sora(12, cor: VnCor.numCanal),
              ),
            ),
            const SizedBox(width: 12),
            VnLogoCanal(nome: nome, logo: logo),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VnTipo.sora(13.5, peso: 600, altura: 1.25),
                  ),
                  if (programa != null && programa!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      programa!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VnTipo.sora(11.5, cor: VnCor.mu, altura: 1.25),
                    ),
                  ],
                  if (progresso != null) ...[const SizedBox(height: 6), VnPbar(valor: progresso!)],
                ],
              ),
            ),
            if (favorito) ...[const SizedBox(width: 12), Icon(Icons.favorite_rounded, size: 18, color: acc)],
            if (catchup) ...[
              const SizedBox(width: 12),
              const Icon(Icons.history_rounded, size: 18, color: VnCor.ciano),
            ],
          ],
        ),
      ),
    );
  }
}

/// `.lcard` de canal ao vivo: arte do programa, logo do canal e selo AO VIVO.
class VnLiveCard extends StatelessWidget {
  const VnLiveCard({
    super.key,
    required this.canal,
    required this.onTap,
    this.programa,
    this.subtitulo,
    this.logo,
    this.progresso,
    this.tv = false,
  });

  final String canal;
  final String? programa;
  final String? subtitulo;
  final String? logo;
  final double? progresso;
  final VoidCallback onTap;
  final bool tv;

  @override
  Widget build(BuildContext context) {
    final tam = tv ? VnTam.lcardTv : VnTam.lcardCel;
    return VnFoco(
      raio: VnRaio.lcard,
      escala: tv ? VnAnim.escalaFocoLcard : 1,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(VnRaio.lcard),
        child: Container(
          width: tam.width,
          color: VnCor.lcard,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: tam.height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VnArte(nome: programa ?? canal, mostrarTitulo: false),
                    Positioned(
                      left: 10,
                      right: 10,
                      top: 10,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          VnLogoCanal(nome: canal, logo: logo, tamanho: 40),
                          const Spacer(),
                          const VnAoVivo(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(programa ?? canal, maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.cardTitulo()),
                    const SizedBox(height: 3),
                    Text(subtitulo ?? canal, maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.cardSub()),
                    const SizedBox(height: 8),
                    VnPbar(valor: progresso ?? 0),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
