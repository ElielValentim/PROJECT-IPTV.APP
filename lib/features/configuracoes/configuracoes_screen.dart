import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/device/device_profile.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/versao.dart';
import '../../core/tv/entrada_windows.dart';
import '../../core/tv/focus_card.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/tv/vizinhos_foco.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/suporte_whatsapp.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/listas_store.dart';
import '../../data/local/preferencias_vod.dart';
import '../../data/local/preferences.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/regra_aparelho.dart';
import '../../data/supabase/regras_acesso.dart';
import '../../data/supabase/auth_repository.dart';
import '../../data/local/armazenamento_seguro.dart';
import '../../router/rotas.dart';
import '../acesso/layout_acesso.dart';
import '../auth/alterar_senha_screen.dart';
import '../conteudo/providers.dart';
import '../../data/iptv/net/http_lista.dart';
import '../conexao/teste_conexao_screen.dart';
import '../sugestoes/sugestao_screen.dart';
import '../listas/diagnostico_screen.dart';
import '../listas/listas_controller.dart';

/// Seções das configurações (abas, como `V.settings` do protótipo).
enum SecaoConfig {
  conta('Minha conta', Icons.person_outline_rounded, 'Seu acesso ao VNEXUS TV, liberado pelo administrador.'),
  listas('Listas', Icons.format_list_bulleted_rounded, 'Listas enviadas pelo administrador e as suas.'),
  guia('Guia EPG', Icons.event_note_outlined, 'Fonte e fuso do guia de programação.'),
  player('Player', Icons.play_arrow_rounded, 'Ajustes de reprodução.'),
  parental('Controle parental', Icons.shield_outlined, 'Proteja categorias e conteúdo adulto com PIN.'),
  aparencia('Aparência', Icons.palette_outlined, 'Cor de destaque e animações.'),
  idioma('Idioma', Icons.language_rounded, 'Idioma do app.'),
  sobre('Sobre', Icons.info_outline_rounded, 'Versão e suporte.');

  const SecaoConfig(this.titulo, this.icone, this.descricao);
  final String titulo;
  final IconData icone;
  final String descricao;
}

final _secaoConfigProvider = StateProvider<SecaoConfig>((ref) => SecaoConfig.conta);

class ConfiguracoesScreen extends ConsumerWidget {
  const ConfiguracoesScreen({super.key, this.inicial});
  final SecaoConfig? inicial;

  Widget _corpo(SecaoConfig secao) => switch (secao) {
    SecaoConfig.conta => const _Conta(),
    SecaoConfig.listas => const _Listas(),
    SecaoConfig.guia => const _Guia(),
    SecaoConfig.player => const _Player(),
    SecaoConfig.parental => const _Parental(),
    SecaoConfig.aparencia => const _Aparencia(),
    SecaoConfig.idioma => const _Idioma(),
    SecaoConfig.sobre => const _Sobre(),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tv = ref.watch(isTvProvider);
    if (inicial != null && ref.read(_secaoConfigProvider) != inicial) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(_secaoConfigProvider.notifier).state = inicial!);
    }
    final secao = ref.watch(_secaoConfigProvider);
    void escolher(SecaoConfig s) => ref.read(_secaoConfigProvider.notifier).state = s;
    return ConfiguracoesView(
      tv: tv,
      secao: secao,
      onSecao: escolher,
      onBuscar: () => context.go(Rotas.busca),
      corpo: _corpo(secao),
    );
  }
}

/// Parte visual das Configurações (abas + corpo) — usada também nas capturas.
class ConfiguracoesView extends StatelessWidget {
  const ConfiguracoesView({super.key, required this.secao, required this.onSecao, required this.corpo, this.tv = false, this.onBuscar});
  final SecaoConfig secao;
  final ValueChanged<SecaoConfig> onSecao;
  final Widget corpo;
  final bool tv;
  final VoidCallback? onBuscar;

