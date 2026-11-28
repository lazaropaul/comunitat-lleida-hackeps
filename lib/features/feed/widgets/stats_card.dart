import 'package:flutter/material.dart';

import '../models/civic_action.dart';

/// Targeta de números grans estil Strava. Es fa servir al feed
/// i a la previsualització abans de publicar.
class StatsCard extends StatelessWidget {
  const StatsCard({super.key, required this.stats});

  final ActivityStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(stats.periodLabel, style: theme.textTheme.labelLarge),
          const SizedBox(height: 12),
          Row(
            children: [
              _Metric(value: '${stats.busTrips}', label: 'viatges en bus'),
              _Metric(value: stats.recycledKg.toStringAsFixed(1), label: 'kg reciclats'),
              _Metric(value: stats.co2SavedKg.toStringAsFixed(1), label: 'kg CO₂ evitats'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Metric(value: '${stats.reports}', label: 'incidències'),
              _Metric(value: '${stats.resolvedReports}', label: 'resoltes'),
              const Expanded(child: SizedBox()),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
