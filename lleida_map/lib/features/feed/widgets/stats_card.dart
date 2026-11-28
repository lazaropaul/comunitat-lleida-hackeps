import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../l10n_labels.dart';
import '../models/civic_action.dart';

/// Targeta de números grans estil Strava.
class StatsCard extends StatelessWidget {
  const StatsCard({super.key, required this.stats, this.title});

  final ActivityStats stats;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B5E20), Color(0xFF00695C)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.eco, color: Color(0xFFA5D6A7), size: 18),
              const SizedBox(width: 6),
              Text(title ?? l.statsThisWeek,
                  style: theme.textTheme.labelLarge?.copyWith(color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            decimal(l, stats.co2SavedKg),
            style: theme.textTheme.displaySmall
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1),
          ),
          Text(l.statsCo2, style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70)),
          const SizedBox(height: 14),
          Row(
            children: [
              _Metric(icon: Icons.directions_bus, value: '${stats.busTrips}', label: l.statsBusTrips),
              _Metric(icon: Icons.recycling, value: decimal(l, stats.recycledKg), label: l.statsRecycledKg),
              _Metric(icon: Icons.campaign, value: '${stats.reports}', label: l.statsReports),
              _Metric(icon: Icons.task_alt, value: '${stats.resolvedReports}', label: l.statsResolved),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white70, size: 18),
          const SizedBox(height: 4),
          Text(value,
              style: theme.textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
          Text(label,
              maxLines: 2,
              style: theme.textTheme.labelSmall?.copyWith(color: Colors.white70)),
        ],
      ),
    );
  }
}
