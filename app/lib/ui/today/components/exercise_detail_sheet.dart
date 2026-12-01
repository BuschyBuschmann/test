// `ExerciseDetailSheet` (Design-Brief v3 7.2, 7.3; Plan V3-7): das Übungsdetail
// mit Tauschen und Entfernen (RF-B3 a: das volle Layout, aber nur, was es
// gibt). Tipp auf eine Übungszeile bzw. die Übungskarte öffnet es. „Tauschen“
// ersetzt die Übung in einer Reihe von Alternativen und lässt das Sheet offen
// (der Name wechselt sichtbar); „Entfernen“ schließt es und meldet das dem
// Aufrufer, der „Entfernt“ mit „Rückgängig“ zeigt (Ergänzung 1, 3.4). Eigene
// Übungen haben kein „Tauschen“. Bild, Anleitung und Zähler folgen mit F2-4b
// und L4 und fehlen hier sichtbar (kein leerer Platzhalter).
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/app_state.dart';
import '../../../logic/day_program.dart';
import '../../../state/app_scope.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../components/cura_buttons.dart';
import '../../components/sheet_title_bar.dart';
import '../../routes/cura_sheet_route.dart';

/// Ergebnis der Route: nur „Entfernen“ schließt das Sheet mit einem Wert.
enum ExerciseDetailResult { remove }

class ExerciseDetailSheet extends StatelessWidget {
  const ExerciseDetailSheet({
    super.key,
    required this.exerciseId,
    required this.onSwap,
  });

  final String exerciseId;

  /// „Tauschen“: Aufrufer ruft den Controller auf und behandelt den
  /// Tageswechsel.
  final void Function(DisplayedExercise exercise) onSwap;

  static CuraSheetRoute<ExerciseDetailResult?> route(
    BuildContext context, {
    required String exerciseId,
    required String name,
    required void Function(DisplayedExercise exercise) onSwap,
  }) {
    return CuraSheetRoute<ExerciseDetailResult?>(
      context: context,
      routeLabel: name,
      builder: (BuildContext sheetContext) =>
          ExerciseDetailSheet(exerciseId: exerciseId, onSwap: onSwap),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context).state;
    DisplayedExercise? exercise;
    for (final DisplayedExercise e in deriveExercises(
      state.day,
      state.prefs.timeChoice,
    )) {
      if (e.id == exerciseId) exercise = e;
    }
    if (exercise == null) {
      // Die Übung ist weg (Tageswechsel, Entfernen anderswo): Sheet schließen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).maybePop();
      });
      return const SizedBox.shrink();
    }
    final DisplayedExercise e = exercise;
    return CuraSheetFrame(
      header: SheetTitleBar(
        title: e.name,
        subtitle: S.exerciseMeta(e.reps, e.minutes),
      ),
      body: Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (e.canSwap) ...<Widget>[
              SecondaryButton(
                label: S.exerciseSwap,
                semanticLabel: S.exerciseSwapLabel(e.name),
                icon: CuraIcons.swap,
                onPressed: () => onSwap(e),
              ),
              const SizedBox(height: CuraSpace.s2),
            ],
            SecondaryButton(
              label: S.exerciseRemove,
              semanticLabel: S.exerciseRemoveLabel(e.name),
              icon: CuraIcons.trash,
              onPressed: () =>
                  Navigator.of(context).pop(ExerciseDetailResult.remove),
            ),
          ],
        ),
      ),
    );
  }
}
