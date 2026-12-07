// Schnittstelle zwischen `PathScreen` und den beiden Ansichten des Pfads
// (Plan Redesign v3, V3-5/V3-6): Spielplan (`ScheduleView`) und Eisberg
// (`IcebergPathView`) bekommen **dieselben** Daten und denselben Host. Der
// Screen hält Quelle, Ladezustand, Blase und Hinweis; die Ansichten zeichnen
// und melden Tipps. Diese Datei und die Signatur von `IcebergPathView` sind
// die stabile Naht: V3-6 ersetzt nur `iceberg/iceberg_path_view.dart`.
import 'package:flutter/widgets.dart';

import '../../logic/manny_occasions.dart' show MannyPose;

/// Kopfdaten (Brief 7.4): Titel „Woche N“, „Phase M · Verletzung“, das Tag
/// „Beispielpfad“, Streak und Freeze.
class PathHeaderData {
  const PathHeaderData({
    required this.title,
    required this.phaseLine,
    required this.streakCount,
    required this.streakFrozen,
    required this.freezes,
    this.sample = true,
  });

  final String title;
  final String phaseLine;
  final int streakCount;

  /// Streak eingefroren: das Wort „eingefroren“ steht am Chip.
  final bool streakFrozen;
  final int freezes;

  /// Tag „Beispielpfad“, solange der Pfad ein Beispiel ist.
  final bool sample;
}

/// Was der Screen den Ansichten anbietet.
class PathHost {
  const PathHost({
    required this.onOpenToday,
    required this.onMannyTap,
    required this.onHint,
    required this.onUserScroll,
    required this.mannyPose,
    required this.mannyKey,
    this.extraBottom = 0,
    this.notice,
    this.headerKey,
  });

  /// Tipp auf die heutige Einheit: wechselt zu Heute.
  final VoidCallback onOpenToday;

  /// Tipp auf Manny: öffnet den Manny-Chat.
  final VoidCallback onMannyTap;

  /// Tipp auf eine erledigte, gesperrte oder erklärungsbedürftige Stelle: der
  /// Screen zeigt den Hinweis in `MannyBubble`-Form. [id] ist eine Einheit-ID
  /// (`w5-d2`, `w5-goal`, `p1-end`, `boss`) oder `kPathOutlookHintId`;
  /// [globalRect] das Rechteck der Stelle in globalen Koordinaten.
  final void Function(String id, Rect globalRect) onHint;

  /// Der Nutzer scrollt: Blase und Hinweis schließen.
  final VoidCallback onUserScroll;

  /// Pose Mannys (der Blase entsprechend).
  final MannyPose mannyPose;

  /// Schlüssel der Manny-Figur; der Screen platziert die Blase daran. Die
  /// Ansicht setzt ihn **genau einmal** an Manny (im Eisberg: nur im aktuellen
  /// Reiter).
  final GlobalKey mannyKey;

  /// Zusätzlicher Platz unter dem Inhalt, solange ein Hinweis steht: die Ansicht
  /// addiert ihn zu ihrer Reserve über der Leiste, damit sich der Inhalt unter
  /// dem Hinweis wegscrollen lässt.
  final double extraBottom;

  /// Hinweis „Nicht aktuell“ (A8): die Ansicht zeigt ihn unter der Kopf-Karte.
  /// `null` (Demo, Plan aktuell) ändert nichts am Layout.
  final Widget? notice;

  /// Schlüssel des feststehenden Kopfes mit Reitern (nur Eisberg, nur solange
  /// er feststeht): der Screen hält Hinweise unter ihm, damit sie die Reiter
  /// nicht überdecken. `null`: kein Schlüssel gesetzt, nichts ändert sich.
  final GlobalKey? headerKey;
}
