import 'package:flutter/material.dart';

import '../models/poi.dart';

/// Lo que el usuario rellena al añadir un contenedor.
class ContainerDraft {
  const ContainerDraft(this.fractions, this.note);
  final Set<PoiLayer> fractions;
  final String note;
}

/// Formulario para añadir un contenedor en la ubicación actual del usuario.
/// Devuelve un [ContainerDraft] con Navigator.pop, o null si se cancela.
class AddContainerSheet extends StatefulWidget {
  const AddContainerSheet({super.key, this.atChosenPoint = false});

  /// true si el punt s'ha triat al mapa (no és la ubicació de l'usuari).
  final bool atChosenPoint;

  @override
  State<AddContainerSheet> createState() => _AddContainerSheetState();
}

class _AddContainerSheetState extends State<AddContainerSheet> {
  static const _options = [
    PoiLayer.envasos,
    PoiLayer.paper,
    PoiLayer.vidre,
    PoiLayer.organica,
    PoiLayer.rebuig,
  ];

  final _selected = <PoiLayer>{};
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Deja sitio al teclado cuando se escribe la indicación.
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Afegir contenidor', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text('${widget.atChosenPoint ? 'Es desarà al punt que has triat al mapa.' : 'Es desarà a la teva ubicació actual.'} '
              'Si és una illa de contenidors, marca totes les fraccions.'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final l in _options)
                FilterChip(
                  avatar: Icon(l.icon, color: l.color, size: 18),
                  label: Text(l.label),
                  selected: _selected.contains(l),
                  onSelected: (on) => setState(() => on ? _selected.add(l) : _selected.remove(l)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Indicacions (opcional)',
              hintText: 'Ex.: davant del número 12',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            icon: const Icon(Icons.add_location_alt),
            label: const Text('Afegir'),
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.pop(context, ContainerDraft({..._selected}, _note.text.trim())),
          ),
        ],
      ),
    );
  }
}
