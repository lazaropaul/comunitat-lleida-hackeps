import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_shell.dart';
import 'core/config.dart';
import 'core/locale_controller.dart';
import 'data/api/api_client.dart';
import 'data/api/api_incident_repository.dart';
import 'data/incident_repository.dart';
import 'data/overpass_poi_repository.dart';
import 'data/user_poi_repository.dart';
import 'l10n/l10n.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final locale = LocaleController()..load();
  // Amb API_BASE_URL, les dades són al backend; si no, al dispositiu.
  final api = AppConfig.useApi ? ApiClient(baseUrl: AppConfig.apiBaseUrl) : null;
  runApp(LleidaCivicApp(
    locale: locale,
    api: api,
    incidents: api != null ? ApiIncidentRepository(api) : LocalIncidentRepository(),
  ));
}

class LleidaCivicApp extends StatelessWidget {
  const LleidaCivicApp({super.key, required this.locale, required this.api, required this.incidents});

  final LocaleController locale;

  /// El client del backend, compartit per tots els repositoris (null = sense backend).
  final ApiClient? api;
  final IncidentRepository incidents;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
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
          ),
          incidents: incidents,
          api: api,
          locale: locale,
        ),
      ),
    );
  }
}
