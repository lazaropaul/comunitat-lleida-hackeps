import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../feed_style.dart';
import '../gamification/points_engine.dart';
import '../models/civic_action.dart';
import '../state/feed_controller.dart';
import '../widgets/action_feedback.dart';
import 'qr_scan_screen.dart';
import 'share_stats_sheet.dart';

/// Accions ràpides: reportar una incidència, reciclar, agafar el bus o compartir la setmana.
/// Quan el mapa tingui "he reciclat aquí" / "he agafat el bus aquí",
/// cridaran el mateix FeedController.registerAction.
Future<void> showLogActionSheet(
  BuildContext context,
  FeedController controller, {
  VoidCallback? onReportIncident,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    // Sense això el full no passa de 9/16 de la pantalla i les últimes opcions
    // quedaven tallades; amb això creix fins al 90% i, si cal, es desplaça.
    isScrollControlled: true,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
    builder: (sheetContext) {
      final l = sheetContext.l10n;
      final theme = Theme.of(sheetContext);

      Widget option(IconData icon, Color color, String label, int? points, VoidCallback onTap,
          {String? subtitle}) {
        return ListTile(
          leading: CircleAvatar(backgroundColor: color.withAlpha(36), child: Icon(icon, color: color)),
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: points == null
              ? const Icon(Icons.chevron_right)
              : Text(l.rewardPoints(points),
                  style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
          onTap: onTap,
        );
      }

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(l.logActionTitle,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              ),
              if (onReportIncident != null)
                option(Icons.report_outlined, const Color(0xFFEF6C00), l.logReportIncident,
                    PointsEngine.basePoints[CivicActionType.report], () {
                  Navigator.pop(sheetContext);
                  onReportIncident();
                }, subtitle: l.logReportIncidentSubtitle),
              option(Icons.qr_code_scanner, FeedStyle.brandDark, l.logScanQr, null, () {
                Navigator.pop(sheetContext);
                openQrReader(context, controller);
              }, subtitle: l.logScanQrSubtitle),
              option(Icons.recycling, const Color(0xFF2E7D32), l.logRecycle,
                  PointsEngine.basePoints[CivicActionType.recycle], () {
                Navigator.pop(sheetContext);
                registerWithFeedback(context, controller, CivicActionType.recycle);
              }),
              option(Icons.directions_bus, const Color(0xFFD32F2F), l.logBus,
                  PointsEngine.basePoints[CivicActionType.publicTransport], () {
                Navigator.pop(sheetContext);
                verifyWithQr(context, controller, CivicActionType.publicTransport);
              }, subtitle: l.logQrSubtitle),
              option(Icons.storefront, const Color(0xFF6D4C41), l.logShop,
                  PointsEngine.basePoints[CivicActionType.localShop], () {
                Navigator.pop(sheetContext);
                verifyWithQr(context, controller, CivicActionType.localShop);
              }, subtitle: l.logQrSubtitle),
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
