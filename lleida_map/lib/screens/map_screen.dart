import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:latlong2/latlong.dart';

import '../core/auth/login_prompt.dart';
import '../core/auth/session_controller.dart';
import '../data/association_members.dart';
import '../data/deixalleria_mobil_2026.dart';
import '../data/deixalleries_lleida.dart';
import '../data/demo_incidents.dart';
import '../data/hours_repository.dart';
import '../data/incident_repository.dart';
import '../data/poi_repository.dart';
import '../data/user_identity.dart';
import '../location/location_service.dart';
import '../models/catalan_dates.dart';
import '../models/incident.dart';
import '../models/opening_hours.dart';
import '../models/poi.dart';
import 'add_container_sheet.dart';
import 'hours_editor_sheet.dart';
import 'incident_card.dart';
import 'legend_sheet.dart';
import 'map_symbols.dart';
import 'report_incident_sheet.dart';
import 'voice_dictation_button.dart' show Transcribe;

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.repository,
    required this.incidents,
    required this.hours,
    this.demoData = true,
    this.transcribe,
  });
  final PoiRepository repository;
  final IncidentRepository incidents;
  final HoursRepository hours;

  /// Incidències d'exemple (només en local i en debug). Amb backend, mai:
  /// es pujarien incidències falses a la base de dades real.
  final bool demoData;

  /// Dictat per veu de la descripció (Gemini, via backend). Null = sense micròfon.
  final Transcribe? transcribe;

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
  static const _initialZoom = 15.0;

  final _location = LocationService();
  StreamSubscription<LatLng>? _posSub;
  LatLng? _userPos;
  bool _centerOnNextFix = false;

  List<Incident> _incidents = [];
  bool _showIncidents = true;
  String? _userId;

  /// Horaris aportats pels usuaris: l'últim de cada comerç.
  Map<String, HoursSuggestion> _userHours = {};

  /// Socis de les associacions de comerciants i filtre "Només associats".
  AssociationDirectory _associations = AssociationDirectory.empty;
  bool _onlyMembers = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadIncidents();
    AssociationDirectory.load().then((d) {
      if (mounted) setState(() => _associations = d);
    });
    widget.hours.fetchAll().then((all) {
      if (mounted) setState(() => _userHours = HoursSuggestion.latestByPoi(all));
    }, onError: (_) {});
    _initLocation();
    UserIdentity.load().then((id) {
      if (mounted) setState(() => _userId = id);
    });
  }

  /// La sessió (només n'hi ha amb backend).
  SessionController? get _session => SessionScope.maybeOf(context, listen: false);

  /// Qui és l'usuari: amb backend, el de la sessió (null si és convidat);
  /// sense backend, l'identificador anònim del dispositiu.
  String? get _me => _session != null ? _session!.userId : _userId;

  bool _isMine(Incident i) {
    // authorId buit = guardada al dispositiu abans de tenir identitat.
    if (i.authorId.isEmpty) return _session == null;
    final me = _me;
    return me != null && i.authorId == me;
  }

  /// Vota la incidencia de otro. Pulsar el mismo voto otra vez lo retira;
  /// pulsar el contrario lo cambia.
  Future<void> _vote(Incident i, Vote vote) async {
    if (!ensureSignedIn(context)) return;
    final me = _me;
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
        myVote: i.voteOf(_me),
        onVote: _me == null && _session == null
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
      if (widget.demoData) await DemoIncidents.seedIfNeeded(widget.incidents); // només debug
      final list = await widget.incidents.fetchAll();
      if (mounted) setState(() => _incidents = list);
    } catch (_) {
      if (mounted) _snack('No s\'han pogut carregar les incidències');
    }
  }

  List<Incident> _openIncidentsFor(Poi p) =>
      _incidents.where((i) => i.isOpen && i.poiId == p.id).toList();

  /// Incidències al carrer (sense contenidor ni parada). No cal filtrar per
  /// la pantalla: MarkerLayer ja no dibuixa els que queden fora.
  List<Incident> get _streetIncidents =>
      _incidents.where((i) => i.isOpen && i.poiId == null).toList();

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

  void _moveTo(LatLng pos) {
    final zoom = _mapController.camera.zoom;
    _mapController.move(pos, zoom < 16 ? 16 : zoom);
  }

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
              subtitle: const Text('A la teva ubicació'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addContainer();
              },
            ),
            ListTile(
              leading: const Icon(Icons.report_outlined, color: incidentColor),
              title: const Text('Reportar incidència'),
              subtitle: const Text('A la teva ubicació'),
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

  /// Menú en mantenir premut el mapa: què fer en aquell punt.
  void _openPointMenu(LatLng point) {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add_location_alt),
              title: const Text('Afegir contenidor aquí'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addContainer(at: point);
              },
            ),
            ListTile(
              leading: const Icon(Icons.report_outlined, color: incidentColor),
              title: const Text('Reportar incidència aquí'),
              onTap: () {
                Navigator.pop(sheetContext);
                _reportIncident(null, at: point);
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
    if (!ensureSignedIn(context)) return;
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
        transcribe: widget.transcribe,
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
      final canSupport = !_isMine(existing) && existing.voteOf(_me) != Vote.suport;
      _snack(
        canSupport
            ? 'Ja està reportada. L\'has vist tu també?'
            : 'Aquesta incidència ja està reportada. Gràcies!',
        action: canSupport
            ? SnackBarAction(label: 'Sí, ho he vist', onPressed: () => _vote(existing, Vote.suport))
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
      authorId: _me ?? '',
      photo: draft.photo,
    );
    final Incident saved;
    try {
      // El backend hi posa el seu id i l'adreça de la foto.
      saved = await widget.incidents.add(incident);
    } catch (e) {
      if (mounted) _snack('No s\'ha pogut desar: $e');
      return;
    }
    if (!mounted) return;
    setState(() {
      _incidents = [..._incidents, saved];
      _showIncidents = true;
    });
    _snack('Incidència reportada. Gràcies!');
  }

  /// Afegeix un contenidor al punt [at] triat al mapa o, si és null, a la
  /// posició GPS de l'usuari. Es desa d'on ve la posició perquè el backend
  /// pugui donar més confiança als afegits in situ.
  Future<void> _addContainer({LatLng? at}) async {
    final pos = at ?? await _currentPosition();
    if (pos == null || !mounted) return;

    final draft = await showModalBottomSheet<ContainerDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddContainerSheet(atChosenPoint: at != null),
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
      'position_source': at != null ? 'map' : 'gps',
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

  // Marcadors dels punts, agrupats de lluny en una bombolla amb el número.
  // La llista es guarda i només es refà quan canvien les dades o les capes:
  // si es refés en cada moviment del mapa, l'agrupador ho recalcularia tot.
  Object? _poiMarkersKey;
  List<Marker> _poiMarkers = const [];

  List<Marker> get _clusteredPoiMarkers {
    final key = Object.hash(
      identityHashCode(_pois),
      identityHashCode(_incidents),
      _showIncidents,
      Object.hashAllUnordered(_visible),
      _onlyMembers,
      identityHashCode(_associations),
    );
    if (key != _poiMarkersKey) {
      _poiMarkersKey = key;
      _poiMarkers = [
        for (final p in _pois)
          if (_visible.contains(p.layer) && _passesMemberFilter(p))
            _marker(p, _showIncidents ? _openIncidentsFor(p).length : 0),
      ];
    }
    return _poiMarkers;
  }

  /// Amb "Només comerços associats", les botigues no sòcies s'amaguen.
  /// La resta de punts (contenidors, parades…) no hi tenen res a veure.
  bool _passesMemberFilter(Poi p) =>
      !_onlyMembers || !p.layer.isShop || _associations.associationFor(p) != null;

  int _count(PoiLayer l) =>
      _pois.where((p) => p.layer == l && _passesMemberFilter(p)).length;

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
          IconButton(
            tooltip: 'Llegenda',
            icon: const Icon(Icons.help_outline),
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => const LegendSheet(),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _lleida,
              initialZoom: _initialZoom,
              minZoom: 12,
              maxZoom: 19,
              // Mantenir premut (o clic llarg): afegir contenidor o incidència
              // en aquell punt, sense haver-hi de ser.
              onLongPress: (_, point) => _openPointMenu(point),
              // Rendiment: no hi ha onPositionChanged amb setState. Abans es
              // reconstruïa tota la pantalla a cada fotograma en moure el mapa;
              // ara cada capa llegeix la càmera ella sola (MapCamera.of).
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'cat.lleida.civic',
              ),
              MarkerClusterLayerWidget(
                options: MarkerClusterLayerOptions(
                  markers: _clusteredPoiMarkers,
                  maxClusterRadius: 60,
                  size: const Size(44, 44),
                  // A partir d'aquest zoom (carrer) ja es veuen tots els punts.
                  disableClusteringAtZoom: 17,
                  showPolygon: false,
                  centerMarkerOnClick: false,
                  markerChildBehavior: true, // el toc obre la fitxa del punt
                  // Animacions més curtes (per defecte 500 ms): menys feina
                  // mentre es fa zoom amb molts punts.
                  animationsOptions: const AnimationsOptions(
                    zoom: Duration(milliseconds: 200),
                    fitBound: Duration(milliseconds: 300),
                    centerMarker: Duration(milliseconds: 200),
                    spiderfy: Duration(milliseconds: 200),
                  ),
                  builder: (context, markers) => ClusterSymbol(markers.length),
                ),
              ),
              // Només aquesta capa es refà en moure el mapa, i és petita.
              Builder(builder: (context) {
                final camera = MapCamera.of(context);
                if (!_showIncidents || camera.zoom < _minZoomForMarkers) {
                  return const SizedBox.shrink();
                }
                return MarkerLayer(
                  markers: [for (final i in _streetIncidents) _incidentMarker(i)],
                );
              }),
              if (_userPos != null) MarkerLayer(markers: [_userMarker(_userPos!)]),
              const RichAttributionWidget(
                attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
              ),
            ],
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            _Hint('Error carregant dades',
                action: TextButton(onPressed: _load, child: const Text('Reintentar'))),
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
        child: const UserLocationSymbol(),
      );

  /// [openIncidents] > 0 muestra un número rojo encima del marcador.
  Marker _marker(Poi p, int openIncidents) => Marker(
        point: p.position,
        width: 32,
        height: 32,
        child: GestureDetector(
          onTap: () => _openPoiSheet(p),
          child: PoiSymbol(p.layer, userAdded: p.isUserAdded, openIncidents: openIncidents),
        ),
      );

  Marker _incidentMarker(Incident i) => Marker(
        point: i.position,
        width: 32,
        height: 32,
        child: GestureDetector(
          onTap: () => _openIncidentSheet(i),
          child: IncidentSymbol(i.type.icon),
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

  /// Horari estructurat (per a "Obert ara"), per ordre de prioritat:
  /// l'oficial de l'Ajuntament, l'aportat per un usuari i el d'OpenStreetMap.
  OpeningHours? _hoursFor(Poi p) =>
      officialHoursFor(p.id) ??
      _userHours[p.id]?.hours ??
      OpeningHours.parseOsm(p.tags['opening_hours'] ?? '');

  /// Text de l'horari per a la fitxa, amb la mateixa prioritat.
  String? _hoursText(Poi p) {
    final raw = p.tags['opening_hours'];
    if (officialHoursFor(p.id) != null) return raw;
    if (_userHours[p.id] case final s?) return s.hours.describe();
    if (raw == null) return null;
    return OpeningHours.parseOsm(raw)?.describe() ?? raw;
  }

  Future<void> _editHours(Poi p) async {
    final hours = await showModalBottomSheet<OpeningHours>(
      context: context,
      isScrollControlled: true,
      builder: (_) => HoursEditorSheet(placeName: p.title, initial: _hoursFor(p)),
    );
    if (hours == null || !mounted) return;
    final suggestion = HoursSuggestion(
      poiId: p.id,
      hours: hours,
      authorId: _me ?? '',
      createdAt: DateTime.now(),
    );
    try {
      await widget.hours.add(suggestion);
    } catch (e) {
      if (mounted) _snack('No s\'ha pogut desar: $e');
      return;
    }
    if (!mounted) return;
    setState(() => _userHours = {..._userHours, p.id: suggestion});
    _snack('Gràcies! Horari desat. Queda pendent de validació.');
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
            if (p.shopType case final type?) Text(type),
            if (_associations.associationFor(p) case final a?)
              Chip(
                avatar: const Icon(Icons.verified, size: 18, color: Color(0xFF2E7D32)),
                label: Text('Soci de: ${a.name}'),
              ),
            if (p.tags['website'] case final web?) Text(web),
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
            if (_hoursFor(p) case final hours?) ...[
              const SizedBox(height: 8),
              _OpenStatus(hours),
            ],
            if (mobileStopFor(p.id) case final stop?) ...[
              const SizedBox(height: 8),
              _MobileStatus(stop),
              if (stop.approximate)
                Text('Ubicació aproximada', style: Theme.of(context).textTheme.bodySmall),
            ],
            if (p.tags['addr:full'] != null) Text(p.tags['addr:full']!),
            if (_hoursText(p) case final text?)
              Text('Horari: $text')
            else if (p.layer.isShop)
              Text('Horari no disponible', style: Theme.of(context).textTheme.bodySmall),
            if (officialHoursFor(p.id) == null && _userHours.containsKey(p.id))
              Text('Horari aportat per un ciutadà · pendent de validació',
                  style: Theme.of(context).textTheme.bodySmall),
            if (p.layer.isShop)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.edit_calendar),
                  label: Text(_hoursFor(p) == null ? 'Afegir horari' : 'Corregir horari'),
                  onPressed: () async {
                    await _editHours(p);
                    refresh();
                  },
                ),
              ),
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
            if (!p.layer.isShop) ...[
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
            SwitchListTile(
              secondary: const Icon(Icons.verified_outlined),
              title: const Text('Només comerços associats'),
              subtitle: Text(_associations.isEmpty
                  ? 'Encara no hi ha cap llista de socis carregada'
                  : 'Socis de: ${_associations.associations.map((a) => a.name).join(', ')}'),
              value: _onlyMembers,
              onChanged: (on) {
                setState(() => _onlyMembers = on);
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
            if (kDebugMode && widget.demoData)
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

/// Estat de la deixalleria mòbil en aquesta parada i les properes dates.
class _MobileStatus extends StatelessWidget {
  const _MobileStatus(this.stop);
  final MobileStop stop;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final here = stop.isHereAt(now);
    final color = here ? const Color(0xFF2E7D32) : const Color(0xFFC2185B);
    final upcoming = stop.dates.where((d) => !d.isBefore(DateTime(now.year, now.month, now.day)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(here ? Icons.local_shipping : Icons.event, color: color, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Text(stop.statusAt(now),
                style: TextStyle(color: color, fontWeight: FontWeight.w600)),
          ),
        ]),
        if (upcoming.length > 1) ...[
          const SizedBox(height: 4),
          Text('Properes dates ${MobileStop.year}: '
              '${upcoming.take(4).map(catalanDayMonth).join(', ')}'),
        ],
      ],
    );
  }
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
        child:
            Text(hours.statusAt(now), style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      ),
    ]);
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
