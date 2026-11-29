import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_shell.dart';
import 'core/auth/auth0_auth_service.dart';
import 'core/auth/auth_service.dart';
import 'core/auth/session_controller.dart';
import 'core/config.dart';
import 'core/locale_controller.dart';
import 'data/api/api_client.dart';
import 'data/api/api_incident_repository.dart';
import 'data/api/api_user_poi_store.dart';
import 'data/api/map_incident_adapter.dart';
import 'data/deixalleria_mobil_2026.dart';
import 'data/deixalleries_lleida.dart';
import 'data/hours_repository.dart';
import 'data/incident_repository.dart';
import 'data/overpass_poi_repository.dart';
import 'data/poi_repository.dart';
import 'data/user_poi_repository.dart';
import 'l10n/l10n.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final locale = LocaleController()..load();
  // Totes les dades vénen del backend: el d'API_BASE_URL o, sense, el local de
  // desenvolupament (vegeu AppConfig). L'app no fa servir mai les dades locals
  // ni les d'exemple (LocalIncidentRepository, DemoFeedRepository…: només tests).
  // Amb AUTH0_DOMAIN i AUTH0_CLIENT_ID es pot iniciar sessió; si no, l'app
  // llegeix del backend com a convidat.
  final AuthService? auth = AppConfig.hasAuth0
      ? Auth0AuthService(
          domain: AppConfig.auth0Domain,
          clientId: AppConfig.auth0ClientId,
          audience: AppConfig.auth0Audience,
          scheme: AppConfig.auth0Scheme,
        )
      : null;
  final api = ApiClient(baseUrl: AppConfig.apiBaseUrl, token: auth?.accessToken);
  // El mapa sap qui és l'usuari per SharedPreferences `user_id`: la sessió hi
  // desa l'id del backend (vegeu SessionController.writeMapUserId).
  final session = SessionController(api: api, auth: auth, saveMapUserId: SessionController.writeMapUserId)
    ..start();
  // El mapa i el feed comparteixen el mateix repositori (i la seva memòria cau).
  final incidents = ApiIncidentRepository(api);
  runApp(LleidaCivicApp(
    locale: locale,
    api: api,
    session: session,
    incidents: incidents,
    pois: CombinedPoiRepository(base: OverpassPoiRepository(), userStore: ApiUserPoiStore(api)),
    // El mapa en debug intenta pujar incidències d'exemple: l'adaptador les aparta.
    mapIncidents: MapIncidentAdapter(incidents),
  ));
}

class LleidaCivicApp extends StatelessWidget {
  const LleidaCivicApp({
    super.key,
    required this.locale,
    required this.api,
    required this.incidents,
    required this.pois,
    this.session,
    this.mapIncidents,
  });

  final LocaleController locale;

  /// El client del backend, compartit per tots els repositoris (null = sense
  /// backend, només als tests).
  final ApiClient? api;
  final IncidentRepository incidents;

  /// Els punts del mapa: els d'OpenStreetMap més els contenidors que han
  /// afegit els ciutadans (al backend, a través d'ApiUserPoiStore).
  final PoiRepository pois;

  /// Les incidències del mapa, si no són les del feed (vegeu AppShell).
  final IncidentRepository? mapIncidents;

  /// Qui ha iniciat sessió (null = sense backend).
  final SessionController? session;

  @override
  Widget build(BuildContext context) {
    final app = ListenableBuilder(
      listenable: locale,
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (context) => context.l10n.appTitle,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF388E3C), useMaterial3: true),
        // Idioma: el triat al perfil; si no, el del dispositiu (ca/es/en, la resta en anglès).
        locale: locale.selected,
        supportedLocales: LocaleController.supported,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        localeListResolutionCallback: (deviceLocales, _) => LocaleController.resolve(deviceLocales),
        home: AppShell(
          pois: CombinedPoiRepository(
            base: OverpassPoiRepository(),
            userStore: LocalUserPoiStore(),
            official: [
              for (final d in deixalleriesLleida) d.toPoi(),
              for (final s in deixalleriaMobil2026) s.toPoi(),
            ],
          ),
          incidents: incidents,
          mapIncidents: mapIncidents,
          api: api,
          session: session,
          locale: locale,
          hours: LocalHoursRepository(),
        ),
      ),
    );
    // Per sobre del MaterialApp: així també la veuen les pantalles i els fulls que s'hi obren.
    return session == null ? app : SessionScope(session: session!, child: app);
  }
}
