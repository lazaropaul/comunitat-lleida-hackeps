import '../l10n/app_localizations.dart';
import '../l10n/dates.dart';

/// Franja horaria en minutos desde medianoche: [start, end).
class TimeRange {
  const TimeRange(this.start, this.end);
  final int start;
  final int end;

  static TimeRange hours(int fromHour, int toHour) => TimeRange(fromHour * 60, toHour * 60);
}


/// Horario semanal. Los festivos no se modelan: el texto oficial los indica.
class OpeningHours {
  const OpeningHours(this.byWeekday);

  /// DateTime.monday..DateTime.sunday → franjas de ese día.
  final Map<int, List<TimeRange>> byWeekday;

  static int _minutes(DateTime t) => t.hour * 60 + t.minute;

  /// "9:30" a partir de minuts des de mitjanit.
  static String clock(int minutes) => _clock(minutes);

  static String _clock(int minutes) =>
      '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';

  bool isOpenAt(DateTime t) => (byWeekday[t.weekday] ?? const [])
      .any((r) => _minutes(t) >= r.start && _minutes(t) < r.end);

  /// Frase corta para la ficha: "Obert ara · tanca a les 20:00" o
  /// "Tancat · obre demà a les 9:00". Sense [l], en català.
  String statusAt(DateTime t, [AppLocalizations? l]) {
    final text = l ?? catalanL10n;
    final now = _minutes(t);
    for (final r in byWeekday[t.weekday] ?? const <TimeRange>[]) {
      if (now >= r.start && now < r.end) return text.hoursOpenNow(_clock(r.end));
    }
    for (var d = 0; d < 8; d++) {
      final day = DateTime(t.year, t.month, t.day + d);
      final ranges = [...?byWeekday[day.weekday]]..sort((a, b) => a.start.compareTo(b.start));
      for (final r in ranges) {
        if (d == 0 && r.start <= now) continue;
        final when = switch (d) {
          0 => text.hoursToday,
          1 => text.hoursTomorrow,
          _ => weekdayName(day.weekday, text),
        };
        return text.hoursClosedOpens(when, _clock(r.start));
      }
    }
    return text.hoursClosed;
  }

  /// {"1": [[540, 810], [960, 1200]], ...}: dia → franges en minuts.
  Map<String, dynamic> toJson() => {
        for (final MapEntry(key: day, value: ranges) in byWeekday.entries)
          '$day': [
            for (final r in ranges) [r.start, r.end],
          ],
      };

  factory OpeningHours.fromJson(Map<String, dynamic> j) => OpeningHours({
        for (final MapEntry(key: day, value: ranges) in j.entries)
          int.parse(day): [
            for (final r in ranges as List) TimeRange((r as List)[0] as int, r[1] as int),
          ],
      });

  /// "Dl–Dv 9:00–13:30, 16:00–19:00 · Ds 9:00–14:00"
  /// Sense [l], en català.
  String describe([AppLocalizations? l]) {
    final text = l ?? catalanL10n;
    final days = text.hoursDaysShort.split(',');
    final abbr = {for (var i = 1; i <= 7; i++) i: days[i - 1]};
    String fmt(List<TimeRange> rs) =>
        rs.map((r) => '${_clock(r.start)}–${_clock(r.end)}').join(', ');
    final allDay = byWeekday.length == 7 &&
        byWeekday.values
            .every((rs) => rs.length == 1 && rs.single.start == 0 && rs.single.end >= 24 * 60);
    if (allDay) return text.hoursOpen24;
    final parts = <String>[];
    var d = 1;
    while (d <= 7) {
      final rs = byWeekday[d] ?? const <TimeRange>[];
      if (rs.isEmpty) {
        d++;
        continue;
      }
      var e = d;
      while (e < 7 && _same(byWeekday[e + 1] ?? const [], rs)) {
        e++;
      }
      parts.add('${e == d ? abbr[d] : '${abbr[d]}–${abbr[e]}'} ${fmt(rs)}');
      d = e + 1;
    }
    return parts.isEmpty ? text.hoursClosed : parts.join(' · ');
  }

