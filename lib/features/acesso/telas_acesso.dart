import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/local/armazenamento_seguro.dart';
import '../../data/local/preferences.dart';
import '../../data/atualizacao/atualizacao_controller.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/auth_repository.dart';
import '../../data/supabase/modelos_acesso.dart';
import '../../data/supabase/regras_acesso.dart';
import '../atualizacao/telas_atualizacao.dart';
import 'layout_acesso.dart';

/// Botões comuns: "Verificar agora" e "Sair".
class _AcoesAcesso extends ConsumerStatefulWidget {
  const _AcoesAcesso({this.rotuloVerificar = 'Verificar agora', this.mostrarSair = true});
  final String rotuloVerificar;
  final bool mostrarSair;

  @override
  ConsumerState<_AcoesAcesso> createState() => _AcoesAcessoState();
}

class _AcoesAcessoState extends ConsumerState<_AcoesAcesso> {
  bool _verificando = false;

  Future<void> _verificar() async {
    setState(() => _verificando = true);
    await ref.read(acessoProvider.notifier).verificar();
    if (mounted) setState(() => _verificando = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      _verificando
          ? const Padding(padding: EdgeInsets.all(12), child: VnGiro(tamanho: 24, espessura: 2.5))
          : VnBotao(texto: widget.rotuloVerificar, icone: Icons.refresh_rounded, primario: true, autofocus: true, onTap: _verificar),
      if (widget.mostrarSair) ...[
        const SizedBox(height: 10),
        VnBotao(texto: 'Sair', onTap: () => ref.read(acessoProvider.notifier).sair()),
      ],
    ],
  );
}

class AguardandoScreen extends ConsumerWidget {
  const AguardandoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(acessoProvider.select((a) => a.info?.usuario));
    // Texto definido no painel (`config_app.mensagem_aguardando`, tempo real).
    final texto = ref.watch(acessoProvider.select((a) => a.config.mensagemAguardando));
    return LayoutAcesso(
      icone: Icons.hourglass_top_rounded,
      titulo: 'Cadastro enviado!',
      mensagem: usuario == null ? texto : '$texto\n\nSeu usuário: $usuario',
      mensagemWhatsapp: usuario == null
          ? 'Olá! Acabei de criar minha conta no VNEXUS TV.'
          : 'Olá! Acabei de criar minha conta no VNEXUS TV. Meu usuário é $usuario.',
      filhos: const [
        LinhaInfo('Status', 'Aguardando liberação', corValor: VnCor.ambar, ponto: true),
        SizedBox(height: 12),
        _AcoesAcesso(),
      ],
    );
  }
}

class BloqueadoScreen extends ConsumerWidget {
  const BloqueadoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(acessoProvider.select((a) => a.info));
    final motivo = info?.motivoBloqueio;
    return LayoutAcesso(
      icone: Icons.block_rounded,
      corIcone: VnCor.erro,
      titulo: 'Acesso bloqueado',
      mensagem: motivo == null
          ? 'O seu acesso ao VNEXUS TV foi bloqueado pelo administrador. '
                'Fale com o suporte para saber mais.'
          : 'O seu acesso foi bloqueado.\nMotivo: $motivo',
      mensagemWhatsapp:
          'Olá! Meu acesso ao VNEXUS TV está bloqueado. Usuário: ${info?.usuario ?? ''}',
      filhos: const [_AcoesAcesso()],
    );
  }
}

