// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Catalan Valencian (`ca`).
class AppLocalizationsCa extends AppLocalizations {
  AppLocalizationsCa([String locale = 'ca']) : super(locale);

  @override
  String get appTitle => 'Lleida Cívica';

  @override
  String get navMap => 'Mapa';

  @override
  String get navFeed => 'Comunitat';

  @override
  String get navProfile => 'Perfil';

  @override
  String get languageTitle => 'Idioma';

  @override
  String get languageSystem => 'Idioma del dispositiu';

  @override
  String get languageCa => 'Català';

  @override
  String get languageEs => 'Castellano';

  @override
  String get languageEn => 'English';

  @override
  String get feedTitle => 'Comunitat';

  @override
  String get scopeExplore => 'Explora';

  @override
  String get scopeFollowing => 'Seguint';

  @override
  String get scopeNeighborhood => 'El meu barri';

  @override
  String get yourMonth => 'El teu mes';

  @override
  String get retry => 'Torna-ho a provar';

  @override
  String get feedError => 'No s\'ha pogut carregar el feed';

  @override
  String get emptyFollowing =>
      'Encara no segueixes ningú. Toca el nom d\'un veí per veure el seu perfil i seguir-lo.';

  @override
  String get emptyFeed => 'Encara no hi ha res per aquí.';

  @override
  String get logAction => 'Registra';

  @override
  String get logActionTitle => 'Què has fet avui per Lleida?';

  @override
  String get logRecycle => 'He reciclat';

  @override
  String get logBus => 'He agafat el bus';

  @override
  String get logShareWeek => 'Comparteix la meva setmana';

  @override
  String points(int count) {
    return '$count punts';
  }

  @override
  String get levelName1 => 'Veí nou';

  @override
  String get levelName2 => 'Col·laborador';

  @override
  String get levelName3 => 'Guardià del barri';

  @override
  String get levelName4 => 'Referent cívic';

  @override
  String get levelName5 => 'Llegenda de Lleida';

  @override
  String get levelMax => 'Has arribat al nivell màxim';

  @override
  String pointsToNext(int points, String level) {
    return 'Et falten $points punts per ser $level';
  }