  Widget _botaoSecao(BuildContext context, SecaoConfig s, {bool autofocus = false}) {
    final acc = vnAcc(context);
    final on = s == secao;
    return VnFoco(
      raio: 14,
      autofocus: autofocus,
      onTap: () => onSecao(s),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: tv ? 16 : 13, vertical: tv ? 13 : 9),
        decoration: BoxDecoration(color: on ? VnCor.card : Colors.transparent, borderRadius: BorderRadius.circular(14)),
        child: Row(
          mainAxisSize: tv ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(s.icone, size: 20, color: on ? acc : VnCor.catTx),
            const SizedBox(width: 12),
            Text(s.titulo, style: VnTipo.sora(tv ? 14 : 12.5, peso: on ? 600 : 400, cor: on ? Colors.white : VnCor.catTx)),
          ],
        ),
      ),
    );
  }

  Widget _cabecalhoSecao() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(secao.titulo, style: VnTipo.unbounded(19, peso: 700)),
      const SizedBox(height: 6),
      Text(secao.descricao, style: VnTipo.sora(13, cor: VnCor.mu)),
      const SizedBox(height: 20),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (!tv) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 30),
        children: [
          VnHeader(titulo: 'Configurações', onBuscar: onBuscar),
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: VnEsp.lateralCel),
              itemCount: SecaoConfig.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 4),
              itemBuilder: (_, i) => Center(child: _botaoSecao(context, SecaoConfig.values[i])),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: VnEsp.lateralCel),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_cabecalhoSecao(), corpo]),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const VnHeader(titulo: 'Configurações', tv: true),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(VnEsp.lateralTv, 0, VnEsp.lateralTv, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 250,
                  child: FocusTraversalGroup(
                    child: ListView(
                      children: [
                        for (final s in SecaoConfig.values)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: _botaoSecao(context, s, autofocus: s == secao),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 26),
                Expanded(
                  child: FocusTraversalGroup(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 30, right: 6),
                      children: [_cabecalhoSecao(), corpo],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Rota antiga `/ajustes/:secao`: abre as Configurações já na seção.
class SecaoConfigScreen extends StatelessWidget {
  const SecaoConfigScreen({super.key, required this.secao});
  final SecaoConfig secao;

  @override
  Widget build(BuildContext context) => Scaffold(body: SafeArea(child: ConfiguracoesScreen(inicial: secao)));
}

/// Cartão das seções (`.st-card` / `.srow`).
Widget _cartao(List<Widget> filhos) => Container(
  margin: const EdgeInsets.only(bottom: 8),
  padding: const EdgeInsets.all(18),
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(22),
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0x14FFFFFF), Color(0x06FFFFFF)],
    ),
    border: Border.all(color: VnCor.linha),
  ),
  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: filhos),
);

/// Rótulo de grupo (`APARELHOS CONECTADOS`).
Widget _titulo(String t) => Padding(
  padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
  child: Text(t.toUpperCase(), style: VnTipo.sora(11, peso: 500, cor: VnCor.mu, espacamento: 1.6)),
);

/// Selo com contorno colorido (`ATIVO`, `ESTE`).
Widget _selo(String t, Color c) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: c, width: 1.5)),
  child: Text(t, style: VnTipo.sora(11.5, peso: 700, cor: c)),
);

/// Selo "ESTE" e/ou o botão "Desconectar" (`.btn.sm` do protótipo).
Widget? _direitaAparelho(Widget? selo, VoidCallback? desconectar) {
  if (desconectar == null) return selo;
  final botao = VnBotao(texto: 'Desconectar', pequeno: true, onTap: desconectar);
  if (selo == null) return botao;
  return Row(mainAxisSize: MainAxisSize.min, children: [selo, const SizedBox(width: 10), botao]);
}

