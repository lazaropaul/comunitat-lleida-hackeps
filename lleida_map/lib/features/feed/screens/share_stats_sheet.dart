import 'package:flutter/material.dart';

import '../../../l10n/errors.dart';
import '../../../l10n/l10n.dart';
import '../models/civic_action.dart';
import '../state/feed_controller.dart';
import '../widgets/stats_card.dart';

Future<void> showShareStatsSheet(BuildContext context, FeedController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => ShareStatsSheet(controller: controller),
  );
}

/// Publicar les estadístiques de la setmana (estil Strava).
class ShareStatsSheet extends StatefulWidget {
  const ShareStatsSheet({super.key, required this.controller});

  final FeedController controller;

  @override
  State<ShareStatsSheet> createState() => _ShareStatsSheetState();
}

class _ShareStatsSheetState extends State<ShareStatsSheet> {
  final _text = TextEditingController();
  late final Future<ActivityStats> _stats = widget.controller.weeklyStats();
  bool _publishing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _publish(ActivityStats stats) async {
    setState(() => _publishing = true);
    final text = _text.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    final toast = context.l10n.publishedToast;
    final failed = context.l10n.actionFailed;
    try {
      await widget.controller.shareStats(stats, text: text.isEmpty ? null : text);
    } catch (_) {
      if (mounted) setState(() => _publishing = false);
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      return;
    }
    // Publicat, però potser sense punts (compartir només es premia un cop al dia).
    if (!mounted) return;
    final failure = widget.controller.actionFailure;
    final error = failure == null ? null : errorText(failure, context.l10n);
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(
        content: Text(error == null ? toast : '$toast · $error'), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: FutureBuilder<ActivityStats>(
        future: _stats,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const SizedBox(height: 240, child: Center(child: CircularProgressIndicator()));
          }
          final stats = snap.data!;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.shareWeekTitle,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(l.shareWeekSubtitle, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              StatsCard(stats: stats),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                maxLength: 140,
                decoration: InputDecoration(
                  hintText: l.shareCommentHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: _publishing ? null : () => _publish(stats),
                icon: const Icon(Icons.send),
                label: Text(l.publishToFeed),
              ),
            ],
          );
        },
      ),
    );
  }
}
