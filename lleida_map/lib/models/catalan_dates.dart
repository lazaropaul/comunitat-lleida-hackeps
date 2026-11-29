const _weekdays = {
  DateTime.monday: 'dilluns',
  DateTime.tuesday: 'dimarts',
  DateTime.wednesday: 'dimecres',
  DateTime.thursday: 'dijous',
  DateTime.friday: 'divendres',
  DateTime.saturday: 'dissabte',
  DateTime.sunday: 'diumenge',
};

const _months = [
  'gener', 'febrer', 'març', 'abril', 'maig', 'juny',
  'juliol', 'agost', 'setembre', 'octubre', 'novembre', 'desembre',
];

String catalanWeekday(int weekday) => _weekdays[weekday]!;

/// "3 de desembre", "1 d'abril" (apòstrof davant de vocal).
String catalanDayMonth(DateTime d) {
  final month = _months[d.month - 1];
  final de = RegExp('^[aeiou]').hasMatch(month) ? "d'" : 'de ';
  return '${d.day} $de$month';
}

/// "dijous 3 de desembre"
String catalanDate(DateTime d) => '${catalanWeekday(d.weekday)} ${catalanDayMonth(d)}';
