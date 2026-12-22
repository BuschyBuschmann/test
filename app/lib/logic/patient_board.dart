// Übersicht eines Patienten im Physio-Bereich (F2-8, Brief 7, Kacheln 2, 4, 5,
// 7 und 8): Modelle aus den Zeilen der Sichten (Migration 11, Spalten laut
// Plan 1.6), Reihenfolgen, Zählungen und Kernwerte. Keine Texte; Uhr nur als
// Parameter. Gesundheitsdaten stehen nie in `toString`. Reine Dart-Logik.
//
// Kachel 3 (Schmerz) liegt in `pain_series.dart`, Kachel 6 in
// `phase_summary.dart`.
import 'clock.dart';
import 'daily_checkup_draft.dart' show DailyLimitation;
import 'framework.dart' show QuestionStatus;
import 'json_support.dart';
import 'pain_series.dart' show PainPoint;
import 'physio_warnings.dart';
import 'session_checkup_draft.dart' show SkipReason;

/// Tage der Kachel „Übungen gut/schlecht“ (Nutzerentscheid: letzte 30 Tage).
const int kExerciseFeedbackWindowDays = 30;

/// Zahl der Übungen auf der Kachel „Übungen gut/schlecht“.
const int kExerciseTileMax = 3;

/// Zahl der offenen Fragen auf der Kachel „Fragen des Patienten“.
const int kQuestionTileMax = 2;

/// UTC-Kalendertag eines Zeitpunkts (Termintag und Bindungstag zählen nach
/// UTC, Plan 1.6).
LocalDay utcDayOf(DateTime t) => LocalDay.from(t.toUtc());

// ---------------------------------------------------------------------------
// Kachel 2: Befinden und Warnzeichen
// ---------------------------------------------------------------------------

/// Zeile von `v_wellbeing_overview`: jüngster Tages-Check-up der aktiven
/// Verletzung, sonst alle Werte `null`.
class WellbeingSnapshot {
  const WellbeingSnapshot({
    this.lastLocalDay,
    this.pain,
    this.wellbeing,
    this.motivation,
    this.swelling,
    this.limitations,
    this.mood,
    this.unseenWarningCount = 0,
  });

  factory WellbeingSnapshot.fromViewRow(Json j) {
    final String? lim = optStringOrNull(j, 'limitations');
    final DailyLimitation? limitation = DailyLimitation.fromWire(lim);
    if (lim != null && limitation == null) {
      unreadable('limitations: unbekannter Wert');
    }
    int? ranged(String key, int min, int max) {
      final int? v = optIntOrNull(j, key);
      return v == null ? null : inRange(v, min, max, key);
    }

    return WellbeingSnapshot(
      lastLocalDay: optDay(j, 'last_local_day'),
      pain: ranged('pain', 0, 10),
      wellbeing: ranged('wellbeing', 1, 5),
      motivation: ranged('motivation', 1, 5),
      swelling: ranged('swelling', 0, 3),
      limitations: limitation,
      mood: ranged('mood', 1, 5),
      unseenWarningCount: optInt(j, 'unseen_warning_count', 0),
    );
  }

  final LocalDay? lastLocalDay;
  final int? pain;
  final int? wellbeing;
  final int? motivation;
  final int? swelling;
  final DailyLimitation? limitations;
  final int? mood;
  final int unseenWarningCount;

  /// Es gibt einen Check-up (sonst „Noch kein Check-up“).
  bool get hasCheckup => lastLocalDay != null;

  @override
  String toString() => 'WellbeingSnapshot';
}

/// Alter des jüngsten Check-ups für „von heute“, „von gestern“, „vom 17. Dez.“.
enum RelativeDay { today, yesterday, earlier, future }

RelativeDay relativeDay(LocalDay day, LocalDay today) {
  final int diff = day.daysUntil(today);
  if (diff < 0) return RelativeDay.future;
  if (diff == 0) return RelativeDay.today;
  if (diff == 1) return RelativeDay.yesterday;
  return RelativeDay.earlier;
}

/// Ein Tages-Check-up (Zeile von `v_pain_trend`): Schmerz und die fünf Werte
/// des „Verlaufs“ im Detail von Kachel 2. Alle Spalten sind in der Datenbank
/// Pflicht. Gesundheitsdaten: nie in `toString`.
class CheckupDay {
  const CheckupDay({
    required this.day,
    required this.pain,
    required this.wellbeing,
    required this.motivation,
    required this.swelling,
    required this.limitations,
    required this.mood,
  });

