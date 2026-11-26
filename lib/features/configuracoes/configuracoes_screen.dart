import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/device/device_profile.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/versao.dart';
import '../../core/tv/focus_card.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/suporte_whatsapp.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/listas_store.dart';
import '../../data/local/preferencias_vod.dart';
import '../../data/local/preferences.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/auth_repository.dart';
import '../../data/local/armazenamento_seguro.dart';
import '../../router/rotas.dart';
import '../acesso/layout_acesso.dart';
import '../conteudo/providers.dart';
import '../../data/iptv/net/http_lista.dart';
import '../listas/diagnostico_screen.dart';
import '../listas/listas_controller.dart';

/// Seções das configurações (cada uma abre em tela própria).
enum SecaoConfig {
  conta('Minha conta', Icons.person_rounded),
  listas('Minhas listas', Icons.playlist_play_rounded),
  guia('Guia de programação', Icons.grid_view_rounded),
  player('Player', Icons.play_circle_outline_rounded),
  parental('Controle parental', Icons.shield_outlined),
  aparencia('Aparência', Icons.palette_outlined),
  idioma('Idioma', Icons.translate_rounded),
  sobre('Sobre', Icons.info_outline_rounded);

  const SecaoConfig(this.titulo, this.icone);
  final String titulo;
  final IconData icone;
}

class ConfiguracoesScreen extends ConsumerWidget {
  const ConfiguracoesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isTvProvider);
    final destaque = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: isTv ? null : AppBar(title: const Text('Configurações')),
      body: ListView(
        padding: EdgeInsets.all(isTv ? 36 : 16),
        children: [
          if (isTv) ...[
            Text('Configurações', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 18),
          ],
          for (var i = 0; i < SecaoConfig.values.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: FocusCard(
                escala: 1.02,
                autofocus: isTv && i == 0,
                corFundoFoco: destaque.withValues(alpha: 0.12),
                onTap: () => context.push('${Rotas.ajustes}/${SecaoConfig.values[i].name}'),
                child: Container(
                  color: AppColors.card,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: Row(children: [
                    Icon(SecaoConfig.values[i].icone, color: destaque),
                    const SizedBox(width: 16),
                    Expanded(child: Text(SecaoConfig.values[i].titulo, style: AppText.sora(16, peso: 600, cor: AppColors.tx))),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.mu),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tela de uma seção das configurações.
class SecaoConfigScreen extends ConsumerWidget {
  const SecaoConfigScreen({super.key, required this.secao});
  final SecaoConfig secao;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isTvProvider);
    final corpo = switch (secao) {
      SecaoConfig.conta => const _Conta(),
      SecaoConfig.listas => const _Listas(),
      SecaoConfig.guia => const _Guia(),
      SecaoConfig.player => const _Player(),
      SecaoConfig.parental => const _Parental(),
      SecaoConfig.aparencia => const _Aparencia(),
      SecaoConfig.idioma => const _Idioma(),
      SecaoConfig.sobre => const _Sobre(),
    };
    return Scaffold(
      appBar: AppBar(title: Text(secao.titulo)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: FocusTraversalGroup(
            child: ListView(padding: EdgeInsets.all(isTv ? 32 : 16), children: [corpo]),
          ),
        ),
      ),
    );
  }
}

Widget _cartao(List<Widget> filhos) => Card(
  child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: filhos)),
);

Widget _titulo(String t) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
  child: Text(t, style: AppText.sora(13, peso: 700, cor: AppColors.mu)),
);

// ---------------------------------------------------------------------------
// Minha conta
// ---------------------------------------------------------------------------
class _Conta extends ConsumerWidget {
  const _Conta();

  String _status(String? s) => switch (s) {
    'ativo' => 'Ativo',
    'pendente' => 'Aguardando liberação',
    'bloqueado' => 'Bloqueado',
    _ => '—',
  };

