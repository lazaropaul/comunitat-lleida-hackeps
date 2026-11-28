import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/poi_repository.dart';
import '../location/location_service.dart';
import '../models/poi.dart';
import 'add_container_sheet.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.repository});
  final PoiRepository repository;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _lleida = LatLng(41.6176, 0.6200);
  static const _minZoomForMarkers = 14.0;

  final _mapController = MapController();
  final Set<PoiLayer> _visible = PoiLayer.values.toSet();

  List<Poi> _pois = [];
  bool _loading = true;
  String? _error;
  double _zoom = 15;
  LatLngBounds? _bounds; // null hasta el primer render del mapa

  final _location = LocationService();
  StreamSubscription<LatLng>? _posSub;
  LatLng? _userPos;
  bool _centerOnNextFix = false;

  @override
  void initState() {
    super.initState();
    _load();
    _initLocation();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  /// Al arrancar solo empieza a seguir al usuario si ya dio permiso antes;
  /// el diálogo de permiso se muestra al pulsar el botón de ubicación.
  Future<void> _initLocation() async {
    if (await _location.ensurePermission(request: false) == LocationStatus.ok) {
      _startTracking();
    }
  }

  void _startTracking() {
    _posSub ??= _location.positions().listen(
      (pos) {
        if (!mounted) return;
        setState(() => _userPos = pos);
        if (_centerOnNextFix) {
          _centerOnNextFix = false;
          _moveTo(pos);
        }
      },
      onError: (_) {
        // Normalmente: el usuario ha apagado el GPS con la app abierta.
        _posSub?.cancel();
        _posSub = null;
        if (mounted) setState(() => _userPos = null);
      },
    );
  }

  void _moveTo(LatLng pos) => _mapController.move(pos, _zoom < 16 ? 16 : _zoom);

  void _snack(String msg, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), action: action));

  /// Pide permiso de ubicación; si falla, explica por qué al usuario.
  Future<bool> _requestLocation() async {
    final status = await _location.ensurePermission();
    if (!mounted) return false;
    if (status == LocationStatus.ok) return true;
    final (msg, canFix) = switch (status) {
      LocationStatus.serviceDisabled => ('La ubicació del dispositiu està desactivada', true),
      LocationStatus.deniedForever => ('Permís d\'ubicació denegat', true),
      _ => ('Cal permís d\'ubicació', false),
    };
    _snack(msg,
        action: canFix
            ? SnackBarAction(label: 'Configuració', onPressed: () => _location.openSettings(status))
            : null);
    return false;
  }

  Future<void> _goToUser() async {
    final pos = _userPos;
    if (pos != null) {
      _moveTo(pos);
      return;
    }
    if (await _requestLocation()) {
      _centerOnNextFix = true;
      _startTracking();
    }
  }

  static const _duplicateRadiusMeters = 10.0;
  static const _distance = Distance();

  /// El contenedor se guarda en la posición GPS del usuario: hay que estar
  /// delante para añadirlo, lo que dificulta inventarse puntos.
  Future<void> _addContainer() async {
    final pos = _userPos;
    if (pos == null) {
      if (await _requestLocation()) {
        _centerOnNextFix = true;
        _startTracking();
        _snack('Buscant la teva ubicació… torna-ho a provar en uns segons');
      }
      return;
    }

    final draft = await showModalBottomSheet<ContainerDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const AddContainerSheet(),
    );
    if (draft == null || !mounted) return;

    final duplicate = _pois.any((p) =>
        p.layer.isContainer &&
        p.fractions.any(draft.fractions.contains) &&
        _distance(p.position, pos) <= _duplicateRadiusMeters);
    if (duplicate) {
      _snack('Ja hi ha un contenidor d\'aquest tipus a menys de 10 m');
      return;
    }

    final now = DateTime.now();
    final tags = {
      'amenity': 'recycling',
      'recycling_type': 'container',
      'source': 'user',
      'created_at': now.toUtc().toIso8601String(),
      ...Poi.tagsForFractions(draft.fractions),
      if (draft.note.isNotEmpty) 'note': draft.note,
    };
    final poi = Poi(
      id: 'user-${now.microsecondsSinceEpoch}',
      layer: Poi.layerFromTags(tags),
      position: pos,
      tags: tags,
    );
    try {
      await widget.repository.add(poi);
    } catch (e) {
      if (mounted) _snack('No s\'ha pogut desar: $e');
      return;
    }
    if (!mounted) return;
    setState(() {
      _pois = [..._pois, poi];
      _visible.add(poi.layer); // que se vea aunque su capa estuviera oculta
    });
    _moveTo(pos);
    _snack('Contenidor afegit. Gràcies! Queda pendent de validació.');
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pois = await widget.repository.fetchAll();
      if (mounted) setState(() => _pois = pois);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Poi> get _visiblePois {
    if (_zoom < _minZoomForMarkers) return const [];
    final bounds = _bounds;
    return _pois
        .where((p) =>
            _visible.contains(p.layer) && (bounds == null || bounds.contains(p.position)))
        .toList();
  }

  int _count(PoiLayer l) => _pois.where((p) => p.layer == l).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lleida'),
        actions: [
          IconButton(
            tooltip: 'Centrar a Lleida',
            icon: const Icon(Icons.location_city),
            onPressed: () => _mapController.move(_lleida, 15),
          ),
          IconButton(
            tooltip: 'Capes',
            icon: const Icon(Icons.layers),
            onPressed: _openLayerSheet,
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _lleida,
              initialZoom: _zoom,
              minZoom: 12,
              maxZoom: 19,
              onPositionChanged: (camera, _) {
                // Repinta los marcadores al mover/hacer zoom.
                setState(() {
                  _zoom = camera.zoom;
                  _bounds = camera.visibleBounds;
                });
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'cat.lleida.civic',
              ),
              MarkerLayer(
                markers: [for (final p in _visiblePois) _marker(p)],
              ),
              if (_userPos != null)
                MarkerLayer(markers: [_userMarker(_userPos!)]),
              const RichAttributionWidget(
                attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
              ),
            ],
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_zoom < _minZoomForMarkers && !_loading)
            const _Hint('Fes zoom per veure contenidors i parades'),
          if (_error != null)
            _Hint('Error carregant dades', action: TextButton(onPressed: _load, child: const Text('Reintentar'))),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'add',
            tooltip: 'Afegir contenidor',
            onPressed: _addContainer,
            child: const Icon(Icons.add_location_alt),
          ),
          const SizedBox(height: 12),
          FloatingActionButton(
            heroTag: 'me',
            tooltip: 'La meva ubicació',
            onPressed: _goToUser,
            child: Icon(_userPos != null ? Icons.my_location : Icons.location_searching),
          ),
        ],
      ),
    );
  }

  Marker _userMarker(LatLng pos) => Marker(
        point: pos,
        width: 22,
        height: 22,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E88E5),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black38)],
          ),
        ),
      );

  Marker _marker(Poi p) => Marker(
        point: p.position,
        width: 32,
        height: 32,
        child: GestureDetector(
          onTap: () => _openPoiSheet(p),
          child: Container(
            decoration: BoxDecoration(
              color: p.layer.color,
              shape: BoxShape.circle,
              // Vora daurada = afegit per un ciutadà, pendent de validació.
              border: Border.all(color: p.isUserAdded ? Colors.amber : Colors.white, width: 2),
              boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
            ),
            child: Icon(p.layer.icon, color: Colors.white, size: 18),
          ),
        ),
      );

  void _openPoiSheet(Poi p) {
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(p.layer.icon, color: p.layer.color),
              const SizedBox(width: 8),
              Expanded(child: Text(p.title, style: Theme.of(context).textTheme.titleLarge)),
            ]),
            const SizedBox(height: 4),
            Text(p.layer.label),
            if (p.isUserAdded) ...[
              const SizedBox(height: 8),
              const Chip(
                avatar: Icon(Icons.person_pin_circle, size: 18),
                label: Text('Afegit per un ciutadà · pendent de validació'),
              ),
              if (p.tags['note'] != null) Text(p.tags['note']!),
            ],
            if (p.fractions.length > 1)
              Text('Accepta: ${p.fractions.map((f) => f.label).join(', ')}'),
            if (p.tags['opening_hours'] != null) Text('Horari: ${p.tags['opening_hours']}'),
            if (p.tags['route_ref'] != null) Text('Línies: ${p.tags['route_ref']}'),
            if (p.tags['operator'] != null) Text('Operador: ${p.tags['operator']}'),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.report_outlined),
              label: const Text('Reportar incidència'),
              onPressed: () {
                Navigator.pop(context);
                // TODO: flujo de incidencias (pendiente del backend).
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Incidències: properament')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openLayerSheet() {
    showModalBottomSheet(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setSheet) => ListView(
          shrinkWrap: true,
          children: [
            for (final l in PoiLayer.values)
              CheckboxListTile(
                value: _visible.contains(l),
                secondary: Icon(l.icon, color: l.color),
                title: Text(l.label),
                subtitle: Text('${_count(l)}'),
                onChanged: (on) {
                  setState(() {
                    if (on ?? false) {
                      _visible.add(l);
                    } else {
                      _visible.remove(l);
                    }
                  });
                  setSheet(() {});
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text, {this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Positioned(
        top: 12,
        left: 12,
        right: 12,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(children: [Expanded(child: Text(text)), if (action != null) action!]),
          ),
        ),
      );
}
