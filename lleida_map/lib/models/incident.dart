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

/// El estado lo cambia el Ayuntamiento (en el backend: open, in_progress, resolved).
enum IncidentStatus {
  oberta('open'),
  enCurs('in_progress'),
  resolta('resolved');

  const IncidentStatus(this.apiName);
  final String apiName;

  static IncidentStatus fromApi(String value) =>
      values.firstWhere((s) => s.apiName == value, orElse: () => oberta);
}

/// Voto de un usuario sobre la incidencia de otro. Cada usuario tiene como
/// mucho uno.
enum Vote {
  suport('support'),
  noSuport('no_support');

  const Vote(this.apiName);
  final String apiName;

  static Vote? fromApi(String? value) =>
      value == null ? null : values.where((v) => v.apiName == value).firstOrNull;
}

/// Los votos tal como los da el backend: solo los totales y el voto de quien
/// mira (no quién ha votado qué).
class VoteTally {
  const VoteTally({required this.support, required this.noSupport, this.mine});

  final int support;
  final int noSupport;
  final Vote? mine;
}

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
    this.photoUrl,
    this.tally,
    this.authorName,
    this.authorUsername,
    this.neighborhood,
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

  /// Foto JPEG comprimida, si el usuario adjuntó una (solo en el dispositivo).
  final Uint8List? photo;

  /// Foto en el servidor (URL completa), para las incidencias del backend.
  final String? photoUrl;

  /// Votos según el backend. Si es null, se cuentan [supporters] y [rejecters].
  final VoteTally? tally;

  /// Del backend: nombre visible y usuario de quien la reportó, y su barrio.
  final String? authorName;
  final String? authorUsername;
  final String? neighborhood;

  /// Abierta o en curso: sigue en el mapa hasta que se resuelve.
  bool get isOpen => status != IncidentStatus.resolta;
  bool get hasPhoto => photo != null || photoUrl != null;
  int get supportCount => tally?.support ?? supporters.length;
  int get rejectCount => tally?.noSupport ?? rejecters.length;

  /// Voto actual de [userId], o null si no ha votado. Con el backend, el
  /// voto es el de quien ha iniciado sesión.
  Vote? voteOf(String? userId) {
    if (userId == null) return null;
    if (tally case final t?) return t.mine;
    if (supporters.contains(userId)) return Vote.suport;
    if (rejecters.contains(userId)) return Vote.noSuport;
    return null;
  }

  /// Incidencia de ejemplo (ver DemoIncidents), no de un usuario real.
  bool get isDemo => authorId.startsWith('demo-');

  Incident copyWith({List<String>? supporters, List<String>? rejecters, VoteTally? tally}) =>
      Incident(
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
        photoUrl: photoUrl,
        tally: tally ?? this.tally,
        authorName: authorName,
        authorUsername: authorUsername,
        neighborhood: neighborhood,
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
        'photo_url': photoUrl,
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
        photoUrl: j['photo_url'] as String?,
      );

  /// Una incidencia tal como la da el backend (`GET /reports/map`, `/reports/{id}`).
  /// [resolveUrl] completa las URLs relativas de las fotos (`/media/…`).
  factory Incident.fromApi(Map<String, dynamic> j, {String? Function(String?)? resolveUrl}) {
    final author = j['author'] as Map<String, dynamic>? ?? const {};
    final photo = j['cover_photo_url'] as String?;
    return Incident(
      id: j['id'] as String,
      type: IncidentType.values.asNameMap()[j['incident_type']] ?? IncidentType.altres,
      position: LatLng((j['latitude'] as num).toDouble(), (j['longitude'] as num).toDouble()),
      createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      poiId: j['poi_id'] as String?,
      description: j['description'] as String? ?? '',
      status: IncidentStatus.fromApi(j['status'] as String? ?? 'open'),
      authorId: author['id'] as String? ?? '',
      photoUrl: resolveUrl == null ? photo : resolveUrl(photo),
      tally: VoteTally(
        support: j['like_count'] as int? ?? 0,
        noSupport: j['no_support_count'] as int? ?? 0,
        mine: Vote.fromApi(j['my_vote'] as String?),
      ),
      authorName: author['display_name'] as String? ?? author['username'] as String?,
      authorUsername: author['username'] as String?,
      neighborhood: j['neighborhood'] as String?,
    );
  }
}