  factory CheckupDay.fromViewRow(Json j) {
    final DailyLimitation? limitation = DailyLimitation.fromWire(
      reqString(j, 'limitations'),
    );
    if (limitation == null) unreadable('limitations: unbekannter Wert');
    return CheckupDay(
      day: reqDay(j, 'local_day'),
      pain: inRange(reqInt(j, 'pain'), 0, 10, 'pain'),
      wellbeing: inRange(reqInt(j, 'wellbeing'), 1, 5, 'wellbeing'),
      motivation: inRange(reqInt(j, 'motivation'), 1, 5, 'motivation'),
      swelling: inRange(reqInt(j, 'swelling'), 0, 3, 'swelling'),
      limitations: limitation,
      mood: inRange(reqInt(j, 'mood'), 1, 5, 'mood'),
    );
  }

  final LocalDay day;
  final int pain;
  final int wellbeing;
  final int motivation;
  final int swelling;
  final DailyLimitation limitations;
  final int mood;

  PainPoint get painPoint => PainPoint(day: day, pain: pain);

  @override
  String toString() => 'CheckupDay';
}

/// Check-ups, neueste zuerst (Liste „Verlauf“); gleicher Tag bleibt in
/// Eingabereihenfolge.
List<CheckupDay> checkupsNewestFirst(Iterable<CheckupDay> days) {
  final List<CheckupDay> base = List<CheckupDay>.of(days);
  return List<CheckupDay>.unmodifiable(
    List<CheckupDay>.of(base)..sort(
      (CheckupDay a, CheckupDay b) => _stableCompare(
        base,
        a,
        b,
        (CheckupDay x, CheckupDay y) => y.day.compareTo(x.day),
      ),
    ),
  );
}

/// Schmerzpunkte der Check-ups (Eingabe für `PainSeries`).
List<PainPoint> painPointsOf(Iterable<CheckupDay> days) => <PainPoint>[
  for (final CheckupDay d in days) d.painPoint,
];

/// Eine Meldung von `v_warning_messages` (Stimmungs-Zeichen eines Eingangs sind
/// schon zu einer Meldung zusammengefasst).
class WarningNotice {
  const WarningNotice({
    required this.reasonCode,
    required this.createdAt,
    this.injuryId,
    this.localDays = const <LocalDay>[],
    this.signIds = const <String>[],
    this.checkupIds = const <String>[],
    this.unseen = true,
    this.pain,
    this.previousPain,
  });

  factory WarningNotice.fromViewRow(Json j) => WarningNotice(
    reasonCode: reqString(j, 'reason_code'),
    createdAt: reqInstant(j, 'created_at'),
    injuryId: optStringOrNull(j, 'injury_id'),
    localDays: <LocalDay>[
      for (final String d in optStringList(j, 'local_days'))
        LocalDay.tryParse(d) ?? unreadable('local_days: ungültiges Datum'),
    ]..sort(),
    signIds: optStringList(j, 'sign_ids'),
    checkupIds: optStringList(j, 'checkup_ids'),
    unseen: optBool(j, 'unseen', true),
    pain: _optPain(j, 'pain'),
    previousPain: _optPain(j, 'previous_pain'),
  );

  final String reasonCode;

  /// Jüngstes Zeichen der Meldung.
  final DateTime createdAt;

  /// Verletzung des Check-ups der Meldung; `null` ohne Check-up.
  final String? injuryId;

  /// Betroffene Tage, älteste zuerst.
  final List<LocalDay> localDays;
  final List<String> signIds;
  final List<String> checkupIds;
  final bool unseen;

  /// Schmerz des Check-ups der Meldung und des Vortags derselben Verletzung
  /// („8 von 10“, „von 3 auf 7 zum Vortag“); `null` bei Stimmungsmeldungen
  /// und ohne den Check-up.
  final int? pain;
  final int? previousPain;

  /// Bekannter Grund; `null` bei unbekanntem Code (die Meldung zeigt sich
  /// trotzdem, ohne Zusatz).
  WarningReason? get reason => WarningReason.fromCode(reasonCode);

