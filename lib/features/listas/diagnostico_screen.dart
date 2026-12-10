import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/vn_binding.dart';
import '../../core/versao.dart';
import '../../core/widgets/comuns.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/iptv/net/diagnostico_conexao.dart';
import '../../data/local/listas_store.dart';
import '../../data/local/preferences.dart';

/// Minhas listas → Diagnóstico de conexão (e "Ver detalhes" ao testar).
class DiagnosticoScreen extends ConsumerStatefulWidget {
  const DiagnosticoScreen({super.key, required this.lista});
  final ListaConfig lista;

  static Future<void> abrir(BuildContext context, ListaConfig lista) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => DiagnosticoScreen(lista: lista)),
  );

  @override
  ConsumerState<DiagnosticoScreen> createState() => _DiagnosticoScreenState();
}

class _DiagnosticoScreenState extends ConsumerState<DiagnosticoScreen> {
  RelatorioDiagnostico? _r;
  bool _rodando = false;

  @override
  void initState() {
    super.initState();
    _executar();
  }

  Future<void> _executar() async {
    setState(() {
      _rodando = true;
      _r = null;
    });
    final l = widget.lista;
    final global = ref.read(settingsProvider).userAgent.trim();
    final manual = l.userAgentManual?.trim();
    final d = DiagnosticoConexao(
      versaoApp: ref.read(deviceProfileProvider).versaoApp,
      rotuloVersao: AppVersao.rotulo,
      userAgentConfigurado: (manual != null && manual.isNotEmpty) ? manual : (global.isEmpty ? null : global),
    );
    final r = await d.executar(
      servidor: l.servidor,
      usuario: l.usuario,
      senha: l.senha,
      urlM3u: l.tipo == TipoLista.m3u ? l.url : null,
      uaPreferido: l.uaDetectado,
    );
    if (mounted) {
      setState(() {
        _r = r;
        _rodando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
      appBar: AppBar(title: const Text('Diagnóstico de conexão')),
      body: FundoMarca(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(widget.lista.nome, style: AppText.sora(16, peso: 700, cor: AppColors.tx)),
              const SizedBox(height: 4),
              Text('${widget.lista.tipoRotulo} • ${AppVersao.rotulo}', style: AppText.sora(12, cor: AppColors.mu)),
              const SizedBox(height: 16),
              if (_rodando)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: VnGiro(tamanho: 40, espessura: 3)),
                ),
              if (r != null)
                for (final p in r.passos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.ok ? '✅' : '❌', style: const TextStyle(fontSize: 18)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.titulo, style: AppText.sora(14, peso: 600, cor: AppColors.tx)),
                              if (p.detalhe != null && p.detalhe!.isNotEmpty)
                                Text(p.detalhe!, style: AppText.sora(12, cor: AppColors.mu, altura: 1.4)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  FilledButton.icon(
                    autofocus: true,
                    onPressed: r == null
                        ? null
                        : () async {
                            await Clipboard.setData(ClipboardData(text: '${r.texto}\n${linhaAnimacoesDoSistema()}'));
                            if (context.mounted) mostrarMensagem(context, 'Relatório copiado (usuário e senha mascarados).');
                          },
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copiar relatório'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _rodando ? null : _executar,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Testar de novo'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
