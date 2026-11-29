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
  String get perspectivesTapToSee => 'Toca para verlo';

  @override
  String get perspectivesUnavailable =>
      'Ahora no se pueden cargar. Vuelve a intentarlo más tarde.';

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
      'Ranking individual y avisos de quién te adelanta. Si lo apagas, solo verás la liga de barrios.';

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
  String get stepsNoPermission =>
      'Activa el permiso de actividad física para contar tus pasos.';

  @override
  String get actionShop => 'Compra en el comercio del barrio';

  @override
  String get logShop => 'He comprado en el comercio del barrio';

  @override
  String get logQrSubtitle => 'Escanea el QR y gana el doble de puntos';

  @override
  String get qrTitleBus => 'Verifica el viaje';

  @override
  String get qrTitleShop => 'Verifica la compra';

  @override
  String get qrHintBus => 'Escanea el QR de la parada o del bus';

  @override
  String get qrHintShop => 'Escanea el QR del mostrador de la tienda';

  @override
  String qrDoublePoints(int double, int base) {
    return 'Con QR ganas $double puntos en lugar de $base.';
  }

  @override
  String get qrSimulate => 'Simula el escaneo (demo)';

  @override
  String qrSkip(int points) {
    return 'Registrar sin QR (+$points)';
  }

  @override
  String get qrNoCamera =>
      'No se puede abrir la cámara. Da permiso o usa la simulación.';

  @override
  String get qrWrongCode => 'Este QR no corresponde a esta acción.';

  @override
  String qrVerifiedAt(String place) {
    return 'Verificado en $place';
  }

  @override
  String rewardVerified(int points) {
    return 'Verificado con QR +$points';
  }

  @override
  String get rewardsTitle => 'Premios del barrio';

  @override
  String rewardsOpen(int points) {
    return 'Canjea puntos en los comercios ($points)';
  }

  @override
  String rewardsBalance(int points) {
    return '$points puntos';
  }

  @override
  String get rewardsSubtitle => 'para gastar en los comercios de Lleida';

  @override
  String get rewardsMine => 'Mis vales';

  @override
  String get rewardsAvailable => 'Premios disponibles';

  @override
  String rewardCost(int points) {
    return '$points pts';
  }

  @override
  String rewardMissing(int points) {
    return 'Te faltan $points puntos';
  }

  @override
  String get rewardRedeem => 'Canjear';

  @override
  String rewardConfirmTitle(int points) {
    return '¿Gastar $points puntos?';
  }

  @override
  String rewardConfirmBody(int points) {
    return 'Te quedarán $points puntos. Tu nivel no baja.';
  }

  @override
  String get voucherHint =>
      'Enseña este código en la tienda para que te lo escaneen.';

  @override
  String voucherExpires(String date) {
    return 'Válido hasta el $date';
  }

  @override
  String get adminMode => 'Modo Ayuntamiento (demo)';

  @override
  String get adminModeSubtitle =>
      'Responde las incidencias como lo haría el equipo municipal.';

  @override
  String get adminOpen => 'Abrir el panel del Ayuntamiento';

  @override
  String get adminTitle => 'Panel del Ayuntamiento';

  @override
  String get adminEmpty => 'No hay incidencias en esta fase.';

  @override
  String get adminRespond => 'Responder';

  @override
  String adminSupports(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apoyos',
      one: '1 apoyo',
    );
    return '$_temp0';
  }

  @override
  String get adminRespondTitle => 'Respuesta oficial';

  @override
  String get adminMessageHint =>
      'Escribe el mensaje para el vecino o la vecina';

  @override
  String get adminPublish => 'Publicar la respuesta';

  @override
  String get adminTemplateReceived =>
      'Hemos recibido el aviso. Lo revisaremos en menos de 48 horas.';

  @override
  String get adminTemplateProgress1 => 'Una brigada irá esta semana.';

  @override
  String get adminTemplateProgress2 =>
      'Lo hemos pasado al servicio de limpieza.';

  @override
  String get adminTemplateResolved1 =>
      'Ya está arreglado. ¡Gracias por avisar!';

  @override
  String get adminTemplateResolved2 => 'Resuelto. Si vuelve a pasar, avísanos.';

  @override
  String get logScanQr => 'Escanear un QR';

  @override
  String get logScanQrSubtitle => 'Parada de bus o comercio: puntos dobles';

  @override
  String get qrReaderTitle => 'Lector QR';

  @override
  String get qrReaderHint => 'Escanea el QR de una parada o de un comercio';

  @override
  String get qrReaderPoints =>
      'Reconocemos solos si es bus o comercio y te damos el doble de puntos.';

  @override
  String qrGeoNote(int max) {
    return 'Para que una foto del QR no sirva, comprobamos que estás a menos de $max m.';
  }

  @override
  String get qrLocating => 'Comprobando que estás en el sitio…';

  @override
  String qrTooFar(int distance, int max) {
    return 'Estás a $distance m del QR. Tienes que estar a menos de $max m para validarlo.';
  }

  @override
  String get qrNoLocation =>
      'No sabemos dónde estás. Activa la ubicación para validar el QR.';

  @override
  String qrAlreadyUsed(String place) {
    return 'Ya has validado $place hace poco. Vuelve más tarde.';
  }

  @override
  String qrIsVoucher(String code) {
    return 'Es un vale de premio ($code). Lo tiene que escanear el comercio.';
  }

  @override
  String get adminTabReports => 'Incidencias';

  @override
  String get adminTabBarris => 'Barrios';

  @override
  String get adminFlowsTitle => 'Quién reporta dónde';

  @override
  String get adminFlowsSubtitle =>
      'Cada línea va del barrio donde vive quien reporta al barrio donde lo hace. Cuanto más gruesa, más reportes. El círculo es el total de reportes del barrio.';

  @override
  String get adminFlowsTapHint =>
      'Toca un barrio para ver por dónde se mueven sus vecinos.';

  @override
  String adminFlowsFrom(String barri) {
    return 'Fuera del barrio, los vecinos de $barri reportan en:';
  }

  @override
  String adminLocalShare(int pct) {
    return 'El $pct% de sus reportes son en el mismo barrio';
  }

  @override
  String get adminMatrixTitle => 'Tabla cruzada';

  @override
  String get adminMatrixHint =>
      'Filas: dónde vive quien reporta. Columnas: dónde reporta. La diagonal es el propio barrio.';

  @override
  String get adminLowTitle => 'Dónde reforzar';

  @override
  String get adminLowSubtitle =>
      'Los barrios con menos reportes. Más premios o retos diarios pueden animar a la gente.';

  @override
  String adminReportsIn(int count) {
    return '$count reportes';
  }

  @override
  String get adminAddReward => 'Más premios';

  @override
  String get adminAddChallenge => 'Reto diario';

  @override
  String adminBoosted(String barri) {
    return 'Hecho: $barri tendrá más premios y retos';
  }

  @override
  String get adminDemoData =>
      'Datos de demo de los últimos 30 días, más las incidencias actuales.';

  @override
  String get officialProofPhoto => 'Prueba de la resolución';

  @override
  String get adminProofTitle => 'Foto de prueba (obligatoria)';

  @override
  String get adminProofHint =>
      'Para darla por resuelta, haz una foto de cómo ha quedado. Saldrá en el feed.';

  @override
  String get adminProofCamera => 'Haz una foto';

  @override
  String get adminProofGallery => 'Galería';

  @override
  String get adminProofRemove => 'Quitar la foto';

  @override
  String get adminPhotoError => 'No se ha podido obtener la foto';

  @override
  String challengeWalk(int goal) {
    return 'Camina $goal tramos de 2.000 pasos';
  }

  @override
  String challengeShop(int goal) {
    return 'Compra $goal veces en el comercio del barrio';
  }

  @override
  String get challengeShare => 'Comparte tu semana';

  @override
  String get perspectivesAiHint => 'Generado con IA';

  @override
  String get qrNoCameraNoDemo =>
      'No se puede abrir la cámara. Dale permiso para escanear el QR.';

  @override
  String get voucherUsed => 'Ya utilizado';

  @override
  String get voucherExpired => 'Caducado';

  @override
  String get signIn => 'Iniciar sesión';

  @override
  String get signOut => 'Cerrar sesión';

  @override
  String signedInAs(String username) {
    return 'Has iniciado sesión como @$username';
  }

  @override
  String get loginRequired => 'Inicia sesión para hacerlo';

  @override
  String get loginUnavailable =>
      'Esta versión de la app no tiene el inicio de sesión configurado';

  @override
  String get signInFailed =>
      'No se ha podido iniciar sesión. Vuelve a intentarlo.';

  @override
  String get guestName => 'vecino';

  @override
  String get signedOutTitle => 'Únete a la comunidad';

  @override
  String get signedOutBody =>
      'Inicia sesión para reportar incidencias, apoyarlas, comentar, seguir a tus vecinos y ganar puntos. Sin cuenta, puedes ver el mapa y el feed.';

  @override
  String get onboardingTitle => '¡Te damos la bienvenida!';

  @override
  String get onboardingSubtitle => 'Elige cómo te verán tus vecinos.';

  @override
  String get onboardingUsername => 'Nombre de usuario';

  @override
  String get onboardingUsernameHelp =>
      'De 3 a 30 caracteres: letras, números, _ y .';

  @override
  String get onboardingUsernameInvalid =>
      'Solo letras sin acentos, números, _ y . (de 3 a 30)';

  @override
  String get onboardingUsernameTaken =>
      'Este nombre de usuario ya es de otra persona';

  @override
  String get onboardingDisplayName => 'Nombre (opcional)';

  @override
  String get onboardingNeighborhood => 'Tu barrio';

  @override
  String get onboardingNeighborhoodHelp =>
      'Para ver qué pasa cerca de ti y sumar en el ranking del barrio';

  @override
  String get onboardingNeighborhoodNone => 'Prefiero no decirlo';

  @override
  String get onboardingStart => 'Empezar';

  @override
  String get onboardingFailed =>
      'No se ha podido guardar el perfil. Vuelve a intentarlo.';

  @override
  String get actionFailed => 'No se ha podido guardar. Vuelve a intentarlo.';
}
