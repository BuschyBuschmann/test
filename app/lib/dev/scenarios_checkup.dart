// Szenarien „Tages-Check-up, Warnzeichen-Hinweis, Kürzung, Frage an meinen
// Physio“ (F2-6d; Plan f2-6, Brief E-V3-9). Präfixe `dc-`, `kz-`, `fq-`.
//
// Alle Szenarien sind App-Szenarien im **Backend-Modus** (`AppSeed.bound`) wie
// die `sh-*` und `se-*`: die echte App mit gebundenem Patienten, Sitzung über
// einem Fake-Backend im Arbeitsspeicher, Start auf Heute. Karte, Sheet, „Heute
// nicht“, Hinweis, Kürzung, Profil-Zeile und Frage-Seite entstehen über die
// echten Wege (Tipps auf Screenreader-Labels, Tippen im Textfeld); nur der
// Ausgang des Versands (`dailySend`, `questionSend`), die dem Server schon
// bekannten Fragen (`serverQuestions`) und der Tageswechsel (`daysAfterTaps`)
// sind vorbereitet. Das Fake-Backend wertet die Warnregeln wie Migration 09
// aus: Schmerz 7 oder Schwellung 3 melden `warning_raised`, eine einzelne
// schlechte Stimmung nicht.
//
// Plan (Heute ist Mittwoch, 7. Oktober 2026, Zeitwahl 20 Minuten, wie `sh-*`):
// - **Kniebeuge am Stuhl** 3 × 20 Wiederholungen (6 Minuten), mit einer
//   leichteren Variante (3 × 10) beim Physio hinterlegt (Plan „Variante“);
//   im Plan „ohne Variante“ fehlt sie.
// - **Wandsitzen** 3 × 2 Minuten (8 Minuten).
// - Brücke (7 Minuten) passt nicht mehr hinein: Tausch-Kandidat.
//
// Ab Schmerz 6 (Kürzung, halbe Zeitwahl = 10 Minuten) zeigt Heute „Heute etwas
// kürzer“: Plan „Variante“: Kniebeuge als leichtere Variante, Wandsitzen
// 2 × 2 Min statt 3 × 2 Min; Plan „ohne Variante“: beide gekürzt („2 × 20 statt
// 3 × 20“).
import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/day_program.dart' show ShortenedInfo;
import '../logic/exercise_duration.dart';
import '../logic/fallback_today.dart' show shortenItem;
import '../logic/framework.dart';
import '../logic/plan_today_view.dart';
import '../theme/cura_component_metrics.dart' show CuraTodayDim;
import 'preview_backend.dart';
import 'preview_script.dart';
import 'preview_texts.dart';
import 'scenario_core.dart';
import 'scenario_support.dart';

// ---------------------------------------------------------------------------
// Plan
// ---------------------------------------------------------------------------

const Map<String, String> _names = <String, String>{
  'i1': 'Kniebeuge am Stuhl',
  'i2': 'Wandsitzen',
  'i3': 'Brücke',
  'i5': 'Kniebeuge am Stuhl leicht',
};

/// Positionen der Phase `p2`; ohne [variant] fehlt die leichtere Variante.
List<PlanItem> _items({required bool variant}) => <PlanItem>[
  const PlanItem(
    id: 'i1',
    phaseId: 'p2',
    exerciseId: 'ex-i1',
    position: 0,
    sets: 3,
    reps: 20,
  ),
  const PlanItem(
    id: 'i2',
    phaseId: 'p2',
    exerciseId: 'ex-i2',
    position: 1,
    sets: 3,
    durationSec: 120,
  ),
  const PlanItem(
    id: 'i3',
    phaseId: 'p2',
    exerciseId: 'ex-i3',
    position: 2,
    sets: 3,
    durationSec: 90,
  ),
  if (variant)
    const PlanItem(
      id: 'i5',
      phaseId: 'p2',
      exerciseId: 'ex-i5',
      position: 4,
      sets: 3,
      reps: 10,
      easierVariantOf: 'i1',
    ),
];

