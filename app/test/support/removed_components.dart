// Entfallene Bausteine: Die Tests, die ihre Abwesenheit sichern (UI-V3-13: kein
// Manny-Knopf), finden sie über Typname und Label, ohne die Klasse zu kennen.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Label und Tooltip des entfallenen schwebenden Manny-Knopfs (Brief v3 0.2
/// Nr. 9).
const String kRemovedMannyChatOpen = 'Manny, Chat öffnen';

/// Findet einen Baustein vom Typ `MannyButton` (es darf keinen geben).
Finder findMannyButton() => find.byWidgetPredicate(
  (Widget w) => w.runtimeType.toString() == 'MannyButton',
  description: 'MannyButton',
);
