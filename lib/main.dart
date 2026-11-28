import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'features/feed/feed.dart';

void main() => runApp(const ComunitatLleidaApp());

class ComunitatLleidaApp extends StatelessWidget {
  const ComunitatLleidaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Comunitat Lleida',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const HomeShell(),
    );
  }
}

/// Navegació principal. La pestanya del mapa és provisional fins que
/// s'integri la part del mapa.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Quan hi hagi backend, canviar MockFeedRepository per la implementació real.
  final FeedController _feed = FeedController(MockFeedRepository());
  int _tab = 1;

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          _MapPlaceholder(feed: _feed),
          FeedScreen(
            controller: _feed,
            onOpenMap: (_) => setState(() => _tab = 0),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Mapa'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Barri'),
        ],
      ),
    );
  }
}

/// Substituir pel mapa real. Mentrestant permet simular les accions
/// que vindran del mapa per provar la gamificació.
class _MapPlaceholder extends StatelessWidget {
  const _MapPlaceholder({required this.feed});

  final FeedController feed;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mapa')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Aquí anirà el mapa de Lleida.'),
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final a in [
                    CivicActionType.publicTransport,
                    CivicActionType.recycle,
                    CivicActionType.report,
                  ])
                    OutlinedButton(
                      onPressed: () => feed.registerAction(a),
                      child: Text('Simular: ${a.label.toLowerCase()}'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