  String _mensalidade(String s) => switch (s) {
    'em_dia' => 'Em dia',
    'vencendo' => 'Vencendo',
    _ => 'Vencida',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(acessoProvider);
    final info = estado.info;
    final prefs = ref.read(sharedPrefsProvider);
    final nomeAparelho = prefs.getString('aparelho.nome') ?? ref.read(deviceProfileProvider).nomeSugerido;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (estado.modoDesenvolvedor)
          _cartao([
            const Text('Modo desenvolvedor: o app foi compilado sem o Supabase (env.json). '
                'Login e controle de acesso estão desligados.'),
          ]),
        if (info != null) ...[
          _cartao([
            LinhaInfo('Usuário', info.usuario ?? '—'),
            LinhaInfo('Nome', info.nome ?? '—'),
            LinhaInfo('Status', info.isAdmin ? 'Administrador' : _status(info.statusPerfil)),
            LinhaInfo('Plano', info.planoNome ?? '—'),
            LinhaInfo('Vencimento', formatarData(info.vencimento)),
            LinhaInfo('Mensalidade', _mensalidade(info.statusMensalidade)),
            LinhaInfo('Telas permitidas', '${info.telasPermitidas}'),
            if (estado.offline) const LinhaInfo('Conexão com o servidor', 'Sem conexão (modo offline)'),
          ]),
          _titulo('APARELHOS CONECTADOS'),
          _cartao([
            for (final a in info.aparelhos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(a.plataforma == 'celular' || a.plataforma == 'ios' ? Icons.smartphone_rounded : Icons.tv_rounded),
                title: Text(a.atual ? '${a.nome} (este aparelho)' : a.nome),
                subtitle: Text('${a.plataformaRotulo} • ${a.ativo ? 'ativo' : 'desconectado'}'
                    '${a.ultimoAcesso == null ? '' : ' • último acesso ${formatarData(a.ultimoAcesso!.toLocal())}'}'),
              ),
            if (info.aparelhos.isEmpty) const Text('Nenhum aparelho registrado.'),
          ]),
        ],
        _titulo('ESTE APARELHO'),
        _cartao([
          LinhaInfo('Nome', nomeAparelho),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _renomear(context, ref, nomeAparelho),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Renomear aparelho'),
          ),
        ]),
        const SizedBox(height: 20),
        if (!estado.modoDesenvolvedor)
          FilledButton.icon(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sair da conta?'),
                  content: const Text('Você vai precisar entrar de novo com usuário e senha.'),
                  actions: [
                    TextButton(autofocus: true, onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sair')),
                  ],
                ),
              );
              if (ok == true) await ref.read(acessoProvider.notifier).sair();
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sair da conta'),
          ),
      ],
    );
  }

  Future<void> _renomear(BuildContext context, WidgetRef ref, String atual) async {
    final ctrl = TextEditingController(text: atual);
    final novo = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nome do aparelho'),
        content: TvTextField(controller: ctrl, rotulo: 'Nome', autofocus: true, acao: TextInputAction.done,
            onSubmitted: (v) => Navigator.pop(ctx, v)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Salvar')),
        ],
      ),
    );
    ctrl.dispose();
    if (novo == null || novo.trim().isEmpty) return;
    await ref.read(sharedPrefsProvider).setString('aparelho.nome', novo.trim());
    try {
      final sb = ref.read(supabaseProvider);
      final uid = sb?.auth.currentUser?.id;
      if (sb != null && uid != null) {
        final deviceId = await ref.read(deviceIdProvider.future);
        await sb.from('aparelhos').update({'nome': novo.trim()}).eq('usuario_id', uid).eq('device_id', deviceId);
      }
    } catch (_) {}
    await ref.read(acessoProvider.notifier).verificar();
    if (context.mounted) mostrarMensagem(context, 'Nome do aparelho atualizado.');
  }
}

