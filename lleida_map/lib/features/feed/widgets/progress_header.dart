import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../gamification/points_engine.dart';
import '../l10n_labels.dart';
import '../models/user_profile.dart';

/// Targeta principal: nivell, punts, barra de progrés i ratxa.
class ProgressHeader extends StatelessWidget {
  const ProgressHeader({super.key, required this.user, required this.level, this.onTap});

  final UserProfile user;
  final LevelProgress level;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const onDark = Colors.white;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Material(
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [scheme.primary, Color.lerp(scheme.primary, scheme.tertiary, 0.7)!],
              ),
            ),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(46),
                        shape: BoxShape.circle,
                      ),
                      child: Text('${level.current.index}',
                          style: theme.textTheme.titleLarge
                              ?.copyWith(color: onDark, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(level.current.name(l),
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(color: onDark, fontWeight: FontWeight.w700)),
                          TweenAnimationBuilder<int>(
                            tween: IntTween(begin: 0, end: user.points),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, _) => Text(
                              l.points(value),
                              style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _StreakBadge(days: user.streakDays, freezes: user.streakFreezes),
                  ],
                ),
                const SizedBox(height: 16),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: level.fraction),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: value,
                      minHeight: 10,
                      color: const Color(0xFFFFD54F),
                      backgroundColor: Colors.white.withAlpha(51),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  level.isMax ? l.levelMax : l.pointsToNext(level.remaining, level.next!.name(l)),
                  style: theme.textTheme.bodySmall?.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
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
    final l = context.l10n;
    final theme = Theme.of(context);
    return Tooltip(
      message: l.streakFreezeTooltip(freezes),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(46),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.local_fire_department, color: Color(0xFFFFB74D), size: 22),
                Text('$days',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              ],
            ),
            Text(l.streakDays(days),
                style: theme.textTheme.labelSmall?.copyWith(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

/// Avís d'aversió a la pèrdua: la ratxa s'acaba avui.
class StreakAtRiskBanner extends StatelessWidget {
  const StreakAtRiskBanner({super.key, required this.days, required this.onAct});

  final int days;
  final VoidCallback onAct;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onAct,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.local_fire_department, color: Color(0xFFE65100)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.l10n.streakAtRisk(days),
                    style: theme.textTheme.bodyMedium?.copyWith(color: const Color(0xFF8D3B00)),
                  ),
                ),
                const Icon(Icons.chevron_right, color: Color(0xFFE65100)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
