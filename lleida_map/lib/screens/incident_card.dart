import 'package:flutter/material.dart';

import '../models/incident.dart';

/// Tarjeta de una incidencia: contadores de apoyo, votar la de otro
/// ("Sí, ho he vist" / "No, no ho he vist") o borrar la propia.
class IncidentCard extends StatelessWidget {
  const IncidentCard({
    super.key,
    required this.incident,
    required this.isMine,
    required this.myVote,
    required this.onVote,
    required this.onDelete,
  });

  final Incident incident;
  final bool isMine;

  /// Voto actual del usuario (null = no ha votado).
  final Vote? myVote;

  /// null mientras no se sabe quién es el usuario (botones desactivados).
  final ValueChanged<Vote>? onVote;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final i = incident;
    final theme = Theme.of(context);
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
            Text('${i.dateLabel} · ${_statusLabel(i.status)}',
                style: theme.textTheme.bodySmall),
            if (i.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(i.description),
            ],
            if (_photo(i) case final photo?) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _showPhoto(context, photo),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image(
                    image: photo,
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(children: [
              _VoteCount(
                icon: Icons.thumb_up_alt_outlined,
                count: i.supportCount,
                tooltip: _people(i.supportCount, 'hi dona suport', 'hi donen suport'),
              ),
              const SizedBox(width: 16),
              _VoteCount(
                icon: Icons.thumb_down_alt_outlined,
                count: i.rejectCount,
                tooltip: _people(i.rejectCount, 'no hi dona suport', 'no hi donen suport'),
              ),
              const Spacer(),
              if (isMine)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Esborrar'),
                  onPressed: onDelete,
                ),
            ]),
            if (!isMine) ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: _VoteButton(
                    selected: myVote == Vote.suport,
                    icon: Icons.thumb_up_alt_outlined,
                    selectedIcon: Icons.thumb_up_alt,
                    label: 'Sí, ho he vist',
                    onPressed: onVote == null ? null : () => onVote!(Vote.suport),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _VoteButton(
                    selected: myVote == Vote.noSuport,
                    icon: Icons.thumb_down_alt_outlined,
                    selectedIcon: Icons.thumb_down_alt,
                    label: 'No, no ho he vist',
                    onPressed: onVote == null ? null : () => onVote!(Vote.noSuport),
                  ),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }

  static String _people(int n, String one, String many) =>
      n == 1 ? '1 persona $one' : '$n persones $many';

  static String _statusLabel(IncidentStatus s) => switch (s) {
        IncidentStatus.oberta => 'oberta',
        IncidentStatus.enCurs => 'en curs',
        IncidentStatus.resolta => 'resolta',
      };

  /// La foto desada al dispositiu o, si ve del backend, la del servidor.
  static ImageProvider? _photo(Incident i) {
    if (i.photo case final bytes?) return MemoryImage(bytes);
    if (i.photoUrl case final url?) return NetworkImage(url);
    return null;
  }

  static void _showPhoto(BuildContext context, ImageProvider photo) => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: GestureDetector(
            onTap: () => Navigator.pop(dialogContext),
            child: InteractiveViewer(child: Image(image: photo)),
          ),
        ),
      );
}

class _VoteCount extends StatelessWidget {
  const _VoteCount({required this.icon, required this.count, required this.tooltip});
  final IconData icon;
  final int count;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18),
          const SizedBox(width: 4),
          Text('$count', style: Theme.of(context).textTheme.titleSmall),
        ]),
      );
}

/// Botón de voto: relleno si es el voto actual del usuario (pulsarlo otra
/// vez lo retira).
class _VoteButton extends StatelessWidget {
  const _VoteButton({
    required this.selected,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.onPressed,
  });

  final bool selected;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, maxLines: 2, textAlign: TextAlign.center);
    return selected
        ? FilledButton.icon(icon: Icon(selectedIcon), label: text, onPressed: onPressed)
        : OutlinedButton.icon(icon: Icon(icon), label: text, onPressed: onPressed);
  }
}
