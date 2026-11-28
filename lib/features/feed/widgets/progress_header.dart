import 'package:flutter/material.dart';

import '../gamification/points_engine.dart';
import '../models/user_profile.dart';

/// Capçalera amb nivell, barra de progrés i ratxa.
/// Gradient d'objectiu: sempre es veu quant falta per al següent nivell.
class ProgressHeader extends StatelessWidget {
  const ProgressHeader({super.key, required this.user, required this.level});

  final UserProfile user;
  final LevelProgress level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Text('${level.current.index}',
                      style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(level.current.name, style: theme.textTheme.titleMedium),
                      Text('${user.points} punts · ${user.summary.barri}',
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                _StreakBadge(days: user.streakDays, freezes: user.streakFreezes),
              ],
            ),
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: level.fraction),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: value, minHeight: 8),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              level.isMax
                  ? 'Has arribat al nivell màxim'
                  : 'Et falten ${level.remaining} punts per ser ${level.next!.name}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakBadge extends StatelessWidget {
  const _StreakBadge({required this.days, required this.freezes});

  final int days;
  final int freezes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: freezes > 0
          ? 'Tens $freezes protector de ratxa aquesta setmana'
          : 'Fes una acció cada dia per mantenir la ratxa',
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.local_fire_department, color: Colors.deepOrange),
              Text('$days', style: theme.textTheme.titleLarge),
            ],
          ),
          Text(days == 1 ? 'dia' : 'dies', style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}
