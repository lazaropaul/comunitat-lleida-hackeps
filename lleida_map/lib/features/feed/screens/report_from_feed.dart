import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/incident_repository.dart';
import '../../../l10n/l10n.dart';
import '../../../location/location_service.dart';
import '../../../models/incident.dart';
import '../../../screens/report_incident_sheet.dart';
import '../../../screens/voice_dictation_button.dart' show Transcribe;

/// Reportar una incidència al carrer des del feed, amb el mateix formulari
/// que el mapa. La ubicació es busca mentre l'usuari omple el formulari.
/// Es desa a través del repositori del mapa, així també suma punts.
Future<Incident?> reportIncidentFromFeed(
  BuildContext context, {
  required IncidentRepository incidents,
  required String userId,
  Transcribe? transcribe,
}) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final position = _locate();

  final draft = await showModalBottomSheet<IncidentDraft>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ReportIncidentSheet(target: IncidentTarget.street, transcribe: transcribe),
  );
  if (draft == null) return null;

  messenger.showSnackBar(SnackBar(content: Text(l.reportLocating), duration: const Duration(seconds: 2)));
  final where = await position;
  messenger.hideCurrentSnackBar();
  if (where == null) {
    messenger.showSnackBar(SnackBar(content: Text(l.reportNoLocation)));
    return null;
  }

  final now = DateTime.now();
  final incident = Incident(
    id: 'inc-${now.microsecondsSinceEpoch}',
    type: draft.type,
    position: where,
    createdAt: now,
    description: draft.description,
    authorId: userId,
    photo: draft.photo,
  );
  final Incident saved;
  try {
    saved = await incidents.add(incident);
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l.reportFailed)));
    return null;
  }
  messenger.showSnackBar(SnackBar(content: Text(l.reportSaved)));
  return saved;
}

Future<LatLng?> _locate() async {
  final service = LocationService();
  try {
    if (await service.ensurePermission() != LocationStatus.ok) return null;
    return await service.positions().first.timeout(const Duration(seconds: 15));
  } catch (_) {
    return null;
  }
}
