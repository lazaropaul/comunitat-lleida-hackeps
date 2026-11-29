import 'package:flutter/material.dart';

import 'core/auth/login_prompt.dart';
import 'core/auth/session_controller.dart';
import 'core/locale_controller.dart';
import 'data/api/api_client.dart';
import 'data/api/api_transcriber.dart';
import 'data/api/api_feed_repository.dart';
import 'data/api/api_gamification_repository.dart';
import 'data/hours_repository.dart';
import 'data/incident_repository.dart';
import 'data/poi_repository.dart';
import 'data/user_identity.dart';
import 'features/feed/feed.dart';
import 'features/account/onboarding_screen.dart';
import 'features/account/signed_out_screen.dart';
import 'l10n/l10n.dart';
import 'features/feed/screens/report_from_feed.dart';
import 'screens/map_screen.dart';
import 'screens/voice_dictation_button.dart' show Transcribe;

/// Navegació principal: Mapa · Comunitat (feed) · Perfil.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.pois,
    required this.incidents,
    required this.locale,
    required this.hours,
    this.api,
    this.session,
    this.mapIncidents,
  });

  final PoiRepository pois;

  /// Les incidències del feed (i del mapa, si [mapIncidents] és null).
  final IncidentRepository incidents;

  /// Les incidències del mapa, si són unes altres: amb backend, les mateixes
  /// del feed a través de MapIncidentAdapter (que n'aparta les d'exemple).
  final IncidentRepository? mapIncidents;
  final LocaleController locale;

  /// Horaris dels comerços que aporten els usuaris.
  final HoursRepository hours;

  /// El client del backend (null = l'app funciona sense backend, amb dades d'exemple).
  final ApiClient? api;

  /// Qui ha iniciat sessió al backend (null = sense backend, només als tests).
  final SessionController? session;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final FeedController _feed;
  late final IncidentRepository _mapIncidents;
  late final IncidentRepository _feedIncidents;
  int _tab = 1;

  /// Canvia quan es reporta des del feed, perquè el mapa torni a llegir
  /// les incidències (els punts d'interès queden en memòria cau), i quan
  /// canvia l'usuari de la sessió (vegeu [_onSession]).
  int _mapVersion = 0;

  @override
  void initState() {
    super.initState();
    final api = widget.api;
    _feed = api == null
        // Només als tests: l'app sempre té backend (vegeu main.dart).
        ? FeedController(DemoFeedRepository(incidents: widget.incidents, userId: UserIdentity.load()))
        : FeedController(
            ApiFeedRepository(api, incidents: widget.incidents, signedIn: () => _session?.isSignedIn ?? false),
            // Amb backend, els punts, rànquings i premis els calcula el servidor.
            game: ApiGamificationRepository(api),
          );
    // El mapa reporta i confirma a través d'aquest embolcall: així suma punts.
    _mapIncidents = GamifiedIncidentRepository(widget.mapIncidents ?? widget.incidents, onAction: _feed.onMapAction);
    _feedIncidents = widget.mapIncidents == null
        ? _mapIncidents
        : GamifiedIncidentRepository(widget.incidents, onAction: _feed.onMapAction);
    _feed.rewards.addListener(_onReward);
    _feed.loadSettings();
    _session?.addListener(_onSession);
    _sessionKey = _keyOf(_session);
    // Amb backend, s'espera a saber si hi ha sessió per no carregar-lo dues vegades.
    if (_session?.status != SessionStatus.starting) _feed.load();
    _feed.steps.start();
  }

  SessionController? get _session => widget.session;

  /// Què ha de fer recarregar el feed: entrar, sortir o acabar l'onboarding.
  (SessionStatus, String?)? _sessionKey;
  static (SessionStatus, String?)? _keyOf(SessionController? s) => s == null ? null : (s.status, s.userId);

  void _onSession() {
    final key = _keyOf(_session);
    if (key == _sessionKey) return;
    final previous = _sessionKey;
    _sessionKey = key;
    if (mounted) {
      setState(() {
        // El mapa llegeix qui és l'usuari (UserIdentity, SharedPreferences
        // `user_id`) només en crear-se, i SessionController hi escriu l'id del
        // backend abans d'avisar. Quan canvia l'usuari (o se sap per primer
        // cop si hi ha sessió), es torna a crear perquè el torni a llegir.
        if (previous?.$2 != key?.$2 || previous?.$1 == SessionStatus.starting) _mapVersion++;
      });
    }
    if (key?.$1 == SessionStatus.starting || key?.$1 == SessionStatus.needsOnboarding) return;
    _reloadFeed();
  }

  /// Si ja s'està carregant (p. ex. com a convidat), es torna a carregar en acabar.
  void _reloadFeed() {
    if (!_feed.loading) {
      _feed.load();
      return;
    }
    void again() {
      if (_feed.loading) return;
      _feed.removeListener(again);
      _feed.load();
    }

    _feed.addListener(again);
  }

  Future<void> _reportFromFeed() async {
    if (!ensureSignedIn(context)) return;
    final me = _session != null ? _session!.userId : _feed.myId;
    if (me == null) return;
    final incident = await reportIncidentFromFeed(
      context,
      incidents: _feedIncidents,
      userId: me,
      transcribe: _transcribe,
    );
    if (incident != null && mounted) setState(() => _mapVersion++);
  }

  /// Dictat per veu: el backend passa la nota a Gemini. Sense backend, res.
  Transcribe? get _transcribe {
    final api = widget.api;
    if (api == null) return null;
    final transcriber = ApiTranscriber(api);
    return (wav) => transcriber.transcribe(
          wav,
          language: Localizations.localeOf(context).languageCode,
        );
  }

  @override
  void dispose() {
    _session?.removeListener(_onSession);
    _feed.rewards.removeListener(_onReward);
    _feed.dispose();
    super.dispose();
  }

  void _onReward() {
    final event = _feed.rewards.value;
    if (event != null && mounted) showRewardToast(context, event);
  }

  void _goTo(int tab) => setState(() => _tab = tab);

  Widget _profileTab(SessionController? session) {
    const loading = Center(child: CircularProgressIndicator());
    if (session == null) {
      // Sense backend, com sempre: el perfil local.
      final me = _feed.myId;
      return me == null
          ? loading
          : ProfileScreen(key: ValueKey(me), controller: _feed, userId: me, locale: widget.locale);
    }
    if (session.status == SessionStatus.starting) return loading;
    final me = session.userId;
    if (me == null) return SignedOutScreen(session: session, locale: widget.locale);
    // Ha iniciat sessió però el feed encara és el de convidat: s'està recarregant.
    if (_feed.myId != me) {
      return _feed.loading || _feed.error == null
          ? loading
          : Center(child: TextButton(onPressed: _feed.load, child: Text(context.l10n.retry)));
    }
    return ProfileScreen(
      key: ValueKey(me),
      controller: _feed,
      userId: me,
      locale: widget.locale,
      onSignOut: session.signOut,
      isStaff: session.isStaff,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final session = _session;
    // Primer inici de sessió: cal triar nom d'usuari abans de fer res més.
    if (session != null && session.status == SessionStatus.needsOnboarding) {
      return OnboardingScreen(session: session);
    }
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          MapScreen(
            key: ValueKey(_mapVersion),
            repository: widget.pois,
            incidents: _mapIncidents,
            hours: widget.hours,
            transcribe: _transcribe,
          ),
          FeedScreen(
            controller: _feed,
            onOpenMap: (_) => _goTo(0),
            onOpenMyProfile: () => _goTo(2),
            onReportIncident: _reportFromFeed,
          ),
          ListenableBuilder(
            listenable: Listenable.merge([_feed, if (session != null) session]),
            builder: (context, _) => _profileTab(session),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: Colors.black26,
        indicatorColor: FeedStyle.navIndicator,
        height: 68,
        selectedIndex: _tab,
        onDestinationSelected: _goTo,
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.map_outlined), selectedIcon: const Icon(Icons.map), label: l.navMap),
          NavigationDestination(
              icon: const Icon(Icons.forum_outlined), selectedIcon: const Icon(Icons.forum), label: l.navFeed),
          NavigationDestination(
              icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: l.navProfile),
        ],
      ),
    );
  }
}
