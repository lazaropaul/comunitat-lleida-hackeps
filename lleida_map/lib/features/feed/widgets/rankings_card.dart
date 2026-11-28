import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../models/monthly_wrap.dart';
import 'user_avatar.dart';

/// Rànquing de veïns del barri + lliga de barris, en pestanyes.
class RankingsCard extends StatefulWidget {
  const RankingsCard({
    super.key,
    required this.neighbours,
    required this.barris,
    required this.myId,
    required this.myBarri,
    this.onOpenUser,
  });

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
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(l.topNeighboursTitle(widget.myBarri))),
                ButtonSegment(value: 1, label: Text(l.barriLeagueTitle)),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            const SizedBox(height: 12),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              child: _tab == 0 ? _neighbours(context) : _barris(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _neighbours(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final list = widget.neighbours;
    final meIdx = list.indexWhere((n) => n.user.id == widget.myId);
    final hint = meIdx <= 0
        ? l.youAreFirst
        : l.beatNext(list[meIdx - 1].points - list[meIdx].points + 1, list[meIdx - 1].user.name);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final n in list.take(5))
          _RankRow(
            position: n.position,
            leading: UserAvatar(user: n.user, radius: 14),
            title: n.user.id == widget.myId ? l.you : n.user.name,
            trailing: l.points(n.points),
            highlighted: n.user.id == widget.myId,
            onTap: n.user.id == widget.myId ? null : () => widget.onOpenUser?.call(n.user.id),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(Icons.trending_up, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(hint,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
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
