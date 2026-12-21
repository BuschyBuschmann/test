// Tages-Check-up (Plan F2-6, 2, 8.6; Brief-Ergänzung 5, Abschnitt 3): die
// sechs Fragen, der Entwurf im Speicher, die Antworten des Tages, die
// Check-up-ID aus Patient und Tag und die Stufe der Karte auf Heute. Reine
// Dart-Logik ohne Flutter (KONVENTIONEN 3); keine Texte, die Uhr kommt nur
// als Parameter (Regel 17).
//
// **Nicht** `CheckupEntry`/`CheckupDraft` aus `session_checkup_draft.dart`:
// das ist der Check-up nach der Einheit. Hier eigene Namen, damit es keine
// zwei Bedeutungen gibt.
//
// Vertrag mit `submit_daily_checkup` (Migration 09, Fabrik
// `dailyCheckupEntry`): `pain` 0 bis 10, `wellbeing`/`motivation`/`mood` 1 bis
// 5, `swelling` 0 bis 3, `limitations` aus `none|mild|marked|severe`; alle
// sechs sind Pflicht. Die Antworten (auch der Schmerz) liegen lokal nur im
// Dokument des heutigen Tages (`curaone.checkup.v1`) und gehen nie in Logs.
import 'clock.dart';
import 'ids.dart';
import 'json_support.dart';
import 'outbox.dart';

/// Gleichbleibende ID des Tages-Check-ups (Risiko 3 im Plan): aus **Patient
/// und Tag** abgeleitet. Die ID ist global Primärschlüssel; ohne den
/// Patienten-Anteil würde `23505` („Erfolg“ der Warteschlange) fremde
/// Check-ups still verschlucken. Keine Gesundheitsdaten in der ID.
String dailyCheckupIdFor(String patientId, LocalDay localDay) =>
    uuidFromSeed('daily|$patientId|$localDay');

/// Die sechs Fragen in der Reihenfolge des Sheets (Ergänzung 5, 3.2).
enum DailyCheckupQuestion {
  wellbeing,
  pain,
  swelling,
  motivation,
  limitations,
  mood;

  /// 1-basierte Nummer („Frage N von 6“).
  int get number => index + 1;
}

/// Zahl der Fragen („Frage N von 6“).
const int kDailyCheckupQuestionCount = 6;

/// „Wie sehr schränkt dich die Verletzung ein?“ (O-19): vier Stufen; [wire]
/// ist der Wert der Datenbank.
enum DailyLimitation {
  none('none'),
  mild('mild'),
  marked('marked'),
  severe('severe');

  const DailyLimitation(this.wire);
  final String wire;

  static DailyLimitation? fromWire(String? wire) {
    for (final DailyLimitation l in DailyLimitation.values) {
      if (l.wire == wire) return l;
    }
    return null;
  }
}

bool _inRange(int? v, int min, int max) => v != null && v >= min && v <= max;

/// Alle sechs Antworten eines Tages (vollständig, Wertebereiche geprüft).
class DailyCheckupAnswers {
  DailyCheckupAnswers({
    required this.wellbeing,
    required this.pain,
    required this.swelling,
    required this.motivation,
    required this.limitations,
    required this.mood,
  }) : assert(_inRange(wellbeing, 1, 5)),
       assert(_inRange(pain, 0, 10)),
       assert(_inRange(swelling, 0, 3)),
       assert(_inRange(motivation, 1, 5)),
       assert(_inRange(mood, 1, 5));

  /// Aus dem lokalen Dokument; Werte außerhalb des Bereichs sind unlesbar.
  factory DailyCheckupAnswers.fromJson(Json j) {
    int field(String key, int min, int max) {
      final int v = reqInt(j, key);
      if (v < min || v > max) unreadable('$key: außerhalb des Bereichs');
      return v;
    }

    final DailyLimitation? limitations = DailyLimitation.fromWire(
      reqString(j, 'limitations'),
    );
    if (limitations == null) unreadable('limitations: unbekannter Wert');
    return DailyCheckupAnswers(
      wellbeing: field('wellbeing', 1, 5),
      pain: field('pain', 0, 10),
      swelling: field('swelling', 0, 3),
      motivation: field('motivation', 1, 5),
      limitations: limitations,
      mood: field('mood', 1, 5),
    );
  }

