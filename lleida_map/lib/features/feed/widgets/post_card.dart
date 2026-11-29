import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../models/incident.dart';
import '../feed_style.dart';
import '../l10n_labels.dart';
import '../models/perspective.dart';
import '../models/post.dart';
import 'perspectives_panel.dart';
import 'stats_card.dart';
import 'ticket_tracker.dart';
import 'user_avatar.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.myId,
    required this.onLike,
    required this.onConfirm,
    required this.onComments,
    required this.onOpenUser,
    this.onOpenMap,
    this.loadPerspectives,
    this.reportLikes = true,
    this.shareComments = true,
  });

  final Post post;
  final String myId;
  final VoidCallback onLike;
  final VoidCallback onConfirm;
  final VoidCallback onComments;
  final VoidCallback onOpenUser;
  final void Function(Incident incident)? onOpenMap;

  /// Demana les perspectives de la IA quan s'obre el panell. Sense, es mostren
  /// les de [Post.perspectives].
  final Future<Perspectives> Function()? loadPerspectives;

  /// El cor a les incidències. Amb el backend no hi és: el m'agrada d'una
  /// incidència és el vot de suport ("jo també ho he vist").
  final bool reportLikes;

  /// Comentaris a les publicacions (estadístiques, resum…). El backend només
  /// en té a les incidències.
  final bool shareComments;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: FeedStyle.card(),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(post: post, onTap: onOpenUser),
            const SizedBox(height: 10),
            ..._body(context),
            const SizedBox(height: 4),
            _Actions(
              post: post,
              myId: myId,
              onLike: onLike,
              onConfirm: onConfirm,
              onComments: onComments,
              showLike: post.kind != PostKind.report || reportLikes,
              showComments: post.kind == PostKind.report || shareComments,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final text = post.text;

    switch (post.kind) {
      case PostKind.report:
        final incident = post.incident!;
        final resolved = incident.status == IncidentStatus.resolta;
        final accent = resolved ? const Color(0xFF2E7D32) : incidentColor;
        final stage = post.stage;
        final pillColor = stage?.color ?? accent;
        final pillText = stage?.label(l) ??
            switch (incident.status) {
              IncidentStatus.oberta => l.statusOpen,
              IncidentStatus.enCurs => l.ticketInProgress,
              IncidentStatus.resolta => l.statusResolved,
            };
        return [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration:
                    BoxDecoration(color: accent.withAlpha(30), borderRadius: BorderRadius.circular(12)),
                child: Icon(incident.type.icon, color: accent, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(incident.type.localized(l),
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration:
                    BoxDecoration(color: pillColor.withAlpha(30), borderRadius: BorderRadius.circular(20)),
                child: Text(pillText,
                    style:
                        theme.textTheme.labelMedium?.copyWith(color: pillColor, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          if (text != null) ...[
            const SizedBox(height: 10),
            Text(text, style: theme.textTheme.bodyLarge),
          ],
          if (incident.hasPhoto)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: incident.photo != null
                    ? Image.memory(incident.photo!, fit: BoxFit.cover, width: double.infinity, height: 200)
                    : Image.network(incident.photoUrl!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: 200,
                        errorBuilder: (context, error, stack) => const SizedBox.shrink()),
              ),
            ),
          if (onOpenMap != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                onPressed: () => onOpenMap!(incident),
                icon: const Icon(Icons.place_outlined, size: 18),
                label: Text(l.viewOnMap),
              ),
            ),
          TicketTracker(updates: post.updates),
          const SizedBox(height: 4),
          PerspectivesPanel(impacts: post.perspectives, load: loadPerspectives),
        ];
      case PostKind.statsShare:
        return [
          if (text != null && text.isNotEmpty) ...[
            Text(text, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 10),
          ],
          if (post.stats != null) StatsCard(stats: post.stats!),
        ];
      case PostKind.wrapShare:
        final wrap = post.wrap;
        if (wrap == null) return const [];
        return [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: FeedStyle.wrapCardColors,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.wrapMyMonth(monthName(l, wrap.month)),
                    style: theme.textTheme.labelLarge?.copyWith(color: Colors.white70)),
                const SizedBox(height: 6),
                Text(wrap.archetype,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  l.wrapTopLine(
                      wrap.topPercent, wrap.neighborhood, decimal(l, wrap.stats.co2SavedKg, digits: 0)),
                  style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
        ];
      case PostKind.achievement:
        return [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.emoji_events, color: Color(0xFFFFA000), size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(text ?? '',
                      style: theme.textTheme.bodyLarge?.copyWith(color: const Color(0xFF5D4037))),
                ),
              ],
            ),
          ),
        ];
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.post, required this.onTap});

  final Post post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final subtitle = [
      if (post.author.neighborhood != null) post.author.neighborhood!,
      timeAgo(l, post.createdAt),
    ].join(' · ');
    final verb = switch (post.kind) {
      PostKind.statsShare => ' ${l.sharedWeek}',
      PostKind.wrapShare => ' ${l.sharedWrap}',
      _ => '',
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          UserAvatar(user: post.author, radius: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: post.author.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: verb, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  ]),
                  style: theme.textTheme.bodyMedium,
                ),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (post.pinned)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: FeedStyle.officialLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.push_pin, size: 13, color: FeedStyle.official),
                  const SizedBox(width: 3),
                  Text(l.pinned,
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: FeedStyle.official, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.post,
    required this.myId,
    required this.onLike,
    required this.onConfirm,
    required this.onComments,
    required this.showLike,
    required this.showComments,
  });

  final Post post;
  final String myId;
  final VoidCallback onLike;
  final VoidCallback onConfirm;
  final VoidCallback onComments;
  final bool showLike;
  final bool showComments;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final incident = post.incident;
    final confirmed = post.confirmedBy(myId);
    final canConfirm = incident != null && incident.isOpen && post.author.id != myId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (incident != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Icon(Icons.visibility, size: 16, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(l.confirmations(post.confirmations), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        if (canConfirm)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SizedBox(
              width: double.infinity,
              child: confirmed
                  ? FilledButton.tonalIcon(
                      onPressed: null,
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(l.confirmed),
                    )
                  : FilledButton.icon(
                      onPressed: onConfirm,
                      icon: const Icon(Icons.visibility, size: 18),
                      label: Text(l.confirmAction),
                    ),
            ),
          ),
        Row(
          children: [
            if (showLike) _LikeButton(liked: post.likedByMe, count: post.likeCount, onTap: onLike),
            if (showComments)
              TextButton.icon(
                onPressed: onComments,
                icon: const Icon(Icons.chat_bubble_outline, size: 20),
                label: Text(l.commentsCount(post.commentCount)),
              ),
          ],
        ),
      ],
    );
  }
}

/// "Gràcies" amb un petit bot quan s'activa.
class _LikeButton extends StatelessWidget {
  const _LikeButton({required this.liked, required this.count, required this.onTap});

  final bool liked;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFE53935);
    return TextButton.icon(
      onPressed: onTap,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
        child: Icon(
          liked ? Icons.favorite : Icons.favorite_border,
          key: ValueKey(liked),
          color: liked ? color : null,
          size: 20,
        ),
      ),
      label: Text('$count'),
    );
  }
}
