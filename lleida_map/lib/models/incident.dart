import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Sobre qué se reporta: determina qué tipos de incidencia se ofrecen.
enum IncidentTarget { container, busStop, street }

enum IncidentType {
  contenidorPle('Contenidor ple', Icons.delete_sweep, {IncidentTarget.container}),
  contenidorTrencat('Contenidor trencat', Icons.build, {IncidentTarget.container}),
  residusFora('Residus fora del contenidor', Icons.cleaning_services,
      {IncidentTarget.container, IncidentTarget.street}),
  paradaMalmesa('Marquesina o banc malmès', Icons.bus_alert, {IncidentTarget.busStop}),
  paradaSenseInfo('Falta informació d\'horaris', Icons.info_outline, {IncidentTarget.busStop}),
  calcada('Forat a la calçada o vorera', Icons.warning_amber, {IncidentTarget.street}),
  enllumenat('Enllumenat espatllat', Icons.lightbulb_outline, {IncidentTarget.street}),
  abocament('Abocament il·legal', Icons.delete_forever, {IncidentTarget.street}),
  altres('Altres', Icons.more_horiz,
      {IncidentTarget.container, IncidentTarget.busStop, IncidentTarget.street});

  const IncidentType(this.label, this.icon, this.targets);
  final String label;
  final IconData icon;
  final Set<IncidentTarget> targets;

  static List<IncidentType> forTarget(IncidentTarget t) =>
      values.where((type) => type.targets.contains(t)).toList();
}

/// El backend cambiará el estado cuando el ayuntamiento lo resuelva
/// o cuando otros usuarios lo validen.
enum IncidentStatus { oberta, resolta }

/// Voto de un usuario sobre la incidencia de otro. Cada usuario tiene como
/// mucho uno.
enum Vote { suport, noSuport }

const incidentColor = Color(0xFFF57C00);

class Incident {
  const Incident({
    required this.id,
    required this.type,
    required this.position,
    required this.createdAt,
    this.poiId,
    this.description = '',
    this.status = IncidentStatus.oberta,
    this.authorId = '',
    this.supporters = const [],
    this.rejecters = const [],
    this.photo,
  });

  final String id;
  final IncidentType type;
  final LatLng position;
  final DateTime createdAt;

  /// Contenedor o parada afectados; null si es una incidencia en la calle.
  final String? poiId;
  final String description;
  final IncidentStatus status;

  /// Quién la reportó. Vacío en incidencias anteriores a tener identidad.
  final String authorId;

  /// Usuarios (distintos del autor) que confirman que la incidencia existe.
  final List<String> supporters;

  /// Usuarios que no le dan apoyo (no existe, ya está arreglada, exagerada…).
  final List<String> rejecters;

  /// Foto JPEG comprimida, si el usuario adjuntó una.
  final Uint8List? photo;

  bool get isOpen => status == IncidentStatus.oberta;
  int get supportCount => supporters.length;
  int get rejectCount => rejecters.length;

  /// Voto actual de [userId], o null si no ha votado.
  Vote? voteOf(String? userId) {
    if (userId == null) return null;
    if (supporters.contains(userId)) return Vote.suport;
    if (rejecters.contains(userId)) return Vote.noSuport;
    return null;
  }

  /// Incidencia de ejemplo (ver DemoIncidents), no de un usuario real.
  bool get isDemo => authorId.startsWith('demo-');

  Incident copyWith({List<String>? supporters, List<String>? rejecters}) => Incident(
        id: id,
        type: type,
        position: position,
        createdAt: createdAt,
        poiId: poiId,
        description: description,
        status: status,
        authorId: authorId,
        supporters: supporters ?? this.supporters,
        rejecters: rejecters ?? this.rejecters,
        photo: photo,
      );

  String get dateLabel => '${createdAt.day}/${createdAt.month}/${createdAt.year}';

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'lat': position.latitude,
        'lon': position.longitude,
        'created_at': createdAt.toUtc().toIso8601String(),
        'poi_id': poiId,
        'description': description,
        'status': status.name,
        'author_id': authorId,
        'supporters': supporters,
        'rejecters': rejecters,
        'photo': photo == null ? null : base64Encode(photo!),
      };

  factory Incident.fromJson(Map<String, dynamic> j) => Incident(
        id: j['id'] as String,
        type: IncidentType.values.byName(j['type'] as String),
        position: LatLng((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble()),
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
        poiId: j['poi_id'] as String?,
        description: j['description'] as String? ?? '',
        status: IncidentStatus.values.byName(j['status'] as String? ?? 'oberta'),
        authorId: j['author_id'] as String? ?? '',
        supporters: List<String>.from(j['supporters'] as List? ?? const []),
        rejecters: List<String>.from(j['rejecters'] as List? ?? const []),
        photo: j['photo'] == null ? null : base64Decode(j['photo'] as String),
      );
}
