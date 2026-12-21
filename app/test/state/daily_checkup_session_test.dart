// Tages-Check-up, Rückkanal `warning_raised`, Kürzung und Frage an meinen
// Physio über die Sitzung (F2-6b2; L5-A1 bis A4, A7, A9 bis A13; Brief
// E-V3-9): echte Verdrahtung (`buildProductionBackend`) mit
// `FakePatientBackend` wie Migration 09.
import 'dart:async';

import 'package:curaone/data/state_store.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/daily_checkup_draft.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/plan_training.dart';
import 'package:curaone/logic/question_view.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/backend_rig.dart';
import '../support/framework_builders.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

Future<void> settle([int rounds = 10]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

DailyCheckupDraft answered(
  LocalDay day, {
  int pain = 2,
  int swelling = 0,
  int mood = 4,
}) =>
    DailyCheckupDraft.start(day)
        .withWellbeing(4)
        .withPain(pain)
        .withSwelling(swelling)
        .withMotivation(3)
        .withLimitations(DailyLimitation.mild)
        .withMood(mood);

void main() {
  late Rig r;
  bool offline = false;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    offline = false;
    r = Rig();
    r.backend.onSend = (OutboxEntry e) async {
      if (offline) throw netFail;
    };
    addTearDown(() => r.dispose());
  });

  BackendSession s() => r.session;

  Future<void> ready() async {
    await r.bind();
    await r.controller.idle;
    r.backend.sent.clear();
    r.backend.calls.clear();
  }

  Future<void> flush() async {
    await settle();
    await s().drainNow();
    await settle();
  }

  Future<void> restart() async {
    await settle();
    await r.restart();
    expect(await s().start(), SessionStart.ready);
    await s().ensureFramework();
    await settle();
  }

  List<OutboxEntry> ofKind(OutboxKind k) => <OutboxEntry>[
    for (final OutboxEntry e in <OutboxEntry>[
      ...r.backend.sent,
      ...s().sender.outbox.entries,
    ])
      if (e.kind == k) e,
  ];

  group('Senden (L5-A1, L5-A3)', () {
    test('genau ein daily_checkup_submit mit stabiler ID aus Patient und Tag; '
        'Stufe sending → done', () async {
      await ready();
      expect(s().dailyCheckup!.stage, DailyCheckupStage.open);
      final Future<PlanWrite> f = s().submitDailyCheckup(answered(d0));
      expect(s().dailyCheckup!.stage, DailyCheckupStage.sending);
      expect(await f, PlanWrite.applied);
      await flush();
      expect(s().dailyCheckup!.stage, DailyCheckupStage.done);
      final OutboxEntry e = ofKind(OutboxKind.dailyCheckupSubmit).single;
      expect(e.payload['id'], dailyCheckupIdFor(kPatientId, d0));
      expect(e.payload['local_day'], '$d0');
      expect(e.payload['limitations'], 'mild');
      expect(s().showsDailyWarning, isFalse);
    });

    test('unvollständig oder zweimal: nichts doppelt eingereiht', () async {
      await ready();
      expect(
        await s().submitDailyCheckup(DailyCheckupDraft.start(d0).withPain(3)),
        PlanWrite.unchanged,
      );
      final Future<PlanWrite> first = s().submitDailyCheckup(answered(d0));
      final Future<PlanWrite> second = s().submitDailyCheckup(answered(d0));
      expect(await first, PlanWrite.applied);
      expect(await second, PlanWrite.unchanged);
      await flush();
      expect(
        await s().submitDailyCheckup(answered(d0, pain: 9)),
        PlanWrite.unchanged,
      );
      await flush();
      expect(ofKind(OutboxKind.dailyCheckupSubmit), hasLength(1));
    });

    test(
      'offline: waiting, danach gesendet; Warteschlange nach Neustart',
      () async {
        await ready();
        offline = true;
        await s().submitDailyCheckup(answered(d0));
        await flush();
        expect(s().dailyCheckup!.stage, DailyCheckupStage.waiting);
        await restart();
        expect(s().dailyCheckup!.stage, DailyCheckupStage.waiting);
        offline = false;
        await flush();
        expect(s().dailyCheckup!.stage, DailyCheckupStage.done);
        expect(r.backend.dailyCheckups, hasLength(1));
      },
    );

    test('anderer Check-up des Tages schon am Server: already_submitted gilt '
        'als gesendet, ohne Hinweis', () async {
      await ready();
      r.backend.dailyCheckups['fremd'] = <String, Object?>{
        'id': 'fremd',
        'patient_id': kPatientId,
        'local_day': '$d0',
      };
      await s().submitDailyCheckup(answered(d0, pain: 9));
      await flush();
      expect(s().dailyCheckup!.stage, DailyCheckupStage.done);
      expect(s().showsDailyWarning, isFalse);
      expect(s().sender.outbox.isEmpty, isTrue);
    });

    test('Tageswechsel zwischen Öffnen und Senden: Tag des Öffnens, die '
        'heutige Karte bleibt offen und ungekürzt', () async {
      await ready();
      final DailyCheckupDraft opened = answered(d0, pain: 8);
      r.clock.advanceDays(1);
      expect(await s().submitDailyCheckup(opened), PlanWrite.applied);
      await flush();
      final OutboxEntry e = ofKind(OutboxKind.dailyCheckupSubmit).single;
      expect(e.payload['local_day'], '$d0');
      expect(e.payload['id'], dailyCheckupIdFor(kPatientId, d0));
      expect(s().dailyCheckup!.day, d0.addDays(1));
      expect(s().dailyCheckup!.stage, DailyCheckupStage.open);
      expect(s().showsDailyWarning, isFalse);
      r.controller.checkDayChange();
      expect(s().todayPain, isNull);
      // Ein zweites Senden desselben Entwurfs reiht nichts mehr ein.
      expect(await s().submitDailyCheckup(opened), PlanWrite.unchanged);
    });

    test('Abbruch zwischen Einreihen und Speichern: nach dem Neustart gilt '
        'der Check-up aus der Warteschlange', () async {
      await ready();
      offline = true;
      r.kv.failWriteKey = kCheckupStorageKey;
      await s().submitDailyCheckup(answered(d0, pain: 7));
      await flush();
      expect(r.kv.values.containsKey(kCheckupStorageKey), isFalse);
      r.kv.failWriteKey = null;
      await restart();
      expect(s().dailyCheckup!.stage, DailyCheckupStage.waiting);
      expect(s().todayPain, 7);
      expect(r.kv.values.containsKey(kCheckupStorageKey), isTrue);
    });
  });

  group('Wegklicken (L5-A2)', () {
    test('nur lokal, bleibt nach Neustart weg, am nächsten Tag wieder da; '
        'Beantworten danach am selben Tag möglich', () async {
      await ready();
      expect(await s().dismissDailyCheckup(), PlanWrite.applied);
      expect(await s().dismissDailyCheckup(), PlanWrite.unchanged);
      expect(s().dailyCheckup!.stage, DailyCheckupStage.dismissed);
      await flush();
      expect(s().sender.outbox.isEmpty, isTrue);
      expect(
        r.backend.calls.where((String c) => c.startsWith('send:')),
        isEmpty,
      );
      await restart();
      expect(s().dailyCheckup!.stage, DailyCheckupStage.dismissed);
      expect(await s().submitDailyCheckup(answered(d0)), PlanWrite.applied);
      await flush();
      expect(s().dailyCheckup!.stage, DailyCheckupStage.done);
      r.clock.advanceDays(1);
      await restart();
      expect(s().dailyCheckup!.stage, DailyCheckupStage.open);
      expect(s().dailyCheckup!.day, d0.addDays(1));
    });
  });

  group('Rückgängig nach „Heute nicht“ (Ergänzung 5, 2.3)', () {
    test('Karte wieder offen, nur lokal, auch nach Neustart; ohne '
        'Wegklicken wirkungslos', () async {
      await ready();
      expect(await s().reopenDailyCheckup(), PlanWrite.unchanged);
      expect(await s().dismissDailyCheckup(), PlanWrite.applied);
      expect(await s().reopenDailyCheckup(), PlanWrite.applied);
      expect(s().dailyCheckup!.stage, DailyCheckupStage.open);
      expect(await s().reopenDailyCheckup(), PlanWrite.unchanged);
      await flush();
      expect(s().sender.outbox.isEmpty, isTrue);
      expect(
        r.backend.calls.where((String c) => c.startsWith('send:')),
        isEmpty,
      );
      await restart();
      expect(s().dailyCheckup!.stage, DailyCheckupStage.open);
    });

    test('nach dem Beantworten wirkungslos', () async {
      await ready();
      await s().dismissDailyCheckup();
      await s().submitDailyCheckup(answered(d0));
      await flush();
      expect(await s().reopenDailyCheckup(), PlanWrite.unchanged);
      expect(s().dailyCheckup!.stage, DailyCheckupStage.done);
    });
  });

  group('Fester Hinweis (L5-A7, L5-A8)', () {
    test('warning_raised: Hinweis bis Tagesende, auch nach Neustart; '
        'Wiederholung zeigt ihn nicht erneut', () async {
      await ready();
      await s().submitDailyCheckup(answered(d0, pain: 7));
      await flush();
      expect(s().showsDailyWarning, isTrue);
      await restart();
      expect(s().showsDailyWarning, isTrue);
      expect(await s().acknowledgeDailyWarning(), PlanWrite.applied);
      expect(s().showsDailyWarning, isFalse);
      // Eine erneute Zustellung desselben Check-ups setzt nichts.
      await s().sender.enqueue(ofKind(OutboxKind.dailyCheckupSubmit).first);
      await flush();
      expect(s().showsDailyWarning, isFalse);
      await restart();
      expect(s().showsDailyWarning, isFalse);
    });

    test('Hinweis am nächsten Tag weg', () async {
      await ready();
      await s().submitDailyCheckup(answered(d0, swelling: 3));
      await flush();
      expect(s().showsDailyWarning, isTrue);
      r.clock.advanceDays(1);
      expect(s().showsDailyWarning, isFalse);
    });

    test('offline: erst nach dem Senden', () async {
      await ready();
      offline = true;
      await s().submitDailyCheckup(answered(d0, pain: 9));
      await flush();
      expect(s().showsDailyWarning, isFalse);
      offline = false;
      await flush();
      expect(s().showsDailyWarning, isTrue);
    });

    test('Stimmungs-Kette: nie ein Hinweis', () async {
      await ready();
      for (int i = 1; i <= 4; i++) {
        await r.backend.send(
          dailyCheckupEntry(
            entryId: 'pre-$i',
            now: DateTime.utc(2026, 10, 7),
            checkupId: 'pre-$i',
            localDay: d0.addDays(-i),
            pain: 1,
            wellbeing: 2,
            motivation: 2,
            swelling: 0,
            limitations: 'none',
            mood: 1,
          ),
        );
      }
      await s().submitDailyCheckup(answered(d0, mood: 1));
      await flush();
      expect(
        r.backend.warningSigns.map((FakeWarningSign w) => w.reasonCode),
        contains('mood_low_streak'),
      );
      expect(s().showsDailyWarning, isFalse);
    });
  });

  group('Kürzung (L5-A9, L5-A10)', () {
    List<String> listedIds() => <String>[
      for (final PlanItem i in planItemsOf(s())) i.id,
    ];

    test('ab Schmerz 6 gekürzt, bei 5 und ohne Check-up nicht; '
        'Haken, Rücknahme und Streak unverändert', () async {
      await ready();
      final List<String> plain = listedIds();
      expect(s().isTodayShortened, isFalse);
      // Haken vor dem Check-up.
      expect(await s().checkItem(plain.first), PlanWrite.applied);
      await flush();
      final int streak = r.controller.state.streak.count;
      final Object? resultId = r.backend.sent
          .firstWhere(
            (OutboxEntry e) => e.kind == OutboxKind.exerciseResultInsert,
          )
          .payload['id'];

      await s().submitDailyCheckup(answered(d0, pain: 6));
      await flush();
      expect(s().todayPain, 6);
      expect(s().isTodayShortened, isTrue);
      final List<PlanItem> short = planItemsOf(s());
      // Der abgehakte Eintrag bleibt mit seiner ID gelistet und abgehakt.
      expect(short.map((PlanItem i) => i.id), contains(plain.first));
      expect(r.controller.state.day.checked, <String>[plain.first]);
      expect(r.controller.state.streak.count, streak);
      // Rücknahme trifft dasselbe Ergebnis.
      expect(await s().uncheckItem(plain.first), PlanWrite.applied);
      await flush();
      expect(
        r.backend.sent
            .lastWhere(
              (OutboxEntry e) => e.kind == OutboxKind.exerciseResultDelete,
            )
            .payload['id'],
        resultId,
      );
      // Wirkt nach dem Neustart (aus `curaone.checkup.v1`).
      await restart();
      expect(s().todayPain, 6);
      expect(s().isTodayShortened, isTrue);
    });

    test('Schmerz 5: unverändert', () async {
      await ready();
      final List<String> plain = listedIds();
      await s().submitDailyCheckup(answered(d0, pain: 5));
      await flush();
      expect(s().todayPain, 5);
      expect(s().isTodayShortened, isFalse);
      expect(listedIds(), plain);
    });

    test('gekürzte Mengen in Abhaken und Session-Momentaufnahme', () async {
      await ready();
      await s().submitDailyCheckup(answered(d0, pain: 8));
      await flush();
      final PlanItem a = planItemsOf(s())
          .firstWhere((PlanItem i) => i.id == 'a');
      expect(a.sets, 2, reason: '3 Sätze → aufgerundet die Hälfte');
      expect(await s().startSession(), PlanWrite.applied);
      expect(s().guided!.items.first.sets, 2);
    });
  });

  group('Frage an meinen Physio (L5-A11)', () {
    test('genau ein question_submit; sofort in der Liste; offen nach dem '
        'Senden und Laden; besprochen nach dem Aktualisieren', () async {
      await ready();
      final QuestionWrite w = await s().askPhysio('Wann darf ich joggen?');
      expect(w.write, PlanWrite.applied);
      expect(s().questionEntries().single.status, QuestionEntryStatus.sending);
      expect(s().openQuestionCount, 1);
      await flush();
      expect(ofKind(OutboxKind.questionSubmit), hasLength(1));
      expect(s().questionEntries().single.status, QuestionEntryStatus.open);
      await s().refreshFramework();
      expect(s().framework!.questions.single.id, w.questionId);
      r.backend.markQuestionDiscussed(w.questionId!);
      await s().refreshFramework();
      expect(
        s().questionEntries().single.status,
        QuestionEntryStatus.discussed,
      );
      expect(s().openQuestionCount, 0);
    });

    test('leer und zu lang: nichts eingereiht', () async {
      await ready();
      expect((await s().askPhysio('   ')).write, PlanWrite.unchanged);
      expect(
        (await s().askPhysio('x' * (kQuestionMaxLength + 1))).write,
        PlanWrite.unchanged,
      );
      expect(
        (await s().askPhysio('x' * kQuestionMaxLength)).write,
        PlanWrite.applied,
      );
      expect(ofKind(OutboxKind.questionSubmit), hasLength(1));
    });

    test(
      'offline: wartet; dauerhaft abgelehnt: gehalten bis „Alles löschen“',
      () async {
        await ready();
        offline = true;
        await s().askPhysio('Frage eins');
        await flush();
        expect(
          s().questionEntries().single.status,
          QuestionEntryStatus.waiting,
        );
        offline = false;
        r.backend.scriptedFailures.add(
          const BackendFailure(
            FailureKind.rejected,
            sqlState: '42501',
            message: 'not_allowed',
          ),
        );
        await flush();
        expect(
          s().questionEntries().single.status,
          QuestionEntryStatus.notSent,
        );
        expect(s().sender.outbox.entries.single.isHeldQuestion, isTrue);
        // Kein „wartet“-Versprechen: eigener Zustand, nicht im Sync-Hinweis.
        expect(s().blockedCount, 0);
        await restart();
        expect(
          s().questionEntries().single.status,
          QuestionEntryStatus.notSent,
        );
        await r.controller.deleteAll();
        r.controller.completeDeletion();
        expect(s().questionEntries(), isEmpty);
        expect(r.kv.values, isEmpty);
      },
    );
  });

  group('Schreibtor (L5-A12) und Löschen (L5-A13)', () {
    test(
      'während der Neubindung: nichts geändert, nichts eingereiht',
      () async {
        await ready();
        r.backend.redeemGate = Completer<void>();
        final Future<Object?> redeeming = s().redeem('ABCDE-FGHJK');
        await settle();
        expect(await s().submitDailyCheckup(answered(d0)), PlanWrite.blocked);
        expect(await s().dismissDailyCheckup(), PlanWrite.blocked);
        expect(await s().reopenDailyCheckup(), PlanWrite.blocked);
        expect(await s().acknowledgeDailyWarning(), PlanWrite.blocked);
        expect((await s().askPhysio('Frage')).write, PlanWrite.blocked);
        expect(s().dailyCheckup!.stage, DailyCheckupStage.open);
        r.backend.redeemGate!.complete();
        await redeeming;
        await flush();
        expect(ofKind(OutboxKind.dailyCheckupSubmit), isEmpty);
        expect(ofKind(OutboxKind.questionSubmit), isEmpty);
      },
    );

    test(
      'Bindung gelöst, während das Einreihen wartet: nichts eingereiht',
      () async {
        await ready();
        final String first = planItemsOf(s()).first.id;
        final Future<PlanWrite> check = s().checkItem(first);
        final Future<PlanWrite> submit = s().submitDailyCheckup(answered(d0));
        final Future<QuestionWrite> ask = s().askPhysio('Frage');
        final Future<void> lost = s().handleBindingLost();
        await check;
        expect(await submit, PlanWrite.blocked);
        expect((await ask).write, PlanWrite.blocked);
        await lost;
        expect(ofKind(OutboxKind.dailyCheckupSubmit), isEmpty);
        expect(ofKind(OutboxKind.questionSubmit), isEmpty);
        expect(s().dailyCheckup, isNull);
        expect(r.kv.values.containsKey(kCheckupStorageKey), isFalse);
      },
    );

    test('„Alles löschen“ entfernt curaone.checkup.v1 und die offenen '
        'Einträge', () async {
      await ready();
      offline = true;
      await s().submitDailyCheckup(answered(d0, pain: 8));
      await s().askPhysio('Frage');
      await flush();
      expect(r.kv.values.containsKey(kCheckupStorageKey), isTrue);
      offline = false;
      r.backend.onSend = (OutboxEntry e) async => throw netFail;
      await r.controller.deleteAll();
      r.controller.completeDeletion();
      expect(r.kv.values.containsKey(kCheckupStorageKey), isFalse);
      expect(s().sender.outbox.isEmpty, isTrue);
      expect(s().todayPain, isNull);
    });

    test(
      'Neubindung an einen anderen Patienten verwirft den Check-up',
      () async {
        await ready();
        await s().submitDailyCheckup(answered(d0, pain: 8));
        await flush();
        expect(s().todayPain, 8);
        r.backend.patientId = 'patient-2';
        r.backend.framework = sampleFramework(patientId: 'patient-2');
        await s().redeem('ABCDE-FGHJK');
        await settle();
        expect(s().todayPain, isNull);
        expect(s().dailyCheckup!.stage, DailyCheckupStage.open);
        expect(r.kv.values.containsKey(kCheckupStorageKey), isFalse);
      },
    );
  });
}

/// Die Liste von Heute, wie Abhaken und Anzeige sie sehen (`TodayData`
/// liest dieselbe Funktion mit `todayPain`).
List<PlanItem> planItemsOf(BackendSession s) => planItemsForDay(
  plan: s.framework!.plan!,
  day: s.controller.state.day,
  timeChoice: s.controller.state.prefs.timeChoice,
  pain: s.todayPain,
);
