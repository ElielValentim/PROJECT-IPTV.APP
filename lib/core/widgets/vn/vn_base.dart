import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/vn_tokens.dart';
import '../../tv/entrada_windows.dart';
import '../../tv/tv_keys.dart';
import 'vn_animacoes.dart';

/// Componentes base no estilo do protótipo.

Color vnAcc(BuildContext context) => Theme.of(context).colorScheme.primary;

/// Diz aos componentes `vn/` se o app está no modo TV (anel de 3 px + brilho)
/// ou celular (anel de 2 px). Fica no topo do app.
class VnModo extends InheritedWidget {
  const VnModo({super.key, required this.tv, required super.child});
  final bool tv;

  /// Sem [VnModo] acima: tela larga em paisagem conta como TV.
  static bool ehTv(BuildContext context) {
    final m = context.dependOnInheritedWidgetOfExactType<VnModo>();
    if (m != null) return m.tv;
    final s = MediaQuery.maybeSizeOf(context);
    return s != null && s.width >= 960 && s.width > s.height;
  }

  @override
  bool updateShouldNotify(VnModo old) => old.tv != tv;
}

/// Item focável com o foco do protótipo:
/// - TV: `.app.tv [data-f]:focus{box-shadow:0 0 0 3px var(--acc),0 0 28px …}`;
/// - celular: `.app.mobile [data-f]:focus-visible{box-shadow:0 0 0 2px var(--acc)}`;
/// - `transition:transform .18s ease,box-shadow .18s ease`.
/// Escala só onde o CSS manda (`.pcard`/`.lcard`/`.prof .p` na TV). O anel não muda o layout.
class VnFoco extends StatefulWidget {
  const VnFoco({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.raio = VnRaio.poster,
    this.escala = 1.0,
    this.autofocus = false,
    this.focusNode,
    this.onFocusChange,
    this.onKey,
    this.alinhamento = 0.5,
    this.anel = true,
    this.onSobre,
    this.focoNoClique = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double raio;
  final double escala;
  final bool autofocus;
  final FocusNode? focusNode;
  final ValueChanged<bool>? onFocusChange;
  final KeyEventResult Function(KeyEvent e)? onKey;
  final double alinhamento;
  final bool anel;

  /// Windows: o cursor entrou ou saiu do item.
  final ValueChanged<bool>? onSobre;

  /// Windows: o clique também leva o foco do teclado para o item.
  final bool focoNoClique;

  @override
  State<VnFoco> createState() => _VnFocoState();
}

class _VnFocoState extends State<VnFoco> {
  bool _focado = false;
  FocusNode? _proprio;
  bool _clicou = false;

  /// Só o Windows precisa do nó (para focar no clique).
  FocusNode? get _no => widget.focusNode ?? (entradaWindows ? _proprio ??= FocusNode() : null);

  @override
  void dispose() {
    _proprio?.dispose();
    super.dispose();
  }

  void _clique() {
    if (entradaWindows && widget.focoNoClique) {
      _clicou = !_focado; // focar pelo mouse não rola a tela
      _no?.requestFocus();
    }
    widget.onTap!();
  }

  KeyEventResult _tecla(FocusNode n, KeyEvent e) {
    final r = widget.onKey?.call(e);
    if (r == KeyEventResult.handled) return r!;
    if (e is KeyDownEvent && TvKeys.isOk(e.logicalKey) && widget.onTap != null) {
      widget.onTap!();
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent && TvKeys.isMenu(e.logicalKey) && widget.onLongPress != null) {
      widget.onLongPress!();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Controle remoto/teclado (`:focus-visible`); no toque o anel não aparece.
  bool get _modoTeclado => FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  Widget build(BuildContext context) {
    final tv = VnModo.ehTv(context);
    final ativo = _focado && widget.anel && _modoTeclado;
    return Focus(
      focusNode: _no,
      autofocus: widget.autofocus,
      onKeyEvent: _tecla,
      onFocusChange: (f) {
        final clicou = _clicou;
        _clicou = false;
        setState(() => _focado = f);
        widget.onFocusChange?.call(f);
        // Rola até o item só quando o foco veio do controle/teclado (`scrollIntoApp` do protótipo).
        if (f && _modoTeclado && !clicou) {
          Scrollable.ensureVisible(context, alignment: widget.alinhamento, duration: VnAnim.foco, curve: VnAnim.curvaFoco);
        }
      },
      child: SobreMouse(
        ativo: widget.onTap != null,
        aoMudar: widget.onSobre,
        construtor: (_, sobre) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap == null ? null : _clique,
          onLongPress: widget.onLongPress,
          child: AnimatedScale(
            scale: ativo && tv ? widget.escala : 1,
            duration: VnAnim.foco,
            curve: VnAnim.curvaFoco,
            // Mouse em cima (Windows): anel fino, sem brilho; o do foco continua o da TV.
            child: VnAnelFoco(ativo: ativo || sobre, tv: tv && (ativo || !sobre), raio: widget.raio, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Anel de foco animado (0,18 s ease), pintado por fora do item.
class VnAnelFoco extends StatelessWidget {
  const VnAnelFoco({super.key, required this.ativo, required this.raio, required this.child, this.tv = true, this.cor});
  final bool ativo;
  final bool tv;
  final double raio;
  final Color? cor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final acc = cor ?? vnAcc(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: ativo ? 1 : 0),
      duration: VnAnim.foco,
      curve: VnAnim.curvaFoco,
      child: child,
      builder: (_, t, c) => CustomPaint(
        foregroundPainter: t <= 0 ? null : PintorAnelFoco(acc, raio, t, tv: tv),
        child: c,
      ),
    );
  }
}

/// `box-shadow` do foco interpolado como no navegador (de "sem sombra" até o final):
/// anel de `3 px × t` (celular `2 px`) e brilho de `28 px × t` com a cor a 55 %,
/// só do lado de fora do item.
class PintorAnelFoco extends CustomPainter {
  PintorAnelFoco(this.cor, this.raio, this.t, {this.tv = true});
  final Color cor;
  final double raio;
  final double t;
  final bool tv;

  @override
  void paint(Canvas canvas, Size size) {
    final base = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(raio));
    canvas.save();
    // A sombra do CSS só aparece fora da caixa.
    canvas.clipPath(Path.combine(
      PathOperation.difference,
      Path()..addRect((Offset.zero & size).inflate(80)),
      Path()..addRRect(base),
    ));
    if (tv) {
      final sigma = 14 * t; // blur 28px = 2σ
      canvas.drawRRect(
        base,
        Paint()
          ..color = cor.withValues(alpha: .55 * t)
          ..maskFilter = sigma > 0 ? MaskFilter.blur(BlurStyle.normal, sigma) : null,
      );
    }
    final esp = (tv ? 3.0 : 2.0) * t;
    canvas.drawRRect(base.inflate(esp), Paint()..color = cor.withValues(alpha: t));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PintorAnelFoco old) =>
      old.cor != cor || old.raio != raio || old.t != t || old.tv != tv;
}

/// Arte gerada (fallback quando não há capa): gradiente na matiz do título,
/// escurecido embaixo, com o título em Unbounded (`.art`, `.art .pt`).
class VnArte extends StatelessWidget {
  const VnArte({super.key, required this.nome, this.rotulo, this.mostrarTitulo = true, this.tamanhoTitulo = 15});
  final String nome;

  /// "FILME" / "SÉRIE".
  final String? rotulo;
  final bool mostrarTitulo;
  final double tamanhoTitulo;

  @override
  Widget build(BuildContext context) {
    final h1 = vnMatiz(nome).toDouble();
    final h2 = (h1 + 40) % 360;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-0.4, -1),
              end: const Alignment(0.4, 1),
              colors: [
                HSLColor.fromAHSL(1, h1, .70, .32).toColor(),
                HSLColor.fromAHSL(1, h2, .80, .10).toColor(),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topCenter,
              radius: 1.1,
              colors: [HSLColor.fromAHSL(.85, h1, .85, .58).toColor(), Colors.transparent],
              stops: const [0, .62],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xBF000000)],
              stops: [.45, 1],
            ),
          ),
        ),
        if (mostrarTitulo)
          Positioned(
            left: 10,
            right: 10,
            bottom: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (rotulo != null)
                  Text(rotulo!.toUpperCase(),
                      style: VnTipo.sora(tamanhoTitulo * .6, peso: 500, cor: Colors.white.withValues(alpha: .8), espacamento: 1.8)),
                Text(
                  nome.toUpperCase(),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: VnTipo.unbounded(tamanhoTitulo, peso: 800, altura: 1.02).copyWith(
                    shadows: const [Shadow(color: Color(0x99000000), blurRadius: 12, offset: Offset(0, 2))],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Capa real da lista; se faltar ou falhar, a arte gerada (com título).
/// Provedor da imagem de rede igual ao que o [VnImagem] monta (para `precacheImage`).
/// `null` quando não é URL http(s) (aí o [VnImagem] mostra a arte).
ImageProvider? vnProvedorImagem(String? url, int larguraCache) {
  final u = url?.trim() ?? '';
  if (u.isEmpty || !(u.startsWith('http://') || u.startsWith('https://'))) return null;
  return ResizeImage.resizeIfNeeded(larguraCache, null, CachedNetworkImageProvider(u));
}

class VnImagem extends StatelessWidget {
  const VnImagem({
    super.key,
    required this.url,
    required this.nome,
    this.rotulo,
    this.larguraCache = 300,
    this.fit = BoxFit.cover,
    this.tituloNoFallback = true,
    this.tamanhoTitulo = 15,
  });

  final String? url;
  final String nome;
  final String? rotulo;
  final int larguraCache;
  final BoxFit fit;
  final bool tituloNoFallback;
  final double tamanhoTitulo;

  @override
  Widget build(BuildContext context) {
    final arte = VnArte(nome: nome, rotulo: rotulo, mostrarTitulo: tituloNoFallback, tamanhoTitulo: tamanhoTitulo);
    final u = url?.trim() ?? '';
    if (u.isEmpty || !(u.startsWith('http://') || u.startsWith('https://'))) return arte;
    return CachedNetworkImage(
      imageUrl: u,
      fit: fit,
      memCacheWidth: larguraCache,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => arte,
      errorWidget: (_, _, _) => arte,
    );
  }
}

/// `.pbar` — barra fina de progresso.
class VnPbar extends StatelessWidget {
  const VnPbar({super.key, required this.valor, this.altura = 4});
  final double valor;
  final double altura;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(altura),
    child: SizedBox(
      height: altura,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: VnCor.trilha)),
          FractionallySizedBox(
            widthFactor: valor.clamp(0.0, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(color: vnAcc(context), borderRadius: BorderRadius.circular(altura)),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    ),
  );
}

/// `.tag` (e `.tag.q`, selo de qualidade em gradiente âmbar).
class VnTag extends StatelessWidget {
  const VnTag(this.texto, {super.key, this.qualidade = false, this.cor});
  final String texto;
  final bool qualidade;
  final Color? cor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(VnRaio.tag),
      gradient: qualidade ? const LinearGradient(colors: [VnCor.ambar, VnCor.laranja]) : null,
      border: qualidade ? null : Border.all(color: cor ?? const Color(0x38FFFFFF)),
    ),
    child: Text(texto, style: VnTipo.tag().copyWith(color: qualidade ? VnCor.seloNota : (cor ?? VnCor.tx))),
  );
}

/// `★ 8.1`
class VnNota extends StatelessWidget {
  const VnNota(this.nota, {super.key, this.tamanho = 12.5, this.sufixo = ''});
  final double nota;
  final double tamanho;
  final String sufixo;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.star_rounded, size: tamanho * 1.15, color: VnCor.ambar),
      const SizedBox(width: 3),
      Text('${nota.toStringAsFixed(1)}$sufixo', style: VnTipo.sora(tamanho, cor: VnCor.ambar)),
    ],
  );
}

/// `.live-dot` — selo vermelho "AO VIVO" com ponto pulsando.
class VnAoVivo extends StatefulWidget {
  const VnAoVivo({super.key, this.texto = 'AO VIVO'});
  final String texto;

