import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/tv/entrada_windows.dart';
import '../../core/tv/voltar_desktop.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/busca/filtros_busca.dart';
import '../../data/busca/indice_busca.dart';
import '../../data/busca/motor_busca.dart';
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

/// Filtros que a lista ativa tem nesta busca, sem as categorias bloqueadas (APP-19).
final filtrosBuscaProvider = FutureProvider.autoDispose.family<CategoriasDosFiltros, EscopoBusca>((ref, escopo) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(versaoCatalogoProvider);
  if (lista == null || escopo == EscopoBusca.canais) return const {};
  final tipos = {if (escopo.incluiFilmes) 1: TipoConteudo.filme, if (escopo.incluiSeries) 2: TipoConteudo.serie};
  final ocultas = {for (final e in tipos.entries) e.key: ref.watch(categoriasOcultasProvider(e.value).future)};
  final repo = ref.watch(catalogoRepositoryProvider);
  final porTipo = <int, List<(String, String)>>{};
  for (final e in tipos.entries) {
    final fora = await ocultas[e.key]!;
    porTipo[e.key] = [for (final c in await repo.categorias(lista.id, e.value)) if (!fora.contains(c.extId)) (c.extId, c.nome)];
  }
  return filtrosDasCategorias(porTipo);
});

/// Nome do foco do campo no Windows.
const rotuloCampoBusca = 'campo da busca';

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
  int _pedido = 0;
  ResultadoBusca? _resultado;
  Set<int> _exatos = const {};
  List<String> _sugestoes = const [];
  String? _quisDizer;
  bool _falhou = false;

  // Filtro ativo e o conteúdo dele: os ids todos, os pôsteres aos poucos.
  static const _pagina = 60;
  FiltroBusca? _filtro;
  Map<int, List<String>> _ids = const {};
  final _lidos = <int, int>{};
  bool _grade = false;
  bool _lendoMais = false;
  final _nosFiltros = {for (final f in FiltroBusca.values) f: FocusNode(debugLabel: 'filtro ${f.nome}')};
  final _rolagem = ScrollController();
  final _noTela = FocusNode(debugLabel: 'busca', canRequestFocus: false, skipTraversal: true);
  final _noResultados = FocusNode(debugLabel: 'resultados da busca', canRequestFocus: false, skipTraversal: true);
  bool _buscando = false;
  Set<String> _favFilmes = {};
  Set<String> _favSeries = {};
  bool _vozDisponivel = false;
  bool _ouvindo = false;

  @override
  void initState() {
    super.initState();
    _conferirVoz();
    _adiantar();
  }

  /// Prepara os nomes ao abrir a busca, para a primeira letra já responder.
  void _adiantar() {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final repo = ref.read(catalogoRepositoryProvider);
    ref
        .read(motorBuscaProvider)
        .preparar('${lista.id}|${ref.read(versaoCatalogoProvider)}', () => repo.nomesParaBusca(lista.id))
        .ignore(); // se falhar, a primeira letra tenta de novo e avisa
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
    _noTela.dispose();
    _noResultados.dispose();
    for (final n in _nosFiltros.values) {
      n.dispose();
    }
    _rolagem.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _mudou(String t) => _procurar(t);

  void _buscar(String t) => _procurar(t, espera: Duration.zero);

  /// Liga, troca ou (com `null`) desliga o filtro. O texto digitado fica.
  /// [focar]: leva o foco aos resultados (o botão que foi acionado some da tela).
  void _filtrar(FiltroBusca? f, {bool focar = false}) {
    setState(() {
      _filtro = f;
      _sugestoes = const [];
      _quisDizer = null;
      if (f != null) _resultado = null;
    });
    if (_rolagem.hasClients) _rolagem.jumpTo(0);
    if (!ref.read(isTvProvider)) FocusManager.instance.primaryFocus?.unfocus(); // recolhe o teclado do celular
    _procurar(_ctrl.text, espera: Duration.zero, escolha: focar);
  }

  void _tocarFiltro(FiltroBusca f) {
    _filtrar(f == _filtro ? null : f);
    // Como nas sugestões: no Windows, o campo continua pronto para digitar.
    if (entradaWindows) _focarCampo();
  }

  /// Windows: volta ao campo com o cursor no fim. Ao ganhar o foco, ele seleciona
  /// tudo, e a próxima letra apagaria o texto que o filtro mantém.
  void _focarCampo() {
    _focarDepoisDaEscolha();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  /// Voltar (TV) e Esc (Windows): primeiro desliga o filtro.
  void _voltarDoFiltro() {
    final f = _filtro;
    if (f == null) return;
    _filtrar(null);
    if (entradaWindows) return _focarCampo();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nosFiltros[f]!.requestFocus();
    });
  }

  /// A cada letra: sugestões na hora e, depois de uma pausa curta, os resultados.
  /// Uma busca nova descarta a anterior ([_pedido] e o `MotorBusca`).
  Future<void> _procurar(String t, {Duration espera = const Duration(milliseconds: 300), bool escolha = false}) async {
    final pedido = ++_pedido;
    _debounce?.cancel();
    final termo = t.trim();
    final lista = ref.read(listaAtivaProvider);
    final filtro = _filtro;
    if (lista == null || (termo.isEmpty && filtro == null)) {
      setState(() {
        _resultado = null;
        _sugestoes = const [];
        _quisDizer = null;
        _buscando = _falhou = false;
      });
      return;
    }
    setState(() {
      _buscando = true;
      if (termo.length < 2 && filtro == null) _resultado = null;
    });
    final repo = ref.read(catalogoRepositoryProvider);
    final motor = ref.read(motorBuscaProvider);
    final e = widget.escopo;
    try {
      await motor.preparar('${lista.id}|${ref.read(versaoCatalogoProvider)}', () => repo.nomesParaBusca(lista.id));
      if (!mounted || pedido != _pedido) return;
      final r = await motor.buscar(ConsultaBusca(
        termo,
        categorias: filtro == null ? null : ref.read(filtrosBuscaProvider(e)).value?[filtro] ?? const {},
        tipos: {if (e.incluiCanais && filtro == null) 0, if (e.incluiFilmes) 1, if (e.incluiSeries) 2},
        ocultas: {
          0: await ref.read(categoriasOcultasProvider(TipoConteudo.aoVivo).future),
          1: await ref.read(categoriasOcultasProvider(TipoConteudo.filme).future),
          2: await ref.read(categoriasOcultasProvider(TipoConteudo.serie).future),
        },
      ));
      if (!mounted || pedido != _pedido || r == null) return;
      if (termo.length < 2 && filtro == null) {
        setState(() {
          _sugestoes = r.sugestoes;
          _quisDizer = null;
          _buscando = _falhou = false;
        });
        return;
      }
      // Escolheu uma sugestão: elas ficam até os resultados chegarem (e não voltam).
      if (!escolha) setState(() => _sugestoes = r.sugestoes);
      if (espera > Duration.zero) {
        _debounce = Timer(espera, () => _mostrar(r, lista.id, pedido, escolha));
      } else {
        await _mostrar(r, lista.id, pedido, escolha);
      }
    } catch (_) {
      _naoDeu(pedido);
    }
  }

  void _naoDeu(int pedido) {
    if (!mounted || pedido != _pedido) return;
    setState(() {
      _resultado = null;
      _sugestoes = const [];
      _quisDizer = null;
      _buscando = false;
      _falhou = true;
    });
  }

  Future<void> _mostrar(RespostaBusca r, String listaId, int pedido, bool escolha) async {
    try {
      final repo = ref.read(catalogoRepositoryProvider);
      final canais = _naOrdem(r.ids[0], await repo.canaisPorIds(listaId, r.ids[0] ?? const []), (c) => c.extId);
      final filmes = await _lerFilmes(repo, listaId, r.ids[1], 0);
      final series = await _lerSeries(repo, listaId, r.ids[2], 0);
      final favF = (await repo.favoritos(listaId, 'filme')).toSet();
      final favS = (await repo.favoritos(listaId, 'serie')).toSet();
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _favFilmes = favF;
        _favSeries = favS;
        _resultado = (canais: canais, filmes: filmes, series: series);
        _ids = r.ids;
        _lidos
          ..clear()
          ..addAll({1: _pagina, 2: _pagina});
        _grade = _filtro != null && _ctrl.text.trim().isEmpty && widget.escopo != EscopoBusca.geral;
        _exatos = r.exatos;
        _quisDizer = r.quisDizer;
        if (escolha) _sugestoes = const [];
        _buscando = _falhou = false;
      });
      if (escolha) _focarDepoisDaEscolha();
    } catch (_) {
      _naoDeu(pedido);
    }
  }

  Future<List<FilmeRow>> _lerFilmes(CatalogoRepository repo, String lista, List<String>? ids, int de) async {
    final parte = (ids ?? const <String>[]).skip(de).take(_pagina).toList();
    return _naOrdem(parte, await repo.filmesPorIds(lista, parte), (f) => f.extId);
  }

  Future<List<SerieRow>> _lerSeries(CatalogoRepository repo, String lista, List<String>? ids, int de) async {
    final parte = (ids ?? const <String>[]).skip(de).take(_pagina).toList();
    return _naOrdem(parte, await repo.seriesPorIds(lista, parte), (s) => s.extId);
  }

  /// Próximos pôsteres, quando os últimos carregados aparecem.
  Future<void> _carregarMais(int tipo) async {
    if (!mounted) return;
    final lista = ref.read(listaAtivaProvider);
    final de = _lidos[tipo] ?? 0;
    final ids = _ids;
    if (_lendoMais || lista == null || _resultado == null || de >= (ids[tipo]?.length ?? 0)) return;
    _lendoMais = true;
    try {
      final repo = ref.read(catalogoRepositoryProvider);
      final filmes = tipo == 1 ? await _lerFilmes(repo, lista.id, ids[1], de) : const <FilmeRow>[];
      final series = tipo == 2 ? await _lerSeries(repo, lista.id, ids[2], de) : const <SerieRow>[];
      final r = _resultado;
      if (!mounted || r == null || !identical(ids, _ids)) return;
      setState(() {
        _lidos[tipo] = de + _pagina;
        _resultado = (canais: r.canais, filmes: [...r.filmes, ...filmes], series: [...r.series, ...series]);
      });
    } catch (_) {
      // Fica o que já está na tela; ao rolar de novo, tenta outra vez.
    } finally {
      _lendoMais = false;
    }
  }

  static List<T> _naOrdem<T>(List<String>? ids, List<T> itens, String Function(T) id) {
    final m = {for (final x in itens) id(x): x};
    return [for (final i in ids ?? const <String>[]) ?m.remove(i)];
  }

  /// Sugestão, busca recente ou "Você quis dizer": preenche e mostra os resultados.
  void _escolher(String t) {
    _ctrl.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    if (!ref.read(isTvProvider)) FocusManager.instance.primaryFocus?.unfocus(); // recolhe o teclado do celular
    _procurar(t, espera: Duration.zero, escolha: true);
  }

  /// O item escolhido sai da tela; sem isto o controle ficaria sem foco.
  /// TV: vai para o primeiro resultado. Windows: volta para o campo.
  void _focarDepoisDaEscolha() {
    if (!ref.read(isTvProvider)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final alvo = entradaWindows
          ? _noTela.descendants.whereType<_NoCampo>().firstOrNull
          : _noResultados.traversalDescendants.where((n) => n.canRequestFocus && !n.skipTraversal).firstOrNull ??
                _nosFiltros.values.where((n) => n.context != null).firstOrNull;
      alvo?.requestFocus();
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
    _ctrl.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    _mudou(t);
  }

  @override
  Widget build(BuildContext context) {
    final tv = ref.watch(isTvProvider);
    final inicio = ref.watch(dadosInicioProvider).value;
    final escopo = widget.escopo;
    final recentes = ref.read(sharedPrefsProvider).getStringList(_chave) ?? const <String>[];
    // Ao vivo continua com as categorias como texto; nas outras, são os filtros.
    final categorias = escopo == EscopoBusca.canais
        ? [for (final (_, nome) in inicio?.categoriasAoVivo ?? <(String, String)>[]) nome]
        : const <String>[];
    final populares = recentes.isNotEmpty ? recentes : categorias.take(6).toList();
    final filtros = ref.watch(filtrosBuscaProvider(escopo)).value?.keys.toList() ?? const <FiltroBusca>[];
    // Lista atualizada ou categoria bloqueada com o filtro ligado.
    ref.listen(filtrosBuscaProvider(escopo), (_, n) {
      final f = _filtro;
      if (f != null && n.hasValue && !n.isLoading) _filtrar(n.value!.containsKey(f) ? f : null);
    });
    final tela = BuscaView(
      tv: tv,
      teclasNaTela: ref.watch(settingsProvider.select((s) => s.teclasNaBusca)),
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
      populares: populares,
      filtros: filtros,
      filtro: _filtro,
      nosFiltros: _nosFiltros,
      onFiltro: _tocarFiltro,
      onSemFiltro: () {
        _filtrar(null, focar: !entradaWindows);
        if (entradaWindows) _focarCampo();
      },
      grade: _grade,
      totais: _filtro == null ? const {} : {for (final e in _ids.entries) e.key: e.value.length},
      onMais: _carregarMais,
      rolagem: _rolagem,
      sugestoes: _sugestoes,
      quisDizer: _quisDizer,
      exatos: _exatos,
      falhou: _falhou,
      noResultados: _noResultados,
      tituloPopulares: recentes.isNotEmpty ? 'Buscas recentes' : 'Buscas populares',
      aoVivo: escopo.incluiCanais ? inicio?.aoVivo ?? const [] : const [],
      agora: inicio?.agora ?? const {},
      onMudou: _mudou,
      onBuscar: _buscar,
      onPopular: _escolher,
      onSugestao: _escolher,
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
    return PopScope(
      canPop: !tv || _filtro == null,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _voltarDoFiltro();
      },
      child: Focus(focusNode: _noTela, child: tela),
    );
  }
}

