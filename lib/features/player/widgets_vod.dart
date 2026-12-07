import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';

/// Componentes do player de filmes e séries (estilo Netflix), separados do
/// player para poderem ser testados sem vídeo.

const _fundoCartao = Color(0xED0E0C18);

BoxDecoration _caixa() => BoxDecoration(
  color: _fundoCartao,
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: AppColors.line),
  boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 30)],
);

Text _rotuloK(String t) =>
    Text(t.toUpperCase(), style: AppText.sora(10.5, peso: 600, cor: AppColors.mu).copyWith(letterSpacing: 1.5));

// ---------------------------------------------------------------------------
// Cartão "Próximo episódio"
// ---------------------------------------------------------------------------

/// Canto inferior direito, perto dos créditos. Com [contagem], o botão
/// principal enche como contagem regressiva e chama [onProximo] no fim.
class CartaoProximoEpisodio extends StatefulWidget {
  const CartaoProximoEpisodio({
    super.key,
    required this.titulo,
    required this.onProximo,
    required this.onAssistirCreditos,
    this.sinopse,
    this.capa,
    this.contagem,
    this.compacto = false,
  });

  /// `T1:E5 · Título`.
  final String titulo;
  final String? sinopse;
  final String? capa;

  /// Segundos (5/10/15). `null` = sem contagem ("Reproduzir automaticamente" desligado).
  final int? contagem;
  final bool compacto;

  /// `automatico` = chegou ao fim da contagem.
  final void Function(bool automatico) onProximo;
  final VoidCallback onAssistirCreditos;

  @override
  State<CartaoProximoEpisodio> createState() => _CartaoProximoEpisodioState();
}

class _CartaoProximoEpisodioState extends State<CartaoProximoEpisodio> with SingleTickerProviderStateMixin {
  AnimationController? _anim;
  bool _disparou = false;

  @override
  void initState() {
    super.initState();
    final c = widget.contagem;
    if (c != null && c > 0) {
      _anim =
          AnimationController(
              vsync: this,
              duration: Duration(seconds: c),
            )
            ..addListener(() => setState(() {}))
            ..addStatusListener((s) {
              if (s == AnimationStatus.completed && !_disparou) {
                _disparou = true;
                widget.onProximo(true);
              }
            })
            ..forward();
    }
  }

  @override
  void dispose() {
    _anim?.dispose();
    super.dispose();
  }

