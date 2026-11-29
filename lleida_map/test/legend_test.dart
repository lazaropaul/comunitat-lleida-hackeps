import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lleida_civic/l10n/l10n.dart';
import 'package:lleida_civic/models/poi.dart';
import 'package:lleida_civic/screens/legend_sheet.dart';
import 'package:lleida_civic/screens/map_symbols.dart';

void main() {
  testWidgets('legend shows one symbol per layer and fits a phone screen', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(const Locale('ca')));

    expect(find.text('Llegenda'), findsOneWidget);
    for (final layer in PoiLayer.values) {
      expect(
        find.byWidgetPredicate((w) => w is PoiSymbol && w.layer == layer && !w.userAdded &&
            w.openIncidents == 0),
        findsOneWidget,
        reason: layer.name,
      );
    }
    expect(find.byType(IncidentSymbol), findsOneWidget);
    expect(find.byType(UserLocationSymbol), findsOneWidget);
    expect(find.byType(CountBadge), findsOneWidget);
    expect(find.byType(ClusterSymbol), findsOneWidget);
    expect(tester.takeException(), isNull); // sense desbordaments a 400 px
  });

  testWidgets('the legend follows the app language', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(const Locale('en')));
    expect(find.text('Legend'), findsOneWidget);
    expect(find.text('Blue container: paper and cardboard'), findsOneWidget);

    await tester.pumpWidget(_app(const Locale('es')));
    await tester.pumpAndSettle();
    expect(find.text('Leyenda'), findsOneWidget);
    expect(find.text('Contenedor azul: papel y cartón'), findsOneWidget);
  });
}

Widget _app(Locale locale) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: LegendSheet()),
    );