/// Parte visual da Busca (sem provedores) — usada também nas capturas.
class BuscaView extends StatelessWidget {
  const BuscaView({
    super.key,
    required this.controller,
    this.tv = false,
    this.teclasNaTela = false,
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
    this.filtros = const [],
    this.filtro,
    this.nosFiltros = const {},
    this.onFiltro,
    this.onSemFiltro,
    this.grade = false,
    this.totais = const {},
    this.onMais,
    this.rolagem,
    this.aoVivo = const [],
    this.agora = const {},
    this.agoraRef,
    this.onMudou,
    this.onBuscar,
    this.onPopular,
    this.sugestoes = const [],
    this.quisDizer,
    this.exatos,
    this.falhou = false,
    this.noResultados,
    this.onSugestao,
    this.onPerfil,
    this.onCanal,
    this.onFilme,
    this.onSerie,
  });

  final TextEditingController controller;
  final bool tv;

  /// Só conta no Windows (na TV as teclas aparecem sempre).
  final bool teclasNaTela;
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

  /// Filtros das "Buscas populares" (APP-19) e o que está ligado.
  final List<FiltroBusca> filtros;
  final FiltroBusca? filtro;
  final Map<FiltroBusca, FocusNode> nosFiltros;
  final ValueChanged<FiltroBusca>? onFiltro;
  final VoidCallback? onSemFiltro;

