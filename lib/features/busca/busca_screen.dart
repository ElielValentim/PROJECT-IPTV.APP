import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../data/local/preferences.dart';
import '../../router/rotas.dart';
import '../conteudo/providers.dart';
import '../conteudo/vn_dados.dart';
import '../inicio/inicio_screen.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';
import 'escopo_busca.dart';
import 'voz_busca.dart';

typedef ResultadoBusca = ({List<CanalRow> canais, List<FilmeRow> filmes, List<SerieRow> series});

const _chaveRecentes = 'busca.recentes';

/// `V.search` — busca em canais, filmes e séries ao mesmo tempo (Início) ou
/// só no tipo da aba que abriu ([escopo]).
class BuscaScreen extends ConsumerStatefulWidget {
  const BuscaScreen({super.key, this.escopo = EscopoBusca.geral});
  final EscopoBusca escopo;

  @override
  ConsumerState<BuscaScreen> createState() => _BuscaScreenState();
}

class _BuscaScreenState extends ConsumerState<BuscaScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  ResultadoBusca? _resultado;
  bool _buscando = false;
  Set<String> _favFilmes = {};
  Set<String> _favSeries = {};
  bool _vozDisponivel = false;
  bool _ouvindo = false;

  @override
  void initState() {
    super.initState();
    _conferirVoz();
  }

  Future<void> _conferirVoz() async {
    final ok = await ref.read(motorVozProvider).disponivel();
    if (mounted && ok != _vozDisponivel) setState(() => _vozDisponivel = ok);
  }

  /// Toque no microfone: começa a ouvir (o sistema pede a permissão na 1ª vez)
  /// ou para. O texto reconhecido vai para o campo e a busca roda.
  Future<void> _voz() async {
    final motor = ref.read(motorVozProvider);
    if (_ouvindo) {
      await motor.parar();
      if (mounted) setState(() => _ouvindo = false);
      return;
    }
    setState(() => _ouvindo = true);
    final ok = await motor.ouvir(
      onTexto: (texto, fim) {
        if (!mounted) return;
        if (texto.isNotEmpty) _definir(texto);
        if (fim) {
          setState(() => _ouvindo = false);
          _debounce?.cancel();
          _buscar(texto);
        }
      },
      onParou: () {
        if (mounted && _ouvindo) setState(() => _ouvindo = false);
      },
    );
    if (!ok && mounted) {
      setState(() => _ouvindo = false);
      await _conferirVoz(); // negada de vez: o ícone some
    }
  }

  @override
  void dispose() {
    if (_ouvindo) ref.read(motorVozProvider).parar();
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _mudou(String t) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _buscar(t));
  }

  Future<void> _buscar(String t) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final termo = t.trim();
    if (termo.length < 2) {
      setState(() => _resultado = null);
      return;
    }
    setState(() => _buscando = true);
    final r = await ref.read(catalogoRepositoryProvider).buscar(
      lista.id,
      termo,
      excluirCanais: await ref.read(categoriasOcultasProvider(TipoConteudo.aoVivo).future),
      excluirFilmes: await ref.read(categoriasOcultasProvider(TipoConteudo.filme).future),
      excluirSeries: await ref.read(categoriasOcultasProvider(TipoConteudo.serie).future),
      canais: widget.escopo.incluiCanais,
      filmes: widget.escopo.incluiFilmes,
      series: widget.escopo.incluiSeries,
    );
    final repo = ref.read(catalogoRepositoryProvider);
    final favF = (await repo.favoritos(lista.id, 'filme')).toSet();
    final favS = (await repo.favoritos(lista.id, 'serie')).toSet();
    if (!mounted || _ctrl.text.trim() != termo) return;
    setState(() {
      _favFilmes = favF;
      _favSeries = favS;
      _resultado = r;
      _buscando = false;
    });
  }

  /// Buscas recentes separadas por escopo (em Filmes, só o que se buscou em Filmes).
  String get _chave => widget.escopo == EscopoBusca.geral ? _chaveRecentes : '$_chaveRecentes.${widget.escopo.name}';

  void _guardarTermo() {
    final t = _ctrl.text.trim();
    if (t.length < 2) return;
    final p = ref.read(sharedPrefsProvider);
    final l = [t, ...(p.getStringList(_chave) ?? const <String>[]).where((x) => x.toLowerCase() != t.toLowerCase())];
    p.setStringList(_chave, l.take(6).toList());
  }

  Future<void> _favoritar(String tipo, String id) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final fav = await ref.read(catalogoRepositoryProvider).alternarFavorito(lista.id, tipo, id);
    if (!mounted) return;
    final c = tipo == 'filme' ? _favFilmes : _favSeries;
    setState(() => fav ? c.add(id) : c.remove(id));
  }

  void _definir(String t) {
    _ctrl.text = t;
    _ctrl.selection = TextSelection.collapsed(offset: t.length);
    _mudou(t);
  }

  @override
  Widget build(BuildContext context) {
    final tv = ref.watch(isTvProvider);
    final inicio = ref.watch(dadosInicioProvider).value;
    final escopo = widget.escopo;
    final recentes = ref.read(sharedPrefsProvider).getStringList(_chave) ?? const <String>[];
    final categorias = switch (escopo) {
      EscopoBusca.filmes => inicio?.categoriasFilmes.values ?? const <String>[],
      EscopoBusca.series => inicio?.categoriasSeries.values ?? const <String>[],
      _ => [for (final (_, nome) in inicio?.categoriasAoVivo ?? <(String, String)>[]) nome],
    };
    final sugestoes = recentes.isNotEmpty ? recentes : categorias.take(6).toList();
    return BuscaView(
      tv: tv,
      escopo: escopo,
      vozDisponivel: _vozDisponivel,
      ouvindo: _ouvindo,
      onVoz: _voz,
      controller: _ctrl,
      resultado: _resultado,
      buscando: _buscando,
      favFilmes: _favFilmes,
      favSeries: _favSeries,
      onFavoritarFilme: (f) => _favoritar('filme', f.extId),
      onFavoritarSerie: (s) => _favoritar('serie', s.extId),
      populares: sugestoes,
      tituloPopulares: recentes.isNotEmpty ? 'Buscas recentes' : 'Buscas populares',
      aoVivo: escopo.incluiCanais ? inicio?.aoVivo ?? const [] : const [],
      agora: inicio?.agora ?? const {},
      onMudou: _mudou,
      onBuscar: _buscar,
      onPopular: _definir,
      onPerfil: () => context.go(Rotas.config),
      onCanal: (c) {
        _guardarTermo();
        abrirCanal(context, ref, c);
      },
      onFilme: (f) {
        _guardarTermo();
        vnAbrirFilme(context, f.extId);
      },
      onSerie: (s) {
        _guardarTermo();
        vnAbrirSerie(context, s.extId);
      },
    );
  }
}