  @override
  String toString() => 'WarningNotice';
}

int? _optPain(Json j, String key) {
  final int? v = optIntOrNull(j, key);
  return v == null ? null : inRange(v, 0, 10, key);
}

/// Reihenfolge der Meldungen: ungesehene zuerst, dann neueste zuerst; bei
/// Gleichstand bleibt die Eingabereihenfolge.
List<WarningNotice> orderWarningNotices(Iterable<WarningNotice> notices) {
  final List<WarningNotice> in0 = List<WarningNotice>.of(notices);
  final Map<WarningNotice, int> index = <WarningNotice, int>{
    for (int i = 0; i < in0.length; i++) in0[i]: i,
  };
  final List<WarningNotice> out = List<WarningNotice>.of(in0)
    ..sort((WarningNotice a, WarningNotice b) {
      if (a.unseen != b.unseen) return a.unseen ? -1 : 1;
      final int c = b.createdAt.compareTo(a.createdAt);
      return c != 0 ? c : index[a]!.compareTo(index[b]!);
    });
  return List<WarningNotice>.unmodifiable(out);
}

/// Zahl ungesehener Meldungen.
int unseenNoticeCount(Iterable<WarningNotice> notices) =>
    notices.where((WarningNotice n) => n.unseen).length;

/// Zeichen-IDs für `mark_warnings_seen`: genau die der **angezeigten**
/// ungesehenen Meldungen, ohne Doppelte, in Anzeigereihenfolge. Leer, wenn es
/// nichts zu markieren gibt (dann kein Aufruf).
List<String> signIdsToMarkSeen(Iterable<WarningNotice> shown) {
  final Set<String> seen = <String>{};
  final List<String> out = <String>[];
  for (final WarningNotice n in shown) {
    if (!n.unseen) continue;
    for (final String id in n.signIds) {
      if (seen.add(id)) out.add(id);
    }
  }
  return List<String>.unmodifiable(out);
}

/// Gründe der ungesehenen Meldungen für den Marker: bekannte Gründe in fester
/// Reihenfolge, dazu ob ein unbekannter dabei ist.
WarningSummary summarizeUnseenNotices(Iterable<WarningNotice> notices) {
  final List<WarningNotice> unseen = notices
      .where((WarningNotice n) => n.unseen)
      .toList();
  return summarizeWarnings(
    unseen.length,
    unseen.map((WarningNotice n) => n.reasonCode),
  );
}

// ---------------------------------------------------------------------------
// Kachel 4: Training seit dem letzten Termin
// ---------------------------------------------------------------------------

/// Eine übersprungene Übung („Material fehlte“, „Schmerz“, „ohne Angabe“).
class SkippedExercise {
  const SkippedExercise({
    required this.exerciseName,
    required this.localDay,
    this.reason,
  });

  factory SkippedExercise.fromJson(Json j) {
    final String? r = optStringOrNull(j, 'skip_reason');
    SkipReason? reason;
    if (r != null) {
      // Unbekannter Grund gilt als „ohne Angabe“ (nie verschweigen).
      for (final SkipReason s in SkipReason.values) {
        if (s.wire == r) reason = s;
      }
    }
    return SkippedExercise(
      exerciseName: optString(j, 'exercise_name', ''),
      localDay: reqDay(j, 'local_day'),
      reason: reason,
    );
  }

  final String exerciseName;
  final LocalDay localDay;

  /// `null` = ohne Angabe.
  final SkipReason? reason;

  @override
  String toString() => 'SkippedExercise';
}

/// Worauf sich „seit“ bezieht (Titel der Kachel): Spalte `counted_from_reason`
/// von `v_training_since_last_appointment`.
enum TrainingBasis {
  /// Tag nach dem letzten Physio-Termin.
  appointment('appointment'),

  /// Ohne Termin: Tag der ersten Bindung (`first_bound_at`).
  binding('binding'),

  /// Ohne Termin und Bindung oder bei späterem Beginn der Verletzung.
  injuryStart('injury_start');

  const TrainingBasis(this.wire);
  final String wire;

  static TrainingBasis? fromWire(String? wire) {
    for (final TrainingBasis b in TrainingBasis.values) {
      if (b.wire == wire) return b;
    }
    return null;
  }
}