  /// Todo o conteúdo do filtro em grade (abas Filmes e Séries, sem texto).
  final bool grade;

  /// Quantos itens há por tipo; [onMais] pede os próximos pôsteres.
  final Map<int, int> totais;
  final ValueChanged<int>? onMais;
  final ScrollController? rolagem;
  final List<CanalRow> aoVivo;
  final Map<String, ProgramaEpg> agora;
  final DateTime? agoraRef;
  final ValueChanged<String>? onMudou;
  final ValueChanged<String>? onBuscar;
  final ValueChanged<String>? onPopular;

  /// Títulos sugeridos enquanto digita (APP-18, fora do protótipo).
  final List<String> sugestoes;

  /// Nome mais parecido, quando nada bate sem erro de digitação.
  final String? quisDizer;

  /// Tipos (0 canal, 1 filme, 2 série) com resultado sem erro; os outros vão para o fim.
  final Set<int>? exatos;
  final bool falhou;
  final FocusNode? noResultados;
  final ValueChanged<String>? onSugestao;
  final VoidCallback? onPerfil;
  final ValueChanged<CanalRow>? onCanal;
  final ValueChanged<FilmeRow>? onFilme;
  final ValueChanged<SerieRow>? onSerie;

  Widget _h4(String t) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 10),
    child: Text(t.toUpperCase(), style: VnTipo.sora(13, peso: 500, cor: VnCor.mu, espacamento: .8)),
  );

  String get _dica => filtro == null ? escopo.dica : escopo.dicaFiltro(filtro!.nome);

  /// Perto do último pôster carregado: pede mais, depois deste quadro.
  void _pedirMais(int tipo) => WidgetsBinding.instance.addPostFrameCallback((_) => onMais?.call(tipo));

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

  /// Sugestões e resultados. Só os resultados ficam no nó que recebe o foco depois da escolha.
  List<Widget> _resultados(BuildContext context) {
    final sugeridas = [for (final s in sugestoes) if (s != quisDizer) s];
    return [
      if (filtros.isNotEmpty) ...[
        _h4('Buscas populares'),
        Wrap(
          spacing: VnEsp.gapChip,
          runSpacing: VnEsp.gapChip,
          children: [
            for (final f in filtros)
              _ChipFiltro(key: ValueKey(f), filtro: f, ativo: f == filtro, foco: nosFiltros[f], onTap: () => onFiltro?.call(f)),
          ],
        ),
        const SizedBox(height: 22),
      ],
      if (quisDizer != null) ...[_QuisDizer(nome: quisDizer!, onTap: () => onSugestao?.call(quisDizer!)), const SizedBox(height: 18)],
      if (sugeridas.isNotEmpty) ...[
        _h4('Sugestões'),
        Wrap(
          spacing: VnEsp.gapChip,
          runSpacing: VnEsp.gapChip,
          children: [for (final s in sugeridas) _ChipTitulo(texto: s, onTap: () => onSugestao?.call(s))],
        ),
        const SizedBox(height: 22),
      ],
      Focus(
        focusNode: noResultados,
        canRequestFocus: false,
        skipTraversal: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _blocos(context)),
      ),
    ];
  }

  List<Widget> _blocos(BuildContext context) {
    final r = resultado;
    final termo = controller.text.trim();
    if (falhou) return [_mensagem('Não foi possível buscar agora.', 'Digite de novo para tentar outra vez.')];
    if (r == null) {
      if (filtro != null) return const []; // o campo já mostra que está buscando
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
      if (filtro != null) {
        return [
          _mensagem('Nada encontrado em ${filtro!.nome}', termo.isEmpty ? null : 'Confira a escrita ou busque só uma parte do nome.'),
          Center(child: VnChip(texto: escopo.semFiltro, icone: Icons.search_rounded, onTap: onSemFiltro)),
        ];
      }
      return [
        _mensagem(
          escopo.aba.isEmpty ? 'Nada encontrado para "$termo".' : 'Nada encontrado para "$termo" em ${escopo.aba}.',
          'Confira a escrita ou busque só uma parte do nome.',
        ),
      ];
    }
    if (grade) {
      final t = r.filmes.isNotEmpty ? 1 : 2;
      return [_h4('${escopo.aba} · ${totais[t] ?? r.filmes.length + r.series.length}')];
    }
    final larguraPoster = tv ? VnTam.posterTv.width : VnTam.posterCel.width;
    // A legenda em Sora 12,5 ocupa ~20 px (não 18): folga para não estourar. Com a
    // letra do sistema aumentada, a fileira cresce junto com a legenda.
    final legenda = TextPainter(
      text: TextSpan(text: 'Ág', style: DefaultTextStyle.of(context).style.merge(VnTipo.capa())),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final alturaPoster = math.max(vnAlturaPoster(tv: tv) + 4, larguraPoster * 1.5 + 8 + legenda.height.ceilToDouble());
    legenda.dispose();
    final blocos = [
      (0, [if (r.canais.isNotEmpty) ...[
        _h4('Canais · ${r.canais.length}'),
        for (final c in r.canais.take(tv ? 6 : 8))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: VnLinhaCanal(nome: c.nome, numero: c.numero, logo: c.logo, programa: agora[c.epgChave]?.titulo, onTap: () => onCanal?.call(c)),
          ),
        const SizedBox(height: 12),
      ]]),
      (1, [if (r.filmes.isNotEmpty) ...[
        _h4('Filmes · ${totais[1] ?? r.filmes.length}'),
        _fileira(r.filmes.length, alturaPoster, (_, i) {
          if (i == r.filmes.length - 1) _pedirMais(1);
          return _filme(r.filmes[i], larguraPoster);
        }),
      ]]),
      (2, [if (r.series.isNotEmpty) ...[
        _h4('Séries · ${totais[2] ?? r.series.length}'),
        _fileira(r.series.length, alturaPoster, (_, i) {
          if (i == r.series.length - 1) _pedirMais(2);
          return _serie(r.series[i], larguraPoster);
        }),
      ]]),
    ];
    // Bloco só com parecidos nunca passa na frente de um com nome certo.
    final certos = exatos ?? const {0, 1, 2};
    return [
      for (final (t, b) in blocos) if (certos.contains(t)) ...b,
      for (final (t, b) in blocos) if (!certos.contains(t)) ...b,
    ];
  }

  Widget _filme(FilmeRow f, double largura) => VnPosterCard(
    titulo: f.nome,
    capa: f.capa,
    rotulo: 'Filme',
    tv: tv,
    largura: largura,
    favorito: favFilmes.contains(f.extId),
    onFavoritar: onFavoritarFilme == null ? null : () => onFavoritarFilme!(f),
    onTap: () => onFilme?.call(f),
  );

  Widget _serie(SerieRow s, double largura) => VnPosterCard(
    titulo: s.nome,
    capa: s.capa,
    rotulo: 'Série',
    tv: tv,
    largura: largura,
    favorito: favSeries.contains(s.extId),
    onFavoritar: onFavoritarSerie == null ? null : () => onFavoritarSerie!(s),
    onTap: () => onSerie?.call(s),
  );

  /// Lista vertical da tela: os [itens] e, com [grade], as linhas de pôsteres,
  /// montadas só quando chegam perto da tela (mesmas colunas de Filmes e Séries).
  Widget _lista(List<Widget> itens, {double lateral = 0, EdgeInsets padding = EdgeInsets.zero}) => LayoutBuilder(
    builder: (context, c) {
      final r = resultado;
      final n = grade && !falhou && r != null ? r.filmes.length + r.series.length : 0;
      final util = c.maxWidth - lateral * 2;
      final vao = tv ? 18.0 : 10.0;
      final colunas = tv ? math.max(1, (util + vao) ~/ (VnTam.posterTv.width + vao)) : 3;
      final largura = tv ? VnTam.posterTv.width : (util - vao * 2) / 3;
      final linhas = (n / colunas).ceil();
      return ListView.builder(
        controller: rolagem,
        padding: padding,
        itemCount: itens.length + linhas,
        itemBuilder: (_, i) {
          if (i < itens.length) return itens[i];
          final linha = i - itens.length;
          if (linha == linhas - 1) _pedirMais(r!.filmes.isNotEmpty ? 1 : 2);
          return Padding(
            padding: EdgeInsets.fromLTRB(lateral, 0, lateral, tv ? 22 : 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: vao,
              children: [
                for (var k = linha * colunas; k < math.min(n, (linha + 1) * colunas); k++)
                  k < r!.filmes.length ? _filme(r.filmes[k], largura) : _serie(r.series[k - r.filmes.length], largura),
              ],
            ),
          );
        },
      );
    },
  );

  Widget _mensagem(String titulo, String? dica) => Padding(
    padding: const EdgeInsets.all(30),
    child: Column(
      spacing: 8,
      children: [
        Text(titulo, textAlign: TextAlign.center, style: VnTipo.sora(14, cor: VnCor.tx)),
        if (dica != null) Text(dica, textAlign: TextAlign.center, style: VnTipo.sora(13, cor: VnCor.mu)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!tv) {
      return _lista(
        lateral: VnEsp.lateralCel,
        padding: const EdgeInsets.only(bottom: 30),
        [
          VnHeader(titulo: 'Buscar', onPerfil: onPerfil),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: VnEsp.lateralCel),
            child: _CaixaBusca(
              controller: controller,
              dica: _dica,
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
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _resultados(context)),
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
                      if (entradaWindows)
                        _CampoWindows(controller: controller, dica: _dica, buscando: buscando, onMudou: onMudou, onBuscar: onBuscar)
                      else
                        _CaixaBusca(
                          controller: controller,
                          dica: escopo == EscopoBusca.geral && filtro == null ? 'Digite com o controle…' : _dica,
                          buscando: buscando,
                          voz: vozDisponivel,
                          ouvindo: ouvindo,
                          onVoz: onVoz,
                          onMudou: onMudou,
                          onBuscar: onBuscar,
                          editavel: false,
                        ),
                      if (!entradaWindows || teclasNaTela) ...[
                        const SizedBox(height: 16),
                        _TecladoTv(controller: controller, onMudou: onMudou),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(child: _lista(_resultados(context))),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Filtro das "Buscas populares": o chip de sempre; ligado, em destaque e com o "x".
class _ChipFiltro extends StatelessWidget {
  const _ChipFiltro({super.key, required this.filtro, required this.ativo, required this.onTap, this.foco});
  final FiltroBusca filtro;
  final bool ativo;
  final FocusNode? foco;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: ativo,
    child: VnFoco(
      raio: VnRaio.chip,
      alinhamento: .3,
      focusNode: foco,
      onTap: onTap,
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
            Text(filtro.nome, maxLines: 1, softWrap: false, style: VnTipo.chip(ativo: ativo)),
            if (ativo) ...[const SizedBox(width: 6), const Icon(Icons.close_rounded, size: 15, color: VnCor.chipOnTx)],
          ],
        ),
      ),
    ),
  );
}

/// Título sugerido: o chip de sempre, com o nome cortado no fim se não couber.
class _ChipTitulo extends StatelessWidget {
  const _ChipTitulo({required this.texto, required this.onTap});
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => VnFoco(
    raio: VnRaio.chip,
    alinhamento: .3,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(VnRaio.chip),
        color: VnCor.card,
        border: Border.all(color: VnCor.linha),
      ),
      child: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.chip()),
    ),
  );
}