  @override
  String levelLabel(int level) {
    return 'Nivell $level';
  }

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'dies de ratxa',
      one: 'dia de ratxa',
    );
    return '$_temp0';
  }

  @override
  String streakFreezeTooltip(int count) {
    return 'Tens $count protector de ratxa aquesta setmana';
  }

  @override
  String streakAtRisk(int days) {
    return 'La teva ratxa de $days dies s\'acaba avui! Fes una acció per no perdre-la.';
  }

  @override
  String get challengeTitle => 'Repte del dia';

  @override
  String challengeConfirm(int goal) {
    return 'Confirma $goal incidències';
  }

  @override
  String challengeRecycle(int goal) {
    return 'Recicla $goal vegades';
  }

  @override
  String challengeBus(int goal) {
    return 'Fes $goal viatges en bus';
  }

  @override
  String challengeReport(int goal) {
    return 'Reporta $goal incidències';
  }

  @override
  String challengeDone(int points) {
    return 'Repte completat! +$points punts';
  }

  @override
  String challengeProgress(int progress, int goal, int points) {
    return '$progress/$goal · +$points punts';
  }

  @override
  String get actionReport => 'Incidència reportada';

  @override
  String get actionConfirm => 'Incidència confirmada';

  @override
  String get actionResolved => 'Incidència resolta';

  @override
  String get actionRecycle => 'Reciclatge';

  @override
  String get actionBus => 'Viatge en bus';

  @override
  String get actionShareStats => 'Setmana compartida';

  @override
  String rewardPoints(int points) {
    return '+$points punts';
  }

  @override
  String rewardSurprise(int multiplier) {
    return 'Bonus sorpresa x$multiplier!';
  }

  @override
  String rewardStreak(int points) {
    return 'Ratxa +$points';
  }

  @override
  String rewardChallenge(int points) {
    return 'Repte del dia +$points';
  }

  @override
  String rewardLevelUp(String level) {
    return 'Nou nivell: $level!';
  }

  @override
  String get incidentContenidorPle => 'Contenidor ple';

  @override
  String get incidentContenidorTrencat => 'Contenidor trencat';

  @override
  String get incidentResidusFora => 'Residus fora del contenidor';

  @override
  String get incidentParadaMalmesa => 'Marquesina o banc malmès';

  @override
  String get incidentParadaSenseInfo => 'Falta informació d\'horaris';

  @override
  String get incidentCalcada => 'Forat a la calçada o vorera';

  @override
  String get incidentEnllumenat => 'Enllumenat espatllat';

  @override
  String get incidentAbocament => 'Abocament il·legal';

  @override
  String get incidentAltres => 'Altres';

  @override
  String get statusOpen => 'Oberta';

  @override
  String get statusResolved => 'Resolta';

  @override
  String get viewOnMap => 'Veure al mapa';

  @override
  String get profileNeighbour => 'Veïnat';

  @override
  String get profileYouth => 'Jovent';

  @override
  String get profileShopkeeper => 'Comerç';

  @override
  String get profileNightWoman => 'Dona que hi passa de nit';

  @override
  String get profileElderly => 'Gent gran i mobilitat reduïda';

  @override
  String get perspectivesTitle => 'Com afecta a cadascú';

  @override
  String get perspectivesTapToSee => 'Toca per veure-ho';

  @override
  String get perspectivesUnavailable =>
      'Ara no es poden carregar. Torna-ho a provar més tard.';

  @override
  String perspectivesHarms(int neg, int total) {
    return 'Perjudica $neg de $total perfils';
  }

  @override
  String perspectivesMixed(int neg, int pos) {
    return 'Perjudica $neg perfils i n\'afavoreix $pos';
  }

  @override
  String get like => 'Gràcies';

  @override
  String get confirmAction => 'Jo també ho he vist';

  @override
  String get confirmed => 'Confirmada';

  @override
  String confirmations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count veïns ho han confirmat',
      one: '1 veí ho ha confirmat',
      zero: 'Ningú ho ha confirmat encara',
    );
    return '$_temp0';
  }

  @override
  String commentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comentaris',
      one: '1 comentari',
      zero: 'Comenta',
    );
    return '$_temp0';
  }

  @override
  String get achievementLabel => 'Fita';

  @override
  String get sharedWeek => 'ha compartit la seva setmana';

  @override
  String get sharedWrap => 'ha compartit el seu mes';

  @override
  String get timeNow => 'ara';

  @override
  String timeMinutes(int n) {
    return 'fa $n min';
  }

  @override
  String timeHours(int n) {
    return 'fa $n h';
  }

  @override
  String get timeYesterday => 'ahir';

  @override
  String timeDays(int n) {
    return 'fa $n dies';
  }

  @override
  String get statsThisWeek => 'Aquesta setmana';

  @override
  String get statsBusTrips => 'viatges en bus';

  @override
  String get statsRecycledKg => 'kg reciclats';

  @override
  String get statsCo2 => 'kg CO₂ evitats';

  @override
  String get statsReports => 'incidències';

  @override
  String get statsResolved => 'resoltes';

  @override
  String get shareWeekTitle => 'Comparteix la teva setmana';

  @override
  String get shareWeekSubtitle => 'Que el barri vegi tot el que has aportat.';

  @override
  String get shareCommentHint => 'Afegeix un comentari (opcional)';

  @override
  String get publishToFeed => 'Publica al feed';

  @override
  String get published => 'Publicat';

  @override
  String get publishedToast => 'Publicat al feed del teu barri';

  @override
  String get commentsTitle => 'Comentaris';

  @override
  String get commentHint => 'Escriu un comentari...';

  @override
  String get noComments => 'Encara no hi ha comentaris. Sigues el primer!';

  @override
  String get send => 'Envia';

  @override
  String get barriLeagueTitle => 'Lliga de barris';

  @override
  String barriLeagueSubtitle(String barri) {
    return 'Cada acció teva suma per a $barri';
  }

  @override
  String neighboursCount(int count) {
    return '$count veïns';
  }

  @override
  String topNeighboursTitle(String barri) {
    return 'Rànquing de $barri';
  }

  @override
  String beatNext(int points, String name) {
    return 'Et falten $points punts per superar $name';
  }

  @override
  String get youAreFirst => 'Ets el número 1 del barri!';

  @override
  String get you => 'Tu';

  @override
  String get follow => 'Segueix';

  @override
  String get followingButton => 'Seguint';

  @override
  String get followers => 'seguidors';

  @override
  String get followingCount => 'seguits';

  @override
  String get reportsLabel => 'incidències';

  @override
  String get myActivity => 'La meva setmana';

  @override
  String get openWrap => 'Mira el resum del teu mes';

  @override
  String get postsTitle => 'Publicacions';

  @override
  String get noPosts => 'Encara no ha publicat res.';

  @override
  String wrapMyMonth(String month) {
    return 'El meu $month a Lleida';
  }

  @override
  String wrapTopLine(int percent, String barri, String co2) {
    return 'Top $percent% de $barri · $co2 kg de CO₂ evitats';
  }

  @override
  String wrapIntroKicker(String month) {
    return 'El teu $month';
  }

  @override
  String get wrapIntroCaption =>
      'Mira tot el que has fet pel teu barri aquest mes.';

  @override
  String get wrapBusKicker => 'Has deixat el cotxe a casa';

  @override
  String wrapBusBig(int count) {
    return '$count viatges';
  }

  @override
  String wrapBusCaption(String stop) {
    return 'La teva parada preferida: $stop';
  }

  @override
  String get wrapRecycleKicker => 'Has reciclat';

  @override
  String wrapRecycleCaption(String co2) {
    return 'Entre bus i reciclatge, $co2 kg de CO₂ que no han arribat a l\'aire.';
  }

  @override
  String get wrapReportsKicker => 'Has vist el que altres no veien';

  @override
  String wrapReportsBig(int count) {
    return '$count incidències';
  }

  @override
  String wrapReportsCaption(int resolved, String category) {
    return '$resolved ja estan resoltes. La que més reportes: $category.';
  }

  @override
  String get wrapKudosKicker => 'Els teus veïns t\'han donat';

  @override
  String wrapKudosBig(int count) {
    return '$count gràcies';
  }

  @override
  String wrapKudosCaption(int days) {
    return 'I has mantingut una ratxa de $days dies seguits.';
  }

  @override
  String wrapRankKicker(String barri) {
    return 'A $barri ets dins del';
  }

  @override
  String wrapRankBig(int percent) {
    return 'Top $percent%';
  }

  @override
  String get wrapRankCaption =>
      'dels veïns més actius. Ets dels que fan barri.';

  @override
  String get wrapFinalKicker => 'Aquest mes has estat...';

  @override
  String get wrapShare => 'Comparteix al feed';

  @override
  String get wrapStatBus => 'Viatges en bus';

  @override
  String get wrapStatRecycled => 'Kg reciclats';

  @override
  String get wrapStatResolved => 'Incidències resoltes';

  @override
  String wrapStatRank(String barri) {
    return 'Rànquing a $barri';
  }

  @override
  String wrapFooter(String month) {
    return 'Lleida Cívica · $month';
  }

  @override
  String get logReportIncident => 'Reportar una incidència';

  @override
  String get logReportIncidentSubtitle => 'Al carrer, on ets ara';

  @override
  String get reportLocating => 'Buscant la teva ubicació…';

  @override
  String get reportNoLocation =>
      'No s\'ha pogut obtenir la ubicació. Activa-la per reportar.';

  @override
  String get reportSaved => 'Incidència reportada. Gràcies!';

  @override
  String get reportFailed => 'No s\'ha pogut desar la incidència';

  @override
  String get commentEdit => 'Editar';

  @override
  String get commentDelete => 'Esborrar';

  @override
  String get commentEdited => 'editat';

  @override
  String get commentDeleted => 'Comentari esborrat';

  @override
  String get commentDeleteConfirm => 'Vols esborrar aquest comentari?';

  @override
  String get save => 'Desar';

  @override
  String get cancel => 'Cancel·lar';

  @override
  String get rankingCity => 'Lleida';

  @override
  String get rankingBarri => 'El meu barri';

  @override
  String get rankingLeague => 'Barris';

  @override
  String beatNextCity(int points, String name) {
    return 'Et falten $points punts per superar $name a Lleida';
  }

  @override
  String get youAreFirstCity => 'Ets el número 1 de Lleida!';

  @override
  String get competitiveMode => 'Mode competició';

  @override
  String get competitiveModeSubtitle =>
      'Rànquing individual i avisos de qui t\'avança. Si l\'apagues, només veuràs la lliga de barris.';

  @override
  String rankCity(int position) {
    return '#$position a Lleida';
  }

  @override
  String rankBarri(int position, String barri) {
    return '#$position a $barri';
  }

  @override
  String get settingsTitle => 'Preferències';

  @override
  String greeting(String name) {
    return 'Hola, $name';
  }

  @override
  String get ticketReceived => 'Rebuda';

  @override
  String get ticketInProgress => 'En curs';

  @override
  String get ticketResolved => 'Resolta';

  @override
  String get officialReply => 'Resposta oficial';

  @override
  String get officialBadge => 'Oficial';

  @override
  String get pinned => 'Fixat';

  @override
  String get actionWalk => 'Caminar 2.000 passos';

  @override
  String get stepsTitle => 'Passos d\'avui';

  @override
  String stepsGoal(String goal) {
    return 'Següent fita: $goal';
  }

  @override
  String stepsCount(String count) {
    return '$count passos';
  }

  @override
  String get stepsSavedIntro =>
      'Si haguessis fet aquest camí en cotxe, hauries gastat:';

  @override
  String stepsMonth(String count) {
    return 'Aquest mes: $count passos';
  }

  @override
  String get stepsKm => 'caminats';

  @override
  String get stepsCo2 => 'CO₂ estalviat';

  @override
  String get stepsEuros => 'de gasolina';

  @override
  String get stepsNoPermission =>
      'Activa el permís d\'activitat física per comptar els teus passos.';

  @override
  String get actionShop => 'Compra al comerç del barri';

  @override
  String get logShop => 'He comprat al comerç del barri';

  @override
  String get logQrSubtitle => 'Escaneja el QR i guanya el doble de punts';

  @override
  String get qrTitleBus => 'Verifica el viatge';

  @override
  String get qrTitleShop => 'Verifica la compra';

  @override
  String get qrHintBus => 'Escaneja el QR de la parada o del bus';

  @override
  String get qrHintShop => 'Escaneja el QR del taulell de la botiga';

  @override
  String qrDoublePoints(int double, int base) {
    return 'Amb QR guanyes $double punts en lloc de $base.';
  }

  @override
  String get qrSimulate => 'Simula l\'escaneig (demo)';

  @override
  String qrSkip(int points) {
    return 'Registra sense QR (+$points)';
  }

  @override
  String get qrNoCamera =>
      'No es pot obrir la càmera. Dona permís o fes servir la simulació.';

  @override
  String get qrWrongCode => 'Aquest QR no correspon a aquesta acció.';

  @override
  String qrVerifiedAt(String place) {
    return 'Verificat a $place';
  }

  @override
  String rewardVerified(int points) {
    return 'Verificat amb QR +$points';
  }

  @override
  String get rewardsTitle => 'Premis del barri';

  @override
  String rewardsOpen(int points) {
    return 'Bescanvia punts als comerços ($points)';
  }

  @override
  String rewardsBalance(int points) {
    return '$points punts';
  }

  @override
  String get rewardsSubtitle => 'per gastar als comerços de Lleida';

  @override
  String get rewardsMine => 'Els meus vals';

  @override
  String get rewardsAvailable => 'Premis disponibles';

  @override
  String rewardCost(int points) {
    return '$points pts';
  }

  @override
  String rewardMissing(int points) {
    return 'Et falten $points punts';
  }

  @override
  String get rewardRedeem => 'Bescanvia';

  @override
  String rewardConfirmTitle(int points) {
    return 'Gastar $points punts?';
  }

  @override
  String rewardConfirmBody(int points) {
    return 'Et quedaran $points punts. El teu nivell no baixa.';
  }

  @override
  String get voucherHint =>
      'Ensenya aquest codi a la botiga perquè te l\'escanegin.';

  @override
  String voucherExpires(String date) {
    return 'Vàlid fins al $date';
  }

  @override
  String get adminMode => 'Mode Ajuntament (demo)';

  @override
  String get adminModeSubtitle =>
      'Respon les incidències com ho faria l\'equip municipal.';

  @override
  String get adminOpen => 'Obre el panell de l\'Ajuntament';

  @override
  String get adminTitle => 'Panell de l\'Ajuntament';

  @override
  String get adminEmpty => 'No hi ha incidències en aquesta fase.';

  @override
  String get adminRespond => 'Respon';

  @override
  String adminSupports(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suports',
      one: '1 suport',
    );
    return '$_temp0';
  }

  @override
  String get adminRespondTitle => 'Resposta oficial';

  @override
  String get adminMessageHint => 'Escriu el missatge per al veí o la veïna';

  @override
  String get adminPublish => 'Publica la resposta';

  @override
  String get adminTemplateReceived =>
      'Hem rebut l\'avís. El revisarem en menys de 48 hores.';

  @override
  String get adminTemplateProgress1 => 'Una brigada hi anirà aquesta setmana.';

  @override
  String get adminTemplateProgress2 => 'Ho hem passat al servei de neteja.';

  @override
  String get adminTemplateResolved1 => 'Ja està arreglat. Gràcies per avisar!';

  @override
  String get adminTemplateResolved2 => 'Resolt. Si torna a passar, avisa\'ns.';

  @override
  String get logScanQr => 'Escaneja un QR';

  @override
  String get logScanQrSubtitle => 'Parada de bus o comerç: punts dobles';

  @override
  String get qrReaderTitle => 'Lector QR';

  @override
  String get qrReaderHint => 'Escaneja el QR d\'una parada o d\'un comerç';

  @override
  String get qrReaderPoints =>
      'Reconeixem sols si és bus o comerç i et donem el doble de punts.';

  @override
  String qrGeoNote(int max) {
    return 'Perquè una foto del QR no serveixi, comprovem que ets a menys de $max m.';
  }

  @override
  String get qrLocating => 'Comprovant que ets al lloc…';

  @override
  String qrTooFar(int distance, int max) {
    return 'Ets a $distance m del QR. Cal ser a menys de $max m per validar-lo.';
  }

  @override
  String get qrNoLocation =>
      'No sabem on ets. Activa la ubicació per validar el QR.';

  @override
  String qrAlreadyUsed(String place) {
    return 'Ja has validat $place fa poc. Torna-hi més tard.';
  }

  @override
  String qrIsVoucher(String code) {
    return 'És un val de premi ($code). L\'ha d\'escanejar el comerç.';
  }

  @override
  String get adminTabReports => 'Incidències';

  @override
  String get adminTabBarris => 'Barris';

  @override
  String get adminFlowsTitle => 'Qui reporta on';

  @override
  String get adminFlowsSubtitle =>
      'Cada línia va del barri on viu qui reporta al barri on ho fa. Com més gruixuda, més reports. El cercle és el total de reports del barri.';

  @override
  String get adminFlowsTapHint =>
      'Toca un barri per veure per on es mouen els seus veïns.';

  @override
  String adminFlowsFrom(String barri) {
    return 'Fora del barri, els veïns de $barri reporten a:';
  }

  @override
  String adminLocalShare(int pct) {
    return 'El $pct% dels seus reports són al mateix barri';
  }

  @override
  String get adminMatrixTitle => 'Taula creuada';

  @override
  String get adminMatrixHint =>
      'Files: on viu qui reporta. Columnes: on reporta. La diagonal és el propi barri.';

  @override
  String get adminLowTitle => 'On cal reforçar';

  @override
  String get adminLowSubtitle =>
      'Els barris amb menys reports. Més premis o reptes diaris hi poden animar la gent.';

  @override
  String adminReportsIn(int count) {
    return '$count reports';
  }

  @override
  String get adminAddReward => 'Més premis';

  @override
  String get adminAddChallenge => 'Repte diari';

  @override
  String adminBoosted(String barri) {
    return 'Fet: $barri tindrà més premis i reptes';
  }

  @override
  String get adminDemoData =>
      'Les incidències d\'ara, segons el barri de qui les reporta.';

  @override
  String get officialProofPhoto => 'Prova de la resolució';

  @override
  String get adminProofTitle => 'Foto de prova (obligatòria)';

  @override
  String get adminProofHint =>
      'Per donar-la per resolta, fes una foto de com ha quedat. Sortirà al feed.';

  @override
  String get adminProofCamera => 'Fes una foto';

  @override
  String get adminProofGallery => 'Galeria';

  @override
  String get adminProofRemove => 'Treu la foto';

  @override
  String get adminPhotoError => 'No s\'ha pogut obtenir la foto';

  @override
  String challengeWalk(int goal) {
    return 'Camina $goal trams de 2.000 passos';
  }

  @override
  String challengeShop(int goal) {
    return 'Compra $goal vegades al comerç del barri';
  }

  @override
  String get challengeShare => 'Comparteix la teva setmana';

  @override
  String get perspectivesAiHint => 'Generat amb IA';

  @override
  String get qrNoCameraNoDemo =>
      'No es pot obrir la càmera. Dona-li permís per escanejar el QR.';

  @override
  String get voucherUsed => 'Ja utilitzat';

  @override
  String get voucherExpired => 'Caducat';

  @override
  String get signIn => 'Inicia sessió';

  @override
  String get signOut => 'Tanca la sessió';

  @override
  String signedInAs(String username) {
    return 'Has iniciat sessió com a @$username';
  }

  @override
  String get loginRequired => 'Inicia sessió per fer-ho';

  @override
  String get loginUnavailable =>
      'Aquesta versió de l\'app no té l\'inici de sessió configurat';

  @override
  String get signInFailed =>
      'No s\'ha pogut iniciar la sessió. Torna-ho a provar.';

  @override
  String get guestName => 'veí';

  @override
  String get signedOutTitle => 'Uneix-te a la comunitat';

  @override
  String get signedOutBody =>
      'Inicia sessió per reportar incidències, donar-hi suport, comentar, seguir els teus veïns i guanyar punts. Sense compte, pots mirar el mapa i el feed.';

  @override
  String get onboardingTitle => 'Et donem la benvinguda!';

  @override
  String get onboardingSubtitle => 'Tria com et veuran els teus veïns.';

  @override
  String get onboardingUsername => 'Nom d\'usuari';

  @override
  String get onboardingUsernameHelp =>
      'De 3 a 30 caràcters: lletres, números, _ i .';

  @override
  String get onboardingUsernameInvalid =>
      'Només lletres sense accents, números, _ i . (de 3 a 30)';

  @override
  String get onboardingUsernameTaken =>
      'Aquest nom d\'usuari ja és d\'algú altre';

  @override
  String get onboardingDisplayName => 'Nom (opcional)';

  @override
  String get onboardingNeighborhood => 'El teu barri';

  @override
  String get onboardingNeighborhoodHelp =>
      'Per veure què passa a prop teu i sumar al rànquing del barri';

  @override
  String get onboardingNeighborhoodNone => 'Prefereixo no dir-ho';

  @override
  String get onboardingStart => 'Comença';

  @override
  String get onboardingFailed =>
      'No s\'ha pogut desar el perfil. Torna-ho a provar.';

  @override
  String get actionFailed => 'No s\'ha pogut desar. Torna-ho a provar.';

  @override
  String get mapVoteSeen => 'Gràcies! Has confirmat que l\'has vist';

  @override
  String get mapVoteNotSeen => 'Has indicat que no l\'has vist';

  @override
  String get mapVoteRemoved => 'Has retirat el teu vot';

  @override
  String mapSaveFailed(String error) {
    return 'No s\'ha pogut desar: $error';
  }

  @override
  String mapDeleteFailed(String error) {
    return 'No s\'ha pogut esborrar: $error';
  }

  @override
  String get mapDeleteTitle => 'Esborrar la incidència?';

  @override
  String mapDeleteHasVotes(int support, int against) {
    return 'Té vots d\'altres persones ($support a favor, $against en contra).';
  }

  @override
  String get mapDeleteCannotUndo => 'Això no es pot desfer.';

  @override
  String get mapDelete => 'Esborrar';

  @override
  String get mapIncidentDeleted => 'Incidència esborrada';

  @override
  String get mapIncidentsLoadFailed =>
      'No s\'han pogut carregar les incidències';

  @override
  String get mapLocationServiceOff =>
      'La ubicació del dispositiu està desactivada';

  @override
  String get mapLocationDeniedForever => 'Permís d\'ubicació denegat';

  @override
  String get mapLocationNeeded => 'Cal permís d\'ubicació';

  @override
  String get mapSettings => 'Configuració';

  @override
  String get mapLocating =>
      'Buscant la teva ubicació… torna-ho a provar en uns segons';

  @override
  String get mapAddContainer => 'Afegir contenidor';

  @override
  String get mapAddContainerHere => 'Afegir contenidor aquí';

  @override
  String get mapReportIncident => 'Reportar incidència';

  @override
  String get mapReportIncidentHere => 'Reportar incidència aquí';

  @override
  String get mapAtYourLocation => 'A la teva ubicació';

  @override
  String get mapAtChosenPoint => 'Al punt triat al mapa';

  @override
  String get mapAlreadyReportedSeen =>
      'Ja està reportada. L\'has vist tu també?';

  @override
  String get mapAlreadyReported =>
      'Aquesta incidència ja està reportada. Gràcies!';

  @override
  String get mapIncidentReported => 'Incidència reportada. Gràcies!';

  @override
  String get mapContainerDuplicate =>
      'Ja hi ha un contenidor d\'aquest tipus a menys de 10 m';

  @override
  String get mapContainerAdded =>
      'Contenidor afegit. Gràcies! Queda pendent de validació.';

  @override
  String get mapCenterLleida => 'Centrar a Lleida';

  @override
  String get mapLayers => 'Capes';

  @override
  String get mapLegend => 'Llegenda';

  @override
  String get mapLoadError => 'Error carregant dades';

  @override
  String get mapAddButton => 'Afegir contenidor o incidència';

  @override
  String get mapMyLocation => 'La meva ubicació';

  @override
  String get mapHoursSaved =>
      'Gràcies! Horari desat. Queda pendent de validació.';

  @override
  String mapHours(String hours) {
    return 'Horari: $hours';
  }

  @override
  String get mapHoursUnavailable => 'Horari no disponible';

  @override
  String get mapHoursByCitizen =>
      'Horari aportat per un ciutadà · pendent de validació';

  @override
  String get mapAddHours => 'Afegir horari';

  @override
  String get mapFixHours => 'Corregir horari';

  @override
  String mapMobileHours(String hours, int year) {
    return 'Un dia al mes, $hours (calendari $year)';
  }

  @override
  String mapMemberOf(String association) {
    return 'Soci de: $association';
  }

  @override
  String get mapAddedByCitizen =>
      'Afegit per un ciutadà · pendent de validació';

  @override
  String mapAccepts(String fractions) {
    return 'Accepta: $fractions';
  }

  @override
  String get mapApproximateLocation => 'Ubicació aproximada';

  @override
  String mapPhone(String phone) {
    return 'Telèfon: $phone';
  }

  @override
  String mapSource(String source) {
    return 'Font: $source';
  }

  @override
  String mapLines(String lines) {
    return 'Línies: $lines';
  }

  @override
  String mapOperator(String operator) {
    return 'Operador: $operator';
  }

  @override
  String mapOpenIncidents(int count) {
    return 'Incidències obertes ($count)';
  }

  @override
  String get mapOnlyMembers => 'Només comerços associats';

  @override
  String get mapNoMembersList =>
      'Encara no hi ha cap llista de socis carregada';

  @override
  String mapMembersOf(String associations) {
    return 'Socis de: $associations';
  }

  @override
  String get mapIncidents => 'Incidències';

  @override
  String mapOpenCount(int count) {
    return '$count obertes';
  }

  @override
  String mapNextDates(int year, String dates) {
    return 'Properes dates $year: $dates';
  }

  @override
  String mobileNoMoreVisits(int year) {
    return 'No hi ha més visites al calendari $year';
  }

  @override
  String mobileHereNow(String end) {
    return 'Ara és aquí, fins a les $end h';
  }

  @override
  String mobileToday(String hours) {
    return 'Avui $hours';
  }

  @override
  String mobileTomorrow(String hours) {
    return 'Demà $hours';
  }

  @override
  String mobileNextVisit(String date, String hours) {
    return 'Propera visita: $date, $hours';
  }

  @override
  String mobileHoursRange(String start, String end) {
    return 'de $start a $end h';
  }

  @override
  String hoursOpenNow(String time) {
    return 'Obert ara · tanca a les $time';
  }

  @override
  String hoursClosedOpens(String when, String time) {
    return 'Tancat · obre $when a les $time';
  }

  @override
  String get hoursClosed => 'Tancat';

  @override
  String get hoursToday => 'avui';

  @override
  String get hoursTomorrow => 'demà';

  @override
  String get hoursOpen24 => 'Obert 24 hores';

  @override
  String get hoursDaysShort => 'Dl,Dt,Dc,Dj,Dv,Ds,Dg';

  @override
  String get incidentMine => 'Teva';

  @override
  String get incidentExample => 'Exemple';

  @override
  String get incidentStatusOpen => 'oberta';

  @override
  String get incidentStatusInProgress => 'en curs';

  @override
  String get incidentStatusResolved => 'resolta';

  @override
  String incidentPeopleSeen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persones l\'han vist',
      one: '1 persona l\'ha vist',
    );
    return '$_temp0';
  }

  @override
  String incidentPeopleNotSeen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persones no l\'han vist',
      one: '1 persona no l\'ha vist',
    );
    return '$_temp0';
  }

  @override
  String get incidentSeen => 'Sí, ho he vist';

  @override
  String get incidentNotSeen => 'No, no ho he vist';

  @override
  String get hoursEditorOpensAt => 'Obre a les';

  @override
  String get hoursEditorClosesAt => 'Tanca a les';

  @override
  String get hoursEditorCloseAfterOpen =>
      'L\'hora de tancar ha de ser després de la d\'obrir';

  @override
  String get hoursEditorPickOneDay => 'Marca almenys un dia obert';

  @override
  String get hoursEditorTitle => 'Horari';

  @override
  String get hoursEditorHint =>
      'Toca una franja per canviar-la. L\'horari queda pendent de validació.';

  @override
  String get hoursEditorCopyMonday =>
      'Copia el dilluns a tots els dies feiners';

  @override
  String get hoursEditorSave => 'Desar horari';

  @override
  String get hoursEditorAddSlot => 'Afegir franja';

  @override
  String get reportPhotoError => 'No s\'ha pogut obtenir la foto';

  @override
  String get reportAtCurrentLocation => 'A la teva ubicació actual';

  @override
  String get reportDescription => 'Descripció';

  @override
  String get reportDescriptionOptional => 'Descripció (opcional)';

  @override
  String get reportRemovePhoto => 'Treure la foto';

  @override
  String get reportTakePhoto => 'Fer foto';

  @override
  String get reportGallery => 'Galeria';

  @override
  String get containerSavedAtPoint =>
      'Es desarà al punt que has triat al mapa.';

  @override
  String get containerSavedAtLocation => 'Es desarà a la teva ubicació actual.';

  @override
  String get containerIslandHint =>
      'Si és una illa de contenidors, marca totes les fraccions.';

  @override
  String get containerNotes => 'Indicacions (opcional)';

  @override
  String get containerNotesHint => 'Ex.: davant del número 12';

  @override
  String get containerAdd => 'Afegir';

  @override
  String get legendIntro =>
      'De lluny, els punts propers s\'agrupen en una bombolla amb el número. Toca\'n un per veure\'n els detalls. Pots amagar tipus de punts des del botó de capes.';

  @override
  String get legendPoints => 'Punts del mapa';

  @override
  String get legendMarks => 'Marques';

  @override
  String get legendCluster =>
      'Grup de punts propers: el número diu quants n\'hi ha. Toca\'l o fes zoom per separar-los';

  @override
  String get legendUserAdded =>
      'Vora daurada: contenidor afegit per un ciutadà, pendent de validació';

  @override
  String get legendIncidentCount =>
      'Número vermell: incidències obertes en aquell punt';

  @override
  String get legendStreetIncident =>
      'Quadrat taronja: incidència al carrer. La icona indica el tipus (forat, enllumenat, abocament…)';

  @override
  String get legendYou => 'La teva ubicació';

  @override
  String get legendBusStop => 'Parada d\'autobús';

  @override
  String get legendFood =>
      'Comerç local d\'alimentació: forns, fruiteries, carnisseries…';

  @override
  String get legendClothes => 'Comerç local de roba, calçat i complements';

  @override
  String get legendElectro =>
      'Comerç local d\'electrodomèstics, electrònica i telefonia';

  @override
  String get legendBeauty => 'Perruqueries, estètica, perfumeria i drogueria';

  @override
  String get legendOtherShops =>
      'Altres botigues de proximitat (ferreteries, floristeries…)';

  @override
  String get legendEnvasos =>
      'Contenidor groc: envasos de plàstic, llaunes i brics';

  @override
  String get legendPaper => 'Contenidor blau: paper i cartró';

  @override
  String get legendVidre => 'Contenidor verd: vidre';

  @override
  String get legendOrganica => 'Contenidor marró: restes de menjar (orgànica)';

  @override
  String get legendRebuig => 'Contenidor gris: rebuig';

  @override
  String get legendIlla => 'Illa de contenidors: diverses fraccions juntes';

  @override
  String get legendDeixalleria => 'Deixalleria fixa, amb horari d\'obertura';

  @override
  String get legendDeixalleriaMobil =>
      'Parada de la deixalleria mòbil (un dia al mes)';

  @override
  String get legendAltres => 'Altres punts de reciclatge (roba, oli, piles…)';

  @override
  String get cameraNotFound => 'No s\'ha trobat cap càmera';

  @override
  String get cameraPermission =>
      'Cal permís per fer servir la càmera. Activa\'l a la barra d\'adreces del navegador.';

  @override
  String cameraOpenFailedCode(String code) {
    return 'No s\'ha pogut obrir la càmera ($code)';
  }

  @override
  String get cameraOpenFailed => 'No s\'ha pogut obrir la càmera';

  @override
  String get cameraCaptureFailed => 'No s\'ha pogut fer la foto';

  @override
  String get cameraTitle => 'Fer foto';

  @override
  String get cameraShutter => 'Fer la foto';

  @override
  String get layerBusStop => 'Parades bus';

  @override
  String get layerFood => 'Alimentació';

  @override
  String get layerClothes => 'Roba i complements';

  @override
  String get layerElectro => 'Electrodomèstics i electrònica';

  @override
  String get layerBeauty => 'Bellesa';

  @override
  String get layerOtherShops => 'Altres botigues';

  @override
  String get layerEnvasos => 'Envasos';

  @override
  String get layerPaper => 'Paper';

  @override
  String get layerVidre => 'Vidre';

  @override
  String get layerOrganica => 'Orgànica';

  @override
  String get layerRebuig => 'Rebuig';

  @override
  String get layerIlla => 'Illa de contenidors';

  @override
  String get layerDeixalleria => 'Deixalleria';

  @override
  String get layerDeixalleriaMobil => 'Deixalleria mòbil';

  @override
  String get layerAltres => 'Altres';

  @override
  String get mapPoisLoadFailed => 'No s\'han pogut carregar els punts del mapa';

  @override
  String get apiErrorOffline => 'No hi ha connexió amb el servidor';

  @override
  String get apiErrorSignIn => 'Cal iniciar sessió';

  @override
  String get apiErrorOnboarding => 'Primer tria un nom d\'usuari';

  @override
  String get apiErrorForbidden => 'No tens permís per fer això';

  @override
  String get apiErrorRewardGone => 'Aquest premi ja no està disponible';

  @override
  String get apiErrorVoucherMissing => 'Aquest val no existeix';

  @override
  String get apiErrorUserMissing => 'Aquest usuari no existeix';

  @override
  String get apiErrorCommentGone => 'Aquest comentari ja no existeix';

  @override
  String get apiErrorShareGone => 'Aquesta publicació ja no existeix';

  @override
  String get apiErrorPoiGone => 'Aquest contenidor ja no existeix';

  @override
  String get apiErrorGone => 'Ja no existeix';

  @override
  String get apiErrorUsernameTaken => 'Aquest nom d\'usuari ja existeix';

  @override
  String get apiErrorNotEnoughPoints => 'No tens prou punts';

  @override
  String get apiErrorVoucherUsed => 'Aquest val ja s\'ha fet servir';

  @override
  String get apiErrorVoucherExpired => 'Aquest val ha caducat';

  @override
  String get apiErrorPoiExists => 'Aquest contenidor ja està afegit';

  @override
  String get apiErrorConflict => 'Hi ha hagut un conflicte. Torna-ho a provar';

  @override
  String get apiErrorPhotoTooLarge => 'La foto és massa gran (màxim 10 MB)';

  @override
  String get apiErrorPhotoFormat =>
      'Format de foto no admès (JPEG, PNG o WebP)';

  @override
  String get apiErrorOwnReport => 'No pots votar la teva pròpia incidència';

  @override
  String get apiErrorTooManyPhotos => 'Massa fotos (màxim 6)';

  @override
  String get apiErrorAutomatic =>
      'Aquests punts ja te\'ls dona l\'app automàticament';

  @override
  String get apiErrorInvalidQr => 'Aquest QR no és vàlid';

  @override
  String get apiErrorQrRequired => 'Cal escanejar el QR del comerç';

  @override
  String get apiErrorNeighborhood => 'Primer tria el teu barri al perfil';

  @override
  String get apiErrorFollowYourself => 'No et pots seguir a tu mateix';

  @override
  String get apiErrorUsernameRequired => 'Cal un nom d\'usuari';

  @override
  String get apiErrorOutsideLleida =>
      'Ha de ser dins del terme municipal de Lleida';

  @override
  String get apiErrorInvalid => 'Hi ha dades que no són vàlides';

  @override
  String get apiErrorDailyLimit =>
      'Ja has arribat al límit d\'avui per a aquesta acció';

  @override
  String get apiErrorPlaceRecent =>
      'Ja has fet servir aquest QR fa poc. Torna-ho a provar més tard';

  @override
  String get apiErrorTooManyTries => 'Massa intents seguits. Espera una mica';

  @override
  String get apiErrorAuthDown =>
      'L\'inici de sessió no respon. Torna-ho a provar';

  @override
  String apiErrorServer(int status) {
    return 'Error del servidor ($status)';
  }

  @override
  String get apiErrorNoSpeech =>
      'No s\'ha sentit res. Torna-ho a provar més a prop del micròfon';

  @override
  String get apiErrorAudioTooLarge => 'La nota de veu és massa llarga';

  @override
  String get apiErrorDictationUnavailable =>
      'El dictat per veu no està disponible ara mateix';

  @override
  String get apiErrorTranscriptionFailed =>
      'No s\'ha pogut transcriure. Torna-ho a provar';

  @override
  String get dictateTooltip => 'Dicta la descripció';

  @override
  String get dictateHint => 'Dicta-la amb la veu';

  @override
  String get dictateStop => 'Atura i transcriu';

  @override
  String dictateRecording(String time) {
    return 'Gravant… $time · toca ■ quan acabis';
  }

  @override
  String get dictateTranscribing => 'Transcrivint…';

  @override
  String get dictateNoPermission => 'Cal permís per fer servir el micròfon';

  @override
  String get dictateMicFailed => 'No s\'ha pogut obrir el micròfon';

  @override
  String get dictateTooShort =>
      'La nota és massa curta. Mantén el micròfon obert mentre parles';

  @override
  String get dictateFailed => 'No s\'ha pogut transcriure. Torna-ho a provar';
}
