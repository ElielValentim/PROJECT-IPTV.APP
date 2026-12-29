import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/vn_tokens.dart';
import '../comuns.dart';
import 'vn_base.dart';

/// `header()` do protótipo.
/// Celular: título (ou logo) + ações extras + busca + avatar.
/// TV: título + extra + lupa da aba (se houver) + relógio.
class VnHeader extends StatelessWidget {
  const VnHeader({
    super.key,
    this.titulo,
    this.extras = const [],
    this.onBuscar,
    this.onPerfil,
    this.letraPerfil = 'P',
    this.tv = false,
    this.extraTv,
  });

  final String? titulo;
  final List<Widget> extras;
  final VoidCallback? onBuscar;
  final VoidCallback? onPerfil;
  final String letraPerfil;
  final bool tv;

  /// Ao lado do título na TV (ex.: nome da lista).
  final Widget? extraTv;

  @override
  Widget build(BuildContext context) {
    if (tv) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(VnEsp.lateralTv, 26, VnEsp.lateralTv, 8),
        child: Row(
          children: [
            if (titulo != null) Text(titulo!, style: VnTipo.tituloTelaTv()),
            if (extraTv != null) ...[const SizedBox(width: 14), extraTv!],
            const Spacer(),
            if (onBuscar != null) ...[_LupaTv(onTap: onBuscar!), const SizedBox(width: 18)],
            const VnRelogio(),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(VnEsp.lateralCel, 14, VnEsp.lateralCel, 8),
      child: Row(
        children: [
          if (titulo != null)
            Expanded(child: Text(titulo!, maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.tituloTelaCel()))
          else ...[
            const LogoVnexus(altura: 36),
            const Spacer(),
          ],
          for (final e in extras) ...[e, const SizedBox(width: 10)],
          if (onBuscar != null) ...[
            VnIconButton(icone: Icons.search_rounded, onTap: onBuscar!, dica: 'Buscar'),
            const SizedBox(width: 10),
          ],
          VnAvatar(letra: letraPerfil, onTap: onPerfil),
        ],
      ),
    );
  }
}

/// Nome do foco da lupa: o app nunca começa por ela quando há outro item na tela.
const rotuloLupa = 'lupa da aba';

/// Foco da lupa. É reconhecido pelo tipo: o `debugLabel` só existe em debug e vem
/// vazio no app instalado.
class NoLupa extends FocusNode {
  NoLupa() : super(debugLabel: rotuloLupa);
}

/// Lupa da aba na TV e no Windows (APP-18, fora do protótipo).
class _LupaTv extends StatefulWidget {
  const _LupaTv({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_LupaTv> createState() => _LupaTvState();
}

class _LupaTvState extends State<_LupaTv> {
  final _no = NoLupa();

  @override
  void dispose() {
    _no.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => VnIconButton(icone: Icons.search_rounded, onTap: widget.onTap, dica: 'Buscar', tamanho: 38, focusNode: _no); // cabe na altura do relógio: a tela não desce
}

/// `.clock` — hora em Unbounded e data embaixo.
class VnRelogio extends StatefulWidget {
  const VnRelogio({super.key});

  /// Hora fixa (testes de imagem).
  static DateTime? horaFixa;

  @override
  State<VnRelogio> createState() => _VnRelogioState();
}

class _VnRelogioState extends State<VnRelogio> {
  late Timer _t;
  DateTime _agora = DateTime.now();

  static const _dias = ['seg.', 'ter.', 'qua.', 'qui.', 'sex.', 'sáb.', 'dom.'];
  static const _meses = ['jan.', 'fev.', 'mar.', 'abr.', 'mai.', 'jun.', 'jul.', 'ago.', 'set.', 'out.', 'nov.', 'dez.'];

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 20), (_) => setState(() => _agora = DateTime.now()));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = VnRelogio.horaFixa ?? _agora;
    final hm = '${a.hour.toString().padLeft(2, '0')}:${a.minute.toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(hm, style: VnTipo.unbounded(22, peso: 600, altura: 1.15)),
        Text('${_dias[a.weekday - 1]}, ${a.day.toString().padLeft(2, '0')} de ${_meses[a.month - 1]}',
            style: VnTipo.sora(11, cor: VnCor.mu)),
      ],
    );
  }
}

class VnItemNav {
  const VnItemNav(this.rotulo, this.icone, {this.iconeAtivo});
  final String rotulo;
  final IconData icone;
  final IconData? iconeAtivo;
}