// ---------------------------------------------------------------------------
// Minhas listas
// ---------------------------------------------------------------------------
final _validadeProvedorProvider = FutureProvider.autoDispose.family<String, String>((ref, listaId) async {
  final lista = ref.read(listasProvider).listas.where((l) => l.id == listaId).firstOrNull;
  if (lista == null || lista.tipo != TipoLista.xtream) return '';
  try {
    final conta = await ref.read(sincronizadorProvider).clienteXtream(lista).autenticar();
    final exp = conta.expiraEm;
    final conexoes = conta.maxConexoes == null ? '' : ' • ${conta.maxConexoes} conexões';
    return exp == null ? 'Conta do provedor: sem data de validade$conexoes' : 'Conta do provedor válida até ${formatarData(exp.toLocal())}$conexoes';
  } catch (e) {
    return mensagemAmigavel(e);
  }
});

class _Listas extends ConsumerWidget {
  const _Listas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(listasProvider);
    final sync = ref.watch(syncProvider);
    final destaque = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final l in estado.listas)
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: l.id == estado.ativaId ? destaque : AppColors.line, width: l.id == estado.ativaId ? 2 : 1),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(l.nome, style: AppText.sora(16, peso: 700, cor: AppColors.tx))),
                    if (l.id == estado.ativaId)
                      Chip(label: const Text('Em uso'), backgroundColor: destaque.withValues(alpha: 0.2)),
                  ]),
                  const SizedBox(height: 4),
                  Text(l.tipoRotulo, style: AppText.sora(13, cor: AppColors.mu)),
                  if (l.doAdmin)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(children: [
                        Icon(Icons.verified_rounded, size: 16, color: destaque),
                        const SizedBox(width: 6),
                        Text('Enviada pelo administrador', style: AppText.sora(12, peso: 600, cor: destaque)),
                      ]),
                    ),
                  if (l.tipo == TipoLista.xtream)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(ref.watch(_validadeProvedorProvider(l.id)).value ?? 'Consultando o provedor…',
                          style: AppText.sora(12, cor: AppColors.mu)),
                    ),
                  if (l.tipo != TipoLista.arquivo)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        l.userAgentManual != null
                            ? 'User-Agent: ${UserAgents.rotulo(l.userAgentManual!)} (escolhido)'
                            : 'User-Agent: automático'
                                  '${l.uaDetectado == null ? '' : ' (${UserAgents.rotulo(l.uaDetectado!)})'}',
                        style: AppText.sora(12, cor: AppColors.mu),
                      ),
                    ),
                  if (sync.rodando && sync.listaId == l.id)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(sync.progresso?.texto ?? 'Atualizando…', style: AppText.sora(12, cor: destaque)),
                    ),
                  if (sync.erro != null && sync.listaId == l.id)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(sync.erro!, style: AppText.sora(12, cor: AppColors.erro)),
                    ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    if (l.id != estado.ativaId)
                      FilledButton(
                        onPressed: () => ref.read(listasProvider.notifier).definirAtiva(l.id),
                        child: const Text('Usar esta lista'),
                      ),
                    OutlinedButton.icon(
                      onPressed: sync.rodando ? null : () => ref.read(syncProvider.notifier).sincronizar(l, forcar: true),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Atualizar lista agora'),
                    ),
                    if (l.tipo != TipoLista.arquivo) ...[
                      OutlinedButton.icon(
                        onPressed: () => DiagnosticoScreen.abrir(context, l),
                        icon: const Icon(Icons.troubleshoot_rounded),
                        label: const Text('Diagnóstico de conexão'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _escolherUa(context, ref, l),
                        icon: const Icon(Icons.badge_outlined),
                        label: const Text('User-Agent'),
                      ),
                    ],
                    if (!l.doAdmin) ...[
                      OutlinedButton.icon(
                        onPressed: () => context.push(Rotas.conectarLista, extra: l),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Editar'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Remover lista?'),
                              content: Text('A lista "${l.nome}", seus favoritos e o histórico dela serão apagados deste aparelho.'),
                              actions: [
                                TextButton(autofocus: true, onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remover')),
                              ],
                            ),
                          );
                          if (ok == true) {
                            try {
                              await ref.read(listasProvider.notifier).remover(l.id);
                            } catch (e) {
                              if (context.mounted) mostrarMensagem(context, mensagemAmigavel(e), erro: true);
                            }
                          }
                        },
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Remover'),
                      ),
                    ],
                  ]),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => context.push(Rotas.conectarLista),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Adicionar lista'),
        ),
      ],
    );
  }
}

