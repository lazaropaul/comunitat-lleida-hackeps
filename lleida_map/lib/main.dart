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
import 'data/deixalleria_mobil_2026.dart';
import 'data/deixalleries_lleida.dart';
import 'data/hours_repository.dart';
import 'data/incident_repository.dart';
import 'data/overpass_poi_repository.dart';
import 'data/user_poi_repository.dart';
import 'l10n/l10n.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final locale = LocaleController()..load();
  // Amb AUTH0_DOMAIN i AUTH0_CLIENT_ID es pot iniciar sessió; si no, l'app
  // llegeix del backend com a convidat (o funciona en local sense API_BASE_URL).
  final AuthService? auth = AppConfig.useApi && AppConfig.hasAuth0
      ? Auth0AuthService(
          domain: AppConfig.auth0Domain,
          clientId: AppConfig.auth0ClientId,
          audience: AppConfig.auth0Audience,
          scheme: AppConfig.auth0Scheme,
        )
      : null;
  // Amb API_BASE_URL, les dades són al backend; si no, al dispositiu.
  final api = AppConfig.useApi ? ApiClient(baseUrl: AppConfig.apiBaseUrl, token: auth?.accessToken) : null;
  final session = api == null ? null : (SessionController(api: api, auth: auth)..start());
  runApp(LleidaCivicApp(
    locale: locale,
    api: api,
    session: session,
    incidents: api != null ? ApiIncidentRepository(api) : LocalIncidentRepository(),
    // El mapa es queda amb les seves dades al dispositiu, com el va deixar qui el va fer.
    mapIncidents: api != null ? LocalIncidentRepository() : null,
  ));
}

class LleidaCivicApp extends StatelessWidget {
  const LleidaCivicApp({
    super.key,
    required this.locale,
    required this.api,
    required this.incidents,
    this.session,
    this.mapIncidents,
  });

  final LocaleController locale;

  /// El client del backend, compartit per tots els repositoris (null = sense backend).
  final ApiClient? api;
  final IncidentRepository incidents;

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
