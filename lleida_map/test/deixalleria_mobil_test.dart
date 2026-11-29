import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/data/deixalleria_mobil_2026.dart';
import 'package:lleida_civic/models/catalan_dates.dart';
import 'package:lleida_civic/models/poi.dart';

MobileStop _stop(String id) => deixalleriaMobil2026.firstWhere((s) => s.id == id);

void main() {
  test('the 2026 calendar has 24 stops, never on Sunday, one stop per day', () {
    expect(deixalleriaMobil2026, hasLength(24));
    final byDay = <DateTime, String>{};
    for (final s in deixalleriaMobil2026) {
      for (final d in s.dates) {
        expect(d.weekday, isNot(DateTime.sunday), reason: '${s.id} $d');
        expect(byDay.containsKey(d), isFalse, reason: '${s.id} i ${byDay[d]} el $d');
        byDay[d] = s.id;
      }
    }
  });

  test('a calendar row with "-" and "2-31" is read as in the PDF', () {
    final bordeta = _stop('mobil-pavello-bordeta');
    expect(bordeta.visits[2], isNull); // febrer: "-"
    expect(bordeta.visits[3], [2, 31]); // març: "2-31"
    expect(bordeta.visits[10], [1, 31]);
    expect(bordeta.dates.first, DateTime(2026, 1, 31));
  });

  test('next visit and status text', () {
    final cervantes = _stop('mobil-cervantes'); // desembre: dia 19
    expect(cervantes.nextVisit(DateTime(2026, 11, 28, 12)), DateTime(2026, 12, 19));
    expect(cervantes.statusAt(DateTime(2026, 11, 28, 12)),
        'Propera visita: dissabte 19 de desembre, de 14.30 a 19.30 h');
    expect(cervantes.statusAt(DateTime(2026, 12, 18, 9)), 'Demà de 14.30 a 19.30 h');
    expect(cervantes.statusAt(DateTime(2026, 12, 19, 10)), 'Avui de 14.30 a 19.30 h');
    expect(cervantes.statusAt(DateTime(2026, 12, 19, 15)), 'Ara és aquí, fins a les 19.30 h');
    expect(cervantes.isHereAt(DateTime(2026, 12, 19, 15)), isTrue);
    expect(cervantes.statusAt(DateTime(2026, 12, 19, 20)),
        'No hi ha més visites al calendari 2026');
  });

  test('Catalan dates elide "de" before a vowel', () {
    expect(catalanDayMonth(DateTime(2026, 4, 1)), "1 d'abril");
    expect(catalanDayMonth(DateTime(2026, 8, 5)), "5 d'agost");
    expect(catalanDayMonth(DateTime(2026, 12, 3)), '3 de desembre');
    expect(catalanDate(DateTime(2026, 12, 3)), 'dijous 3 de desembre');
  });

  test('every stop is a mobile-deixalleria POI inside the municipality', () {
    for (final s in deixalleriaMobil2026) {
      final poi = s.toPoi();
      expect(poi.layer, PoiLayer.deixalleriaMobil);
      expect(mobileStopFor(poi.id), same(s));
      expect(s.position.latitude, inInclusiveRange(41.54, 41.71), reason: s.id);
      expect(s.position.longitude, inInclusiveRange(0.47, 0.72), reason: s.id);
    }
    // Dues parades no poden ser al mateix punt.
    final positions = deixalleriaMobil2026.map((s) => s.position).toSet();
    expect(positions, hasLength(24));
    expect(positions.contains(const LatLng(0, 0)), isFalse);
  });
}
