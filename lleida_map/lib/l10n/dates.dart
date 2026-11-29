import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../models/catalan_dates.dart';
import 'app_localizations.dart';

/// Els textos en català, per a qui no té context (models i tests).
AppLocalizations get catalanL10n => lookupAppLocalizations(const Locale('ca'));

/// Dies i dates en l'idioma de l'app. En català, amb les nostres regles
/// ("1 d'abril"); en castellà i anglès, les d'intl.
String weekdayName(int weekday, AppLocalizations l) => l.localeName == 'ca'
    ? catalanWeekday(weekday)
    // L'1 de gener de 2024 va ser dilluns.
    : DateFormat.EEEE(l.localeName).format(DateTime(2024, 1, weekday));

/// "3 de desembre", "3 de diciembre", "December 3".
String dayMonth(DateTime d, AppLocalizations l) =>
    l.localeName == 'ca' ? catalanDayMonth(d) : DateFormat.MMMMd(l.localeName).format(d);

/// "dijous 3 de desembre", "jueves, 3 de diciembre", "Thursday, December 3".
String fullDate(DateTime d, AppLocalizations l) =>
    l.localeName == 'ca' ? catalanDate(d) : DateFormat.MMMMEEEEd(l.localeName).format(d);
