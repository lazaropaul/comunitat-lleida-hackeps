import 'package:latlong2/latlong.dart';

/// Reports fets per veïns de [from] a incidències de [to].
class BarriFlow {
  const BarriFlow({required this.from, required this.to, required this.count});

  final String from;
  final String to;
  final int count;
}

/// Barris de Lleida amb un punt central aproximat (per dibuixar-los al mapa).
class Barris {
  static const centres = {
    'Centre Històric': LatLng(41.6170, 0.6240),
    'Cappont': LatLng(41.6070, 0.6320),
    'Pardinyes': LatLng(41.6255, 0.6320),
    'Universitat': LatLng(41.6150, 0.6160),
    'Balàfia': LatLng(41.6310, 0.6215),
    'Secà de Sant Pere': LatLng(41.6230, 0.6440),
    'Bordeta': LatLng(41.6020, 0.6170),
  };

  static List<String> get names => centres.keys.toList();

  /// Barri més proper a un punt.
  static String nearest(LatLng p) {
    const d = Distance();
    return centres.entries.reduce((a, b) => d(p, a.value) <= d(p, b.value) ? a : b).key;
  }
}

/// Xifres per creuar d'on és qui reporta i on reporta.
class FlowStats {
  FlowStats(List<BarriFlow> flows) {
    for (final f in flows) {
      _matrix.putIfAbsent(f.from, () => {}).update(f.to, (v) => v + f.count, ifAbsent: () => f.count);
    }
  }

  final Map<String, Map<String, int>> _matrix = {};

  int count(String from, String to) => _matrix[from]?[to] ?? 0;

  int get max => [for (final row in _matrix.values) ...row.values].fold(0, (a, b) => a > b ? a : b);

  /// Reports fets dins de [barri] (per veïns de qualsevol lloc).
  int reportsIn(String barri) => [for (final row in _matrix.values) row[barri] ?? 0].fold(0, (a, b) => a + b);

  /// Reports fets pels veïns de [barri] (siguin on siguin).
  int reportsBy(String barri) => (_matrix[barri]?.values ?? const <int>[]).fold(0, (a, b) => a + b);

  /// Part dels reports dels veïns de [barri] que són al seu propi barri (0-1).
  double localShare(String barri) {
    final total = reportsBy(barri);
    return total == 0 ? 0 : count(barri, barri) / total;
  }

  /// Barris ordenats de menys a més reports rebuts.
  List<String> leastReported() => Barris.names..sort((a, b) => reportsIn(a).compareTo(reportsIn(b)));

  /// Cap a on reporten els veïns de [barri], de més a menys (sense el propi barri).
  List<MapEntry<String, int>> destinations(String barri) =>
      (_matrix[barri]?.entries.where((e) => e.key != barri).toList() ?? [])
        ..sort((a, b) => b.value.compareTo(a.value));
}
