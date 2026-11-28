import 'package:flutter/material.dart';

import 'core/locale_controller.dart';
import 'data/incident_repository.dart';
import 'data/poi_repository.dart';
import 'data/user_identity.dart';
import 'features/feed/feed.dart';
import 'l10n/l10n.dart';
import 'screens/map_screen.dart';

/// Navegació principal: Mapa · Barri (feed) · Perfil.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.pois,
    required this.incidents,
    required this.locale,
  });

  final PoiRepository pois;
  final IncidentRepository incidents;
  final LocaleController locale;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final FeedController _feed;
  late final IncidentRepository _mapIncidents;
  int _tab = 1;

  @override
  void initState() {
    super.initState();
    _feed = FeedController(
      DemoFeedRepository(incidents: widget.incidents, userId: UserIdentity.load()),
    );
    // El mapa reporta i confirma a través d'aquest embolcall: així suma punts.
    _mapIncidents = GamifiedIncidentRepository(widget.incidents, onAction: _feed.onMapAction);
    _feed.rewards.addListener(_onReward);
    _feed.load();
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
            repository: widget.pois,
            incidents: _mapIncidents,
          ),
          FeedScreen(
            controller: _feed,
            onOpenMap: (_) => _goTo(0),
            onOpenMyProfile: () => _goTo(2),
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