/// Bloco "Mensal / plano" do cartão da conta.
Widget _bloco(String valor, String rotulo) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  decoration: BoxDecoration(color: const Color(0x40000000), borderRadius: BorderRadius.circular(14)),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis, style: VnTipo.sora(17, peso: 700)),
      Text(rotulo, style: VnTipo.sora(11.5, cor: VnCor.mu)),
    ],
  ),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(acessoProvider);
    final info = estado.info;
    final prefs = ref.read(sharedPrefsProvider);
    final nomeAparelho = prefs.getString('aparelho.nome') ?? ref.read(deviceProfileProvider).nomeSugerido;

    final tv = ref.watch(isTvProvider);
    final listas = ref.watch(listasProvider).listas.length;
    String venceTexto() {
      final d = estado.diasParaVencer;
      if (info?.isAdmin ?? false) return 'administrador';
      if (d == null) return 'vencimento';
      if (info?.testeAte != null) return d <= 0 ? 'termina hoje' : 'termina em $d dia${d == 1 ? '' : 's'}';
      if (d < 0) return 'vencida';
      return d == 0 ? 'vence hoje' : 'vence em $d dia${d == 1 ? '' : 's'}';
    }

    final emUso = info?.aparelhos.where((a) => a.ativo).length ?? 0;
    // "Desconectar" (o FAQ do protótipo promete): só quando o verificar_acesso
    // traz o id de cada aparelho (contrato do painel, com remover_aparelho).
    final podeRemover = !estado.modoDesenvolvedor && RegraAparelho.remocaoDisponivel(info);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (estado.modoDesenvolvedor)
          _cartao([
            const Text('Modo desenvolvedor: o app foi compilado sem o Supabase (env.json). '
                'Login e controle de acesso estão desligados.'),
          ]),
        if (info != null)
          ContaView(
            tv: tv,
            usuario: info.usuario ?? '—',
            nome: info.nome,
            admin: info.isAdmin,
            status: info.isAdmin ? 'ADMIN' : _status(info.statusPerfil).toUpperCase(),
            bloqueado: info.statusPerfil == 'bloqueado',
            plano: info.planoNome ?? '—',
            vencimento: info.vencimento == null
                ? '—'
                : '${info.vencimento!.day.toString().padLeft(2, '0')}/${info.vencimento!.month.toString().padLeft(2, '0')}',
            venceTexto: venceTexto(),
            teste: info.testeAte == null || info.isAdmin ? null : 'Teste grátis até ${RegrasAcesso.dataHoraBr(info.testeAte!)}',
            telasEmUso: emUso,
            telas: info.telasPermitidas,
            listas: listas,
            offline: estado.offline,
            aparelhos: [
              for (final a in info.aparelhos)
                (
                  '${a.nome} · ${a.plataformaRotulo}',
                  a.atual
                      ? 'Este aparelho · agora'
                      : (a.ultimoAcesso == null ? 'ativo' : 'Último acesso ${formatarData(a.ultimoAcesso!.toLocal())}'),
                  a.atual,
                ),
            ],
            desconectar: [
              for (final a in info.aparelhos)
                podeRemover && a.id != null ? () => _desconectar(context, ref, a.id!, atual: a.atual) : null,
            ],
            onRenovar: () => abrirWhatsappSuporte(context, ref),
            onAlterarSenha: estado.modoDesenvolvedor || ref.watch(authRepositoryProvider).uid == null
                ? null
                : () => AlterarSenhaScreen.abrir(context),
            onSair: estado.modoDesenvolvedor
                ? null
                : () async {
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
          ),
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
      ],
    );
  }

  /// Fora do protótipo: confirmação e o fluxo real (o protótipo só mostra o toast).
  Future<void> _desconectar(BuildContext context, WidgetRef ref, String aparelhoId, {required bool atual}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Desconectar este aparelho?'),
        content: const Text('Ele vai sair da conta e precisará entrar de novo.'),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Desconectar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(acessoProvider.notifier).removerAparelho(aparelhoId, atual: atual);
      // Texto do protótipo (`data-v="Aparelho desconectado"`).
      if (!atual && context.mounted) mostrarMensagem(context, 'Aparelho desconectado');
    } catch (e) {
      if (context.mounted) mostrarMensagem(context, mensagemAmigavel(e), erro: true);
    }
  }

  Future<void> _renomear(BuildContext context, WidgetRef ref, String atual) async {
    final ctrl = TextEditingController(text: atual);
    final novo = await showDialog<String>(
      context: context,
      builder: (ctx) => VizinhosFoco(vizinhos: VizinhosFoco.dialogo, child: AlertDialog(
        title: const Text('Nome do aparelho'),
        content: VizinhosFoco.marca('campo', TvTextField(controller: ctrl, rotulo: 'Nome', autofocus: true, acao: TextInputAction.done,
            onSubmitted: (v) => Navigator.pop(ctx, v))),
        actions: [
          VizinhosFoco.marca('cancelar', TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar'))),
          VizinhosFoco.marca('principal', FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Salvar'))),
        ],
      )),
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
    final comLogin = ref.watch(uidContaProvider)() != null;
    final daConta = estado.daConta;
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
                    )
                  else if (comLogin)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        l.naConta ? 'Guardada na sua conta, em todos os seus aparelhos' : 'Só neste aparelho',
                        style: AppText.sora(12, cor: AppColors.mu),
                      ),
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
                    // Fora do protótipo (APP-10): pedir a remoção e guardar na conta.
                    if (l.doAdmin && l.naConta)
                      OutlinedButton.icon(
                        onPressed: () => _pedirRemocao(context, ref),
                        icon: const Icon(Icons.outgoing_mail),
                        label: const Text('Pedir remoção'),
                      ),
                    if (comLogin && daConta == null && estado.erroConta == null && !l.naConta && l.tipo != TipoLista.arquivo)
                      OutlinedButton.icon(
                        onPressed: () => _guardarNaConta(context, ref, l),
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: const Text('Guardar na minha conta'),
                      ),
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
                              content: Text(
                                l.naConta
                                    ? 'A lista "${l.nome}" será removida da sua conta e de todos os seus aparelhos. '
                                          'Seus favoritos e o "Continuar assistindo" voltam quando você adicionar outra lista com os mesmos títulos.'
                                    : 'A lista "${l.nome}", seus favoritos e o histórico dela serão apagados deste aparelho.',
                              ),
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
        // Uma lista por conta: outra só entra depois que esta sair.
        if (daConta == null || !comLogin)
          FilledButton.icon(
            onPressed: () => context.push(Rotas.conectarLista),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Adicionar lista'),
          )
        else
          Text(
            daConta.doAdmin
                ? 'Sua conta usa uma lista por vez. Para adicionar a sua, peça a remoção da lista enviada pelo administrador.'
                : 'Sua conta usa uma lista por vez. Para usar outra, edite ou remova a atual.',
            style: AppText.sora(13, cor: AppColors.mu),
          ),
      ],
    );
  }
}

