// `ExerciseDetailSheet` (Design-Brief v3 7.2, 7.3; Plan V3-7): das Übungsdetail
// mit Tauschen und Entfernen (RF-B3 a: das volle Layout, aber nur, was es
// gibt). Tipp auf eine Übungszeile bzw. die Übungskarte öffnet es. „Tauschen“
// ersetzt die Übung in einer Reihe von Alternativen und lässt das Sheet offen
// (der Name wechselt sichtbar); „Entfernen“ schließt es und meldet das dem
// Aufrufer, der „Entfernt“ mit „Rückgängig“ zeigt (Ergänzung 1, 3.4). Eigene
// Übungen haben kein „Tauschen“. Bild, Anleitung und Zähler folgen mit F2-4b
// und L4 und fehlen hier sichtbar (kein leerer Platzhalter). Timer bzw.
// „Mitzählen“ (F2-5d, Ergänzung 4, Abschnitt 10) stehen zwischen Kopf und
// Aktionen, nur bei Übungen mit Zahl oder Dauer; sie schreiben nichts.
//
// `PlanExerciseDetailSheet` (F2-4b2 B2-6, B2-A17): dasselbe Sheet im
// Backend-Modus aus dem Plan (Name aus `Exercise`, Menge aus
// `formatItemAmount`, über `TodayData.fromPlan`). „Tauschen“ nur, wenn es einen
// Kandidaten gibt (`BackendSession.swapTargetFor`); das Sheet bleibt offen und
// zeigt die eingetauschte Übung. Eine abgehakte Übung lässt sich weder
// tauschen noch entfernen (Haken und Streak bleiben unberührt).
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/app_state.dart';
import '../../../logic/day_program.dart';
import '../../../logic/detail_timer.dart';
import '../../../logic/framework.dart'
    show Exercise, ExerciseImageRef, Framework, PlanItem;
import '../../../state/app_scope.dart';
import '../../../state/backend_session.dart';
import '../../../state/exercise_image_store.dart';
import '../../../state/session_scope.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart' show CuraDim;
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/cura_buttons.dart';
import '../../components/info_chip.dart';
import '../../exercise_images/patient_exercise_images.dart';
import '../../components/sheet_title_bar.dart';
import '../../routes/cura_sheet_route.dart';
import '../today_data.dart';
import '../today_resolve.dart';
import 'detail_timer_section.dart';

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
    final DetailGoal? goal = detailGoalOf(e.reps);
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
            if (goal != null)
              DetailTimerSection(key: ValueKey<String>(e.id), goal: goal),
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

/// Übungsdetail im Backend-Modus (B2-6): gleiche Bausteine wie
/// [ExerciseDetailSheet], Inhalt aus dem Plan.
class PlanExerciseDetailSheet extends StatefulWidget {
  const PlanExerciseDetailSheet({
    super.key,
    required this.itemId,
    required this.onSwap,
  });

  /// Gezeigte Plan-Position beim Öffnen.
  final String itemId;

  /// „Tauschen“: Aufrufer tauscht über die Sitzung und liefert die danach
  /// gezeigte Position (`null`: nichts getauscht).
  final String? Function(String itemId) onSwap;

  static CuraSheetRoute<ExerciseDetailResult?> route(
    BuildContext context, {
    required String itemId,
    required String name,
    required String? Function(String itemId) onSwap,
  }) {
    return CuraSheetRoute<ExerciseDetailResult?>(
      context: context,
      routeLabel: name,
      builder: (BuildContext sheetContext) =>
          PlanExerciseDetailSheet(itemId: itemId, onSwap: onSwap),
    );
  }

  @override
  State<PlanExerciseDetailSheet> createState() =>
      _PlanExerciseDetailSheetState();
}

class _PlanExerciseDetailSheetState extends State<PlanExerciseDetailSheet> {
  late String _itemId = widget.itemId;

