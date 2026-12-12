// Szenarien „Akte“ (F2-4b3 B3-5; Plan f2-4b3, B3-A1 bis B3-A13). Präfix `ak-`.
//
// Alle Szenarien sind App-Szenarien im **Backend-Modus** (`AppSeed.bound`): die
// echte App mit gebundenem Patienten, Sitzung über einem Fake-Backend im
// Arbeitsspeicher. Die Akte öffnet über die echten Wege (Leiste → Profil →
// Zeile „Mein Plan und meine Verletzung“), das Termin-Sheet, der Löschdialog
// und der Verwerfen-Dialog über Tipps auf die echten Knöpfe. Nur Laden und
// Fehler der Akte (das Start-Gate zeigt Home nur mit Plan), der Termin in der
// Warteschlange und das geschlossene Schreibtor kommen aus Dev-Schaltern der
// Sitzung (`BoundSeed.record`, `pendingAppointment`, `writeGateClosed`).
//
// Stand: Heute ist Mittwoch, 7. Oktober 2026, 12:00 Uhr. Der volle Plan hat
// drei Phasen (3, 4 und 4 Wochen), aktuell Phase 2 („Aufbau“, Woche 5), zwei
// Behandler, kommende und vergangene Termine des Physios und eigene sowie eine
// Krankengeschichte mit vier Einträgen (einer ohne Datum). Die Zeiten sind
// Ortszeit des Geräts (stabil in jeder Zeitzone).
import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/framework.dart';
import 'preview_backend.dart';
import 'preview_script.dart';
import 'preview_texts.dart';
import 'scenario_core.dart';
import 'scenario_support.dart';

// ---------------------------------------------------------------------------
// Stand der Akte
// ---------------------------------------------------------------------------

/// Übungen des Katalogs (Namen aus dem Alltag).
const List<String> _exerciseNames = <String>[
  'Kniebeuge am Stuhl',
  'Wandsitzen',
  'Brücke',
  'Ausfallschritt',
  'Wadenheben',
  'Step-up',
];

/// Plan mit drei Phasen; aktuell Phase 2. Phase 1 hat zwei, Phase 2 drei und
/// Phase 3 eine Übung (Zahl der Übungen je Zeile des Überblicks).
Plan _plan(ScenarioEnv env) {
  final List<PlanItem> items = <PlanItem>[
    for (int i = 0; i < _exerciseNames.length; i++)
      PlanItem(
        id: 'i${i + 1}',
        phaseId: switch (i) {
          < 2 => 'p1',
          < 5 => 'p2',
          _ => 'p3',
        },
        exerciseId: 'ex-i${i + 1}',
        position: i,
        sets: 3,
        reps: 10,
      ),
  ];
  return Plan(
    id: 'plan-1',
    injuryId: 'injury-1',
    version: 1,
    currentPhaseId: 'p2',
    closed: false,
    updatedAt: DateTime.utc(2026, 9, 3, 10),
    phases: const <Phase>[
      Phase(id: 'p1', position: 0, title: 'Schutz', plannedWeeks: 3),
      Phase(id: 'p2', position: 1, title: 'Aufbau', plannedWeeks: 4),
      Phase(id: 'p3', position: 2, title: 'Belastung', plannedWeeks: 4),
    ],
    items: items,
  );
}

/// Ein Termin in Ortszeit ([day]. Oktober bzw. September 2026).
DateTime _at(int month, int day, int hour, [int minute = 0]) =>
    DateTime(2026, month, day, hour, minute).toUtc();

