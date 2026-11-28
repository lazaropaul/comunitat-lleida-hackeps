// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Lleida Cívica';

  @override
  String get navMap => 'Mapa';

  @override
  String get navFeed => 'Comunidad';

  @override
  String get navProfile => 'Perfil';

  @override
  String get languageTitle => 'Idioma';

  @override
  String get languageSystem => 'Idioma del dispositivo';

  @override
  String get languageCa => 'Català';

  @override
  String get languageEs => 'Castellano';

  @override
  String get languageEn => 'English';

  @override
  String get feedTitle => 'Comunidad';

  @override
  String get scopeExplore => 'Explora';

  @override
  String get scopeFollowing => 'Siguiendo';

  @override
  String get scopeNeighborhood => 'Mi barrio';

  @override
  String get yourMonth => 'Tu mes';

  @override
  String get retry => 'Reintentar';

  @override
  String get feedError => 'No se ha podido cargar el feed';

  @override
  String get emptyFollowing =>
      'Aún no sigues a nadie. Toca el nombre de un vecino para ver su perfil y seguirlo.';

  @override
  String get emptyFeed => 'Aún no hay nada por aquí.';

  @override
  String get logAction => 'Registrar';

  @override
  String get logActionTitle => '¿Qué has hecho hoy por Lleida?';

  @override
  String get logRecycle => 'He reciclado';

  @override
  String get logBus => 'He cogido el bus';

  @override
  String get logShareWeek => 'Compartir mi semana';

  @override
  String points(int count) {
    return '$count puntos';
  }

  @override
  String get levelName1 => 'Vecino nuevo';

  @override
  String get levelName2 => 'Colaborador';

  @override
  String get levelName3 => 'Guardián del barrio';

  @override
  String get levelName4 => 'Referente cívico';

  @override
  String get levelName5 => 'Leyenda de Lleida';

  @override
  String get levelMax => 'Has llegado al nivel máximo';

  @override
  String pointsToNext(int points, String level) {
    return 'Te faltan $points puntos para ser $level';
  }

  @override
  String levelLabel(int level) {
    return 'Nivel $level';
  }

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'días de racha',
      one: 'día de racha',
    );
    return '$_temp0';
  }

  @override
  String streakFreezeTooltip(int count) {
    return 'Tienes $count protector de racha esta semana';
  }

  @override
  String streakAtRisk(int days) {
    return '¡Tu racha de $days días se acaba hoy! Haz una acción para no perderla.';
  }

  @override
  String get challengeTitle => 'Reto del día';

  @override
  String challengeConfirm(int goal) {
    return 'Confirma $goal incidencias';
  }

  @override
  String challengeRecycle(int goal) {
    return 'Recicla $goal veces';
  }

  @override
  String challengeBus(int goal) {
    return 'Haz $goal viajes en bus';
  }

  @override
  String challengeReport(int goal) {
    return 'Reporta $goal incidencias';
  }

  @override
  String challengeDone(int points) {
    return '¡Reto completado! +$points puntos';
  }

  @override
  String challengeProgress(int progress, int goal, int points) {
    return '$progress/$goal · +$points puntos';
  }

  @override
  String get actionReport => 'Incidencia reportada';

  @override
  String get actionConfirm => 'Incidencia confirmada';

  @override
  String get actionResolved => 'Incidencia resuelta';

  @override
  String get actionRecycle => 'Reciclaje';

  @override
  String get actionBus => 'Viaje en bus';

  @override
  String get actionShareStats => 'Semana compartida';

  @override
  String rewardPoints(int points) {
    return '+$points puntos';
  }

  @override
  String rewardSurprise(int multiplier) {
    return '¡Bonus sorpresa x$multiplier!';
  }

  @override
  String rewardStreak(int points) {
    return 'Racha +$points';
  }

  @override
  String rewardChallenge(int points) {
    return 'Reto del día +$points';
  }

  @override
  String rewardLevelUp(String level) {
    return '¡Nuevo nivel: $level!';
  }

  @override
  String get incidentContenidorPle => 'Contenedor lleno';

  @override
  String get incidentContenidorTrencat => 'Contenedor roto';

  @override
  String get incidentResidusFora => 'Residuos fuera del contenedor';

  @override
  String get incidentParadaMalmesa => 'Marquesina o banco dañado';

  @override
  String get incidentParadaSenseInfo => 'Falta información de horarios';

  @override
  String get incidentCalcada => 'Agujero en la calzada o acera';

  @override
  String get incidentEnllumenat => 'Alumbrado estropeado';

  @override
  String get incidentAbocament => 'Vertido ilegal';

  @override
  String get incidentAltres => 'Otros';

  @override
  String get statusOpen => 'Abierta';

  @override
  String get statusResolved => 'Resuelta';

  @override
  String get viewOnMap => 'Ver en el mapa';

  @override
  String get profileNeighbour => 'Vecindario';

  @override
  String get profileYouth => 'Jóvenes';

  @override
  String get profileShopkeeper => 'Comercio';

  @override
  String get profileNightWoman => 'Mujer que pasa de noche';

  @override
  String get profileElderly => 'Gente mayor y movilidad reducida';

  @override
  String get perspectivesTitle => 'Cómo afecta a cada uno';

  @override
  String perspectivesHarms(int neg, int total) {
    return 'Perjudica a $neg de $total perfiles';
  }

  @override
  String perspectivesMixed(int neg, int pos) {
    return 'Perjudica a $neg perfiles y favorece a $pos';
  }

  @override
  String get like => 'Gracias';

  @override
  String get confirmAction => 'Yo también lo he visto';

  @override
  String get confirmed => 'Confirmada';

  @override
  String confirmations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vecinos lo han confirmado',
      one: '1 vecino lo ha confirmado',
      zero: 'Nadie lo ha confirmado aún',
    );
    return '$_temp0';
  }

  @override
  String commentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comentarios',
      one: '1 comentario',
      zero: 'Comenta',
    );
    return '$_temp0';
  }

  @override
  String get achievementLabel => 'Logro';

  @override
  String get sharedWeek => 'ha compartido su semana';

  @override
  String get sharedWrap => 'ha compartido su mes';

  @override
  String get timeNow => 'ahora';

  @override
  String timeMinutes(int n) {
    return 'hace $n min';
  }

  @override
  String timeHours(int n) {
    return 'hace $n h';
  }

  @override
  String get timeYesterday => 'ayer';

  @override
  String timeDays(int n) {
    return 'hace $n días';
  }

  @override
  String get statsThisWeek => 'Esta semana';

  @override
  String get statsBusTrips => 'viajes en bus';

  @override
  String get statsRecycledKg => 'kg reciclados';

  @override
  String get statsCo2 => 'kg CO₂ evitados';

  @override
  String get statsReports => 'incidencias';

  @override
  String get statsResolved => 'resueltas';

  @override
  String get shareWeekTitle => 'Comparte tu semana';

  @override
  String get shareWeekSubtitle => 'Que el barrio vea todo lo que has aportado.';

  @override
  String get shareCommentHint => 'Añade un comentario (opcional)';

  @override
  String get publishToFeed => 'Publicar en el feed';

  @override
  String get published => 'Publicado';

  @override
  String get publishedToast => 'Publicado en el feed de tu barrio';

  @override
  String get commentsTitle => 'Comentarios';

  @override
  String get commentHint => 'Escribe un comentario...';

  @override
  String get noComments => 'Aún no hay comentarios. ¡Sé el primero!';

  @override
  String get send => 'Enviar';

  @override
  String get barriLeagueTitle => 'Liga de barrios';

  @override
  String barriLeagueSubtitle(String barri) {
    return 'Cada acción tuya suma para $barri';
  }

  @override
  String neighboursCount(int count) {
    return '$count vecinos';
  }

  @override
  String topNeighboursTitle(String barri) {
    return 'Ranking de $barri';
  }

  @override
  String beatNext(int points, String name) {
    return 'Te faltan $points puntos para superar a $name';
  }

  @override
  String get youAreFirst => '¡Eres el número 1 del barrio!';

  @override
  String get you => 'Tú';

  @override
  String get follow => 'Seguir';

  @override
  String get followingButton => 'Siguiendo';

  @override
  String get followers => 'seguidores';

  @override
  String get followingCount => 'seguidos';

  @override
  String get reportsLabel => 'incidencias';

  @override
  String get myActivity => 'Mi semana';

  @override
  String get openWrap => 'Mira el resumen de tu mes';

  @override
  String get postsTitle => 'Publicaciones';

  @override
  String get noPosts => 'Aún no ha publicado nada.';

  @override
  String wrapMyMonth(String month) {
    return 'Mi $month en Lleida';
  }

  @override
  String wrapTopLine(int percent, String barri, String co2) {
    return 'Top $percent% de $barri · $co2 kg de CO₂ evitados';
  }

  @override
  String wrapIntroKicker(String month) {
    return 'Tu $month';
  }

  @override
  String get wrapIntroCaption =>
      'Mira todo lo que has hecho por tu barrio este mes.';

  @override
  String get wrapBusKicker => 'Has dejado el coche en casa';

  @override
  String wrapBusBig(int count) {
    return '$count viajes';
  }

  @override
  String wrapBusCaption(String stop) {
    return 'Tu parada favorita: $stop';
  }

  @override
  String get wrapRecycleKicker => 'Has reciclado';

  @override
  String wrapRecycleCaption(String co2) {
    return 'Entre bus y reciclaje, $co2 kg de CO₂ que no han llegado al aire.';
  }

  @override
  String get wrapReportsKicker => 'Has visto lo que otros no veían';

  @override
  String wrapReportsBig(int count) {
    return '$count incidencias';
  }

  @override
  String wrapReportsCaption(int resolved, String category) {
    return '$resolved ya están resueltas. La que más reportas: $category.';
  }

  @override
  String get wrapKudosKicker => 'Tus vecinos te han dado';

  @override
  String wrapKudosBig(int count) {
    return '$count gracias';
  }

  @override
  String wrapKudosCaption(int days) {
    return 'Y has mantenido una racha de $days días seguidos.';
  }

  @override
  String wrapRankKicker(String barri) {
    return 'En $barri estás dentro del';
  }

  @override
  String wrapRankBig(int percent) {
    return 'Top $percent%';
  }

  @override
  String get wrapRankCaption =>
      'de los vecinos más activos. Eres de los que hacen barrio.';

  @override
  String get wrapFinalKicker => 'Este mes has sido...';

  @override
  String get wrapShare => 'Compartir en el feed';

  @override
  String get wrapStatBus => 'Viajes en bus';

  @override
  String get wrapStatRecycled => 'Kg reciclados';

  @override
  String get wrapStatResolved => 'Incidencias resueltas';

  @override
  String wrapStatRank(String barri) {
    return 'Ranking en $barri';
  }

  @override
  String wrapFooter(String month) {
    return 'Lleida Cívica · $month';
  }

  @override
  String get logReportIncident => 'Reportar una incidencia';

  @override
  String get logReportIncidentSubtitle => 'En la calle, donde estás ahora';

  @override
  String get reportLocating => 'Buscando tu ubicación…';

  @override
  String get reportNoLocation =>
      'No se ha podido obtener la ubicación. Actívala para reportar.';

  @override
  String get reportSaved => 'Incidencia reportada. ¡Gracias!';

  @override
  String get reportFailed => 'No se ha podido guardar la incidencia';

  @override
  String get commentEdit => 'Editar';

  @override
  String get commentDelete => 'Borrar';

  @override
  String get commentEdited => 'editado';

  @override
  String get commentDeleted => 'Comentario borrado';

  @override
  String get commentDeleteConfirm => '¿Quieres borrar este comentario?';

  @override
  String get save => 'Guardar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get rankingCity => 'Lleida';

  @override
  String get rankingBarri => 'Mi barrio';

  @override
  String get rankingLeague => 'Barrios';

  @override
  String beatNextCity(int points, String name) {
    return 'Te faltan $points puntos para superar a $name en Lleida';
  }

  @override
  String get youAreFirstCity => '¡Eres el número 1 de Lleida!';

  @override
  String get competitiveMode => 'Modo competición';

  @override
  String get competitiveModeSubtitle =>
      'Rankings y avisos de quién te adelanta. Desactívalo si te genera estrés.';

  @override
  String rankCity(int position) {
    return '#$position en Lleida';
  }

  @override
  String rankBarri(int position, String barri) {
    return '#$position en $barri';
  }

  @override
  String get settingsTitle => 'Preferencias';

  @override
  String greeting(String name) {
    return 'Hola, $name';
  }

  @override
  String get ticketReceived => 'Recibida';

  @override
  String get ticketInProgress => 'En curso';

  @override
  String get ticketResolved => 'Resuelta';

  @override
  String get officialReply => 'Respuesta oficial';

  @override
  String get officialBadge => 'Oficial';

  @override
  String get pinned => 'Fijado';

  @override
  String get actionWalk => 'Caminar 2.000 pasos';

  @override
  String get stepsTitle => 'Pasos de hoy';

  @override
  String stepsGoal(String goal) {
    return 'Siguiente meta: $goal';
  }

  @override
  String stepsCount(String count) {
    return '$count pasos';
  }

  @override
  String get stepsSavedIntro =>
      'Si hubieras hecho este camino en coche, habrías gastado:';

  @override
  String stepsMonth(String count) {
    return 'Este mes: $count pasos';
  }

  @override
  String get stepsKm => 'caminados';

  @override
  String get stepsCo2 => 'CO₂ ahorrado';

  @override
  String get stepsEuros => 'de gasolina';

  @override
  String get stepsDemo =>
      'Datos de ejemplo. En el móvil se cuentan tus pasos reales.';

  @override
  String get stepsNoPermission =>
      'Activa el permiso de actividad física para contar tus pasos.';
}
