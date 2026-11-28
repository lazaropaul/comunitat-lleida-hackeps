import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../feed_style.dart';
import '../models/user_profile.dart';
import 'user_avatar.dart';

/// Fila d'"històries" dels veïns actius avui (com a Instagram): veure qui s'hi
/// ha posat avui empeny a fer-ho també (prova social). El primer cercle és el
/// teu, amb el "+" per registrar una acció.
class StoriesRow extends StatelessWidget {
  const StoriesRow({
    super.key,
    required this.me,
    required this.people,
    required this.onAdd,
    required this.onOpenUser,
  });

  final UserSummary me;
  final List<UserSummary> people;
  final VoidCallback onAdd;
  final void Function(String userId) onOpenUser;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SizedBox(
      height: 98,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: people.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          if (i == 0) {
            return _Story(
              user: me,
              label: l.you,
              ring: false,
              badge: Container(
                decoration: BoxDecoration(
                  color: FeedStyle.brand,
                  shape: BoxShape.circle,
                  border: Border.all(color: FeedStyle.background, width: 2.5),
                ),
                child: const Icon(Icons.add, color: Colors.white, size: 16),
              ),
              onTap: onAdd,
            );
          }
          final u = people[i - 1];
          return _Story(
            user: u,
            label: u.name.split(' ').first,
            ring: true,
            onTap: () => onOpenUser(u.id),
          );
        },
      ),
    );
  }
}

class _Story extends StatelessWidget {
  const _Story({
    required this.user,
    required this.label,
    required this.ring,
    required this.onTap,
    this.badge,
  });

  final UserSummary user;
  final String label;
  final bool ring;
  final VoidCallback onTap;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 64,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: ring ? FeedStyle.storyGradient : null,
                    color: ring ? null : Colors.black.withAlpha(18),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(color: FeedStyle.background, shape: BoxShape.circle),
                    child: UserAvatar(user: user, radius: 26),
                  ),
                ),
                if (badge != null) Positioned(right: -2, bottom: -2, child: badge!),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
