import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/ui/components/page_header.dart';
import 'package:curaone/ui/components/scoreboard.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Titel „Heute“ in der Tafel (Heute A) bzw. im `PageHeader` (Heute D). Seit
/// Brief v3 12.1 steht dort kein Name mehr, und dasselbe Wort steht auch als
/// Leistenlabel; ein Suchen nach dem Text allein fände beides.
Finder findTodayTitle() => find.descendant(
  of: find.byWidgetPredicate((Widget w) => w is Scoreboard || w is PageHeader),
  matching: find.text(S.todayTitle),
);

/// Text, dessen geschützte Leerzeichen (Einheiten wie „Woche 5“) wie
/// gewöhnliche gelten: die Tests schreiben die sichtbare Fassung.
Finder findTextNb(String text) => find.byWidgetPredicate(
  (Widget w) => w is Text && w.data?.replaceAll(' ', ' ') == text,
);

/// Wie [findTextNb], aber mit Teiltext.
Finder findTextNbContaining(String part) => find.byWidgetPredicate(
  (Widget w) =>
      w is Text && (w.data?.replaceAll(' ', ' ') ?? '').contains(part),
);
