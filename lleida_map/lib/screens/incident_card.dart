import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/incident.dart';

/// Tarjeta de una incidencia con sus acciones: apoyar la de otro o borrar
/// la propia.
class IncidentCard extends StatelessWidget {
  const IncidentCard({
    super.key,
    required this.incident,
    required this.isMine,
    required this.supportedByMe,
    required this.onToggleSupport,
    required this.onDelete,
  });

  final Incident incident;
  final bool isMine;
  final bool supportedByMe;
  final VoidCallback? onToggleSupport;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final i = incident;
    final theme = Theme.of(context);
    final supports = switch (i.supportCount) {
      0 => 'sense suports',
      1 => '1 suport',
      final n => '$n suports',
    };
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(i.type.icon, color: incidentColor),
              const SizedBox(width: 8),
              Expanded(child: Text(i.type.label, style: theme.textTheme.titleMedium)),
              if (isMine)
                const Chip(label: Text('Teva'), visualDensity: VisualDensity.compact),
              if (i.isDemo)
                const Chip(label: Text('Exemple'), visualDensity: VisualDensity.compact),
            ]),
            const SizedBox(height: 4),
            Text('${i.dateLabel} · ${i.isOpen ? 'oberta' : 'resolta'} · $supports',
                style: theme.textTheme.bodySmall),
            if (i.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(i.description),
            ],
            if (i.photo case final photo?) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _showPhoto(context, photo),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(photo, height: 160, width: double.infinity, fit: BoxFit.cover),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: isMine
                  ? TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Esborrar'),
                      onPressed: onDelete,
                    )
                  : supportedByMe
                      ? OutlinedButton.icon(
                          icon: const Icon(Icons.thumb_up),
                          label: const Text('Retirar el suport'),
                          onPressed: onToggleSupport,
                        )
                      : FilledButton.tonalIcon(
                          icon: const Icon(Icons.thumb_up_outlined),
                          label: const Text('Hi dono suport'),
                          onPressed: onToggleSupport,
                        ),
            ),
          ],
        ),
      ),
    );
  }

  static void _showPhoto(BuildContext context, Uint8List photo) => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: GestureDetector(
            onTap: () => Navigator.pop(dialogContext),
            child: InteractiveViewer(child: Image.memory(photo)),
          ),
        ),
      );
}
