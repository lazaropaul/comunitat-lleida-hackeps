import 'package:intl/intl.dart';

import '../../l10n/l10n.dart';
import '../../models/incident.dart';
import 'gamification/points_engine.dart';
import 'models/civic_action.dart';
import 'models/monthly_wrap.dart';
import 'models/perspective.dart';

/// Textos traduïts per als enums del feed i del mapa.
extension CivicActionL10n on CivicActionType {
  String label(AppLocalizations l) => switch (this) {
        CivicActionType.report => l.actionReport,
        CivicActionType.confirmReport => l.actionConfirm,
        CivicActionType.reportResolved => l.actionResolved,
        CivicActionType.recycle => l.actionRecycle,
        CivicActionType.publicTransport => l.actionBus,
        CivicActionType.walk => l.actionWalk,
        CivicActionType.localShop => l.actionShop,
        CivicActionType.shareStats => l.actionShareStats,
      };
}

extension IncidentTypeL10n on IncidentType {
  String localized(AppLocalizations l) => switch (this) {
        IncidentType.contenidorPle => l.incidentContenidorPle,
        IncidentType.contenidorTrencat => l.incidentContenidorTrencat,
        IncidentType.residusFora => l.incidentResidusFora,
        IncidentType.paradaMalmesa => l.incidentParadaMalmesa,
        IncidentType.paradaSenseInfo => l.incidentParadaSenseInfo,
        IncidentType.calcada => l.incidentCalcada,
        IncidentType.enllumenat => l.incidentEnllumenat,
        IncidentType.abocament => l.incidentAbocament,
        IncidentType.altres => l.incidentAltres,
      };
}

extension CitizenProfileL10n on CitizenProfile {
  String label(AppLocalizations l) => switch (this) {
        CitizenProfile.neighbour => l.profileNeighbour,
        CitizenProfile.youth => l.profileYouth,
        CitizenProfile.shopkeeper => l.profileShopkeeper,
        CitizenProfile.nightWoman => l.profileNightWoman,
        CitizenProfile.elderly => l.profileElderly,
      };
}

extension LevelL10n on Level {
  String name(AppLocalizations l) => switch (index) {
        1 => l.levelName1,
        2 => l.levelName2,
        3 => l.levelName3,
        4 => l.levelName4,
        _ => l.levelName5,
      };
}

extension ChallengeL10n on DailyChallenge {
  String title(AppLocalizations l) => switch (action) {
        CivicActionType.confirmReport => l.challengeConfirm(goal),
        CivicActionType.recycle => l.challengeRecycle(goal),
        CivicActionType.publicTransport => l.challengeBus(goal),
        // El repte del dia el tria el servidor: pot ser qualsevol acció.
        CivicActionType.walk => l.challengeWalk(goal),
        CivicActionType.localShop => l.challengeShop(goal),
        CivicActionType.shareStats => l.challengeShare,
        _ => l.challengeReport(goal),
      };
}

String timeAgo(AppLocalizations l, DateTime date) {
  final d = DateTime.now().difference(date);
  if (d.inMinutes < 1) return l.timeNow;
  if (d.inMinutes < 60) return l.timeMinutes(d.inMinutes);
  if (d.inHours < 24) return l.timeHours(d.inHours);
  if (d.inDays == 1) return l.timeYesterday;
  return l.timeDays(d.inDays);
}

/// "novembre", "noviembre", "November" segons l'idioma.
String monthName(AppLocalizations l, DateTime month) => DateFormat.MMMM(l.localeName).format(month);

String decimal(AppLocalizations l, double value, {int digits = 1}) =>
    NumberFormat.decimalPatternDigits(locale: l.localeName, decimalDigits: digits).format(value);
