import '../data/api/api_client.dart';
import 'app_localizations.dart';

/// El text d'un error per mostrar a l'usuari, en l'idioma de l'app.
String errorText(Object error, AppLocalizations l) =>
    error is ApiException ? error.localized(l) : l.actionFailed;