/// Escolha manual do User-Agent da lista (ou automático).
Future<void> _escolherUa(BuildContext context, WidgetRef ref, ListaConfig l) async {
  final versao = ref.read(deviceProfileProvider).versaoApp;
  final opcoes = <String?>[
    null,
    UserAgents.app(versao),
    UserAgents.smarters,
    UserAgents.okhttp,
    UserAgents.vlc,
    UserAgents.chromeAndroid,
  ];
  const marcador = '__nada__';
  final escolha = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('User-Agent desta lista'),
      children: [
        for (final o in opcoes)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, o ?? marcador),
            child: Row(children: [
              Icon(
                (l.userAgentManual ?? marcador) == (o ?? marcador)
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(o == null
                    ? 'Automático${l.uaDetectado == null ? '' : ' (${UserAgents.rotulo(l.uaDetectado!)})'}'
                    : o.length > 40 ? '${o.substring(0, 40)}…' : o),
              ),
            ]),
          ),
      ],
    ),
  );
  if (escolha == null) return;
  await ref.read(listasProvider.notifier).definirUserAgent(l.id, escolha == marcador ? null : escolha);
  if (context.mounted) mostrarMensagem(context, 'User-Agent atualizado. Use "Atualizar lista agora" para aplicar.');
}

// ---------------------------------------------------------------------------
// Guia de programação
// ---------------------------------------------------------------------------
class _Guia extends ConsumerStatefulWidget {
  const _Guia();

  @override
  ConsumerState<_Guia> createState() => _GuiaState();
}

class _GuiaState extends ConsumerState<_Guia> {
  bool _atualizando = false;
  String? _url;

