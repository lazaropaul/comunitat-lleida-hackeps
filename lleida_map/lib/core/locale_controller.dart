import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Idioma de l'app.
///
/// - Si l'usuari n'ha triat un al selector, es fa servir aquest.
/// - Si no, el del mòbil o navegador: català, castellà o anglès.
/// - Si el del dispositiu és un altre idioma, anglès.
/// - Si no se'n pot saber cap, català.
class LocaleController extends ChangeNotifier {
  static const supported = [Locale('ca'), Locale('es'), Locale('en')];
  static const fallback = Locale('en');
  static const byDefault = Locale('ca');
  static const _prefsKey = 'app_locale';

  Locale? _selected;

  /// Idioma triat a mà, o null si se segueix el del dispositiu.
  Locale? get selected => _selected;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_prefsKey);
    _selected = code == null ? null : Locale(code);
    notifyListeners();
  }

  Future<void> select(Locale? locale) async {
    _selected = locale;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (locale == null) {
      await prefs.remove(_prefsKey);
    } else {
      await prefs.setString(_prefsKey, locale.languageCode);
    }
  }

  static Locale resolve(List<Locale>? deviceLocales) {
    if (deviceLocales == null || deviceLocales.isEmpty) return byDefault;
    final code = deviceLocales.first.languageCode;
    if (code.isEmpty || code == 'und') return byDefault;
    for (final l in supported) {
      if (l.languageCode == code) return l;
    }
    return fallback;
  }
}