Future<bool> _confirmar(BuildContext context, {required String titulo, required String texto, required String acao}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(acao)),
        ],
      ),
    ) ??
    false;

Future<void> _pedirRemocao(BuildContext context, WidgetRef ref) async {
  final ok = await _confirmar(
    context,
    titulo: 'Pedir a remoção da lista?',
    texto: 'O administrador recebe o seu pedido. Até ele remover, a lista continua funcionando. Depois você pode adicionar a sua.',
    acao: 'Pedir remoção',
  );
  if (!ok) return;
  try {
    final novo = await ref.read(listasProvider.notifier).pedirRemocao();
    if (context.mounted) {
      mostrarMensagem(context, novo ? 'Pedido enviado ao administrador.' : 'Seu pedido já foi enviado. Aguarde o administrador.');
    }
  } catch (e) {
    if (context.mounted) mostrarMensagem(context, mensagemAmigavel(e), erro: true);
  }
}

/// A lista pode ser de outra pessoa que usou este aparelho: só sobe para a conta
/// com a confirmação de quem está logado.
Future<void> _guardarNaConta(BuildContext context, WidgetRef ref, ListaConfig l) async {
  final ok = await _confirmar(
    context,
    titulo: 'Esta lista é sua?',
    texto: 'A lista "${l.nome}", com o usuário e a senha dela, será guardada na sua conta e vai aparecer em todos os seus aparelhos. '
        'Confirme só se a lista for sua.',
    acao: 'É minha, guardar',
  );
  if (!ok) return;
  try {
    await ref.read(listasProvider.notifier).guardarNaConta(l.id);
    if (context.mounted) mostrarMensagem(context, 'Lista guardada na sua conta.');
  } catch (e) {
    if (context.mounted) mostrarMensagem(context, mensagemAmigavel(e), erro: true);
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
          VnLinhaConfig(
            titulo: 'Prévia com som',
            valor: s.previaComSom,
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
    // Só lê: abrir esta tela não grava nada (grava apenas quando o usuário muda algo).
    final pv = ref.watch(preferenciasVodProvider(lista.id));
    final ctrl = ref.read(preferenciasVodProvider(lista.id).notifier);
    final cfg = ref.watch(settingsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo('Filmes e séries'),
        VnLinhaConfig(
          titulo: 'Reproduzir o próximo episódio automaticamente',
          subtitulo: 'No início dos créditos aparece o próximo episódio com contagem.',
          valor: pv.autoProximo,
          onChanged: (v) => ctrl.atualizar(pv.copyWith(autoProximo: v)),
        ),
        VnLinhaConfig(
          titulo: 'Contagem do próximo episódio',
          direita: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in const [5, 10, 15])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: VnChip(
                    texto: '$c s',
                    ativo: pv.contagem == c,
                    onTap: pv.autoProximo ? () => ctrl.atualizar(pv.copyWith(contagem: c)) : null,
                  ),
                ),
            ],
          ),
        ),
        VnLinhaConfig(
          titulo: 'Pular aberturas automaticamente',
          subtitulo: 'Depois que você pula a abertura de uma série uma vez, o app pula sozinho nos próximos episódios.',
          valor: pv.pularAberturaAuto,
          onChanged: (v) => ctrl.atualizar(pv.copyWith(pularAberturaAuto: v, seriesSemPuloAuto: v ? const {} : null)),
        ),
        VnLinhaConfig(
          titulo: 'Continuar de onde parou automaticamente',
          subtitulo: 'Desligado, o app pergunta "Continuar ou começar do início?".',
          valor: pv.retomarAuto,
          onChanged: (v) => ctrl.atualizar(pv.copyWith(retomarAuto: v)),
        ),
        VnLinhaConfig(
          titulo: 'Lembrar áudio e legenda por série',
          subtitulo: 'A escolha feita num episódio vale para os próximos da mesma série.',
          valor: pv.lembrarFaixas,
          onChanged: (v) => ctrl.atualizar(pv.copyWith(lembrarFaixas: v)),
        ),
        VnLinhaConfig(
          titulo: 'Perguntar "Ainda está assistindo?"',
          subtitulo: 'Depois de 3 episódios seguidos sem usar o controle.',
          valor: pv.perguntarAssistindo,
          onChanged: (v) => ctrl.atualizar(pv.copyWith(perguntarAssistindo: v)),
        ),
        VnLinhaConfig(
          titulo: 'Prévia automática dos canais',
          subtitulo: 'Na TV ao vivo, o canal em foco toca na janelinha de prévia.',
          valor: cfg.previaAutomatica,
          onChanged: (v) => ref.read(settingsProvider.notifier).atualizar(cfg.copyWith(previaAutomatica: v)),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            VnBotao(
              texto: 'Restaurar padrões',
              icone: Icons.restart_alt_rounded,
              pequeno: true,
              onTap: () async {
                await ctrl.restaurar();
                await ref.read(settingsProvider.notifier).restaurarPlayer();
                if (context.mounted) mostrarMensagem(context, 'Padrões de fábrica restaurados.');
              },
            ),
            VnBotao(
              texto: 'Apagar aberturas aprendidas',
              icone: Icons.delete_sweep_outlined,
              pequeno: true,
              onTap: () async {
                final n = await ref.read(catalogoRepositoryProvider).apagarMarcacoes(lista.id);
                if (context.mounted) {
                  mostrarMensagem(context, n == 0 ? 'Nenhuma abertura aprendida ainda.' : 'Aberturas aprendidas apagadas.');
                }
              },
            ),
          ],
        ),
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
          VnLinhaConfig(
            titulo: 'Bloquear conteúdo adulto automaticamente',
            subtitulo: 'Categorias com "adult", "xxx", "+18" ou "adulto" pedem o PIN.',
            valor: s.bloquearAdulto,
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
      const SizedBox(height: 18),
      VnLinhaConfig(
        titulo: 'Reduzir animações',
        subtitulo: DeviceProfile.aparelhoFraco
            ? 'Ligado automaticamente: este aparelho tem pouca memória. Troca o carrossel 3D por um deslize simples.'
            : 'Troca o carrossel 3D por um deslize simples (recomendado em TV Box fraca).',
        valor: s.reduzirAnimacoes,
        onChanged: (v) => ref.read(settingsProvider.notifier).atualizar(s.copyWith(reduzirAnimacoes: v)),
      ),
      // Fora do protótipo (APP-17), só no Windows.
      if (entradaWindows)
        VnLinhaConfig(
          titulo: 'Mostrar teclas na tela da busca',
          subtitulo: 'Letras e números para clicar com o mouse ou usar com as setas. O teclado do computador continua funcionando.',
          valor: s.teclasNaBusca,
          onChanged: (v) => ref.read(settingsProvider.notifier).atualizar(s.copyWith(teclasNaBusca: v)),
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
        // Fora do protótipo (APP-15).
        VnLinhaConfig(
          titulo: 'Testar conexão',
          subtitulo: 'Velocidade e tempo de resposta da internet deste aparelho.',
          direita: const Icon(Icons.chevron_right_rounded, color: VnCor.mu),
          onTap: () => TesteConexaoScreen.abrir(context),
        ),
        // Fora do protótipo (APP-11); a TV fica sem a opção.
        if (SugestaoScreen.disponivel(perfil))
          VnLinhaConfig(
            titulo: 'Enviar sugestão ou problema',
            subtitulo: 'Conte o que podemos melhorar ou o que não funcionou.',
            direita: const Icon(Icons.chevron_right_rounded, color: VnCor.mu),
            onTap: () => SugestaoScreen.abrir(context),
          ),
        const SizedBox(height: 4),
        _cartao([Text(AppConst.avisoLegal, style: AppText.sora(14, cor: AppColors.tx, altura: 1.5))]),
        const SizedBox(height: 16),
        const Center(child: SuporteWhatsapp()),
      ],
    );
  }
}