class VencidoScreen extends ConsumerWidget {
  const VencidoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(acessoProvider.select((a) => a.info));
    final teste = info?.testeAte;
    if (teste != null) {
      return LayoutAcesso(
        icone: Icons.event_busy_rounded,
        corIcone: VnCor.erro,
        titulo: 'Seu teste grátis terminou',
        mensagem:
            'Para continuar usando o VNEXUS TV, assine pelo WhatsApp: assim que o '
            'pagamento for registrado, o app libera sozinho.',
        mensagemWhatsapp: 'Olá! Meu teste grátis do VNEXUS TV terminou e quero assinar. Usuário: ${info?.usuario ?? ''}',
        rotuloWhatsapp: 'Assinar pelo WhatsApp',
        botaoNoWindows: true,
        filhos: [
          LinhaInfo('Usuário', info?.usuario ?? '—'),
          LinhaInfo('Plano', info?.planoNome ?? 'Teste grátis'),
          LinhaInfo('Terminou em', RegrasAcesso.dataHoraBr(teste), corValor: VnCor.erro),
          const SizedBox(height: 18),
          const _AcoesAcesso(rotuloVerificar: 'Já paguei — verificar'),
        ],
      );
    }
    return LayoutAcesso(
      icone: Icons.event_busy_rounded,
      corIcone: VnCor.erro,
      titulo: 'Mensalidade vencida',
      mensagem:
          'A mensalidade do aplicativo venceu. Renove pelo WhatsApp: assim que o '
          'pagamento for registrado, o app libera sozinho.',
      mensagemWhatsapp:
          'Olá! Quero renovar minha mensalidade do VNEXUS TV. Usuário: ${info?.usuario ?? ''}',
      rotuloWhatsapp: 'Renovar pelo WhatsApp',
      filhos: [
        LinhaInfo('Usuário', info?.usuario ?? '—'),
        LinhaInfo('Plano', info?.planoNome ?? '—'),
        LinhaInfo('Vencimento', formatarData(info?.vencimento), corValor: VnCor.erro),
        const SizedBox(height: 18),
        const _AcoesAcesso(rotuloVerificar: 'Já paguei — verificar'),
      ],
    );
  }
}

class ManutencaoScreen extends ConsumerWidget {
  const ManutencaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final msg = ref.watch(acessoProvider.select((a) => a.config.mensagemManutencao));
    return LayoutAcesso(
      icone: Icons.build_circle_outlined,
      titulo: 'Em manutenção',
      mensagem: msg.isEmpty
          ? 'Estamos melhorando o VNEXUS TV. Volte em alguns minutos.'
          : msg,
      filhos: const [
        _AcoesAcesso(rotuloVerificar: 'Tentar novamente', mostrarSair: false),
      ],
    );
  }
}

class AtualizacaoScreen extends ConsumerWidget {
  const AtualizacaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final minima = ref.watch(acessoProvider.select((a) => a.config.versaoMinima));
    final atual = ref.watch(deviceProfileProvider).versaoApp;
    // Versão publicada no painel (API pública): baixa e instala daqui mesmo.
    final publicada = ref.watch(atualizacaoProvider.select((e) => e.publicada));
    final podeBaixar = publicada != null && publicada.disponivel && (publicada.link != null || publicada.formas.isNotEmpty);
    final nova = publicada?.versao ?? minima;
    return PopScope(
      // Bloqueia o app: o Voltar não sai daqui.
      canPop: false,
      child: LayoutAcesso(
        icone: Icons.system_update_rounded,
        titulo: 'Atualização obrigatória',
        mensagem: podeBaixar
            ? 'Para continuar usando o VNEXUS TV, instale a versão $nova.'
                  '${publicada.notas == null ? '' : '\n\n${publicada.notas}'}'
            : 'Esta versão do VNEXUS TV ($atual) não é mais suportada. Instale a '
                  'versão $minima ou mais nova. Peça o link de atualização no WhatsApp.',
        mensagemWhatsapp: 'Olá! Preciso atualizar o VNEXUS TV.',
        filhos: [
          if (podeBaixar)
            const PainelBaixarAtualizacao()
          else
            const _AcoesAcesso(rotuloVerificar: 'Verificar de novo', mostrarSair: false),
        ],
      ),
    );
  }
}

class LimiteTelasScreen extends ConsumerWidget {
  const LimiteTelasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(acessoProvider);
    final info = estado.info;
    return LayoutAcesso(
      icone: Icons.devices_rounded,
      titulo: 'Limite de telas atingido',
      mensagem: 'O seu plano permite ${info?.telasPermitidas ?? 1} '
          '${(info?.telasPermitidas ?? 1) == 1 ? 'tela' : 'telas'} e já existem '
          '${info?.aparelhosAtivos ?? 0} aparelhos ativos. Peça ao suporte para '
          'desconectar um aparelho ou aumentar o plano.',
      mensagemWhatsapp:
          'Olá! Atingi o limite de telas no VNEXUS TV. Usuário: ${info?.usuario ?? ''}',
      filhos: [
        if (info != null && info.aparelhos.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (final a in info.aparelhos) _LinhaAparelho(a),
                ],
              ),
            ),
          ),
        const SizedBox(height: 18),
        const _AcoesAcesso(),
      ],
    );
  }
}

