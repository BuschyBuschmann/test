// `PrimaryActionRow` (Design-Brief v3 4, 7.2, 9; RF-B3 a): der Startknopf von
// Heute A. `PrimaryButton` in der Variante „Start“ (Feld `lead` mit
// Start-Dreieck links, rechts „N Übungen offen“). Bis L3 heißt er „Training
// eintragen“ und öffnet das Bestätigungs-Sheet; nach dem Eintragen steht statt
// des Knopfs die Zeile „Heute erledigt“ mit Haken (nicht bedienbar).
//
// Bis 130 % Schrift steht die Zeile fest über der Leiste (`PrimaryActionBar`,
// Grund `page` mit Haarlinie, damit scrollender Inhalt nicht durchscheint); ab
// 130 % läuft sie als letztes Element im Scrollinhalt mit (`bare`).
//
// Der Manny-Knopf der Reihe entfällt (Brief 5.1, 0.2 Nr. 9): Manny erreicht
// man per Tipp auf Manny und über Chats.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/probe_keys.dart';
import '../home/home_shell.dart';

/// Zustand des Startknopfs (Brief 7.2).
enum TrainingButtonState {
  /// „Training eintragen“, bedienbar.
  start,

  /// „Heute erledigt“ mit Haken, nicht bedienbar (Erledigt gewinnt auch bei
  /// leerer Liste, B-6).
  done,

  /// „Training eintragen“, deaktiviert (leere Liste).
  disabled,

  /// Backend-Modus (F2-4b2 B2-5, Erratum §6): „Fertig für heute“, bedienbar,
  /// wenn alle Übungen der Liste abgehakt sind und der Tag offen ist.
  finish,

  /// Backend-Modus (F2-5b2): „Training starten“, bedienbar.
  begin,

  /// Backend-Modus: „Training fortsetzen“ mit „Übung N von M“ (läuft noch eine
  /// Session, Plan A6).
  resume,

  /// Backend-Modus: nichts anzeigen (keine Leiste ohne Funktion).
  hidden,
}

class PrimaryActionRow extends StatelessWidget {
  const PrimaryActionRow({
    super.key,
    required this.state,
    required this.openCount,
    this.onStart,
    this.onFinish,
    this.resumeMeta,
    this.startFocusNode,
    this.probe = true,
  });

  final TrainingButtonState state;

  /// Offene Übungen für das Meta „N Übungen offen“.
  final int openCount;
  final VoidCallback? onStart;

  /// „Fertig für heute“ (nur Zustand [TrainingButtonState.finish]).
  final VoidCallback? onFinish;

  /// „Übung N von M“ für „Training fortsetzen“.
  final String? resumeMeta;
  final FocusNode? startFocusNode;

  /// Marker für die Prüfungen (`primary`); im Scrollinhalt (ab 130 %) nicht
  /// gesetzt, weil der Knopf dort nicht im Bild steht.
  final bool probe;

  @override
  Widget build(BuildContext context) {
    if (state == TrainingButtonState.hidden) return const SizedBox.shrink();
    if (state == TrainingButtonState.finish) {
      return FocusTraversalOrder(
        order: const NumericFocusOrder(HomeShellState.focusOrderStart),
        child: PrimaryButton(
          key: probe ? ProbeKeys.primary : null,
          label: S.finishedToday,
          semanticHint: S.finishedTodayHint,
          onPressed: onFinish,
          focusNode: startFocusNode,
        ),
      );
    }
    if (state == TrainingButtonState.done) {
      final CuraColors c = CuraColors.of(context);
      final CuraTypography t = CuraTypography.of(context);
      return Semantics(
        container: true,
        label: S.trainingDone,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CuraSize.primaryButton),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              CuraIcon(CuraIcons.check, color: c.leadText),
              const SizedBox(width: CuraSpace.s2),
              Flexible(
                child: Text(
                  S.trainingDone,
                  style: t.bodyStrong.copyWith(color: c.text1),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (state == TrainingButtonState.begin ||
        state == TrainingButtonState.resume) {
      final bool resume = state == TrainingButtonState.resume;
      return FocusTraversalOrder(
        order: const NumericFocusOrder(HomeShellState.focusOrderStart),
        child: PrimaryButton(
          key: probe ? ProbeKeys.primary : null,
          label: resume ? S.resumeTraining : S.trainingStart,
          start: true,
          meta: resume ? resumeMeta : S.openExercises(openCount),
          semanticLabel: resume && resumeMeta != null
              ? S.resumeTrainingLabel(resumeMeta!)
              : null,
          onPressed: onStart,
          focusNode: startFocusNode,
        ),
      );
    }
    final bool enabled = state == TrainingButtonState.start;
    return FocusTraversalOrder(
      order: const NumericFocusOrder(HomeShellState.focusOrderStart),
      child: PrimaryButton(
        key: probe ? ProbeKeys.primary : null,
        label: S.trainingLog,
        start: true,
        meta: enabled ? S.openExercises(openCount) : null,
        onPressed: enabled ? onStart : null,
        focusNode: startFocusNode,
      ),
    );
  }
}

/// Feste Leiste mit der Zeile: Grund `page`, Haarlinie oben, 8 dp Abstand
/// oben und unten.
class PrimaryActionBar extends StatelessWidget {
  const PrimaryActionBar({super.key, required this.child});

  final Widget child;

  /// Höhe der Leiste um die Zeile (oben und unten je 8 dp, Haarlinie oben).
  static const double chrome = 2 * CuraSpace.s2 + CuraSize.hairline;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return KeyedSubtree(
      key: ProbeKeys.primaryRow,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.page,
          border: Border(
            top: BorderSide(color: c.cardBorder, width: CuraSize.hairline),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CuraSpace.pageMargin,
            CuraSpace.s2,
            CuraSpace.pageMargin,
            CuraSpace.s2,
          ),
          child: child,
        ),
      ),
    );
  }
}
