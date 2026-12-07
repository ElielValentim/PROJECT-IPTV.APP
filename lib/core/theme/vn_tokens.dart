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

  /// `--brand:linear-gradient(90deg,#ff4fd8,#8b5cf6 38%,#22d3ee 70%,#ffb020)`.
  static const brand = LinearGradient(colors: marca, stops: [0, .38, .70, 1]);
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

/// Animações do protótipo (CSS `transition`/`animation` e os tempos do JS).
/// Cada item tem **duração + curva**; nenhuma tela usa número solto.
/// Curvas: `ease` → [Curves.ease] (também quando o CSS não diz a curva),
/// `ease-in-out` → [Curves.easeInOut], `cubic-bezier(.2,.8,.2,1)` → [curvaMarca].
class VnAnim {
  VnAnim._();

  /// `cubic-bezier(.2,.8,.2,1)`.
  static const curvaMarca = Cubic(0.2, 0.8, 0.2, 1);
  static const ease = Curves.ease;
  static const easeInOut = Curves.easeInOut;

  // 1 · foco (`.app [data-f]{transition:transform .18s ease,box-shadow .18s ease,background .18s}`)
  static const foco = Duration(milliseconds: 180);
  static const curvaFoco = Curves.ease;

  /// `.app.tv .pcard:focus{transform:scale(1.07)}` / `.lcard:focus{scale(1.05)}` / `.prof .p:focus{scale(1.08)}`.
  static const escalaFocoPoster = 1.07;
  static const escalaFocoLcard = 1.05;
  static const escalaFocoPerfil = 1.08;

  // 2 · carrossel 3D (`.cf .it{transition:transform .55s cubic-bezier(.2,.8,.2,1),opacity .5s,filter .5s}`)
  static const coverflow = Duration(milliseconds: 550);
  static const curvaCoverflow = curvaMarca;
  static const coverflowOpacidade = Duration(milliseconds: 500); // opacity .5s / filter .5s (ease)

  /// `setInterval(…,4500)`: avança sozinho, exceto com foco ou o dedo em cima.
  static const autoCoverflow = Duration(milliseconds: 4500);

  /// Deslizar mais de 30 px troca o cartão.
  static const deslizeCoverflow = 30.0;

  // 3 · pontinhos (`.cf-nav i`, `.hero .dots i{transition:.3s}`)
  static const pontos = Duration(milliseconds: 300);

  // 4 · destaque da TV (`setInterval(…,6000)`, `opacity .5s`, troca aos 450 ms)
  static const destaqueTv = Duration(milliseconds: 6000);
  static const destaqueFade = Duration(milliseconds: 500);
  static const destaqueTroca = Duration(milliseconds: 450);

  // 5 e 6 · vídeo simulado (`.fakevid .art` kb 18s / `.fakevid .shine` sh 7s, ease-in-out infinite alternate)
  static const kenBurns = Duration(seconds: 18);
  static const brilho = Duration(seconds: 7);

  // 7 e 8 · abertura (`pop 1.2s cubic-bezier(.2,.8,.2,1) both`, `ld 1.1s ease-in-out infinite`)
  static const splashPop = Duration(milliseconds: 1200);
  static const splashBarra = Duration(milliseconds: 1100);

  /// `setTimeout(()=>go('login'),2400)`.
  static const splashTotal = Duration(milliseconds: 2400);

  // 9 e 10 · piscar (`pulse`: 50% {opacity:.25})
  static const pulsoAoVivo = Duration(milliseconds: 1200);
  static const pulsoCursor = Duration(milliseconds: 1000);

  // 11 · aviso (`.toast{transition:.3s}`; some após 1900 ms + .3 s = 2 s na tela)
  static const toast = Duration(milliseconds: 300);
  static const toastNaTela = Duration(milliseconds: 1900);

  // 12 · dica do menu (`.rail .tip{transition:.15s}`)
  static const dicaMenu = Duration(milliseconds: 150);

  // 14 · chave (`.tg{transition:.2s}`)
  static const chave = Duration(milliseconds: 200);

  // 15 · gaveta (`.drawer{transition:transform .3s}`)
  static const gaveta = Duration(milliseconds: 300);

  // 16 · controles do player (`.osd{transition:opacity .35s}`; somem após 4000 ms)
  static const osd = Duration(milliseconds: 350);
  static const osdOcioso = Duration(milliseconds: 4000);

  // 17 · troca de canal (`.zap{transition:.3s}`; fica 2200 ms)
  static const zap = Duration(milliseconds: 300);
  static const zapNaTela = Duration(milliseconds: 2200);

  // 18–20 · entrada da direita (`din`: from translateX(40px) opacity 0)
  static const dinPular = Duration(milliseconds: 300); // .p-skip
  static const dinProximo = Duration(milliseconds: 350); // .p-next
  static const dinPos = Duration(milliseconds: 400); // .p-post
  static const dinDeslocamento = 40.0;

  // 21 · vídeo encolhe na tela pós (`transition:all .6s cubic-bezier(.2,.8,.2,1)`)
  static const posEncolher = Duration(milliseconds: 600);

  // 23 · carregando (`spin .9s linear infinite`; o aviso fica 1100 ms)
  static const giro = Duration(milliseconds: 900);
  static const carregandoTitulo = Duration(milliseconds: 1100);

  // 24 · ±10 s (`.p-rip{animation:pop .3s}`; some após 700 ms)
  static const ripple = Duration(milliseconds: 300);
  static const rippleNaTela = Duration(milliseconds: 700);

  // 25 · balão do tempo (`.p-tip{transition:opacity .15s}`)
  static const balaoTempo = Duration(milliseconds: 150);

  // 26 · barras de progresso da TV (`.tv-bar i{transition:width .3s}`)
  static const barraTv = Duration(milliseconds: 300);

  // 27 · passos de "Preparando" (`.step{transition:.3s}`)
  static const passo = Duration(milliseconds: 300);

  /// Barra geral de "Preparando" (`#ldb{transition:width .4s}`).
  static const barraPreparando = Duration(milliseconds: 400);

  /// Animação nenhuma (troca de tela: `go()` só redesenha).
  static const nenhuma = Duration.zero;
}

/// Matiz estável a partir de um texto (usado na arte gerada e nos logos de canal).
int vnMatiz(String s) {
  var h = 0;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return h % 360;
}
