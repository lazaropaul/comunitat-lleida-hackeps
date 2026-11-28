import 'package:flutter/material.dart';
import '../feed_style.dart';

import '../../../l10n/l10n.dart';
import '../l10n_labels.dart';
import '../state/feed_controller.dart';

/// Mostra "+20 punts" a dalt de la pantalla amb una animació curta.
void showRewardToast(BuildContext context, RewardEvent event) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _RewardToast(event: event, onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _RewardToast extends StatefulWidget {
  const _RewardToast({required this.event, required this.onDone});

  final RewardEvent event;
  final VoidCallback onDone;

  @override
  State<_RewardToast> createState() => _RewardToastState();
}

class _RewardToastState extends State<_RewardToast> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    await _c.forward();
    final big = widget.event.levelUp != null || widget.event.result.isSurprise;
    await Future<void>.delayed(Duration(milliseconds: big ? 2600 : 1600));
    if (!mounted) return;
    await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final e = widget.event;
    final r = e.result;
    final multiplier = r.basePoints == 0 ? 1 : r.surpriseBonus ~/ r.basePoints + 1;

    final extras = [
      if (r.isSurprise) l.rewardSurprise(multiplier),
      if (r.verifiedBonus > 0) l.rewardVerified(r.verifiedBonus),
      if (r.streakBonus > 0) l.rewardStreak(r.streakBonus),
      if (e.challengeBonus > 0) l.rewardChallenge(e.challengeBonus),
    ];
    final special = r.isSurprise || e.levelUp != null;

    final anim = CurvedAnimation(parent: _c, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
    return Positioned(
      top: MediaQuery.of(context).padding.top + 12,
      left: 24,
      right: 24,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: _c,
          child: ScaleTransition(
            scale: anim,
            child: Center(
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(22),
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      colors: special
                          ? FeedStyle.rewardSpecialColors
                          : FeedStyle.rewardColors,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(e.levelUp != null ? Icons.military_tech : Icons.stars,
                          color: Colors.white, size: 30),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${l.rewardPoints(e.total)} · ${r.action.label(l)}',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                            ),
                            if (extras.isNotEmpty)
                              Text(extras.join(' · '),
                                  style: theme.textTheme.bodySmall?.copyWith(color: Colors.white)),
                            if (e.levelUp != null)
                              Text(l.rewardLevelUp(e.levelUp!.name(l)),
                                  style: theme.textTheme.bodyMedium
                                      ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
