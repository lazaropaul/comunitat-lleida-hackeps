import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../l10n/l10n.dart';
import '../feed_style.dart';
import '../models/barri_flow.dart';
import '../state/feed_controller.dart';

/// Pestanya "Barris" del panell: creua el barri de qui reporta amb el barri
/// on reporta, per veure per on es mou la gent i on cal posar més premis o reptes.
class AdminFlowsView extends StatefulWidget {
  const AdminFlowsView({super.key, required this.controller});

  final FeedController controller;

  @override
  State<AdminFlowsView> createState() => _AdminFlowsViewState();
}

class _AdminFlowsViewState extends State<AdminFlowsView> with AutomaticKeepAliveClientMixin {
  FlowStats? _stats;
  String? _selected;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final stats = await widget.controller.barriFlows();
    if (mounted) setState(() => _stats = stats);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = context.l10n;
    final theme = Theme.of(context);
    final stats = _stats;
    if (stats == null) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(l.adminFlowsTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(l.adminFlowsSubtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 340,
              child: _FlowMap(
                stats: stats,
                selected: _selected,
                onSelect: (b) => setState(() => _selected = _selected == b ? null : b),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _selected == null
              ? Text(l.adminFlowsTapHint, style: theme.textTheme.bodySmall)
              : _SelectedBarri(stats: stats, barri: _selected!),
          const SizedBox(height: 24),
          Text(l.adminMatrixTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l.adminMatrixHint, style: theme.textTheme.bodySmall),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: FeedStyle.card(radius: 20),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: _Matrix(stats: stats, selected: _selected),
            ),
          ),
          const SizedBox(height: 24),
          Text(l.adminLowTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l.adminLowSubtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => Column(
              children: [
                for (final b in stats.leastReported().take(3))
                  _BoostTile(controller: widget.controller, stats: stats, barri: b),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(l.adminDemoData, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
        ],
      ),
    );
  }
}

/// Mapa amb un cercle per barri (mida = reports rebuts) i una línia per cada
/// recorregut entre barris (gruix = reports).
class _FlowMap extends StatelessWidget {
  const _FlowMap({required this.stats, required this.selected, required this.onSelect});

  final FlowStats stats;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final names = Barris.names;
    final maxIn = names.map(stats.reportsIn).fold(1, math.max);
    final maxFlow = [
      for (final a in names)
        for (final b in names)
          if (a != b) stats.count(a, b),
    ].fold(1, math.max);

    final lines = <Polyline>[];
    for (final from in names) {
      for (final to in names) {
        final n = stats.count(from, to);
        if (from == to || n == 0) continue;
        final active = selected == null || selected == from;
        lines.add(Polyline(
          points: _arc(Barris.centres[from]!, Barris.centres[to]!),
          strokeWidth: 1.5 + 9 * n / maxFlow,
          color: (selected == from ? FeedStyle.accent : FeedStyle.brand).withAlpha(active ? 200 : 35),
          strokeCap: StrokeCap.round,
        ));
      }
    }

    return FlutterMap(
      options: const MapOptions(
        initialCenter: LatLng(41.6165, 0.6290),
        initialZoom: 13.4,
        interactionOptions: InteractionOptions(flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'cat.lleida.civic',
          // Mapa apagat perquè destaquin les dades.
          tileBuilder: (context, tile, _) => ColorFiltered(
            colorFilter: const ColorFilter.matrix([
              0.25, 0.25, 0.25, 0, 120, //
              0.25, 0.25, 0.25, 0, 122, //
              0.25, 0.25, 0.25, 0, 118, //
              0, 0, 0, 1, 0, //
            ]),
            child: tile,
          ),
        ),
        PolylineLayer(polylines: lines),
        MarkerLayer(
          markers: [
            for (final b in names)
              Marker(
                point: Barris.centres[b]!,
                width: 110,
                height: 90,
                child: GestureDetector(
                  onTap: () => onSelect(b),
                  child: _Node(
                    name: b,
                    count: stats.reportsIn(b),
                    size: 18 + 34 * math.sqrt(stats.reportsIn(b) / maxIn),
                    selected: selected == b,
                    dimmed: selected != null && selected != b && stats.count(selected!, b) == 0,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Corba suau entre dos barris (així A→B i B→A no se superposen).
  static List<LatLng> _arc(LatLng a, LatLng b) {
    final mid = LatLng((a.latitude + b.latitude) / 2, (a.longitude + b.longitude) / 2);
    final dx = b.longitude - a.longitude;
    final dy = b.latitude - a.latitude;
    final control = LatLng(mid.latitude - dx * 0.18, mid.longitude + dy * 0.18);
    final points = <LatLng>[];
    for (var i = 0; i <= 16; i++) {
      final t = i / 16;
      final u = 1 - t;
      points.add(LatLng(
        u * u * a.latitude + 2 * u * t * control.latitude + t * t * b.latitude,
        u * u * a.longitude + 2 * u * t * control.longitude + t * t * b.longitude,
      ));
    }
    return points;
  }
}

class _Node extends StatelessWidget {
  const _Node({
    required this.name,
    required this.count,
    required this.size,
    required this.selected,
    required this.dimmed,
  });

  final String name;
  final int count;
  final double size;
  final bool selected;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final color = selected ? FeedStyle.accent : FeedStyle.brandDark;
    return Opacity(
      opacity: dimmed ? 0.45 : 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withAlpha(selected ? 255 : 220),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: FeedStyle.shadow(),
            ),
            child: Text('$count',
                style: TextStyle(
                  color: selected ? FeedStyle.onAccent : Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                )),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: Colors.white.withAlpha(230), borderRadius: BorderRadius.circular(8)),
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: FeedStyle.ink)),
          ),
        ],
      ),
    );
  }
}

