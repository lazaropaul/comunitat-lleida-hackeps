import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../l10n/l10n.dart';
import '../feed_style.dart';
import '../l10n_labels.dart';
import '../models/walk_savings.dart';
import '../state/step_tracker.dart';

/// Passos d'avui i què t'has estalviat per no agafar el cotxe.
///
/// Només amb passos de debò (el sensor del mòbil): al web i a l'escriptori no
/// es mostra. Si falta el permís, només ho diu (sense xifres).
class StepsCard extends StatelessWidget {
  const StepsCard({super.key, required this.tracker, this.showMonth = false});

  final StepTracker tracker;

  /// Al perfil es mostra també el total del mes.
  final bool showMonth;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: tracker,
      builder: (context, _) {
        final l = context.l10n;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        if (!tracker.live) {
          if (!tracker.permissionDenied) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: FeedStyle.card(radius: 20),
              child: Row(
                children: [
                  Icon(Icons.directions_walk, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(l.stepsNoPermission,
                        style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
                ],
              ),
            ),
          );
        }
        final s = tracker.todaySavings;
        final goal = (tracker.today ~/ StepTracker.milestoneSteps + 1) * StepTracker.milestoneSteps;
        final steps = NumberFormat.decimalPattern(l.localeName);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: FeedStyle.card(radius: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.directions_walk, color: scheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(l.stepsTitle,
                          style: theme.textTheme.labelMedium
                              ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700)),
                    ),
                    Text(l.stepsGoal(steps.format(goal)), style: theme.textTheme.labelSmall),
                  ],
                ),
                const SizedBox(height: 6),
                Text(l.stepsCount(steps.format(tracker.today)),
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (tracker.today % StepTracker.milestoneSteps) / StepTracker.milestoneSteps,
                    minHeight: 6,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 10),
                Text(l.stepsSavedIntro, style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                _SavingsRow(savings: s),
                if (showMonth) ...[
                  const Divider(height: 24),
                  Text(l.stepsMonth(steps.format(tracker.month)),
                      style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  _SavingsRow(savings: tracker.monthSavings),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SavingsRow extends StatelessWidget {
  const _SavingsRow({required this.savings});

  final WalkSavings savings;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Row(
      children: [
        _Saving(icon: Icons.straighten, value: '${decimal(l, savings.km)} km', label: l.stepsKm),
        _Saving(icon: Icons.eco_outlined, value: '${decimal(l, savings.co2Kg, digits: 2)} kg', label: l.stepsCo2),
        _Saving(icon: Icons.euro, value: '${decimal(l, savings.euros, digits: 2)} €', label: l.stepsEuros),
      ],
    );
  }
}

class _Saving extends StatelessWidget {
  const _Saving({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text(label, style: theme.textTheme.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
