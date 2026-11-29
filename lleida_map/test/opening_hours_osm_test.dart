import 'package:flutter_test/flutter_test.dart';
import 'package:lleida_civic/models/opening_hours.dart';

void main() {
  // 30/11/2026 és dilluns; 5/12/2026 dissabte; 6/12/2026 diumenge.
  final monday = DateTime(2026, 11, 30, 12);

  test('weekdays with a lunch break and Saturday morning', () {
    final h = OpeningHours.parseOsm(
        'Tu-Th 09:00-14:00, 17:00-20:00; Fr 09:00-20:00; Sa 09:00-14:00', at: monday)!;
    expect(h.isOpenAt(DateTime(2026, 12, 1, 10)), isTrue); // dimarts matí
    expect(h.isOpenAt(DateTime(2026, 12, 1, 15)), isFalse); // dimarts dinar
    expect(h.isOpenAt(DateTime(2026, 11, 30, 10)), isFalse); // dilluns tancat
    expect(h.describe(),
        'Dt–Dj 9:00–14:00, 17:00–20:00 · Dv 9:00–20:00 · Ds 9:00–14:00');
  });

  test('a rule without days applies every day; 24/7', () {
    expect(OpeningHours.parseOsm('08:00-19:30', at: monday)!.describe(), 'Dl–Dg 8:00–19:30');
    expect(OpeningHours.parseOsm('24/7')!.describe(), 'Obert 24 hores');
  });

  test('later rules override earlier ones and "off" closes the day', () {
    final h = OpeningHours.parseOsm('Mo-Sa 10:00-20:00; We off', at: monday)!;
    expect(h.describe(), 'Dl–Dt 10:00–20:00 · Dj–Ds 10:00–20:00');
    expect(h.isOpenAt(DateTime(2026, 12, 2, 12)), isFalse); // dimecres
  });

  test('month rules only apply in their months', () {
    const s = 'Mo-Fr 09:00-13:30, 16:00-19:00; Jul-Aug: Mo-Fr 09:00-14:30';
    expect(OpeningHours.parseOsm(s, at: monday)!.describe(), 'Dl–Dv 9:00–13:30, 16:00–19:00');
    expect(OpeningHours.parseOsm(s, at: DateTime(2026, 7, 15))!.describe(), 'Dl–Dv 9:00–14:30');
    const wrap = 'Jun-Sep: Mo-Fr 09:00-13:00,15:30-20:00; Nov-May: Mo-Fr 09:00-13:00,15:00-19:00';
    expect(OpeningHours.parseOsm(wrap, at: DateTime(2026, 1, 10))!.describe(),
        'Dl–Dv 9:00–13:00, 15:00–19:00');
  });

  test('public holidays are ignored and unknown formats return null', () {
    expect(OpeningHours.parseOsm('Mo-Fr 09:00-14:00; PH off', at: monday)!.describe(),
        'Dl–Dv 9:00–14:00');
    expect(OpeningHours.parseOsm('de 9 a 14 h'), isNull);
    expect(OpeningHours.parseOsm(''), isNull);
    expect(OpeningHours.parseOsm('Mo-Fr 09:00-13:00, Sa 10:00-14:00'), isNull);
    expect(OpeningHours.parseOsm('Mo-Sa 10:00-13:30; Su Off', at: monday)!.describe(),
        'Dl–Ds 10:00–13:30');
    expect(OpeningHours.parseOsm('PH,Mo-Su 15:30-22:00+', at: monday)!.describe(),
        'Dl–Dg 15:30–22:00');
  });
}
