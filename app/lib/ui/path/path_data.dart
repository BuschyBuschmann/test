// Datenbezug des Pfads (F2-4b1-5; Plan 2.4, 8.3, B-37 bis B-41): die eine
// Stelle, an der `PathScreen` Modell, Kopfdaten und Hinweiswoche herholt.
//
// - **Demo-Modus** (keine Sitzung im `SessionScope`): der Beispielpfad aus
//   dem lokalen Zustand, byte-gleich zum Stand vor dem Backend (L3-Z4):
//   Kopf „Woche N“, „Phase P · Kurzname“, Tag „Beispielpfad“.
// - **Backend-Modus** (Sitzung vorhanden): `BackendSession.derivedPath()`, das
//   nie den Beispielpfad liefert. Ohne Plan: [PathData.available] `false`
//   (Laden bzw. Fehler zeigt `PathScreen` über die `PathSource`). Kopf „Woche
//   N“, „Phase P · Verletzung“ mit `framework.injury.label` (fehlt es, steht
//   nur „Phase P“), kein Phasentitel und kein Tag „Beispielpfad“.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/app_state.dart';
import '../../logic/framework.dart';
import '../../logic/path_derivation.dart';
import '../../logic/path_generator.dart';
import '../../logic/path_view_model.dart';
import '../../logic/streak.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import 'path_host.dart';

class PathData {
  const PathData({
    required this.derived,
    required this.header,
    required this.session,
    required this.injuryLabel,
  });

  /// Sicht auf den Pfad samt Woche und Phase.
  final DerivedPath derived;

  /// Kopfdaten für Eisberg und Spielplan.
  final PathHeaderData header;

  /// Die Sitzung des Backend-Modus; `null` im Demo-Modus.
  final BackendSession? session;

  /// Verletzung aus der Akte (nur Backend-Modus), sonst `null`.
  final String? injuryLabel;

  PathViewModel get model => derived.model;

  /// Woche für Hinweistexte („kommt in Woche N“).
  int get week => derived.week;

  /// Backend-Modus: ein gebundener Patient, nie der Beispielpfad.
  bool get bound => session != null;

  /// Der Plan ist da (sonst Laden bzw. Fehler über die `PathSource`).
  bool get available => derived.available;

  /// Leerzustand „Dein Physio stellt deinen Plan noch zusammen“ (A5).
  bool get isEmpty => derived.isEmpty;

  /// Der Plan stammt aus dem Zwischenspeicher (A8); nur Backend-Modus.
  bool get stale => session?.frameworkStale ?? false;

  DateTime? get staleSince => session?.frameworkLoadedAt;
}

/// Liest die Pfaddaten für [context] (hängt von `AppScope` und `SessionScope`
/// ab; der Aufrufer baut bei jeder Änderung neu).
PathData resolvePathData(BuildContext context) {
  final AppController controller = AppScope.of(context);
  final AppState state = controller.state;
  final StreakView streak = StreakEngine.view(state.streak);
  final BackendSession? session = SessionScope.maybeOf(context);
  if (session == null) {
    final DerivedPath derived = derivePath(
      demo: true,
      framework: null,
      injuryDate: state.onboarding.injuryDate,
      completedUnitIds: state.path.completedUnitIds,
      today: controller.today,
    );
    return PathData(
      derived: derived,
      header: PathHeaderData(
        title: S.weekTitle(derived.week),
        phaseLine: phaseLine(derived.phase, state.onboarding.injuryType),
        streakCount: streak.count,
        streakFrozen: streak.display == StreakDisplay.frozen,
        freezes: streak.freezes,
        sample: kSamplePathIsPlaceholder,
      ),
      session: null,
      injuryLabel: null,
    );
  }
  final DerivedPath derived = session.derivedPath();
  final Injury? injury = session.framework?.injury;
  final String? label = (injury == null || injury.label.trim().isEmpty)
      ? null
      : injury.label;
  return PathData(
    derived: derived,
    header: PathHeaderData(
      title: S.weekTitle(derived.week),
      phaseLine: label == null
          ? S.phaseLineNoInjury(derived.phase)
          : S.phaseLine(derived.phase, label),
      streakCount: streak.count,
      streakFrozen: streak.display == StreakDisplay.frozen,
      freezes: streak.freezes,
      sample: false,
    ),
    session: session,
    injuryLabel: label,
  );
}