/// Zeile von `v_training_since_last_appointment`.
class TrainingSince {
  const TrainingSince({
    required this.countedFrom,
    required this.trainingDays,
    this.countedFromReason = TrainingBasis.injuryStart,
    this.lastAppointmentAt,
    this.streakAfter,
    this.streakLocalDay,
    this.skipped = const <SkippedExercise>[],
  });

  factory TrainingSince.fromViewRow(Json j) {
    final TrainingBasis? reason = TrainingBasis.fromWire(
      reqString(j, 'counted_from_reason'),
    );
    if (reason == null) unreadable('counted_from_reason: unbekannter Wert');
    return TrainingSince(
      lastAppointmentAt: optInstant(j, 'last_appointment_at'),
      countedFrom: reqDay(j, 'counted_from'),
      countedFromReason: reason,
      trainingDays: optInt(j, 'training_days', 0),
      streakAfter: optIntOrNull(j, 'streak_after'),
      streakLocalDay: optDay(j, 'streak_local_day'),
      skipped: <SkippedExercise>[
        for (final Json s in optJsonList(j, 'skipped'))
          SkippedExercise.fromJson(s),
      ],
    );
  }

  final DateTime? lastAppointmentAt;

  /// Erster gezählter Tag (Tag nach dem letzten Termin, sonst Tag der ersten
  /// Bindung, sonst Beginn der Verletzung).
  final LocalDay countedFrom;

  /// Grund für den Startpunkt (Titel der Kachel).
  final TrainingBasis countedFromReason;
  final int trainingDays;

  /// Zuletzt vom Gerät gemeldeter Streak mit seinem Tag (O-31).
  final int? streakAfter;
  final LocalDay? streakLocalDay;
  final List<SkippedExercise> skipped;

  /// Bezug der Zählung (Titel der Kachel).
  TrainingBasis get basis => countedFromReason;

  @override
  String toString() => 'TrainingSince';
}

/// Ein Trainingstag der Liste „Trainingstage“ (Zeile von `v_training_days`):
/// „3 von 4 Übungen · gut“. [plannedCount] ist `null` ohne Angabe, sonst nie
/// kleiner als [doneCount] (Vertrag der Sicht); [rating] 1 bis 5 oder `null`
/// ohne Check-up nach der Einheit.
class TrainingDay {
  const TrainingDay({
    required this.day,
    required this.doneCount,
    this.plannedCount,
    this.rating,
  });

  factory TrainingDay.fromViewRow(Json j) {
    final int done = reqInt(j, 'done_count');
    if (done < 0) unreadable('done_count: negativ');
    final int? planned = optIntOrNull(j, 'planned_count');
    if (planned != null && planned < done) {
      unreadable('planned_count: kleiner als done_count');
    }
    final int? rating = optIntOrNull(j, 'rating');
    return TrainingDay(
      day: reqDay(j, 'local_day'),
      doneCount: done,
      plannedCount: planned,
      rating: rating == null ? null : inRange(rating, 1, 5, 'rating'),
    );
  }

  final LocalDay day;
  final int doneCount;
  final int? plannedCount;
  final int? rating;

  @override
  String toString() => 'TrainingDay';
}

/// Trainingstage ab [from] (einschließlich) bis [today], neueste zuerst.
/// Zeilen nach [today] (Uhr zurückgestellt) zählen nicht.
List<TrainingDay> trainingDaysSince(
  Iterable<TrainingDay> days,
  LocalDay from,
  LocalDay today,
) {
  final List<TrainingDay> base = <TrainingDay>[
    for (final TrainingDay d in days)
      if (!d.day.isBefore(from) && !d.day.isAfter(today)) d,
  ];
  return List<TrainingDay>.unmodifiable(
    List<TrainingDay>.of(base)..sort(
      (TrainingDay a, TrainingDay b) => _stableCompare(
        base,
        a,
        b,
        (TrainingDay x, TrainingDay y) => y.day.compareTo(x.day),
      ),
    ),
  );
}

/// „N von M Tagen“ oder der Zustand „Termin heute“.
class TrainingRatio {
  const TrainingRatio._({
    required this.appointmentToday,
    required this.trainingDays,
    required this.dayCount,
  });

  /// Der Zählzeitraum ist leer (letzter Termin heute): kein „0 von 0“.
  final bool appointmentToday;

