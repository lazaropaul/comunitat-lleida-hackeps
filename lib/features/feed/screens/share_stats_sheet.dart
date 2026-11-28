import 'package:flutter/material.dart';

import '../models/civic_action.dart';
import '../state/feed_controller.dart';
import '../widgets/stats_card.dart';

/// Full inferior per publicar les estadístiques de la setmana (estil Strava).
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
    await widget.controller.shareStats(stats, text: text.isEmpty ? null : text);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: FutureBuilder<ActivityStats>(
        future: _stats,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
          }
          final stats = snap.data!;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Comparteix la teva setmana', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Els teus veïns veuran el que has aportat al barri.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              StatsCard(stats: stats),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                maxLength: 140,
                decoration: const InputDecoration(
                  hintText: 'Afegeix un comentari (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _publishing ? null : () => _publish(stats),
                icon: const Icon(Icons.send),
                label: const Text('Publica al feed'),
              ),
            ],
          );
        },
      ),
    );
  }
}