/// Parte visual da Busca (sem provedores) — usada também nas capturas.
class BuscaView extends StatelessWidget {
  const BuscaView({
    super.key,
    required this.controller,
    this.tv = false,
    this.escopo = EscopoBusca.geral,
    this.vozDisponivel = false,
    this.ouvindo = false,
    this.onVoz,
    this.resultado,
    this.buscando = false,
    this.favFilmes = const {},
    this.favSeries = const {},
    this.onFavoritarFilme,
    this.onFavoritarSerie,
    this.populares = const [],
    this.tituloPopulares = 'Buscas populares',
    this.aoVivo = const [],
    this.agora = const {},
    this.agoraRef,
    this.onMudou,
    this.onBuscar,
    this.onPopular,
    this.onPerfil,
    this.onCanal,
    this.onFilme,
    this.onSerie,
  });

  final TextEditingController controller;
  final bool tv;
  final EscopoBusca escopo;

  /// O ícone do microfone só aparece quando o reconhecimento de voz funciona.
  final bool vozDisponivel;
  final bool ouvindo;
  final VoidCallback? onVoz;
  final ResultadoBusca? resultado;
  final bool buscando;
  final Set<String> favFilmes;
  final Set<String> favSeries;
  final ValueChanged<FilmeRow>? onFavoritarFilme;
  final ValueChanged<SerieRow>? onFavoritarSerie;
  final List<String> populares;
  final String tituloPopulares;
  final List<CanalRow> aoVivo;
  final Map<String, ProgramaEpg> agora;
  final DateTime? agoraRef;
  final ValueChanged<String>? onMudou;
  final ValueChanged<String>? onBuscar;
  final ValueChanged<String>? onPopular;
  final VoidCallback? onPerfil;
  final ValueChanged<CanalRow>? onCanal;
  final ValueChanged<FilmeRow>? onFilme;
  final ValueChanged<SerieRow>? onSerie;