class _LinhaAparelho extends StatelessWidget {
  const _LinhaAparelho(this.a);
  final AparelhoInfo a;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    leading: Icon(
      a.plataforma == 'celular' || a.plataforma == 'ios'
          ? Icons.smartphone_rounded
          : Icons.tv_rounded,
      color: a.ativo ? AppColors.tx : AppColors.mu,
    ),
    title: Text(a.atual ? '${a.nome} (este aparelho)' : a.nome),
    subtitle: Text(
      '${a.plataformaRotulo}${a.modelo == null ? '' : ' • ${a.modelo}'}'
      ' • ${a.ativo ? 'ativo' : 'desconectado'}',
    ),
  );
}

class OfflineScreen extends ConsumerWidget {
  const OfflineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => const LayoutAcesso(
    icone: Icons.wifi_off_rounded,
    titulo: 'Conecte-se à internet',
    mensagem:
        'Conecte-se à internet para validar seu acesso. O VNEXUS TV funciona '
        'sem falar com o servidor por um tempo limitado.',
    filhos: [_AcoesAcesso(rotuloVerificar: 'Tentar novamente')],
  );
}

class NaoConfiguradoScreen extends StatelessWidget {
  const NaoConfiguradoScreen({super.key});

  @override
  Widget build(BuildContext context) => const LayoutAcesso(
    icone: Icons.settings_suggest_rounded,
    titulo: 'App sem configuração',
    mensagem:
        'Esta cópia do VNEXUS TV foi compilada sem a configuração do servidor. '
        'Fale com o suporte para receber a versão correta.',
  );
}

/// Primeira vez: nome amigável do aparelho ("TV da Sala").
class NomeAparelhoScreen extends ConsumerStatefulWidget {
  const NomeAparelhoScreen({super.key});

  @override
  ConsumerState<NomeAparelhoScreen> createState() => _NomeAparelhoScreenState();
}

class _NomeAparelhoScreenState extends ConsumerState<NomeAparelhoScreen> {
  late final TextEditingController _nome;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPrefsProvider);
    _nome = TextEditingController(
      text: prefs.getString('aparelho.nome') ??
          ref.read(deviceProfileProvider).nomeSugerido,
    );
  }

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final nome = _nome.text.trim().isEmpty
        ? ref.read(deviceProfileProvider).nomeSugerido
        : _nome.text.trim();
    setState(() => _salvando = true);
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.setString('aparelho.nome', nome);
    await prefs.setBool('aparelho.nome_definido', true);
    // Atualiza no servidor (sem travar a tela se falhar).
    try {
      final sb = ref.read(supabaseProvider);
      final uid = sb?.auth.currentUser?.id;
      final deviceId = await ref.read(deviceIdProvider.future);
      if (sb != null && uid != null) {
        await sb
            .from('aparelhos')
            .update({'nome': nome})
            .eq('usuario_id', uid)
            .eq('device_id', deviceId)
            .timeout(const Duration(seconds: 10));
      }
    } catch (_) {}
    ref.read(nomeAparelhoDefinidoProvider.notifier).state = true;
  }

  @override
  Widget build(BuildContext context) {
    final sugestoes = ['TV da Sala', 'TV do Quarto', 'Celular', 'TV Box', 'Tablet'];
    return LayoutAcesso(
      icone: Icons.tv_rounded,
      titulo: 'Dê um nome a este aparelho',
      mensagem: 'Assim fica fácil reconhecer seus aparelhos conectados.',
      mostrarSuporte: false,
      filhos: [
        TvTextField(
          controller: _nome,
          rotulo: 'Nome do aparelho',
          icone: Icons.edit_outlined,
          acao: TextInputAction.done,
          onSubmitted: (_) => _salvar(),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final s in sugestoes)
              ActionChip(
                label: Text(s),
                onPressed: () => setState(() => _nome.text = s),
              ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton(
          autofocus: true,
          onPressed: _salvando ? null : _salvar,
          child: const Text('Continuar'),
        ),
        const SizedBox(height: 8),
        Text(
          'Você pode mudar isso depois em Configurações.',
          textAlign: TextAlign.center,
          style: AppText.sora(12, cor: AppColors.mu),
        ),
      ],
    );
  }
}
