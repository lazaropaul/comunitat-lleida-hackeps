import 'package:flutter/material.dart';

import '../l10n/dates.dart';
import '../l10n/l10n.dart';
import '../models/opening_hours.dart';

/// Editor d'horari setmanal d'un comerç. Retorna l'[OpeningHours] amb
/// Navigator.pop, o null si es cancel·la.
class HoursEditorSheet extends StatefulWidget {
  const HoursEditorSheet({super.key, required this.placeName, this.initial});

  final String placeName;

  /// Horari de partida (el que ja es coneix); si és null, un de típic.
  final OpeningHours? initial;

  @override
  State<HoursEditorSheet> createState() => _HoursEditorSheetState();
}

class _HoursEditorSheetState extends State<HoursEditorSheet> {
  late final Map<int, List<TimeRange>> _days;
  String? _error;

  static List<TimeRange> _typical(int day) => switch (day) {
        <= DateTime.friday => [
            const TimeRange(9 * 60, 13 * 60 + 30),
            const TimeRange(16 * 60 + 30, 20 * 60),
          ],
        DateTime.saturday => [TimeRange.hours(10, 14)],
        _ => [],
      };

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _days = {
      for (var d = 1; d <= 7; d++)
        d: [...(initial == null ? _typical(d) : initial.byWeekday[d] ?? const [])],
    };
  }

  String _capital(String s) => s[0].toUpperCase() + s.substring(1);

  String _label(TimeRange r) => '${OpeningHours.clock(r.start)}–${OpeningHours.clock(r.end)}';

  Future<TimeOfDay?> _pickTime(int minutes, String help) => showTimePicker(
        context: context,
        helpText: help,
        initialTime: TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      );

  /// Demana l'hora d'obrir i la de tancar. null si es cancel·la o no és vàlid.
  Future<TimeRange?> _pickRange(TimeRange current) async {
    final open = await _pickTime(current.start, context.l10n.hoursEditorOpensAt);
    if (open == null || !mounted) return null;
    final close = await _pickTime(current.end, context.l10n.hoursEditorClosesAt);
    if (close == null) return null;
    final start = open.hour * 60 + open.minute;
    var end = close.hour * 60 + close.minute;
    if (end == 0) end = 24 * 60; // tanca a mitjanit
    if (end <= start) {
      setState(() => _error = context.l10n.hoursEditorCloseAfterOpen);
      return null;
    }
    setState(() => _error = null);
    return TimeRange(start, end);
  }

  Future<void> _editRange(int day, int index) async {
    final r = await _pickRange(_days[day]![index]);
    if (r != null) setState(() => _days[day]![index] = r);
  }

  Future<void> _addRange(int day) async {
    final ranges = _days[day]!;
    final suggestion = ranges.isEmpty
        ? TimeRange.hours(9, 14)
        : TimeRange(ranges.last.end + 60, (ranges.last.end + 240).clamp(0, 24 * 60));
    final r = await _pickRange(suggestion);
    if (r != null) setState(() => ranges.add(r));
  }

  void _copyMondayToWeekdays() => setState(() {
        for (var d = DateTime.tuesday; d <= DateTime.friday; d++) {
          _days[d] = [..._days[DateTime.monday]!];
        }
      });

  void _save() {
    final result = {
      for (final MapEntry(key: d, value: rs) in _days.entries)
        if (rs.isNotEmpty) d: [...rs]..sort((a, b) => a.start.compareTo(b.start)),
    };
    if (result.isEmpty) {
      setState(() => _error = context.l10n.hoursEditorPickOneDay);
      return;
    }
    Navigator.pop(context, OpeningHours(result));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.hoursEditorTitle, style: theme.textTheme.titleLarge),
            Text(widget.placeName),
            const SizedBox(height: 4),
            Text(l.hoursEditorHint,
                style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            for (var d = 1; d <= 7; d++) _dayRow(d),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.content_copy, size: 18),
                label: Text(l.hoursEditorCopyMonday),
                onPressed: _copyMondayToWeekdays,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ),
            FilledButton.icon(
              icon: const Icon(Icons.save),
              label: Text(l.hoursEditorSave),
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayRow(int day) {
    final ranges = _days[day]!;
    final open = ranges.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: 82, child: Text(_capital(weekdayName(day, context.l10n)))),
          Switch(
            value: open,
            onChanged: (on) => setState(() {
              final typical = _typical(day);
              _days[day] = !on ? [] : (typical.isEmpty ? [TimeRange.hours(10, 14)] : typical);
              _error = null;
            }),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: open
                ? Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (var i = 0; i < ranges.length; i++)
                        InputChip(
                          label: Text(_label(ranges[i])),
                          onPressed: () => _editRange(day, i),
                          onDeleted: () => setState(() => ranges.removeAt(i)),
                          visualDensity: VisualDensity.compact,
                        ),
                      if (ranges.length < 3)
                        IconButton(
                          tooltip: context.l10n.hoursEditorAddSlot,
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => _addRange(day),
                        ),
                    ],
                  )
                : Text(context.l10n.hoursClosed, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