  Widget _h4(String t) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 10),
    child: Text(t.toUpperCase(), style: VnTipo.sora(13, peso: 500, cor: VnCor.mu, espacamento: .8)),
  );

  Widget _fileira(int n, double altura, IndexedWidgetBuilder b) => SizedBox(
    height: altura + 24,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 18),
      itemCount: n,
      separatorBuilder: (_, _) => SizedBox(width: tv ? VnEsp.gapFileiraTv : VnEsp.gapFileiraCel),
      itemBuilder: b,
    ),
  );

  List<Widget> _resultados() {
    final r = resultado;
    final termo = controller.text.trim();
    if (r == null) {
      return [
        if (populares.isNotEmpty) ...[
          _h4(tituloPopulares),
          Wrap(
            spacing: VnEsp.gapChip,
            runSpacing: VnEsp.gapChip,
            children: [for (final p in populares) VnChip(texto: p, onTap: () => onPopular?.call(p))],
          ),
          const SizedBox(height: 22),
        ],
        if (aoVivo.isNotEmpty) ...[
          _h4('Ao vivo agora'),
          _fileira(aoVivo.length, vnAlturaLcard(tv: tv), (_, i) {
            final c = aoVivo[i];
            return vnCartaoAoVivo(c, c.epgChave == null ? null : agora[c.epgChave], tv: tv, agoraRef: agoraRef, onTap: () => onCanal?.call(c));
          }),
        ],
      ];
    }
    if (r.canais.isEmpty && r.filmes.isEmpty && r.series.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(30),
          child: Text('Nada encontrado para "$termo".', textAlign: TextAlign.center, style: VnTipo.sora(14, cor: VnCor.mu)),
        ),
      ];
    }
    final larguraPoster = tv ? VnTam.posterTv.width : VnTam.posterCel.width;
    // A legenda em Sora 12,5 ocupa ~20 px (não 18): folga para não estourar.
    final alturaPoster = vnAlturaPoster(tv: tv) + 4;
    return [
      if (r.canais.isNotEmpty) ...[
        _h4('Canais · ${r.canais.length}'),
        for (final c in r.canais.take(tv ? 6 : 8))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: VnLinhaCanal(nome: c.nome, numero: c.numero, logo: c.logo, programa: agora[c.epgChave]?.titulo, onTap: () => onCanal?.call(c)),
          ),
        const SizedBox(height: 12),
      ],
      if (r.filmes.isNotEmpty) ...[
        _h4('Filmes · ${r.filmes.length}'),
        _fileira(r.filmes.length, alturaPoster, (_, i) {
          final f = r.filmes[i];
          return VnPosterCard(
            titulo: f.nome,
            capa: f.capa,
            rotulo: 'Filme',
            tv: tv,
            largura: larguraPoster,
            favorito: favFilmes.contains(f.extId),
            onFavoritar: onFavoritarFilme == null ? null : () => onFavoritarFilme!(f),
            onTap: () => onFilme?.call(f),
          );
        }),
      ],
      if (r.series.isNotEmpty) ...[
        _h4('Séries · ${r.series.length}'),
        _fileira(r.series.length, alturaPoster, (_, i) {
          final s = r.series[i];
          return VnPosterCard(
            titulo: s.nome,
            capa: s.capa,
            rotulo: 'Série',
            tv: tv,
            largura: larguraPoster,
            favorito: favSeries.contains(s.extId),
            onFavoritar: onFavoritarSerie == null ? null : () => onFavoritarSerie!(s),
            onTap: () => onSerie?.call(s),
          );
        }),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!tv) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 30),
        children: [
          VnHeader(titulo: 'Buscar', onPerfil: onPerfil),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: VnEsp.lateralCel),
            child: _CaixaBusca(
              controller: controller,
              dica: escopo.dica,
              buscando: buscando,
              voz: vozDisponivel,
              ouvindo: ouvindo,
              onVoz: onVoz,
              onMudou: onMudou,
              onBuscar: onBuscar,
              editavel: true,
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: VnEsp.lateralCel),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _resultados()),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const VnHeader(titulo: 'Buscar', tv: true),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(VnEsp.lateralTv, 0, VnEsp.lateralTv, 30),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 400,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _CaixaBusca(
                        controller: controller,
                        dica: escopo.dica,
                        buscando: buscando,
                        voz: vozDisponivel,
                        ouvindo: ouvindo,
                        onVoz: onVoz,
                        onMudou: onMudou,
                        onBuscar: onBuscar,
                        editavel: false,
                      ),
                      const SizedBox(height: 16),
                      _TecladoTv(controller: controller, onMudou: onMudou),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(child: ListView(children: _resultados())),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// `.s-box` — caixa de busca (no celular, campo de texto; na TV, só exibe o