  @override
  Widget build(BuildContext context) {
    final TodayData data = resolveTodayData(context);
    final BackendSession? session = SessionScope.maybeOf(context);
    DisplayedExercise? exercise;
    for (final DisplayedExercise e in data.exercises) {
      if (e.id == _itemId) exercise = e;
    }
    if (exercise == null || session == null) {
      // Die Übung ist weg (Tageswechsel, Plan geändert): Sheet schließen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).maybePop();
      });
      return const SizedBox.shrink();
    }
    final DisplayedExercise e = exercise;
    final bool checked = data.checked.contains(e.id);
    final PlanItem? target = checked ? null : session.swapTargetFor(e.id);
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final DetailGoal? goal = detailGoalOf(e.reps);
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
            if (e.shortened?.detailText case final String line) ...<Widget>[
              _ShortenedLine(text: line),
              const SizedBox(height: CuraSpace.s3),
            ],
            ..._contentOf(session.framework, e),
            if (goal != null)
              DetailTimerSection(key: ValueKey<String>(e.id), goal: goal),
            // Abgehakt: weder Tauschen noch Entfernen; eine Zeile sagt, warum.
            if (checked)
              Text(
                S.exerciseCheckedHint,
                style: t.body.copyWith(color: c.text2),
              ),
            if (target != null) ...<Widget>[
              SecondaryButton(
                label: S.exerciseSwap,
                semanticLabel: S.exerciseSwapLabel(e.name),
                icon: CuraIcons.swap,
                onPressed: () {
                  final String? next = widget.onSwap(e.id);
                  if (next != null && mounted) {
                    setState(() => _itemId = next);
                  }
                },
              ),
              const SizedBox(height: CuraSpace.s2),
            ],
            if (!checked)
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

/// Bilder und Angaben der Übung im Detail (Brief E-V3-12, 7.2; Plan F2-9, F4):
/// Bilder untereinander (Abstand 12, volle Breite), darunter Beschreibung,
/// Kurzanleitung, Chips Material und Ort und der Belastungshinweis der
/// Position. Fehlende Angaben erzeugen keine leeren Zeilen; ohne Bild gibt es
/// keinen Bildblock.
List<Widget> _contentOf(Framework? framework, DisplayedExercise e) {
  final String? exerciseId = e.exerciseId;
  final Exercise? ex = exerciseId == null || framework == null
      ? null
      : framework.exerciseById(exerciseId);
  PlanItem? item;
  for (final PlanItem i in framework?.plan?.items ?? const <PlanItem>[]) {
    if (i.id == e.id) item = i;
  }
  final String description = ex?.description.trim() ?? '';
  final String instruction = ex?.shortInstruction?.trim() ?? '';
  final String loadNote = item?.loadNote?.trim() ?? '';
  final bool hasChips =
      ex != null && (ex.materials.isNotEmpty || ex.locations.isNotEmpty);
  if (ex == null) return const <Widget>[];
  final List<ExerciseImageRef> images = ex.images;
  return <Widget>[
    if (images.isNotEmpty) ...<Widget>[
      _ImagesBlock(images: images, exerciseName: e.name),
      const SizedBox(height: CuraSpace.s3),
    ],
    if (description.isNotEmpty) ...<Widget>[
      _DetailText(S.exerciseDescriptionTitle, description),
      const SizedBox(height: CuraSpace.s3),
    ],
    if (instruction.isNotEmpty) ...<Widget>[
      _DetailText(S.exerciseInstructionTitle, instruction),
      const SizedBox(height: CuraSpace.s3),
    ],
    if (hasChips) ...<Widget>[
      Wrap(
        spacing: CuraSpace.s2,
        runSpacing: CuraSpace.s2,
        children: <Widget>[
          if (ex.materials.isNotEmpty)
            InfoChip(icon: CuraIcons.dumbbell, label: ex.materials.join(', ')),
          if (ex.locations.isNotEmpty)
            InfoChip(
              icon: CuraIcons.pin,
              label: ex.locations.map(S.locationLabel).join(', '),
            ),
        ],
      ),
      const SizedBox(height: CuraSpace.s3),
    ],
    if (loadNote.isNotEmpty) ...<Widget>[
      _LoadNote(loadNote),
      const SizedBox(height: CuraSpace.s3),
    ],
  ];
}

class _DetailText extends StatelessWidget {
  const _DetailText(this.title, this.text);

  /// Überschrift `meta` („Beschreibung“, „Kurzanleitung“).
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      label: S.labelWithValue(title, text),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: t.meta.copyWith(color: c.text2)),
          const SizedBox(height: CuraSpace.s1),
          Text(text, style: t.body.copyWith(color: c.text1)),
        ],
      ),
    );
  }
}