/// Der Stand der Akte. [plan]: `false` = Plan ohne Phasen („Sobald dein Physio
/// den Plan fertig hat“); [injury]: `false` = keine Verletzung eingetragen;
/// [full]: `false` = Behandler, Termine und Krankengeschichte leer.
Framework _framework(
  ScenarioEnv env, {
  bool plan = true,
  bool injury = true,
  bool full = true,
}) {
  final LocalDay today = scenarioToday(env);
  final LocalDay reference = today.addDays(-7 * 4);
  final Plan p = _plan(env);
  return Framework(
    patient: PatientInfo(
      id: kPreviewPatientId,
      firstName: PreviewTexts.nameValue,
      boundAt: env.now.toUtc().subtract(const Duration(days: 60)),
    ),
    injury: injury
        ? Injury(
            id: 'injury-1',
            label: PreviewTexts.boundInjury,
            referenceDate: reference,
            startedOn: reference,
          )
        : null,
    plan: plan
        ? p
        : Plan(
            id: p.id,
            injuryId: p.injuryId,
            version: p.version,
            currentPhaseId: null,
            closed: false,
            phases: const <Phase>[],
            items: const <PlanItem>[],
          ),
    exercises: <Exercise>[
      for (int i = 0; i < _exerciseNames.length; i++)
        Exercise(
          id: 'ex-i${i + 1}',
          name: _exerciseNames[i],
          description: 'Aufrecht stehen, Füße hüftbreit.',
          materials: const <String>['Stuhl'],
          locations: const <String>['home'],
        ),
    ],
    treaters: full
        ? const <Treater>[
            Treater(
              id: 't1',
              role: 'Physiotherapeut',
              name: 'Dr. Muster',
              phone: '0711 123456',
              email: 'muster@praxis.example',
            ),
            Treater(
              id: 't2',
              role: 'Orthopädin',
              name: 'Dr. Lang',
              address: 'Hauptstraße 1, Stuttgart',
              note: 'Mo bis Fr, 8 bis 16 Uhr',
            ),
          ]
        : const <Treater>[],
    appointments: full
        ? <Appointment>[
            Appointment(
              id: 'p-past',
              startsAt: _at(9, 20, 8),
              title: 'Erstgespräch',
              author: AppointmentAuthor.seed,
            ),
            Appointment(
              id: 'o-past',
              startsAt: _at(9, 25, 16),
              title: 'Hausarzt',
              author: AppointmentAuthor.patient,
            ),
            Appointment(
              id: 'o-up',
              startsAt: _at(10, 9, 14, 30),
              title: 'Zahnarzt',
              author: AppointmentAuthor.patient,
              location: 'Praxis Nord',
            ),
            Appointment(
              id: 'p-up',
              startsAt: _at(10, 12, 9),
              title: 'Kontrolle beim Physio',
              author: AppointmentAuthor.physio,
            ),
            Appointment(
              id: 'p-up2',
              startsAt: _at(10, 21, 10, 15),
              title: 'Belastungstest',
              author: AppointmentAuthor.physio,
            ),
          ]
        : const <Appointment>[],
    history: full
        ? const <HistoryEntry>[
            HistoryEntry(
              id: 'h1',
              kind: 'befund',
              title: 'Befund Knie',
              occurredOn: LocalDay(2026, 9, 8),
              note: 'Erguss im rechten Knie',
            ),
            HistoryEntry(
              id: 'h2',
              kind: 'op',
              title: 'Kreuzband-OP',
              occurredOn: LocalDay(2026, 9, 20),
            ),
            HistoryEntry(
              id: 'h3',
              kind: 'unfall',
              title: 'Sturz beim Skifahren',
              occurredOn: LocalDay(2026, 8, 30),
            ),
            HistoryEntry(id: 'h4', kind: 'Reha', title: 'Reha-Plan'),
          ]
        : const <HistoryEntry>[],
  );
}

// ---------------------------------------------------------------------------
// Seeds und Wege
// ---------------------------------------------------------------------------

/// Leiste → Profil.
final List<String> _toProfile = <String>[S.navProfile];

/// Leiste → Profil → Zeile der Akte (der echte Weg, KONVENTIONEN 11).
final List<String> _toRecord = <String>[
  S.navProfile,
  S.profileRowLabel(S.recordTitle, null),
];

/// Bearbeiten-Knopf des eigenen Termins „Zahnarzt“.
final String _edit = S.appointmentEditLabel('Zahnarzt');

AppSeed _seed(
  ScenarioEnv env,
  Framework framework, {
  List<String> taps = const <String>[],
  bool toRecord = true,
  bool stale = false,
  RecordSeedMode record = RecordSeedMode.ready,
  PendingAppointmentSeed pending = PendingAppointmentSeed.none,
  bool gateClosed = false,
}) {
  final AppState state = boundState(
    pathState(
      env,
      streak: streakActive(env),
      completed: const <String>['p1-w1-d1', 'p1-w1-d2'],
    ),
    env.now,
  );
  return AppSeed(
    state: state,
    bound: BoundSeed(
      framework: framework,
      stale: stale,
      record: record,
      pendingAppointment: pending,
      writeGateClosed: gateClosed,
    ),
    taps: <String>[...(toRecord ? _toRecord : _toProfile), ...taps],
  );
}