Framework _framework(
  ScenarioEnv env, {
  bool variant = true,
  List<PatientQuestion> questions = const <PatientQuestion>[],
}) {
  final LocalDay today = scenarioToday(env);
  final LocalDay reference = today.addDays(-7 * 5);
  return Framework(
    patient: PatientInfo(
      id: kPreviewPatientId,
      firstName: PreviewTexts.nameValue,
      boundAt: env.now.toUtc().subtract(const Duration(days: 60)),
    ),
    injury: Injury(
      id: 'injury-1',
      label: PreviewTexts.boundInjury,
      referenceDate: reference,
      startedOn: reference,
    ),
    plan: Plan(
      id: 'plan-1',
      injuryId: 'injury-1',
      version: 1,
      currentPhaseId: 'p2',
      closed: false,
      phases: <Phase>[
        for (int i = 0; i < 3; i++)
          Phase(
            id: 'p${i + 1}',
            position: i,
            title: S.icebergPhaseTab(i + 1),
            plannedWeeks: 4,
          ),
      ],
      items: _items(variant: variant),
    ),
    exercises: <Exercise>[
      for (final MapEntry<String, String> e in _names.entries)
        Exercise(
          id: 'ex-${e.key}',
          name: e.value,
          description:
              'Aufrecht stehen, Füße hüftbreit. Langsam beugen und wieder '
              'strecken, das Knie bleibt über dem Fuß.',
          materials: const <String>['Stuhl'],
          locations: const <String>['home'],
        ),
    ],
    treaters: const <Treater>[],
    appointments: const <Appointment>[],
    history: const <HistoryEntry>[],
    questions: questions,
  );
}

/// Phase 1 erledigt, Phase 2: Woche 1 erledigt, Woche 2 begonnen (wie `sh-*`).
final List<String> _done = <String>[
  for (int w = 1; w <= 4; w++) ...<String>[
    for (int d = 1; d <= 3; d++) 'p1-w$w-d$d',
    'p1-w$w-goal',
  ],
  'p1-end',
  for (int d = 1; d <= 3; d++) 'p2-w1-d$d',
  'p2-w1-goal',
  'p2-w2-d1',
];

// ---------------------------------------------------------------------------
// Fragen, die der Server schon kennt
// ---------------------------------------------------------------------------

/// Zwei offene und eine besprochene Frage (Mittag UTC: der Tag stimmt in
/// jeder Zeitzone).
List<PatientQuestion> _serverQuestions({
  bool open = true,
  bool discussed = true,
}) => <PatientQuestion>[
  if (discussed)
    PatientQuestion(
      id: '33333333-3333-4333-8333-333333333301',
      text: 'Darf ich schon wieder leicht joggen?',
      createdAt: DateTime.utc(2026, 9, 28, 12),
      status: QuestionStatus.discussed,
      discussedAt: DateTime.utc(2026, 10, 1, 12),
    ),
  if (open) ...<PatientQuestion>[
    PatientQuestion(
      id: '33333333-3333-4333-8333-333333333302',
      text: 'Ist ein leichtes Ziehen hinter dem Knie nach dem Training normal?',
      createdAt: DateTime.utc(2026, 10, 2, 12),
      status: QuestionStatus.open,
    ),
    PatientQuestion(
      id: '33333333-3333-4333-8333-333333333303',
      text: 'Wie lange soll ich die Bandage noch tragen?',
      createdAt: DateTime.utc(2026, 10, 5, 12),
      status: QuestionStatus.open,
    ),
  ],
];

// ---------------------------------------------------------------------------
// Wege
// ---------------------------------------------------------------------------

/// Profil -> Darstellung -> Kartenstapel, Sheet schließen, zurück zu Heute
/// (Heute D über den echten Weg, wie `scenarios_today_plan.dart`).
final List<String> _toCards = <String>[
  S.navProfile,
  S.profileRowLabel(S.profileRowDisplay, null),
  S.todayViewCards,
  S.close,
  S.navToday,
];

