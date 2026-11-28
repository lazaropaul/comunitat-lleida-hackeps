import 'package:flutter/material.dart';

import '../models/monthly_wrap.dart';

/// Rànquing col·lectiu de barris. No hi ha rànquing individual públic:
/// la competició és entre barris (identitat de grup).
class BarriRankingCard extends StatelessWidget {
  const BarriRankingCard({super.key, required this.ranking, required this.myBarri});

  final List<BarriScore> ranking;
  final String myBarri;

  @override
  Widget build(BuildContext context) {
    if (ranking.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final maxPoints = ranking.first.points;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Lliga de barris · aquest mes', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('Cada acció teva suma per al teu barri', style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            for (var i = 0; i < ranking.length; i++)
              _Row(
                position: i + 1,
                score: ranking[i],
                fraction: ranking[i].points / maxPoints,
                highlighted: ranking[i].barri == myBarri,
              ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.position,
    required this.score,
    required this.fraction,
    required this.highlighted,
  });

  final int position;
  final BarriScore score;
  final double fraction;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = highlighted
        ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)
        : theme.textTheme.bodyMedium;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 20, child: Text('$position', style: style)),
          SizedBox(width: 120, child: Text(score.barri, style: style, overflow: TextOverflow.ellipsis)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 6,
                color: highlighted ? theme.colorScheme.primary : theme.colorScheme.outline,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text('${score.activeNeighbours} veïns', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
