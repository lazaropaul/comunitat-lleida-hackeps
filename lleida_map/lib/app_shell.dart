import 'package:flutter/material.dart';

import 'core/locale_controller.dart';
import 'data/api/api_client.dart';
import 'data/api/api_gamification_repository.dart';
import 'data/incident_repository.dart';
import 'data/poi_repository.dart';
import 'data/user_identity.dart';
import 'features/feed/feed.dart';
import 'l10n/l10n.dart';
import 'features/feed/screens/report_from_feed.dart';
import 'screens/map_screen.dart';

/// Navegació principal: Mapa · Comunitat (feed) · Perfil.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.pois,
    required this.incidents,
    required this.locale,
    this.api,
  });

  final PoiRepository pois;
  final IncidentRepository incidents;
  final LocaleController locale;

  /// El client del backend (null = l'app funciona sense backend, amb dades d'exemple).
  final ApiClient? api;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final FeedController _feed;
  late final IncidentRepository _mapIncidents;
  int _tab = 1;

  /// Canvia quan es reporta des del feed, perquè el mapa torni a llegir
  /// les incidències (els punts d'interès queden en memòria cau).
  int _mapVersion = 0;

  @override
  void initState() {
    super.initState();
    _feed = FeedController(
      DemoFeedRepository(incidents: widget.incidents, userId: UserIdentity.load()),
      // Amb backend, els punts, rànquings i premis els calcula el servidor.
      game: widget.api != null ? ApiGamificationRepository(widget.api!) : null,
    );
    // El mapa reporta i confirma a través d'aquest embolcall: així suma punts.
    _mapIncidents = GamifiedIncidentRepository(widget.incidents, onAction: _feed.onMapAction);
    _feed.rewards.addListener(_onReward);
    _feed.loadSettings();
    _feed.load();
    _feed.steps.start();
  }

  Future<void> _reportFromFeed() async {
    final me = _feed.myId;
    if (me == null) return;
    final incident = await reportIncidentFromFeed(context, incidents: _mapIncidents, userId: me);
    if (incident != null && mounted) setState(() => _mapVersion++);
  }

  @override
  void dispose() {
    _feed.rewards.removeListener(_onReward);
    _feed.dispose();
    super.dispose();
  }

  void _onReward() {
    final event = _feed.rewards.value;
    if (event != null && mounted) showRewardToast(context, event);
  }

  void _goTo(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          MapScreen(
            key: ValueKey(_mapVersion),
            repository: widget.pois,
            incidents: _mapIncidents,
          ),
          FeedScreen(
            controller: _feed,
            onOpenMap: (_) => _goTo(0),
            onOpenMyProfile: () => _goTo(2),
            onReportIncident: _reportFromFeed,
          ),
          ListenableBuilder(
            listenable: _feed,
            builder: (context, _) => _feed.myId == null
                ? const Center(child: CircularProgressIndicator())
                : ProfileScreen(
                    key: ValueKey(_feed.myId),
                    controller: _feed,
                    userId: _feed.myId!,
                    locale: widget.locale,
                  ),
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