/// Gesicht [i] (1 bis 5) einer Frage mit den Gesichtern.
String _rate(int i) => S.ratingLabel(
  <String>[S.rating1, S.rating2, S.rating3, S.rating4, S.rating5][i - 1],
  i,
  false,
);

/// Stufe [value] (0 bis 3: keine, leicht, deutlich, stark) der Vierfachwahl.
String _level(int value) => S.stepLabel(
  <String>[
    S.dcLevelNone,
    S.dcLevelMild,
    S.dcLevelMarked,
    S.dcLevelSevere,
  ][value],
  value + 1,
  4,
  false,
);

/// Die Antworten eines Check-ups: Gesichter 1 bis 5, Schmerz 0 bis 10,
/// Schwellung und Einschränkung 0 bis 3 (keine bis stark).
class _Answers {
  const _Answers({
    this.wellbeing = 4,
    this.pain = 3,
    this.swelling = 1,
    this.motivation = 3,
    this.limitations = 1,
    this.mood = 4,
  });

  final int wellbeing;
  final int pain;
  final int swelling;
  final int motivation;
  final int limitations;
  final int mood;

  /// Tipps für Frage [q] (1 bis 6).
  List<String> forQuestion(int q) => switch (q) {
    1 => <String>[_rate(wellbeing)],
    2 =>
      pain == 0
          ? <String>[S.dcPainMinus]
          : <String>[for (int i = 0; i < pain; i++) S.dcPainPlus],
    3 => <String>[_level(swelling)],
    4 => <String>[_rate(motivation)],
    5 => <String>[_level(limitations)],
    _ => <String>[_rate(mood)],
  };
}

/// Karte öffnen und bis Frage [through] kommen: die Fragen davor sind
/// beantwortet („Weiter“), Frage [through] selbst nur mit [answerLast].
List<String> _flow(
  int through, {
  _Answers a = const _Answers(),
  bool answerLast = true,
}) => <String>[
  S.dcGoLabel,
  for (int q = 1; q < through; q++) ...<String>[...a.forQuestion(q), S.dcNext],
  if (answerLast) ...a.forQuestion(through),
];

/// Alle sechs Fragen beantworten und „Fertig“.
List<String> _complete({_Answers a = const _Answers()}) => <String>[
  ..._flow(6, a: a),
  S.dcFinish,
];

/// Antworten mit Schmerz [pain] (sonst Standard).
List<String> _completePain(int pain) => _complete(a: _Answers(pain: pain));

// ---------------------------------------------------------------------------
// Seeds
// ---------------------------------------------------------------------------

AppSeed _seed(
  ScenarioEnv env, {
  bool variant = true,
  List<String> taps = const <String>[],
  bool cards = false,
  bool stale = false,
  RecordSeedMode hide = RecordSeedMode.ready,
  CheckupSendSeed dailySend = CheckupSendSeed.normal,
  QuestionSendSeed questionSend = QuestionSendSeed.normal,
  List<PatientQuestion> serverQuestions = const <PatientQuestion>[],
  bool questionsInCache = false,
  int daysAfterTaps = 0,
  bool focusField = false,
}) {
  final AppState state = boundState(
    pathState(env, streak: streakActive(env), completed: _done),
    env.now,
  );
  return AppSeed(
    state: state,
    bound: BoundSeed(
      framework: _framework(
        env,
        variant: variant,
        questions: questionsInCache
            ? serverQuestions
            : const <PatientQuestion>[],
      ),
      stale: stale,
      record: hide,
      dailySend: dailySend,
      questionSend: questionSend,
      serverQuestions: questionsInCache
          ? const <PatientQuestion>[]
          : serverQuestions,
    ),
    daysAfterTaps: daysAfterTaps,
    focusField: focusField,
    taps: <String>[if (cards) ..._toCards, ...taps],
  );
}

