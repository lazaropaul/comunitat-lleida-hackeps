import 'package:flutter/material.dart';

import '../models/perspective.dart';

/// "Com afecta a cadascú": mostra que una mateixa situació
/// no afecta igual tots els perfils (requisit del repte).
class PerspectivesPanel extends StatelessWidget {
  const PerspectivesPanel({super.key, required this.impacts});

  final List<PerspectiveImpact> impacts;

  @override
  Widget build(BuildContext context) {
    if (impacts.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        leading: const Icon(Icons.diversity_3_outlined),
        title: Text('Com afecta a cadascú', style: theme.textTheme.titleSmall),
        subtitle: Text(_summary(), style: theme.textTheme.bodySmall),
        children: [for (final i in impacts) _ImpactRow(impact: i)],
      ),
    );
  }

  String _summary() {
    final neg = impacts.where((i) => i.score < 0).length;
    final pos = impacts.where((i) => i.score > 0).length;
    if (pos == 0) return 'Perjudica $neg de ${impacts.length} perfils';
    return 'Perjudica $neg perfils i n\'afavoreix $pos';
  }
}

class _ImpactRow extends StatelessWidget {
  const _ImpactRow({required this.impact});

  final PerspectiveImpact impact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(impact.profile.icon, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(impact.profile.label, style: theme.textTheme.labelLarge),
                Text(impact.comment, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _ScoreBar(score: impact.score),
        ],
      ),
    );
  }
}

/// Barra -2..+2 centrada: a l'esquerra negatiu, a la dreta positiu.
class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final color = score < 0
        ? Colors.red.shade400
        : score > 0
            ? Colors.green.shade600
            : Theme.of(context).colorScheme.outline;
    return SizedBox(
      width: 64,
      height: 20,
      child: Row(
        children: [
          for (var i = -2; i <= 2; i++)
            if (i != 0)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  height: 8,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    color: _filled(i) ? color : Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                ),
              )
            else
              Container(width: 2, height: 14, color: Theme.of(context).colorScheme.outline),
        ],
      ),
    );
  }

  bool _filled(int i) => score < 0 ? (i < 0 && i >= score) : (i > 0 && i <= score);
}