  /// Wohlbefinden 1 (sehr schlecht) bis 5 (sehr gut).
  final int wellbeing;

  /// Schmerz 0 bis 10; Grundlage der Kürzung (`kPainShorteningThreshold`).
  final int pain;

  /// Schwellung 0 (keine) bis 3 (stark).
  final int swelling;
  final int motivation;
  final DailyLimitation limitations;

  /// Stimmung 1 bis 5. Keine Reaktion der App darauf (C-3).
  final int mood;

  Json toJson() => <String, Object?>{
    'wellbeing': wellbeing,
    'pain': pain,
    'swelling': swelling,
    'motivation': motivation,
    'limitations': limitations.wire,
    'mood': mood,
  };

  @override
  bool operator ==(Object other) =>
      other is DailyCheckupAnswers &&
      other.wellbeing == wellbeing &&
      other.pain == pain &&
      other.swelling == swelling &&
      other.motivation == motivation &&
      other.limitations == limitations &&
      other.mood == mood;

  @override
  int get hashCode =>
      Object.hash(wellbeing, pain, swelling, motivation, limitations, mood);
}

/// Entwurf des Tages-Check-ups im Speicher (Ergänzung 5, 3.5: bis App-Ende
/// bzw. Tagesende, nicht auf dem Gerät). Unveränderlich; jede Änderung liefert
/// einen neuen Entwurf. [localDay] ist der Tag des **Öffnens**: der Check-up
/// trägt ihn auch dann, wenn der Tag vor dem Senden wechselt (L5-A3).
class DailyCheckupDraft {
  const DailyCheckupDraft._({
    required this.localDay,
    this.wellbeing,
    this.pain,
    this.swelling,
    this.motivation,
    this.limitations,
    this.mood,
  });

  /// Leerer Entwurf für den Tag [localDay].
  const DailyCheckupDraft.start(this.localDay)
    : wellbeing = null,
      pain = null,
      swelling = null,
      motivation = null,
      limitations = null,
      mood = null;

  final LocalDay localDay;
  final int? wellbeing;
  final int? pain;
  final int? swelling;
  final int? motivation;
  final DailyLimitation? limitations;
  final int? mood;

  DailyCheckupDraft _copy({
    int? wellbeing,
    int? pain,
    int? swelling,
    int? motivation,
    DailyLimitation? limitations,
    int? mood,
  }) => DailyCheckupDraft._(
    localDay: localDay,
    wellbeing: wellbeing ?? this.wellbeing,
    pain: pain ?? this.pain,
    swelling: swelling ?? this.swelling,
    motivation: motivation ?? this.motivation,
    limitations: limitations ?? this.limitations,
    mood: mood ?? this.mood,
  );

  // Werte außerhalb des Bereichs bleiben ohne Wirkung. Eine gewählte Stufe
  // lässt sich nur durch eine andere ersetzen, nie aufheben (Pflichtfrage,
  // Ergänzung 5, 3.2).
  DailyCheckupDraft withWellbeing(int v) =>
      _inRange(v, 1, 5) ? _copy(wellbeing: v) : this;
  DailyCheckupDraft withPain(int v) =>
      _inRange(v, 0, 10) ? _copy(pain: v) : this;
  DailyCheckupDraft withSwelling(int v) =>
      _inRange(v, 0, 3) ? _copy(swelling: v) : this;
  DailyCheckupDraft withMotivation(int v) =>
      _inRange(v, 1, 5) ? _copy(motivation: v) : this;
  DailyCheckupDraft withLimitations(DailyLimitation v) => _copy(limitations: v);
  DailyCheckupDraft withMood(int v) =>
      _inRange(v, 1, 5) ? _copy(mood: v) : this;

  /// Ist die Frage [q] beantwortet?
  bool isAnswered(DailyCheckupQuestion q) => switch (q) {
    DailyCheckupQuestion.wellbeing => wellbeing != null,
    DailyCheckupQuestion.pain => pain != null,
    DailyCheckupQuestion.swelling => swelling != null,
    DailyCheckupQuestion.motivation => motivation != null,
    DailyCheckupQuestion.limitations => limitations != null,
    DailyCheckupQuestion.mood => mood != null,
  };

  /// Zahl der beantworteten Fragen (0 bis 6).
  int get answeredCount => <DailyCheckupQuestion>[
    for (final DailyCheckupQuestion q in DailyCheckupQuestion.values)
      if (isAnswered(q)) q,
  ].length;

