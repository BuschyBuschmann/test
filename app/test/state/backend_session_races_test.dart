// Korrektur F2-4a1-K (Review F2-4a1-R): Neubindung an einen anderen
// Patienten (B-11), Framework-Laden gegen Löschen/Bindungsverlust (Plan 8.10)
// und unvollständige Löschung über den Hook des Controllers. Läuft über die
// echte Verdrahtung (`buildProductionBackend`) mit `FakePatientBackend`.
import 'dart:async';

import 'package:curaone/backend/outbox_sender.dart';
import 'package:curaone/data/account_deleter.dart';
import 'package:curaone/data/account_repository.dart';
import 'package:curaone/data/record_repository.dart';
import 'package:curaone/data/state_store.dart';
import 'package:curaone/logic/account.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:curaone/state/session_sources.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/backend_rig.dart';
import '../support/framework_builders.dart';

Future<void> settle([int rounds = 5]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

OutboxEntry oldQuestion(String id) => questionEntry(
  entryId: id,
  now: DateTime.utc(2026, 10, 7),
  questionId: 'q-$id',
  text: 'Frage',
);

Matcher incomplete(DeletionOutcome outcome) => throwsA(
  isA<DeletionIncompleteException>().having(
    (DeletionIncompleteException e) => e.outcome,
    'outcome',
    outcome,
  ),
);

void main() {
  late Rig r;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    r = Rig();
    addTearDown(() => r.dispose());
  });

  Future<String?> storedState() =>
      SharedPreferencesAsync().getString(kStateStorageKey);

  List<String> sentIds() =>
      r.backend.sent.map((OutboxEntry e) => e.id).toList();

  group('MAJOR-1: Neubindung an einen anderen Patienten (B-11)', () {
    test('ein wartender Eintrag des alten Kontos wird nie gesendet', () async {
      await r.bind();
      r.backend.sent.clear();
      r.backend.scriptedFailures.add(netFail);
      await r.session.sender.enqueue(oldQuestion('old-q'));
      expect((await r.session.drainNow()).stop, DrainStop.retryLater);

      r.backend.patientId = 'patient-2';
      final BindOutcome out = await r.session.redeem('ABCDE-FGHJK');
      expect(out.account?.patientId, 'patient-2');
      await settle();
      await r.session.sender.drain();

      expect(sentIds(), isNot(contains('old-q')));
      expect(r.backend.sent.map((OutboxEntry e) => e.kind), <OutboxKind>[
        OutboxKind.mannyLookSet,
      ]);
      expect(r.session.sender.outbox.isEmpty, isTrue);
      expect(r.controller.state.account?.patientId, 'patient-2');
    });

    test('ein laufender Drain wird vor dem Einlösen abgewartet; danach geht '
        'kein Eintrag des alten Kontos mehr hinaus', () async {
      await r.bind();
      r.backend.sent.clear();
      r.backend.calls.clear();
      final Completer<void> gate = Completer<void>();
      r.backend.onSend = (OutboxEntry e) async {
        if (e.id == 'old-a') await gate.future;
      };
      await r.session.sender.enqueue(oldQuestion('old-a'));
      await r.session.sender.enqueue(oldQuestion('old-b'));
      final Future<DrainReport> draining = r.session.sender.drain();
      await settle();

      r.backend.patientId = 'patient-2';
      final Future<BindOutcome> redeeming = r.session.redeem('ABCDE-FGHJK');
      await settle();
      expect(
        r.backend.calls,
        isNot(contains('redeem')),
        reason: 'Einlösen erst nach der laufenden Anfrage',
      );
      gate.complete();
      await draining;
      final BindOutcome out = await redeeming;
      expect(out.isBound, isTrue);
      await settle();
      await r.session.sender.drain();

      expect(sentIds().first, 'old-a');
      expect(sentIds(), isNot(contains('old-b')));
      expect(r.backend.calls.indexOf('send:question_submit'), 0);
      expect(
        r.backend.calls.lastIndexOf('send:question_submit'),
        lessThan(r.backend.calls.indexOf('redeem')),
        reason: 'nach dem Einlösen kein Eintrag des alten Kontos',
      );
      expect(r.session.sender.outbox.isEmpty, isTrue);
    });

    test(
      'ein Eintrag des alten Kontos kann die neue Bindung nicht lösen',
      () async {
        await r.bind();
        r.backend.scriptedFailures.add(netFail);
        await r.session.sender.enqueue(oldQuestion('old-q'));
        await r.session.drainNow();
        // Der Server würde den alten Eintrag unter der neuen Bindung mit
        // „Bindung gelöst“ beantworten.
        r.backend.onSend = (OutboxEntry e) async {
          if (e.id == 'old-q') throw const BindingLostException('fremd');
        };
        r.backend.patientId = 'patient-2';
        await r.session.redeem('ABCDE-FGHJK');
        await settle();
        await r.session.sender.drain();
        await settle();
        await r.controller.idle;
        expect(r.session.isBound, isTrue);
        expect(r.controller.state.account?.patientId, 'patient-2');
        expect(r.backend.calls, isNot(contains('signOut')));
      },
    );

    test('Schreibtor eines alten Repositorys: nach Neubindung an einen '
        'anderen Patienten zu, auch wenn die Sitzung wieder schreibbar ist '
        '(R-MINOR 2)', () async {
      await r.bind();
      final RecordRepository old = r.session.records!;
      expect(old.writable(), isTrue);
      r.backend.patientId = 'patient-2';
      await r.session.redeem('ABCDE-FGHJK');
      await settle();
      await r.controller.idle;
      // Die Sitzung ist wieder schreibbar, das neue Repository auch.
      expect(r.session.canWrite, isTrue);
      expect(r.session.records!.patientId, 'patient-2');
      expect(r.session.records!.writable(), isTrue);
      // Das alte gehört zum früheren Patienten: Tor zu, nichts wird
      // eingereiht (ein wartender Schritt desselben Repositorys stünde sonst
      // unter dem neuen Konto in der Warteschlange).
      expect(old.writable(), isFalse);
      final Framework f = sampleFramework();
      final int before = r.session.sender.outbox.length;
      final String? id = await old.markDone(
        plan: f.plan!,
        item: f.plan!.items.first,
        exercise: null,
        localDay: const LocalDay(2026, 10, 7),
        todayItems: <PlanItem>[f.plan!.items.first],
        framework: f,
      );
      expect(id, isNull);
      expect(r.session.sender.outbox.length, before);
    });

    test('derselbe Patient: die Warteschlange bleibt und wird danach '
        'gesendet', () async {
      await r.bind();
      r.backend.sent.clear();
      r.backend.scriptedFailures.add(netFail);
      await r.session.sender.enqueue(oldQuestion('same-q'));
      await r.session.drainNow();
      r.backend.redeemResult = RedeemResult.okRebound;
      await r.session.redeem('ABCDE-FGHJK');
      await settle();
      await r.session.sender.drain();
      expect(sentIds(), contains('same-q'));
      expect(r.session.sender.isPaused, isFalse);
      expect(r.session.sender.outbox.isEmpty, isTrue);
    });

    test(
      'Einlösen scheitert: Sender läuft für die alte Bindung weiter',
      () async {
        await r.bind();
        r.backend.redeemError = netFail;
        await expectLater(
          r.session.redeem('ABCDE-FGHJK'),
          throwsA(isA<BackendFailure>()),
        );
        expect(r.session.sender.isPaused, isFalse);
        expect(r.session.isBound, isTrue);
      },
    );
  });

  group('MAJOR-2: Framework-Laden gegen Löschen und Bindungsverlust', () {
    test('eine verspätete Antwort nach „Alles löschen“ schreibt den '
        'Zwischenspeicher nicht wieder', () async {
      expect(await r.session.start(), SessionStart.ready);
      final Completer<void> gate = Completer<void>();
      r.backend.beforeFrameworkReturn = () => gate.future;
      await r.session.redeem('ABCDE-FGHJK');
      await settle();
      expect(r.backend.calls, contains('fetchFramework'));
      await r.session.sender.drain();
      await r.controller.idle;

      await r.controller.deleteAll();
      r.controller.completeDeletion();
      expect(r.kv.values, isEmpty);

      gate.complete();
      await settle(10);
      await r.controller.idle;
      expect(r.kv.values, isEmpty);
      expect(r.session.framework, isNull);
      expect(r.session.frameworkStatus, FrameworkStatus.none);
    });

    test('eine verspätete Antwort nach gelöster Bindung schreibt den '
        'Zwischenspeicher nicht wieder', () async {
      await r.bind();
      final Completer<void> gate = Completer<void>();
      r.backend.beforeFrameworkReturn = () => gate.future;
      final Future<void> refreshing = r.session.refreshFramework();
      await settle();
      await r.session.handleBindingLost();
      await r.controller.idle;
      expect(r.kv.values.containsKey(kFrameworkStorageKey), isFalse);

      gate.complete();
      await refreshing;
      await settle(10);
      expect(r.kv.values.containsKey(kFrameworkStorageKey), isFalse);
      expect(r.session.framework, isNull);
      expect(r.session.isBound, isFalse);
    });
  });

  group('MAJOR-3: unvollständige Löschung über den Hook des Controllers', () {
    test('localFailure: kein Konto, kein Framework, nichts zurückgeschrieben, '
        'Schreiben bleibt gesperrt; „Nochmal versuchen“ schließt ab', () async {
      await r.bind();
      await r.controller.idle;
      expect(await storedState(), isNotNull);
      r.kv.failRemoveKey = kFrameworkStorageKey;

      await expectLater(
        r.controller.deleteAll(),
        incomplete(DeletionOutcome.localFailure),
      );
      await r.controller.idle;
      expect(r.backend.deleted, isTrue);
      expect(r.controller.state.account, isNull);
      expect(r.controller.isDeleting, isFalse);
      expect(r.session.framework, isNull);
      expect(r.session.isBound, isFalse);
      expect(await storedState(), isNull);

      // Eingaben schreiben nichts zurück.
      r.controller.setName('Neu');
      await r.controller.idle;
      expect(await storedState(), isNull);

      // „Nochmal versuchen“ setzt beim lokalen Aufräumen fort.
      r.kv.failRemoveKey = null;
      await r.controller.deleteAll();
      r.controller.completeDeletion();
      expect(r.kv.values, isEmpty);
      r.controller.setName('Danach');
      await r.controller.idle;
      expect(await storedState(), isNotNull);
    });

    test('unclear: Zustand und Plan bleiben, Merkzeichen bleibt, Fehler an '
        'die Oberfläche', () async {
      await r.bind();
      await r.controller.idle;
      r.backend.deleteError = const BackendFailure(FailureKind.timeout);
      await expectLater(
        r.controller.deleteAll(),
        incomplete(DeletionOutcome.unclear),
      );
      await r.controller.idle;
      expect(r.controller.isDeleting, isFalse);
      expect(r.controller.state.account, isNotNull);
      expect(r.session.framework, isNotNull);
      expect(r.session.sender.isPaused, isFalse);
      expect(r.kv.values.containsKey(kDeletionStorageKey), isTrue);
      expect(await storedState(), isNotNull);
    });
  });

  group('MINOR-1/MINOR-2', () {
    test('Bindungsverlust während einer gescheiterten Löschung: danach '
        'Ausgangszustand statt hängender Ladeanzeige', () async {
      await r.bind();
      final Completer<void> gate = Completer<void>();
      r.backend.onSend = (OutboxEntry e) async {
        if (e.id == 'x') {
          await gate.future;
          throw const BindingLostException('weg');
        }
      };
      await r.session.sender.enqueue(oldQuestion('x'));
      unawaited(r.session.sender.drain());
      await settle();
      r.backend.deleteError = netFail;
      final Future<void> deleting = r.controller.deleteAll();
      await settle();
      gate.complete();
      await expectLater(deleting, incomplete(DeletionOutcome.notDeleted));
      await settle(10);
      await r.controller.idle;
      expect(r.controller.state.account, isNull);
      expect(r.session.isBound, isFalse);
      expect(r.controller.isDeleting, isFalse);
    });

    test('stilles Neuladen beim Öffnen von „Heute“: eine gelöste Bindung '
        'landet nicht als unbehandelter Fehler', () async {
      await r.bind();
      r.backend.bound = false;
      expect(SessionTodaySource(r.session).prepare(), isNull);
      await settle(10);
      await r.controller.idle;
      expect(r.session.isBound, isFalse);
    });

    test('Fortsetzen: ein Speicherfehler der Warteschlange landet nicht als '
        'unbehandelter Fehler', () async {
      await r.bind();
      await r.session.sender.enqueue(oldQuestion('y'));
      r.kv
        ..failWriteKey = kOutboxStorageKey
        ..failRemoveKey = kOutboxStorageKey;
      await r.session.onResume();
      await settle(10);
      expect(r.session.isBound, isTrue);
    });
  });
}