/// texto digitado no teclado da tela, com o cursor piscando).
class _CaixaBusca extends StatelessWidget {
  const _CaixaBusca({
    required this.controller,
    required this.editavel,
    this.dica = 'Canais, filmes, séries…',
    this.buscando = false,
    this.voz = false,
    this.ouvindo = false,
    this.onVoz,
    this.onMudou,
    this.onBuscar,
  });
  final TextEditingController controller;
  final String dica;
  final bool voz;
  final bool ouvindo;
  final VoidCallback? onVoz;
  final bool editavel;
  final bool buscando;
  final ValueChanged<String>? onMudou;
  final ValueChanged<String>? onBuscar;

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VnCor.linha),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 20, color: VnCor.tx),
          const SizedBox(width: 12),
          Expanded(
            child: editavel
                ? TextField(
                    controller: controller,
                    autofocus: false,
                    onChanged: onMudou,
                    onSubmitted: onBuscar,
                    textInputAction: TextInputAction.search,
                    style: VnTipo.sora(16),
                    cursorColor: acc,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintText: dica,
                      hintStyle: VnTipo.sora(16, cor: const Color(0xFF6F6989)),
                    ),
                  )
                : ValueListenableBuilder(
                    valueListenable: controller,
                    builder: (_, v, _) => Row(
                      children: [
                        Flexible(
                          child: Text(
                            v.text.isEmpty ? 'Digite com o controle…' : v.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VnTipo.sora(16, cor: v.text.isEmpty ? const Color(0xFF6F6989) : VnCor.tx),
                          ),
                        ),
                        const SizedBox(width: 4),
                        // `.s-box .caret{animation:pulse 1s infinite}`
                        VnPulso(duracao: VnAnim.pulsoCursor, child: Container(width: 2, height: 22, color: acc)),
                      ],
                    ),
                  ),
          ),
          // Ouvindo: cor de destaque e o `pulse` do protótipo (1 s).
          if (voz && ouvindo)
            _BotaoMic(onTap: onVoz, child: VnPulso(duracao: VnAnim.pulsoCursor, child: Icon(Icons.mic_rounded, size: 20, color: acc)))
          else if (buscando)
            const VnGiro(tamanho: 18, espessura: 2)
          else if (voz)
            _BotaoMic(onTap: onVoz, child: const Icon(Icons.mic_none_rounded, size: 20, color: VnCor.tx)),
        ],
      ),
    );
  }
}

/// Ícone `mic` da caixa: toque (celular) ou OK do controle (TV, com o anel de foco).
class _BotaoMic extends StatelessWidget {
  const _BotaoMic({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Buscar por voz',
        child: VnFoco(raio: 10, onTap: onTap, child: child),
      );
}

/// `.kb` — teclado na tela para o controle remoto (7 colunas).
class _TecladoTv extends StatelessWidget {
  const _TecladoTv({required this.controller, this.onMudou});
  final TextEditingController controller;
  final ValueChanged<String>? onMudou;

  void _tecla(String k) {
    var t = controller.text;
    if (k == '⌫') {
      if (t.isNotEmpty) t = t.substring(0, t.length - 1);
    } else if (k == 'CLR') {
      t = '';
    } else {
      t += k;
    }
    controller.text = t;
    onMudou?.call(t);
  }

  @override
  Widget build(BuildContext context) {
    const teclas = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890';
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 7.0;
        final w = (c.maxWidth - gap * 6) / 7;
        Widget botao(String rotulo, String valor, int colunas, {Widget? icone, bool autofocus = false}) => SizedBox(
          width: w * colunas + gap * (colunas - 1),
          height: 46,
          child: VnFoco(
            raio: 11,
            autofocus: autofocus,
            onTap: () => _tecla(valor),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0x0FFFFFFF), borderRadius: BorderRadius.circular(11)),
              child: icone ?? Text(rotulo, style: VnTipo.sora(colunas > 1 ? 12 : 15, peso: 600)),
            ),
          ),
        );
        return FocusTraversalGroup(
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (var i = 0; i < teclas.length; i++) botao(teclas[i], teclas[i], 1, autofocus: i == 0),
              botao('ESPAÇO', ' ', 2),
              botao('', '⌫', 2, icone: const Icon(Icons.backspace_outlined, size: 18, color: VnCor.tx)),
              botao('LIMPAR', 'CLR', 3),
            ],
          ),
        );
      },
    );
  }
}