  /// Trainingstage, nie mehr als [dayCount].
  final int trainingDays;

  /// Kalendertage von `counted_from` bis heute, heute eingeschlossen.
  final int dayCount;
}

/// Verhältnis aus `counted_from` und dem Tag der Uhr. Liegt `counted_from`
/// nach [today] (Termin heute oder Uhr zurückgestellt), ist es der Zustand
/// „Termin heute“. Mehr Trainingstage als Kalendertage werden gekappt.
TrainingRatio trainingRatio(TrainingSince t, LocalDay today) {
  final int days = t.countedFrom.daysUntil(today) + 1;
  if (days <= 0) {
    return const TrainingRatio._(
      appointmentToday: true,
      trainingDays: 0,
      dayCount: 0,
    );
  }
  final int done = t.trainingDays < 0
      ? 0
      : (t.trainingDays > days ? days : t.trainingDays);
  return TrainingRatio._(
    appointmentToday: false,
    trainingDays: done,
    dayCount: days,
  );
}

/// Tage seit dem letzten Termin (Kopf-Karte „Letzter Termin vor N Tagen“,
/// UTC-Tag); `null` ohne Termin oder bei einem Termin in der Zukunft.
int? daysSinceAppointment(DateTime? lastAppointmentAt, LocalDay today) {
  if (lastAppointmentAt == null) return null;
  final int d = utcDayOf(lastAppointmentAt).daysUntil(today);
  return d < 0 ? null : d;
}

/// Der gemeldete Streak ist älter als gestern: dann steht sein Stand dabei.
/// Ohne Tag `false`.
bool streakIsStale(LocalDay? streakLocalDay, LocalDay today) =>
    streakLocalDay != null && streakLocalDay.daysUntil(today) > 1;

/// Übersprungene Übungen, neueste zuerst; bei gleichem Tag Eingabereihenfolge.
List<SkippedExercise> skippedNewestFirst(Iterable<SkippedExercise> skipped) {
  final List<SkippedExercise> in0 = List<SkippedExercise>.of(skipped);
  final Map<SkippedExercise, int> index = <SkippedExercise, int>{
    for (int i = 0; i < in0.length; i++) in0[i]: i,
  };
  return List<SkippedExercise>.unmodifiable(
    List<SkippedExercise>.of(in0)..sort((SkippedExercise a, SkippedExercise b) {
      final int c = b.localDay.compareTo(a.localDay);
      return c != 0 ? c : index[a]!.compareTo(index[b]!);
    }),
  );
}

// ---------------------------------------------------------------------------
// Kachel 5: Übungen gut/schlecht
// ---------------------------------------------------------------------------

/// Bewertung, schlechteste zuerst.
enum ExerciseRating { pain, hard, right, easy }

/// Bewertungen einer Übung. Eine Zeile von `v_exercise_feedback` ist **ein
/// Tag** einer Übung ([lastLocalDay] = dieser Tag); [mergeExerciseFeedback]
/// fasst die Tage zu einer Übung zusammen. [exerciseId] ist der `exercise_key`
/// der Sicht (`exercise_id`, sonst `plan_item_id`).
class ExerciseFeedback {
  const ExerciseFeedback({
    required this.exerciseId,
    required this.exerciseName,
    this.easyCount = 0,
    this.rightCount = 0,
    this.hardCount = 0,
    this.painCount = 0,
    this.weightIncreasedCount = 0,
    this.lastLocalDay,
  });

  factory ExerciseFeedback.fromViewRow(Json j) {
    int count(String key) {
      final int v = optInt(j, key, 0);
      if (v < 0) unreadable('$key: negativ');
      return v;
    }

    return ExerciseFeedback(
      exerciseId: reqString(j, 'exercise_key'),
      exerciseName: optString(j, 'exercise_name', ''),
      easyCount: count('easy_count'),
      rightCount: count('right_count'),
      hardCount: count('hard_count'),
      painCount: count('pain_count'),
      weightIncreasedCount: count('weight_increased_count'),
      lastLocalDay: optDay(j, 'local_day'),
    );
  }

  final String exerciseId;
  final String exerciseName;
  final int easyCount;
  final int rightCount;
  final int hardCount;
  final int painCount;
  final int weightIncreasedCount;
  final LocalDay? lastLocalDay;

