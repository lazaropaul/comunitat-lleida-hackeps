import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/walk_savings.dart';

/// Compta els passos amb el sensor del mòbil.
///
/// El sensor dona els passos acumulats des que es va encendre el mòbil.
/// Guardem el valor del principi del dia per saber els d'avui, i un historial
/// per dia per sumar el mes. Al web i a l'escriptori no hi ha sensor:
/// es mostren dades d'exemple.
class StepTracker extends ChangeNotifier {
  StepTracker({Stream<int>? source, DateTime Function()? clock, this.onMilestone})
      : _source = source,
        _clock = clock ?? DateTime.now;

  final Stream<int>? _source;
  final DateTime Function() _clock;

  /// Cada [milestoneSteps] passos en un dia es crida (per sumar punts).
  final Future<void> Function()? onMilestone;
  static const milestoneSteps = 2000;

  /// Passos d'exemple quan no hi ha sensor (web, escriptori).
  static const demoToday = 6240;
  static const demoMonth = 128400;

  int today = 0;
  int month = 0;

  /// true si els passos venen del sensor; false si són d'exemple.
  bool live = false;
  bool permissionDenied = false;

  StreamSubscription<int>? _sub;

  WalkSavings get todaySavings => WalkSavings(today);
  WalkSavings get monthSavings => WalkSavings(month);

  static const _kDay = 'steps_day';
  static const _kBase = 'steps_base';
  static const _kOffset = 'steps_offset';
  static const _kAwarded = 'steps_awarded';
  static const _kHistory = 'steps_history';

  static bool get _hasSensor =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> start() async {
    var source = _source;
    if (source == null) {
      if (!_hasSensor) {
        _showDemo();
        return;
      }
      final permission =
          defaultTargetPlatform == TargetPlatform.android ? Permission.activityRecognition : Permission.sensors;
      if (!(await permission.request()).isGranted) {
        permissionDenied = true;
        _showDemo();
        return;
      }
      source = Pedometer.stepCountStream.map((e) => e.steps);
    }

    final prefs = await SharedPreferences.getInstance();
    _loadHistory(prefs);
    _sub = source.listen(
      (steps) => _onSteps(prefs, steps),
      onError: (_) => _showDemo(),
    );
  }

  void _showDemo() {
    live = false;
    today = demoToday;
    month = demoMonth;
    notifyListeners();
  }

  String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, int> _history = {};

  void _loadHistory(SharedPreferences prefs) {
    final raw = prefs.getString(_kHistory);
    _history = raw == null ? {} : (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
  }

  Future<void> _onSteps(SharedPreferences prefs, int cumulative) async {
    final now = _clock();
    final day = _dayKey(now);

    if (prefs.getString(_kDay) != day) {
      // Dia nou: el comptador del sensor d'ara és el zero d'avui.
      await prefs.setString(_kDay, day);
      await prefs.setInt(_kBase, cumulative);
      await prefs.setInt(_kOffset, 0);
      await prefs.setInt(_kAwarded, 0);
    }

    var base = prefs.getInt(_kBase) ?? cumulative;
    if (cumulative < base) {
      // El mòbil s'ha reiniciat: el sensor torna a zero, guardem el que portàvem.
      await prefs.setInt(_kOffset, _history[day] ?? 0);
      base = 0;
      await prefs.setInt(_kBase, 0);
    }

    live = true;
    today = (prefs.getInt(_kOffset) ?? 0) + cumulative - base;
    _history[day] = today;
    await prefs.setString(_kHistory, jsonEncode(_history));

    final prefix = day.substring(0, 7);
    month = _history.entries.where((e) => e.key.startsWith(prefix)).fold(0, (sum, e) => sum + e.value);
    notifyListeners();

    final reached = today ~/ milestoneSteps;
    final awarded = prefs.getInt(_kAwarded) ?? 0;
    if (reached > awarded) {
      await prefs.setInt(_kAwarded, reached);
      for (var i = awarded; i < reached; i++) {
        await onMilestone?.call();
      }
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