  @override
  void initState() {
    super.initState();
    final l = ref.read(listaAtivaProvider);
    if (l != null) {
      ref.read(sincronizadorProvider).urlEpg(l).then((u) {
        if (mounted) setState(() => _url = u);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(settingsProvider);
    final lista = ref.watch(listaAtivaProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _cartao([
          Text('URL do EPG', style: AppText.sora(13, peso: 700, cor: AppColors.mu)),
          const SizedBox(height: 6),
          Text(_url == null ? 'Nenhuma URL de guia para esta lista' : _ocultarCredenciais(_url!),
              style: AppText.sora(13, cor: AppColors.tx)),
          const SizedBox(height: 8),
          Text(
            lista?.doAdmin ?? false
                ? 'Lista enviada pelo administrador: o guia vem da própria lista.'
                : 'Para mudar a URL do guia, edite a lista em Minhas listas.',
            style: AppText.sora(12, cor: AppColors.mu),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _atualizando || lista == null
                ? null
                : () async {
                    setState(() => _atualizando = true);
                    try {
                      final n = await ref.read(sincronizadorProvider).atualizarEpg(lista);
                      ref.read(syncProvider.notifier).atualizarEpg(lista);
                      if (context.mounted) mostrarMensagem(context, n == 0 ? 'Nenhum programa encontrado no guia.' : 'Guia atualizado: $n programas.');
                    } catch (e) {
                      if (context.mounted) mostrarMensagem(context, mensagemAmigavel(e), erro: true);
                    } finally {
                      if (mounted) setState(() => _atualizando = false);
                    }
                  },
            icon: const Icon(Icons.refresh_rounded),
            label: Text(_atualizando ? 'Atualizando…' : 'Atualizar guia agora'),
          ),
        ]),
        _titulo('AJUSTE DE FUSO'),
        _cartao([
          Text('Se os horários do guia estiverem adiantados ou atrasados, ajuste aqui.',
              style: AppText.sora(13, cor: AppColors.mu)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: cfg.fusoEpgHoras <= -12 ? null : () => _fuso(cfg.fusoEpgHoras - 1),
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              SizedBox(
                width: 120,
                child: Text('${cfg.fusoEpgHoras > 0 ? '+' : ''}${cfg.fusoEpgHoras} h',
                    textAlign: TextAlign.center, style: AppText.unbounded(22, cor: AppColors.tx)),
              ),
              IconButton(
                onPressed: cfg.fusoEpgHoras >= 12 ? null : () => _fuso(cfg.fusoEpgHoras + 1),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('O ajuste vale na próxima atualização do guia.', textAlign: TextAlign.center,
              style: AppText.sora(12, cor: AppColors.mu)),
        ]),
      ],
    );
  }

  Future<void> _fuso(int h) =>
      ref.read(settingsProvider.notifier).atualizar(ref.read(settingsProvider).copyWith(fusoEpgHoras: h));

  String _ocultarCredenciais(String url) =>
      url.replaceAll(RegExp(r'(password|senha|pass)=[^&]*', caseSensitive: false), r'$1=••••');
}

// ---------------------------------------------------------------------------
// Player
// ---------------------------------------------------------------------------
class _Player extends ConsumerStatefulWidget {
  const _Player();

  @override
  ConsumerState<_Player> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<_Player> {
  late final _audio = TextEditingController(text: ref.read(settingsProvider).idiomaAudio);
  late final _legenda = TextEditingController(text: ref.read(settingsProvider).idiomaLegenda);
  late final _ua = TextEditingController(text: ref.read(settingsProvider).userAgent);

  @override
  void dispose() {
    _audio.dispose();
    _legenda.dispose();
    _ua.dispose();
    super.dispose();
  }

  Future<void> _salvar(AppSettings s) => ref.read(settingsProvider.notifier).atualizar(s);

  Widget _chips<T>(List<T> valores, T atual, String Function(T) rotulo, void Function(T) onSel) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final v in valores) ChoiceChip(label: Text(rotulo(v)), selected: v == atual, onSelected: (_) => onSel(v)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _FilmesESeries(),
        _titulo('BUFFER'),
        _cartao([
          _chips(ModoBuffer.values, s.buffer, (b) => b.rotulo, (b) => _salvar(s.copyWith(buffer: b))),
          const SizedBox(height: 8),
          Text('Use "Longo" se a internet for instável (demora um pouco mais para começar).',
              style: AppText.sora(12, cor: AppColors.mu)),
        ]),
        _titulo('FORMATO DO AO VIVO (XTREAM)'),
        _cartao([
          _chips(['ts', 'm3u8'], s.formatoXtream, (f) => '.$f', (f) => _salvar(s.copyWith(formatoXtream: f))),
          const SizedBox(height: 8),
          Text('Se um canal não abrir, o player tenta o outro formato sozinho.', style: AppText.sora(12, cor: AppColors.mu)),
        ]),
        _titulo('PROPORÇÃO PADRÃO'),
        _cartao([_chips(Proporcao.values, s.proporcao, (p) => p.rotulo, (p) => _salvar(s.copyWith(proporcao: p)))]),
        _titulo('IDIOMAS PREFERIDOS'),
        _cartao([
          TvTextField(
            controller: _audio,
            rotulo: 'Áudio (ex.: por,pt,eng)',
            icone: Icons.record_voice_over_outlined,
            onSubmitted: (v) => _salvar(s.copyWith(idiomaAudio: v.trim())),
            onChanged: (v) => _salvar(ref.read(settingsProvider).copyWith(idiomaAudio: v.trim())),
          ),
          const SizedBox(height: 12),
          TvTextField(
            controller: _legenda,
            rotulo: 'Legenda (ex.: por,pt)',
            icone: Icons.subtitles_outlined,
            onChanged: (v) => _salvar(ref.read(settingsProvider).copyWith(idiomaLegenda: v.trim())),
          ),
        ]),
        _titulo('USER-AGENT'),
        _cartao([
          TvTextField(
            controller: _ua,
            rotulo: 'User-agent personalizado (opcional)',
            dica: 'VNEXUS TV/${ref.read(deviceProfileProvider).versaoApp}',
            icone: Icons.badge_outlined,
            acao: TextInputAction.done,
            onChanged: (v) => _salvar(ref.read(settingsProvider).copyWith(userAgent: v.trim())),
          ),
          const SizedBox(height: 8),
          Text('Deixe vazio para usar o padrão. Alguns provedores exigem um user-agent específico.',
              style: AppText.sora(12, cor: AppColors.mu)),
        ]),
        _titulo('PRÉVIA NA TV AO VIVO'),
        _cartao([
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Prévia com som'),
            value: s.previaComSom,
            onChanged: (v) => _salvar(s.copyWith(previaComSom: v)),
          ),
        ]),
      ],
    );
  }
}

/// Configurações → Player → "Filmes e séries" (salvas por lista).
class _FilmesESeries extends ConsumerWidget {
  const _FilmesESeries();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(listaAtivaProvider);
    if (lista == null) return const SizedBox.shrink();
    final pv = ref.watch(preferenciasVodProvider(lista.id));
    final ctrl = ref.read(preferenciasVodProvider(lista.id).notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo('FILMES E SÉRIES'),
        _cartao([
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Reproduzir o próximo episódio automaticamente'),
            value: pv.autoProximo,
            onChanged: (v) => ctrl.atualizar(pv.copyWith(autoProximo: v)),
          ),
          const SizedBox(height: 6),
          Text('Contagem do próximo episódio', style: AppText.sora(13, cor: AppColors.mu)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final c in const [5, 10, 15])
              ChoiceChip(
                label: Text('$c s'),
                selected: pv.contagem == c,
                onSelected: pv.autoProximo ? (_) => ctrl.atualizar(pv.copyWith(contagem: c)) : null,
              ),
          ]),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pular aberturas automaticamente'),
            subtitle: const Text('Só nas séries em que o app já aprendeu onde fica a abertura.'),
            value: pv.pularAberturaAuto,
            onChanged: (v) => ctrl.atualizar(pv.copyWith(pularAberturaAuto: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Perguntar "Ainda está assistindo?"'),
            subtitle: const Text('Depois de 3 episódios seguidos sem usar o controle.'),
            value: pv.perguntarAssistindo,
            onChanged: (v) => ctrl.atualizar(pv.copyWith(perguntarAssistindo: v)),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final n = await ref.read(catalogoRepositoryProvider).apagarMarcacoes(lista.id);
              if (context.mounted) {
                mostrarMensagem(context, n == 0 ? 'Nenhuma abertura aprendida ainda.' : 'Aberturas aprendidas apagadas.');
              }
            },
            icon: const Icon(Icons.delete_sweep_outlined),
            label: const Text('Apagar aberturas aprendidas'),
          ),
        ]),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Controle parental
