import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../l10n_labels.dart';
import '../models/perspective.dart';

/// "Com afecta a cadascú": una mateixa situació no afecta igual tots els perfils.
class PerspectivesPanel extends StatelessWidget {
  const PerspectivesPanel({super.key, required this.impacts});

  final List<PerspectiveImpact> impacts;

  @override
  Widget build(BuildContext context) {
    if (impacts.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final theme = Theme.of(context);
    final neg = impacts.where((i) => i.score < 0).length;
    final pos = impacts.where((i) => i.score > 0).length;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const RoundedRectangleBorder(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          leading: _MiniFaces(impacts: impacts),
          title: Text(l.perspectivesTitle,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          subtitle: Text(
            pos == 0 ? l.perspectivesHarms(neg, impacts.length) : l.perspectivesMixed(neg, pos),
            style: theme.textTheme.bodySmall,
          ),
          children: [for (final i in impacts) _ImpactRow(impact: i)],
        ),
      ),
    );
  }
}

/// Puntets de color, un per perfil, per veure l'equilibri d'un cop d'ull.
class _MiniFaces extends StatelessWidget {
  const _MiniFaces({required this.impacts});

  final List<PerspectiveImpact> impacts;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final i in impacts)
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(color: scoreColor(context, i.score), shape: BoxShape.circle),
            ),
        ],
      ),
    );
  }
}

Color scoreColor(BuildContext context, int score) => switch (score) {
      <= -2 => const Color(0xFFD32F2F),
      -1 => const Color(0xFFFF8A65),
      0 => Theme.of(context).colorScheme.outlineVariant,
      1 => const Color(0xFF81C784),
      _ => const Color(0xFF2E7D32),
    };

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
          CircleAvatar(
            radius: 16,
            backgroundColor: scoreColor(context, impact.score).withAlpha(40),
            child: Icon(impact.profile.icon, size: 18, color: scoreColor(context, impact.score)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(impact.profile.label(context.l10n), style: theme.textTheme.labelLarge),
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

/// Barra -2..+2: a l'esquerra negatiu, a la dreta positiu.
class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final color = scoreColor(context, score);
    final empty = Theme.of(context).colorScheme.surfaceContainerHighest;
    bool filled(int i) => score < 0 ? (i < 0 && i >= score) : (i > 0 && i <= score);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        width: 60,
        child: Row(
          children: [
            for (var i = -2; i <= 2; i++)
              if (i == 0)
                Container(width: 2, height: 12, color: Theme.of(context).colorScheme.outline)
              else
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: filled(i) ? color : empty,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
