import 'package:flutter/material.dart';

import 'data/deixalleries_lleida.dart';
import 'data/incident_repository.dart';
import 'data/overpass_poi_repository.dart';
import 'data/user_poi_repository.dart';
import 'screens/map_screen.dart';

void main() => runApp(const LleidaCivicApp());

class LleidaCivicApp extends StatelessWidget {
  const LleidaCivicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lleida Cívica',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF388E3C), useMaterial3: true),
      // Cambiar aquí por el repositorio del backend cuando esté listo.
      home: MapScreen(
        repository: CombinedPoiRepository(
          base: OverpassPoiRepository(),
          userStore: LocalUserPoiStore(),
          official: [for (final d in deixalleriesLleida) d.toPoi()],
        ),
        incidents: LocalIncidentRepository(),
      ),
    );
  }
}
