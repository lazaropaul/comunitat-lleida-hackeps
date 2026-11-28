/// Franja horaria en minutos desde medianoche: [start, end).
class TimeRange {
  const TimeRange(this.start, this.end);
  final int start;
  final int end;

  static TimeRange hours(int fromHour, int toHour) => TimeRange(fromHour * 60, toHour * 60);
}

const _weekdayNames = {
  DateTime.monday: 'dilluns',
  DateTime.tuesday: 'dimarts',
  DateTime.wednesday: 'dimecres',
  DateTime.thursday: 'dijous',
  DateTime.friday: 'divendres',
  DateTime.saturday: 'dissabte',
  DateTime.sunday: 'diumenge',
};

/// Horario semanal. Los festivos no se modelan: el texto oficial los indica.
class OpeningHours {
  const OpeningHours(this.byWeekday);

  /// DateTime.monday..DateTime.sunday → franjas de ese día.
  final Map<int, List<TimeRange>> byWeekday;

  static int _minutes(DateTime t) => t.hour * 60 + t.minute;

  static String _clock(int minutes) =>
      '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';

  bool isOpenAt(DateTime t) => (byWeekday[t.weekday] ?? const [])
      .any((r) => _minutes(t) >= r.start && _minutes(t) < r.end);

  /// Frase corta para la ficha: "Obert ara · tanca a les 20:00" o
  /// "Tancat · obre demà a les 9:00".
  String statusAt(DateTime t) {
    final now = _minutes(t);
    for (final r in byWeekday[t.weekday] ?? const <TimeRange>[]) {
      if (now >= r.start && now < r.end) return 'Obert ara · tanca a les ${_clock(r.end)}';
    }
    for (var d = 0; d < 8; d++) {
      final day = DateTime(t.year, t.month, t.day + d);
      final ranges = [...?byWeekday[day.weekday]]..sort((a, b) => a.start.compareTo(b.start));
      for (final r in ranges) {
        if (d == 0 && r.start <= now) continue;
        final when = switch (d) {
          0 => 'avui',
          1 => 'demà',
          _ => _weekdayNames[day.weekday]!,
        };
        return 'Tancat · obre $when a les ${_clock(r.start)}';
      }
    }
    return 'Tancat';
  }
}
