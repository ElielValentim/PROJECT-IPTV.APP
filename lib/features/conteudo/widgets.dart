import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/device_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tv/focus_card.dart';
import '../../core/widgets/comuns.dart';

/// Capa vertical (filme/série) com título e nota.
class CartaoCapa extends StatelessWidget {
  const CartaoCapa({
    super.key,
    required this.titulo,
    this.capa,
    this.nota,
    this.ano,
    this.onTap,
    this.onLongPress,
    this.largura = 140,
    this.progresso,
    this.autofocus = false,
    this.focusNode,
    this.bloqueado = false,
  });

  final String titulo;
  final String? capa;
  final double? nota;
  final int? ano;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double largura;
  final double? progresso;
  final bool autofocus;
  final FocusNode? focusNode;
  final bool bloqueado;

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: largura,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FocusCard(
            autofocus: autofocus,
            focusNode: focusNode,
            onTap: onTap,
            onLongPress: onLongPress,
            alinhamentoRolagem: 0.3,
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (bloqueado)
                    const ArtePlaceholder(nome: '', icone: Icons.lock_rounded)
                  else
                    ImagemRede(url: capa, nome: titulo, larguraCache: (largura * 2).round()),
                  if (nota != null && nota! > 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xCC000000),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded, size: 12, color: AppColors.ambar),
                            const SizedBox(width: 2),
                            Text(nota!.toStringAsFixed(1), style: AppText.sora(10, peso: 700, cor: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  if (progresso != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: LinearProgressIndicator(
                        value: progresso,
                        minHeight: 4,
                        color: destaque,
                        backgroundColor: Colors.black54,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            bloqueado ? 'Bloqueado' : titulo,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.sora(12.5, peso: 600, cor: AppColors.tx, altura: 1.25),
          ),
          if (ano != null)
            Text('$ano', style: AppText.sora(11, cor: AppColors.mu)),
        ],
      ),
    );
  }
}

/// Cartão horizontal de canal (logo + nome).
class CartaoCanal extends StatelessWidget {
  const CartaoCanal({
    super.key,
    required this.nome,
    this.logo,
    this.numero,
    this.onTap,
    this.onLongPress,
    this.largura = 180,
    this.autofocus = false,
  });

  final String nome;
  final String? logo;
  final int? numero;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double largura;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: largura,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FocusCard(
          autofocus: autofocus,
          onTap: onTap,
          onLongPress: onLongPress,
          alinhamentoRolagem: 0.3,
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: Container(
              color: AppColors.card,
              padding: const EdgeInsets.all(14),
              child: ImagemRede(url: logo, nome: nome, fit: BoxFit.contain, larguraCache: 240),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          numero == null ? nome : '$numero  $nome',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.sora(12.5, peso: 600, cor: AppColors.tx),
        ),
      ],
    ),
  );
}

/// Fileira horizontal com título (estilo Netflix). Só monta os itens visíveis.
class Fileira extends ConsumerWidget {
  const Fileira({
    super.key,
    required this.titulo,
    required this.quantidade,
    required this.construtor,
    this.alturaItem = 260,
    this.acao,
  });

  final String titulo;
  final int quantidade;
  final IndexedWidgetBuilder construtor;
  final double alturaItem;
  final Widget? acao;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (quantidade == 0) return const SizedBox.shrink();
    final isTv = ref.watch(isTvProvider);
    final margem = isTv ? 36.0 : 16.0;
    return FocusTraversalGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(margem, 18, margem, 10),
            child: Row(
              children: [
                Expanded(child: Text(titulo, style: Theme.of(context).textTheme.titleLarge)),
                ?acao,
              ],
            ),
          ),
          SizedBox(
            height: alturaItem,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: EdgeInsets.symmetric(horizontal: margem, vertical: 8),
              itemCount: quantidade,
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder: construtor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Coluna/lista de categorias (TV) ou chips horizontais (celular).
class SeletorCategorias extends ConsumerWidget {
  const SeletorCategorias({
    super.key,
    required this.itens,
    required this.selecionada,
    required this.onSelecionar,
    this.bloqueadas = const {},
  });

  /// (id, nome)
  final List<(String, String)> itens;
  final String? selecionada;
  final ValueChanged<String> onSelecionar;
  final Set<String> bloqueadas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isTvProvider);
    final destaque = Theme.of(context).colorScheme.primary;
    if (!isTv) {
      return SizedBox(
        height: 54,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: itens.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final (id, nome) = itens[i];
            return ChoiceChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (bloqueadas.contains(id)) const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Icon(Icons.lock_rounded, size: 14),
                  ),
                  Text(nome),
                ],
              ),
              selected: id == selecionada,
              onSelected: (_) => onSelecionar(id),
            );
          },
        ),
      );
    }
    return FocusTraversalGroup(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        itemCount: itens.length,
        itemExtent: 52,
        itemBuilder: (_, i) {
          final (id, nome) = itens[i];
          final sel = id == selecionada;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: FocusCard(
              escala: 1.02,
              raio: 10,
              autofocus: sel,
              selecionado: sel,
              corFundoFoco: destaque.withValues(alpha: 0.16),
              onTap: () => onSelecionar(id),
              onFocusChange: (f) {
                if (f && !sel) onSelecionar(id);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    if (bloqueadas.contains(id))
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(Icons.lock_rounded, size: 16, color: AppColors.mu),
                      ),
                    Expanded(
                      child: Text(
                        nome,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.sora(14, peso: sel ? 700 : 500, cor: sel ? destaque : AppColors.tx),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