  static bool _same(List<TimeRange> a, List<TimeRange> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].start != b[i].start || a[i].end != b[i].end) return false;
    }
    return true;
  }

  static const _osmDays = {'Mo': 1, 'Tu': 2, 'We': 3, 'Th': 4, 'Fr': 5, 'Sa': 6, 'Su': 7};
  static const _osmMonths = {
    'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
    'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
  };
  static const _m = 'Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec';
  static const _d = 'Mo|Tu|We|Th|Fr|Sa|Su';
  static final _monthRe = RegExp('^($_m)(?:-($_m))?:?\\s+');
  static final _daysRe =
      RegExp('^((?:$_d|PH)(?:-(?:$_d))?(?:\\s*,\\s*(?:$_d|PH)(?:-(?:$_d))?)*)(?:\\s+|\$)');
  // "20:00+" (tancament obert) es llegeix com a tancament a les 20:00.
  static final _timeRe = RegExp(r'^(\d{1,2}):(\d{2})\s*-\s*(\d{1,2}):(\d{2})\+?$');

  /// Llegeix l'etiqueta opening_hours d'OpenStreetMap (els formats habituals:
  /// "Mo-Fr 09:00-13:30,16:00-20:00; Sa 10:00-14:00", "24/7", "Su off",
  /// regles de mesos com "Jul-Aug: Mo-Fr 09:00-14:00"). Els festius (PH)
  /// s'ignoren. Si troba un format que no entén, retorna null i la fitxa
  /// mostra el text original.
  static OpeningHours? parseOsm(String raw, {DateTime? at}) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    if (s == '24/7') {
      return OpeningHours({for (var d = 1; d <= 7; d++) d: [const TimeRange(0, 24 * 60)]});
    }
    final month = (at ?? DateTime.now()).month;
    final result = <int, List<TimeRange>>{};
    for (var rule in s.split(';')) {
      rule = rule.trim();
      if (rule.isEmpty) continue;

      final mm = _monthRe.firstMatch(rule);
      if (mm != null) {
        final from = _osmMonths[mm.group(1)]!;
        final to = _osmMonths[mm.group(2) ?? mm.group(1)]!;
        final inRange =
            from <= to ? month >= from && month <= to : month >= from || month <= to;
        rule = rule.substring(mm.end).trim();
        if (!inRange) continue; // regla d'un altre període de l'any
      }

      var days = {1, 2, 3, 4, 5, 6, 7};
      final dm = _daysRe.firstMatch(rule);
      if (dm != null) {
        days = {};
        for (final part in dm.group(1)!.split(',')) {
          final p = part.trim();
          if (p == 'PH') continue;
          final ends = p.split('-');
          final a = _osmDays[ends.first]!;
          final b = _osmDays[ends.last]!;
          for (var day = a;; day = day % 7 + 1) {
            days.add(day);
            if (day == b) break;
          }
        }
        rule = rule.substring(dm.end).trim();
        if (days.isEmpty) continue; // només festius
      }

      if (rule.toLowerCase() == 'off' || rule.toLowerCase() == 'closed') {
        for (final day in days) {
          result[day] = const [];
        }
        continue;
      }
      final ranges = <TimeRange>[];
      for (final t in rule.split(',')) {
        final tm = _timeRe.firstMatch(t.trim());
        if (tm == null) return null;
        final start = int.parse(tm.group(1)!) * 60 + int.parse(tm.group(2)!);
        var end = int.parse(tm.group(3)!) * 60 + int.parse(tm.group(4)!);
        if (start >= 24 * 60) return null;
        if (end <= start) end = 24 * 60; // passa de mitjanit: fins a les 24:00
        ranges.add(TimeRange(start, end));
      }
      for (final day in days) {
        result[day] = ranges;
      }
    }
    return result.isEmpty ? null : OpeningHours(result);
  }
}