/// Cartão "Minha conta" + aparelhos conectados (parte visual, sem provedores).
class ContaView extends StatelessWidget {
  const ContaView({
    super.key,
    required this.usuario,
    required this.status,
    required this.plano,
    required this.vencimento,
    required this.venceTexto,
    required this.telasEmUso,
    required this.telas,
    required this.listas,
    this.nome,
    this.admin = false,
    this.bloqueado = false,
    this.offline = false,
    this.aparelhos = const [],
    this.desconectar = const [],
    this.teste,
    this.onRenovar,
    this.onAlterarSenha,
    this.onSair,
    this.tv = false,
  });

  final String usuario;
  final String? nome;
  final bool admin;
  final String status;
  final bool bloqueado;
  final String plano;
  final String vencimento;
  final String venceTexto;

  /// "Teste grátis até dd/mm, hh:mm"; nulo = mensalidade comum.
  final String? teste;
  final int telasEmUso;
  final int telas;
  final int listas;
  final bool offline;

  /// (título, subtítulo, este aparelho)
  final List<(String, String, bool)> aparelhos;

  /// Ação "Desconectar" de cada aparelho (mesma ordem de [aparelhos]); nulo = sem botão.
  final List<VoidCallback?> desconectar;
  final VoidCallback? onRenovar;

