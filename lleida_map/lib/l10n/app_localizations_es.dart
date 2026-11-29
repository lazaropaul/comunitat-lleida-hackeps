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
      'Las incidencias actuales, según el barrio de quien las reporta.';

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

  @override
  String get mapVoteSeen => '¡Gracias! Has confirmado que la has visto';

  @override
  String get mapVoteNotSeen => 'Has indicado que no la has visto';

  @override
  String get mapVoteRemoved => 'Has retirado tu voto';

  @override
  String mapSaveFailed(String error) {
    return 'No se ha podido guardar: $error';
  }

  @override
  String mapDeleteFailed(String error) {
    return 'No se ha podido borrar: $error';
  }

  @override
  String get mapDeleteTitle => '¿Borrar la incidencia?';

  @override
  String mapDeleteHasVotes(int support, int against) {
    return 'Tiene votos de otras personas ($support a favor, $against en contra).';
  }

  @override
  String get mapDeleteCannotUndo => 'Esto no se puede deshacer.';

  @override
  String get mapDelete => 'Borrar';

  @override
  String get mapIncidentDeleted => 'Incidencia borrada';

  @override
  String get mapIncidentsLoadFailed =>
      'No se han podido cargar las incidencias';

  @override
  String get mapLocationServiceOff =>
      'La ubicación del dispositivo está desactivada';

  @override
  String get mapLocationDeniedForever => 'Permiso de ubicación denegado';

  @override
  String get mapLocationNeeded => 'Hace falta permiso de ubicación';

  @override
  String get mapSettings => 'Ajustes';

  @override
  String get mapLocating =>
      'Buscando tu ubicación… vuelve a intentarlo en unos segundos';

  @override
  String get mapAddContainer => 'Añadir contenedor';

  @override
  String get mapAddContainerHere => 'Añadir contenedor aquí';

  @override
  String get mapReportIncident => 'Reportar incidencia';

  @override
  String get mapReportIncidentHere => 'Reportar incidencia aquí';

  @override
  String get mapAtYourLocation => 'En tu ubicación';

  @override
  String get mapAtChosenPoint => 'En el punto elegido del mapa';

  @override
  String get mapAlreadyReportedSeen =>
      'Ya está reportada. ¿La has visto tú también?';

  @override
  String get mapAlreadyReported =>
      'Esta incidencia ya está reportada. ¡Gracias!';

  @override
  String get mapIncidentReported => 'Incidencia reportada. ¡Gracias!';

  @override
  String get mapContainerDuplicate =>
      'Ya hay un contenedor de este tipo a menos de 10 m';

  @override
  String get mapContainerAdded =>
      'Contenedor añadido. ¡Gracias! Queda pendiente de validación.';

  @override
  String get mapCenterLleida => 'Centrar en Lleida';

  @override
  String get mapLayers => 'Capas';

  @override
  String get mapLegend => 'Leyenda';

  @override
  String get mapLoadError => 'Error al cargar los datos';

  @override
  String get mapAddButton => 'Añadir contenedor o incidencia';

  @override
  String get mapMyLocation => 'Mi ubicación';

  @override
  String get mapHoursSaved =>
      '¡Gracias! Horario guardado. Queda pendiente de validación.';

  @override
  String mapHours(String hours) {
    return 'Horario: $hours';
  }

  @override
  String get mapHoursUnavailable => 'Horario no disponible';

  @override
  String get mapHoursByCitizen =>
      'Horario aportado por un ciudadano · pendiente de validación';

  @override
  String get mapAddHours => 'Añadir horario';

  @override
  String get mapFixHours => 'Corregir horario';

  @override
  String mapMobileHours(String hours, int year) {
    return 'Un día al mes, $hours (calendario $year)';
  }

  @override
  String mapMemberOf(String association) {
    return 'Socio de: $association';
  }

  @override
  String get mapAddedByCitizen =>
      'Añadido por un ciudadano · pendiente de validación';

  @override
  String mapAccepts(String fractions) {
    return 'Acepta: $fractions';
  }

  @override
  String get mapApproximateLocation => 'Ubicación aproximada';

  @override
  String mapPhone(String phone) {
    return 'Teléfono: $phone';
  }

  @override
  String mapSource(String source) {
    return 'Fuente: $source';
  }

  @override
  String mapLines(String lines) {
    return 'Líneas: $lines';
  }

  @override
  String mapOperator(String operator) {
    return 'Operador: $operator';
  }

  @override
  String mapOpenIncidents(int count) {
    return 'Incidencias abiertas ($count)';
  }

  @override
  String get mapOnlyMembers => 'Solo comercios asociados';

  @override
  String get mapNoMembersList =>
      'Todavía no hay ninguna lista de socios cargada';

  @override
  String mapMembersOf(String associations) {
    return 'Socios de: $associations';
  }

  @override
  String get mapIncidents => 'Incidencias';

  @override
  String mapOpenCount(int count) {
    return '$count abiertas';
  }

  @override
  String mapNextDates(int year, String dates) {
    return 'Próximas fechas $year: $dates';
  }

  @override
  String mobileNoMoreVisits(int year) {
    return 'No hay más visitas en el calendario $year';
  }

  @override
  String mobileHereNow(String end) {
    return 'Ahora está aquí, hasta las $end h';
  }

  @override
  String mobileToday(String hours) {
    return 'Hoy $hours';
  }

  @override
  String mobileTomorrow(String hours) {
    return 'Mañana $hours';
  }

  @override
  String mobileNextVisit(String date, String hours) {
    return 'Próxima visita: $date, $hours';
  }

  @override
  String mobileHoursRange(String start, String end) {
    return 'de $start a $end h';
  }

  @override
  String hoursOpenNow(String time) {
    return 'Abierto ahora · cierra a las $time';
  }

  @override
  String hoursClosedOpens(String when, String time) {
    return 'Cerrado · abre $when a las $time';
  }

  @override
  String get hoursClosed => 'Cerrado';

  @override
  String get hoursToday => 'hoy';

  @override
  String get hoursTomorrow => 'mañana';

  @override
  String get hoursOpen24 => 'Abierto 24 horas';

  @override
  String get hoursDaysShort => 'L,M,X,J,V,S,D';

  @override
  String get incidentMine => 'Tuya';

  @override
  String get incidentExample => 'Ejemplo';

  @override
  String get incidentStatusOpen => 'abierta';

  @override
  String get incidentStatusInProgress => 'en curso';

  @override
  String get incidentStatusResolved => 'resuelta';

  @override
  String incidentPeopleSeen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas la han visto',
      one: '1 persona la ha visto',
    );
    return '$_temp0';
  }

  @override
  String incidentPeopleNotSeen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas no la han visto',
      one: '1 persona no la ha visto',
    );
    return '$_temp0';
  }

  @override
  String get incidentSeen => 'Sí, lo he visto';

  @override
  String get incidentNotSeen => 'No, no lo he visto';

  @override
  String get hoursEditorOpensAt => 'Abre a las';

  @override
  String get hoursEditorClosesAt => 'Cierra a las';

  @override
  String get hoursEditorCloseAfterOpen =>
      'La hora de cierre tiene que ser después de la de apertura';

  @override
  String get hoursEditorPickOneDay => 'Marca al menos un día abierto';

  @override
  String get hoursEditorTitle => 'Horario';

  @override
  String get hoursEditorHint =>
      'Toca una franja para cambiarla. El horario queda pendiente de validación.';

  @override
  String get hoursEditorCopyMonday =>
      'Copia el lunes a todos los días laborables';

  @override
  String get hoursEditorSave => 'Guardar horario';

  @override
  String get hoursEditorAddSlot => 'Añadir franja';

  @override
  String get reportPhotoError => 'No se ha podido obtener la foto';

  @override
  String get reportAtCurrentLocation => 'En tu ubicación actual';

  @override
  String get reportDescription => 'Descripción';

  @override
  String get reportDescriptionOptional => 'Descripción (opcional)';

  @override
  String get reportRemovePhoto => 'Quitar la foto';

  @override
  String get reportTakePhoto => 'Hacer foto';

  @override
  String get reportGallery => 'Galería';

  @override
  String get containerSavedAtPoint =>
      'Se guardará en el punto que has elegido en el mapa.';

  @override
  String get containerSavedAtLocation => 'Se guardará en tu ubicación actual.';

  @override
  String get containerIslandHint =>
      'Si es una isla de contenedores, marca todas las fracciones.';

  @override
  String get containerNotes => 'Indicaciones (opcional)';

  @override
  String get containerNotesHint => 'Ej.: delante del número 12';

  @override
  String get containerAdd => 'Añadir';

  @override
  String get legendIntro =>
      'De lejos, los puntos cercanos se agrupan en una burbuja con el número. Toca uno para ver sus detalles. Puedes ocultar tipos de puntos desde el botón de capas.';

  @override
  String get legendPoints => 'Puntos del mapa';

  @override
  String get legendMarks => 'Marcas';

  @override
  String get legendCluster =>
      'Grupo de puntos cercanos: el número indica cuántos hay. Tócalo o haz zoom para separarlos';

  @override
  String get legendUserAdded =>
      'Borde dorado: contenedor añadido por un ciudadano, pendiente de validación';

  @override
  String get legendIncidentCount =>
      'Número rojo: incidencias abiertas en ese punto';

  @override
  String get legendStreetIncident =>
      'Cuadrado naranja: incidencia en la calle. El icono indica el tipo (bache, alumbrado, vertido…)';

  @override
  String get legendYou => 'Tu ubicación';

  @override
  String get legendBusStop => 'Parada de autobús';

  @override
  String get legendFood =>
      'Comercio local de alimentación: panaderías, fruterías, carnicerías…';

  @override
  String get legendClothes => 'Comercio local de ropa, calzado y complementos';

  @override
  String get legendElectro =>
      'Comercio local de electrodomésticos, electrónica y telefonía';

  @override
  String get legendBeauty => 'Peluquerías, estética, perfumería y droguería';

  @override
  String get legendOtherShops =>
      'Otras tiendas de proximidad (ferreterías, floristerías…)';

  @override
  String get legendEnvasos =>
      'Contenedor amarillo: envases de plástico, latas y briks';

  @override
  String get legendPaper => 'Contenedor azul: papel y cartón';

  @override
  String get legendVidre => 'Contenedor verde: vidrio';

  @override
  String get legendOrganica => 'Contenedor marrón: restos de comida (orgánica)';

  @override
  String get legendRebuig => 'Contenedor gris: resto';

  @override
  String get legendIlla => 'Isla de contenedores: varias fracciones juntas';

  @override
  String get legendDeixalleria => 'Punto limpio fijo, con horario de apertura';

  @override
  String get legendDeixalleriaMobil =>
      'Parada del punto limpio móvil (un día al mes)';

  @override
  String get legendAltres => 'Otros puntos de reciclaje (ropa, aceite, pilas…)';

  @override
  String get cameraNotFound => 'No se ha encontrado ninguna cámara';

  @override
  String get cameraPermission =>
      'Hace falta permiso para usar la cámara. Actívalo en la barra de direcciones del navegador.';

  @override
  String cameraOpenFailedCode(String code) {
    return 'No se ha podido abrir la cámara ($code)';
  }

  @override
  String get cameraOpenFailed => 'No se ha podido abrir la cámara';

  @override
  String get cameraCaptureFailed => 'No se ha podido hacer la foto';

  @override
  String get cameraTitle => 'Hacer foto';

  @override
  String get cameraShutter => 'Hacer la foto';

  @override
  String get layerBusStop => 'Paradas de bus';

  @override
  String get layerFood => 'Alimentación';

  @override
  String get layerClothes => 'Ropa y complementos';

  @override
  String get layerElectro => 'Electrodomésticos y electrónica';

  @override
  String get layerBeauty => 'Belleza';

  @override
  String get layerOtherShops => 'Otras tiendas';

  @override
  String get layerEnvasos => 'Envases';

  @override
  String get layerPaper => 'Papel';

  @override
  String get layerVidre => 'Vidrio';

  @override
  String get layerOrganica => 'Orgánica';

  @override
  String get layerRebuig => 'Resto';

  @override
  String get layerIlla => 'Isla de contenedores';

  @override
  String get layerDeixalleria => 'Punto limpio';

  @override
  String get layerDeixalleriaMobil => 'Punto limpio móvil';

  @override
  String get layerAltres => 'Otros';

  @override
  String get mapPoisLoadFailed => 'No se han podido cargar los puntos del mapa';

  @override
  String get apiErrorOffline => 'No hay conexión con el servidor';

  @override
  String get apiErrorSignIn => 'Tienes que iniciar sesión';

  @override
  String get apiErrorOnboarding => 'Primero elige un nombre de usuario';

  @override
  String get apiErrorForbidden => 'No tienes permiso para hacer esto';

  @override
  String get apiErrorRewardGone => 'Este premio ya no está disponible';

  @override
  String get apiErrorVoucherMissing => 'Este vale no existe';

  @override
  String get apiErrorUserMissing => 'Este usuario no existe';

  @override
  String get apiErrorCommentGone => 'Este comentario ya no existe';

  @override
  String get apiErrorShareGone => 'Esta publicación ya no existe';

  @override
  String get apiErrorPoiGone => 'Este contenedor ya no existe';

  @override
  String get apiErrorGone => 'Ya no existe';

  @override
  String get apiErrorUsernameTaken => 'Este nombre de usuario ya existe';

  @override
  String get apiErrorNotEnoughPoints => 'No tienes suficientes puntos';

  @override
  String get apiErrorVoucherUsed => 'Este vale ya se ha usado';

  @override
  String get apiErrorVoucherExpired => 'Este vale ha caducado';

  @override
  String get apiErrorPoiExists => 'Este contenedor ya está añadido';

  @override
  String get apiErrorConflict => 'Ha habido un conflicto. Vuelve a intentarlo';

  @override
  String get apiErrorPhotoTooLarge =>
      'La foto es demasiado grande (máximo 10 MB)';

  @override
  String get apiErrorPhotoFormat =>
      'Formato de foto no admitido (JPEG, PNG o WebP)';

  @override
  String get apiErrorOwnReport => 'No puedes votar tu propia incidencia';

  @override
  String get apiErrorTooManyPhotos => 'Demasiadas fotos (máximo 6)';

  @override
  String get apiErrorAutomatic =>
      'Estos puntos ya te los da la app automáticamente';

  @override
  String get apiErrorInvalidQr => 'Este QR no es válido';

  @override
  String get apiErrorQrRequired => 'Tienes que escanear el QR del comercio';

  @override
  String get apiErrorNeighborhood => 'Primero elige tu barrio en el perfil';

  @override
  String get apiErrorFollowYourself => 'No puedes seguirte a ti mismo';

  @override
  String get apiErrorUsernameRequired => 'Hace falta un nombre de usuario';

  @override
  String get apiErrorOutsideLleida =>
      'Tiene que estar dentro del término municipal de Lleida';

  @override
  String get apiErrorInvalid => 'Hay datos que no son válidos';

  @override
  String get apiErrorDailyLimit =>
      'Ya has llegado al límite de hoy para esta acción';

  @override
  String get apiErrorPlaceRecent =>
      'Ya has usado este QR hace poco. Vuelve a intentarlo más tarde';

  @override
  String get apiErrorTooManyTries =>
      'Demasiados intentos seguidos. Espera un poco';

  @override
  String get apiErrorAuthDown =>
      'El inicio de sesión no responde. Vuelve a intentarlo';

  @override
  String apiErrorServer(int status) {
    return 'Error del servidor ($status)';
  }

  @override
  String get apiErrorNoSpeech =>
      'No se ha oído nada. Vuelve a intentarlo más cerca del micrófono';

  @override
  String get apiErrorAudioTooLarge => 'La nota de voz es demasiado larga';

  @override
  String get apiErrorDictationUnavailable =>
      'El dictado por voz no está disponible ahora mismo';

  @override
  String get apiErrorTranscriptionFailed =>
      'No se ha podido transcribir. Vuelve a intentarlo';

  @override
  String get dictateTooltip => 'Dicta la descripción';

  @override
  String get dictateHint => 'Díctala con la voz';

  @override
  String get dictateStop => 'Detén y transcribe';

  @override
  String dictateRecording(String time) {
    return 'Grabando… $time · toca ■ cuando acabes';
  }

  @override
  String get dictateTranscribing => 'Transcribiendo…';

  @override
  String get dictateNoPermission => 'Hace falta permiso para usar el micrófono';

  @override
  String get dictateMicFailed => 'No se ha podido abrir el micrófono';

  @override
  String get dictateTooShort =>
      'La nota es demasiado corta. Mantén el micrófono abierto mientras hablas';

  @override
  String get dictateFailed =>
      'No se ha podido transcribir. Vuelve a intentarlo';
}