/// Die Bilder der Übung untereinander. Scheitern **alle** (zwei oder mehr)
/// oder fehlt die Verbindung, steht **ein** Block mit einer Meldung (und
/// „Nochmal versuchen“) statt je einer gleichen 180-dp-Fläche je Bild.
class _ImagesBlock extends StatelessWidget {
  const _ImagesBlock({required this.images, required this.exerciseName});

  final List<ExerciseImageRef> images;
  final String exerciseName;

  @override
  Widget build(BuildContext context) {
    final ExerciseImageStore? store = ExerciseImageScope.maybeOf(context);
    if (store != null && images.length > 1) {
      bool allOffline = true;
      bool allProblem = true;
      for (final ExerciseImageRef i in images) {
        final ExerciseImagePhase p = store.phaseOf(i.id);
        final bool failed = p == ExerciseImagePhase.failed;
        final bool offline = p == ExerciseImagePhase.offline;
        if (!failed && !offline) allProblem = false;
        if (!offline) allOffline = false;
      }
      if (allProblem) {
        return _ImagesProblem(
          offline: allOffline,
          onRetry: allOffline
              ? null
              : () {
                  for (final ExerciseImageRef i in images) {
                    store.retry(i);
                  }
                },
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < images.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: CuraSpace.s3),
          PatientImageView(
            key: ValueKey<String>('image:${images[i].id}'),
            image: images[i],
            index: i + 1,
            total: images.length,
            exerciseName: exerciseName,
          ),
        ],
      ],
    );
  }
}

/// Sammelmeldung für mehrere Bilder: `raised`, Symbol und Text in `text2`,
/// **kein Rot** (wie die Einzelfläche).
class _ImagesProblem extends StatelessWidget {
  const _ImagesProblem({required this.offline, required this.onRetry});

  final bool offline;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(CuraRadius.card),
          border: Border.all(
            color: c.cardBorder,
            width: c.highContrast ? CuraSize.controlBorder : CuraSize.hairline,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(CuraSpace.s4),
          child: Column(
            children: <Widget>[
              ExcludeSemantics(
                child: CuraIcon(
                  offline ? CuraIcons.wifiOff : CuraIcons.alertTriangle,
                  color: c.text2,
                  size: CuraIconSize.row,
                ),
              ),
              const SizedBox(height: CuraSpace.s2),
              Text(
                offline ? S.exerciseImageOffline : S.exerciseImagesFailed,
                textAlign: TextAlign.center,
                style: t.body.copyWith(color: c.text2),
              ),
              if (onRetry != null) ...<Widget>[
                const SizedBox(height: CuraSpace.s2),
                CuraTextButton(
                  label: S.retry,
                  flushStart: true,
                  onPressed: onRetry,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// „Belastungshinweis“ des Physios zur Position: Überschrift `meta`, darunter
/// der Text.
class _LoadNote extends StatelessWidget {
  const _LoadNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      label: S.labelWithValue(S.exerciseLoadNoteTitle, text),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(S.exerciseLoadNoteTitle, style: t.meta.copyWith(color: c.text2)),
          const SizedBox(height: CuraSpace.s1),
          Text(text, style: t.body.copyWith(color: c.text1)),
        ],
      ),
    );
  }
}

/// Zeile „Heute gekürzt: … Dein Physio hat … geplant.“ unter dem Kopf des
/// Details (Ergänzung 5, 6.2): Feld `raised`, Radius 12, Innenabstand 12,
/// `chevronDown` 16 dp. Das Detail nennt die Planwerte des Physios.
class _ShortenedLine extends StatelessWidget {
  const _ShortenedLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      label: text,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(CuraRadius.card),
          border: c.highContrast
              ? Border.all(color: c.control, width: CuraSize.controlBorder)
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(CuraSpace.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: CuraSpace.s1),
                child: CuraIcon(
                  CuraIcons.chevronDown,
                  color: c.text1,
                  size: CuraDim.metaTagIcon,
                ),
              ),
              const SizedBox(width: CuraSpace.s2),
              Expanded(
                child: Text(text, style: t.secondary.copyWith(color: c.text1)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