  int get ratingCount => easyCount + rightCount + hardCount + painCount;

  /// Anzahl zu einer Bewertung.
  int countOf(ExerciseRating r) => switch (r) {
    ExerciseRating.pain => painCount,
    ExerciseRating.hard => hardCount,
    ExerciseRating.right => rightCount,
    ExerciseRating.easy => easyCount,
  };

  /// Die Bewertung der Kachel: Schmerz, sonst schwer; hat die Übung beides
  /// nicht, die häufigere von „passend“ und „leicht“, bei Gleichstand
  /// „passend“. `null` ohne jede Bewertung.
  ExerciseRating? get headline {
    if (painCount > 0) return ExerciseRating.pain;
    if (hardCount > 0) return ExerciseRating.hard;
    if (rightCount == 0 && easyCount == 0) return null;
    return easyCount > rightCount ? ExerciseRating.easy : ExerciseRating.right;
  }

  @override
  String toString() => 'ExerciseFeedback';
}

/// Übungen im Zeitraum „letzte 30 Tage“: wer zuletzt davor bewertet wurde,
/// entfällt. Die Zählung selbst liefert die Sicht schon gefenstert; das ist
/// nur die zweite Sicherung (ohne Tag bleibt die Übung).
List<ExerciseFeedback> feedbackInWindow(
  Iterable<ExerciseFeedback> rows,
  LocalDay today, {
  int days = kExerciseFeedbackWindowDays,
}) {
  final LocalDay from = today.addDays(1 - days);
  return <ExerciseFeedback>[
    for (final ExerciseFeedback f in rows)
      if (f.lastLocalDay == null || !f.lastLocalDay!.isBefore(from)) f,
  ];
}

/// Fasst Tageszeilen derselben Übung (gleicher [ExerciseFeedback.exerciseId])
/// zusammen: Zähler addiert, jüngster Tag, Name der jüngsten Zeile mit Namen.
/// Die Reihenfolge der ersten Treffer bleibt.
List<ExerciseFeedback> mergeExerciseFeedback(Iterable<ExerciseFeedback> rows) {
  final Map<String, ExerciseFeedback> byKey = <String, ExerciseFeedback>{};
  for (final ExerciseFeedback r in rows) {
    final ExerciseFeedback? old = byKey[r.exerciseId];
    if (old == null) {
      byKey[r.exerciseId] = r;
      continue;
    }
    final bool newer =
        r.lastLocalDay != null &&
        (old.lastLocalDay == null ||
            r.lastLocalDay!.isAfter(old.lastLocalDay!));
    final String name = r.exerciseName.isEmpty
        ? old.exerciseName
        : (old.exerciseName.isEmpty || newer
              ? r.exerciseName
              : old.exerciseName);
    byKey[r.exerciseId] = ExerciseFeedback(
      exerciseId: r.exerciseId,
      exerciseName: name,
      easyCount: old.easyCount + r.easyCount,
      rightCount: old.rightCount + r.rightCount,
      hardCount: old.hardCount + r.hardCount,
      painCount: old.painCount + r.painCount,
      weightIncreasedCount: old.weightIncreasedCount + r.weightIncreasedCount,
      lastLocalDay: newer ? r.lastLocalDay : old.lastLocalDay,
    );
  }
  return List<ExerciseFeedback>.unmodifiable(byKey.values);
}

/// Die Übungen der Kachel „letzte 30 Tage“: Tageszeilen im Fenster, je Übung
/// zusammengefasst. Reihenfolge und Kürzung: [orderExerciseFeedback],
/// [exerciseFeedbackTile].
List<ExerciseFeedback> exerciseFeedbackOfDays(
  Iterable<ExerciseFeedback> dayRows,
  LocalDay today,
) => mergeExerciseFeedback(feedbackInWindow(dayRows, today));

