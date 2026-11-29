import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ca.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ca'),
    Locale('en'),
    Locale('es')
  ];

  /// No description provided for @appTitle.
  ///
  /// In ca, this message translates to:
  /// **'Lleida Cívica'**
  String get appTitle;

  /// No description provided for @navMap.
  ///
  /// In ca, this message translates to:
  /// **'Mapa'**
  String get navMap;

  /// No description provided for @navFeed.
  ///
  /// In ca, this message translates to:
  /// **'Comunitat'**
  String get navFeed;

  /// No description provided for @navProfile.
  ///
  /// In ca, this message translates to:
  /// **'Perfil'**
  String get navProfile;

  /// No description provided for @languageTitle.
  ///
  /// In ca, this message translates to:
  /// **'Idioma'**
  String get languageTitle;

  /// No description provided for @languageSystem.
  ///
  /// In ca, this message translates to:
  /// **'Idioma del dispositiu'**
  String get languageSystem;

  /// No description provided for @languageCa.
  ///
  /// In ca, this message translates to:
  /// **'Català'**
  String get languageCa;

  /// No description provided for @languageEs.
  ///
  /// In ca, this message translates to:
  /// **'Castellano'**
  String get languageEs;

  /// No description provided for @languageEn.
  ///
  /// In ca, this message translates to:
  /// **'English'**
  String get languageEn;

  /// No description provided for @feedTitle.
  ///
  /// In ca, this message translates to:
  /// **'Comunitat'**
  String get feedTitle;

  /// No description provided for @scopeExplore.
  ///
  /// In ca, this message translates to:
  /// **'Explora'**
  String get scopeExplore;

  /// No description provided for @scopeFollowing.
  ///
  /// In ca, this message translates to:
  /// **'Seguint'**
  String get scopeFollowing;

  /// No description provided for @scopeNeighborhood.
  ///
  /// In ca, this message translates to:
  /// **'El meu barri'**
  String get scopeNeighborhood;

  /// No description provided for @yourMonth.
  ///
  /// In ca, this message translates to:
  /// **'El teu mes'**
  String get yourMonth;

  /// No description provided for @retry.
  ///
  /// In ca, this message translates to:
  /// **'Torna-ho a provar'**
  String get retry;

  /// No description provided for @feedError.
  ///
  /// In ca, this message translates to:
  /// **'No s\'ha pogut carregar el feed'**
  String get feedError;

  /// No description provided for @emptyFollowing.
  ///
  /// In ca, this message translates to:
  /// **'Encara no segueixes ningú. Toca el nom d\'un veí per veure el seu perfil i seguir-lo.'**
  String get emptyFollowing;

  /// No description provided for @emptyFeed.
  ///
  /// In ca, this message translates to:
  /// **'Encara no hi ha res per aquí.'**
  String get emptyFeed;

  /// No description provided for @logAction.
  ///
  /// In ca, this message translates to:
  /// **'Registra'**
  String get logAction;

  /// No description provided for @logActionTitle.
  ///
  /// In ca, this message translates to:
  /// **'Què has fet avui per Lleida?'**
  String get logActionTitle;

  /// No description provided for @logRecycle.
  ///
  /// In ca, this message translates to:
  /// **'He reciclat'**
  String get logRecycle;

  /// No description provided for @logBus.
  ///
  /// In ca, this message translates to:
  /// **'He agafat el bus'**
  String get logBus;

  /// No description provided for @logShareWeek.
  ///
  /// In ca, this message translates to:
  /// **'Comparteix la meva setmana'**
  String get logShareWeek;

  /// No description provided for @points.
  ///
  /// In ca, this message translates to:
  /// **'{count} punts'**
  String points(int count);

  /// No description provided for @levelName1.
  ///
  /// In ca, this message translates to:
  /// **'Veí nou'**
  String get levelName1;

  /// No description provided for @levelName2.
  ///
  /// In ca, this message translates to:
  /// **'Col·laborador'**
  String get levelName2;

  /// No description provided for @levelName3.
  ///
  /// In ca, this message translates to:
  /// **'Guardià del barri'**
  String get levelName3;

  /// No description provided for @levelName4.
  ///
  /// In ca, this message translates to:
  /// **'Referent cívic'**
  String get levelName4;

  /// No description provided for @levelName5.
  ///
  /// In ca, this message translates to:
  /// **'Llegenda de Lleida'**
  String get levelName5;

  /// No description provided for @levelMax.
  ///
  /// In ca, this message translates to:
  /// **'Has arribat al nivell màxim'**
  String get levelMax;

  /// No description provided for @pointsToNext.
  ///
  /// In ca, this message translates to:
  /// **'Et falten {points} punts per ser {level}'**
  String pointsToNext(int points, String level);

  /// No description provided for @levelLabel.
  ///
  /// In ca, this message translates to:
  /// **'Nivell {level}'**
  String levelLabel(int level);

  /// No description provided for @streakDays.
  ///
  /// In ca, this message translates to:
  /// **'{count, plural, =1{dia de ratxa} other{dies de ratxa}}'**
  String streakDays(int count);

  /// No description provided for @streakFreezeTooltip.
  ///
  /// In ca, this message translates to:
  /// **'Tens {count} protector de ratxa aquesta setmana'**
  String streakFreezeTooltip(int count);

  /// No description provided for @streakAtRisk.
  ///
  /// In ca, this message translates to:
  /// **'La teva ratxa de {days} dies s\'acaba avui! Fes una acció per no perdre-la.'**
  String streakAtRisk(int days);

  /// No description provided for @challengeTitle.
  ///
  /// In ca, this message translates to:
  /// **'Repte del dia'**
  String get challengeTitle;

  /// No description provided for @challengeConfirm.
  ///
  /// In ca, this message translates to:
  /// **'Confirma {goal} incidències'**
  String challengeConfirm(int goal);

  /// No description provided for @challengeRecycle.
  ///
  /// In ca, this message translates to:
  /// **'Recicla {goal} vegades'**
  String challengeRecycle(int goal);

  /// No description provided for @challengeBus.
  ///
  /// In ca, this message translates to:
  /// **'Fes {goal} viatges en bus'**
  String challengeBus(int goal);

  /// No description provided for @challengeReport.
  ///
  /// In ca, this message translates to:
  /// **'Reporta {goal} incidències'**
  String challengeReport(int goal);

  /// No description provided for @challengeDone.
  ///
  /// In ca, this message translates to:
  /// **'Repte completat! +{points} punts'**
  String challengeDone(int points);

  /// No description provided for @challengeProgress.
  ///
  /// In ca, this message translates to:
  /// **'{progress}/{goal} · +{points} punts'**
  String challengeProgress(int progress, int goal, int points);

  /// No description provided for @actionReport.
  ///
  /// In ca, this message translates to:
  /// **'Incidència reportada'**
  String get actionReport;

  /// No description provided for @actionConfirm.
  ///
  /// In ca, this message translates to:
  /// **'Incidència confirmada'**
  String get actionConfirm;

  /// No description provided for @actionResolved.
  ///
  /// In ca, this message translates to:
  /// **'Incidència resolta'**
  String get actionResolved;

  /// No description provided for @actionRecycle.
  ///
  /// In ca, this message translates to:
  /// **'Reciclatge'**
  String get actionRecycle;

  /// No description provided for @actionBus.
  ///
  /// In ca, this message translates to:
  /// **'Viatge en bus'**
  String get actionBus;

  /// No description provided for @actionShareStats.
  ///
  /// In ca, this message translates to:
  /// **'Setmana compartida'**
  String get actionShareStats;

  /// No description provided for @rewardPoints.
  ///
  /// In ca, this message translates to:
  /// **'+{points} punts'**
  String rewardPoints(int points);

  /// No description provided for @rewardSurprise.
  ///
  /// In ca, this message translates to:
  /// **'Bonus sorpresa x{multiplier}!'**
  String rewardSurprise(int multiplier);

  /// No description provided for @rewardStreak.
  ///
  /// In ca, this message translates to:
  /// **'Ratxa +{points}'**
  String rewardStreak(int points);

  /// No description provided for @rewardChallenge.
  ///
  /// In ca, this message translates to:
  /// **'Repte del dia +{points}'**
  String rewardChallenge(int points);

  /// No description provided for @rewardLevelUp.
  ///
  /// In ca, this message translates to:
  /// **'Nou nivell: {level}!'**
  String rewardLevelUp(String level);

  /// No description provided for @incidentContenidorPle.
  ///
  /// In ca, this message translates to:
  /// **'Contenidor ple'**
  String get incidentContenidorPle;

  /// No description provided for @incidentContenidorTrencat.
  ///
  /// In ca, this message translates to:
  /// **'Contenidor trencat'**
  String get incidentContenidorTrencat;

  /// No description provided for @incidentResidusFora.
  ///
  /// In ca, this message translates to:
  /// **'Residus fora del contenidor'**
  String get incidentResidusFora;

  /// No description provided for @incidentParadaMalmesa.
  ///
  /// In ca, this message translates to:
  /// **'Marquesina o banc malmès'**
  String get incidentParadaMalmesa;

  /// No description provided for @incidentParadaSenseInfo.
  ///
  /// In ca, this message translates to:
  /// **'Falta informació d\'horaris'**
  String get incidentParadaSenseInfo;

  /// No description provided for @incidentCalcada.
  ///
  /// In ca, this message translates to:
  /// **'Forat a la calçada o vorera'**
  String get incidentCalcada;

  /// No description provided for @incidentEnllumenat.
  ///
  /// In ca, this message translates to:
  /// **'Enllumenat espatllat'**
  String get incidentEnllumenat;

  /// No description provided for @incidentAbocament.
  ///
  /// In ca, this message translates to:
  /// **'Abocament il·legal'**
  String get incidentAbocament;

  /// No description provided for @incidentAltres.
  ///
  /// In ca, this message translates to:
  /// **'Altres'**
  String get incidentAltres;

  /// No description provided for @statusOpen.
  ///
  /// In ca, this message translates to:
  /// **'Oberta'**
  String get statusOpen;

  /// No description provided for @statusResolved.
  ///
  /// In ca, this message translates to:
  /// **'Resolta'**
  String get statusResolved;

  /// No description provided for @viewOnMap.
  ///
  /// In ca, this message translates to:
  /// **'Veure al mapa'**
  String get viewOnMap;

  /// No description provided for @profileNeighbour.
  ///
  /// In ca, this message translates to:
  /// **'Veïnat'**
  String get profileNeighbour;

  /// No description provided for @profileYouth.
  ///
  /// In ca, this message translates to:
  /// **'Jovent'**
  String get profileYouth;

  /// No description provided for @profileShopkeeper.
  ///
  /// In ca, this message translates to:
  /// **'Comerç'**
  String get profileShopkeeper;

  /// No description provided for @profileNightWoman.
  ///
  /// In ca, this message translates to:
  /// **'Dona que hi passa de nit'**
  String get profileNightWoman;

  /// No description provided for @profileElderly.
  ///
  /// In ca, this message translates to:
  /// **'Gent gran i mobilitat reduïda'**
  String get profileElderly;

  /// No description provided for @perspectivesTitle.
  ///
  /// In ca, this message translates to:
  /// **'Com afecta a cadascú'**
  String get perspectivesTitle;

  /// Capçalera tancada de les perspectives abans de carregar-les del backend
  ///
  /// In ca, this message translates to:
  /// **'Toca per veure-ho'**
  String get perspectivesTapToSee;

  /// Dins del panell de perspectives, si el backend no les ha pogut donar
  ///
  /// In ca, this message translates to:
  /// **'Ara no es poden carregar. Torna-ho a provar més tard.'**
  String get perspectivesUnavailable;

  /// No description provided for @perspectivesHarms.
  ///
  /// In ca, this message translates to:
  /// **'Perjudica {neg} de {total} perfils'**
  String perspectivesHarms(int neg, int total);

  /// No description provided for @perspectivesMixed.
  ///
  /// In ca, this message translates to:
  /// **'Perjudica {neg} perfils i n\'afavoreix {pos}'**
  String perspectivesMixed(int neg, int pos);

  /// No description provided for @like.
  ///
  /// In ca, this message translates to:
  /// **'Gràcies'**
  String get like;

  /// No description provided for @confirmAction.
  ///
  /// In ca, this message translates to:
  /// **'Jo també ho he vist'**
  String get confirmAction;

  /// No description provided for @confirmed.
  ///
  /// In ca, this message translates to:
  /// **'Confirmada'**
  String get confirmed;

  /// No description provided for @confirmations.
  ///
  /// In ca, this message translates to:
  /// **'{count, plural, =0{Ningú ho ha confirmat encara} =1{1 veí ho ha confirmat} other{{count} veïns ho han confirmat}}'**
  String confirmations(int count);

  /// No description provided for @commentsCount.
  ///
  /// In ca, this message translates to:
  /// **'{count, plural, =0{Comenta} =1{1 comentari} other{{count} comentaris}}'**
  String commentsCount(int count);

  /// No description provided for @achievementLabel.
  ///
  /// In ca, this message translates to:
  /// **'Fita'**
  String get achievementLabel;

  /// No description provided for @sharedWeek.
  ///
  /// In ca, this message translates to:
  /// **'ha compartit la seva setmana'**
  String get sharedWeek;

  /// No description provided for @sharedWrap.
  ///
  /// In ca, this message translates to:
  /// **'ha compartit el seu mes'**
  String get sharedWrap;

  /// No description provided for @timeNow.
  ///
  /// In ca, this message translates to:
  /// **'ara'**
  String get timeNow;

  /// No description provided for @timeMinutes.
  ///
  /// In ca, this message translates to:
  /// **'fa {n} min'**
  String timeMinutes(int n);

  /// No description provided for @timeHours.
  ///
  /// In ca, this message translates to:
  /// **'fa {n} h'**
  String timeHours(int n);

  /// No description provided for @timeYesterday.
  ///
  /// In ca, this message translates to:
  /// **'ahir'**
  String get timeYesterday;

  /// No description provided for @timeDays.
  ///
  /// In ca, this message translates to:
  /// **'fa {n} dies'**
  String timeDays(int n);

  /// No description provided for @statsThisWeek.
  ///
  /// In ca, this message translates to:
  /// **'Aquesta setmana'**
  String get statsThisWeek;

  /// No description provided for @statsBusTrips.
  ///
  /// In ca, this message translates to:
  /// **'viatges en bus'**
  String get statsBusTrips;

  /// No description provided for @statsRecycledKg.
  ///
  /// In ca, this message translates to:
  /// **'kg reciclats'**
  String get statsRecycledKg;

  /// No description provided for @statsCo2.
  ///
  /// In ca, this message translates to:
  /// **'kg CO₂ evitats'**
  String get statsCo2;

  /// No description provided for @statsReports.
  ///
  /// In ca, this message translates to:
  /// **'incidències'**
  String get statsReports;

  /// No description provided for @statsResolved.
  ///
  /// In ca, this message translates to:
  /// **'resoltes'**
  String get statsResolved;

  /// No description provided for @shareWeekTitle.
  ///
  /// In ca, this message translates to:
  /// **'Comparteix la teva setmana'**
  String get shareWeekTitle;

  /// No description provided for @shareWeekSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Que el barri vegi tot el que has aportat.'**
  String get shareWeekSubtitle;

  /// No description provided for @shareCommentHint.
  ///
  /// In ca, this message translates to:
  /// **'Afegeix un comentari (opcional)'**
  String get shareCommentHint;

  /// No description provided for @publishToFeed.
  ///
  /// In ca, this message translates to:
  /// **'Publica al feed'**
  String get publishToFeed;

  /// No description provided for @published.
  ///
  /// In ca, this message translates to:
  /// **'Publicat'**
  String get published;

  /// No description provided for @publishedToast.
  ///
  /// In ca, this message translates to:
  /// **'Publicat al feed del teu barri'**
  String get publishedToast;

  /// No description provided for @commentsTitle.
  ///
  /// In ca, this message translates to:
  /// **'Comentaris'**
  String get commentsTitle;

  /// No description provided for @commentHint.
  ///
  /// In ca, this message translates to:
  /// **'Escriu un comentari...'**
  String get commentHint;

  /// No description provided for @noComments.
  ///
  /// In ca, this message translates to:
  /// **'Encara no hi ha comentaris. Sigues el primer!'**
  String get noComments;

  /// No description provided for @send.
  ///
  /// In ca, this message translates to:
  /// **'Envia'**
  String get send;

  /// No description provided for @barriLeagueTitle.
  ///
  /// In ca, this message translates to:
  /// **'Lliga de barris'**
  String get barriLeagueTitle;

  /// No description provided for @barriLeagueSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Cada acció teva suma per a {barri}'**
  String barriLeagueSubtitle(String barri);

  /// No description provided for @neighboursCount.
  ///
  /// In ca, this message translates to:
  /// **'{count} veïns'**
  String neighboursCount(int count);

  /// No description provided for @topNeighboursTitle.
  ///
  /// In ca, this message translates to:
  /// **'Rànquing de {barri}'**
  String topNeighboursTitle(String barri);

  /// No description provided for @beatNext.
  ///
  /// In ca, this message translates to:
  /// **'Et falten {points} punts per superar {name}'**
  String beatNext(int points, String name);

  /// No description provided for @youAreFirst.
  ///
  /// In ca, this message translates to:
  /// **'Ets el número 1 del barri!'**
  String get youAreFirst;

  /// No description provided for @you.
  ///
  /// In ca, this message translates to:
  /// **'Tu'**
  String get you;

  /// No description provided for @follow.
  ///
  /// In ca, this message translates to:
  /// **'Segueix'**
  String get follow;

  /// No description provided for @followingButton.
  ///
  /// In ca, this message translates to:
  /// **'Seguint'**
  String get followingButton;

  /// No description provided for @followers.
  ///
  /// In ca, this message translates to:
  /// **'seguidors'**
  String get followers;

  /// No description provided for @followingCount.
  ///
  /// In ca, this message translates to:
  /// **'seguits'**
  String get followingCount;

  /// No description provided for @reportsLabel.
  ///
  /// In ca, this message translates to:
  /// **'incidències'**
  String get reportsLabel;

  /// No description provided for @myActivity.
  ///
  /// In ca, this message translates to:
  /// **'La meva setmana'**
  String get myActivity;

  /// No description provided for @openWrap.
  ///
  /// In ca, this message translates to:
  /// **'Mira el resum del teu mes'**
  String get openWrap;

  /// No description provided for @postsTitle.
  ///
  /// In ca, this message translates to:
  /// **'Publicacions'**
  String get postsTitle;

  /// No description provided for @noPosts.
  ///
  /// In ca, this message translates to:
  /// **'Encara no ha publicat res.'**
  String get noPosts;

  /// No description provided for @wrapMyMonth.
  ///
  /// In ca, this message translates to:
  /// **'El meu {month} a Lleida'**
  String wrapMyMonth(String month);

  /// No description provided for @wrapTopLine.
  ///
  /// In ca, this message translates to:
  /// **'Top {percent}% de {barri} · {co2} kg de CO₂ evitats'**
  String wrapTopLine(int percent, String barri, String co2);

  /// No description provided for @wrapIntroKicker.
  ///
  /// In ca, this message translates to:
  /// **'El teu {month}'**
  String wrapIntroKicker(String month);

  /// No description provided for @wrapIntroCaption.
  ///
  /// In ca, this message translates to:
  /// **'Mira tot el que has fet pel teu barri aquest mes.'**
  String get wrapIntroCaption;

  /// No description provided for @wrapBusKicker.
  ///
  /// In ca, this message translates to:
  /// **'Has deixat el cotxe a casa'**
  String get wrapBusKicker;

  /// No description provided for @wrapBusBig.
  ///
  /// In ca, this message translates to:
  /// **'{count} viatges'**
  String wrapBusBig(int count);

  /// No description provided for @wrapBusCaption.
  ///
  /// In ca, this message translates to:
  /// **'La teva parada preferida: {stop}'**
  String wrapBusCaption(String stop);

  /// No description provided for @wrapRecycleKicker.
  ///
  /// In ca, this message translates to:
  /// **'Has reciclat'**
  String get wrapRecycleKicker;

  /// No description provided for @wrapRecycleCaption.
  ///
  /// In ca, this message translates to:
  /// **'Entre bus i reciclatge, {co2} kg de CO₂ que no han arribat a l\'aire.'**
  String wrapRecycleCaption(String co2);

  /// No description provided for @wrapReportsKicker.
  ///
  /// In ca, this message translates to:
  /// **'Has vist el que altres no veien'**
  String get wrapReportsKicker;

  /// No description provided for @wrapReportsBig.
  ///
  /// In ca, this message translates to:
  /// **'{count} incidències'**
  String wrapReportsBig(int count);

  /// No description provided for @wrapReportsCaption.
  ///
  /// In ca, this message translates to:
  /// **'{resolved} ja estan resoltes. La que més reportes: {category}.'**
  String wrapReportsCaption(int resolved, String category);

  /// No description provided for @wrapKudosKicker.
  ///
  /// In ca, this message translates to:
  /// **'Els teus veïns t\'han donat'**
  String get wrapKudosKicker;

  /// No description provided for @wrapKudosBig.
  ///
  /// In ca, this message translates to:
  /// **'{count} gràcies'**
  String wrapKudosBig(int count);

  /// No description provided for @wrapKudosCaption.
  ///
  /// In ca, this message translates to:
  /// **'I has mantingut una ratxa de {days} dies seguits.'**
  String wrapKudosCaption(int days);

  /// No description provided for @wrapRankKicker.
  ///
  /// In ca, this message translates to:
  /// **'A {barri} ets dins del'**
  String wrapRankKicker(String barri);

  /// No description provided for @wrapRankBig.
  ///
  /// In ca, this message translates to:
  /// **'Top {percent}%'**
  String wrapRankBig(int percent);

  /// No description provided for @wrapRankCaption.
  ///
  /// In ca, this message translates to:
  /// **'dels veïns més actius. Ets dels que fan barri.'**
  String get wrapRankCaption;

  /// No description provided for @wrapFinalKicker.
  ///
  /// In ca, this message translates to:
  /// **'Aquest mes has estat...'**
  String get wrapFinalKicker;

  /// No description provided for @wrapShare.
  ///
  /// In ca, this message translates to:
  /// **'Comparteix al feed'**
  String get wrapShare;

  /// No description provided for @wrapStatBus.
  ///
  /// In ca, this message translates to:
  /// **'Viatges en bus'**
  String get wrapStatBus;

  /// No description provided for @wrapStatRecycled.
  ///
  /// In ca, this message translates to:
  /// **'Kg reciclats'**
  String get wrapStatRecycled;

  /// No description provided for @wrapStatResolved.
  ///
  /// In ca, this message translates to:
  /// **'Incidències resoltes'**
  String get wrapStatResolved;

  /// No description provided for @wrapStatRank.
  ///
  /// In ca, this message translates to:
  /// **'Rànquing a {barri}'**
  String wrapStatRank(String barri);

  /// No description provided for @wrapFooter.
  ///
  /// In ca, this message translates to:
  /// **'Lleida Cívica · {month}'**
  String wrapFooter(String month);

  /// No description provided for @logReportIncident.
  ///
  /// In ca, this message translates to:
  /// **'Reportar una incidència'**
  String get logReportIncident;

  /// No description provided for @logReportIncidentSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Al carrer, on ets ara'**
  String get logReportIncidentSubtitle;

  /// No description provided for @reportLocating.
  ///
  /// In ca, this message translates to:
  /// **'Buscant la teva ubicació…'**
  String get reportLocating;

  /// No description provided for @reportNoLocation.
  ///
  /// In ca, this message translates to:
  /// **'No s\'ha pogut obtenir la ubicació. Activa-la per reportar.'**
  String get reportNoLocation;

  /// No description provided for @reportSaved.
  ///
  /// In ca, this message translates to:
  /// **'Incidència reportada. Gràcies!'**
  String get reportSaved;

  /// No description provided for @reportFailed.
  ///
  /// In ca, this message translates to:
  /// **'No s\'ha pogut desar la incidència'**
  String get reportFailed;

  /// No description provided for @commentEdit.
  ///
  /// In ca, this message translates to:
  /// **'Editar'**
  String get commentEdit;

  /// No description provided for @commentDelete.
  ///
  /// In ca, this message translates to:
  /// **'Esborrar'**
  String get commentDelete;

  /// No description provided for @commentEdited.
  ///
  /// In ca, this message translates to:
  /// **'editat'**
  String get commentEdited;

  /// No description provided for @commentDeleted.
  ///
  /// In ca, this message translates to:
  /// **'Comentari esborrat'**
  String get commentDeleted;

  /// No description provided for @commentDeleteConfirm.
  ///
  /// In ca, this message translates to:
  /// **'Vols esborrar aquest comentari?'**
  String get commentDeleteConfirm;

  /// No description provided for @save.
  ///
  /// In ca, this message translates to:
  /// **'Desar'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In ca, this message translates to:
  /// **'Cancel·lar'**
  String get cancel;

  /// No description provided for @rankingCity.
  ///
  /// In ca, this message translates to:
  /// **'Lleida'**
  String get rankingCity;

  /// No description provided for @rankingBarri.
  ///
  /// In ca, this message translates to:
  /// **'El meu barri'**
  String get rankingBarri;

  /// No description provided for @rankingLeague.
  ///
  /// In ca, this message translates to:
  /// **'Barris'**
  String get rankingLeague;

  /// No description provided for @beatNextCity.
  ///
  /// In ca, this message translates to:
  /// **'Et falten {points} punts per superar {name} a Lleida'**
  String beatNextCity(int points, String name);

  /// No description provided for @youAreFirstCity.
  ///
  /// In ca, this message translates to:
  /// **'Ets el número 1 de Lleida!'**
  String get youAreFirstCity;

  /// No description provided for @competitiveMode.
  ///
  /// In ca, this message translates to:
  /// **'Mode competició'**
  String get competitiveMode;

  /// No description provided for @competitiveModeSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Rànquing individual i avisos de qui t\'avança. Si l\'apagues, només veuràs la lliga de barris.'**
  String get competitiveModeSubtitle;

  /// No description provided for @rankCity.
  ///
  /// In ca, this message translates to:
  /// **'#{position} a Lleida'**
  String rankCity(int position);

  /// No description provided for @rankBarri.
  ///
  /// In ca, this message translates to:
  /// **'#{position} a {barri}'**
  String rankBarri(int position, String barri);

  /// No description provided for @settingsTitle.
  ///
  /// In ca, this message translates to:
  /// **'Preferències'**
  String get settingsTitle;

  /// No description provided for @greeting.
  ///
  /// In ca, this message translates to:
  /// **'Hola, {name}'**
  String greeting(String name);

  /// No description provided for @ticketReceived.
  ///
  /// In ca, this message translates to:
  /// **'Rebuda'**
  String get ticketReceived;

  /// No description provided for @ticketInProgress.
  ///
  /// In ca, this message translates to:
  /// **'En curs'**
  String get ticketInProgress;

  /// No description provided for @ticketResolved.
  ///
  /// In ca, this message translates to:
  /// **'Resolta'**
  String get ticketResolved;

  /// No description provided for @officialReply.
  ///
  /// In ca, this message translates to:
  /// **'Resposta oficial'**
  String get officialReply;

  /// No description provided for @officialBadge.
  ///
  /// In ca, this message translates to:
  /// **'Oficial'**
  String get officialBadge;

  /// No description provided for @pinned.
  ///
  /// In ca, this message translates to:
  /// **'Fixat'**
  String get pinned;

  /// No description provided for @actionWalk.
  ///
  /// In ca, this message translates to:
  /// **'Caminar 2.000 passos'**
  String get actionWalk;

  /// No description provided for @stepsTitle.
  ///
  /// In ca, this message translates to:
  /// **'Passos d\'avui'**
  String get stepsTitle;

  /// No description provided for @stepsGoal.
  ///
  /// In ca, this message translates to:
  /// **'Següent fita: {goal}'**
  String stepsGoal(String goal);

  /// No description provided for @stepsCount.
  ///
  /// In ca, this message translates to:
  /// **'{count} passos'**
  String stepsCount(String count);

  /// No description provided for @stepsSavedIntro.
  ///
  /// In ca, this message translates to:
  /// **'Si haguessis fet aquest camí en cotxe, hauries gastat:'**
  String get stepsSavedIntro;

  /// No description provided for @stepsMonth.
  ///
  /// In ca, this message translates to:
  /// **'Aquest mes: {count} passos'**
  String stepsMonth(String count);

  /// No description provided for @stepsKm.
  ///
  /// In ca, this message translates to:
  /// **'caminats'**
  String get stepsKm;

  /// No description provided for @stepsCo2.
  ///
  /// In ca, this message translates to:
  /// **'CO₂ estalviat'**
  String get stepsCo2;

  /// No description provided for @stepsEuros.
  ///
  /// In ca, this message translates to:
  /// **'de gasolina'**
  String get stepsEuros;

  /// No description provided for @stepsNoPermission.
  ///
  /// In ca, this message translates to:
  /// **'Activa el permís d\'activitat física per comptar els teus passos.'**
  String get stepsNoPermission;

  /// No description provided for @actionShop.
  ///
  /// In ca, this message translates to:
  /// **'Compra al comerç del barri'**
  String get actionShop;

  /// No description provided for @logShop.
  ///
  /// In ca, this message translates to:
  /// **'He comprat al comerç del barri'**
  String get logShop;

  /// No description provided for @logQrSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Escaneja el QR i guanya el doble de punts'**
  String get logQrSubtitle;

  /// No description provided for @qrTitleBus.
  ///
  /// In ca, this message translates to:
  /// **'Verifica el viatge'**
  String get qrTitleBus;

  /// No description provided for @qrTitleShop.
  ///
  /// In ca, this message translates to:
  /// **'Verifica la compra'**
  String get qrTitleShop;

  /// No description provided for @qrHintBus.
  ///
  /// In ca, this message translates to:
  /// **'Escaneja el QR de la parada o del bus'**
  String get qrHintBus;

  /// No description provided for @qrHintShop.
  ///
  /// In ca, this message translates to:
  /// **'Escaneja el QR del taulell de la botiga'**
  String get qrHintShop;

  /// No description provided for @qrDoublePoints.
  ///
  /// In ca, this message translates to:
  /// **'Amb QR guanyes {double} punts en lloc de {base}.'**
  String qrDoublePoints(int double, int base);

  /// No description provided for @qrSimulate.
  ///
  /// In ca, this message translates to:
  /// **'Simula l\'escaneig (demo)'**
  String get qrSimulate;

  /// No description provided for @qrSkip.
  ///
  /// In ca, this message translates to:
  /// **'Registra sense QR (+{points})'**
  String qrSkip(int points);

  /// No description provided for @qrNoCamera.
  ///
  /// In ca, this message translates to:
  /// **'No es pot obrir la càmera. Dona permís o fes servir la simulació.'**
  String get qrNoCamera;

  /// No description provided for @qrWrongCode.
  ///
  /// In ca, this message translates to:
  /// **'Aquest QR no correspon a aquesta acció.'**
  String get qrWrongCode;

  /// No description provided for @qrVerifiedAt.
  ///
  /// In ca, this message translates to:
  /// **'Verificat a {place}'**
  String qrVerifiedAt(String place);

  /// No description provided for @rewardVerified.
  ///
  /// In ca, this message translates to:
  /// **'Verificat amb QR +{points}'**
  String rewardVerified(int points);

  /// No description provided for @rewardsTitle.
  ///
  /// In ca, this message translates to:
  /// **'Premis del barri'**
  String get rewardsTitle;

  /// No description provided for @rewardsOpen.
  ///
  /// In ca, this message translates to:
  /// **'Bescanvia punts als comerços ({points})'**
  String rewardsOpen(int points);

  /// No description provided for @rewardsBalance.
  ///
  /// In ca, this message translates to:
  /// **'{points} punts'**
  String rewardsBalance(int points);

  /// No description provided for @rewardsSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'per gastar als comerços de Lleida'**
  String get rewardsSubtitle;

  /// No description provided for @rewardsMine.
  ///
  /// In ca, this message translates to:
  /// **'Els meus vals'**
  String get rewardsMine;

  /// No description provided for @rewardsAvailable.
  ///
  /// In ca, this message translates to:
  /// **'Premis disponibles'**
  String get rewardsAvailable;

  /// No description provided for @rewardCost.
  ///
  /// In ca, this message translates to:
  /// **'{points} pts'**
  String rewardCost(int points);

  /// No description provided for @rewardMissing.
  ///
  /// In ca, this message translates to:
  /// **'Et falten {points} punts'**
  String rewardMissing(int points);

  /// No description provided for @rewardRedeem.
  ///
  /// In ca, this message translates to:
  /// **'Bescanvia'**
  String get rewardRedeem;

  /// No description provided for @rewardConfirmTitle.
  ///
  /// In ca, this message translates to:
  /// **'Gastar {points} punts?'**
  String rewardConfirmTitle(int points);

  /// No description provided for @rewardConfirmBody.
  ///
  /// In ca, this message translates to:
  /// **'Et quedaran {points} punts. El teu nivell no baixa.'**
  String rewardConfirmBody(int points);

  /// No description provided for @voucherHint.
  ///
  /// In ca, this message translates to:
  /// **'Ensenya aquest codi a la botiga perquè te l\'escanegin.'**
  String get voucherHint;

  /// No description provided for @voucherExpires.
  ///
  /// In ca, this message translates to:
  /// **'Vàlid fins al {date}'**
  String voucherExpires(String date);

  /// No description provided for @adminMode.
  ///
  /// In ca, this message translates to:
  /// **'Mode Ajuntament (demo)'**
  String get adminMode;

  /// No description provided for @adminModeSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Respon les incidències com ho faria l\'equip municipal.'**
  String get adminModeSubtitle;

  /// No description provided for @adminOpen.
  ///
  /// In ca, this message translates to:
  /// **'Obre el panell de l\'Ajuntament'**
  String get adminOpen;

  /// No description provided for @adminTitle.
  ///
  /// In ca, this message translates to:
  /// **'Panell de l\'Ajuntament'**
  String get adminTitle;

  /// No description provided for @adminEmpty.
  ///
  /// In ca, this message translates to:
  /// **'No hi ha incidències en aquesta fase.'**
  String get adminEmpty;

  /// No description provided for @adminRespond.
  ///
  /// In ca, this message translates to:
  /// **'Respon'**
  String get adminRespond;

  /// No description provided for @adminSupports.
  ///
  /// In ca, this message translates to:
  /// **'{count, plural, =1{1 suport} other{{count} suports}}'**
  String adminSupports(int count);

  /// No description provided for @adminRespondTitle.
  ///
  /// In ca, this message translates to:
  /// **'Resposta oficial'**
  String get adminRespondTitle;

  /// No description provided for @adminMessageHint.
  ///
  /// In ca, this message translates to:
  /// **'Escriu el missatge per al veí o la veïna'**
  String get adminMessageHint;

  /// No description provided for @adminPublish.
  ///
  /// In ca, this message translates to:
  /// **'Publica la resposta'**
  String get adminPublish;

  /// No description provided for @adminTemplateReceived.
  ///
  /// In ca, this message translates to:
  /// **'Hem rebut l\'avís. El revisarem en menys de 48 hores.'**
  String get adminTemplateReceived;

  /// No description provided for @adminTemplateProgress1.
  ///
  /// In ca, this message translates to:
  /// **'Una brigada hi anirà aquesta setmana.'**
  String get adminTemplateProgress1;

  /// No description provided for @adminTemplateProgress2.
  ///
  /// In ca, this message translates to:
  /// **'Ho hem passat al servei de neteja.'**
  String get adminTemplateProgress2;

  /// No description provided for @adminTemplateResolved1.
  ///
  /// In ca, this message translates to:
  /// **'Ja està arreglat. Gràcies per avisar!'**
  String get adminTemplateResolved1;

  /// No description provided for @adminTemplateResolved2.
  ///
  /// In ca, this message translates to:
  /// **'Resolt. Si torna a passar, avisa\'ns.'**
  String get adminTemplateResolved2;

  /// No description provided for @logScanQr.
  ///
  /// In ca, this message translates to:
  /// **'Escaneja un QR'**
  String get logScanQr;

  /// No description provided for @logScanQrSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Parada de bus o comerç: punts dobles'**
  String get logScanQrSubtitle;

  /// No description provided for @qrReaderTitle.
  ///
  /// In ca, this message translates to:
  /// **'Lector QR'**
  String get qrReaderTitle;

  /// No description provided for @qrReaderHint.
  ///
  /// In ca, this message translates to:
  /// **'Escaneja el QR d\'una parada o d\'un comerç'**
  String get qrReaderHint;

  /// No description provided for @qrReaderPoints.
  ///
  /// In ca, this message translates to:
  /// **'Reconeixem sols si és bus o comerç i et donem el doble de punts.'**
  String get qrReaderPoints;

  /// No description provided for @qrGeoNote.
  ///
  /// In ca, this message translates to:
  /// **'Perquè una foto del QR no serveixi, comprovem que ets a menys de {max} m.'**
  String qrGeoNote(int max);

  /// No description provided for @qrLocating.
  ///
  /// In ca, this message translates to:
  /// **'Comprovant que ets al lloc…'**
  String get qrLocating;

  /// No description provided for @qrTooFar.
  ///
  /// In ca, this message translates to:
  /// **'Ets a {distance} m del QR. Cal ser a menys de {max} m per validar-lo.'**
  String qrTooFar(int distance, int max);

  /// No description provided for @qrNoLocation.
  ///
  /// In ca, this message translates to:
  /// **'No sabem on ets. Activa la ubicació per validar el QR.'**
  String get qrNoLocation;

  /// No description provided for @qrAlreadyUsed.
  ///
  /// In ca, this message translates to:
  /// **'Ja has validat {place} fa poc. Torna-hi més tard.'**
  String qrAlreadyUsed(String place);

  /// No description provided for @qrIsVoucher.
  ///
  /// In ca, this message translates to:
  /// **'És un val de premi ({code}). L\'ha d\'escanejar el comerç.'**
  String qrIsVoucher(String code);

  /// No description provided for @adminTabReports.
  ///
  /// In ca, this message translates to:
  /// **'Incidències'**
  String get adminTabReports;

  /// No description provided for @adminTabBarris.
  ///
  /// In ca, this message translates to:
  /// **'Barris'**
  String get adminTabBarris;

  /// No description provided for @adminFlowsTitle.
  ///
  /// In ca, this message translates to:
  /// **'Qui reporta on'**
  String get adminFlowsTitle;

  /// No description provided for @adminFlowsSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Cada línia va del barri on viu qui reporta al barri on ho fa. Com més gruixuda, més reports. El cercle és el total de reports del barri.'**
  String get adminFlowsSubtitle;

  /// No description provided for @adminFlowsTapHint.
  ///
  /// In ca, this message translates to:
  /// **'Toca un barri per veure per on es mouen els seus veïns.'**
  String get adminFlowsTapHint;

  /// No description provided for @adminFlowsFrom.
  ///
  /// In ca, this message translates to:
  /// **'Fora del barri, els veïns de {barri} reporten a:'**
  String adminFlowsFrom(String barri);

  /// No description provided for @adminLocalShare.
  ///
  /// In ca, this message translates to:
  /// **'El {pct}% dels seus reports són al mateix barri'**
  String adminLocalShare(int pct);

  /// No description provided for @adminMatrixTitle.
  ///
  /// In ca, this message translates to:
  /// **'Taula creuada'**
  String get adminMatrixTitle;

  /// No description provided for @adminMatrixHint.
  ///
  /// In ca, this message translates to:
  /// **'Files: on viu qui reporta. Columnes: on reporta. La diagonal és el propi barri.'**
  String get adminMatrixHint;

  /// No description provided for @adminLowTitle.
  ///
  /// In ca, this message translates to:
  /// **'On cal reforçar'**
  String get adminLowTitle;

  /// No description provided for @adminLowSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Els barris amb menys reports. Més premis o reptes diaris hi poden animar la gent.'**
  String get adminLowSubtitle;

  /// No description provided for @adminReportsIn.
  ///
  /// In ca, this message translates to:
  /// **'{count} reports'**
  String adminReportsIn(int count);

  /// No description provided for @adminAddReward.
  ///
  /// In ca, this message translates to:
  /// **'Més premis'**
  String get adminAddReward;

  /// No description provided for @adminAddChallenge.
  ///
  /// In ca, this message translates to:
  /// **'Repte diari'**
  String get adminAddChallenge;

  /// No description provided for @adminBoosted.
  ///
  /// In ca, this message translates to:
  /// **'Fet: {barri} tindrà més premis i reptes'**
  String adminBoosted(String barri);

  /// No description provided for @adminDemoData.
  ///
  /// In ca, this message translates to:
  /// **'Dades de demo dels últims 30 dies, més les incidències d\'ara.'**
  String get adminDemoData;

  /// No description provided for @officialProofPhoto.
  ///
  /// In ca, this message translates to:
  /// **'Prova de la resolució'**
  String get officialProofPhoto;

  /// No description provided for @adminProofTitle.
  ///
  /// In ca, this message translates to:
  /// **'Foto de prova (obligatòria)'**
  String get adminProofTitle;

  /// No description provided for @adminProofHint.
  ///
  /// In ca, this message translates to:
  /// **'Per donar-la per resolta, fes una foto de com ha quedat. Sortirà al feed.'**
  String get adminProofHint;

  /// No description provided for @adminProofCamera.
  ///
  /// In ca, this message translates to:
  /// **'Fes una foto'**
  String get adminProofCamera;

  /// No description provided for @adminProofGallery.
  ///
  /// In ca, this message translates to:
  /// **'Galeria'**
  String get adminProofGallery;

  /// No description provided for @adminProofRemove.
  ///
  /// In ca, this message translates to:
  /// **'Treu la foto'**
  String get adminProofRemove;

  /// No description provided for @adminPhotoError.
  ///
  /// In ca, this message translates to:
  /// **'No s\'ha pogut obtenir la foto'**
  String get adminPhotoError;

  /// No description provided for @challengeWalk.
  ///
  /// In ca, this message translates to:
  /// **'Camina {goal} trams de 2.000 passos'**
  String challengeWalk(int goal);

  /// No description provided for @challengeShop.
  ///
  /// In ca, this message translates to:
  /// **'Compra {goal} vegades al comerç del barri'**
  String challengeShop(int goal);

  /// No description provided for @challengeShare.
  ///
  /// In ca, this message translates to:
  /// **'Comparteix la teva setmana'**
  String get challengeShare;

  /// Sota les perspectives, quan les ha escrit la IA del backend
  ///
  /// In ca, this message translates to:
  /// **'Generat amb IA'**
  String get perspectivesAiHint;

  /// No description provided for @qrNoCameraNoDemo.
  ///
  /// In ca, this message translates to:
  /// **'No es pot obrir la càmera. Dona-li permís per escanejar el QR.'**
  String get qrNoCameraNoDemo;

  /// No description provided for @voucherUsed.
  ///
  /// In ca, this message translates to:
  /// **'Ja utilitzat'**
  String get voucherUsed;

  /// No description provided for @voucherExpired.
  ///
  /// In ca, this message translates to:
  /// **'Caducat'**
  String get voucherExpired;

  /// No description provided for @signIn.
  ///
  /// In ca, this message translates to:
  /// **'Inicia sessió'**
  String get signIn;

  /// No description provided for @signOut.
  ///
  /// In ca, this message translates to:
  /// **'Tanca la sessió'**
  String get signOut;

  /// No description provided for @signedInAs.
  ///
  /// In ca, this message translates to:
  /// **'Has iniciat sessió com a @{username}'**
  String signedInAs(String username);

  /// No description provided for @loginRequired.
  ///
  /// In ca, this message translates to:
  /// **'Inicia sessió per fer-ho'**
  String get loginRequired;

  /// No description provided for @loginUnavailable.
  ///
  /// In ca, this message translates to:
  /// **'Aquesta versió de l\'app no té l\'inici de sessió configurat'**
  String get loginUnavailable;

  /// No description provided for @signInFailed.
  ///
  /// In ca, this message translates to:
  /// **'No s\'ha pogut iniciar la sessió. Torna-ho a provar.'**
  String get signInFailed;

  /// No description provided for @guestName.
  ///
  /// In ca, this message translates to:
  /// **'veí'**
  String get guestName;

  /// No description provided for @signedOutTitle.
  ///
  /// In ca, this message translates to:
  /// **'Uneix-te a la comunitat'**
  String get signedOutTitle;

  /// No description provided for @signedOutBody.
  ///
  /// In ca, this message translates to:
  /// **'Inicia sessió per reportar incidències, donar-hi suport, comentar, seguir els teus veïns i guanyar punts. Sense compte, pots mirar el mapa i el feed.'**
  String get signedOutBody;

  /// No description provided for @onboardingTitle.
  ///
  /// In ca, this message translates to:
  /// **'Et donem la benvinguda!'**
  String get onboardingTitle;

  /// No description provided for @onboardingSubtitle.
  ///
  /// In ca, this message translates to:
  /// **'Tria com et veuran els teus veïns.'**
  String get onboardingSubtitle;

  /// No description provided for @onboardingUsername.
  ///
  /// In ca, this message translates to:
  /// **'Nom d\'usuari'**
  String get onboardingUsername;

  /// No description provided for @onboardingUsernameHelp.
  ///
  /// In ca, this message translates to:
  /// **'De 3 a 30 caràcters: lletres, números, _ i .'**
  String get onboardingUsernameHelp;

  /// No description provided for @onboardingUsernameInvalid.
  ///
  /// In ca, this message translates to:
  /// **'Només lletres sense accents, números, _ i . (de 3 a 30)'**
  String get onboardingUsernameInvalid;

  /// No description provided for @onboardingUsernameTaken.
  ///
  /// In ca, this message translates to:
  /// **'Aquest nom d\'usuari ja és d\'algú altre'**
  String get onboardingUsernameTaken;

  /// No description provided for @onboardingDisplayName.
  ///
  /// In ca, this message translates to:
  /// **'Nom (opcional)'**
  String get onboardingDisplayName;

  /// No description provided for @onboardingNeighborhood.
  ///
  /// In ca, this message translates to:
  /// **'El teu barri'**
  String get onboardingNeighborhood;

  /// No description provided for @onboardingNeighborhoodHelp.
  ///
  /// In ca, this message translates to:
  /// **'Per veure què passa a prop teu i sumar al rànquing del barri'**
  String get onboardingNeighborhoodHelp;

  /// No description provided for @onboardingNeighborhoodNone.
  ///
  /// In ca, this message translates to:
  /// **'Prefereixo no dir-ho'**
  String get onboardingNeighborhoodNone;

  /// No description provided for @onboardingStart.
  ///
  /// In ca, this message translates to:
  /// **'Comença'**
  String get onboardingStart;

  /// No description provided for @onboardingFailed.
  ///
  /// In ca, this message translates to:
  /// **'No s\'ha pogut desar el perfil. Torna-ho a provar.'**
  String get onboardingFailed;

  /// No description provided for @actionFailed.
  ///
  /// In ca, this message translates to:
  /// **'No s\'ha pogut desar. Torna-ho a provar.'**
  String get actionFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ca', 'en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ca':
      return AppLocalizationsCa();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
