import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../feed_style.dart';
import '../l10n_labels.dart';
import '../models/official_update.dart';

extension TicketStageLabel on TicketStage {
  String label(AppLocalizations l) => switch (this) {
        TicketStage.received => l.ticketReceived,
        TicketStage.inProgress => l.ticketInProgress,
        TicketStage.resolved => l.ticketResolved,
      };

  Color get color => switch (this) {
        TicketStage.received => FeedStyle.official,
        TicketStage.inProgress => const Color(0xFFE08A00),
        TicketStage.resolved => const Color(0xFF2E7D32),
      };
}

/// Seguiment de la incidència com un tiquet: Rebuda → En curs → Resolta,
/// amb l'última resposta de l'Ajuntament destacada.
class TicketTracker extends StatelessWidget {
  const TicketTracker({super.key, required this.updates});

  final List<OfficialUpdate> updates;

  @override
  Widget build(BuildContext context) {
    if (updates.isEmpty) return const SizedBox.shrink();
    final last = updates.last;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Steps(current: last.stage),
          const SizedBox(height: 10),
          OfficialReplyBox(message: last.message, at: last.at, pinned: last.pinned, photo: last.photo),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.current});

  final TicketStage current;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    const stages = TicketStage.values;
    final color = current.color;
    final off = Colors.black.withAlpha(20);

    return Row(
      children: [
        for (var i = 0; i < stages.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 3,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: i <= current.index ? color : off,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(shape: BoxShape.circle, color: i <= current.index ? color : off),
                child: i < current.index || current == TicketStage.resolved
                    ? const Icon(Icons.check, size: 12, color: Colors.white)
                    : i == current.index
                        ? const Icon(Icons.circle, size: 7, color: Colors.white)
                        : null,
              ),
              const SizedBox(width: 5),
              Text(
                stages[i].label(l),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: i == current.index ? FontWeight.w800 : FontWeight.w500,
                  color: i <= current.index ? color : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Caixa blava de resposta oficial (al post i als comentaris).
class OfficialReplyBox extends StatelessWidget {
  const OfficialReplyBox({
    super.key,
    required this.message,
    required this.at,
    required this.pinned,
    this.photo,
  });

  final String message;

  /// Foto de prova de la resolució.
  final Uint8List? photo;
  final DateTime at;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: FeedStyle.officialLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FeedStyle.official.withAlpha(pinned ? 90 : 30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            radius: 15,
            backgroundColor: FeedStyle.official,
            child: Icon(Icons.account_balance, size: 16, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        cityHall.name,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: FeedStyle.official, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.verified, size: 15, color: FeedStyle.official),
                    const Spacer(),
                    if (pinned) const Icon(Icons.push_pin, size: 15, color: FeedStyle.official),
                  ],
                ),
                Text(
                  '${l.officialReply} · ${timeAgo(l, at)}',
                  style: theme.textTheme.labelSmall?.copyWith(color: FeedStyle.official.withAlpha(180)),
                ),
                const SizedBox(height: 4),
                Text(message, style: theme.textTheme.bodyMedium?.copyWith(color: const Color(0xFF15305E))),
                if (photo case final bytes?) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        child: InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain)),
                      ),
                    ),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(bytes, height: 150, width: double.infinity, fit: BoxFit.cover),
                        ),
                        Positioned(
                          left: 8,
                          bottom: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: FeedStyle.official,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.photo_camera, size: 13, color: Colors.white),
                                const SizedBox(width: 4),
                                Text(l.officialProofPhoto,
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