/// [sheet]: Sheet oder Dialog über der Akte (keine Leiste, Akte ohnehin ohne
/// Leiste); [header]: die Akte steht mit ihrem Kopf im Bild (nicht unter einem
/// Sheet); [loops]: Dauerschleife (Fortschrittskreis).
Scenario _ak(
  String id,
  AppSeedBuilder seed, {
  bool nav = false,
  bool header = true,
  bool loops = false,
}) => Scenario(
  id: id,
  app: seed,
  expectsNav: nav,
  expectsHeader: header,
  loops: loops,
);

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kRecordScenarios = <Scenario>[
  // Die Zeile im Profil (nur im Backend-Modus).
  _ak(
    'ak-profile-row',
    (ScenarioEnv env) => _seed(env, _framework(env), toRecord: false),
    nav: true,
    header: false,
  ),

  // Vollbild-Übersicht: alle vier Karten gefüllt.
  _ak('ak-record', (ScenarioEnv env) => _seed(env, _framework(env))),
  // Ende der Seite: „Vergangene“ Termine, Termine des Physios mit Schloss und
  // die Krankengeschichte.
  _ak(
    'ak-record-end',
    (ScenarioEnv env) =>
        _seed(env, _framework(env), taps: <String>[kPreviewScrollEnd]),
  ),
  // Behandler, Termine und Krankengeschichte leer.
  _ak(
    'ak-record-empty',
    (ScenarioEnv env) => _seed(env, _framework(env, full: false)),
  ),
  // Leere Karten, gescrollt bis zum Ende (Behandler, Termine,
  // Krankengeschichte leer; „Termin hinzufügen“ bleibt).
  _ak(
    'ak-record-empty-end',
    (ScenarioEnv env) => _seed(
      env,
      _framework(env, full: false),
      taps: <String>[kPreviewScrollEnd],
    ),
  ),
  // Kein Plan: statt des Überblicks die Karte „Sobald dein Physio den Plan
  // fertig hat“; die übrigen Karten bleiben.
  _ak(
    'ak-record-no-plan',
    (ScenarioEnv env) => _seed(env, _framework(env, plan: false)),
  ),
  _ak(
    'ak-record-no-injury',
    (ScenarioEnv env) => _seed(env, _framework(env, injury: false)),
  ),
  // Veraltet: der Server antwortet nicht, der Zwischenspeicher gilt.
  _ak(
    'ak-record-stale',
    (ScenarioEnv env) => _seed(env, _framework(env), stale: true),
  ),
  // Laden (statische Platzhalter, danach der Fortschrittskreis) und Fehler.
  _ak(
    'ak-record-loading',
    (ScenarioEnv env) =>
        _seed(env, _framework(env), record: RecordSeedMode.loading),
    loops: true,
  ),
  _ak(
    'ak-record-error',
    (ScenarioEnv env) =>
        _seed(env, _framework(env), record: RecordSeedMode.error),
  ),
  // Schreibtor zu („Alles löschen“, Neubindung): „Termin hinzufügen“ und
  // Bearbeiten sind deaktiviert.
  _ak(
    'ak-record-gate-closed',
    (ScenarioEnv env) => _seed(env, _framework(env), gateClosed: true),
  ),

  // Eigener Termin in der Warteschlange: Chip „Wird gesendet“ bzw. „Wartet auf
  // Verbindung“ (der Chip hat keinen Fortschrittskreis).
  _ak(
    'ak-appt-sending',
    (ScenarioEnv env) =>
        _seed(env, _framework(env), pending: PendingAppointmentSeed.sending),
  ),
  _ak(
    'ak-appt-waiting',
    (ScenarioEnv env) =>
        _seed(env, _framework(env), pending: PendingAppointmentSeed.waiting),
  ),

  // Termin-Sheet: neu, mit Hinweisen auf fehlende Pflichtfelder, ändern.
  _ak(
    'ak-appt-sheet-new',
    (ScenarioEnv env) =>
        _seed(env, _framework(env), taps: <String>[S.appointmentAdd]),
    header: false,
  ),
  _ak(
    'ak-appt-sheet-invalid',
    (ScenarioEnv env) => _seed(
      env,
      _framework(env),
      // Titel berührt und verlassen, danach Datum und Uhrzeit durchgetabbt:
      // alle drei Pflichtfelder fehlen und sind verlassen; am Ende steht der
      // Fokus nirgends (kein blinkender Cursor).
      taps: <String>[
        S.appointmentAdd,
        kPreviewFocusField,
        kPreviewFocusNext,
        kPreviewFocusNext,
        kPreviewFocusNext,
        kPreviewBlur,
      ],
    ),
    header: false,
  ),
  _ak(
    'ak-appt-sheet-edit',
    (ScenarioEnv env) => _seed(env, _framework(env), taps: <String>[_edit]),
    header: false,
  ),
  // „Änderungen verwerfen?“ (Titel geändert, Schließen).
  _ak(
    'ak-appt-discard-dialog',
    (ScenarioEnv env) => _seed(
      env,
      _framework(env),
      taps: <String>[
        _edit,
        previewType(PreviewTexts.appointmentTitleChanged),
        S.close,
      ],
    ),
    header: false,
  ),
  // „Termin löschen?“.
  _ak(
    'ak-appt-delete-dialog',
    (ScenarioEnv env) =>
        _seed(env, _framework(env), taps: <String>[_edit, S.appointmentDelete]),
    header: false,
  ),
  // Nach dem Speichern einer Änderung: Snackbar „Termin gespeichert“.
  _ak(
    'ak-appt-saved-snackbar',
    (ScenarioEnv env) => _seed(
      env,
      _framework(env),
      taps: <String>[
        _edit,
        previewType(PreviewTexts.appointmentTitleChanged),
        S.appointmentSave,
      ],
    ),
  ),
];