/// `.tabbar` — barra inferior do celular (82 px, desfoque, ícone ativo com brilho).
class VnBottomNav extends StatelessWidget {
  const VnBottomNav({super.key, required this.itens, required this.selecionado, required this.onSelecionar});
  final List<VnItemNav> itens;
  final int selecionado;
  final ValueChanged<int> onSelecionar;

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    final baixo = MediaQuery.of(context).padding.bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: 64 + (baixo > 0 ? baixo : 12),
          padding: EdgeInsets.only(top: 10, bottom: baixo > 0 ? baixo : 12),
          decoration: const BoxDecoration(
            color: VnCor.tabbar,
            border: Border(top: BorderSide(color: VnCor.linha)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < itens.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelecionar(i),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // `.tabbar button.on svg{color:var(--acc);filter:drop-shadow(0 0 8px var(--acc))}` (sem transição).
                        _IconeTab(
                          icone: i == selecionado ? (itens[i].iconeAtivo ?? itens[i].icone) : itens[i].icone,
                          ativo: i == selecionado,
                          acc: acc,
                        ),
                        const SizedBox(height: 4),
                        Text(itens[i].rotulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VnTipo.sora(10.5, cor: i == selecionado ? Colors.white : VnCor.tabInativa)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconeTab extends StatelessWidget {
  const _IconeTab({required this.icone, required this.ativo, required this.acc});
  final IconData icone;
  final bool ativo;
  final Color acc;

  @override
  Widget build(BuildContext context) {
    final i = Icon(icone, size: 22, color: ativo ? acc : VnCor.tabInativa);
    if (!ativo) return i;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // drop-shadow 8px = σ 4, na forma do ícone.
        ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4), child: Icon(icone, size: 22, color: acc)),
        i,
      ],
    );
  }
}

/// `.rail` — menu lateral da TV: logo, ícones com dica e avatar no rodapé.
class VnRail extends StatelessWidget {
  const VnRail({
    super.key,
    required this.itens,
    required this.selecionado,
    required this.onSelecionar,
    this.onPerfil,
    this.letraPerfil = 'P',
  });

  final List<VnItemNav> itens;
  final int selecionado;
  final ValueChanged<int> onSelecionar;
  final VoidCallback? onPerfil;
  final String letraPerfil;

  @override
  Widget build(BuildContext context) => Container(
    width: VnEsp.railLargura,
    padding: const EdgeInsets.symmetric(vertical: 22),
    decoration: const BoxDecoration(
      gradient: LinearGradient(colors: [VnCor.rail, Color(0xB308070F)]),
    ),
    child: FocusTraversalGroup(
      child: Column(
        children: [
          const SizedBox(width: 70, child: LogoVnexus(altura: 40)),
          const SizedBox(height: 22),
          for (var i = 0; i < itens.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _BotaoRail(item: itens[i], ativo: i == selecionado, onTap: () => onSelecionar(i)),
            ),
          const Spacer(),
          if (onPerfil != null)
            _BotaoRail(
              item: const VnItemNav('Configurações e perfil', Icons.person_rounded),
              ativo: false,
              onTap: onPerfil!,
              filho: VnAvatar(letra: letraPerfil),
            ),
        ],
      ),
    ),
  );
}

class _BotaoRail extends StatefulWidget {
  const _BotaoRail({required this.item, required this.ativo, required this.onTap, this.filho});
  final VnItemNav item;
  final bool ativo;
  final VoidCallback onTap;
  final Widget? filho;

  @override
  State<_BotaoRail> createState() => _BotaoRailState();
}

class _BotaoRailState extends State<_BotaoRail> {
  bool _foco = false;
  bool _sobre = false; // só no Windows

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    final botao = Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        if (widget.ativo)
          Positioned(
            left: -18,
            top: 12,
            bottom: 12,
            child: Container(width: 4, decoration: BoxDecoration(color: acc, borderRadius: BorderRadius.circular(4))),
          ),
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(VnRaio.railBotao),
            color: widget.ativo ? acc.withValues(alpha: .22) : Colors.transparent,
          ),
          child: Center(
            child: widget.filho ?? Icon(widget.item.icone, size: 22, color: widget.ativo || _foco || _sobre ? Colors.white : VnCor.railInativo),
          ),
        ),
      ],
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        VnFoco(
          raio: VnRaio.railBotao,
          onTap: widget.onTap,
          onFocusChange: (f) => setState(() => _foco = f),
          onSobre: (s) => setState(() => _sobre = s),
          child: botao,
        ),
        // .tip
        Positioned(
          left: 60,
          top: 12,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _foco || _sobre ? 1 : 0,
              duration: VnAnim.dicaMenu, // `.rail .tip{transition:.15s}`
              curve: Curves.ease,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: const Color(0xFF1B1828), borderRadius: BorderRadius.circular(8)),
                child: Text(widget.item.rotulo, softWrap: false, style: VnTipo.sora(12)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fundo do app com os três brilhos do protótipo (`body::before`).
class VnFundo extends StatelessWidget {
  const VnFundo({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: VnCor.app),
    child: Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.8, -1),
                  radius: .9,
                  colors: [VnCor.acc.withValues(alpha: .10), Colors.transparent],
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    ),
  );
}
