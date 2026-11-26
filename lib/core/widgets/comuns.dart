import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Logo oficial (somente redimensionado — nunca recriado).
class LogoVnexus extends StatelessWidget {
  const LogoVnexus({super.key, this.altura = 80});
  final double altura;

  @override
  Widget build(BuildContext context) => Image.asset(
    AppConst.logo,
    height: altura,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    semanticLabel: AppConst.nomeApp,
  );
}

/// Fundo escuro com brilhos suaves nas cores da marca.
class FundoMarca extends StatelessWidget {
  const FundoMarca({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: AppColors.bg),
      child: Stack(
        children: [
          Positioned(
            top: -160,
            left: -120,
            child: _brilho(AppColors.magenta.withValues(alpha: 0.16), 420),
          ),
          Positioned(
            bottom: -180,
            right: -140,
            child: _brilho(AppColors.ciano.withValues(alpha: 0.12), 460),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }

  Widget _brilho(Color c, double t) => IgnorePointer(
    child: Container(
      width: t,
      height: t,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [c, c.withValues(alpha: 0)]),
      ),
    ),
  );
}

/// Placeholder bonito: gradiente da marca + iniciais do nome.
class ArtePlaceholder extends StatelessWidget {
  const ArtePlaceholder({super.key, required this.nome, this.icone});
  final String nome;
  final IconData? icone;

  String get _iniciais {
    final partes = nome
        .replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), ' ')
        .split(' ')
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return 'TV';
    if (partes.length == 1) {
      return partes.first
          .substring(0, partes.first.length.clamp(0, 2))
          .toUpperCase();
    }
    return (partes[0][0] + partes[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final h = nome.hashCode.abs();
    final cores = AppColors.gradienteMarca;
    final a = cores[h % cores.length];
    final b = cores[(h + 1) % cores.length];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            a.withValues(alpha: 0.85),
            b.withValues(alpha: 0.55),
            AppColors.bgElevado,
          ],
        ),
      ),
      child: Center(
        child: LayoutBuilder(
          builder: (context, c) {
            final t = (c.maxWidth.isFinite ? c.maxWidth : 80) * 0.30;
            return icone != null
                ? Icon(icone, size: t.clamp(16, 64), color: Colors.white70)
                : Text(
                    _iniciais,
                    style: AppText.unbounded(
                      t.clamp(12, 48),
                      peso: 700,
                      cor: Colors.white,
                    ),
                  );
          },
        ),
      ),
    );
  }
}

/// Imagem da internet com cache em disco, tamanho reduzido e placeholder.
class ImagemRede extends StatelessWidget {
  const ImagemRede({
    super.key,
    required this.url,
    required this.nome,
    this.fit = BoxFit.cover,
    this.larguraCache = 300,
    this.icone,
  });

  final String? url;
  final String nome;
  final BoxFit fit;
  final int larguraCache;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final u = url?.trim() ?? '';
    final placeholder = ArtePlaceholder(nome: nome, icone: icone);
    if (u.isEmpty || !(u.startsWith('http://') || u.startsWith('https://'))) {
      return placeholder;
    }
    return CachedNetworkImage(
      imageUrl: u,
      fit: fit,
      memCacheWidth: larguraCache,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => placeholder,
    );
  }
}

/// Indicador de carregamento com texto opcional.
class Carregando extends StatelessWidget {
  const Carregando({super.key, this.texto});
  final String? texto;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 36,
          height: 36,
          child: CircularProgressIndicator(strokeWidth: 3),
        ),
        if (texto != null) ...[
          const SizedBox(height: 16),
          Text(texto!, style: AppText.sora(14, cor: AppColors.mu)),
        ],
      ],
    ),
  );
}

/// Estado vazio ou de erro, com ação opcional (ex.: "Tentar novamente").
class EstadoMensagem extends StatelessWidget {
  const EstadoMensagem({
    super.key,
    required this.icone,
    required this.titulo,
    this.mensagem,
    this.rotuloAcao,
    this.onAcao,
    this.autofocus = true,
  });

  final IconData icone;
  final String titulo;
  final String? mensagem;
  final String? rotuloAcao;
  final VoidCallback? onAcao;
  final bool autofocus;

  factory EstadoMensagem.erro(
    String mensagem, {
    VoidCallback? onTentarNovamente,
  }) => EstadoMensagem(
    icone: Icons.error_outline_rounded,
    titulo: 'Ops, algo deu errado',
    mensagem: mensagem,
    rotuloAcao: onTentarNovamente == null ? null : 'Tentar novamente',
    onAcao: onTentarNovamente,
  );

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 56, color: destaque),
              const SizedBox(height: 16),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (mensagem != null) ...[
                const SizedBox(height: 10),
                Text(
                  mensagem!,
                  textAlign: TextAlign.center,
                  style: AppText.sora(14, cor: AppColors.mu, altura: 1.5),
                ),
              ],
              if (rotuloAcao != null && onAcao != null) ...[
                const SizedBox(height: 22),
                FilledButton(
                  autofocus: autofocus,
                  onPressed: onAcao,
                  child: Text(rotuloAcao!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Título de seção usado nas fileiras e nas configurações.
class TituloSecao extends StatelessWidget {
  const TituloSecao(this.texto, {super.key, this.acao});
  final String texto;
  final Widget? acao;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(texto, style: Theme.of(context).textTheme.titleLarge),
        ),
        ?acao,
      ],
    ),
  );
}

/// Faixa com o gradiente da marca (decoração de títulos e barras).
class FaixaGradiente extends StatelessWidget {
  const FaixaGradiente({super.key, this.altura = 3, this.largura = 64});
  final double altura;
  final double largura;

  @override
  Widget build(BuildContext context) => Container(
    height: altura,
    width: largura,
    decoration: BoxDecoration(
      gradient: AppColors.gradiente,
      borderRadius: BorderRadius.circular(altura),
    ),
  );
}

void mostrarMensagem(BuildContext context, String texto, {bool erro = false}) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              erro ? Icons.error_outline : Icons.check_circle_outline,
              color: erro ? AppColors.erro : AppColors.sucesso,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(texto)),
          ],
        ),
      ),
    );
}
