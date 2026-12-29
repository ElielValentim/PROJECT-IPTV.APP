import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/tv/foco_rail.dart';
import 'package:vnexus_tv/core/tv/tv_text_field.dart';
import 'package:vnexus_tv/core/tv/voltar_desktop.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';
import 'package:vnexus_tv/features/demo/dados_demo.dart';

/// Teste manual do APP-17 numa janela real do Windows, com as telas do app e
/// dados fictícios (sem conta, sem rede). Não vai para o APK nem o instalador.
///   flutter build windows --debug -t tool/teste_windows/entrada_demo.dart
/// O que acontece é escrito no arquivo de ENTRADA_LOG.
void anotar(String s) {
  final p = Platform.environment['ENTRADA_LOG'];
  if (p != null) File(p).writeAsStringSync('$s\n', mode: FileMode.append);
}

void main() {
  final teclas = ValueNotifier(false);
  final rotas = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (c, _) => Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
            Text('Início (teste)', style: VnTipo.unbounded(24)),
            VnBotao(texto: 'Abrir busca', autofocus: true, primario: true, onTap: () => c.push('/busca')),
            ValueListenableBuilder(
              valueListenable: teclas,
              builder: (_, v, _) => VnLinhaConfig(titulo: 'Mostrar teclas na tela da busca', valor: v, onChanged: (n) => teclas.value = n),
            ),
            SizedBox(
              width: 400,
              child: TvTextField(
                controller: TextEditingController(),
                rotulo: 'Campo de formulário',
                acao: TextInputAction.done,
                onSubmitted: (v) => anotar('formulário confirmado: $v'),
              ),
            ),
          ]),
        ),
      ),
    ),
    GoRoute(path: '/busca', builder: (_, _) => _Busca(teclas: teclas.value)),
  ]);
  rotas.routerDelegate.addListener(() => anotar('rota: ${rotas.state.uri}'));
  runApp(ProviderScope(
    overrides: [isTvProvider.overrideWithValue(true)],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: construirTema(CorDestaque.magenta.cor),
      scrollBehavior: const VnRolagem(),
      routerConfig: rotas,
      builder: (_, c) => VnModo(tv: true, child: VoltarDesktop(child: c!)),
    ),
  ));
}

class _Busca extends StatefulWidget {
  const _Busca({required this.teclas});
  final bool teclas;

  @override
  State<_Busca> createState() => _BuscaState();
}

class _BuscaState extends State<_Busca> {
  final _c = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final t = _c.text.toLowerCase();
    bool tem(String n) => n.toLowerCase().contains(t);
    return Scaffold(
      body: FocoRailTv(
        rail: VnRail(
          itens: const [VnItemNav('Busca', Icons.search_rounded), VnItemNav('Filmes', Icons.theaters_outlined)],
          selecionado: 0,
          onSelecionar: (i) => anotar('menu: $i'),
        ),
        conteudo: FocusTraversalGroup(
          child: BuscaView(
            tv: true,
            teclasNaTela: widget.teclas,
            controller: _c,
            onMudou: (v) {
              anotar('texto: "$v"');
              setState(() {});
            },
            onBuscar: (v) => anotar('enter no campo: "$v"'),
            populares: const ['Futebol', 'Notícias'],
            onPopular: (v) => anotar('sugestão: $v'),
            resultado: t.length < 2
                ? (canais: DadosDemo.canais, filmes: DadosDemo.filmes, series: DadosDemo.series)
                : (
                    canais: DadosDemo.canais.where((c) => tem(c.nome)).toList(),
                    filmes: DadosDemo.filmes.where((c) => tem(c.nome)).toList(),
                    series: DadosDemo.series.where((c) => tem(c.nome)).toList(),
                  ),
            onCanal: (c) => anotar('abriu canal: ${c.nome}'),
            onFilme: (f) => anotar('abriu filme: ${f.nome}'),
            onSerie: (s) => anotar('abriu série: ${s.nome}'),
          ),
        ),
      ),
    );
  }
}
