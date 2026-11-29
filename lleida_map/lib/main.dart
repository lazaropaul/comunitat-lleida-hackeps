import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_shell.dart';
import 'core/config.dart';
import 'core/locale_controller.dart';
import 'data/api/api_client.dart';
import 'data/api/api_incident_repository.dart';
import 'data/deixalleria_mobil_2026.dart';
import 'data/deixalleries_lleida.dart';
import 'data/incident_repository.dart';
import 'data/overpass_poi_repository.dart';
import 'data/user_poi_repository.dart';
import 'l10n/l10n.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final locale = LocaleController()..load();
  runApp(LleidaCivicApp(locale: locale, incidents: _incidentRepository()));
}

/// Amb API_BASE_URL, les incidències són al backend; si no, al dispositiu.
IncidentRepository _incidentRepository() => AppConfig.useApi
    ? ApiIncidentRepository(ApiClient(baseUrl: AppConfig.apiBaseUrl))
    : LocalIncidentRepository();

class LleidaCivicApp extends StatelessWidget {
  const LleidaCivicApp({super.key, required this.locale, required this.incidents});

  final LocaleController locale;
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
            official: [
              for (final d in deixalleriesLleida) d.toPoi(),
              for (final s in deixalleriaMobil2026) s.toPoi(),
            ],
          ),
          incidents: incidents,
          locale: locale,
        ),
      ),
    );
  }
}
