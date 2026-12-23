// Ziele und Routen des Physio-Bereichs (Ergänzung 6, 2). Je Seite eine eigene
// benannte Route; der Name entscheidet, ob die Leiste am Handy steht
// (Neuer Patient, Zugangsanzeige, Plan-Editor und Akte: Vollbild ohne
// Leiste, Brief 2.1).
import 'package:flutter/widgets.dart';

import '../../ui/routes/cura_page_route.dart';

/// Die vier Ziele der Leiste und der Seitenleiste (Reihenfolge fest).
enum PhysioDestination { patients, exercises, messages, account }

abstract final class PhysioRoutes {
  static const String patients = '/patients';
  static const String exercises = '/exercises';
  static const String messages = '/messages';
  static const String account = '/account';
  static const String newPatient = '/patients/new';
  static const String newExercise = '/exercises/new';

  static String of(PhysioDestination d) => switch (d) {
    PhysioDestination.patients => patients,
    PhysioDestination.exercises => exercises,
    PhysioDestination.messages => messages,
    PhysioDestination.account => account,
  };

  static String patient(String id) => '/patients/$id';
  static String plan(String id) => '/patients/$id/plan';
  static String record(String id) => '/patients/$id/record';
  static String access(String id) => '/patients/$id/access';
  static String exercise(String id) => '/exercises/$id';
  static String history(String id) => '/patients/$id/history';

  /// Ohne Leiste am Handy: Neue und geöffnete Übung, Neuer Patient, Zugangsanzeige, Plan, Akte, Historie.
  static bool hidesNavOnPhone(String? name) =>
      name != null &&
      (name == newPatient ||
          name.startsWith('/exercises/') ||
          name.endsWith('/access') ||
          name.endsWith('/plan') ||
          name.endsWith('/record') ||
          name.endsWith('/history'));
}

Route<T> physioRoute<T>(
  BuildContext context,
  String name,
  WidgetBuilder builder,
) => curaPageRoute<T>(
  context,
  builder,
  name: name,
  // Am Rand der Seite führt Tab weiter in die Navigation der Shell (Skip-Link,
  // Navigation, Inhalt). Panels und Dialoge halten den Fokus dagegen
  // (Vorgabe des Inhalts-Navigators).
  traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
);
