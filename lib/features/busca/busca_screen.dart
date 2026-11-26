import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/tv_text_field.dart';
import '../../core/widgets/comuns.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/database.dart';
import '../../router/rotas.dart';
import '../conteudo/providers.dart';
import '../conteudo/widgets.dart';
import '../listas/listas_controller.dart';
import '../player/abrir_player.dart';

typedef _Resultado = ({List<CanalRow> canais, List<FilmeRow> filmes, List<SerieRow> series});

/// Busca em canais, filmes e séries ao mesmo tempo (sem acentos e maiúsculas).
class BuscaScreen extends ConsumerStatefulWidget {
  const BuscaScreen({super.key});

  @override
  ConsumerState<BuscaScreen> createState() => _BuscaScreenState();
}

class _BuscaScreenState extends ConsumerState<BuscaScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  _Resultado? _resultado;
  bool _buscando = false;
  String _termo = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _mudou(String t) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _buscar(t));
  }

  Future<void> _buscar(String t) async {
    final lista = ref.read(listaAtivaProvider);
    if (lista == null) return;
    final termo = t.trim();
    if (termo.length < 2) {
      setState(() {
        _resultado = null;
        _termo = termo;
      });
      return;
    }
    setState(() => _buscando = true);
    final r = await ref.read(catalogoRepositoryProvider).buscar(
      lista.id,
      termo,
      excluirCanais: await ref.read(categoriasOcultasProvider(TipoConteudo.aoVivo).future),
      excluirFilmes: await ref.read(categoriasOcultasProvider(TipoConteudo.filme).future),
      excluirSeries: await ref.read(categoriasOcultasProvider(TipoConteudo.serie).future),
    );
    if (!mounted || _ctrl.text.trim() != termo) return;
    setState(() {
      _resultado = r;
      _buscando = false;
      _termo = termo;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isTv = ref.watch(isTvProvider);
    final r = _resultado;
    final larguraCapa = isTv ? 140.0 : 110.0;
    final vazio = r != null && r.canais.isEmpty && r.filmes.isEmpty && r.series.isEmpty;

    return Scaffold(
      appBar: isTv ? null : AppBar(title: const Text('Busca')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(isTv ? 36 : 16, isTv ? 28 : 8, isTv ? 36 : 16, 8),
            child: TvTextField(
              controller: _ctrl,
              rotulo: 'Buscar canais, filmes e séries',
              icone: Icons.search_rounded,
              autofocus: true,
              acao: TextInputAction.search,
              onChanged: _mudou,
              onSubmitted: _buscar,
              sufixo: _buscando
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : null,
            ),
          ),
          if (r == null)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Text(
                _termo.isEmpty ? 'Digite pelo menos 2 letras.' : 'Continue digitando…',
                textAlign: TextAlign.center,
                style: AppText.sora(14, cor: AppColors.mu),
              ),
            ),
          if (vazio)
            EstadoMensagem(
              icone: Icons.search_off_rounded,
              titulo: 'Nada encontrado',
              mensagem: 'Nenhum resultado para "$_termo".',
            ),
          if (r != null) ...[
            Fileira(
              titulo: 'Canais (${r.canais.length})',
              quantidade: r.canais.length,
              alturaItem: 170,
              construtor: (_, i) => CartaoCanal(
                nome: r.canais[i].nome,
                logo: r.canais[i].logo,
                numero: r.canais[i].numero,
                largura: 170,
                onTap: () => abrirCanal(context, ref, r.canais[i]),
              ),
            ),
            Fileira(
              titulo: 'Filmes (${r.filmes.length})',
              quantidade: r.filmes.length,
              alturaItem: larguraCapa * 1.5 + 60,
              construtor: (_, i) => CartaoCapa(
                titulo: r.filmes[i].nome,
                capa: r.filmes[i].capa,
                nota: r.filmes[i].nota,
                largura: larguraCapa,
                onTap: () => context.push('${Rotas.filme}/${Uri.encodeComponent(r.filmes[i].extId)}'),
              ),
            ),
            Fileira(
              titulo: 'Séries (${r.series.length})',
              quantidade: r.series.length,
              alturaItem: larguraCapa * 1.5 + 60,
              construtor: (_, i) => CartaoCapa(
                titulo: r.series[i].nome,
                capa: r.series[i].capa,
                nota: r.series[i].nota,
                largura: larguraCapa,
                onTap: () => context.push('${Rotas.serie}/${Uri.encodeComponent(r.series[i].extId)}'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