/// Heute (A oder D): Leiste, bei A der Primärknopf (wie `se-today-start`).
Scenario _today(
  String id,
  AppSeedBuilder seed, {
  bool primary = false,
  bool sheet = false,
}) => Scenario(
  id: id,
  app: seed,
  expectsNav: !sheet,
  expectsPrimary: primary,
  primaryBarBelowScale: primary ? CuraTodayDim.buttonAlongFromScale : null,
);

/// Seite ohne Leiste (Frage an meinen Physio, Vollbild).
Scenario _page(
  String id,
  AppSeedBuilder seed, {
  bool loops = false,
  bool keyboard = false,
}) => Scenario(id: id, app: seed, loops: loops, keyboard: keyboard);

// ---------------------------------------------------------------------------
// Beschriftungen für Zeilen der gekürzten Liste
// ---------------------------------------------------------------------------

/// Label der Zeile (Heute A), die bei Schmerz ab 6 **gekürzt** ist: „Übung,
/// Wandsitzen, gekürzt, 2 × 2 Min statt 3 × 2 Min, …“. Der Tipp öffnet das
/// Detail.
String _shortenedRow(String id, {bool variant = true}) {
  final PlanItem planned = _items(variant: variant)
      .firstWhere((PlanItem i) => i.id == id);
  final PlanItem shown = shortenItem(planned);
  final ShortenedInfo info = shortenedAmountOf(shown, planned)!;
  return S.exerciseRowLabel(
    S.exerciseLabelShortened(
      _names[id]!,
      info.amountText!,
      estimateItemMinutes(shown),
    ),
  );
}

/// Label der Zeile mit der leichteren Variante („Leichtere Variante statt
/// Kniebeuge am Stuhl“).
String _lighterRow() {
  final PlanItem variant = _items(variant: true)
      .firstWhere((PlanItem i) => i.id == 'i5');
  return S.exerciseRowLabel(
    S.exerciseLabelVariant(
      _names['i5']!,
      S.shortVariantMeta(_names['i1']!),
      estimateItemMinutes(variant),
    ),
  );
}

// ---------------------------------------------------------------------------
// Frage an meinen Physio: Wege und Texte
// ---------------------------------------------------------------------------

/// Profil -> Zeile „Frage an meinen Physio“ (der echte Weg); [open] ist die
/// Zahl der offenen Fragen im Wert der Zeile.
List<String> _toQuestions({int open = 0}) => <String>[
  S.navProfile,
  S.profileRowLabel(
    S.askTitle,
    open == 0 ? S.askNoneOpen : S.askOpenCount(open),
  ),
];

/// Ein Text von genau [length] Zeichen aus lauter ganzen Wörtern und Leerzeichen.
String _text(int length) {
  const String base =
      'Darf ich nach dem Training kühlen und wie lange soll ich das Knie '
      'danach schonen? ';
  final StringBuffer b = StringBuffer();
  while (b.length < length) {
    b.write(base);
  }
  return b.toString().substring(0, length).trimRight().padRight(length, '.');
}

const String _q1 = 'Darf ich nach dem Training das Knie kühlen?';
const String _q2 = 'Wann kann ich wieder Treppen steigen?';

/// Eine Frage tippen und senden.
List<String> _ask(String text) => <String>[
  previewType(text),
  S.askSend,
  // Der Fokus bleibt nach dem Senden im Feld: ohne Fokus kein blinkender
  // Cursor im Bild.
  kPreviewBlur,
];