  int get _restante {
    final c = widget.contagem ?? 0;
    final a = _anim;
    if (a == null) return 0;
    return (c - (a.value * c)).ceil().clamp(0, c);
  }

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    final miniatura = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ImagemRede(url: widget.capa, nome: widget.titulo, larguraCache: 300),
      ),
    );
    final principal = _BotaoBarra(
      autofocus: true,
      progresso: _anim?.value,
      destaque: destaque,
      icone: Icons.play_arrow_rounded,
      texto: widget.contagem == null ? 'Próximo episódio' : 'Próximo em $_restante',
      onTap: () {
        if (_disparou) return;
        _disparou = true;
        _anim?.stop();
        widget.onProximo(false);
      },
    );
    // `.p-next{animation:din .35s}`
    return VnEntradaDireita(
      duracao: VnAnim.dinProximo,
      child: Container(
        width: widget.compacto ? null : 400,
        padding: const EdgeInsets.all(14),
        decoration: _caixa(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: widget.compacto ? 96 : 132, child: miniatura),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _rotuloK('Próximo episódio'),
                      const SizedBox(height: 3),
                      Text(
                        widget.titulo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.sora(14, peso: 700, cor: Colors.white),
                      ),
                      if (widget.sinopse != null && widget.sinopse!.isNotEmpty)
                        Text(
                          widget.sinopse!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sora(12, cor: AppColors.mu, altura: 1.4),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(onPressed: widget.onAssistirCreditos, child: const Text('Assistir créditos')),
                principal,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Botão principal com barra de preenchimento (contagem regressiva).
class _BotaoBarra extends StatelessWidget {
  const _BotaoBarra({
    required this.texto,
    required this.icone,
    required this.onTap,
    required this.destaque,
    this.progresso,
    this.autofocus = false,
  });

  final String texto;
  final IconData icone;
  final VoidCallback onTap;
  final Color destaque;
  final double? progresso;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => FilledButton(
    autofocus: autofocus,
    onPressed: onTap,
    style: ButtonStyle(
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      backgroundColor: WidgetStatePropertyAll(destaque),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        children: [
          if (progresso != null)
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progresso!.clamp(0.0, 1.0),
                child: const ColoredBox(color: Color(0x59FFFFFF)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icone, size: 20, color: Colors.white),
                const SizedBox(width: 8),
                Text(texto, style: AppText.sora(14, peso: 700, cor: Colors.white)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Pular abertura / resumo
// ---------------------------------------------------------------------------

/// Borda branca; fica visível mesmo com os controles escondidos. Na TV pega o
/// foco ao aparecer (se [focar]), para um OK pular.
class BotaoPularAbertura extends StatefulWidget {
  const BotaoPularAbertura({super.key, required this.rotulo, required this.onTap, this.focar = false});
  final String rotulo;
  final VoidCallback onTap;
  final bool focar;

  @override
  State<BotaoPularAbertura> createState() => _BotaoPularAberturaState();
}

class _BotaoPularAberturaState extends State<BotaoPularAbertura> {
  final _no = FocusNode(debugLabel: 'pular-abertura');
  bool _foco = false;

  @override
  void initState() {
    super.initState();
    if (widget.focar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _no.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _no.dispose();
    super.dispose();
  }

  @override
  // `.p-skip{animation:din .3s}`; `:focus{background:#fff;color:#000}` (.18s ease).
  Widget build(BuildContext context) => VnEntradaDireita(
    duracao: VnAnim.dinPular,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        focusNode: _no,
        borderRadius: BorderRadius.circular(12),
        onTap: widget.onTap,
        onFocusChange: (f) => setState(() => _foco = f),
        child: AnimatedContainer(
          duration: VnAnim.foco,
          curve: VnAnim.curvaFoco,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          decoration: BoxDecoration(
            color: _foco ? Colors.white : const Color(0x9E0A0912),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xBFFFFFFF), width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.skip_next_rounded, color: _foco ? Colors.black : Colors.white),
              const SizedBox(width: 8),
              Text(widget.rotulo, style: AppText.sora(14.5, peso: 700, cor: _foco ? Colors.black : Colors.white)),
            ],
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Painel de episódios
// ---------------------------------------------------------------------------

class EpisodioPainel {
  const EpisodioPainel({
    required this.temporada,
    required this.numero,
    required this.titulo,
    this.sinopse,
    this.duracao,
    this.progresso = 0,
    this.concluido = false,
  });

  final int temporada;
  final int numero;
  final String titulo;
  final String? sinopse;
  final Duration? duracao;

  /// 0 a 1.
  final double progresso;
  final bool concluido;
}

/// Abas de temporada + lista. O episódio atual vem destacado e focado.
class PainelEpisodios extends StatefulWidget {
  const PainelEpisodios({
    super.key,
    required this.episodios,
    required this.atual,
    required this.onEscolher,
    this.titulo,
  });
  final List<EpisodioPainel> episodios;
  final int atual;
  final ValueChanged<int> onEscolher;
  final String? titulo;

  @override
  State<PainelEpisodios> createState() => _PainelEpisodiosState();
}

class _PainelEpisodiosState extends State<PainelEpisodios> {
  late int _temporada = widget.episodios.isEmpty ? 1 : widget.episodios[widget.atual].temporada;

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    final temporadas = {for (final e in widget.episodios) e.temporada}.toList()..sort();
    final indices = [
      for (var i = 0; i < widget.episodios.length; i++)
        if (widget.episodios[i].temporada == _temporada) i,
    ]..sort((a, b) => widget.episodios[a].numero.compareTo(widget.episodios[b].numero));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
          child: Text(widget.titulo ?? 'Episódios', style: AppText.unbounded(16, peso: 700, cor: Colors.white)),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              for (final t in temporadas)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text('Temporada $t'),
                    selected: t == _temporada,
                    selectedColor: destaque.withValues(alpha: 0.25),
                    onSelected: (_) => setState(() => _temporada = t),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 16),
            itemCount: indices.length,
            itemBuilder: (ctx, k) {
              final i = indices[k];
              final e = widget.episodios[i];
              final atual = i == widget.atual;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: ListTile(
                  key: ValueKey('ep-$i'),
                  autofocus: atual,
                  selected: atual,
                  selectedTileColor: destaque.withValues(alpha: 0.18),
                  focusColor: destaque.withValues(alpha: 0.28),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onTap: () => widget.onEscolher(i),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${e.numero}. ${e.titulo}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sora(13.5, peso: 600, cor: Colors.white),
                        ),
                      ),
                      if (e.concluido) Icon(Icons.check_circle_rounded, size: 18, color: destaque),
                      if (e.duracao != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text('${e.duracao!.inMinutes} min', style: AppText.sora(11, cor: AppColors.mu)),
                        ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (e.sinopse != null && e.sinopse!.isNotEmpty)
                        Text(
                          e.sinopse!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sora(11.5, cor: AppColors.mu),
                        ),
                      if (e.progresso > 0 && !e.concluido)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: VnPbar(valor: e.progresso.clamp(0.0, 1.0), altura: 3),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Bloqueio de tela (celular)
// ---------------------------------------------------------------------------

/// Esconde tudo. 1º toque: "Desbloquear controles?"; 2º: desbloqueia.
class CamadaBloqueio extends StatefulWidget {
  const CamadaBloqueio({super.key, required this.onDesbloquear});
  final VoidCallback onDesbloquear;

  @override
  State<CamadaBloqueio> createState() => _CamadaBloqueioState();
}

class _CamadaBloqueioState extends State<CamadaBloqueio> {
  bool _armado = false;
  Timer? _t;

  void _toque() {
    if (_armado) {
      _t?.cancel();
      widget.onDesbloquear();
      return;
    }
    setState(() => _armado = true);
    _t?.cancel();
    _t = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _armado = false);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _toque,
    // Bloqueia também gestos de volume, brilho e toque duplo.
    onDoubleTap: () {},
    onVerticalDragUpdate: (_) {},
    onHorizontalDragUpdate: (_) {},
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 44),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xBF0A0912),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_armado ? Icons.lock_open_rounded : Icons.lock_rounded, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                _armado ? 'Desbloquear controles? Toque de novo' : 'Tela bloqueada · toque para desbloquear',
                style: AppText.sora(13, peso: 600, cor: Colors.white),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// "Ainda está assistindo?"
// ---------------------------------------------------------------------------

class CamadaAindaAssistindo extends StatelessWidget {
  const CamadaAindaAssistindo({
    super.key,
    required this.serie,
    required this.episodios,
    required this.onContinuar,
    required this.onVoltar,
  });

  final String serie;
  final int episodios;
  final VoidCallback onContinuar;
  final VoidCallback onVoltar;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xB8000000),
    child: Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(28),
        decoration: _caixa(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _rotuloK(serie),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Ainda está assistindo '),
                  TextSpan(
                    text: serie,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const TextSpan(text: '?'),
                ],
              ),
              textAlign: TextAlign.center,
              style: AppText.unbounded(20, peso: 700, cor: Colors.white),
            ),
            const SizedBox(height: 10),
            Text(
              'Você assistiu $episodios episódios seguidos sem usar o controle. '
              'Paramos para você não perder onde estava.',
              textAlign: TextAlign.center,
              style: AppText.sora(13.5, cor: AppColors.mu, altura: 1.5),
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  autofocus: true,
                  onPressed: onContinuar,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Continuar assistindo'),
                ),
                OutlinedButton(onPressed: onVoltar, child: const Text('Voltar ao catálogo')),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Pós-filme / fim da série
// ---------------------------------------------------------------------------

class SugestaoVod {
  const SugestaoVod({required this.id, required this.titulo, this.capa, this.info, this.serie = false});
  final String id;
  final String titulo;
  final String? capa;
  final String? info;
  final bool serie;
}

/// Ao lado da janela pequena com os créditos: "Você também pode gostar".
class PainelPosVideo extends StatelessWidget {
  const PainelPosVideo({
    super.key,
    required this.chamada,
    required this.sugestoes,
    required this.onSugestao,
    required this.onAssistirCreditos,
    required this.onVoltar,
  });

  /// "A seguir" ou "Você terminou {série}".
  final String chamada;
  final List<SugestaoVod> sugestoes;
  final ValueChanged<SugestaoVod> onSugestao;
  final VoidCallback onAssistirCreditos;
  final VoidCallback onVoltar;

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    // `.p-post{animation:din .4s}`
    return VnEntradaDireita(
      duracao: VnAnim.dinPos,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _rotuloK(chamada),
          const SizedBox(height: 6),
          Text('Você também pode gostar', style: AppText.unbounded(20, peso: 700, cor: Colors.white)),
          const SizedBox(height: 12),
          if (sugestoes.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < sugestoes.length; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i == sugestoes.length - 1 ? 0 : 12),
                      child: _CartaoSugestao(
                        s: sugestoes[i],
                        autofocus: i == 0,
                        destaque: destaque,
                        onTap: () => onSugestao(sugestoes[i]),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                autofocus: sugestoes.isEmpty,
                onPressed: onAssistirCreditos,
                child: const Text('Assistir créditos'),
              ),
              OutlinedButton(onPressed: onVoltar, child: const Text('Voltar ao catálogo')),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartaoSugestao extends StatefulWidget {
  const _CartaoSugestao({required this.s, required this.onTap, required this.destaque, this.autofocus = false});
  final SugestaoVod s;
  final VoidCallback onTap;
  final Color destaque;
  final bool autofocus;

  @override
  State<_CartaoSugestao> createState() => _CartaoSugestaoState();
}

class _CartaoSugestaoState extends State<_CartaoSugestao> {
  bool _foco = false;

  @override
  Widget build(BuildContext context) => InkWell(
    autofocus: widget.autofocus,
    borderRadius: BorderRadius.circular(12),
    onTap: widget.onTap,
    onFocusChange: (f) => setState(() => _foco = f),
    child: Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _foco ? widget.destaque : Colors.transparent, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: ImagemRede(url: widget.s.capa, nome: widget.s.titulo, larguraCache: 300),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.s.titulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.sora(12.5, peso: 600, cor: Colors.white),
          ),
          if (widget.s.info != null)
            Text(
              widget.s.info!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.sora(11, cor: AppColors.mu),
            ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Carregamento e toque duplo
// ---------------------------------------------------------------------------

/// Anel na cor de destaque com o título ("T1:E5 · Contra o Tempo") e "Carregando…".
class CarregandoTitulo extends StatelessWidget {
  const CarregandoTitulo({super.key, this.titulo});
  final String? titulo;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ColoredBox(
        color: titulo == null ? Colors.transparent : const Color(0x8C000000),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 56, height: 56, child: const VnGiro()),
              if (titulo != null) ...[
                const SizedBox(height: 12),
                Text(
                  titulo!,
                  textAlign: TextAlign.center,
                  style: AppText.sora(15, peso: 700, cor: Colors.white),
                ),
                const SizedBox(height: 2),
                Text('Carregando…', style: AppText.sora(12, cor: AppColors.mu)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Círculo "−10 s" / "+10 s" do toque duplo (soma em toques seguidos).
class RippleSalto extends StatelessWidget {
  const RippleSalto({super.key, required this.esquerda, required this.segundos});
  final bool esquerda;
  final int segundos;

  @override
  // `.p-rip{top:50%;width:110px;animation:pop .3s}` `.l{left:12%}` `.r{right:12%}`.
  Widget build(BuildContext context) => IgnorePointer(
    child: LayoutBuilder(
      builder: (_, c) => Stack(
        children: [
          Positioned(
            left: esquerda ? c.maxWidth * .12 : null,
            right: esquerda ? null : c.maxWidth * .12,
            top: c.maxHeight / 2 - 55,
            child: VnPop(
              key: ValueKey('$esquerda$segundos'),
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), shape: BoxShape.circle),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(esquerda ? Icons.fast_rewind_rounded : Icons.fast_forward_rounded, color: Colors.white),
                    Text('${esquerda ? '−' : '+'}$segundos s', style: AppText.sora(12, peso: 700, cor: Colors.white)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Padrões automáticos: "Começar do início" e "Abertura pulada · Voltar"
// ---------------------------------------------------------------------------

/// Botão discreto no canto (ex.: "Começar do início" depois da retomada automática).
class BotaoDiscreto extends StatelessWidget {
  const BotaoDiscreto({super.key, required this.rotulo, required this.onTap, this.icone});
  final String rotulo;
  final IconData? icone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0x9E0A0912),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x59FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icone != null) ...[Icon(icone, size: 18, color: Colors.white), const SizedBox(width: 8)],
            Text(rotulo, style: AppText.sora(13.5, peso: 600, cor: Colors.white)),
          ],
        ),
      ),
    ),
  );
}

/// "Abertura pulada · Voltar" — mostrado por 5 s depois do pulo automático.
class AvisoPuloAutomatico extends StatefulWidget {
  const AvisoPuloAutomatico({super.key, required this.onVoltar, this.focar = false});
  final VoidCallback onVoltar;
  final bool focar;

  @override
  State<AvisoPuloAutomatico> createState() => _AvisoPuloAutomaticoState();
}

class _AvisoPuloAutomaticoState extends State<AvisoPuloAutomatico> {
  final _no = FocusNode(debugLabel: 'voltar-abertura');

  @override
  void initState() {
    super.initState();
    if (widget.focar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _no.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _no.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
    decoration: BoxDecoration(
      color: const Color(0xC70A0912),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xBFFFFFFF), width: 1.5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.fast_forward_rounded, size: 18, color: Colors.white),
        const SizedBox(width: 8),
        Text('Abertura pulada', style: AppText.sora(14, peso: 700, cor: Colors.white)),
        const SizedBox(width: 10),
        TextButton(
          focusNode: _no,
          onPressed: widget.onVoltar,
          style: TextButton.styleFrom(foregroundColor: Colors.white, backgroundColor: const Color(0x26FFFFFF)),
          child: const Text('Voltar'),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Gaveta do player (`.drawer`)
// ---------------------------------------------------------------------------

/// `.drawer`: na TV desliza da direita (340 px); no celular sobe de baixo (58% da
/// altura, cantos de 26 px). `transition:transform .3s` (ease), na ida e na volta.
/// Fundo `rgba(14,12,24,.94)` com `backdrop-filter:blur(20px)` (sem o desfoque
/// quando "Reduzir animações" está ligada).
Future<T?> mostrarGaveta<T>(
  BuildContext context, {
  required bool tv,
  required WidgetBuilder builder,
  bool desfoque = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar',
    barrierColor: Colors.transparent,
    transitionDuration: VnAnim.gaveta,
    pageBuilder: (ctx, a, _) {
      final tam = MediaQuery.sizeOf(ctx);
      final raio = tv ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(26));
      Widget caixa = Container(
        width: tv ? 340 : tam.width,
        height: tv ? tam.height : tam.height * .58,
        padding: const EdgeInsets.fromLTRB(22, 30, 22, 22),
        decoration: BoxDecoration(
          color: const Color(0xF00E0C18),
          borderRadius: raio,
          border: tv
              ? const Border(left: BorderSide(color: VnCor.linha))
              : const Border(top: BorderSide(color: VnCor.linha)),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(top: false, child: builder(ctx)),
        ),
      );
      if (desfoque) {
        caixa = ClipRRect(
          borderRadius: raio,
          child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: caixa),
        );
      }
      // `transform:translateX(100%)` (da própria gaveta) → `none`.
      return Align(
        alignment: tv ? Alignment.centerRight : Alignment.bottomCenter,
        child: AnimatedBuilder(
          animation: a,
          child: caixa,
          builder: (_, f) {
            // A volta também é `ease` no sentido do movimento (como a transição do CSS).
            final t = a.status == AnimationStatus.reverse
                ? 1 - Curves.ease.transform(1 - a.value)
                : Curves.ease.transform(a.value);
            return FractionalTranslation(translation: tv ? Offset(1 - t, 0) : Offset(0, 1 - t), child: f);
          },
        ),
      );
    },
    transitionBuilder: (_, _, _, filho) => filho,
  );
}