  /// Begonnen (mindestens eine Antwort): die Karte zeigt „Frage N von 6“ und
  /// „Weiter“ (Ergänzung 5, 2.3).
  bool get isStarted => answeredCount > 0;

  /// Erste unbeantwortete Frage in der Reihenfolge des Sheets; `null`, wenn
  /// alle beantwortet sind.
  DailyCheckupQuestion? get firstOpenQuestion {
    for (final DailyCheckupQuestion q in DailyCheckupQuestion.values) {
      if (!isAnswered(q)) return q;
    }
    return null;
  }

  /// „Speichern“ erst bei sechs Antworten (L5-A1).
  bool get isComplete => answeredCount == kDailyCheckupQuestionCount;

  /// Die vollständigen Antworten; `null`, solange etwas fehlt.
  DailyCheckupAnswers? get answers {
    if (!isComplete) return null;
    return DailyCheckupAnswers(
      wellbeing: wellbeing!,
      pain: pain!,
      swelling: swelling!,
      motivation: motivation!,
      limitations: limitations!,
      mood: mood!,
    );
  }

  /// ID dieses Check-ups für [patientId] ([dailyCheckupIdFor]).
  String checkupId(String patientId) => dailyCheckupIdFor(patientId, localDay);

  /// Eintrag der Warteschlange (`submit_daily_checkup`); `null`, solange der
  /// Entwurf unvollständig ist. Nur gebaut, nicht eingereiht (der Schreibweg
  /// kommt mit dem Repository).
  OutboxEntry? toEntry({
    required String entryId,
    required DateTime now,
    required String patientId,
  }) {
    final DailyCheckupAnswers? a = answers;
    if (a == null) return null;
    return dailyCheckupEntry(
      entryId: entryId,
      now: now,
      checkupId: checkupId(patientId),
      localDay: localDay,
      pain: a.pain,
      wellbeing: a.wellbeing,
      motivation: a.motivation,
      swelling: a.swelling,
      limitations: a.limitations.wire,
      mood: a.mood,
    );
  }
}

/// Stufe der Karte auf Heute (nicht zu verwechseln mit
/// `CheckupEntryStatus`, dem Eintrag zur Einheit).
///
/// `open`: noch nichts entschieden · `dismissed`: „Heute nicht“ (nur lokal) ·
/// `sending`: beantwortet, noch nicht eingereiht bestätigt bzw. wird gesendet ·
/// `waiting`: nach einem Fehlversuch in der Warteschlange · `done`: gesendet.
enum DailyCheckupStage {
  open,
  dismissed,
  sending,
  waiting,
  done;

  static DailyCheckupStage? fromName(String? name) {
    for (final DailyCheckupStage s in DailyCheckupStage.values) {
      if (s.name == name) return s;
    }
    return null;
  }

  /// Beantwortet (Antworten liegen vor und gelten für den Tag).
  bool get isAnswered => this == sending || this == waiting || this == done;
}

/// Zustand des Tages-Check-ups für einen Tag: Stufe, heutige Antworten und
/// der offene feste Hinweis. Das ist das, was `curaone.checkup.v1` hält.
/// Übergänge sind rein; ein unzulässiger Übergang lässt den Zustand
/// unverändert (idempotent bei Doppeltipp).
class DailyCheckupDay {
  const DailyCheckupDay({
    required this.day,
    this.stage = DailyCheckupStage.open,
    this.answers,
    this.warningNotice = false,
  }) : assert(
         answers != null ||
             !(stage == DailyCheckupStage.sending ||
                 stage == DailyCheckupStage.waiting ||
                 stage == DailyCheckupStage.done),
       );

  /// Noch nichts entschieden am Tag [day].
  const DailyCheckupDay.open(this.day)
    : stage = DailyCheckupStage.open,
      answers = null,
      warningNotice = false;

