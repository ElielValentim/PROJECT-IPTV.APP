import 'package:flutter/material.dart';

/// Tokens de design tirados do protótipo aprovado
/// (`docs/referencias/VNEXUS-PLAY-catalogo-virtual.html`, `:root` e classes).
/// As telas usam só estes valores — nada de números soltos.

/// Cores (`:root`).
class VnCor {
  VnCor._();
  static const acc = Color(0xFFFF3DC8); // --acc (padrão; o destaque é trocável)
  static const ciano = Color(0xFF22D3EE); // --cy
  static const violeta = Color(0xFF8B5CF6); // --vi
  static const ambar = Color(0xFFFFB020); // --am
  static const laranja = Color(0xFFFF7A1A); // fim do .tag.q
  static const bg = Color(0xFF05040A); // --bg
  static const app = Color(0xFF08070F); // .app background
  static const card = Color(0x0DFFFFFF); // --card  rgba(255,255,255,.05)
  static const linha = Color(0x17FFFFFF); // --line  rgba(255,255,255,.09)
  static const tx = Color(0xFFF4F2FF); // --tx
  static const mu = Color(0xFF9D97B8); // --mu
  static const chipTx = Color(0xFFD2CDE8); // .chip color
  static const chipOnTx = Color(0xFF0B0914); // .chip.on color
  static const meta = Color(0xFFCFC9E6); // .meta
  static const capa = Color(0xFFD9D4EF); // .pcard .cap
  static const sinopse = Color(0xFFCDC8E3); // .det p.syn
  static const lcard = Color(0xFF13111D); // .lcard background
  static const tabInativa = Color(0xFF8F89AA); // .tabbar button
  static const railInativo = Color(0xFFA39DBD); // .rail button
  static const mtabInativa = Color(0xFF8A84A5); // .mtabs button
  static const numCanal = Color(0xFF77718F); // .chrow .n
  static const catTx = Color(0xFFBDB7D6); // .cats button
  static const catNum = Color(0xFF6E6889); // .cats button span
  static const aoVivo = Color(0xFFFF2D55); // .live-dot
  static const erro = Color(0xFFFF4D5E);
  static const avisoTx = Color(0xFFFFE7B8); // .notice
  static const tabbar = Color(0xDB0A0912); // rgba(10,9,18,.86)
  static const rail = Color(0xFA08070F); // rgba(8,7,15,.98)
  static const seloNota = Color(0xFF1B1000); // texto do .tag.q
  static const fav = Color(0x73000000); // .pcard .fav rgba(0,0,0,.45)
  static const trilha = Color(0x26FFFFFF); // .pbar rgba(255,255,255,.15)
  static const linhaSel = Color(0x12FFFFFF); // .chrow.sel rgba(255,255,255,.07)
  static const ep = Color(0x09FFFFFF); // .ep rgba(255,255,255,.035)
  static const btn = Color(0x1AFFFFFF); // .btn rgba(255,255,255,.1)

  /// --brand
  static const marca = [Color(0xFFFF4FD8), violeta, ciano, ambar];
}

/// Raios (px do CSS).
class VnRaio {
  VnRaio._();
  static const pilula = 999.0;
  static const chip = 999.0;
  static const botao = 14.0; // .btn
  static const botaoPeq = 11.0; // .btn.sm
  static const tag = 6.0; // .tag
  static const poster = 14.0; // .pcard
  static const lcard = 14.0;
  static const coverflow = 20.0; // .cf .it
  static const linhaCanal = 14.0; // .chrow
  static const logoCanal = 12.0; // .chlogo
  static const ep = 16.0; // .ep
  static const epArte = 12.0;
  static const aviso = 14.0; // .notice
  static const srow = 14.0;
  static const railBotao = 16.0;
  static const preview = 18.0;
}

/// Espaçamentos.
class VnEsp {
  VnEsp._();
  // Celular (.app.mobile)
  static const lateralCel = 18.0;
  static const topoHeaderCel = 58.0 - 44.0; // padding do .hdr menos a área segura típica
  // TV
  static const lateralTv = 40.0;
  static const railLargura = 84.0;
  static const tabbarAltura = 82.0;
  static const gapFileiraCel = 12.0; // .app.mobile .rs gap
  static const gapFileiraTv = 16.0;
  static const gapChip = 8.0;
}

