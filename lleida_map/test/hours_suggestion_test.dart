import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lleida_civic/data/hours_repository.dart';
import 'package:lleida_civic/l10n/l10n.dart';
import 'package:lleida_civic/models/opening_hours.dart';
import 'package:lleida_civic/screens/hours_editor_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final hours = OpeningHours({
    1: [const TimeRange(540, 810), const TimeRange(990, 1200)],
    6: [TimeRange.hours(10, 14)],
  });

  test('opening hours survive the JSON round trip', () {
    final back = OpeningHours.fromJson(hours.toJson());
    expect(back.describe(), hours.describe());
    expect(back.describe(), 'Dl 9:00–13:30, 16:30–20:00 · Ds 10:00–14:00');
  });

  test('suggestions are stored and the latest one per shop wins', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalHoursRepository();
    await repo.add(HoursSuggestion(
        poiId: 'osm-node-1', hours: hours, authorId: 'u-a', createdAt: DateTime(2026, 11, 1)));
    final newer = OpeningHours({5: [TimeRange.hours(8, 15)]});
    await repo.add(HoursSuggestion(
        poiId: 'osm-node-1', hours: newer, authorId: 'u-b', createdAt: DateTime(2026, 11, 20)));
    await repo.add(HoursSuggestion(
        poiId: 'osm-node-2', hours: hours, authorId: 'u-a', createdAt: DateTime(2026, 11, 5)));

    final latest = HoursSuggestion.latestByPoi(await LocalHoursRepository().fetchAll());
    expect(latest.keys, unorderedEquals(['osm-node-1', 'osm-node-2']));
    expect(latest['osm-node-1']!.authorId, 'u-b');
    expect(latest['osm-node-1']!.hours.describe(), 'Dv 8:00–15:00');
  });

  testWidgets('editor starts from typical hours, closes a day and saves', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    OpeningHours? saved;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ca'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              saved = await showModalBottomSheet<OpeningHours>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const HoursEditorSheet(placeName: 'Forn de prova'),
              );
            },
            child: const Text('obrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('obrir'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull); // cap desbordament a 400 px

    // Tanca el dissabte (6è interruptor) i desa.
    await tester.ensureVisible(find.byType(Switch).at(5));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).at(5));
    await tester.pump();
    await tester.ensureVisible(find.text('Desar horari'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desar horari'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.describe(), 'Dl–Dv 9:00–13:30, 16:30–20:00');
  });
}