  /// Aus dem lokalen Dokument; Widersprüche (beantwortet ohne Antworten,
  /// Antworten ohne beantwortete Stufe, Hinweis ohne Antworten) sind
  /// unlesbar.
  factory DailyCheckupDay.fromJson(Json j) {
    final DailyCheckupStage? stage = DailyCheckupStage.fromName(
      reqString(j, 'stage'),
    );
    if (stage == null) unreadable('checkup.stage: unbekannt');
    final Json? raw = optJson(j, 'answers');
    final DailyCheckupAnswers? answers = raw == null
        ? null
        : DailyCheckupAnswers.fromJson(raw);
    if (stage.isAnswered != (answers != null)) {
      unreadable('checkup: Stufe und Antworten passen nicht zusammen');
    }
    final bool notice = optBool(j, 'warningNotice', false);
    if (notice && answers == null) {
      unreadable('checkup: Hinweis ohne Antworten');
    }
    return DailyCheckupDay(
      day: reqDay(j, 'day'),
      stage: stage,
      answers: answers,
      warningNotice: notice,
    );
  }

  final LocalDay day;
  final DailyCheckupStage stage;

  /// Nur ab beantworteter Stufe.
  final DailyCheckupAnswers? answers;

  /// Der feste Hinweis ist angezeigt zu werden, aber noch nicht quittiert
  /// (L5-A7); nur nach `warning_raised = true`.
  final bool warningNotice;

  Json toJson() => <String, Object?>{
    'day': day.toString(),
    'stage': stage.name,
    if (answers != null) 'answers': answers!.toJson(),
    if (warningNotice) 'warningNotice': true,
  };

  DailyCheckupDay _next(DailyCheckupStage stage, {bool? warningNotice}) =>
      DailyCheckupDay(
        day: day,
        stage: stage,
        answers: answers,
        warningNotice: warningNotice ?? this.warningNotice,
      );

  /// Die Karte steht offen oben auf Heute (weder beantwortet noch
  /// weggeklickt).
  bool get isCardOpen => stage == DailyCheckupStage.open;

  /// Ein Beantworten ist möglich: offen, oder nach „Heute nicht“ noch am
  /// selben Tag (A5).
  bool get canAnswer =>
      stage == DailyCheckupStage.open || stage == DailyCheckupStage.dismissed;

  /// „Heute nicht“: nur lokal, nur aus `open`.
  DailyCheckupDay dismiss() => stage == DailyCheckupStage.open
      ? _next(DailyCheckupStage.dismissed)
      : this;

  /// „Rückgängig“ nach „Heute nicht“: `dismissed` → `open`, die Karte steht
  /// wieder da (Ergänzung 5, 2.3). Aus jeder anderen Stufe wirkungslos.
  DailyCheckupDay reopen() =>
      stage == DailyCheckupStage.dismissed ? DailyCheckupDay.open(day) : this;

  /// Antworten gespeichert (Sheet „Fertig“): aus `open` oder `dismissed` nach
  /// `sending`; danach nicht mehr (ein zweiter Check-up am Tag ist nicht
  /// vorgesehen).
  DailyCheckupDay answered(DailyCheckupAnswers a) => canAnswer
      ? DailyCheckupDay(day: day, stage: DailyCheckupStage.sending, answers: a)
      : this;

  /// Ein Fehlversuch: `sending` → `waiting`.
  DailyCheckupDay markWaiting() => stage == DailyCheckupStage.sending
      ? _next(DailyCheckupStage.waiting)
      : this;

  /// Zurück ins Senden (neuer Versuch): `waiting` → `sending`.
  DailyCheckupDay markSending() => stage == DailyCheckupStage.waiting
      ? _next(DailyCheckupStage.sending)
      : this;

  /// Gesendet; [warningRaised] aus `warning_raised`. Der Hinweis wird nur
  /// beim ersten Übergang nach `done` gesetzt; eine Wiederholung (schon
  /// `done`) ändert nichts, `already_submitted` liefert kein `true`
  /// (L5-A7).
  DailyCheckupDay markSent({bool warningRaised = false}) =>
      stage.isAnswered && stage != DailyCheckupStage.done
      ? _next(DailyCheckupStage.done, warningNotice: warningRaised)
      : this;

  /// Hinweis quittiert (weggeklickt); bleibt lokal.
  DailyCheckupDay acknowledgeNotice() =>
      warningNotice ? _next(stage, warningNotice: false) : this;

  /// Schmerz des Tages für die Kürzung; `null` ohne Antworten oder für einen
  /// anderen Tag als [today] (die Antworten gelten nur für ihren Tag).
  int? painFor(LocalDay today) => day == today ? answers?.pain : null;
}