/// Tamanhos de cards.
class VnTam {
  VnTam._();
  static const posterCel = Size(118, 175); // .app.mobile .pcard
  static const posterTv = Size(150, 222); // .pcard
  static const lcardCel = Size(230, 130); // .app.mobile .lcard (largura, altura da arte)
  static const lcardTv = Size(280, 158);
  static const coverflow = Size(200, 296); // .cf .it
  static const coverflowAltura = 340.0; // .cf
  static const coverflowPassoCel = 118.0;
  static const coverflowPassoTv = 170.0;
  static const logoCanal = 46.0; // .chrow .chlogo
  static const epArteCel = Size(120, 70);
  static const epArteTv = Size(170, 96);
  static const iconBtn = 42.0; // .iconbtn
  static const avatar = 36.0;
}

/// Tipografia (Sora no texto, Unbounded nos títulos).
class VnTipo {
  VnTipo._();
  static TextStyle sora(double t, {int peso = 400, Color cor = VnCor.tx, double? altura, double? espacamento}) =>
      TextStyle(
        fontFamily: 'Sora',
        fontSize: t,
        fontWeight: _w(peso),
        fontVariations: [FontVariation('wght', peso.toDouble())],
        color: cor,
        height: altura,
        letterSpacing: espacamento,
      );

  static TextStyle unbounded(double t, {int peso = 700, Color cor = VnCor.tx, double? altura, double? espacamento}) =>
      TextStyle(
        fontFamily: 'Unbounded',
        fontSize: t,
        fontWeight: _w(peso),
        fontVariations: [FontVariation('wght', peso.toDouble())],
        color: cor,
        height: altura,
        letterSpacing: espacamento,
      );

  static FontWeight _w(int p) => FontWeight.values[((p ~/ 100) - 1).clamp(0, 8)];

  // Níveis
  static TextStyle tituloTelaCel() => unbounded(20, peso: 700); // .app.mobile .hdr h1
  static TextStyle tituloTelaTv() => unbounded(26, peso: 700); // .hdr h1
  static TextStyle secaoCel() => sora(15, peso: 600); // .app.mobile .row h3
  static TextStyle secaoTv() => sora(17, peso: 600); // .row h3
  static TextStyle capa() => sora(12.5, cor: VnCor.capa); // .pcard .cap
  static TextStyle cardTitulo() => sora(13, peso: 600); // .lcard .t
  static TextStyle cardSub() => sora(11.5, cor: VnCor.mu); // .lcard .s
  static TextStyle chip({bool ativo = false}) =>
      sora(12.5, peso: ativo ? 600 : 400, cor: ativo ? VnCor.chipOnTx : VnCor.chipTx);
  static TextStyle tag() => sora(11, peso: 600); // .tag
  static TextStyle meta() => sora(12.5, cor: VnCor.meta);
  static TextStyle cfTitulo() => unbounded(20, peso: 700); // .cf-info h3
  static TextStyle cfAno() => sora(11, cor: VnCor.mu);
  static TextStyle heroTv() => unbounded(52, peso: 900, altura: .95, espacamento: -1); // .hero h2
  static TextStyle detalheTv() => unbounded(46, peso: 900, altura: .98); // .det h2
  static TextStyle detalheCel() => unbounded(28, peso: 900, altura: .98);
  static TextStyle eyebrow(Color acc) => sora(11, peso: 700, cor: acc, espacamento: 2.2);
}

/// Sombras.
class VnSombra {
  VnSombra._();
  static const coverflow = [BoxShadow(color: Color(0x99000000), blurRadius: 60, offset: Offset(0, 30))];
  static List<BoxShadow> botaoPri(Color acc) =>
      [BoxShadow(color: acc.withValues(alpha: .45), blurRadius: 30, offset: const Offset(0, 8))];
  /// Brilho do foco só do lado de fora (`box-shadow` do CSS não pinta por baixo).
  static List<BoxShadow> foco(Color acc) => [
    BoxShadow(color: acc.withValues(alpha: .55), blurRadius: 28, blurStyle: BlurStyle.outer),
  ];
  static const preview = [BoxShadow(color: Color(0x80000000), blurRadius: 60, offset: Offset(0, 30))];
}

/// Animações.
class VnAnim {
  VnAnim._();
  static const foco = Duration(milliseconds: 180); // transition .18s
  static const coverflow = Duration(milliseconds: 550); // .55s
  static const curvaCoverflow = Cubic(0.2, 0.8, 0.2, 1);
  static const pontos = Duration(milliseconds: 300);
  static const autoCoverflow = Duration(seconds: 5);
  static const escalaFocoPoster = 1.07; // .app.tv .pcard:focus
  static const escalaFocoLcard = 1.05;
}

/// Matiz estável a partir de um texto (usado na arte gerada e nos logos de canal).
int vnMatiz(String s) {
  var h = 0;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return h % 360;
}