/// Reihenfolge der Übungen: Anzahl Schmerz, dann Anzahl schwer (je
/// absteigend), dann Name (ohne Beachtung der Groß- und Kleinschreibung), dann
/// ID. Übungen ohne Bewertung entfallen.
List<ExerciseFeedback> orderExerciseFeedback(Iterable<ExerciseFeedback> rows) {
  final List<ExerciseFeedback> out = <ExerciseFeedback>[
    for (final ExerciseFeedback f in rows)
      if (f.ratingCount > 0) f,
  ];
  out.sort((ExerciseFeedback a, ExerciseFeedback b) {
    int c = b.painCount.compareTo(a.painCount);
    if (c != 0) return c;
    c = b.hardCount.compareTo(a.hardCount);
    if (c != 0) return c;
    c = a.exerciseName.toLowerCase().compareTo(b.exerciseName.toLowerCase());
    return c != 0 ? c : a.exerciseId.compareTo(b.exerciseId);
  });
  return List<ExerciseFeedback>.unmodifiable(out);
}

/// Inhalt der Kachel: die ersten [max] Übungen und die Zahl der weiteren.
class ExerciseFeedbackTile {
  const ExerciseFeedbackTile({required this.shown, required this.moreCount});

  final List<ExerciseFeedback> shown;
  final int moreCount;

  bool get isEmpty => shown.isEmpty;
}

ExerciseFeedbackTile exerciseFeedbackTile(
  Iterable<ExerciseFeedback> rows, {
  int max = kExerciseTileMax,
}) {
  final List<ExerciseFeedback> ordered = orderExerciseFeedback(rows);
  final int n = ordered.length < max ? ordered.length : max;
  return ExerciseFeedbackTile(
    shown: List<ExerciseFeedback>.unmodifiable(ordered.take(n)),
    moreCount: ordered.length - n,
  );
}

// ---------------------------------------------------------------------------
// Kachel 7: Fragen des Patienten
// ---------------------------------------------------------------------------

/// Eine Frage des Patienten aus Sicht des Physios (alle Verletzungen).
class PracticeQuestion {
  const PracticeQuestion({
    required this.id,
    required this.text,
    required this.status,
    required this.createdAt,
    this.discussedAt,
    this.discussedByName,
    this.injuryId,
    this.injuryLabel,
  });

  /// Zeile von `v_patient_questions`.
  factory PracticeQuestion.fromViewRow(Json j) {
    final QuestionStatus? status = QuestionStatus.fromDb(
      reqString(j, 'status'),
    );
    if (status == null) unreadable('status: unbekannter Wert');
    return PracticeQuestion(
      id: reqString(j, 'id'),
      text: reqString(j, 'text'),
      status: status,
      createdAt: reqInstant(j, 'created_at'),
      discussedAt: optInstant(j, 'discussed_at'),
      discussedByName: optStringOrNull(j, 'discussed_by_name'),
      injuryId: optStringOrNull(j, 'injury_id'),
      injuryLabel: optStringOrNull(j, 'injury_label'),
    );
  }

  final String id;
  final String text;
  final QuestionStatus status;
  final DateTime createdAt;
  final DateTime? discussedAt;

  /// Verletzung, bei der die Frage entstand.
  final String? injuryId;
  final String? injuryLabel;

  /// Name des Physios, der sie als besprochen markiert hat; `null` unbekannt.
  final String? discussedByName;

  bool get isOpen => status == QuestionStatus.open;

  /// Kopie mit anderem Status (sofortiges Umschalten, Zurückstellen bei
  /// Fehler); „offen“ löscht Zeit und Physio.
  PracticeQuestion withDiscussed(
    bool discussed, {
    DateTime? at,
    String? byName,
  }) => PracticeQuestion(
    id: id,
    text: text,
    status: discussed ? QuestionStatus.discussed : QuestionStatus.open,
    createdAt: createdAt,
    discussedAt: discussed ? at : null,
    discussedByName: discussed ? byName : null,
    injuryId: injuryId,
    injuryLabel: injuryLabel,
  );

  @override
  String toString() => 'PracticeQuestion($id)';
}

int _stableCompare<T>(List<T> original, T a, T b, int Function(T, T) primary) {
  final int c = primary(a, b);
  return c != 0 ? c : original.indexOf(a).compareTo(original.indexOf(b));
}

/// Offene Fragen, älteste zuerst.
List<PracticeQuestion> openQuestionsOldestFirst(
  Iterable<PracticeQuestion> all,
) {
  final List<PracticeQuestion> open = <PracticeQuestion>[
    for (final PracticeQuestion q in all)
      if (q.isOpen) q,
  ];
  final List<PracticeQuestion> base = List<PracticeQuestion>.of(open);
  open.sort(
    (PracticeQuestion a, PracticeQuestion b) => _stableCompare(
      base,
      a,
      b,
      (PracticeQuestion x, PracticeQuestion y) =>
          x.createdAt.compareTo(y.createdAt),
    ),
  );
  return List<PracticeQuestion>.unmodifiable(open);
}

