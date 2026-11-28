/// Accions que donen punts. El mapa (Miriam) i el backend (Paul)
/// registren aquestes mateixes accions.
enum CivicActionType {
  report('Incidència reportada'),
  confirmReport('Incidència confirmada'),
  reportResolved('Incidència resolta'),
  recycle('Reciclatge'),
  publicTransport('Viatge en bus'),
  shareStats('Estadístiques compartides');

  const CivicActionType(this.label);
  final String label;
}

/// Categories d'incidència a la via pública.
enum ReportCategory {
  container('Contenidor'),
  busStop('Parada de bus'),
  cleanliness('Brutícia'),
  lighting('Enllumenat'),
  noise('Soroll'),
  accessibility('Accessibilitat'),
  other('Altres');

  const ReportCategory(this.label);
  final String label;
}

enum ReportStatus {
  open('Oberta'),
  inProgress('En curs'),
  resolved('Resolta');

  const ReportStatus(this.label);
  final String label;
}

/// Estadístiques d'activitat d'un període (setmana o mes).
/// És el que es comparteix "estil Strava".
class ActivityStats {
  const ActivityStats({
    required this.periodLabel,
    required this.busTrips,
    required this.recycledKg,
    required this.reports,
    required this.resolvedReports,
  });

  final String periodLabel;
  final int busTrips;
  final double recycledKg;
  final int reports;
  final int resolvedReports;

  /// Estimació simple: un viatge en bus en lloc de cotxe a Lleida
  /// (~4 km) estalvia ~0,6 kg de CO2; reciclar 1 kg ~0,5 kg de CO2.
  double get co2SavedKg => busTrips * 0.6 + recycledKg * 0.5;

  factory ActivityStats.fromJson(Map<String, dynamic> json) => ActivityStats(
        periodLabel: json['periodLabel'] as String,
        busTrips: (json['busTrips'] as num).toInt(),
        recycledKg: (json['recycledKg'] as num).toDouble(),
        reports: (json['reports'] as num).toInt(),
        resolvedReports: (json['resolvedReports'] as num).toInt(),
      );

  Map<String, dynamic> toJson() => {
        'periodLabel': periodLabel,
        'busTrips': busTrips,
        'recycledKg': recycledKg,
        'reports': reports,
        'resolvedReports': resolvedReports,
      };
}
