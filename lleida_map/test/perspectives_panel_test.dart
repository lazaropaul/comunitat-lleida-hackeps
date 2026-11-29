import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lleida_civic/features/feed/data/mock_perspectives.dart';
import 'package:lleida_civic/features/feed/feed.dart';
import 'package:lleida_civic/features/feed/widgets/perspectives_panel.dart';
import 'package:lleida_civic/l10n/l10n.dart';
import 'package:lleida_civic/models/incident.dart';

const aiComment = 'La IA diu que de nit fa por passar-hi.';

const aiResult = Perspectives(
  aiGenerated: true,
  items: [
    PerspectiveImpact(profile: CitizenProfile.nightWoman, score: -2, comment: aiComment),
    PerspectiveImpact(profile: CitizenProfile.elderly, score: -1, comment: 'Costa veure els graons.'),
    PerspectiveImpact(profile: CitizenProfile.neighbour, score: -1, comment: 'El carrer sembla abandonat.'),
    PerspectiveImpact(profile: CitizenProfile.shopkeeper, score: 0, comment: 'Poc canvi.'),
    PerspectiveImpact(profile: CitizenProfile.youth, score: 1, comment: 'Hi queden igualment.'),
  ],
);

Widget app(Widget child) => MaterialApp(
      locale: const Locale('ca'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  final mock = mockPerspectives(IncidentType.enllumenat);
  final mockComment = mock.first.comment;

  testWidgets('loads the AI perspectives only when opened, and says so', (tester) async {
    var calls = 0;
    final pending = Completer<Perspectives>();
    await tester.pumpWidget(app(PerspectivesPanel(
      impacts: mock,
      load: () {
        calls++;
        return pending.future;
      },
    )));
    expect(calls, 0); // not for every post in the feed

    await tester.tap(find.text('Com afecta a cadascú'));
    await tester.pump();
    expect(calls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(mockComment), findsNothing);

    pending.complete(aiResult);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(aiComment), findsOneWidget);
    expect(find.text('Generat amb IA'), findsOneWidget);
    expect(find.text("Perjudica 3 perfils i n'afavoreix 1"), findsOneWidget);

    // Closing and opening again doesn't ask again.
    await tester.tap(find.text('Com afecta a cadascú'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Com afecta a cadascú'));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('the fixed texts have no AI hint', (tester) async {
    await tester.pumpWidget(app(PerspectivesPanel(
      impacts: mock,
      load: () async => Perspectives(items: mock),
    )));
    await tester.tap(find.text('Com afecta a cadascú'));
    await tester.pumpAndSettle();
    expect(find.text(mockComment), findsOneWidget);
    expect(find.text('Generat amb IA'), findsNothing);
  });

  testWidgets('if the request fails, the fixed texts stay, and it retries later', (tester) async {
    var calls = 0;
    await tester.pumpWidget(app(PerspectivesPanel(
      impacts: mock,
      load: () async {
        calls++;
        if (calls == 1) throw Exception('offline');
        return aiResult;
      },
    )));
    await tester.tap(find.text('Com afecta a cadascú'));
    await tester.pumpAndSettle();
    expect(find.text(mockComment), findsOneWidget);
    expect(find.text('Generat amb IA'), findsNothing);

    await tester.tap(find.text('Com afecta a cadascú')); // close
    await tester.pumpAndSettle();
    await tester.tap(find.text('Com afecta a cadascú')); // open again
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text(aiComment), findsOneWidget);
  });

  testWidgets('without a loader it shows the given texts', (tester) async {
    await tester.pumpWidget(app(PerspectivesPanel(impacts: mock)));
    await tester.tap(find.text('Com afecta a cadascú'));
    await tester.pumpAndSettle();
    expect(find.text(mockComment), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  group('with the backend (no perspectives until they load)', () {
    testWidgets('the closed header is neutral until the real ones arrive', (tester) async {
      final pending = Completer<Perspectives>();
      await tester.pumpWidget(app(PerspectivesPanel(impacts: const [], load: () => pending.future)));
      expect(find.text('Com afecta a cadascú'), findsOneWidget);
      expect(find.text('Toca per veure-ho'), findsOneWidget);
      expect(find.textContaining('Perjudica'), findsNothing);

      await tester.tap(find.text('Com afecta a cadascú'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Toca per veure-ho'), findsOneWidget);

      pending.complete(aiResult);
      await tester.pumpAndSettle();
      expect(find.text('Toca per veure-ho'), findsNothing);
      expect(find.text("Perjudica 3 perfils i n'afavoreix 1"), findsOneWidget);
      expect(find.text(aiComment), findsOneWidget);
    });

    testWidgets('if the request fails, nothing is invented and it retries later', (tester) async {
      var calls = 0;
      await tester.pumpWidget(app(PerspectivesPanel(
        impacts: const [],
        load: () async {
          calls++;
          if (calls == 1) throw Exception('offline');
          return aiResult;
        },
      )));
      await tester.tap(find.text('Com afecta a cadascú'));
      await tester.pumpAndSettle();
      expect(find.text('Toca per veure-ho'), findsOneWidget);
      expect(find.text(mockComment), findsNothing);
      expect(find.text('Ara no es poden carregar. Torna-ho a provar més tard.'), findsOneWidget);

      await tester.tap(find.text('Com afecta a cadascú')); // close
      await tester.pumpAndSettle();
      await tester.tap(find.text('Com afecta a cadascú')); // open again
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text(aiComment), findsOneWidget);
    });

    testWidgets('nothing to show and nothing to ask: no panel', (tester) async {
      await tester.pumpWidget(app(const PerspectivesPanel(impacts: [])));
      expect(find.text('Com afecta a cadascú'), findsNothing);
    });
  });
}
