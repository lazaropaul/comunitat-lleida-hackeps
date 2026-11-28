import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Identificador anónimo y estable de este dispositivo.
/// Provisional hasta tener cuentas de usuario en el backend: sirve para saber
/// qué incidencias son mías y a cuáles he dado apoyo.
class UserIdentity {
  static const _key = 'user_id';

  static Future<String> load() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_key);
    if (existing != null) return existing;
    final rnd = Random.secure();
    final id = 'u-${List.generate(16, (_) => rnd.nextInt(16).toRadixString(16)).join()}';
    await prefs.setString(_key, id);
    return id;
  }
}
