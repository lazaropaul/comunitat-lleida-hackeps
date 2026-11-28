import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_shell.dart';
import 'core/locale_controller.dart';
import 'data/incident_repository.dart';
import 'data/overpass_poi_repository.dart';
import 'data/user_poi_repository.dart';
import 'l10n/l10n.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final locale = LocaleController()..load();
  runApp(LleidaCivicApp(locale: locale));
}

class LleidaCivicApp extends StatelessWidget {
  const LleidaCivicApp({super.key, required this.locale});

  final LocaleController locale;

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
        // Cambiar aquí por el repositorio del backend cuando esté listo.
        home: AppShell(
          pois: CombinedPoiRepository(
            base: OverpassPoiRepository(),
            userStore: LocalUserPoiStore(),
          ),
          incidents: LocalIncidentRepository(),
          locale: locale,
        ),
      ),
    );
  }
}
