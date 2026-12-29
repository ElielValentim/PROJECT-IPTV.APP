import 'package:file_picker/file_picker.dart' as fp;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/device/device_profile.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/tv/vizinhos_foco.dart';
import '../../core/versao.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/iptv/net/xtream_net.dart';
import '../../data/local/listas_store.dart';
import '../../router/rotas.dart';
import 'diagnostico_screen.dart';
import 'listas_controller.dart';

/// "Conecte sua lista" / "Adicionar lista" / "Editar lista".
class AdicionarListaScreen extends ConsumerStatefulWidget {
  const AdicionarListaScreen({super.key, this.editar});
  final ListaConfig? editar;

  @override
  ConsumerState<AdicionarListaScreen> createState() => _AdicionarListaScreenState();
}

class _AdicionarListaScreenState extends ConsumerState<AdicionarListaScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _abas;
  final _nome = TextEditingController();
  final _servidor = TextEditingController();
  final _usuario = TextEditingController();
  final _senha = TextEditingController();
  final _url = TextEditingController();
  final _epg = TextEditingController();
  final _texto = TextEditingController();
  String? _arquivoEscolhido;
  String? _nomeArquivo;
  bool _ocupado = false;
  String? _erro;
  String? _codigoErro;
  String? _ok;

  /// Última configuração testada (para "Ver detalhes").
  ListaConfig? _testada;

  void _mostrarErro(Object e) {
    setState(() {
      _erro = mensagemAmigavel(e);
      _codigoErro = e is ErroLista ? e.codigo : null;
    });
  }

  bool get _editando => widget.editar != null;

  @override
  void initState() {
    super.initState();
    final e = widget.editar;
    final inicial = switch (e?.tipo) {
      TipoLista.m3u => 1,
      TipoLista.arquivo => 2,
      _ => 0,
    };
    _abas = TabController(length: 4, vsync: this, initialIndex: inicial)
      ..addListener(() {
        if (mounted) setState(() => _erro = _ok = null);
      });
    if (e != null) {
      _nome.text = e.nome;
      _servidor.text = e.servidor ?? '';
      _usuario.text = e.usuario ?? '';
      _senha.text = e.senha ?? '';
      _url.text = e.url ?? '';
      _epg.text = e.epgUrl ?? '';
      _arquivoEscolhido = e.caminhoArquivo;
      _nomeArquivo = e.caminhoArquivo == null ? null : 'Arquivo atual';
    }
  }

  @override
  void dispose() {
    _abas.dispose();
    for (final c in [_nome, _servidor, _usuario, _senha, _url, _epg, _texto]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _id => widget.editar?.id ?? 'u-${const Uuid().v4()}';

  /// Monta a configuração a partir da aba atual (ou mostra o erro).
  Future<ListaConfig?> _montar() async {
    final nome = _nome.text.trim();
    switch (_abas.index) {
      case 0:
        final daUrl = EntradaXtream.extrairDeUrl(_servidor.text);
        if (daUrl != null) {
          // URL get.php colada no campo servidor: separa os dados.
          _servidor.text = daUrl.servidor;
          if (_usuario.text.trim().isEmpty) _usuario.text = daUrl.usuario;
          if (_senha.text.trim().isEmpty) _senha.text = daUrl.senha;
        }
        if (_servidor.text.trim().isEmpty || _usuario.text.trim().isEmpty || _senha.text.isEmpty) {
          setState(() => _erro = 'Preencha servidor, usuário e senha.');
          return null;
        }
        return ListaConfig(
          id: _id,
          nome: nome.isEmpty ? 'Minha lista Xtream' : nome,
          tipo: TipoLista.xtream,
          origem: OrigemLista.usuario,
          servidor: _servidor.text.trim(),
          usuario: _usuario.text.trim(),
          senha: _senha.text.trim(),
          epgUrl: _epg.text.trim().isEmpty ? null : _epg.text.trim(),
        );
      case 1:
        final url = _url.text.trim();
        if (!url.startsWith('http://') && !url.startsWith('https://')) {
          setState(() => _erro = 'Informe a URL da lista começando com http:// ou https://');
          return null;
        }
        final xt = EntradaXtream.extrairDeUrl(url);
        if (xt != null && await _oferecerXtream()) {
          _servidor.text = xt.servidor;
          _usuario.text = xt.usuario;
          _senha.text = xt.senha;
          _abas.index = 0;
          return _montar();
        }
        return ListaConfig(
          id: _id,
          nome: nome.isEmpty ? 'Minha lista M3U' : nome,
          tipo: TipoLista.m3u,
          origem: OrigemLista.usuario,
          url: url,
          epgUrl: _epg.text.trim().isEmpty ? null : _epg.text.trim(),
        );
      case 2:
        String? caminho = _arquivoEscolhido;
        if (_texto.text.trim().isNotEmpty) {
          caminho = await ListasController.guardarArquivo(texto: _texto.text);
        }
        if (caminho == null) {
          setState(() => _erro = 'Escolha um arquivo .m3u ou cole o texto da lista.');
          return null;
        }
        return ListaConfig(
          id: _id,
          nome: nome.isEmpty ? (_nomeArquivo ?? 'Minha lista') : nome,
          tipo: TipoLista.arquivo,
          origem: OrigemLista.usuario,
          caminhoArquivo: caminho,
          epgUrl: _epg.text.trim().isEmpty ? null : _epg.text.trim(),
        );
      default:
        setState(() => _erro = 'Portal MAC chega na próxima versão.');
        return null;
    }
  }

  bool _jaPerguntouXtream = false;
  bool _respostaXtream = false;

  Future<bool> _oferecerXtream() async {
    if (_jaPerguntouXtream) return _respostaXtream;
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Servidor Xtream detectado'),
        content: const Text(
          'Detectamos um servidor Xtream nesta URL. Conectar pelo modo Xtream (mais rápido e completo)?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Manter M3U')),
          FilledButton(autofocus: true, onPressed: () => Navigator.pop(ctx, true), child: const Text('Usar Xtream')),
        ],
      ),
    );
    _jaPerguntouXtream = true;
    _respostaXtream = r ?? false;
    return _respostaXtream;
  }

  Future<void> _escolherArquivo() async {
    try {
      final r = await fp.FilePicker.pickFiles(
        dialogTitle: 'Escolha a lista .m3u',
        type: fp.FileType.any,
      );
      if (r.isEmpty || r.first.path == null) return;
      final caminho = await ListasController.guardarArquivo(origem: r.first.path);
      setState(() {
        _arquivoEscolhido = caminho;
        _nomeArquivo = r.first.name;
        _erro = null;
      });
    } catch (e) {
      setState(() => _erro = 'Não foi possível abrir o arquivo.');
    }
  }

  Future<void> _testar() async {
    final cfg = await _montar();
    if (cfg == null) return;
    setState(() {
      _ocupado = true;
      _erro = _ok = _codigoErro = null;
      _testada = cfg;
    });
    try {
      final msg = await ref.read(sincronizadorProvider).testarConexao(cfg);
      if (mounted) setState(() => _ok = msg);
    } catch (e) {
      if (mounted) _mostrarErro(e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _salvar() async {
    final cfg = await _montar();
    if (cfg == null) return;
    setState(() {
      _ocupado = true;
      _erro = _ok = _codigoErro = null;
      _testada = cfg;
    });
    try {
      await ref.read(sincronizadorProvider).testarConexao(cfg);
      final ctrl = ref.read(listasProvider.notifier);
      if (_editando) {
        await ctrl.editar(cfg); // baixa de novo sozinho se o conteúdo mudou
        if (mounted) context.pop();
        return;
      }
      await ctrl.adicionar(cfg);
      if (mounted) context.go(Rotas.preparandoLista);
    } catch (e) {
      if (mounted) _mostrarErro(e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _demo() async {
    setState(() => _ocupado = true);
    try {
      final ctrl = ref.read(listasProvider.notifier);
      final demo = await ctrl.criarListaDemo();
      await ctrl.adicionar(demo);
      if (mounted) context.go(Rotas.preparandoLista);
    } catch (e) {
      if (mounted) setState(() => _erro = mensagemAmigavel(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  bool get _temDetalhes =>
      (_erro != null || _ok != null) && _testada != null && _testada!.tipo != TipoLista.arquivo;

  /// Windows (APP-04): do último campo, ↓ leva ao botão principal, e → no
  /// segundo botão não volta para o formulário. No Android nada muda.
  Map<String, Map<TraversalDirection, String?>> get _vizinhos {
    final acima = _temDetalhes ? 'detalhes' : 'ultimo';
    return {
      'ultimo': {TraversalDirection.down: _temDetalhes ? 'detalhes' : 'conectar'},
      'detalhes': {TraversalDirection.up: 'ultimo', TraversalDirection.down: 'conectar', TraversalDirection.right: null},
      'conectar': {TraversalDirection.up: acima, TraversalDirection.right: 'testar', TraversalDirection.left: null},
      'testar': {TraversalDirection.up: acima, TraversalDirection.left: 'conectar', TraversalDirection.right: null},
    };
  }

  @override
  Widget build(BuildContext context) {
    final isTv = ref.watch(isTvProvider);
    final temLista = ref.watch(listasProvider.select((s) => s.listas.isNotEmpty));
    final podeVoltar = context.canPop() || temLista;
    final erroConta = ref.watch(listasProvider.select((s) => s.erroConta));
    final comLogin = ref.watch(uidContaProvider)() != null;

    final formulario = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // `.obtabs` — abas em pílula (ativa branca).
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, t) in const [(0, 'Xtream Codes'), (1, 'URL M3U'), (2, 'Arquivo / Colar'), (3, 'Portal MAC')])
              VnFoco(
                raio: 12,
                onTap: () => setState(() => _abas.index = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: _abas.index == i ? Colors.white : const Color(0x0DFFFFFF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _abas.index == i ? Colors.white : VnCor.linha),
                  ),
                  child: Text(t,
                      style: VnTipo.sora(13, peso: _abas.index == i ? 600 : 400, cor: _abas.index == i ? VnCor.chipOnTx : const Color(0xFFC7C1DD))),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        // Fora do protótipo (APP-10): lista guardada na conta.
        if (!_editando && erroConta != null) ...[
          _Aviso(texto: 'Não foi possível ver se a sua conta já tem uma lista. $erroConta', erro: true),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: VnBotao(
              texto: 'Tentar de novo',
              icone: Icons.refresh_rounded,
              onTap: () => ref.read(listasProvider.notifier).recarregarConta(),
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (comLogin && _abas.index != 3 && !(_editando && !widget.editar!.naConta)) ...[
          Text(
            _abas.index == 2
                ? 'A lista de arquivo fica só neste aparelho.'
                : 'Esta lista fica guardada na sua conta e aparece em todos os seus aparelhos.',
            style: VnTipo.sora(12, cor: VnCor.mu, altura: 1.6),
          ),
          const SizedBox(height: 14),
        ],
        TvTextField(controller: _nome, rotulo: 'Nome da lista', dica: 'Lista Principal', rotuloAcima: true),
        const SizedBox(height: 14),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          child: _camposDaAba(),
        ),
        if (_erro != null) ...[
          const SizedBox(height: 14),
          _Aviso(
            texto: _erro!,
            erro: true,
            rodape: '${_codigoErro == null ? '' : 'Código: $_codigoErro • '}VNEXUS TV ${AppVersao.rotulo}',
          ),
        ],
        if (_ok != null) ...[
          const SizedBox(height: 14),
          _Aviso(texto: _ok!, erro: false),
        ],
        if (_temDetalhes)
          Align(
            alignment: Alignment.centerLeft,
            child: VizinhosFoco.marca('detalhes', TextButton.icon(
              onPressed: () => DiagnosticoScreen.abrir(context, _testada!),
              icon: const Icon(Icons.troubleshoot_rounded, size: 18),
              label: const Text('Ver detalhes'),
            )),
          ),
        const SizedBox(height: 20),
        if (_abas.index != 3)
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _ocupado
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                      child: VnGiro(tamanho: 22, espessura: 2.5),
                    )
                  : VizinhosFoco.marca('conectar', VnBotao(
                      texto: _editando ? 'Salvar alterações' : 'Conectar lista',
                      primario: true,
                      sufixo: Icons.chevron_right_rounded,
                      onTap: _salvar,
                    )),
              VizinhosFoco.marca('testar', VnBotao(texto: 'Testar conexão', icone: Icons.network_check_rounded, onTap: _ocupado ? () {} : _testar)),
            ],
          ),
        const SizedBox(height: 22),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.shield_outlined, size: 20, color: VnCor.mu),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'O VNEXUS TV é apenas um reprodutor. Não fornece, hospeda nem vende canais ou conteúdo. '
                'Use somente listas que você tem direito de acessar.',
                style: VnTipo.sora(12, cor: VnCor.mu, altura: 1.6),
              ),
            ),
          ],
        ),
        if (kDebugMode && !_editando) ...[
          const SizedBox(height: 24),
          TextButton.icon(
            onPressed: _ocupado ? null : _demo,
            icon: const Icon(Icons.science_outlined, size: 18),
            label: const Text('Carregar lista de demonstração'),
          ),
        ],
      ],
    );

    final titulo = _editando ? 'Editar lista' : (podeVoltar ? 'Adicionar lista' : 'Conecte sua lista e comece a assistir.');
    return Scaffold(
      backgroundColor: VnCor.app,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-1, -1),
            radius: .75,
            colors: [VnCor.acc.withValues(alpha: .18), VnCor.app],
          ),
        ),
        child: SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(isTv ? 56 : 20, isTv ? 30 : 16, isTv ? 56 : 20, 30),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (podeVoltar)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: VnBotao(texto: 'Voltar', icone: Icons.chevron_left_rounded, onTap: () => context.canPop() ? context.pop() : context.go(Rotas.config)),
                      )
                    else
                      Align(alignment: Alignment.centerLeft, child: LogoVnexus(altura: isTv ? 70 : 66)),
                    SizedBox(height: isTv ? 26 : 22),
                    Text(titulo, style: VnTipo.unbounded(isTv ? 34 : 25, peso: 700, altura: 1.05)),
                    const SizedBox(height: 10),
                    Text(
                      'Use os dados que o seu provedor enviou. Canais, filmes, séries e guia são organizados automaticamente.',
                      style: VnTipo.sora(14, cor: const Color(0xFFC6C0DC), altura: 1.6),
                    ),
                    const SizedBox(height: 22),
                    VizinhosFoco(vizinhos: _vizinhos, child: formulario),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _camposDaAba() {
    switch (_abas.index) {
      case 0:
        return Column(
          key: const ValueKey('xtream'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TvTextField(
              controller: _servidor,
              rotulo: 'URL do servidor',
              rotuloAcima: true,
              dica: 'http://servidor.exemplo.com:8080',
              teclado: TextInputType.url,
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: TvTextField(controller: _usuario, rotulo: 'Usuário', dica: 'usuario', rotuloAcima: true)),
                const SizedBox(width: 10),
                Expanded(child: TvTextField(controller: _senha, rotulo: 'Senha', senha: true, rotuloAcima: true)),
              ],
            ),
            const SizedBox(height: 14),
            VizinhosFoco.marca('ultimo', TvTextField(
              controller: _epg,
              rotulo: 'URL do guia (EPG) — opcional',
              rotuloAcima: true,
              teclado: TextInputType.url,
              acao: TextInputAction.done,
            )),
          ],
        );
      case 1:
        return Column(
          key: const ValueKey('m3u'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TvTextField(
              controller: _url,
              rotulo: 'URL da lista M3U/M3U8',
              rotuloAcima: true,
              dica: 'http://…/get.php?…',
              teclado: TextInputType.url,
            ),
            const SizedBox(height: 14),
            VizinhosFoco.marca('ultimo', TvTextField(
              controller: _epg,
              rotulo: 'URL do guia (EPG) — opcional',
              rotuloAcima: true,
              teclado: TextInputType.url,
              acao: TextInputAction.done,
            )),
          ],
        );
      case 2:
        return Column(
          key: const ValueKey('arquivo'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: _ocupado ? null : _escolherArquivo,
              icon: const Icon(Icons.folder_open_rounded),
              label: Text(_nomeArquivo == null ? 'Escolher arquivo .m3u' : 'Arquivo: $_nomeArquivo'),
            ),
            const SizedBox(height: 14),
            Text('ou cole o texto da lista:', style: AppText.sora(13, cor: AppColors.mu)),
            const SizedBox(height: 8),
            TvTextField(
              controller: _texto,
              rotulo: '#EXTM3U …',
              rotuloAcima: true,
              maxLinhas: 5,
              teclado: TextInputType.multiline,
              acao: TextInputAction.newline,
            ),
            const SizedBox(height: 14),
            VizinhosFoco.marca('ultimo', TvTextField(
              controller: _epg,
              rotulo: 'URL do guia (EPG) — opcional',
              rotuloAcima: true,
              teclado: TextInputType.url,
              acao: TextInputAction.done,
            )),
          ],
        );
      default:
        return const Padding(
          key: ValueKey('mac'),
          padding: EdgeInsets.symmetric(vertical: 12),
          child: EstadoMensagem(
            icone: Icons.router_outlined,
            titulo: 'Portal MAC — Em breve',
            mensagem: 'O suporte a Portal MAC (Stalker) chega na próxima versão do VNEXUS TV.',
          ),
        );
    }
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.texto, required this.erro, this.rodape});
  final String texto;
  final bool erro;

  /// Código técnico e versão, pequenos embaixo da mensagem.
  final String? rodape;

  @override
  Widget build(BuildContext context) {
    final cor = erro ? AppColors.erro : AppColors.sucesso;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cor.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(erro ? Icons.error_outline : Icons.check_circle_outline, color: cor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texto, style: AppText.sora(14, cor: AppColors.tx)),
                if (rodape != null && rodape!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(rodape!, style: AppText.sora(11, cor: AppColors.mu)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