// ---------------------------------------------------------------------------
class _Parental extends ConsumerStatefulWidget {
  const _Parental();

  @override
  ConsumerState<_Parental> createState() => _ParentalState();
}

class _ParentalState extends ConsumerState<_Parental> {
  bool _liberado = false;
  TipoConteudo _tipo = TipoConteudo.aoVivo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ok = await pedirPin(context, ref, titulo: 'Controle parental');
      if (!mounted) return;
      if (ok) {
        setState(() => _liberado = true);
      } else {
        Navigator.of(context).maybePop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_liberado) return const Padding(padding: EdgeInsets.all(40), child: Carregando());
    final s = ref.watch(settingsProvider);
    final parental = ref.watch(parentalProvider);
    final lista = ref.watch(listaAtivaProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _cartao([
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bloquear conteúdo adulto automaticamente'),
            subtitle: const Text('Categorias com "adult", "xxx", "+18" ou "adulto" pedem o PIN.'),
            value: s.bloquearAdulto,
            onChanged: (v) => ref.read(settingsProvider.notifier).atualizar(s.copyWith(bloquearAdulto: v)),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: () => mostrarCriarPin(context, ref),
              icon: const Icon(Icons.pin_outlined),
              label: const Text('Alterar PIN'),
            ),
            OutlinedButton.icon(
              onPressed: () => ref.read(parentalProvider.notifier).bloquearDeNovo(),
              icon: const Icon(Icons.lock_outline_rounded),
              label: const Text('Bloquear agora'),
            ),
          ]),
        ]),
        _titulo('BLOQUEAR CATEGORIAS'),
        Wrap(spacing: 8, children: [
          for (final t in TipoConteudo.values)
            ChoiceChip(
              label: Text(switch (t) {
                TipoConteudo.aoVivo => 'TV ao vivo',
                TipoConteudo.filme => 'Filmes',
                TipoConteudo.serie => 'Séries',
              }),
              selected: _tipo == t,
              onSelected: (_) => setState(() => _tipo = t),
            ),
        ]),
        const SizedBox(height: 12),
        if (lista == null)
          const Text('Nenhuma lista ativa.')
        else
          FutureBuilder(
            future: ref.read(catalogoRepositoryProvider).categorias(lista.id, _tipo),
            builder: (ctx, snap) {
              final cats = snap.data ?? const [];
              if (snap.connectionState != ConnectionState.done) return const Carregando();
              if (cats.isEmpty) return const Text('Nenhuma categoria.');
              return _cartao([
                for (final c in cats)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(c.nome),
                    subtitle: c.adulto && s.bloquearAdulto ? const Text('Bloqueada automaticamente (adulto)') : null,
                    value: parental.marcadas.contains('${_tipo.codigo}:${c.extId}') || (c.adulto && s.bloquearAdulto),
                    onChanged: c.adulto && s.bloquearAdulto
                        ? null
                        : (_) => ref.read(parentalProvider.notifier).alternarCategoria(_tipo, c.extId),
                  ),
              ]);
            },
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Aparência, idioma e sobre
// ---------------------------------------------------------------------------
class _Aparencia extends ConsumerWidget {
  const _Aparencia();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    return _cartao([
      Text('Cor de destaque', style: AppText.sora(15, peso: 700, cor: AppColors.tx)),
      const SizedBox(height: 4),
      Text('Usada no foco, nos botões e nas barras do app inteiro.', style: AppText.sora(12, cor: AppColors.mu)),
      const SizedBox(height: 16),
      Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          for (final c in CorDestaque.values)
            FocusCard(
              selecionado: s.destaque == c,
              onTap: () => ref.read(settingsProvider.notifier).atualizar(s.copyWith(destaque: c)),
              child: Container(
                width: 130,
                padding: const EdgeInsets.all(14),
                color: AppColors.card,
                child: Column(children: [
                  CircleAvatar(radius: 22, backgroundColor: c.cor,
                      child: s.destaque == c ? const Icon(Icons.check_rounded, color: Colors.black) : null),
                  const SizedBox(height: 10),
                  Text(c.rotulo, style: AppText.sora(14, peso: 600, cor: AppColors.tx)),
                ]),
              ),
            ),
        ],
      ),
    ]);
  }
}

class _Idioma extends StatelessWidget {
  const _Idioma();

  @override
  Widget build(BuildContext context) => _cartao([
    const ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.check_circle_rounded),
      title: Text('Português (Brasil)'),
      subtitle: Text('Outros idiomas chegam em versões futuras.'),
    ),
  ]);
}

class _Sobre extends ConsumerWidget {
  const _Sobre();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = ref.watch(deviceProfileProvider);
    final whats = ref.watch(whatsappSuporteProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: LogoVnexus(altura: 110)),
        const SizedBox(height: 16),
        _cartao([
          LinhaInfo('Versão', AppVersao.rotulo),
          LinhaInfo('Aparelho', perfil.modelo),
          LinhaInfo('WhatsApp de suporte', formatarWhatsapp(whats)),
        ]),
        const SizedBox(height: 12),
        _cartao([Text(AppConst.avisoLegal, style: AppText.sora(14, cor: AppColors.tx, altura: 1.5))]),
        const SizedBox(height: 16),
        const Center(child: SuporteWhatsapp()),
      ],
    );
  }
}
