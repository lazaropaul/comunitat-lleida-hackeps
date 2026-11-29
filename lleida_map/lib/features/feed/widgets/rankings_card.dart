import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../models/monthly_wrap.dart';
import '../feed_style.dart';
import 'user_avatar.dart';

/// Rànquing individual de Lleida i del barri, i lliga de barris, en pestanyes.
class RankingsCard extends StatefulWidget {
  const RankingsCard({
    super.key,
    required this.city,
    required this.neighbours,
    required this.barris,
    required this.myId,
    required this.myBarri,
    this.onOpenUser,
    this.showPeople = true,
  });

  /// Amb el mode competició apagat només queda la lliga de barris.
  final bool showPeople;

  final List<NeighbourScore> city;
  final List<NeighbourScore> neighbours;
  final List<BarriScore> barris;
  final String myId;
  final String myBarri;
  final void Function(String userId)? onOpenUser;

  @override
  State<RankingsCard> createState() => _RankingsCardState();
}

class _RankingsCardState extends State<RankingsCard> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: FeedStyle.card(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.showPeople) ...[
              Row(
                children: [
                  Icon(Icons.flag_outlined, size: 20, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(l.barriLeagueTitle, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 8),
              _barris(context),
            ] else ...[
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: 0, icon: const Icon(Icons.location_city, size: 18), label: Text(l.rankingCity)),
                ButtonSegment(
                    value: 1,
                    icon: const Icon(Icons.home_work_outlined, size: 18),
                    label: Text(l.rankingBarri)),
                ButtonSegment(
                    value: 2, icon: const Icon(Icons.flag_outlined, size: 18), label: Text(l.rankingLeague)),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            const SizedBox(height: 12),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              child: switch (_tab) {
                0 => _people(context, widget.city, city: true),
                1 => _people(context, widget.neighbours, city: false),
                _ => _barris(context),
              },
            ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _people(BuildContext context, List<NeighbourScore> list, {required bool city}) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final meIdx = list.indexWhere((n) => n.user.id == widget.myId);
    // Sense sessió (o sense punts) no hi surts: llavors no hi ha cap missatge.
    final String? hint;
    if (meIdx < 0) {
      hint = null;
    } else if (meIdx == 0) {
      hint = city ? l.youAreFirstCity : l.youAreFirst;
    } else {
      final gap = list[meIdx - 1].points - list[meIdx].points + 1;
      final name = list[meIdx - 1].user.name;
      hint = city ? l.beatNextCity(gap, name) : l.beatNext(gap, name);
    }
    // Top 3 i, si no hi ets, també la teva posició i la de qui tens just davant.
    final visible = <NeighbourScore>[
      ...list.take(3),
      if (meIdx > 3) list[meIdx - 1],
      if (meIdx >= 3) list[meIdx],
    ];

    return Column(
      key: ValueKey(city),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final n in visible)
          _RankRow(
            position: n.position,
            leading: UserAvatar(user: n.user, radius: 14),
            title: n.user.id == widget.myId ? l.you : n.user.name,
            trailing: l.points(n.points),
            highlighted: n.user.id == widget.myId,
            onTap: n.user.id == widget.myId ? null : () => widget.onOpenUser?.call(n.user.id),
          ),
        if (hint != null) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.trending_up, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(hint,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _barris(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final maxPoints = widget.barris.isEmpty ? 1 : widget.barris.first.points;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < widget.barris.length; i++)
          _RankRow(
            position: i + 1,
            leading: SizedBox(
              width: 70,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: widget.barris[i].points / maxPoints,
                  minHeight: 6,
                  color: widget.barris[i].neighborhood == widget.myBarri
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant,
                ),
              ),
            ),
            title: widget.barris[i].neighborhood,
            trailing: l.neighboursCount(widget.barris[i].activeNeighbours),
            highlighted: widget.barris[i].neighborhood == widget.myBarri,
          ),
        const SizedBox(height: 6),
        Text(l.barriLeagueSubtitle(widget.myBarri), style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.position,
    required this.leading,
    required this.title,
    required this.trailing,
    required this.highlighted,
    this.onTap,
  });

  final int position;
  final Widget leading;
  final String title;
  final String trailing;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final medal = switch (position) {
      1 => const Color(0xFFFFC107),
      2 => const Color(0xFFB0BEC5),
      3 => const Color(0xFFBF8A5B),
      _ => null,
    };
    final style = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: highlighted ? FontWeight.w800 : FontWeight.w500,
    );

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: highlighted ? theme.colorScheme.primaryContainer : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: medal == null
                  ? Text('$position', style: style)
                  : Icon(Icons.emoji_events, size: 18, color: medal),
            ),
            leading,
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: style, overflow: TextOverflow.ellipsis)),
            Text(trailing, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
