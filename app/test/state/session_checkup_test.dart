// Abschluss und Check-up nach der Einheit über die Sitzung (Plan F2-5, 8.6,
// A8, A9, A12, A15; L4-A15, A16, A18, A19, A20; Brief-Ergänzung 4, 6 bis 8):
// beide Wege, „Später“ bis Tagesende, Idempotenz, Reihenfolge in der
// Warteschlange, Halten, Schreibtor (Regel 15), Neustart, Mitternacht.
import 'dart:async';
import 'dart:convert';

import 'package:curaone/data/state_store.dart';
import 'package:curaone/logic/abschluss_view.dart';
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/ids.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/session_checkup_draft.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/framework_builders.dart';
import '../support/local_day_fixtures.dart';
import '../support/session_rig.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

Future<void> settle([int rounds = 8]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Drei Zählübungen mit einem Satz zu je zwei Wiederholungen; `b` mit
/// Gewicht, `a` mit leichterer Variante.
Framework threeItems() => sampleFramework(
  plan0: plan(
    items: <PlanItem>[
      item('a', position: 0, sets: 1, reps: 2),
      item('b', position: 1, sets: 1, reps: 2, weightKg: 5),
      item('c', position: 2, sets: 1, reps: 2),
      item('v', position: 3, sets: 1, reps: 2, easierVariantOf: 'a'),
    ],
  ),
);

void main() {
  late SessionRig r;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  AppState state() => r.controller.state;
  SessionState g() => r.session.guided!;

  Future<void> flush() async {
    await settle();
    await r.session.drainNow();
    await settle();
  }

  Future<void> ready({SessionRig? rig}) async {
    r = rig ?? SessionRig(fw: threeItems());
    addTearDown(() => r.dispose());
    await r.bind();
    await r.controller.idle;
    r.backend.sent.clear();
  }

  List<OutboxEntry> written() => <OutboxEntry>[
    ...r.backend.sent,
    ...r.session.sender.outbox.entries,
  ];

  List<OutboxEntry> checkups() => <OutboxEntry>[
    for (final OutboxEntry e in written())
      if (e.kind == OutboxKind.sessionCheckupSubmit) e,
  ];

  Future<void> ev(SessionEvent e) async {
    expect(await r.session.sessionEvent(e), PlanWrite.applied, reason: '$e');
  }

  Future<void> repsDone() async {
    await ev(SessionEvent.tapCount);
    await ev(SessionEvent.tapCount);
    await ev(SessionEvent.setDone);
  }

  /// Session über die Übungen `a` (Variante wegen Schmerz), `b` (erledigt),
  /// `c` (abgebrochen wegen Schmerz); danach abgeschlossen.
  Future<void> guidedMixed() async {
    expect(await r.session.startSession(), PlanWrite.applied);
    expect(g().items.map((SessionItem i) => i.itemId), <String>['a', 'b', 'c']);
    await ev(SessionEvent.start);
    await ev(SessionEvent.reportPain);
    await ev(SessionEvent.acceptVariant);
    await repsDone();
    await repsDone();
    await ev(SessionEvent.reportPain);
    await ev(SessionEvent.abortExercise);
    expect(g().phase, SessionPhase.finished);
    await flush();
  }

  group('Nach „Beenden“ und bei laufender Session (F2-5d-K)', () {
    test('MAJOR-1: Check-up nach „Beenden“ + „Fertig für heute“ wird '
        'angenommen, nicht dauerhaft gehalten', () async {
      await ready();
      expect(await r.session.startSession(), PlanWrite.applied);
      await ev(SessionEvent.start);
      await repsDone();
      expect(await r.session.endSession(), PlanWrite.applied);
      await flush();
      expect(await r.session.finishToday(), PlanWrite.applied);
      final CheckupDraft d = r.session.checkupDraft()!.withRating(4);
      expect(await r.session.submitSessionCheckup(d), PlanWrite.applied);
      await flush();
      await r.session.drainNow(retryDeferred: true);
      await settle();
      expect(
        r.session.sender.outbox.entries.where(
          (OutboxEntry e) => e.kind == OutboxKind.sessionCheckupSubmit,
        ),
        isEmpty,
        reason: 'nichts blockiert oder gehalten',
      );
      expect(r.backend.sessionCheckups, hasLength(1));
      // Die Checklisten-Session steht vor dem Check-up am Server.
      expect(
        r.backend.sent.where(
          (OutboxEntry e) =>
              e.kind == OutboxKind.trainingSessionUpsert &&
              e.upsertSessionId == r.session.records!.checklistSessionId(d0),
        ),
        hasLength(1),
      );
    });

    test('MAJOR-2: „Fertig für heute“ bei laufender Session schließt sie '
        'vorzeitig und öffnet den Abschluss mit Check-up', () async {
      await ready();
      expect(await r.session.startSession(), PlanWrite.applied);
      final String sid = g().sessionId;
      await ev(SessionEvent.start);
      for (final String id in <String>['a', 'b', 'c']) {
        expect(await r.session.checkItem(id), PlanWrite.applied);
      }
      expect(await r.session.finishToday(), PlanWrite.applied);
      await flush();
      expect(r.session.abschluss(), isNotNull);
      expect(r.session.hasResumableSession, isFalse);
      expect(g().sessionId, sid);
      expect(g().way, SessionWay.guided);
      expect(g().phase, SessionPhase.finished);
      expect(r.session.abschluss()!.doneCount, 3);
      expect(r.session.checkupDraft(), isNotNull);
      final CheckupDraft d = r.session.checkupDraft()!.withRating(3);
      expect(await r.session.submitSessionCheckup(d), PlanWrite.applied);
      await flush();
      expect(r.backend.sessionCheckups, hasLength(1));
      expect(
        r.backend.sent.where(
          (OutboxEntry e) =>
              e.kind == OutboxKind.trainingSessionUpsert &&
              e.payload['ended_early'] == true,
        ),
        isNotEmpty,
      );
    });

    test('N1: scheitert das Speichern der Warteschlange, steht der Check-up '
        'trotzdem in der Warteschlange (nicht „gesendet“)', () async {
      await ready();
      expect(await r.session.startSession(), PlanWrite.applied);
      await ev(SessionEvent.start);
      await repsDone();
      expect(await r.session.endSession(), PlanWrite.applied);
      await flush();
      expect(await r.session.finishToday(), PlanWrite.applied);
      final CheckupDraft d = r.session.checkupDraft()!.withRating(4);
      r.kv.failWriteKey = kOutboxStorageKey;
      expect(await r.session.submitSessionCheckup(d), PlanWrite.applied);
      expect(
        r.session.sender.outbox.entries.any(
          (OutboxEntry e) => e.kind == OutboxKind.sessionCheckupSubmit,
        ),
        isTrue,
      );
      expect(r.session.checkupEntry()?.status, isNot(CheckupEntryStatus.sent));
    });

    test('N4: „Fertig für heute“ bei laufender Session zählt nur die Haken '
        'von Heute als erledigt', () async {
      await ready();
      expect(await r.session.startSession(), PlanWrite.applied);
      await ev(SessionEvent.start);
      await r.session.checkItem('a');
      await r.session.checkItem('b');
      expect(await r.session.finishToday(), PlanWrite.applied);
      expect(r.session.abschluss()!.doneCount, 2);
      expect(r.session.abschluss()!.totalCount, 3);
    });

    test('N2: Tageswechsel über Mitternacht schließt die Session nicht, '
        'erst das Zurückkehren aus dem Hintergrund', () async {
      await ready();
      expect(await r.session.startSession(), PlanWrite.applied);
      await ev(SessionEvent.start);
      await ev(SessionEvent.pause);
      r.clock.advanceDays(1);
      expect(r.controller.checkDayChange().changed, isTrue);
      await flush();
      expect(r.session.hasResumableSession, isTrue);
      await r.session.onResume();
      await flush();
      expect(r.session.hasResumableSession, isFalse);
    });

    test('MINOR-3: Session vom Vortag endet beim Zurückkehren wie nach '
        'einem Neustart (ended_early, Tag der Session)', () async {
      await ready();
      expect(await r.session.startSession(), PlanWrite.applied);
      await ev(SessionEvent.start);
      await repsDone();
      await ev(SessionEvent.pause);
      await flush();
      r.backend.sent.clear();
      r.clock.advanceDays(1);
      await r.session.onResume();
      await flush();
      expect(r.session.guided, isNull);
      expect(r.session.hasResumableSession, isFalse);
      final List<OutboxEntry> ends = <OutboxEntry>[
        for (final OutboxEntry e in written())
          if (e.kind == OutboxKind.trainingSessionUpsert &&
              e.payload['ended_early'] == true)
            e,
      ];
      expect(ends, isNotEmpty);
      expect(ends.first.payload['local_day'], '2026-10-07');
    });
  });

  group('Abschluss (beide Wege)', () {
    test('geführte Session: Sicht mit Zeit, Einheit, Streak; Check-up offen, '
        'kein Eintrag auf Heute', () async {
      await ready();
      await guidedMixed();
      expect(r.session.hasPendingAbschluss, isTrue);
      final AbschlussView v = r.session.abschluss()!;
      expect(v.way, SessionWay.guided);
      expect(v.showsTime, isTrue);
      expect(v.minutes, greaterThanOrEqualTo(1));
      expect(v.doneCount, 2);
      expect(v.totalCount, 3);
      expect(v.isPartial, isTrue);
      expect(v.unitName, 'Trainingstag 1');
      expect(v.reward, AbschlussReward.weekProgress);
      expect(v.weekDone, 1);
      expect(v.streakDays, state().streak.count);
      expect(g().unitId, isNotNull);
      expect(r.session.checkupEntry(), isNull);
      expect(r.session.checkupDraft(), isNotNull);
    });

    test('„Fertig für heute“: Abschluss ohne Zeit, „1 von 3“, derselbe '
        'Träger; die Checklisten-Session ist die Session des Check-ups '
        '(A9)', () async {
      await ready();
      expect(r.session.abschluss(), isNull);
      expect(await r.session.checkItem('a'), PlanWrite.applied);
      expect(await r.session.finishToday(), PlanWrite.applied);
      await flush();
      final SessionState doc = g();
      expect(doc.way, SessionWay.checklist);
      expect(doc.phase, SessionPhase.finished);
      expect(doc.sessionId, r.session.records!.checklistSessionId(d0));
      final AbschlussView v = r.session.abschluss()!;
      expect(v.way, SessionWay.checklist);
      expect(v.showsTime, isFalse);
      expect(v.minutes, isNull);
      expect(v.doneCount, 1);
      expect(v.totalCount, 3);
      expect(v.unitName, 'Trainingstag 1');
      expect(r.session.hasPendingAbschluss, isTrue);
      expect(r.session.hasResumableSession, isFalse);
      // Keine übersprungene Übung beim Weg „Fertig für heute“ (A9).
      final CheckupDraft d = r.session.checkupDraft()!;
      expect(d.blocks.map((CheckupBlock b) => b.itemId), <String>['a']);
      expect(d.blocks.any((CheckupBlock b) => b.skipped), isFalse);
      expect(d.opensDetails, isFalse);
    });

    test(
      '„Fertig für heute“ schreibt weiterhin keine Ende-Spalten (A5)',
      () async {
        await ready();
        await r.session.checkItem('a');
        await r.session.finishToday();
        await flush();
        expect(
          r.backend.sent.where(
            (OutboxEntry e) =>
                e.kind == OutboxKind.trainingSessionUpsert &&
                e.payload['ended_at'] != null,
          ),
          isEmpty,
        );
      },
    );

    test('eine abgeschlossene geführte Session bleibt, wenn „Fertig für '
        'heute“ am selben Tag erneut greift', () async {
      await ready();
      await guidedMixed();
      final SessionState before = g();
      expect(await r.session.uncheckItem('a'), PlanWrite.applied);
      expect(await r.session.checkItem('a'), PlanWrite.applied);
      expect(await r.session.finishToday(), PlanWrite.applied);
      expect(identical(r.session.guided, before), isTrue, reason: 'unberührt');
      expect(g().sessionId, before.sessionId);
      expect(g().way, SessionWay.guided);
    });

    test('erneutes „Fertig für heute“ nach Haken zurück behält den '
        'Check-up-Stand der Checklisten-Session', () async {
      await ready();
      await r.session.checkItem('a');
      await r.session.finishToday();
      expect(await r.session.postponeCheckup(), PlanWrite.applied);
      await r.session.uncheckItem('a');
      await r.session.checkItem('a');
      await r.session.checkItem('b');
      expect(await r.session.finishToday(), PlanWrite.applied);
      expect(g().checkupStage, CheckupStage.later);
      expect(g().doneCount, 2);
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.offered);
    });
  });

  group(
    'Speichern: genau ein Eintrag, stabile ID, Reihenfolge (L4-A15, A18)',
    () {
      test('Positionen mit nur den Schlüsseln der Migration, Vorbelegung aus '
          'Schmerz melden, Reihenfolge Session → Ergebnisse → Ende → Check-up; '
          'der Server nimmt ihn an', () async {
        await ready();
        await guidedMixed();
        final String sid = g().sessionId;
        CheckupDraft d = r.session.checkupDraft()!;
        expect(d.opensDetails, isTrue);
        expect(d.canSave, isFalse);
        expect(await r.session.submitSessionCheckup(d), PlanWrite.unchanged);
        expect(checkups(), isEmpty, reason: 'ohne Pflichtantwort nichts');
        d = d
            .withRating(4)
            .toggleDifficulty('b', CheckupDifficulty.hard)
            .setWeightIncreased('b', true);
        expect(await r.session.submitSessionCheckup(d), PlanWrite.applied);
        await flush();

        expect(r.backend.sent.map((OutboxEntry e) => e.kind), <OutboxKind>[
          OutboxKind.trainingSessionUpsert,
          OutboxKind.exerciseResultInsert,
          OutboxKind.exerciseResultInsert,
          OutboxKind.exerciseResultInsert,
          OutboxKind.trainingSessionUpsert,
          OutboxKind.sessionCheckupSubmit,
        ]);
        final Json p = r.backend.sent.last.payload;
        expect(p['id'], checkupIdFor(sid));
        expect(p['id'], uuidFromSeed('checkup|$sid'));
        expect(p['training_session_id'], sid);
        expect(p['local_day'], '2026-10-07');
        expect(p['rating'], 4);
        final List<Json> items = <Json>[
          for (final Object? i in p['items']! as List<Object?>) i! as Json,
        ];
        expect(items, <Json>[
          <String, Object?>{
            'plan_item_id': 'a',
            'exercise_id': 'ex-v',
            'difficulty': 'pain',
          },
          <String, Object?>{
            'plan_item_id': 'b',
            'exercise_id': 'ex-b',
            'difficulty': 'hard',
            'weight_increased': true,
          },
          <String, Object?>{
            'plan_item_id': 'c',
            'exercise_id': 'ex-c',
            'skip_reason': 'pain',
          },
        ]);
        for (final Json i in items) {
          expect(kCheckupItemKeys.containsAll(i.keys), isTrue);
        }
        expect(r.backend.sessionCheckups.keys, <String>[checkupIdFor(sid)]);
        expect(g().checkupStage, CheckupStage.submitted);
        expect(r.session.checkupDraft(), isNull, reason: 'höchstens einer');
      });

      test(
        'Wiederholung und Doppeltipp: kein zweiter Eintrag (Idempotenz)',
        () async {
          await ready();
          await guidedMixed();
          final CheckupDraft d = r.session.checkupDraft()!.withRating(3);
          final List<PlanWrite> both = await Future.wait(<Future<PlanWrite>>[
            r.session.submitSessionCheckup(d),
            r.session.submitSessionCheckup(d),
          ]);
          expect(both, <PlanWrite>[PlanWrite.applied, PlanWrite.unchanged]);
          expect(await r.session.submitSessionCheckup(d), PlanWrite.unchanged);
          await flush();
          expect(checkups(), hasLength(1));
        },
      );

      Future<void> crashBeforeDocumentSaved() async {
        // Das Dokument kommt auf den Stand „offen“ zurück (Absturz vor dem
        // Speichern des Dokuments, der Eintrag steht schon in der
        // Warteschlange bzw. ist gesendet).
        final SessionState saved = g();
        r.kv.values[kSessionStorageKey] = jsonEncode(<String, Object?>{
          ...saved.toJson(),
          'checkupStage': 'pending',
          'checkupDay': null,
        });
        await r.restart();
        await r.session.start();
        await r.session.ensureFramework();
      }

      test(
        'Wiederholung nach Neustart, Eintrag noch in der Warteschlange: kein '
        'zweiter Eintrag',
        () async {
          await ready();
          await guidedMixed();
          // Offline: auch der Versuch beim Neustart scheitert.
          r.backend.scriptedFailures.addAll(const <Object?>[
            BackendFailure(FailureKind.unreachable),
            BackendFailure(FailureKind.unreachable),
            BackendFailure(FailureKind.unreachable),
          ]);
          final CheckupDraft d = r.session.checkupDraft()!.withRating(5);
          expect(await r.session.submitSessionCheckup(d), PlanWrite.applied);
          await settle();
          expect(
            r.session.sender.outbox.entries.where(
              (OutboxEntry e) => e.kind == OutboxKind.sessionCheckupSubmit,
            ),
            hasLength(1),
          );
          await crashBeforeDocumentSaved();
          final CheckupDraft again = r.session.checkupDraft()!.withRating(5);
          expect(
            await r.session.submitSessionCheckup(again),
            PlanWrite.applied,
          );
          await flush();
          expect(checkups(), hasLength(1));
          expect(r.backend.sessionCheckups.length, lessThanOrEqualTo(1));
        },
      );

      test('Wiederholung nach Neustart, Eintrag schon gesendet: gleiche ID, am '
          'Server genau ein Check-up (Erfolg ohne Wirkung)', () async {
        await ready();
        await guidedMixed();
        final CheckupDraft d = r.session.checkupDraft()!.withRating(5);
        await r.session.submitSessionCheckup(d);
        await flush();
        await crashBeforeDocumentSaved();
        final CheckupDraft again = r.session.checkupDraft()!.withRating(2);
        expect(await r.session.submitSessionCheckup(again), PlanWrite.applied);
        await flush();
        expect(
          checkups().map((OutboxEntry e) => e.payload['id']).toSet(),
          <Object?>{checkupIdFor(g().sessionId)},
        );
        expect(r.backend.sessionCheckups, hasLength(1));
        expect(
          r.backend.sessionCheckups.values.single['rating'],
          5,
          reason: 'die Wiederholung ändert nichts',
        );
      });

      test('„Fertig für heute“: Speichern über die Checklisten-Session, ohne '
          'Gründe; der Server nimmt ihn an', () async {
        await ready();
        await r.session.checkItem('a');
        await r.session.checkItem('b');
        await r.session.finishToday();
        await flush();
        final String sid = r.session.records!.checklistSessionId(d0);
        final CheckupDraft d = r.session
            .checkupDraft()!
            .withRating(2)
            .toggleDifficulty('a', CheckupDifficulty.easy)
            .toggleSkipReason('a', SkipReason.time);
        expect(await r.session.submitSessionCheckup(d), PlanWrite.applied);
        await flush();
        final Json p = checkups().single.payload;
        expect(p['training_session_id'], sid);
        expect(p['id'], checkupIdFor(sid));
        expect(p['local_day'], '2026-10-07');
        expect(p['items'], <Object?>[
          <String, Object?>{
            'plan_item_id': 'a',
            'exercise_id': 'ex-a',
            'difficulty': 'easy',
          },
        ]);
        expect(r.backend.sessionCheckups, hasLength(1));
      });

      test('Entwurf einer anderen Session und Session ohne Abschluss: nichts '
          'eingereiht', () async {
        await ready();
        await guidedMixed();
        final CheckupDraft other = r.session.checkupDraft()!.withRating(3);
        await r.session.checkItem('a');
        // Eine neue Session ersetzt das Dokument.
        expect(await r.session.uncheckItem('a'), PlanWrite.applied);
        await r.session.startSession();
        expect(
          await r.session.submitSessionCheckup(other),
          PlanWrite.unchanged,
          reason: 'laufende Session, kein Abschluss',
        );
        expect(await r.session.postponeCheckup(), PlanWrite.unchanged);
        await flush();
        expect(checkups(), isEmpty);
      });

      test('Der Check-up steht nie vor dem Ende-Upsert, auch wenn er sofort '
          'nach dem letzten Ereignis gespeichert wird', () async {
        await ready();
        expect(await r.session.startSession(), PlanWrite.applied);
        await ev(SessionEvent.start);
        await repsDone();
        await repsDone();
        // Letzte Übung, ohne auf das Einreihen zu warten.
        await ev(SessionEvent.tapCount);
        await ev(SessionEvent.tapCount);
        final Future<PlanWrite> last = r.session.sessionEvent(
          SessionEvent.setDone,
        );
        expect(g().phase, SessionPhase.finished);
        final CheckupDraft d = r.session.checkupDraft()!.withRating(4);
        final Future<PlanWrite> saved = r.session.submitSessionCheckup(d);
        expect(await last, PlanWrite.applied);
        expect(await saved, PlanWrite.applied);
        await flush();
        final List<OutboxKind> kinds = <OutboxKind>[
          for (final OutboxEntry e in r.backend.sent) e.kind,
        ];
        expect(kinds.last, OutboxKind.sessionCheckupSubmit);
        expect(kinds[kinds.length - 2], OutboxKind.trainingSessionUpsert);
        expect(r.backend.sent[kinds.length - 2].payload['ended_at'], isNotNull);
        expect(
          kinds.where((OutboxKind k) => k == OutboxKind.exerciseResultInsert),
          hasLength(3),
        );
      });
    },
  );

  group('„Später“ (A12) und der Eintrag auf Heute', () {
    test('Später: Eintrag angeboten bis Tagesende; Speichern danach möglich; '
        'der Eintrag wechselt über Warteschlange zu „gesendet“', () async {
      await ready();
      await guidedMixed();
      expect(await r.session.postponeCheckup(), PlanWrite.applied);
      expect(g().checkupStage, CheckupStage.later);
      expect(g().checkupDay, d0);
      final CheckupEntry? e = r.session.checkupEntry();
      expect(e?.status, CheckupEntryStatus.offered);
      expect(e?.canOpen, isTrue);
      expect(
        await r.session.postponeCheckup(),
        PlanWrite.unchanged,
        reason: 'Doppeltipp',
      );
      expect(r.session.hasPendingAbschluss, isFalse);

      final Completer<void> gate = Completer<void>();
      r.backend.onSend = (OutboxEntry e) async {
        if (e.kind == OutboxKind.sessionCheckupSubmit) await gate.future;
      };
      final CheckupDraft d = r.session.checkupDraft()!.withRating(4);
      expect(await r.session.submitSessionCheckup(d), PlanWrite.applied);
      await settle();
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.sending);
      gate.complete();
      await flush();
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.sent);
      expect(r.session.checkupEntry()?.canOpen, isFalse);
    });

    test('Tagesende: am nächsten Kalendertag ist der Eintrag weg (auch ohne '
        'Neustart)', () async {
      await ready();
      await guidedMixed();
      await r.session.postponeCheckup();
      expect(r.session.checkupEntry(), isNotNull);
      r.clock.set(DateTime(2026, 10, 7, 23, 59, 59));
      expect(r.session.checkupEntry(), isNotNull);
      r.clock.set(DateTime(2026, 10, 8, 0, 0, 1));
      expect(r.session.checkupEntry(), isNull);
    });

    test(
      'Neustart am selben Tag: „Später“ bleibt; am nächsten Tag: weg',
      () async {
        await ready();
        await guidedMixed();
        await r.session.postponeCheckup();
        await flush();
        r.clock.advance(const Duration(hours: 2));
        await r.restart();
        await r.session.start();
        expect(r.session.checkupEntry()?.status, CheckupEntryStatus.offered);
        await r.session.ensureFramework();
        await r.restart();
        r.clock.advanceDays(1);
        await r.session.start();
        expect(r.session.checkupEntry(), isNull);
        expect(r.session.guided, isNull);
        expect(r.kv.values.containsKey(kSessionStorageKey), isFalse);
      },
    );

    test('Abschluss beim Beenden der App noch offen: nach dem Neustart wird '
        'der Check-up wie „Später“ angeboten', () async {
      await ready();
      await guidedMixed();
      expect(r.session.hasPendingAbschluss, isTrue);
      r.clock.advance(const Duration(minutes: 5));
      await r.restart();
      await r.session.start();
      expect(r.session.hasPendingAbschluss, isFalse);
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.offered);
      expect(r.session.abschluss(), isNotNull);
    });

    test(
      'gespeichert: Neustart zeigt den Stand, kein zweites Speichern',
      () async {
        await ready();
        await guidedMixed();
        final CheckupDraft d = r.session.checkupDraft()!.withRating(2);
        await r.session.submitSessionCheckup(d);
        await flush();
        await r.restart();
        await r.session.start();
        expect(g().checkupStage, CheckupStage.submitted);
        expect(r.session.checkupDraft(), isNull);
        expect(r.session.checkupEntry()?.status, CheckupEntryStatus.sent);
        expect(await r.session.submitSessionCheckup(d), PlanWrite.unchanged);
        await flush();
        expect(checkups(), hasLength(1));
      },
    );

    test('offline: nach einem Fehlversuch „wartet“, danach „gesendet“ '
        '(die Warteschlange erhält den Eintrag)', () async {
      await ready();
      await guidedMixed();
      r.backend.scriptedFailures.add(
        const BackendFailure(FailureKind.unreachable),
      );
      final CheckupDraft d = r.session.checkupDraft()!.withRating(4);
      await r.session.submitSessionCheckup(d);
      await settle();
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.waiting);
      expect(checkups(), hasLength(1));
      await r.session.drainNow(retryDeferred: true);
      await flush();
      await r.session.drainNow();
      await flush();
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.sent);
      expect(r.backend.sessionCheckups, hasLength(1));
    });

    test('Session fehlt am Server: der Eintrag wird gehalten, nicht '
        'verworfen (8.11), Chip „wartet“', () async {
      await ready();
      await guidedMixed();
      final String sid = g().sessionId;
      r.backend.sessionRows.remove(sid);
      r.backend.sessionIds.remove(sid);
      final CheckupDraft d = r.session.checkupDraft()!.withRating(4);
      await r.session.submitSessionCheckup(d);
      await flush();
      expect(r.backend.sessionCheckups, isEmpty);
      final OutboxEntry held = r.session.sender.outbox.entries.singleWhere(
        (OutboxEntry e) => e.kind == OutboxKind.sessionCheckupSubmit,
      );
      expect(held.isBlocked, isTrue);
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.waiting);
    });
  });

  group('Mitternacht (L4-A14, Fixture f)', () {
    test('Session über Mitternacht: Check-up trägt den Starttag, „Später“ '
        'gilt für den Kalendertag der Wahl', () async {
      final Map<String, dynamic> f = readLocalDayFixture(
        'f_session_over_midnight.json',
      );
      final DateTime start = DateTime.parse(
        ((f['session_start'] as Map<String, dynamic>)['device_time'] as String)
            .substring(0, 19),
      );
      final LocalDay startDay = LocalDay.parse(
        (f['session_start'] as Map<String, dynamic>)['local_day'] as String,
      );
      await ready(
        rig: SessionRig(
          fw: sampleFramework(
            plan0: plan(
              items: <PlanItem>[
                item('a', position: 0, sets: 1, reps: 2),
                item('b', position: 1, sets: 1, reps: 2),
              ],
            ),
          ),
          now: start,
        ),
      );
      await r.session.startSession();
      await ev(SessionEvent.start);
      await repsDone();
      r.clock.set(start.add(const Duration(minutes: 20)));
      expect(r.controller.checkDayChange().changed, isTrue);
      await repsDone();
      await flush();
      expect(g().phase, SessionPhase.finished);
      expect(state().day.dayKey, startDay.addDays(1));
      expect(g().unitId, isNotNull, reason: 'Einheit des Starttags');

      expect(await r.session.postponeCheckup(), PlanWrite.applied);
      expect(g().checkupDay, startDay.addDays(1));
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.offered);
      final CheckupDraft d = r.session.checkupDraft()!.withRating(3);
      await r.session.submitSessionCheckup(d);
      await flush();
      expect(checkups().single.payload['local_day'], startDay.toString());
      expect(r.backend.sessionCheckups, hasLength(1));
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.sent);
    });
  });

  group('Schreibtor (Regel 15, L4-A19): kein Zustand geändert, nichts '
      'eingereiht', () {
    Future<void> finished() async {
      await ready();
      await guidedMixed();
    }

    Future<void> expectBlocked(CheckupDraft d) async {
      final int queued = r.session.sender.outbox.length;
      final SessionState? g1 = r.session.guided;
      final AppState s1 = state();
      final Future<PlanWrite> a = r.session.submitSessionCheckup(d);
      final Future<PlanWrite> b = r.session.postponeCheckup();
      expect(identical(r.session.guided, g1), isTrue);
      expect(identical(state(), s1), isTrue);
      expect(await a, PlanWrite.blocked);
      expect(await b, PlanWrite.blocked);
      expect(r.session.sender.outbox.length, queued);
    }

    test('„Alles löschen“ läuft, danach ist die Session weg', () async {
      await finished();
      final CheckupDraft d = r.session.checkupDraft()!.withRating(3);
      r.backend.deleteGate = Completer<void>();
      final Future<void> deleting = r.controller.deleteAll();
      await settle();
      expect(r.controller.isDeleting, isTrue);
      await expectBlocked(d);
      r.backend.deleteGate!.complete();
      await deleting;
      await flush();
      expect(checkups(), isEmpty);
      expect(r.session.guided, isNull);
      expect(r.session.checkupEntry(), isNull);
      expect(r.session.abschluss(), isNull);
      expect(r.kv.values.containsKey(kSessionStorageKey), isFalse);
    });

    test('`dataGone`', () async {
      await finished();
      final CheckupDraft d = r.session.checkupDraft()!.withRating(3);
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await expectLater(r.controller.deleteAll(), throwsA(anything));
      expect(r.controller.isDataGone, isTrue);
      await expectBlocked(d);
      await settle();
      expect(checkups(), isEmpty);
    });

    test('Bindung gelöst: während und nach dem Aufräumen', () async {
      await finished();
      final CheckupDraft d = r.session.checkupDraft()!.withRating(3);
      final Future<void> lost = r.session.handleBindingLost();
      await expectBlocked(d);
      await lost;
      await settle();
      expect(await r.session.submitSessionCheckup(d), PlanWrite.blocked);
      expect(await r.session.postponeCheckup(), PlanWrite.blocked);
      expect(checkups(), isEmpty);
    });

    test('Neubindung läuft', () async {
      await finished();
      final CheckupDraft d = r.session.checkupDraft()!.withRating(3);
      r.backend.redeemGate = Completer<void>();
      final Future<Object?> redeeming = r.session.redeem('ABCDE-FGHJK');
      await settle();
      await expectBlocked(d);
      r.backend.redeemGate!.complete();
      await redeeming;
      await flush();
      expect(checkups(), isEmpty);
    });

    test('Tor schließt nach der Prüfung, vor dem Einreihen: nichts '
        'eingereiht, Zustand zurückgenommen oder Dokument gelöscht', () async {
      await finished();
      final CheckupDraft d = r.session.checkupDraft()!.withRating(3);
      r.backend.deleteGate = Completer<void>();
      final Future<PlanWrite> saving = r.session.submitSessionCheckup(d);
      final Future<void> deleting = r.controller.deleteAll();
      expect(await saving, PlanWrite.blocked);
      r.backend.deleteGate!.complete();
      await deleting;
      await flush();
      expect(checkups(), isEmpty);
    });

    test('Check-up-Weg des Tages „Fertig für heute“: dasselbe Tor', () async {
      await ready();
      await r.session.checkItem('a');
      await r.session.finishToday();
      final CheckupDraft d = r.session.checkupDraft()!.withRating(3);
      r.backend.deleteGate = Completer<void>();
      final Future<void> deleting = r.controller.deleteAll();
      await settle();
      await expectBlocked(d);
      r.backend.deleteGate!.complete();
      await deleting;
      await flush();
      expect(checkups(), isEmpty);
    });
  });

  group('Datenschutz (L4-A20)', () {
    test('Dokument und Eintrag tragen keine Gesundheitsdaten im Klartext der '
        'IDs (A14); „Alles löschen“ leert die Warteschlange samt offenem '
        'Check-up', () async {
      await ready();
      await guidedMixed();
      final String sid = g().sessionId;
      expect(isUuid(checkupIdFor(sid)), isTrue);
      expect(checkupIdFor(sid), isNot(contains('pain')));
      r.backend.scriptedFailures.add(
        const BackendFailure(FailureKind.unreachable),
      );
      await r.session.submitSessionCheckup(
        r.session.checkupDraft()!.withRating(1),
      );
      await settle();
      expect(checkups(), isNotEmpty);
      await r.controller.deleteAll();
      await flush();
      expect(r.session.sender.outbox.isEmpty, isTrue);
      expect(r.kv.values.containsKey(kSessionStorageKey), isFalse);
    });
  });
}