  @override
  State<VnAoVivo> createState() => _VnAoVivoState();
}

class _VnAoVivoState extends State<VnAoVivo> {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: VnCor.aoVivo, borderRadius: BorderRadius.circular(7)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // `.live-dot::before{animation:pulse 1.2s infinite}`
        VnPulso(
          child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 6),
        Text(widget.texto, style: VnTipo.sora(11, peso: 700, espacamento: .7)),
      ],
    ),
  );
}

/// `.iconbtn` — botão redondo de 42 px.
class VnIconButton extends StatelessWidget {
  const VnIconButton({super.key, required this.icone, required this.onTap, this.dica, this.tamanho = VnTam.iconBtn, this.focusNode});
  final IconData icone;
  final VoidCallback onTap;
  final String? dica;
  final double tamanho;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: dica ?? '',
    child: VnFoco(
      raio: tamanho,
      focusNode: focusNode,
      onTap: onTap,
      child: Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: VnCor.card,
          border: Border.all(color: VnCor.linha),
        ),
        child: Icon(icone, size: 18, color: VnCor.tx),
      ),
    ),
  );
}

/// `.av` — avatar do perfil com gradiente acc → violeta.
class VnAvatar extends StatelessWidget {
  const VnAvatar({super.key, this.letra = 'P', this.tamanho = VnTam.avatar, this.onTap});
  final String letra;
  final double tamanho;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final av = Container(
      width: tamanho,
      height: tamanho,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [vnAcc(context), VnCor.violeta], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Text(letra.toUpperCase(), style: VnTipo.sora(tamanho * .36, peso: 700)),
    );
    if (onTap == null) return av;
    return VnFoco(raio: tamanho, onTap: onTap, child: av);
  }
}

