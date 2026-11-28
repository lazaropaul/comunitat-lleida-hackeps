import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/deixalleries_lleida.dart';
import '../data/demo_incidents.dart';
import '../data/incident_repository.dart';
import '../data/poi_repository.dart';
import '../data/user_identity.dart';
import '../location/location_service.dart';
import '../models/incident.dart';
import '../models/opening_hours.dart';
import '../models/poi.dart';
import 'add_container_sheet.dart';
import 'incident_card.dart';
import 'report_incident_sheet.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.repository, required this.incidents});
  final PoiRepository repository;
  final IncidentRepository incidents;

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

  List<Incident> _incidents = [];
  bool _showIncidents = true;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _load();
    _loadIncidents();
    _initLocation();
    UserIdentity.load().then((id) {
      if (mounted) setState(() => _userId = id);
    });
  }

  /// authorId vacío = reportada antes de tener identidad; en el almacén
  /// local solo puede ser de este dispositivo.
  bool _isMine(Incident i) => i.authorId.isEmpty || i.authorId == _userId;

  /// Vota la incidencia de otro. Pulsar el mismo voto otra vez lo retira;
  /// pulsar el contrario lo cambia.
  Future<void> _vote(Incident i, Vote vote) async {
    final me = _userId;
    if (me == null || _isMine(i)) return;
    final newVote = i.voteOf(me) == vote ? null : vote;
    try {
      final updated = await widget.incidents.setVote(i.id, me, newVote);
      if (!mounted) return;
      setState(() => _incidents = [for (final x in _incidents) x.id == updated.id ? updated : x]);
      _snack(switch (newVote) {
        Vote.suport => 'Gràcies pel teu suport!',
        Vote.noSuport => 'Has indicat que no hi dones suport',
        null => 'Has retirat el teu vot',
      });
    } catch (e) {
      if (mounted) _snack('No s\'ha pogut desar: $e');
    }
  }

  /// Pide confirmación y borra. Devuelve true si se ha borrado.
  Future<bool> _deleteIncident(Incident i) async {
    if (!_isMine(i)) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Esborrar la incidència?'),
        content: Text([
          if (i.supportCount + i.rejectCount > 0)
            'Té vots d\'altres persones (${i.supportCount} a favor, ${i.rejectCount} en contra).',
          'Això no es pot desfer.',
        ].join(' ')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel·lar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Esborrar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return false;
    try {
      await widget.incidents.delete(i.id);
    } catch (e) {
      if (mounted) _snack('No s\'ha pogut esborrar: $e');
      return false;
    }
    if (!mounted) return false;
    setState(() => _incidents = _incidents.where((x) => x.id != i.id).toList());
    _snack('Incidència esborrada');
    return true;
  }

  Widget _incidentCard(Incident i, {required VoidCallback onChanged, VoidCallback? onDeleted}) =>
      IncidentCard(
        incident: i,
        isMine: _isMine(i),
        myVote: i.voteOf(_userId),
        onVote: _userId == null
            ? null
            : (vote) async {
                await _vote(i, vote);
                onChanged();
              },
        onDelete: () async {
          if (await _deleteIncident(i)) (onDeleted ?? onChanged)();
        },
      );

  Future<void> _loadIncidents() async {
    try {
      await DemoIncidents.seedIfNeeded(widget.incidents); // solo en debug
      final list = await widget.incidents.fetchAll();
      if (mounted) setState(() => _incidents = list);
    } catch (_) {
      if (mounted) _snack('No s\'han pogut carregar les incidències');
    }
  }

  List<Incident> _openIncidentsFor(Poi p) =>
      _incidents.where((i) => i.isOpen && i.poiId == p.id).toList();

  /// Incidencias en la calle (sin contenedor/parada) visibles en pantalla.
  List<Incident> get _visibleStreetIncidents {
    if (!_showIncidents || _zoom < _minZoomForMarkers) return const [];
    final bounds = _bounds;
    return _incidents
        .where((i) =>
            i.isOpen && i.poiId == null && (bounds == null || bounds.contains(i.position)))
        .toList();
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

  /// Posición GPS actual, o null (tras pedir permiso y avisar) si aún no hay.
  Future<LatLng?> _currentPosition() async {
    final pos = _userPos;
    if (pos != null) return pos;
    if (await _requestLocation()) {
      _centerOnNextFix = true;
      _startTracking();
      _snack('Buscant la teva ubicació… torna-ho a provar en uns segons');
    }
    return null;
  }

  void _openAddMenu() {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add_location_alt),
              title: const Text('Afegir contenidor'),
              subtitle: const Text('A la teva ubicació actual'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addContainer();
              },
            ),
            ListTile(
              leading: const Icon(Icons.report_outlined, color: incidentColor),
              title: const Text('Reportar incidència aquí'),
              subtitle: const Text(
                  'A la teva ubicació. Per triar un altre lloc, mantén premut el mapa.'),
              onTap: () {
                Navigator.pop(sheetContext);
                _reportIncident(null);
              },
            ),
          ],
        ),
      ),
    );
  }

  static const _streetDuplicateRadiusMeters = 20.0;

  /// Reporta sobre [poi], o en la calle si es null: en el punto [at] elegido
  /// en el mapa o, si no hay, en la posición GPS del usuario.
  /// Sin límite de distancia: se puede reportar desde cualquier lugar.
  Future<void> _reportIncident(Poi? poi, {LatLng? at}) async {
    final position = poi?.position ?? at ?? await _currentPosition();
    if (position == null || !mounted) return;

    final target = poi == null
        ? IncidentTarget.street
        : poi.layer == PoiLayer.busStop
            ? IncidentTarget.busStop
            : IncidentTarget.container;
    final draft = await showModalBottomSheet<IncidentDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReportIncidentSheet(
        target: target,
        placeName: poi?.title ?? (at != null ? 'Al punt triat al mapa' : null),
      ),
    );
    if (draft == null || !mounted) return;

    final existing = _incidents
        .where((i) =>
            i.isOpen &&
            i.type == draft.type &&
            (poi != null
                ? i.poiId == poi.id
                : i.poiId == null &&
                    _distance(i.position, position) <= _streetDuplicateRadiusMeters))
        .firstOrNull;
    if (existing != null) {
      // En lugar de duplicarla, se ofrece apoyar la que ya existe.
      final canSupport = !_isMine(existing) && existing.voteOf(_userId) != Vote.suport;
      _snack(
        canSupport
            ? 'Ja està reportada. Pots donar-hi suport.'
            : 'Aquesta incidència ja està reportada. Gràcies!',
        action: canSupport
            ? SnackBarAction(
                label: 'Hi dono suport', onPressed: () => _vote(existing, Vote.suport))
            : null,
      );
      return;
    }

    final now = DateTime.now();
    final incident = Incident(
      id: 'inc-${now.microsecondsSinceEpoch}',
      type: draft.type,
      position: position,
      createdAt: now,
      poiId: poi?.id,
      description: draft.description,
      authorId: _userId ?? '',
      photo: draft.photo,
    );
    try {
      await widget.incidents.add(incident);
    } catch (e) {
      if (mounted) _snack('No s\'ha pogut desar: $e');
      return;
    }
    if (!mounted) return;
    setState(() {
      _incidents = [..._incidents, incident];
      _showIncidents = true;
    });
    _snack('Incidència reportada. Gràcies!');
  }

  /// El contenedor se guarda en la posición GPS del usuario: hay que estar
  /// delante para añadirlo, lo que dificulta inventarse puntos.
  Future<void> _addContainer() async {
    final pos = await _currentPosition();
    if (pos == null || !mounted) return;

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
              // Mantener pulsado (o clic largo) = incidencia en ese punto.
              onLongPress: (_, point) => _reportIncident(null, at: point),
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
                markers: [
                  for (final p in _visiblePois)
                    _marker(p, _showIncidents ? _openIncidentsFor(p).length : 0),
                ],
              ),
              MarkerLayer(
                markers: [for (final i in _visibleStreetIncidents) _incidentMarker(i)],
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
            tooltip: 'Afegir contenidor o incidència',
            onPressed: _openAddMenu,
            child: const Icon(Icons.add),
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

  /// [openIncidents] > 0 muestra un número rojo encima del marcador.
  Marker _marker(Poi p, int openIncidents) => Marker(
        point: p.position,
        width: 32,
        height: 32,
        child: GestureDetector(
          onTap: () => _openPoiSheet(p),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: p.layer.color,
                  shape: BoxShape.circle,
                  // Vora daurada = afegit per un ciutadà, pendent de validació.
                  border: Border.all(color: p.isUserAdded ? Colors.amber : Colors.white, width: 2),
                  boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
                ),
                child: Icon(p.layer.icon, color: Colors.white, size: 18),
              ),
              if (openIncidents > 0)
                Positioned(top: -5, right: -5, child: _CountBadge(openIncidents)),
            ],
          ),
        ),
      );

  Marker _incidentMarker(Incident i) => Marker(
        point: i.position,
        width: 32,
        height: 32,
        child: GestureDetector(
          onTap: () => _openIncidentSheet(i),
          child: Container(
            decoration: BoxDecoration(
              color: incidentColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
            ),
            child: Icon(i.type.icon, color: Colors.white, size: 18),
          ),
        ),
      );

  void _openIncidentSheet(Incident incident) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(builder: (sheetContext, setSheet) {
        // Releer: tras apoyar, la incidencia de la lista ya es otra instancia.
        final i = _incidents.firstWhere((x) => x.id == incident.id, orElse: () => incident);
        return _SheetBody(children: [
          _incidentCard(
            i,
            onChanged: () {
              if (sheetContext.mounted) setSheet(() {});
            },
            onDeleted: () {
              if (sheetContext.mounted) Navigator.pop(sheetContext);
            },
          ),
        ]);
      }),
    );
  }

  void _openPoiSheet(Poi p) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(builder: (sheetContext, setSheet) {
        void refresh() {
          if (sheetContext.mounted) setSheet(() {});
        }

        final open = _openIncidentsFor(p);
        return _SheetBody(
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
            if (officialHoursFor(p.id) case final hours?) ...[
              const SizedBox(height: 8),
              _OpenStatus(hours),
            ],
            if (p.tags['addr:full'] != null) Text(p.tags['addr:full']!),
            if (p.tags['opening_hours'] != null) Text('Horari: ${p.tags['opening_hours']}'),
            if (p.tags['phone'] != null) Text('Telèfon: ${p.tags['phone']}'),
            if (p.tags['source'] case final source? when source != 'user')
              Text('Font: $source', style: Theme.of(context).textTheme.bodySmall),
            if (p.tags['route_ref'] != null) Text('Línies: ${p.tags['route_ref']}'),
            if (p.tags['operator'] != null) Text('Operador: ${p.tags['operator']}'),
            if (open.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Incidències obertes (${open.length})',
                  style: Theme.of(context).textTheme.titleSmall),
              for (final i in open) _incidentCard(i, onChanged: refresh),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.report_outlined),
              label: const Text('Reportar incidència'),
              onPressed: () {
                Navigator.pop(sheetContext);
                _reportIncident(p);
              },
            ),
          ],
        );
      }),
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
            const Divider(),
            CheckboxListTile(
              value: _showIncidents,
              secondary: const Icon(Icons.report_outlined, color: incidentColor),
              title: const Text('Incidències'),
              subtitle: Text('${_incidents.where((i) => i.isOpen).length} obertes'),
              onChanged: (on) {
                setState(() => _showIncidents = on ?? false);
                setSheet(() {});
              },
            ),
            if (kDebugMode)
              ListTile(
                leading: const Icon(Icons.science_outlined),
                title: Text(_incidents.any((i) => i.isDemo)
                    ? 'Treure les incidències d\'exemple'
                    : 'Carregar incidències d\'exemple'),
                subtitle: const Text('Només en mode desenvolupament'),
                onTap: () async {
                  final hasDemo = _incidents.any((i) => i.isDemo);
                  await (hasDemo
                      ? DemoIncidents.removeAll(widget.incidents)
                      : DemoIncidents.seed(widget.incidents));
                  await _loadIncidents();
                  if (context.mounted) setSheet(() {});
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Contenido de ficha inferior con scroll, para fichas con fotos o muchas
/// incidencias.
class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      );
}

/// "Obert ara · tanca a les 20:00" en verd, o "Tancat · obre…" en vermell.
class _OpenStatus extends StatelessWidget {
  const _OpenStatus(this.hours);
  final OpeningHours hours;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final open = hours.isOpenAt(now);
    final color = open ? const Color(0xFF2E7D32) : const Color(0xFFC62828);
    return Row(children: [
      Icon(open ? Icons.schedule : Icons.do_not_disturb_on_outlined, color: color, size: 18),
      const SizedBox(width: 6),
      Expanded(
        child: Text(hours.statusAt(now),
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      ),
    ]);
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);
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
