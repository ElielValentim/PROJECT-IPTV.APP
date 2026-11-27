import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/texto.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/database.dart';
import '../../router/rotas.dart';
import '../player/abrir_player.dart';

/// Ponte entre os dados reais (catálogo/EPG/progresso) e os componentes Vn*.

String _hm(DateTime d) {
  final l = d.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

String vnDuracaoCurta(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  return h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}' : '$m min';
}

/// Cartão "Continuar assistindo" a partir de um progresso salvo.
VnContinueCard vnCartaoContinuar(ProgressoRow p, {required VoidCallback onTap, bool tv = false, bool autofocus = false}) {
  Map<String, dynamic> extra = const {};
  try {
    if (p.extra != null) extra = jsonDecode(p.extra!) as Map<String, dynamic>;
  } catch (_) {}
  final ep = p.tipo == 'episodio';
  final restante = Duration(milliseconds: (p.duracaoMs - p.posicaoMs).clamp(0, 1 << 40));
  final restam = p.duracaoMs > 0 ? 'restam ${restante.inMinutes} min' : '';
  final proximo = extra['proximoDaSerie'] == true;
  final t = extra['temporada'];
  final n = extra['numero'];
  final rotulo = ep && t != null && n != null
      ? 'T$t:E$n'
      : (p.duracaoMs > 0 ? vnDuracaoCurta(Duration(milliseconds: p.duracaoMs)) : null);
  final titulo = ep ? (extra['serieNome']?.toString() ?? p.titulo.split(' • ').first) : p.titulo;
  final sub = ep
      ? (proximo ? 'Próximo: episódio $n' : ['Episódio $n', if (restam.isNotEmpty) restam].join(' · '))
      : (restam.isEmpty ? 'Continuar' : restam);
  return VnContinueCard(
    titulo: titulo,
    subtitulo: sub,
    capa: p.capa ?? extra['capaSerie']?.toString(),
    progresso: p.duracaoMs == 0 ? 0 : p.posicaoMs / p.duracaoMs,
    rotulo: rotulo,
    onTap: onTap,
    tv: tv,
    autofocus: autofocus,
  );
}

/// Cartão de canal ao vivo com o programa atual (EPG) quando houver.
VnLiveCard vnCartaoAoVivo(CanalRow c, ProgramaEpg? agora, {required VoidCallback onTap, bool tv = false, DateTime? agoraRef}) {
  final sub = [
    if (c.numero != null) '${c.numero}',
    c.nome,
    if (agora != null) 'até ${_hm(agora.fim)}',
  ].join(' · ');
  return VnLiveCard(
    canal: c.nome,
    logo: c.logo,
    programa: agora?.titulo ?? c.nome,
    subtitulo: sub,
    progresso: agora?.progresso(agoraRef ?? DateTime.now().toUtc()),
    onTap: onTap,
    tv: tv,
  );
}

VnDestaque vnDestaqueFilme(FilmeRow f, {String? categoria}) => VnDestaque(
  id: 'f:${f.extId}',
  titulo: f.nome,
  capa: f.capa,
  rotulo: 'Filme',
  ano: f.ano,
  genero: categoria == null ? null : limparNomeCategoria(categoria),
  nota: f.nota,
);

VnDestaque vnDestaqueSerie(SerieRow s, {String? categoria}) => VnDestaque(
  id: 's:${s.extId}',
  titulo: s.nome,
  capa: s.capa,
  rotulo: 'Série',
  ano: s.ano,
  genero: categoria == null ? null : limparNomeCategoria(categoria),
  nota: s.nota,
);

/// Abre o detalhe de um destaque do carrossel.
void vnAbrirDestaque(BuildContext context, VnDestaque d) {
  final id = d.id.substring(2);
  context.push('${d.id.startsWith('f:') ? Rotas.filme : Rotas.serie}/${Uri.encodeComponent(id)}');
}

void vnAbrirFilme(BuildContext context, String id) => context.push('${Rotas.filme}/${Uri.encodeComponent(id)}');
void vnAbrirSerie(BuildContext context, String id) => context.push('${Rotas.serie}/${Uri.encodeComponent(id)}');

Future<void> vnContinuar(BuildContext context, WidgetRef ref, ProgressoRow p) => continuarProgresso(context, ref, p);