/// Besprochene Fragen, neueste zuerst (nach Zeitpunkt des Besprechens, sonst
/// des Stellens).
List<PracticeQuestion> discussedQuestionsNewestFirst(
  Iterable<PracticeQuestion> all,
) {
  final List<PracticeQuestion> done = <PracticeQuestion>[
    for (final PracticeQuestion q in all)
      if (!q.isOpen) q,
  ];
  final List<PracticeQuestion> base = List<PracticeQuestion>.of(done);
  done.sort(
    (PracticeQuestion a, PracticeQuestion b) => _stableCompare(
      base,
      a,
      b,
      (PracticeQuestion x, PracticeQuestion y) => (y.discussedAt ?? y.createdAt)
          .compareTo(x.discussedAt ?? x.createdAt),
    ),
  );
  return List<PracticeQuestion>.unmodifiable(done);
}

/// Inhalt der Kachel: Zahl offener Fragen und die [kQuestionTileMax] ältesten.
class QuestionTile {
  const QuestionTile({required this.openCount, required this.oldestOpen});

  final int openCount;
  final List<PracticeQuestion> oldestOpen;

  bool get isEmpty => openCount == 0;
}

QuestionTile questionTile(
  Iterable<PracticeQuestion> all, {
  int max = kQuestionTileMax,
}) {
  final List<PracticeQuestion> open = openQuestionsOldestFirst(all);
  return QuestionTile(
    openCount: open.length,
    oldestOpen: List<PracticeQuestion>.unmodifiable(open.take(max)),
  );
}

// ---------------------------------------------------------------------------
// Kachel 8: Notizen
// ---------------------------------------------------------------------------

/// Eine Notiz der Praxis (nur Physios sehen sie; nicht änderbar).
class PracticeNote {
  const PracticeNote({
    required this.id,
    required this.text,
    required this.createdAt,
    this.authorName,
    this.injuryId,
    this.injuryLabel,
  });

  /// Zeile von `v_practice_notes`.
  factory PracticeNote.fromViewRow(Json j) => PracticeNote(
    id: reqString(j, 'id'),
    text: reqString(j, 'text'),
    createdAt: reqInstant(j, 'created_at'),
    authorName: optStringOrNull(j, 'author_name'),
    injuryId: optStringOrNull(j, 'injury_id'),
    injuryLabel: optStringOrNull(j, 'injury_label'),
  );

  final String id;
  final String text;
  final DateTime createdAt;

  /// `null`: Autor gelöscht oder unbekannt („Physio der Praxis“).
  final String? authorName;

  /// Verletzung, bei der die Notiz entstand (für „· Kreuzband“ bei Notizen
  /// einer früheren Verletzung).
  final String? injuryId;
  final String? injuryLabel;

  @override
  String toString() => 'PracticeNote($id)';
}

/// Notizen, neueste zuerst; bei gleichem Zeitpunkt Eingabereihenfolge.
List<PracticeNote> notesNewestFirst(Iterable<PracticeNote> notes) {
  final List<PracticeNote> base = List<PracticeNote>.of(notes);
  return List<PracticeNote>.unmodifiable(
    List<PracticeNote>.of(base)..sort(
      (PracticeNote a, PracticeNote b) => _stableCompare(
        base,
        a,
        b,
        (PracticeNote x, PracticeNote y) => y.createdAt.compareTo(x.createdAt),
      ),
    ),
  );
}

/// Die neueste Notiz oder `null`.
PracticeNote? latestNote(Iterable<PracticeNote> notes) {
  final List<PracticeNote> ordered = notesNewestFirst(notes);
  return ordered.isEmpty ? null : ordered.first;
}

/// Bei einer Notiz aus einer früheren Verletzung steht deren Name dabei.
bool noteShowsInjury(PracticeNote note, String? activeInjuryId) =>
    note.injuryLabel != null &&
    note.injuryId != null &&
    note.injuryId != activeInjuryId;
