import 'package:latlong2/latlong.dart';

import '../l10n/app_localizations.dart';
import '../l10n/dates.dart';
import '../models/poi.dart';

/// Parades de la deixalleria mòbil de Lleida, calendari 2026.
///
/// Font: Ajuntament de Lleida, "Calendari Deixalleria mòbil 2026" (PDF
/// publicat el 30/12/2025 a urbanisme.paeria.cat/sostenibilitat).
/// Horari: de 14.30 a 19.30 h, de dilluns a dissabte.
///
/// Coordenades: OpenStreetMap (Overpass), buscant cada carrer, plaça o
/// equipament. Les marcades `approximate` no s'han trobat exactes a OSM i
/// apunten al barri o a l'element més proper.
class MobileStop {
  MobileStop({
    required this.id,
    required this.place,
    required this.barri,
    required this.position,
    required String calendarRow,
    this.approximate = false,
  }) : visits = _parseRow(calendarRow);

  final String id;

  /// "Carrer o plaça" tal com surt al calendari.
  final String place;
  final String barri;
  final LatLng position;
  final bool approximate;

  /// Mes (1–12) → dies de visita aquell mes.
  final Map<int, List<int>> visits;

  static const year = 2026;
  static const startMinutes = 14 * 60 + 30;
  static const endMinutes = 19 * 60 + 30;
  static const hoursText = 'de 14.30 a 19.30 h';

  /// Fila del PDF: 12 cel·les (gener…desembre). "-" = cap visita;
  /// "2-31" = dues visites, els dies 2 i 31.
  static Map<int, List<int>> _parseRow(String row) {
    final cells = row.trim().split(RegExp(r'\s+'));
    if (cells.length != 12) throw ArgumentError('Calen 12 mesos: "$row"');
    return {
      for (var i = 0; i < 12; i++)
        if (cells[i] != '-') i + 1: cells[i].split('-').map(int.parse).toList(),
    };
  }

  List<DateTime> get dates => [
        for (final MapEntry(key: month, value: days) in visits.entries)
          for (final day in days) DateTime(year, month, day),
      ]..sort();

  /// Primera visita que encara no ha acabat (avui fins a les 19.30 compta).
  DateTime? nextVisit(DateTime now) {
    final minutes = now.hour * 60 + now.minute;
    for (final d in dates) {
      final sameDay = d.year == now.year && d.month == now.month && d.day == now.day;
      if (sameDay && minutes < endMinutes) return d;
      if (d.isAfter(now) && !sameDay) return d;
    }
    return null;
  }

  bool isHereAt(DateTime now) {
    final next = nextVisit(now);
    final minutes = now.hour * 60 + now.minute;
    return next != null &&
        next.day == now.day &&
        next.month == now.month &&
        next.year == now.year &&
        minutes >= startMinutes;
  }

  /// "Ara és aquí fins a les 19.30 h", "Avui de 14.30 a 19.30 h",
  /// "Demà de 14.30 a 19.30 h" o "Propera visita: dijous 3 de desembre".
  /// Sense [l], en català.
  String statusAt(DateTime now, [AppLocalizations? l]) {
    final text = l ?? catalanL10n;
    final next = nextVisit(now);
    if (next == null) return text.mobileNoMoreVisits(year);
    if (isHereAt(now)) return text.mobileHereNow(endText);
    final hours = hoursIn(text);
    final today = DateTime(now.year, now.month, now.day);
    final days = DateTime(next.year, next.month, next.day).difference(today).inDays;
    return switch (days) {
      0 => text.mobileToday(hours),
      1 => text.mobileTomorrow(hours),
      _ => text.mobileNextVisit(fullDate(next, text), hours),
    };
  }

  static const startText = '14.30';
  static const endText = '19.30';

  /// "de 14.30 a 19.30 h" en l'idioma de l'app.
  static String hoursIn(AppLocalizations l) => l.mobileHoursRange(startText, endText);

  Poi toPoi() => Poi(
        id: id,
        layer: PoiLayer.deixalleriaMobil,
        position: position,
        name: 'Deixalleria mòbil · $place',
        tags: {
          'name': 'Deixalleria mòbil · $place',
          'addr:full': '$place ($barri)',
          'opening_hours': 'Un dia al mes, $hoursText (calendari $year)',
          'phone': '900 102 042',
          'source': 'Ajuntament de Lleida (calendari $year)',
        },
      );
}

