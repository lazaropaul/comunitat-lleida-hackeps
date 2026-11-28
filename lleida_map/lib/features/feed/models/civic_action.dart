/// Accions que donen punts. El mapa les dispara a través de
/// GamifiedIncidentRepository; reciclar, bus i comerç, des del feed o el mapa.
enum CivicActionType {
  report,
  confirmReport,
  reportResolved,
  recycle,
  publicTransport,
  walk,
  localShop,
  shareStats,
}

/// Estadístiques d'activitat d'un període (setmana o mes).
/// És el que es comparteix "estil Strava".
class ActivityStats {
  const ActivityStats({
    required this.busTrips,
    required this.recycledKg,
    required this.reports,
    required this.resolvedReports,
  });

  final int busTrips;
  final double recycledKg;
  final int reports;
  final int resolvedReports;

  /// Estimació: un viatge en bus en lloc de cotxe a Lleida (~4 km)
  /// estalvia ~0,6 kg de CO2; reciclar 1 kg, ~0,5 kg de CO2.
  double get co2SavedKg => busTrips * 0.6 + recycledKg * 0.5;

  factory ActivityStats.fromJson(Map<String, dynamic> json) => ActivityStats(
        busTrips: (json['bus_trips'] as num).toInt(),
        recycledKg: (json['recycled_kg'] as num).toDouble(),
        reports: (json['reports'] as num).toInt(),
        resolvedReports: (json['resolved_reports'] as num).toInt(),
      );

  Map<String, dynamic> toJson() => {
        'bus_trips': busTrips,
        'recycled_kg': recycledKg,
        'reports': reports,
        'resolved_reports': resolvedReports,
      };
}
