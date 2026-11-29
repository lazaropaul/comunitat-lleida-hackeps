import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../l10n/map_labels.dart';
import '../models/poi.dart';
import 'map_symbols.dart';

/// Llegenda dels símbols del mapa.
class LegendSheet extends StatelessWidget {
  const LegendSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 4),
          child: Text(title, style: theme.textTheme.titleSmall),
        );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.mapLegend, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(l.legendIntro),
            section(l.legendPoints),
            for (final layer in PoiLayer.values) _Row(symbol: PoiSymbol(layer), text: layer.legend(l)),
            section(l.legendMarks),
            _Row(symbol: const ClusterSymbol(24), text: l.legendCluster),
            _Row(symbol: const PoiSymbol(PoiLayer.vidre, userAdded: true), text: l.legendUserAdded),
            _Row(symbol: const PoiSymbol(PoiLayer.envasos, openIncidents: 2), text: l.legendIncidentCount),
            _Row(symbol: const IncidentSymbol(Icons.warning_amber), text: l.legendStreetIncident),
            _Row(
              symbol: const SizedBox(width: 32, child: Center(child: UserLocationSymbol())),
              text: l.legendYou,
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.symbol, required this.text});
  final Widget symbol;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          SizedBox(width: 44, child: Center(child: symbol)),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ]),
      );
}