// ---------------------------------------------------------------------------
// Szenarien
// ---------------------------------------------------------------------------

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kCheckupScenarios = <Scenario>[
  // --- Tages-Check-up: Karte auf Heute (A und D) ------------------------------
  _today('dc-entry', (ScenarioEnv env) => _seed(env), primary: true),
  _today('dc-entry-d', (ScenarioEnv env) => _seed(env, cards: true)),
  // Begonnen: zwei Fragen beantwortet, Sheet geschlossen (X): die Karte nennt
  // „Frage 3 von 6“ und bietet „Weiter“.
  _today(
    'dc-begun',
    (ScenarioEnv env) =>
        _seed(env, taps: <String>[..._flow(2), S.dcNext, S.close]),
    primary: true,
  ),
  _today(
    'dc-begun-d',
    (ScenarioEnv env) =>
        _seed(env, cards: true, taps: <String>[..._flow(2), S.dcNext, S.close]),
  ),

  // --- Sheet: die sechs Fragen ------------------------------------------------
  // Frage 1 ohne und mit Antwort, Frage 2 mit dem Schmerzregler (noch nicht
  // gewählt, 3, 8), Frage 3 bis 6 mit Antwort („Fertig“ bei Frage 6).
  _today(
    'dc-q1-empty',
    (ScenarioEnv env) => _seed(env, taps: <String>[S.dcGoLabel]),
    sheet: true,
  ),
  _today('dc-q1', (ScenarioEnv env) => _seed(env, taps: _flow(1)), sheet: true),
  _today(
    'dc-q2-empty',
    (ScenarioEnv env) => _seed(env, taps: _flow(2, answerLast: false)),
    sheet: true,
  ),
  _today('dc-q2', (ScenarioEnv env) => _seed(env, taps: _flow(2)), sheet: true),
  _today(
    'dc-q2-high',
    (ScenarioEnv env) => _seed(env, taps: _flow(2, a: const _Answers(pain: 8))),
    sheet: true,
  ),
  _today(
    'dc-q3-empty',
    (ScenarioEnv env) => _seed(env, taps: _flow(3, answerLast: false)),
    sheet: true,
  ),
  _today('dc-q3', (ScenarioEnv env) => _seed(env, taps: _flow(3)), sheet: true),
  _today(
    'dc-q4',
    (ScenarioEnv env) =>
        _seed(env, taps: _flow(4, a: const _Answers(motivation: 5))),
    sheet: true,
  ),
  _today(
    'dc-q5',
    (ScenarioEnv env) =>
        _seed(env, taps: _flow(5, a: const _Answers(limitations: 2))),
    sheet: true,
  ),
  _today('dc-q6', (ScenarioEnv env) => _seed(env, taps: _flow(6)), sheet: true),

  // --- Nach „Fertig“: beantwortet, wird gesendet, wartet, gesendet ---------------
  _today(
    'dc-sending',
    (ScenarioEnv env) =>
        _seed(env, dailySend: CheckupSendSeed.sending, taps: _complete()),
    primary: true,
  ),
  _today(
    'dc-waiting',
    (ScenarioEnv env) =>
        _seed(env, dailySend: CheckupSendSeed.waiting, taps: _complete()),
    primary: true,
  ),
  _today(
    'dc-waiting-d',
    (ScenarioEnv env) => _seed(
      env,
      cards: true,
      dailySend: CheckupSendSeed.waiting,
      taps: _complete(),
    ),
  ),
  _today(
    'dc-sent',
    (ScenarioEnv env) => _seed(env, taps: _complete()),
    primary: true,
  ),
  _today(
    'dc-sent-d',
    (ScenarioEnv env) => _seed(env, cards: true, taps: _complete()),
  ),

  // --- Fester Warnzeichen-Hinweis --------------------------------------------
  // Schmerz 7 und Schwellung „stark“ zeigen denselben Hinweis, oben bei den
  // Hinweisen; Schmerz 7 kürzt außerdem das Programm. Die Stimmung (eine
  // einzelne schlechte) löst nichts aus.
  _today(
    'dc-warn-pain',
    (ScenarioEnv env) => _seed(env, taps: _completePain(7)),
    primary: true,
  ),
  _today(
    'dc-warn-pain-d',
    (ScenarioEnv env) => _seed(env, cards: true, taps: _completePain(7)),
  ),
  _today(
    'dc-warn-swelling',
    (ScenarioEnv env) =>
        _seed(env, taps: _complete(a: const _Answers(pain: 2, swelling: 3))),
    primary: true,
  ),
  // Offline: der Hinweis erscheint erst nach dem Senden (hier: „Wartet auf
  // Verbindung“, noch kein Hinweis); die Kürzung wirkt trotzdem.
  _today(
    'dc-warn-offline',
    (ScenarioEnv env) =>
        _seed(env, dailySend: CheckupSendSeed.waiting, taps: _completePain(7)),
    primary: true,
  ),
  _today(
    'dc-mood-low',
    (ScenarioEnv env) =>
        _seed(env, taps: _complete(a: const _Answers(mood: 1, wellbeing: 2))),
    primary: true,
  ),

  // --- „Heute nicht“ ----------------------------------------------------------
  _today(
    'dc-skip',
    (ScenarioEnv env) => _seed(env, taps: <String>[S.dcSkipLabel]),
  ),
  _today(
    'dc-skip-d',
    (ScenarioEnv env) => _seed(env, cards: true, taps: <String>[S.dcSkipLabel]),
  ),
  // „Rückgängig“: die Karte steht wieder da.
  _today(
    'dc-skip-undo',
    (ScenarioEnv env) =>
        _seed(env, taps: <String>[S.dcSkipLabel, S.dcUndoSkipLabel]),
    primary: true,
  ),
  // Tageswechsel: am nächsten Tag kommt die Karte wieder.
  _today(
    'dc-newday',
    (ScenarioEnv env) =>
        _seed(env, taps: <String>[S.dcSkipLabel], daysAfterTaps: 1),
  ),

  // --- Kürzung bei Schmerz (ab 6) --------------------------------------------
  // Mit leichterer Variante: Kniebeuge als Variante, Wandsitzen 2 × 2 Min statt
  // 3 × 2 Min. Ohne Variante: beide „x statt y“.
  _today(
    'kz-today',
    (ScenarioEnv env) => _seed(env, taps: _completePain(6)),
    primary: true,
  ),
  _today(
    'kz-today-d',
    (ScenarioEnv env) => _seed(env, cards: true, taps: _completePain(6)),
  ),
  _today(
    'kz-today-plain',
    (ScenarioEnv env) => _seed(env, variant: false, taps: _completePain(6)),
    primary: true,
  ),
  _today(
    'kz-today-plain-d',
    (ScenarioEnv env) =>
        _seed(env, variant: false, cards: true, taps: _completePain(6)),
  ),
  // Schmerz 5: nichts ändert sich (Gegenprobe).
  _today(
    'kz-pain5',
    (ScenarioEnv env) => _seed(env, taps: _completePain(5)),
    primary: true,
  ),
  // Offline gekürzt (der Check-up wartet noch auf Verbindung).
  _today(
    'kz-offline',
    (ScenarioEnv env) =>
        _seed(env, dailySend: CheckupSendSeed.waiting, taps: _completePain(6)),
    primary: true,
  ),
  // Detailzeile im Übungsdetail: gekürzt (Wandsitzen) und leichtere Variante
  // (Kniebeuge).
  _today(
    'kz-detail',
    (ScenarioEnv env) =>
        _seed(env, taps: <String>[..._completePain(6), _shortenedRow('i2')]),
    sheet: true,
  ),
  _today(
    'kz-detail-plain',
    (ScenarioEnv env) => _seed(
      env,
      variant: false,
      taps: <String>[..._completePain(6), _shortenedRow('i1', variant: false)],
    ),
    sheet: true,
  ),
  _today(
    'kz-detail-lighter',
    (ScenarioEnv env) =>
        _seed(env, taps: <String>[..._completePain(6), _lighterRow()]),
    sheet: true,
  ),

  // --- Frage an meinen Physio: Profil-Zeile -----------------------------------
  _today(
    'fq-profile-row',
    (ScenarioEnv env) => _seed(env, taps: <String>[S.navProfile]),
  ),
  _today(
    'fq-profile-row-count',
    (ScenarioEnv env) => _seed(
      env,
      serverQuestions: _serverQuestions(),
      taps: <String>[S.navProfile],
    ),
  ),

  // --- Frage-Seite: Zustände --------------------------------------------------
  _page('fq-empty', (ScenarioEnv env) => _seed(env, taps: _toQuestions())),
  // Laden und Fehler: die Liste ist noch nicht da bzw. nicht erreichbar, die
  // Eingabe bleibt nutzbar.
  _page(
    'fq-loading',
    (ScenarioEnv env) =>
        _seed(env, hide: RecordSeedMode.loading, taps: _toQuestions()),
    loops: true,
  ),
  _page(
    'fq-error',
    (ScenarioEnv env) =>
        _seed(env, hide: RecordSeedMode.error, taps: _toQuestions()),
  ),
  // „Nicht aktuell“: Liste aus dem Zwischenspeicher.
  _page(
    'fq-stale',
    (ScenarioEnv env) => _seed(
      env,
      stale: true,
      questionsInCache: true,
      serverQuestions: _serverQuestions(),
      taps: _toQuestions(open: 2),
    ),
  ),
  // Offline: Zwischenspeicher und eine gerade gestellte Frage, die auf die
  // Verbindung wartet.
  _page(
    'fq-offline',
    (ScenarioEnv env) => _seed(
      env,
      stale: true,
      questionsInCache: true,
      serverQuestions: _serverQuestions(),
      questionSend: QuestionSendSeed.waiting,
      taps: <String>[..._toQuestions(open: 2), ..._ask(_q1)],
    ),
  ),
  // Alle vier Status: zwei Fragen am Server (offen, besprochen) und zwei
  // gerade gestellte, die erste wartet auf die Verbindung, die zweite wird
  // gesendet.
  _page(
    'fq-list',
    (ScenarioEnv env) => _seed(
      env,
      serverQuestions: _serverQuestions(),
      questionSend: QuestionSendSeed.waiting,
      taps: <String>[..._toQuestions(open: 2), ..._ask(_q1), ..._ask(_q2)],
    ),
  ),
  // Gesendet, am Server angekommen: „offen“ mit „Gesendet am 7. Okt.“.
  _page(
    'fq-sent-open',
    (ScenarioEnv env) =>
        _seed(env, taps: <String>[..._toQuestions(), ..._ask(_q1)]),
  ),
  // Besprochen (und eine offene).
  _page(
    'fq-discussed',
    (ScenarioEnv env) => _seed(
      env,
      serverQuestions: _serverQuestions(),
      taps: _toQuestions(open: 2),
    ),
  ),
  // Eingabe: Text getippt (Knopf aktiv), nah am Limit, zu lang.
  _page(
    'fq-text',
    (ScenarioEnv env) =>
        _seed(env, taps: <String>[..._toQuestions(), previewType(_q1)]),
  ),
  _page(
    'fq-near-limit',
    (ScenarioEnv env) =>
        _seed(env, taps: <String>[..._toQuestions(), previewType(_text(470))]),
  ),
  _page(
    'fq-too-long',
    (ScenarioEnv env) =>
        _seed(env, taps: <String>[..._toQuestions(), previewType(_text(512))]),
  ),
  // Vom Server dauerhaft abgelehnt: die Frage bleibt in der Liste, gehalten
  // bis „Alles löschen“ („Nicht gesendet“, ohne Verbindungszusage).
  _page(
    'fq-rejected',
    (ScenarioEnv env) => _seed(
      env,
      questionSend: QuestionSendSeed.rejected,
      taps: <String>[..._toQuestions(), ..._ask(_q1)],
    ),
  ),
  // Tastatur: das Feld ist fokussiert, die Tastatur (300 dp) steht davor.
  _page(
    'fq-keyboard',
    (ScenarioEnv env) => _seed(env, taps: _toQuestions(), focusField: true),
    keyboard: true,
  ),
];
