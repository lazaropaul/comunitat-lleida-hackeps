import 'package:flutter/material.dart';

import '../models/incident.dart';
import '../models/poi.dart';

/// Símbols del mapa. Els fan servir tant el mapa com la llegenda, perquè
/// la llegenda sempre coincideixi amb el que es veu.

/// Cercle de color amb la icona de la capa. Vora daurada = afegit per un
/// ciutadà; número vermell = incidències obertes.
class PoiSymbol extends StatelessWidget {
  const PoiSymbol(this.layer, {super.key, this.userAdded = false, this.openIncidents = 0});
  final PoiLayer layer;
  final bool userAdded;
  final int openIncidents;

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: layer.color,
              shape: BoxShape.circle,
              // Sense ombra: amb centenars de punts a la vista, les ombres són
              // el que més costa de pintar al navegador.
              border: Border.all(color: userAdded ? Colors.amber : Colors.white, width: 2),
            ),
            child: Icon(layer.icon, color: Colors.white, size: 18),
          ),
          if (openIncidents > 0)
            Positioned(top: -5, right: -5, child: CountBadge(openIncidents)),
        ],
      );
}

/// Quadrat taronja d'una incidència al carrer.
class IncidentSymbol extends StatelessWidget {
  const IncidentSymbol(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: incidentColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      );
}

/// Punt blau de la ubicació de l'usuari.
class UserLocationSymbol extends StatelessWidget {
  const UserLocationSymbol({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: const Color(0xFF1E88E5),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black38)],
        ),
      );
}

/// Bombolla d'un grup de punts propers (vista de lluny): mostra quants n'hi
/// ha. En tocar-la, el mapa s'apropa i els separa.
class ClusterSymbol extends StatelessWidget {
  const ClusterSymbol(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF263238),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
        ),
        alignment: Alignment.center,
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Text(
              count > 999 ? '999+' : '$count',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ),
        ),
      );
}

class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        alignment: Alignment.center,
        child: Text('$count',
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
      );
}