class _QuisDizer extends StatelessWidget {
  const _QuisDizer({required this.nome, required this.onTap});
  final String nome;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: VnFoco(
      raio: 12,
      alinhamento: .3,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'Você quis dizer: '),
            TextSpan(text: nome, style: VnTipo.sora(15, peso: 700, cor: vnAcc(context))),
          ]),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: VnTipo.sora(15, cor: VnCor.tx),
        ),
      ),
    ),
  );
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
    this.foco,
  });
  final TextEditingController controller;

  /// Só no Windows: o campo já abre com o foco e o Enter não o tira.
  final FocusNode? foco;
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
                    focusNode: foco,
                    autofocus: foco != null,
                    onEditingComplete: foco == null ? null : controller.clearComposing,
                    // No computador, o padrão do Flutter tira o foco no clique fora do campo.
                    onTapOutside: foco == null ? null : (_) {},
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
                            v.text.isEmpty ? dica : v.text,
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

/// Foco do campo da busca no Windows. É achado pelo tipo: o `debugLabel` só existe
/// em debug e vem vazio no app instalado.
class _NoCampo extends FocusNode {
  _NoCampo({super.onKeyEvent}) : super(debugLabel: rotuloCampoBusca);
}

/// Caixa da busca no Windows (APP-17): campo de texto de verdade, já com o foco.
/// - Backspace apaga; com o campo vazio, volta uma tela (só no aperto, não ao segurar);
/// - ↓ vai para as teclas (se ligadas) ou para os resultados; → no fim do texto, para os resultados;
/// - ← no começo do texto vai para o menu (`FocoRailTv`); Esc volta (`VoltarDesktop`).
class _CampoWindows extends StatefulWidget {
  const _CampoWindows({required this.controller, required this.dica, required this.buscando, this.onMudou, this.onBuscar});
  final TextEditingController controller;
  final String dica;
  final bool buscando;
  final ValueChanged<String>? onMudou;
  final ValueChanged<String>? onBuscar;

