import 'package:flutter/material.dart';

import '../models/poi.dart';
import 'map_symbols.dart';

/// Explicació de cada capa, per a la llegenda.
const _layerDescriptions = {
  PoiLayer.busStop: 'Parada d\'autobús',
  PoiLayer.botigaAlimentacio: 'Comerç local d\'alimentació: forns, fruiteries, carnisseries…',
  PoiLayer.botigaRoba: 'Comerç local de roba, calçat i complements',
  PoiLayer.botigaElectro: 'Comerç local d\'electrodomèstics, electrònica i telefonia',
  PoiLayer.botigaBellesa: 'Perruqueries, estètica, perfumeria i drogueria',
  PoiLayer.botigaAltres: 'Altres botigues de proximitat (ferreteries, floristeries…)',
  PoiLayer.envasos: 'Contenidor groc: envasos de plàstic, llaunes i brics',
  PoiLayer.paper: 'Contenidor blau: paper i cartró',
  PoiLayer.vidre: 'Contenidor verd: vidre',
  PoiLayer.organica: 'Contenidor marró: restes de menjar (orgànica)',
  PoiLayer.rebuig: 'Contenidor gris: rebuig',
  PoiLayer.illa: 'Illa de contenidors: diverses fraccions juntes',
  PoiLayer.deixalleria: 'Deixalleria fixa, amb horari d\'obertura',
  PoiLayer.deixalleriaMobil: 'Parada de la deixalleria mòbil (un dia al mes)',
  PoiLayer.altres: 'Altres punts de reciclatge (roba, oli, piles…)',
};

/// Llegenda dels símbols del mapa.
class LegendSheet extends StatelessWidget {
  const LegendSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
            Text('Llegenda', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('De lluny, els punts propers s\'agrupen en una bombolla amb el número. '
                'Toca\'n un per veure\'n '
                'els detalls. Pots amagar tipus de punts des del botó de capes.'),
            section('Punts del mapa'),
            for (final layer in PoiLayer.values)
              _Row(symbol: PoiSymbol(layer), text: _layerDescriptions[layer] ?? layer.label),
            section('Marques'),
            const _Row(
              symbol: ClusterSymbol(24),
              text: 'Grup de punts propers: el número diu quants n\'hi ha. Toca\'l o fes zoom '
                  'per separar-los',
            ),
            const _Row(
              symbol: PoiSymbol(PoiLayer.vidre, userAdded: true),
              text: 'Vora daurada: contenidor afegit per un ciutadà, pendent de validació',
            ),
            const _Row(
              symbol: PoiSymbol(PoiLayer.envasos, openIncidents: 2),
              text: 'Número vermell: incidències obertes en aquell punt',
            ),
            const _Row(
              symbol: IncidentSymbol(Icons.warning_amber),
              text: 'Quadrat taronja: incidència al carrer. La icona indica el tipus '
                  '(forat, enllumenat, abocament…)',
            ),
            const _Row(
              symbol: SizedBox(width: 32, child: Center(child: UserLocationSymbol())),
              text: 'La teva ubicació',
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