class _SelectedBarri extends StatelessWidget {
  const _SelectedBarri({required this.stats, required this.barri});

  final FlowStats stats;
  final String barri;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final total = stats.reportsBy(barri);
    final dest = stats.destinations(barri).take(3);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: FeedStyle.card(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(barri, style: theme.textTheme.titleMedium),
          Text(l.adminLocalShare((stats.localShare(barri) * 100).round()), style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          Text(l.adminFlowsFrom(barri), style: theme.textTheme.labelLarge),
          for (final e in dest)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  SizedBox(width: 120, child: Text(e.key, overflow: TextOverflow.ellipsis)),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : e.value / total,
                        minHeight: 8,
                        color: FeedStyle.accent,
                        backgroundColor: FeedStyle.tint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${e.value}', style: theme.textTheme.labelMedium),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Taula creuada: files = on viu qui reporta, columnes = on reporta.
class _Matrix extends StatelessWidget {
  const _Matrix({required this.stats, required this.selected});

  final FlowStats stats;
  final String? selected;

  static String _short(String b) => switch (b) {
        'Centre Històric' => 'Centre',
        'Secà de Sant Pere' => 'Secà',
        'Universitat' => 'Univ.',
        _ => b,
      };

  @override
  Widget build(BuildContext context) {
    final names = Barris.names;
    final max = math.max(stats.max, 1);
    const cell = 50.0;
    const label = TextStyle(fontSize: 11, fontWeight: FontWeight.w700);

    Widget box(String from, String to) {
      final n = stats.count(from, to);
      final t = n / max;
      return Container(
        width: cell - 4,
        height: 30,
        margin: const EdgeInsets.all(2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: n == 0 ? const Color(0xFFF1F2EF) : Color.lerp(FeedStyle.tint, FeedStyle.brandDark, math.sqrt(t)),
          borderRadius: BorderRadius.circular(6),
          border: from == to ? Border.all(color: FeedStyle.accent, width: 1.5) : null,
        ),
        child: Text(n == 0 ? '·' : '$n',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: math.sqrt(t) > 0.55 ? Colors.white : FeedStyle.ink,
            )),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const SizedBox(width: 78),
            for (final to in names)
              SizedBox(width: cell, child: Center(child: Text(_short(to), style: label, maxLines: 1))),
          ],
        ),
        const SizedBox(height: 4),
        for (final from in names)
          Container(
            decoration: BoxDecoration(
              color: from == selected ? FeedStyle.accent.withAlpha(50) : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                SizedBox(width: 78, child: Text(_short(from), style: label)),
                for (final to in names) box(from, to),
              ],
            ),
          ),
      ],
    );
  }
}

class _BoostTile extends StatelessWidget {
  const _BoostTile({required this.controller, required this.stats, required this.barri});

  final FeedController controller;
  final FlowStats stats;
  final String barri;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final done = controller.boostedBarris[barri] ?? const <BarriBoost>{};

    Widget button(BarriBoost boost, IconData icon, String text) {
      const padding = EdgeInsets.symmetric(horizontal: 14, vertical: 10);
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: done.contains(boost)
            ? FilledButton.icon(
                style: FilledButton.styleFrom(padding: padding),
                onPressed: null,
                icon: const Icon(Icons.check, size: 18),
                label: Text(text),
              )
            : OutlinedButton.icon(
                style: OutlinedButton.styleFrom(padding: padding),
                onPressed: () {
                  controller.boostBarri(barri, boost);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.adminBoosted(barri))));
                },
                icon: Icon(icon, size: 18),
                label: Text(text),
              ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: FeedStyle.card(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(barri, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              Text(l.adminReportsIn(stats.reportsIn(barri)), style: theme.textTheme.labelMedium),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            runSpacing: 6,
            children: [
              button(BarriBoost.rewards, Icons.storefront_outlined, l.adminAddReward),
              button(BarriBoost.challenge, Icons.flag_outlined, l.adminAddChallenge),
            ],
          ),
        ],
      ),
    );
  }
}
