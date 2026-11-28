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
}

/// Resposta oficial de l'Ajuntament a una incidència. Es mostra fixada i amb
/// un color propi durant uns dies, perquè qui reporta vegi que se l'escolta.
class OfficialUpdate {
  const OfficialUpdate({required this.stage, required this.message, required this.at});

  final TicketStage stage;
  final String message;
  final DateTime at;

  static const pinDuration = Duration(days: 3);

  bool get pinned => DateTime.now().difference(at) < pinDuration;
}

/// Compte oficial de l'Ajuntament.
const cityHall = UserSummary(
  id: 'ajuntament',
  username: 'ajuntamentlleida',
  displayName: 'Ajuntament de Lleida',
  neighborhood: 'Lleida',
);