/// `.chip` — pílula; ativa = fundo branco e texto escuro.
class VnChip extends StatelessWidget {
  const VnChip({super.key, required this.texto, this.ativo = false, this.onTap, this.autofocus = false, this.icone});
  final String texto;
  final bool ativo;
  final VoidCallback? onTap;
  final bool autofocus;
  final IconData? icone;

  @override
  Widget build(BuildContext context) => VnFoco(
    raio: VnRaio.chip,
    autofocus: autofocus,
    onTap: onTap,
    alinhamento: .3,
    child: AnimatedContainer(
      duration: VnAnim.foco,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(VnRaio.chip),
        color: ativo ? Colors.white : VnCor.card,
        border: Border.all(color: ativo ? Colors.white : VnCor.linha),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null) ...[
            Icon(icone, size: 15, color: ativo ? VnCor.chipOnTx : VnCor.chipTx),
            const SizedBox(width: 6),
          ],
          Text(texto, maxLines: 1, softWrap: false, style: VnTipo.chip(ativo: ativo)),
        ],
      ),
    ),
  );
}

/// Chips em uma linha que rola na horizontal (sem cortar o texto).
class VnChipBar extends StatelessWidget {
  const VnChipBar({super.key, required this.children, this.lateral = VnEsp.lateralCel, this.quebrar = false});
  final List<Widget> children;
  final double lateral;

