// Formate und Ansagen der Session (ohne Flutter, Brief E-V3-8, 9.2).
import '../../l10n/strings_de.dart';
import '../../logic/session_machine.dart';
import '../../theme/cura_component_metrics.dart';

/// `m:ss`, ab einer Stunde `h:mm:ss`.
String formatClock(int totalSeconds) {
  final int s = totalSeconds < 0 ? 0 : totalSeconds;
  final int h = s ~/ CuraSessionDim.secondsPerHour;
  final int m =
      (s % CuraSessionDim.secondsPerHour) ~/ CuraSessionDim.secondsPerMinute;
  final int sec = s % CuraSessionDim.secondsPerMinute;
  final String two = sec.toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$two';
  return '$m:$two';
}

/// Restzeit in ms als Anzeige (aufgerundet auf volle Sekunden).
String formatRemaining(int ms) {
  final int s =
      (ms + CuraSessionDim.millisPerSecond - 1) ~/
      CuraSessionDim.millisPerSecond;
  return formatClock(s);
}

/// Volle Minuten der Gesamtzeit für das statische Label.
int totalMinutes(int seconds) => seconds ~/ CuraSessionDim.secondsPerMinute;

/// Was sich zwischen zwei Zuständen für Nutzer und Screenreader ändert.
class SessionChange {
  const SessionChange(this.announcements, this.snack);

  /// Ansagen in Reihenfolge, je Ereignis einmal.
  final List<String> announcements;

  /// Text der Snackbar (Übung übersprungen bzw. abgebrochen), sonst `null`.
  final String? snack;

  bool get isEmpty => announcements.isEmpty && snack == null;
}

/// Vergleicht [before] und [after] zum Zeitpunkt [now] (Tabelle 9.2).
SessionChange sessionChange(
  SessionState before,
  SessionState after,
  DateTime now,
  String Function(SessionItem item) nameOf,
) {
  final List<String> ann = <String>[];
  String? snack;
  final int total = after.items.length;
  final int bi = before.index;
  final bool sameExercise =
      after.index == bi && after.phase != SessionPhase.finished;
  if (before.phase == SessionPhase.packing) {
    if (after.phase == SessionPhase.exercise) {
      ann.add(
        S.annNextExercise(after.index + 1, total, nameOf(after.currentTarget)),
      );
    }
    return SessionChange(ann, null);
  }
  if (before.isPaused &&
      !after.isPaused &&
      !after.painPrompt &&
      !before.painPrompt) {
    ann.add(S.annResumed);
  }
  if (!before.isPaused && after.isPaused && !after.painPrompt) {
    ann.add(S.annPaused);
  }
  final ItemProgress bp = before.progress[bi];
  final ItemProgress ap = after.progress[bi];
  final bool wasRunning =
      before.phase == SessionPhase.exercise &&
      before.currentTarget.kind == ExerciseKind.timed &&
      before.segmentStartedAt != null;
  if (sameExercise &&
      before.phase == SessionPhase.exercise &&
      before.currentTarget.kind == ExerciseKind.timed &&
      before.segmentStartedAt == null &&
      after.segmentStartedAt != null) {
    ann.add(S.timerRunningAnn);
  }
  if (sameExercise &&
      !before.tenSecondsCued &&
      after.tenSecondsCued &&
      after.phase == SessionPhase.exercise) {
    ann.add(S.timerTenLeftAnn);
  }
  final bool timeUp =
      wasRunning &&
      (before.remainingMs(now) ?? 1) <= 0 &&
      (after.phase == SessionPhase.rest || bp.outcome != ap.outcome);
  if (timeUp) ann.add(S.timerEnded);
  if (bp.outcome != ItemOutcome.done && ap.outcome == ItemOutcome.done) {
    ann.add(S.annDone);
  }
  if (bp.outcome != ItemOutcome.skipped && ap.outcome == ItemOutcome.skipped) {
    snack = ap.pain ? S.abortedSnack : S.skippedSnack;
    ann.add(snack);
  }
  if (!bp.variantUsed && ap.variantUsed) {
    ann.add(S.annVariant(nameOf(after.targetOf(bi))));
  }
  if (sameExercise &&
      before.phase != SessionPhase.rest &&
      after.phase == SessionPhase.rest) {
    ann.add(S.restAnn(after.currentTarget.pauseSec));
  }
  if (sameExercise &&
      before.phase == SessionPhase.rest &&
      after.phase == SessionPhase.exercise) {
    ann.add(S.annRestEnd(after.setNumber, ap.setsTarget));
  }
  final int? reps = after.currentTarget.reps;
  if (sameExercise &&
      after.phase == SessionPhase.exercise &&
      after.currentTarget.kind == ExerciseKind.reps &&
      reps != null &&
      before.count < reps &&
      after.count >= reps) {
    ann.add(S.annGoal);
  }
  if (after.index != bi && after.phase == SessionPhase.exercise) {
    ann.add(
      S.annNextExercise(after.index + 1, total, nameOf(after.currentTarget)),
    );
  }
  return SessionChange(ann, snack);
}
