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
import '../../core/versao.dart';
import '../../core/widgets/comuns.dart';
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
        await ctrl.editar(cfg);
        final mudou = !widget.editar!.mesmaFonte(cfg);
        if (mudou) {
          ref.read(syncProvider.notifier).sincronizar(cfg, forcar: true);
        }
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

  @override
  Widget build(BuildContext context) {
    final isTv = ref.watch(isTvProvider);
    final temLista = ref.watch(listasProvider.select((s) => s.listas.isNotEmpty));
    final podeVoltar = context.canPop() || temLista;

    final formulario = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabBar(
          controller: _abas,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Xtream'),
            Tab(text: 'URL M3U'),
            Tab(text: 'Arquivo / Colar'),
            Tab(text: 'Portal MAC'),
          ],
        ),
        const SizedBox(height: 20),
        TvTextField(controller: _nome, rotulo: 'Nome da lista (opcional)', icone: Icons.label_outline),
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
        if ((_erro != null || _ok != null) && _testada != null && _testada!.tipo != TipoLista.arquivo)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => DiagnosticoScreen.abrir(context, _testada!),
              icon: const Icon(Icons.troubleshoot_rounded, size: 18),
              label: const Text('Ver detalhes'),
            ),
          ),
        const SizedBox(height: 20),
        if (_abas.index != 3)
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: _ocupado ? null : _salvar,
                icon: _ocupado
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Icon(Icons.check_rounded),
                label: Text(_editando ? 'Salvar alterações' : 'Salvar e carregar'),
              ),
              OutlinedButton.icon(
                onPressed: _ocupado ? null : _testar,
                icon: const Icon(Icons.network_check_rounded),
                label: const Text('Testar conexão'),
              ),
            ],
          ),
        if (isTv) ...[
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: null,
            icon: const Icon(Icons.qr_code_2_rounded),
            label: const Text('Configurar pelo celular via QR Code — Em breve'),
          ),
        ],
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

    return Scaffold(
      appBar: podeVoltar
          ? AppBar(title: Text(_editando ? 'Editar lista' : 'Adicionar lista'))
          : null,
      body: FundoMarca(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: isTv ? 56 : 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!podeVoltar) ...[
                      const LogoVnexus(altura: 80),
                      const SizedBox(height: 18),
                      Text(
                        'Conecte sua lista',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Use os dados que você recebeu do seu provedor de IPTV.',
                        textAlign: TextAlign.center,
                        style: AppText.sora(14, cor: AppColors.mu),
                      ),
                      const SizedBox(height: 22),
                    ],
                    formulario,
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
              rotulo: 'Servidor',
              dica: 'http://servidor.com:8080',
              icone: Icons.dns_outlined,
              teclado: TextInputType.url,
            ),
            const SizedBox(height: 14),
            TvTextField(controller: _usuario, rotulo: 'Usuário', icone: Icons.person_outline),
            const SizedBox(height: 14),
            TvTextField(controller: _senha, rotulo: 'Senha', icone: Icons.lock_outline, senha: true),
            const SizedBox(height: 14),
            TvTextField(
              controller: _epg,
              rotulo: 'URL do guia (EPG) — opcional',
              icone: Icons.grid_view_rounded,
              teclado: TextInputType.url,
              acao: TextInputAction.done,
            ),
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
              dica: 'http://…/get.php?…',
              icone: Icons.link_rounded,
              teclado: TextInputType.url,
            ),
            const SizedBox(height: 14),
            TvTextField(
              controller: _epg,
              rotulo: 'URL do guia (EPG) — opcional',
              icone: Icons.grid_view_rounded,
              teclado: TextInputType.url,
              acao: TextInputAction.done,
            ),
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
              icone: Icons.content_paste_rounded,
              maxLinhas: 5,
              teclado: TextInputType.multiline,
              acao: TextInputAction.newline,
            ),
            const SizedBox(height: 14),
            TvTextField(
              controller: _epg,
              rotulo: 'URL do guia (EPG) — opcional',
              icone: Icons.grid_view_rounded,
              teclado: TextInputType.url,
              acao: TextInputAction.done,
            ),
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