//                  Gen Feb Mar Abr Mai Jun Jul  Ago Set Oct  Nov Des
final deixalleriaMobil2026 = <MobileStop>[
  MobileStop(id: 'mobil-cervantes', place: 'Plaça Cervantes', barri: 'Centre Històric',
      position: const LatLng(41.61634, 0.62137),
      calendarRow: '21 19 20 21 22 20 21 20 19 21 19 19'),
  MobileStop(id: 'mobil-joana-raspall', place: 'Av. Joana Raspall - Pont Universitat',
      barri: 'Instituts', position: const LatLng(41.61032, 0.62248),
      calendarRow: '22 20 21 22 23 22 22 21 21 22 20 21'),
  MobileStop(id: 'mobil-bisbe-irurita', place: 'Bisbe Irurita - Escola Joan XXIII',
      barri: 'Universitat', position: const LatLng(41.61600, 0.61530),
      calendarRow: '23 21 23 23 25 23 23 22 22 23 21 22'),
  MobileStop(id: 'mobil-dra-castells', place: 'Dra. Castells, cantonada amb C/ Riu Ebre',
      barri: 'Cappont', position: const LatLng(41.60997, 0.62928),
      calendarRow: '24 23 24 24 26 25 24 24 23 24 23 23'),
  MobileStop(id: 'mobil-prat-de-la-riba', place: 'Prat de la Riba - Enric Granados',
      barri: 'Zona Alta', position: const LatLng(41.62023, 0.62195),
      calendarRow: '26 24 25 25 27 26 25 25 24 26 24 24'),
  MobileStop(id: 'mobil-clot-granotes', place: 'Plaça del Clot de les Granotes', barri: 'Clot',
      position: const LatLng(41.62350, 0.62240),
      calendarRow: '27 25 26 27 28 27 27 26 25 27 25 28'),
  MobileStop(id: 'mobil-cinto-verdaguer', place: 'Plaça Mossèn Cinto Verdaguer',
      barri: 'Centre Històric', position: const LatLng(41.62066, 0.62805),
      calendarRow: '28 26 27 28 29 29 28 27 26 28 26 29'),
  MobileStop(id: 'mobil-cami-picos', place: 'C/ Camí de Picos amb C/ Vilaller', barri: 'Cappont',
      position: const LatLng(41.61254, 0.63455),
      calendarRow: '29 27 28 29 30 30 29 28 28 29 27 30'),
  MobileStop(id: 'mobil-dr-fleming', place: 'Dr. Flèming - Alcalde Pujol',
      barri: 'Joc de la Bola / Camp d\'Esports', position: const LatLng(41.62102, 0.61254),
      calendarRow: '30 28 30 30 - 1 1-30 29 30 30 28 31'),
  MobileStop(id: 'mobil-pavello-bordeta', place: 'Pavelló de la Bordeta amb Pla d\'Urgell',
      barri: 'Bordeta', position: const LatLng(41.60145, 0.64530),
      calendarRow: '31 - 2-31 - 2 2 2-31 31 - 1-31 30 -'),
  MobileStop(id: 'mobil-penedes', place: 'C/ Penedès - darrere el mercat de Balàfia',
      barri: 'Balàfia', position: const LatLng(41.62929, 0.62262),
      calendarRow: '2 2 3 1 4 3 3 1 1 2 2 1'),
  MobileStop(id: 'mobil-maria-rubies', place: 'Plaça Maria Rúbies', barri: 'Pardinyes',
      position: const LatLng(41.62284, 0.63747),
      calendarRow: '3 3 4 2 5 4 4 3 2 3 3 2'),
  MobileStop(id: 'mobil-cami-marimunt', place: 'C/ Camí Marimunt - prop de les piscines municipals',
      barri: 'Secà de Sant Pere', position: const LatLng(41.63540, 0.62828), approximate: true,
      calendarRow: '5 4 5 4 6 5 6 4 3 5 4 3'),
  MobileStop(id: 'mobil-vila-rodona', place: 'C/ Vila-rodona - davant de les piscines municipals',
      barri: 'Magraners', position: const LatLng(41.60771, 0.66549),
      calendarRow: '7 5 6 7 7 6 7 5 4 6 5 4'),
  MobileStop(id: 'mobil-les-valls', place: 'Plaça Les Valls', barri: 'Ciutat Jardí',
      position: const LatLng(41.62610, 0.60173), approximate: true,
      calendarRow: '8 6 7 8 8 8 8 6 5 7 6 5'),
  MobileStop(id: 'mobil-morera-gatell', place: 'Arquitecte Morera i Gatell', barri: 'Vila Montcada',
      position: const LatLng(41.62937, 0.60668),
      calendarRow: '9 7 9 9 9 9 9 7 7 8 7 7'),
  MobileStop(id: 'mobil-llivia', place: 'Lateral del camp esportiu', barri: 'Llívia',
      position: const LatLng(41.64986, 0.64127),
      calendarRow: '10 9 10 10 12 10 10 8 8 9 9 9'),
  MobileStop(id: 'mobil-butsenit', place: 'Plaça de l\'Església', barri: 'Partida de Butsènit',
      position: const LatLng(41.57991, 0.57414),
      calendarRow: '12 10 11 11 13 11 11 10 9 10 10 10'),
  MobileStop(id: 'mobil-gualda', place: 'Local social - Ctra. de Torrefarrera',
      barri: 'Partida de Gualda', position: const LatLng(41.64456, 0.61223), approximate: true,
      calendarRow: '13 11 12 13 14 12 13 11 10 13 11 11'),
  MobileStop(id: 'mobil-rufea', place: 'Local social de Rufea', barri: 'Partida de Rufea',
      position: const LatLng(41.59426, 0.60970),
      calendarRow: '14 12 13 14 15 13 14 12 12 14 12 12'),
  MobileStop(id: 'mobil-les-basses', place: 'Benzinera Les Basses', barri: 'Montserrat - La Creu',
      position: const LatLng(41.63195, 0.59264),
      calendarRow: '15 13 14 15 16 15 15 13 14 15 13 14'),
  MobileStop(id: 'mobil-grenyana', place: 'Ermita de Grenyana', barri: 'Partida de Grenyana',
      position: const LatLng(41.64197, 0.66219),
      calendarRow: '16 14 16 16 18 16 16 14 15 16 14 15'),
  MobileStop(id: 'mobil-tres-pontets', place: 'Cruïlla Tres Pontets', barri: 'Partida de Vallcalent',
      position: const LatLng(41.60446, 0.59492), approximate: true,
      calendarRow: '17 16 17 17 19 17 17 17 16 17 16 16'),
  MobileStop(id: 'mobil-tempranillo', place: 'C/ Tempranillo', barri: 'Raimat',
      position: const LatLng(41.68350, 0.49950), approximate: true,
      calendarRow: '19 17 18 18 20 18 18 18 17 19 17 17'),
];

MobileStop? mobileStopFor(String poiId) {
  for (final s in deixalleriaMobil2026) {
    if (s.id == poiId) return s;
  }
  return null;
}
