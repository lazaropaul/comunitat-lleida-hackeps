import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../feed_style.dart';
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
    const onDark = FeedStyle.brandDark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), boxShadow: FeedStyle.shadow(2)),
        child: Material(
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              decoration: const BoxDecoration(gradient: FeedStyle.heroGradient),
              child: Stack(
                children: [
                  // Cercles decoratius de fons.
                  const Positioned(right: -40, top: -50, child: _Blob(size: 160, alpha: 22)),
                  const Positioned(left: -30, bottom: -60, child: _Blob(size: 140, alpha: 14)),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 52,
                              height: 52,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox.expand(
                                    child: CircularProgressIndicator(
                                      value: level.fraction,
                                      strokeWidth: 4,
                                      strokeCap: StrokeCap.round,
                                      color: FeedStyle.brand,
                                      backgroundColor: Colors.white.withAlpha(170),
                                    ),
                                  ),
                                  Text('${level.current.index}',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(color: onDark, fontWeight: FontWeight.w800)),
                                ],
                              ),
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
                                      style: theme.textTheme.bodyMedium?.copyWith(color: onDark.withAlpha(190)),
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
                              color: FeedStyle.brand,
                              backgroundColor: Colors.white.withAlpha(170),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          level.isMax ? l.levelMax : l.pointsToNext(level.remaining, level.next!.name(l)),
                          style: theme.textTheme.bodySmall?.copyWith(color: onDark),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.alpha});

  final double size;
  final int alpha;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withAlpha(alpha * 4)),
      );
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
          color: Colors.white.withAlpha(180),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.local_fire_department, color: Color(0xFFE08A5F), size: 22),
                Text('$days',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(color: FeedStyle.brandDark, fontWeight: FontWeight.w800)),
              ],
            ),
            Text(l.streakDays(days),
                style: theme.textTheme.labelSmall?.copyWith(color: FeedStyle.brandDark.withAlpha(190))),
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
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: FeedStyle.accentGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: FeedStyle.shadow(1.5),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onAct,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.local_fire_department, color: FeedStyle.onAccent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.l10n.streakAtRisk(days),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: FeedStyle.onAccent, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Icon(Icons.arrow_forward_rounded, color: FeedStyle.onAccent),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
