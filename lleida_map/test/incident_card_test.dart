import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/l10n/l10n.dart';
import 'package:lleida_civic/models/incident.dart';
import 'package:lleida_civic/screens/incident_card.dart';

void main() {
  testWidgets('vote buttons read "Sí, ho he vist" / "No, no ho he vist" and fit a phone',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final votes = <Vote>[];
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ca'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: IncidentCard(
            incident: Incident(
              id: 'inc-1',
              type: IncidentType.contenidorPle,
              position: const LatLng(41.6, 0.6),
              createdAt: DateTime(2026, 11, 29),
              authorId: 'u-other',
            ),
            isMine: false,
            myVote: null,
            onVote: votes.add,
            onDelete: () {},
          ),
        ),
      ),
    ));

    expect(find.text('Sí, ho he vist'), findsOneWidget);
    expect(find.text('No, no ho he vist'), findsOneWidget);
    expect(tester.takeException(), isNull); // sense desbordaments a 360 px

    await tester.tap(find.text('Sí, ho he vist'));
    await tester.tap(find.text('No, no ho he vist'));
    expect(votes, [Vote.suport, Vote.noSuport]);
  });
}