  @override
  State<_CampoWindows> createState() => _CampoWindowsState();
}

class _CampoWindowsState extends State<_CampoWindows> {
  late final _no = _NoCampo(onKeyEvent: _tecla)
    ..addListener(() {
      if (mounted) setState(() {});
    });

  @override
  void dispose() {
    _no.dispose();
    super.dispose();
  }

  KeyEventResult _tecla(FocusNode n, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final v = widget.controller.value;
    switch (e.logicalKey) {
      case LogicalKeyboardKey.backspace when v.text.isEmpty:
        if (e is KeyDownEvent) VoltarDesktop.voltar(context);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        n.focusInDirection(TraversalDirection.down);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowRight
          when v.selection.isCollapsed && v.selection.baseOffset >= v.text.length && !HardwareKeyboard.instance.isShiftPressed:
        n.focusInDirection(TraversalDirection.right);
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.text,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _no.requestFocus,
      child: VnAnelFoco(
        ativo: _no.hasFocus,
        raio: 16,
        child: _CaixaBusca(
          controller: widget.controller,
          dica: widget.dica,
          buscando: widget.buscando,
          onMudou: widget.onMudou,
          onBuscar: widget.onBuscar,
          editavel: true,
          foco: _no,
        ),
      ),
    ),
  );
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
    // Cursor no fim: no Windows o campo continua editável junto com as teclas.
    controller.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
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
            autofocus: autofocus && !entradaWindows,
            focoNoClique: false, // Windows: clicar numa letra não tira o cursor do campo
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