  /// Na TV os chips quebram linha (`.chips{flex-wrap:wrap}`).
  final bool quebrar;

  @override
  Widget build(BuildContext context) {
    if (quebrar) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: lateral),
        child: Wrap(spacing: VnEsp.gapChip, runSpacing: VnEsp.gapChip, children: children),
      );
    }
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: lateral, vertical: 4),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: VnEsp.gapChip),
        itemBuilder: (_, i) => Center(child: children[i]),
      ),
    );
  }
}

/// `.mtabs` — abas de texto com sublinhado na cor de destaque.
class VnAbasTexto extends StatelessWidget {
  const VnAbasTexto({super.key, required this.abas, required this.selecionada, required this.onSelecionar});
  final List<String> abas;
  final int selecionada;
  final ValueChanged<int> onSelecionar;

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(VnEsp.lateralCel, 4, VnEsp.lateralCel, 8),
      child: Row(
        children: [
          for (var i = 0; i < abas.length; i++)
            Padding(
              padding: EdgeInsets.only(right: i == abas.length - 1 ? 0 : 18),
              child: VnFoco(
                raio: 6,
                onTap: () => onSelecionar(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: IntrinsicWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(abas[i],
                            style: VnTipo.sora(14, peso: i == selecionada ? 600 : 400, cor: i == selecionada ? Colors.white : VnCor.mtabInativa)),
                        const SizedBox(height: 4),
                        Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: i == selecionada ? acc : Colors.transparent,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// `.row h3` — título de seção (com "Ver tudo" opcional).
class VnTituloSecao extends StatelessWidget {
  const VnTituloSecao({super.key, required this.titulo, this.prefixo, this.mais, this.onMais, this.tv = false});
  final String titulo;
  final Widget? prefixo;
  final String? mais;
  final VoidCallback? onMais;
  final bool tv;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: tv ? VnEsp.lateralTv : VnEsp.lateralCel),
    child: Row(
      children: [
        if (prefixo != null) ...[prefixo!, const SizedBox(width: 10)],
        Expanded(child: Text(titulo, style: tv ? VnTipo.secaoTv() : VnTipo.secaoCel())),
        if (mais != null)
          SobreMouse(
            construtor: (_, sobre) =>
                GestureDetector(onTap: onMais, child: Text(mais!, style: VnTipo.sora(12, cor: sobre ? VnCor.tx : VnCor.mu))),
          ),
      ],
    ),
  );
}

/// `.row` — título + fileira horizontal.
class VnFileira extends StatelessWidget {
  const VnFileira({
    super.key,
    required this.titulo,
    required this.quantidade,
    required this.altura,
    required this.construtor,
    this.prefixo,
    this.mais,
    this.onMais,
    this.tv = false,
  });

  final String titulo;
  final int quantidade;
  final double altura;
  final IndexedWidgetBuilder construtor;
  final Widget? prefixo;
  final String? mais;
  final VoidCallback? onMais;
  final bool tv;

  @override
  Widget build(BuildContext context) {
    if (quantidade == 0) return const SizedBox.shrink();
    final lateral = tv ? VnEsp.lateralTv : VnEsp.lateralCel;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VnTituloSecao(titulo: titulo, prefixo: prefixo, mais: mais, onMais: onMais, tv: tv),
          SizedBox(
            height: altura + (tv ? 34 : 28),
            child: FocusTraversalGroup(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: EdgeInsets.fromLTRB(lateral, tv ? 14 : 12, lateral, tv ? 20 : 16),
                itemCount: quantidade,
                separatorBuilder: (_, _) => SizedBox(width: tv ? VnEsp.gapFileiraTv : VnEsp.gapFileiraCel),
                itemBuilder: construtor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.notice` — faixa de aviso (ex.: mensalidade vencendo).
class VnAviso extends StatelessWidget {
  const VnAviso({super.key, required this.titulo, required this.texto, this.onFechar, this.onAcao, this.rotuloAcao, this.tv = false});
  final String titulo;
  final String texto;
  final VoidCallback? onFechar;
  final VoidCallback? onAcao;
  final String? rotuloAcao;
  final bool tv;

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.fromLTRB(tv ? VnEsp.lateralTv : VnEsp.lateralCel, 0, tv ? VnEsp.lateralTv : VnEsp.lateralCel, 10),
    padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(VnRaio.aviso),
      color: Color.alphaBlend(VnCor.ambar.withValues(alpha: .12), const Color(0xFF0D0B16)),
      border: Border.all(color: VnCor.ambar.withValues(alpha: .40)),
    ),
    child: Row(
      children: [
        const Icon(Icons.notifications_none_rounded, size: 18, color: VnCor.ambar),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$titulo ', style: VnTipo.sora(12.5, peso: 700, cor: Colors.white)),
              TextSpan(text: texto),
            ]),
            style: VnTipo.sora(12.5, cor: VnCor.avisoTx, altura: 1.45),
          ),
        ),
        if (tv && onAcao != null) ...[
          const SizedBox(width: 10),
          VnBotao(texto: rotuloAcao ?? 'Renovar', pequeno: true, onTap: onAcao!),
        ],
        if (onFechar != null) ...[
          const SizedBox(width: 10),
          VnIconButton(icone: Icons.close_rounded, onTap: onFechar!, tamanho: 30, dica: 'Fechar'),
        ],
      ],
    ),
  );
}

/// `.btn` / `.btn.pri` / `.btn.sm`.
class VnBotao extends StatelessWidget {
  const VnBotao({
    super.key,
    required this.texto,
    required this.onTap,
    this.icone,
    this.primario = false,
    this.pequeno = false,
    this.autofocus = false,
    this.focusNode,
    this.sufixo,
  });

  final String texto;
  final VoidCallback onTap;
  final IconData? icone;

  /// Ícone depois do texto ("Entrar ›").
  final IconData? sufixo;
  final bool primario;
  final bool pequeno;
  final bool autofocus;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    final raio = pequeno ? VnRaio.botaoPeq : VnRaio.botao;
    return VnFoco(
      raio: raio,
      autofocus: autofocus,
      focusNode: focusNode,
      onTap: onTap,
      child: Container(
        padding: pequeno
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
            : const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(raio),
          color: primario ? acc : VnCor.btn,
          border: Border.all(color: primario ? Colors.transparent : VnCor.linha),
          boxShadow: primario ? VnSombra.botaoPri(acc) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icone != null) ...[
              Icon(icone, size: 18, color: Colors.white),
              const SizedBox(width: 9),
            ],
            Text(texto, style: VnTipo.sora(pequeno ? 12.5 : 14, peso: 600, cor: Colors.white)),
            if (sufixo != null) ...[
              const SizedBox(width: 9),
              Icon(sufixo, size: 18, color: Colors.white),
            ],
          ],
        ),
      ),
    );
  }
}

/// `.srow` + `.tg` — linha de configuração com chave liga/desliga.
class VnLinhaConfig extends StatelessWidget {
  const VnLinhaConfig({super.key, required this.titulo, this.subtitulo, this.valor, this.onChanged, this.direita, this.onTap});
  final String titulo;
  final String? subtitulo;
  final bool? valor;
  final ValueChanged<bool>? onChanged;
  final Widget? direita;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    final toque = onTap ?? (valor != null && onChanged != null ? () => onChanged!(!valor!) : null);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: VnFoco(
        raio: VnRaio.srow,
        onTap: toque,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          decoration: BoxDecoration(color: VnCor.ep, borderRadius: BorderRadius.circular(VnRaio.srow)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, style: VnTipo.sora(14, peso: 600)),
                    if (subtitulo != null) Text(subtitulo!, style: VnTipo.sora(12, cor: VnCor.mu)),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              ?direita,
              if (valor != null)
                // `.tg{transition:.2s}` (ease): fundo e bolinha `left 3→23px`.
                AnimatedContainer(
                  duration: VnAnim.chave,
                  curve: Curves.ease,
                  width: 46,
                  height: 26,
                  padding: const EdgeInsets.all(3),
                  alignment: valor! ? Alignment.centerRight : Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: valor! ? acc : const Color(0x2EFFFFFF),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Container(width: 20, height: 20, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Teclas de seta (atalho para quem trata navegação própria).
bool vnSeta(KeyEvent e, LogicalKeyboardKey k) => e is KeyDownEvent && e.logicalKey == k;
