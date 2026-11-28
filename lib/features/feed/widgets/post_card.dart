import 'package:flutter/material.dart';

import '../models/civic_action.dart';
import '../models/post.dart';
import 'perspectives_panel.dart';
import 'stats_card.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.isMine,
    required this.onKudos,
    required this.onConfirm,
    this.onOpenMap,
  });

  final Post post;
  final bool isMine;
  final VoidCallback onKudos;
  final VoidCallback onConfirm;

  /// Obre el mapa centrat a la incidència (ho connecta la part del mapa).
  final void Function(PostLocation location)? onOpenMap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(post: post),
            const SizedBox(height: 10),
            ..._body(context),
            _Actions(
              post: post,
              isMine: isMine,
              onKudos: onKudos,
              onConfirm: onConfirm,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final theme = Theme.of(context);
    final text = post.text;

    switch (post.kind) {
      case PostKind.report:
        return [
          Row(
            children: [
              Icon(_categoryIcon(post.category), size: 18),
              const SizedBox(width: 6),
              Text(post.category?.label ?? '', style: theme.textTheme.labelLarge),
              const Spacer(),
              if (post.status != null) _StatusText(status: post.status!),
            ],
          ),
          const SizedBox(height: 6),
          if (text != null) Text(text, style: theme.textTheme.bodyLarge),
          if (post.location != null)
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
              onPressed: onOpenMap == null ? null : () => onOpenMap!(post.location!),
              icon: const Icon(Icons.place_outlined, size: 18),
              label: Text(post.location!.placeName),
            ),
          if (post.imageUrl != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(post.imageUrl!, fit: BoxFit.cover),
              ),
            ),
          PerspectivesPanel(impacts: post.perspectives),
        ];
      case PostKind.statsShare:
        return [
          if (text != null && text.isNotEmpty) ...[
            Text(text, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 10),
          ],
          if (post.stats != null) StatsCard(stats: post.stats!),
          const SizedBox(height: 4),
        ];
      case PostKind.wrapShare:
        final wrap = post.wrap;
        if (wrap == null) return const [];
        return [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(colors: [
                theme.colorScheme.primary,
                theme.colorScheme.tertiary,
              ]),
            ),
            child: DefaultTextStyle(
              style: TextStyle(color: theme.colorScheme.onPrimary),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('El meu ${wrap.monthLabel} a Lleida'),
                  const SizedBox(height: 6),
                  Text(wrap.archetype,
                      style: theme.textTheme.headlineSmall?.copyWith(
                          color: theme.colorScheme.onPrimary, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Top ${wrap.barriTopPercent}% de ${wrap.barri} · '
                      '${wrap.stats.co2SavedKg.toStringAsFixed(0)} kg de CO₂ evitats'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
        ];
      case PostKind.achievement:
        return [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.verified_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(text ?? '', style: theme.textTheme.bodyLarge)),
            ],
          ),
          const SizedBox(height: 4),
        ];
    }
  }

  static IconData _categoryIcon(ReportCategory? c) => switch (c) {
        ReportCategory.container => Icons.delete_outline,
        ReportCategory.busStop => Icons.directions_bus_outlined,
        ReportCategory.cleanliness => Icons.cleaning_services_outlined,
        ReportCategory.lighting => Icons.lightbulb_outline,
        ReportCategory.noise => Icons.volume_up_outlined,
        ReportCategory.accessibility => Icons.accessible,
        ReportCategory.other || null => Icons.report_outlined,
      };
}

class _Header extends StatelessWidget {
  const _Header({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        CircleAvatar(radius: 18, child: Text(post.author.initials)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(post.author.name, style: theme.textTheme.titleSmall),
              Text('${post.author.barri} · ${timeAgo(post.createdAt)}',
                  style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusText extends StatelessWidget {
  const _StatusText({required this.status});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (status) {
      ReportStatus.open => scheme.error,
      ReportStatus.inProgress => scheme.tertiary,
      ReportStatus.resolved => scheme.primary,
    };
    return Text(status.label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color));
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.post,
    required this.isMine,
    required this.onKudos,
    required this.onConfirm,
  });

  final Post post;
  final bool isMine;
  final VoidCallback onKudos;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canConfirm = post.kind == PostKind.report &&
        post.status != ReportStatus.resolved &&
        !isMine;

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton.icon(
          onPressed: onKudos,
          icon: Icon(
            post.kudosByMe ? Icons.favorite : Icons.favorite_border,
            color: post.kudosByMe ? scheme.primary : null,
          ),
          label: Text('Gràcies · ${post.kudos}'),
        ),
        if (canConfirm)
          TextButton.icon(
            onPressed: post.confirmedByMe ? null : onConfirm,
            icon: Icon(post.confirmedByMe ? Icons.visibility : Icons.visibility_outlined),
            label: Text(post.confirmedByMe
                ? 'Confirmada · ${post.confirmations}'
                : 'Jo també ho he vist · ${post.confirmations}'),
          ),
        if (post.comments > 0)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text('${post.comments} comentaris',
                style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }
}

String timeAgo(DateTime date) {
  final d = DateTime.now().difference(date);
  if (d.inMinutes < 1) return 'ara';
  if (d.inMinutes < 60) return 'fa ${d.inMinutes} min';
  if (d.inHours < 24) return 'fa ${d.inHours} h';
  if (d.inDays == 1) return 'ahir';
  return 'fa ${d.inDays} dies';
}
