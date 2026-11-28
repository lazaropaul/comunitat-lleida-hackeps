import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../gamification/points_engine.dart';
import '../models/civic_action.dart';
import '../state/feed_controller.dart';
import 'share_stats_sheet.dart';

/// Accions ràpides: reciclar, agafar el bus o compartir la setmana.
/// Quan el mapa tingui "he reciclat aquí" / "he agafat el bus aquí",
/// cridaran el mateix FeedController.registerAction.
Future<void> showLogActionSheet(BuildContext context, FeedController controller) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      final l = sheetContext.l10n;
      final theme = Theme.of(sheetContext);

      Widget option(IconData icon, Color color, String label, int? points, VoidCallback onTap) {
        return ListTile(
          leading: CircleAvatar(backgroundColor: color.withAlpha(36), child: Icon(icon, color: color)),
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: points == null
              ? const Icon(Icons.chevron_right)
              : Text(l.rewardPoints(points),
                  style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
          onTap: onTap,
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(l.logActionTitle,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              ),
              option(Icons.recycling, const Color(0xFF2E7D32), l.logRecycle,
                  PointsEngine.basePoints[CivicActionType.recycle], () {
                Navigator.pop(sheetContext);
                controller.registerAction(CivicActionType.recycle);
              }),
              option(Icons.directions_bus, const Color(0xFFD32F2F), l.logBus,
                  PointsEngine.basePoints[CivicActionType.publicTransport], () {
                Navigator.pop(sheetContext);
                controller.registerAction(CivicActionType.publicTransport);
              }),
              option(Icons.ios_share, const Color(0xFF1565C0), l.logShareWeek, null, () {
                Navigator.pop(sheetContext);
                showShareStatsSheet(context, controller);
              }),
            ],
          ),
        ),
      );
    },
  );
}
