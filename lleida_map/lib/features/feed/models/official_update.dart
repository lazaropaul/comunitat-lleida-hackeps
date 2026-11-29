import 'dart:typed_data';

import 'user_profile.dart';

/// Fase del "tiquet" d'una incidència, vista per qui l'ha reportat.
/// Coincideix amb `ReportStatus` del backend (open / in_progress / resolved).
enum TicketStage {
  received,
  inProgress,
  resolved;

  static TicketStage fromApi(String value) => switch (value) {
        'in_progress' => inProgress,
        'resolved' => resolved,
        _ => received,
      };

  /// El valor de `stage` al backend.
  String get apiName => switch (this) {
        received => 'open',
        inProgress => 'in_progress',
        resolved => 'resolved',
      };
}

/// Resposta oficial de l'Ajuntament a una incidència. Es mostra fixada i amb
/// un color propi durant uns dies, perquè qui reporta vegi que se l'escolta.
class OfficialUpdate {
  const OfficialUpdate({
    required this.stage,
    required this.message,
    required this.at,
    this.automatic = false,
    this.photo,
  });

  final TicketStage stage;
  final String message;
  final DateTime at;

  /// Foto de prova. Obligatòria quan l'Ajuntament la dona per resolta.
  final Uint8List? photo;

  /// Acús de rebuda automàtic: es mostra, però no es fixa.
  final bool automatic;

  static const pinDuration = Duration(days: 3);

  bool get pinned => !automatic && DateTime.now().difference(at) < pinDuration;
}

/// Compte oficial de l'Ajuntament.
const cityHall = UserSummary(
  id: 'ajuntament',
  username: 'ajuntamentlleida',
  displayName: 'Ajuntament de Lleida',
  neighborhood: 'Lleida',
);
