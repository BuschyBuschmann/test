// Sitzungsschicht des Backend-Modus (F2-4a1): Start, Framework laden,
// Konto binden, Warteschlange, Löschen, gelöste Bindung. Läuft über die echte
// Verdrahtung (`buildProductionBackend`) mit `FakePatientBackend`, einem
// Schlüssel-Wert-Speicher im Arbeitsspeicher und einer In-Memory-Plattform für
// `shared_preferences`.
import 'dart:async';

import 'package:curaone/backend/outbox_sender.dart';
import 'package:curaone/data/account_deleter.dart';
import 'package:curaone/data/account_repository.dart';
import 'package:curaone/data/framework_repository.dart';
import 'package:curaone/data/state_store.dart';
import 'package:curaone/logic/account.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/manny_look.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/path_derivation.dart';
import 'package:curaone/state/app_controller.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/backend_rig.dart';
import '../support/framework_builders.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

BackendFailure get _foreignPlan => const BackendFailure(
  FailureKind.rejected,
  sqlState: '42501',
  message: 'foreign_plan',
);

void main() {
  late InMemorySharedPreferencesAsync platform;
  late Rig r;

  setUp(() {
    platform = InMemorySharedPreferencesAsync.empty();
    SharedPreferencesAsyncPlatform.instance = platform;
    r = Rig();
    addTearDown(() => r.dispose());
  });

  Future<String?> storedState() =>
      SharedPreferencesAsync().getString(kStateStorageKey);

  group('Start', () {
    test('nicht gebunden: Zustand geladen, kein Backend-Aufruf', () async {
      expect(await r.session.start(), SessionStart.ready);
      expect(r.controller.loadStatus, LoadStatus.ready);
      expect(r.session.isBound, isFalse);
      expect(r.session.frameworkStatus, FrameworkStatus.none);
      expect(r.session.records, isNull);
      expect(r.backend.calls, <String>['fetchAccount'].take(0));
    });

    test('gebunden nach Neustart: Warteschlange anstoßen und Framework '
        'laden', () async {
      await r.bind();
      await r.restart();
      r.backend.calls.clear();
      expect(await r.session.start(), SessionStart.ready);
      expect(r.session.isBound, isTrue);
      await r.session.ensureFramework();
      expect(r.session.frameworkStatus, FrameworkStatus.ready);
      expect(r.backend.calls, contains('fetchFramework'));
      expect(r.session.records, isNotNull);
      expect(r.session.records!.patientId, kPatientId);
    });

    test('unlesbarer Zustand: Hinweis, und Plan-Zwischenspeicher und '
        'Warteschlange werden mit aufgeräumt', () async {
      await r.bind();
      await r.session.sender.enqueue(
        mannyLookSetEntry(
          entryId: 'x',
          now: DateTime.utc(2026, 10, 7),
          look: 'ohne',
        ),
      );
      await r.controller.idle;
      await SharedPreferencesAsync().setString(
        kStateStorageKey,
        '{das ist kein Dokument',
      );
      await r.restart();
      expect(await r.session.start(), SessionStart.ready);
      expect(r.controller.startNotice, StartNotice.unreadable);
      expect(r.session.isBound, isFalse);
      expect(r.kv.values.containsKey(kFrameworkStorageKey), isFalse);
      expect(r.kv.values.containsKey(kOutboxStorageKey), isFalse);
    });

    test('Einträge ohne Bindung werden verworfen', () async {
      await r.session.sender.load();
      await r.session.sender.enqueue(
        mannyLookSetEntry(
          entryId: 'x',
          now: DateTime.utc(2026, 10, 7),
          look: 'brille',
        ),
      );
      await r.restart();
      await r.session.start();
      expect(r.session.sender.outbox.isEmpty, isTrue);
      expect(r.kv.values.containsKey(kOutboxStorageKey), isFalse);
    });
  });

  group('Binden (Plan 8.1)', () {
    test('ok: Zustand neu, lokaler Look bleibt und geht in die '
        'Warteschlange, Framework wird geladen', () async {
      await r.session.start();
      r.controller.setMannyLook(MannyLook.ohne);
      await r.bind();
      expect(r.controller.state.account!.patientId, kPatientId);
      expect(r.controller.state.mannyLook, MannyLook.ohne);
      expect(r.backend.accountLook, MannyLook.ohne);
      expect(r.session.framework, isNotNull);
      expect(r.session.frameworkStale, isFalse);
      await r.controller.idle;
      expect(await storedState(), contains(kPatientId));
    });

    test('ok_rebound mit Wert im Konto: das Gerät übernimmt ihn', () async {
      r.backend
        ..redeemResult = RedeemResult.okRebound
        ..accountLook = MannyLook.ohne;
      await r.session.start();
      r.controller.setMannyLook(MannyLook.brille);
      await r.bind();
      expect(r.controller.state.mannyLook, MannyLook.ohne);
      expect(r.backend.accountLook, MannyLook.ohne);
    });

    test('ungültiger Code: nichts gebunden, kein Zugriff', () async {
      await r.session.start();
      final BindOutcome out = await r.session.redeem('?');
      expect(out.result, RedeemResult.invalid);
      expect(r.session.isBound, isFalse);
      expect(r.backend.calls, isNot(contains('redeem')));
    });

    test('Netzfehler: Fehler weitergereicht, Zustand unverändert', () async {
      await r.session.start();
      r.backend.redeemError = netFail;
      await expectLater(
        r.session.redeem('ABCDE-FGHJK'),
        throwsA(isA<BackendFailure>()),
      );
      expect(r.session.isBound, isFalse);
    });

    test('abgelehnt (already_used): nichts gebunden', () async {
      await r.session.start();
      r.backend.redeemResult = RedeemResult.alreadyUsed;
      final BindOutcome out = await r.session.redeem('ABCDE-FGHJK');
      expect(out.isBound, isFalse);
      expect(r.session.isBound, isFalse);
    });
  });

  group('Framework laden (Plan 8.2)', () {
    test('ohne Zwischenspeicher und ohne Netz: Fehlerzustand, KEIN '
        'Beispielpfad; „Nochmal versuchen“ lädt neu', () async {
      r.backend.fetchFrameworkError = netFail;
      await r.session.start();
      await r.session.redeem('ABCDE-FGHJK');
      await settle();
      expect(r.session.frameworkStatus, FrameworkStatus.error);
      await expectLater(
        r.session.retryFramework(),
        throwsA(isA<FrameworkLoadException>()),
      );
      expect(r.session.frameworkStatus, FrameworkStatus.error);
      expect(r.session.framework, isNull);
      // Bindung besteht, Framework fehlt: nie der Beispielpfad (MINOR-2).
      expect(r.session.isBound, isTrue);
      final DerivedPath d = r.session.derivedPath();
      expect(d.available, isFalse);
      expect(d.model.units, isEmpty);

      r.backend.fetchFrameworkError = null;
      await r.session.retryFramework();
      expect(r.session.frameworkStatus, FrameworkStatus.ready);
      expect(r.session.derivedPath().available, isTrue);
      expect(r.session.derivedPath().fromPlan, isTrue);
    });

    test('Fehler mit Zwischenspeicher: Plan „nicht aktuell“', () async {
      await r.bind();
      await r.restart();
      r.backend.fetchFrameworkError = netFail;
      await r.session.start();
      await r.session.ensureFramework();
      expect(r.session.frameworkStatus, FrameworkStatus.ready);
      expect(r.session.frameworkStale, isTrue);
      expect(r.session.framework, isNotNull);
    });

    test('lädt noch: Ladezustand, danach bereit', () async {
      r.backend.fetchFrameworkError = netFail;
      await r.session.start();
      await r.session.redeem('ABCDE-FGHJK');
      await settle();
      r.backend.fetchFrameworkError = null;
      final Future<void> pending = r.session.retryFramework();
      expect(r.session.frameworkStatus, FrameworkStatus.loading);
      expect(r.session.derivedPath().available, isFalse);
      await pending;
      expect(r.session.frameworkStatus, FrameworkStatus.ready);
    });

    test('stilles Neuladen: ein Fehler zeigt keinen Fehlerzustand, der Plan bleibt '
        '(jetzt „nicht aktuell“)', () async {
      await r.bind();
      expect(r.session.frameworkStale, isFalse);
      r.backend.fetchFrameworkError = netFail;
      await r.session.refreshFramework();
      expect(r.session.frameworkStatus, FrameworkStatus.ready);
      expect(r.session.frameworkStale, isTrue);
      expect(r.session.framework, isNotNull);
    });

    test(
      'Konto weg beim Laden: lokale Daten gelöscht, Ausgangszustand',
      () async {
        await r.bind();
        await r.restart();
        await r.session.start();
        await r.session.ensureFramework();
        r.backend.bound = false;
        await expectLater(
          r.session.refreshFramework(),
          throwsA(isA<BindingLostException>()),
        );
        await r.controller.idle;
        expect(r.session.isBound, isFalse);
        expect(r.controller.state.account, isNull);
        expect(r.session.framework, isNull);
        expect(r.session.frameworkStatus, FrameworkStatus.none);
        expect(await storedState(), isNull);
        expect(r.kv.values.containsKey(kFrameworkStorageKey), isFalse);
        expect(r.backend.calls, contains('signOut'));
      },
    );

    test('derivedPath im Demo-Sinn gibt es hier nicht: ohne Bindung ist der '
        'Pfad nicht verfügbar', () async {
      await r.session.start();
      expect(r.session.derivedPath().available, isFalse);
    });
  });

  group('Warteschlange (Plan 8.11)', () {
    test('Wartezeit: nach einem vorübergehenden Fehler startet die Sitzung '
        'selbst eine neue Runde (erste Wartezeit des Senders: 2 s)', () async {
      await r.bind();
      r.backend.sent.clear();
      r.backend.scriptedFailures.add(netFail);
      await r.session.sender.enqueue(
        mannyLookSetEntry(
          entryId: 'retry-me',
          now: DateTime.utc(2026, 10, 7),
          look: 'ohne',
        ),
      );
      final DrainReport report = await r.session.drainNow();
      expect(report.stop, DrainStop.retryLater);
      expect(r.backend.sent, isEmpty);
      expect(r.session.sender.outbox.isEmpty, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 2400));
      expect(r.backend.sent.map((OutboxEntry e) => e.id), <String>['retry-me']);
      expect(r.session.sender.outbox.isEmpty, isTrue);
    });

    test(
      'armRetry: eine geplante Runde sendet, dispose bricht sie ab',
      () async {
        await r.bind();
        r.backend.sent.clear();
        await r.session.sender.enqueue(
          mannyLookSetEntry(
            entryId: 'planned',
            now: DateTime.utc(2026, 10, 7),
            look: 'ohne',
          ),
        );
        r.session.armRetry(const Duration(milliseconds: 20));
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(r.backend.sent.map((OutboxEntry e) => e.id), <String>[
          'planned',
        ]);

        await r.session.sender.enqueue(
          mannyLookSetEntry(
            entryId: 'cancelled',
            now: DateTime.utc(2026, 10, 7),
            look: 'brille',
          ),
        );
        r.session.armRetry(const Duration(milliseconds: 20));
        r.session.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(r.backend.sent.map((OutboxEntry e) => e.id), <String>[
          'planned',
        ]);
      },
    );

    test(
      'Fortsetzen: Warteschlange und Plan werden erneut angestoßen',
      () async {
        await r.bind();
        await r.session.sender.enqueue(
          mannyLookSetEntry(
            entryId: 'later',
            now: DateTime.utc(2026, 10, 7),
            look: 'ohne',
          ),
        );
        r.backend.calls.clear();
        await r.session.onResume();
        await settle();
        expect(r.backend.calls, contains('fetchFramework'));
        expect(r.backend.sent.map((OutboxEntry e) => e.id), contains('later'));
      },
    );

    test('Fortsetzen ohne Bindung tut nichts', () async {
      await r.session.start();
      await r.session.onResume();
      expect(r.backend.calls, isEmpty);
    });

    test('gehaltene Einträge sind sichtbar (Hook für die Anzeige)', () async {
      await r.bind();
      final Framework fw = r.session.framework!;
      r.backend.scriptedFailures.add(_foreignPlan);
      await r.session.records!.markDone(
        plan: fw.plan!,
        item: fw.plan!.itemById('a')!,
        exercise: fw.exerciseById('ex-a'),
        localDay: const LocalDay(2026, 10, 7),
        todayItems: <PlanItem>[fw.plan!.itemById('a')!],
        framework: fw,
      );
      await r.session.sender.drain();
      expect(r.session.blockedCount, 2);
    });

    test('Sender meldet gelöste Bindung: lokale Daten gelöscht, Ausgangs'
        'zustand', () async {
      await r.bind();
      await r.session.sender.enqueue(
        mannyLookSetEntry(
          entryId: 'x',
          now: DateTime.utc(2026, 10, 7),
          look: 'ohne',
        ),
      );
      r.backend.scriptedFailures.add(const BindingLostException('weg'));
      await r.session.sender.drain();
      await settle();
      await r.controller.idle;
      expect(r.session.isBound, isFalse);
      expect(r.session.sender.outbox.isEmpty, isTrue);
      expect(r.session.frameworkStatus, FrameworkStatus.none);
      expect(r.controller.isDeleting, isFalse);
    });
  });

  group('Alles löschen mit Backend (Plan 8.10)', () {
    test('löscht Backend und alle lokalen Speicher, Controller im '
        'Ausgangszustand, Plan aus dem Speicher', () async {
      await r.bind();
      await r.controller.idle;
      await r.controller.deleteAll();
      r.controller.completeDeletion();
      expect(r.backend.deleted, isTrue);
      expect(r.controller.state.account, isNull);
      expect(r.session.framework, isNull);
      expect(await storedState(), isNull);
      expect(r.kv.values, isEmpty);
      expect(r.controller.startNotice, StartNotice.deleted);
    });

    test('der Sender läuft nach „Alles löschen“ und Neubindung im selben '
        'Prozess weiter (Review F2-3R MINOR)', () async {
      await r.bind();
      await r.controller.deleteAll();
      r.controller.completeDeletion();
      expect(r.session.sender.isPaused, isFalse);
      // Neubindung im selben Prozess.
      r.backend
        ..deleted = false
        ..bound = true;
      r.backend.sent.clear();
      expect(await r.session.start(), SessionStart.ready);
      final BindOutcome out = await r.session.redeem('ABCDE-FGHJK');
      expect(out.isBound, isTrue);
      await r.session.sender.drain();
      expect(
        r.backend.sent.map((OutboxEntry e) => e.kind),
        contains(OutboxKind.mannyLookSet),
        reason: 'ein pausierter Sender hätte nichts gesendet',
      );
      expect(r.session.sender.outbox.pendingCount, 0);
    });

    test('Sitzung schon verloren: Gerät leer, neutraler Hinweis statt '
        '„gelöscht“ (F2-10g)', () async {
      await r.bind();
      await r.controller.idle;
      r.backend.sessionGone = true;
      await r.controller.deleteAll();
      expect(r.controller.startNotice, StartNotice.deviceDetached);
      expect(r.session.lostNotice, BindingLostNotice.deletionUnconfirmed);
      r.controller.completeDeletion();
      expect(r.backend.deleted, isFalse);
      expect(r.controller.state.account, isNull);
      expect(r.session.framework, isNull);
      expect(await storedState(), isNull);
      expect(r.kv.values, isEmpty);
    });

    test('verspätete Meldung des Senders nach erfolgreicher Löschung: kein '
        'Hinweis „anderes Gerät“ (F2-10g)', () async {
      await r.bind();
      await r.controller.deleteAll();
      for (int i = 0; i < 2; i++) {
        r.session.onSenderBindingLost();
        await settle();
        expect(r.session.lostNotice, BindingLostNotice.none);
        expect(r.controller.startNotice, StartNotice.deleted);
        r.controller.completeDeletion();
      }
    });

    test('Bindungsverlust während einer dann bestätigten Löschung: nur '
        '„gelöscht“, kein Hinweis „anderes Gerät“ (F2-10g)', () async {
      await r.bind();
      final Completer<void> gate = Completer<void>();
      r.backend.deleteGate = gate;
      final Future<void> deleting = r.controller.deleteAll();
      await settle();
      r.session.onSenderBindingLost();
      expect(r.session.lostNotice, BindingLostNotice.otherDevice);
      gate.complete();
      await deleting;
      await settle();
      expect(r.session.lostNotice, BindingLostNotice.none);
      expect(r.controller.startNotice, StartNotice.deleted);
    });

    test('Backend nicht erreichbar: nicht gelöscht, Fehler an die '
        'Oberfläche, Zustand und Sender unverändert', () async {
      await r.bind();
      r.backend.deleteError = netFail;
      await expectLater(
        r.controller.deleteAll(),
        throwsA(
          isA<DeletionIncompleteException>().having(
            (DeletionIncompleteException e) => e.outcome,
            'outcome',
            DeletionOutcome.notDeleted,
          ),
        ),
      );
      expect(r.controller.isDeleting, isFalse);
      expect(r.controller.state.account, isNotNull);
      expect(r.session.framework, isNotNull);
      expect(r.session.sender.isPaused, isFalse);
      expect(r.backend.deleted, isFalse);
    });
  });

  group('Löschen beim Start fortsetzen', () {
    Future<void> seedMarker(DeletionPhase phase) =>
        StoreDeletionMarkerStore(r.kv).write(phase);

    test(
      'Merkzeichen backendDeleted: lokal aufräumen, normal starten',
      () async {
        await r.bind();
        await r.controller.idle;
        await seedMarker(DeletionPhase.backendDeleted);
        await r.restart();
        expect(await r.session.start(), SessionStart.ready);
        expect(r.session.isBound, isFalse);
        expect(r.kv.values.containsKey(kDeletionStorageKey), isFalse);
        expect(await storedState(), isNull);
        expect(r.backend.calls, contains('signOut'));
      },
    );

    test('Merkzeichen requested, Bindung weg: aufgeräumt, neutraler Hinweis '
        'statt „gelöscht“ (F2-10g)', () async {
      await r.bind();
      await r.controller.idle;
      await seedMarker(DeletionPhase.requested);
      r.backend.bound = false;
      await r.restart();
      expect(await r.session.start(), SessionStart.ready);
      expect(r.session.lostNotice, BindingLostNotice.deletionUnconfirmed);
      expect(r.controller.startNotice, StartNotice.none);
      expect(r.session.isBound, isFalse);
      expect(r.kv.values.containsKey(kDeletionStorageKey), isFalse);
      expect(await storedState(), isNull);
    });

    test('Merkzeichen requested, Konto besteht: nichts gelöscht, Merkzeichen '
        'entfernt, App startet gebunden', () async {
      await r.bind();
      await r.controller.idle;
      await seedMarker(DeletionPhase.requested);
      await r.restart();
      expect(await r.session.start(), SessionStart.ready);
      expect(r.session.isBound, isTrue);
      expect(r.kv.values.containsKey(kDeletionStorageKey), isFalse);
    });

    test('Merkzeichen requested, keine Verbindung: Löschung steht aus, die '
        'Daten werden nicht angezeigt, danach Wiederholung', () async {
      await r.bind();
      await r.controller.idle;
      await seedMarker(DeletionPhase.requested);
      await r.restart();
      r.backend.bound = false;
      r.backend.fetchAccountError = netFail;
      expect(await r.session.start(), SessionStart.deletionPending);
      expect(r.session.framework, isNull);
      expect(r.kv.values.containsKey(kDeletionStorageKey), isTrue);
      r.backend.fetchAccountError = null;
      expect(await r.session.start(), SessionStart.ready);
      expect(r.session.isBound, isFalse);
      expect(r.kv.values.containsKey(kDeletionStorageKey), isFalse);
    });
  });
}
