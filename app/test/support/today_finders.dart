import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/ui/components/header_card.dart';
import 'package:flutter_test/flutter_test.dart';

/// Titel „Heute“ in der Kopf-Karte. Seit Brief v3 12.1 steht dort kein Name
/// mehr, und dasselbe Wort steht auch als Leistenlabel; ein Suchen nach dem
/// Text allein fände beides.
Finder findTodayTitle() => find.descendant(
  of: find.byType(HeaderCard),
  matching: find.text(S.todayTitle),
);