  /// Fora do protótipo (APP-22).
  final VoidCallback? onAlterarSenha;
  final VoidCallback? onSair;
  final bool tv;

  @override
  Widget build(BuildContext context) {
    const verde = Color(0xFF34D399);
    final blocos = [
      _bloco(plano, 'plano'),
      _bloco(vencimento, venceTexto),
      _bloco('$telasEmUso / $telas', 'telas em uso'),
      _bloco('$listas', listas == 1 ? 'lista' : 'listas'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _cartao([
          Row(
            children: [
              VnAvatar(letra: usuario.isEmpty ? 'P' : usuario.substring(0, 1), tamanho: tv ? 56 : 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('@$usuario', style: VnTipo.sora(tv ? 17 : 15, peso: 700)),
                    Text(
                      [if (nome != null && nome!.isNotEmpty) nome!, admin ? 'administrador' : 'liberado pelo administrador'].join(' · '),
                      style: VnTipo.sora(12.5, cor: VnCor.mu),
                    ),
                  ],
                ),
              ),
              _selo(status, bloqueado ? VnCor.erro : verde),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final colunas = c.maxWidth > 560 ? 4 : 2;
              final w = (c.maxWidth - 10 * (colunas - 1)) / colunas;
              return Wrap(spacing: 10, runSpacing: 10, children: [for (final b in blocos) SizedBox(width: w, child: b)]);
            },
          ),
          if (teste != null) ...[
            const SizedBox(height: 12),
            Text(teste!, style: VnTipo.sora(13, peso: 600, cor: VnCor.ambar)),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (!admin && onRenovar != null) VnBotao(texto: teste == null ? 'Renovar mensalidade' : 'Assinar', primario: true, pequeno: true, onTap: onRenovar!),
              if (onAlterarSenha != null) VnBotao(texto: 'Alterar senha', pequeno: true, onTap: onAlterarSenha!),
              if (onSair != null) VnBotao(texto: 'Sair da conta', pequeno: true, onTap: onSair!),
            ],
          ),
          if (offline) ...[
            const SizedBox(height: 10),
            Text('Sem conexão com o servidor (modo offline).', style: VnTipo.sora(12, cor: VnCor.mu)),
          ],
        ]),
        _titulo('Aparelhos conectados'),
        for (final (i, (t, sub, atual)) in aparelhos.indexed)
          VnLinhaConfig(
            titulo: t,
            subtitulo: sub,
            direita: _direitaAparelho(atual ? _selo('ESTE', verde) : null, i < desconectar.length ? desconectar[i] : null),
          ),
        if (aparelhos.isEmpty) Text('Nenhum aparelho registrado.', style: VnTipo.sora(13, cor: VnCor.mu)),
      ],
    );
  }
}
