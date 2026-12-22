// Kacheln der Patientenübersicht (Plan F2-8, F2-8b2; L7-A3, A9, A10, A17):
// Teilfehler je Kachel, „gesehen“ nur für Angezeigtes, Aktualisieren behält
// Werte, verspätete Antworten, Abmelden, „besprochen“ erst nach der Antwort.
import 'dart:async';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/note_form.dart' show NoteRequest;
import 'package:curaone/logic/patient_board.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/board_tile.dart';
import 'package:curaone/physio/state/patient_board_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

const String kJonasInjury = 'inj-pat-jonas';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
  });

  PatientBoardController board(String patient) =>
      PatientBoardController(s, patient);

  Set<String> seenIds() => <String>{
    for (final FakeWarningRow w in fake.warnings)
      if (w.seen) w.id,
  };

  group('Laden', () {
    test('alle Kacheln mit Werten, Fenster mit der Uhr der App', () async {
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      for (final Tile<Object?> t in <Tile<Object?>>[
        c.wellbeing,
        c.trend,
        c.training,
        c.exercises,
        c.plan,
        c.questions,
        c.notes,
      ]) {
        expect(t.status, TileStatus.ready);
        expect(t.updatedAt, kNow);
      }
      expect(c.wellbeing.value!.snapshot.pain, 3);
      expect(c.wellbeing.value!.unseenCount, 1);
      // 30 Kalendertage bis heute; nichts davor
      expect(
        c.trend.value!.every(
          (CheckupDay d) => !d.day.isBefore(const LocalDay(2026, 11, 22)),
        ),
        isTrue,
      );
      expect(c.training.value!.since!.trainingDays, 2);
      expect(c.training.value!.days, hasLength(2));
      expect(
        c.training.value!.days.first.day,
        const LocalDay(2026, 12, 20),
        reason: 'neueste zuerst',
      );
      // Übungen: Schmerz zuerst, dann schwer, im 30-Tage-Fenster
      expect(c.exercises.value!.first.exerciseId, 'ex-kniebeuge');
      expect(c.plan.value!.record!.phases, hasLength(2));
      expect(c.questions.value, hasLength(3));
      expect(c.notes.value!.first.id, 'n-2');
      expect(c.isLoading, isFalse);
      expect(c.allFailed, isFalse);
      expect(c.hasStale, isFalse);
    });

    test('Erstes Laden: Kacheln laden, bevor Antworten da sind', () async {
      final PatientBoardController c = board('pat-jonas');
      final Future<void> done = c.load(injuryId: kJonasInjury);
      expect(c.wellbeing.status, TileStatus.loading);
      expect(c.notes.status, TileStatus.loading);
      expect(c.isLoading, isTrue);
      await done;
      expect(c.isLoading, isFalse);
    });

    test(
      'ohne aktive Verletzung: Kacheln 3 bis 6 leer, ohne Anfrage',
      () async {
        final PatientBoardController c = board('pat-ida');
        await c.load(injuryId: null);
        expect(c.trend.value, isEmpty);
        expect(c.training.value!.since, isNull);
        expect(c.exercises.value, isEmpty);
        expect(c.plan.value!.record, isNull);
        expect(c.allFailed, isFalse);
        for (final String op in <String>[
          'loadPainTrend',
          'loadTrainingSince',
          'loadTrainingDays',
          'loadExerciseFeedback',
          'loadPlanPhases',
        ]) {
          expect(fake.calls[op], isNull, reason: op);
        }
        expect(fake.calls['loadQuestions'], 1);
        expect(fake.calls['loadNotes'], 1);
      },
    );

    test('fremder Patient: leere Kacheln statt Fehler', () async {
      final PatientBoardController c = board('pat-nord');
      await c.load(injuryId: 'inj-pat-nord');
      expect(c.wellbeing.value!.snapshot.hasCheckup, isFalse);
      expect(c.questions.value, isEmpty);
      expect(c.notes.value, isEmpty);
    });
  });

  group('Teilfehler (L7-A3)', () {
    test('eine Kachel scheitert, die anderen bleiben nutzbar', () async {
      fake.failNext('loadTrainingSince', PhysioFakeBackend.offline);
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      expect(c.training.status, TileStatus.error);
      expect(c.training.error, PhysioErrorKind.offline);
      expect(c.wellbeing.status, TileStatus.ready);
      expect(c.questions.status, TileStatus.ready);
      expect(c.allFailed, isFalse);
      await c.reloadTile(BoardTile.training);
      expect(c.training.status, TileStatus.ready);
      expect(c.training.error, isNull);
    });

    test('zweiter Schritt der Kachel 4 scheitert: Kachel im Fehler', () async {
      fake.failNext('loadTrainingDays', PhysioFakeBackend.timeout);
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      expect(c.training.status, TileStatus.error);
      expect(c.training.error, PhysioErrorKind.timeout);
    });

    test('alle Kacheln scheitern: allFailed', () async {
      for (final String op in <String>[
        'loadWellbeing',
        'loadPainTrend',
        'loadTrainingSince',
        'loadExerciseFeedback',
        'loadPlanPhases',
        'loadQuestions',
        'loadNotes',
      ]) {
        fake.failNext(op, PhysioFakeBackend.offline);
      }
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      expect(c.allFailed, isTrue);
    });

    test(
      'Aktualisieren behält den Wert; scheitert es: nicht aktuell',
      () async {
        final PatientBoardController c = board('pat-jonas');
        await c.load(injuryId: kJonasInjury);
        final PracticeNote first = c.notes.value!.first;
        final Completer<void> gate = fake.hold('loadNotes');
        fake.failNext(
          'loadNotes',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        final Future<void> again = c.load(injuryId: kJonasInjury);
        await settle();
        // Antwort noch nicht da: alter Wert bleibt, Ring statt Austausch
        expect(c.notes.refreshing, isTrue);
        expect(c.notes.value!.first.id, first.id);
        gate.complete();
        await again;
        expect(c.notes.stale, isTrue);
        expect(c.notes.value!.first.id, first.id);
        expect(c.hasStale, isTrue);
        expect(c.staleSince, kNow);
        await c.reloadTile(BoardTile.notes);
        expect(c.notes.stale, isFalse);
        expect(c.hasStale, isFalse);
        expect(c.staleSince, isNull);
      },
    );
  });

  group('Verletzungswechsel', () {
    test('Kacheln 2 bis 6 verwerfen die alten Werte, 7 und 8 bleiben '
        'nicht aktuell stehen', () async {
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      expect(c.plan.value!.record, isNotNull);
      expect(c.trend.value, isNotEmpty);
      for (final String op in <String>[
        'loadWellbeing',
        'loadPainTrend',
        'loadTrainingSince',
        'loadExerciseFeedback',
        'loadPlanPhases',
        'loadQuestions',
        'loadNotes',
      ]) {
        fake.failNext(op, PhysioFakeBackend.offline);
      }
      await c.load(injuryId: 'inj-neu');
      for (final Tile<Object?> t in <Tile<Object?>>[
        c.wellbeing,
        c.trend,
        c.training,
        c.exercises,
        c.plan,
      ]) {
        expect(t.status, TileStatus.error);
        expect(t.value, isNull);
        expect(t.stale, isFalse);
      }
      // Fragen und Notizen gelten für den ganzen Patienten.
      expect(c.questions.stale, isTrue);
      expect(c.notes.stale, isTrue);
      expect(c.hasFailed, isTrue);
    });

    test('dieselbe Verletzung: Werte bleiben beim Aktualisieren', () async {
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      fake.failNext('loadPlanPhases', PhysioFakeBackend.offline);
      await c.load(injuryId: kJonasInjury);
      expect(c.plan.stale, isTrue);
      expect(c.plan.value!.record, isNotNull);
    });

    test('Antwort für die alte Verletzung kommt nicht mehr an', () async {
      final PatientBoardController c = board('pat-jonas');
      final Completer<void> gate = fake.hold('loadPlanPhases');
      final Future<void> first = c.load(injuryId: kJonasInjury);
      await settle();
      final Future<void> second = c.load(injuryId: 'inj-neu');
      await settle();
      gate.complete();
      await Future.wait(<Future<void>>[first, second]);
      expect(c.injuryId, 'inj-neu');
      expect(fake.calls['loadPlanPhases'], 2);
    });
  });

  group('„Gesehen“ (L7-A9)', () {
    test('nach dem Laden genau die angezeigten ungesehenen Zeichen', () async {
      final PatientBoardController c = board('pat-mia');
      await c.load(injuryId: 'inj-pat-mia');
      await settle();
      expect(fake.calls['markWarningsSeen'], 1);
      expect(seenIds(), <String>{'w-mood-0', 'w-mood-1', 'w-mood-2', 'w-seen'});
      // Die Anzeige bleibt „neu“ bis zum nächsten Laden.
      expect(c.wellbeing.value!.unseenCount, 1);
      expect(c.wellbeing.value!.notices.first.unseen, isTrue);
      // Die Patientenliste lädt danach neu.
      expect(fake.calls['loadPatientList'], greaterThanOrEqualTo(1));
      // Beim nächsten Laden steht es als gesehen da und wird nicht erneut gesendet.
      await c.load(injuryId: 'inj-pat-mia');
      await settle();
      expect(c.wellbeing.value!.unseenCount, 0);
      expect(fake.calls['markWarningsSeen'], 1);
    });

    test('ohne ungesehene Meldungen kein Aufruf', () async {
      fake.warnings.clear();
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      await settle();
      expect(fake.calls['markWarningsSeen'], isNull);
    });

    test('ein nach dem Laden eingetroffenes Zeichen bleibt neu', () async {
      final Completer<void> gate = fake.hold('loadWarningNotices');
      final PatientBoardController c = board('pat-jonas');
      final Future<void> loading = c.load(injuryId: kJonasInjury);
      await settle();
      // Die Antwort mit dem Stand von vorher ist unterwegs; dazwischen kommt ein
      // neues Zeichen an.
      fake.warnings.add(
        FakeWarningRow(
          id: 'w-late',
          patientId: 'pat-jonas',
          reasonCode: 'swelling_severe',
        ),
      );
      gate.complete();
      await loading;
      await settle();
      expect(seenIds(), contains('w-1'));
      expect(seenIds(), isNot(contains('w-late')));
      await c.load(injuryId: kJonasInjury);
      expect(
        c.wellbeing.value!.notices
            .where((WarningNotice n) => n.unseen)
            .map((WarningNotice n) => n.signIds.single),
        <String>['w-late'],
      );
    });

    test('Kachel 2 lädt nicht: nichts wird gesehen', () async {
      fake.failNext('loadWarningNotices', PhysioFakeBackend.offline);
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      await settle();
      expect(c.wellbeing.status, TileStatus.error);
      expect(fake.calls['markWarningsSeen'], isNull);
      expect(seenIds(), isNot(contains('w-1')));
    });

    test(
      'Kachel 2 nicht angezeigt (markWarningsSeen: false): nichts gesetzt',
      () async {
        final PatientBoardController c = board('pat-jonas');
        await c.load(injuryId: kJonasInjury, markWarningsSeen: false);
        await settle();
        expect(fake.calls['markWarningsSeen'], isNull);
      },
    );

    test('Fehler beim Markieren: keine Meldung, nächster Besuch versucht es erneut', () async {
      fake.failNext('markWarningsSeen', PhysioFakeBackend.timeout);
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      await settle();
      expect(c.wellbeing.status, TileStatus.ready);
      expect(c.wellbeing.error, isNull);
      expect(c.hasStale, isFalse);
      expect(seenIds(), isNot(contains('w-1')));
      await c.load(injuryId: kJonasInjury);
      await settle();
      expect(fake.calls['markWarningsSeen'], 2);
      expect(seenIds(), contains('w-1'));
    });

    test(
      'verworfene Antwort (neueres Laden): ihre Zeichen werden nicht markiert',
      () async {
        final Completer<void> gate = fake.hold('loadWarningNotices');
        final PatientBoardController c = board('pat-jonas');
        final Future<void> first = c.load(injuryId: kJonasInjury);
        await settle();
        final Future<void> second = c.load(injuryId: kJonasInjury);
        await second;
        await settle();
        expect(fake.calls['markWarningsSeen'], 1);
        gate.complete();
        await first;
        await settle();
        expect(fake.calls['markWarningsSeen'], 1);
      },
    );

    test('Abmelden während des Markierens: Liste lädt nicht neu', () async {
      final Completer<void> gate = fake.hold('markWarningsSeen');
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      await settle();
      final int before = fake.calls['loadPatientList'] ?? 0;
      await s.signOut();
      gate.complete();
      await settle();
      expect(fake.calls['loadPatientList'] ?? 0, before);
    });
  });

  group('Rennen (L7-A17)', () {
    test('zwei Ladevorgänge: nur die Antwort des letzten zählt', () async {
      final PatientBoardController c = board('pat-jonas');
      final Completer<void> gate = fake.hold('loadNotes');
      final Future<void> first = c.reloadTile(BoardTile.notes);
      await settle();
      await fake.addNote(
        'pat-jonas',
        const NoteRequest(id: 'n-x', text: 'Neu'),
      );
      await c.reloadTile(BoardTile.notes);
      expect(c.notes.value!.first.id, 'n-x');
      gate.complete();
      await first;
      expect(
        c.notes.value!.first.id,
        'n-x',
        reason: 'die ältere Antwort fällt weg',
      );
    });

    test('Abmelden während des Ladens: nichts wird übernommen', () async {
      final PatientBoardController c = board('pat-jonas');
      final Completer<void> gate = fake.hold('loadQuestions');
      final Future<void> loading = c.load(injuryId: kJonasInjury);
      await settle();
      await s.signOut();
      gate.complete();
      await loading;
      await settle();
      expect(c.questions.status, TileStatus.initial);
      expect(c.wellbeing.status, TileStatus.initial);
      expect(c.questions.value, isNull);
    });

    test('dispose während des Ladens: keine Benachrichtigung mehr', () async {
      final PatientBoardController c = board('pat-jonas');
      int notified = 0;
      c.addListener(() => notified++);
      final Completer<void> gate = fake.hold('loadNotes');
      final Future<void> loading = c.load(injuryId: kJonasInjury);
      await settle();
      final int before = notified;
      c.dispose();
      gate.complete();
      await loading;
      await settle();
      expect(notified, before);
    });

    test(
      'Sitzung abgelaufen und erneuert: die Kacheln laden trotzdem',
      () async {
        fake
          ..refreshSucceeds = true
          ..expireSession(emitEvent: false);
        final PatientBoardController c = board('pat-jonas');
        await c.load(injuryId: kJonasInjury);
        expect(c.allFailed, isFalse);
        expect(c.wellbeing.status, TileStatus.ready);
        expect(fake.calls['refreshSession'], greaterThanOrEqualTo(1));
      },
    );

    test(
      'Sitzung abgelaufen, Erneuerung scheitert: Fehler je Kachel',
      () async {
        fake.expireSession(emitEvent: false);
        final PatientBoardController c = board('pat-jonas');
        await c.load(injuryId: kJonasInjury);
        expect(c.allFailed, isTrue);
        expect(c.wellbeing.error, PhysioErrorKind.sessionExpired);
      },
    );
  });

  group('„Besprochen“ (L7-A10)', () {
    test(
      'die Frage wandert erst nach der Antwort in die andere Gruppe',
      () async {
        final PatientBoardController c = board('pat-jonas');
        await c.load(injuryId: kJonasInjury);
        expect(questionTile(c.questions.value!).openCount, 2);
        final Completer<void> gate = fake.hold('setQuestionDiscussed');
        final Future<bool> pending = c.setQuestionDiscussed('q-1', true);
        await settle();
        expect(c.isQuestionBusy('q-1'), isTrue);
        expect(
          c.isQuestionBusy('q-2'),
          isFalse,
          reason: 'nur diese Zeile ist gesperrt',
        );
        expect(
          c.questions.value!
              .firstWhere((PracticeQuestion q) => q.id == 'q-1')
              .isOpen,
          isTrue,
        );
        expect(questionTile(c.questions.value!).openCount, 2);
        gate.complete();
        expect(await pending, isTrue);
        final PracticeQuestion q = c.questions.value!.firstWhere(
          (PracticeQuestion q) => q.id == 'q-1',
        );
        expect(q.isOpen, isFalse);
        expect(q.discussedByName, 'Anna Meyer');
        expect(q.discussedAt, kNow);
        expect(questionTile(c.questions.value!).openCount, 1);
        expect(c.isQuestionBusy('q-1'), isFalse);
      },
    );

    test('Doppeltipp: nur ein Aufruf', () async {
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      final Completer<void> gate = fake.hold('setQuestionDiscussed');
      final Future<bool> first = c.setQuestionDiscussed('q-1', true);
      await settle();
      expect(await c.setQuestionDiscussed('q-1', true), isFalse);
      gate.complete();
      expect(await first, isTrue);
      expect(fake.calls['setQuestionDiscussed'], 1);
    });

    test('Wieder öffnen nimmt Zeit und Physio zurück', () async {
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      expect(await c.setQuestionDiscussed('q-3', false), isTrue);
      final PracticeQuestion q = c.questions.value!.firstWhere(
        (PracticeQuestion q) => q.id == 'q-3',
      );
      expect(q.isOpen, isTrue);
      expect(q.discussedAt, isNull);
      expect(q.discussedByName, isNull);
      expect(fake.questions['q-3']!.discussed, isFalse);
    });

    test(
      'Fehler: die Frage bleibt in ihrer Gruppe, Zeile wieder bedienbar',
      () async {
        final PatientBoardController c = board('pat-jonas');
        await c.load(injuryId: kJonasInjury);
        fake.failNext('setQuestionDiscussed', PhysioFakeBackend.offline);
        expect(await c.setQuestionDiscussed('q-1', true), isFalse);
        expect(c.questionError('q-1'), PhysioErrorKind.offline);
        expect(c.isQuestionBusy('q-1'), isFalse);
        expect(
          c.questions.value!
              .firstWhere((PracticeQuestion q) => q.id == 'q-1')
              .isOpen,
          isTrue,
        );
        expect(await c.setQuestionDiscussed('q-1', true), isTrue);
        expect(c.questionError('q-1'), isNull);
      },
    );

    test(
      'Antwort verloren (Server hat gesetzt): Wiederholung ist Erfolg',
      () async {
        final PatientBoardController c = board('pat-jonas');
        await c.load(injuryId: kJonasInjury);
        fake.failNext(
          'setQuestionDiscussed',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        expect(await c.setQuestionDiscussed('q-1', true), isFalse);
        expect(c.questionError('q-1'), PhysioErrorKind.timeout);
        expect(await c.setQuestionDiscussed('q-1', true), isTrue);
        expect(fake.questions['q-1']!.discussedBy, 'ph-anna');
      },
    );

    test('ein laufendes Neuladen überschreibt den neuen Stand nicht', () async {
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      final Completer<void> gate = fake.hold('loadQuestions');
      final Future<void> reload = c.reloadTile(BoardTile.questions);
      await settle();
      expect(await c.setQuestionDiscussed('q-1', true), isTrue);
      gate.complete();
      await reload;
      await settle();
      expect(
        c.questions.value!
            .firstWhere((PracticeQuestion q) => q.id == 'q-1')
            .isOpen,
        isFalse,
      );
    });

    test('unbekannte Frage und Zustand schon erreicht: kein Aufruf', () async {
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      expect(await c.setQuestionDiscussed('gibt-es-nicht', true), isFalse);
      expect(await c.setQuestionDiscussed('q-1', false), isTrue);
      expect(fake.calls['setQuestionDiscussed'], isNull);
    });

    test('Abmelden während des Speicherns: Antwort wird verworfen', () async {
      final PatientBoardController c = board('pat-jonas');
      await c.load(injuryId: kJonasInjury);
      final Completer<void> gate = fake.hold('setQuestionDiscussed');
      final Future<bool> pending = c.setQuestionDiscussed('q-1', true);
      await settle();
      await s.signOut();
      gate.complete();
      expect(await pending, isFalse);
      expect(c.questions.value, isNull);
      expect(c.isQuestionBusy('q-1'), isFalse);
    });
  });

  test('Gesundheitsdaten und Notizen nicht in toString', () async {
    final PatientBoardController c = board('pat-jonas');
    await c.load(injuryId: kJonasInjury);
    final String all = <Object?>[
      c.wellbeing,
      c.trend,
      c.training,
      c.exercises,
      c.plan,
      c.questions,
      c.notes,
      c.wellbeing.value,
      c.training.value,
      c.plan.value,
    ].join(' ');
    expect(all.contains('Treppe'), isFalse);
    expect(all.contains('joggen'), isFalse);
    expect(all.contains('Kreuzband'), isFalse);
  });
}
