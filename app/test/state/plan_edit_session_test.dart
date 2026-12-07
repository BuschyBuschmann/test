// Tauschen und Entfernen im Backend-Modus über die Sitzung (F2-4b2 Paket
// B2-6; B2-A17, B2-A12, B2-A15): Schreibtor, Tageswechsel, Neustart,
// Doppeltipp. Läuft über die echte Verdrahtung (`buildProductionBackend`) mit
// `FakePatientBackend`.
import 'dart:async';

import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/plan_training.dart';
import 'package:curaone/state/app_controller.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:curaone/state/transient_ui.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/backend_rig.dart';
import '../support/framework_builders.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

Future<void> settle([int rounds = 5]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Plan mit zwei Kandidaten (e, f) hinter der Füllregel (20 Minuten).
Framework swapFramework() => sampleFramework(
  plan0: plan(
    items: <PlanItem>[
      item('a', position: 0, sets: 3, reps: 10),
      item('b', position: 1, durationSec: 30, sets: 2, pauseSec: 30),
      item('e', position: 2, sets: 30),
      item('f', position: 3, sets: 30),
      item('d', phaseId: 'ph2', position: 4),
    ],
  ),
);

void main() {
  late Rig r;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    r = Rig(fw: swapFramework());
    addTearDown(() => r.dispose());
  });

  AppState state() => r.controller.state;

  List<String> listed() => <String>[
    for (final PlanItem i in planItemsForDayOf(state(), r)) i.id,
  ];

  Future<void> flush() async {
    await settle();
    await r.session.drainNow();
    await settle();
  }

  List<OutboxEntry> written() => <OutboxEntry>[
    ...r.backend.sent,
    ...r.session.sender.outbox.entries,
  ];

  Future<void> ready() async {
    await r.bind();
    await r.controller.idle;
    r.backend.sent.clear();
  }

  group('Tauschen (B2-A17)', () {
    test('nur gegen Kandidaten, an gleicher Stelle; nichts zum Server; Haken '
        'und Streak bleiben', () async {
      await ready();
      expect(listed(), <String>['a', 'b']);
      expect(r.session.swapTargetFor('a')?.id, 'e');

      final PlanEdit e1 = r.session.swapItem('a');
      expect(e1.write, PlanWrite.applied);
      expect(e1.itemId, 'e');
      expect(e1.dayChanged, isFalse);
      expect(listed(), <String>['e', 'b']);
      expect(state().day.swapped, <String, String>{'a': 'e'});

      expect(r.session.swapItem('e').itemId, 'f');
      expect(r.session.swapItem('f').itemId, 'a');
      expect(state().day.swapped, isEmpty);

      // Mit Haken auf b: Tausch von a lässt Haken, Streak und Einheit stehen.
      expect(await r.session.checkItem('b'), PlanWrite.applied);
      final AppState checked = state();
      expect(r.session.swapItem('a').write, PlanWrite.applied);
      expect(state().day.checked, checked.day.checked);
      expect(state().day.undoBase, checked.day.undoBase);
      expect(state().streak, checked.streak);
      expect(state().path, checked.path);

      // Abgehakt: kein Tausch, kein Entfernen.
      expect(r.session.swapTargetFor('b'), isNull);
      expect(r.session.swapItem('b').write, PlanWrite.unchanged);
      expect(r.session.removeItem('b').write, PlanWrite.unchanged);
      expect(state().day.checked, <String>['b']);

      await flush();
      // Nur die Einträge des Hakens (Session, Ergebnis), keine für Tausch
      // oder Entfernen.
      expect(
        <OutboxKind>{for (final OutboxEntry e in written()) e.kind},
        <OutboxKind>{
          OutboxKind.trainingSessionUpsert,
          OutboxKind.exerciseResultInsert,
        },
      );
      expect(written().length, 2);
    });

    test('Haken auf eine eingetauschte Übung schreibt deren Ergebnis; die '
        'Session nennt die getauschte Liste', () async {
      await ready();
      r.session.swapItem('a');
      expect(await r.session.checkItem('e'), PlanWrite.applied);
      await flush();
      final OutboxEntry session = r.backend.sent.firstWhere(
        (OutboxEntry e) => e.kind == OutboxKind.trainingSessionUpsert,
      );
      final List<Object?> items = session.payload['items']! as List<Object?>;
      expect(
        <Object?>[
          for (final Object? i in items)
            (i! as Map<String, Object?>)['plan_item_id'],
        ],
        <String>['e', 'b'],
      );
      expect(
        r.backend.sent.any(
          (OutboxEntry e) =>
              e.kind == OutboxKind.exerciseResultInsert &&
              e.payload['id'] == r.session.records!.resultId(d0, 'e'),
        ),
        isTrue,
      );
      expect(await r.session.uncheckItem('e'), PlanWrite.applied);
      expect(state().day.checked, isEmpty);
    });
  });

  group('Entfernen mit Rückgängig (B2-A17)', () {
    test('Token, Fenster offen, Rückgängig stellt den Platz wieder her; '
        'Doppeltipp wirkungslos', () async {
      await ready();
      final PlanEdit rm = r.session.removeItem('b');
      expect(rm.write, PlanWrite.applied);
      final RemovalToken token = rm.token!;
      expect(token.exerciseId, 'b');
      expect(token.day, d0);
      expect(listed(), <String>['a']);
      expect(r.controller.transient.undo, isA<RemovalUndo>());
      // Doppeltipp.
      final AppState once = state();
      final PlanEdit again = r.session.removeItem('b');
      expect(again.write, PlanWrite.unchanged);
      expect(again.token, isNull);
      expect(identical(state(), once), isTrue);

      final PlanEdit undo = r.session.undoRemoveItem(token);
      expect(undo.write, PlanWrite.applied);
      expect(listed(), <String>['a', 'b']);
      expect(r.controller.transient.undoWindowOpen, isFalse);
      expect(r.session.undoRemoveItem(token).write, PlanWrite.unchanged);
      await flush();
      expect(written(), isEmpty);
    });

    test('Streak und Einheit bleiben beim Entfernen und Rückgängig', () async {
      await ready();
      await r.session.checkItem('a');
      final AppState s1 = state();
      final RemovalToken token = r.session.removeItem('b').token!;
      r.session.undoRemoveItem(token);
      expect(state().streak, s1.streak);
      expect(state().path, s1.path);
      expect(state().day.checked, s1.day.checked);
      expect(state().day.undoBase, s1.day.undoBase);
    });
  });

  group('Schreibtor (B2-A12): keine Zustandsänderung', () {
    void expectBlocked(RemovalToken token) {
      final AppState before = state();
      expect(r.session.swapItem('a').write, PlanWrite.blocked);
      expect(r.session.removeItem('a').write, PlanWrite.blocked);
      expect(r.session.undoRemoveItem(token).write, PlanWrite.blocked);
      expect(identical(state(), before), isTrue);
      expect(r.session.canWrite, isFalse);
    }

    test('„Alles löschen“ läuft', () async {
      await ready();
      final RemovalToken token = r.session.removeItem('b').token!;
      r.backend.deleteGate = Completer<void>();
      final Future<void> deleting = r.controller.deleteAll();
      await settle();
      expect(r.controller.isDeleting, isTrue);
      expectBlocked(token);
      r.backend.deleteGate!.complete();
      await deleting;
    });

    test('Bindung gelöst: während des Aufräumens', () async {
      await ready();
      final RemovalToken token = r.session.removeItem('b').token!;
      final Future<void> lost = r.session.handleBindingLost();
      expect(r.session.isBound, isTrue);
      expectBlocked(token);
      await lost;
    });

    test('Neubindung läuft', () async {
      await ready();
      final RemovalToken token = r.session.removeItem('b').token!;
      r.backend.redeemGate = Completer<void>();
      final Future<Object?> redeeming = r.session.redeem('ABCDE-FGHJK');
      await settle();
      expectBlocked(token);
      r.backend.redeemGate!.complete();
      await redeeming;
    });

    test('ohne Plan: nicht verfügbar, nichts geändert', () async {
      // Nicht gebunden: Tor zu.
      expect(r.session.swapItem('a').write, PlanWrite.blocked);
      expect(r.session.swapTargetFor('a'), isNull);
    });
  });

  group('Tag, Neustart (B2-A15)', () {
    test('`forDay` einer anderen Sicht: wirkungslos', () async {
      await ready();
      final AppState before = state();
      expect(
        r.session.swapItem('a', forDay: d0.addDays(-1)).write,
        PlanWrite.unchanged,
      );
      expect(
        r.session.removeItem('a', forDay: d0.addDays(1)).write,
        PlanWrite.unchanged,
      );
      expect(identical(state(), before), isTrue);
    });

    test('über Mitternacht: Tausch und Entfernen verfallen mit dem Tag, kein '
        'Rückgängig auf den neuen Tag', () async {
      await ready();
      final RemovalToken token = r.session.removeItem('b').token!;
      r.session.swapItem('a');
      expect(state().day.swapped, isNotEmpty);

      r.clock.set(DateTime(2026, 10, 8, 0, 5));
      final PlanEdit late = r.session.swapItem('e');
      expect(late.dayChanged, isTrue);
      expect(state().day.dayKey, d0.addDays(1));
      expect(state().day.swapped, isEmpty);
      expect(state().day.removed, isEmpty);
      expect(listed(), <String>['a', 'b']);

      final PlanEdit undo = r.session.undoRemoveItem(token);
      expect(undo.write, PlanWrite.unchanged);
      expect(listed(), <String>['a', 'b']);

      final PlanEdit rm = r.session.removeItem('a', forDay: d0.addDays(1));
      expect(rm.write, PlanWrite.applied);
      r.clock.set(DateTime(2026, 10, 9, 0, 5));
      final PlanEdit rm2 = r.session.removeItem('b');
      expect(rm2.dayChanged, isTrue);
      expect(rm2.token, isNull);
      expect(rm2.write, PlanWrite.unchanged);
      expect(state().day.removed, isEmpty);
    });

    test('Rückgängig nach Mitternacht (ohne vorherigen Wechsel): erst '
        'Tageswechsel, dann abgelehnt', () async {
      await ready();
      final RemovalToken token = r.session.removeItem('b').token!;
      r.clock.set(DateTime(2026, 10, 8, 0, 5));
      expect(state().day.dayKey, d0);
      final PlanEdit undo = r.session.undoRemoveItem(token);
      expect(undo.write, PlanWrite.unchanged);
      expect(undo.dayChanged, isTrue);
      expect(state().day.dayKey, d0.addDays(1));
      expect(state().day.removed, isEmpty);
      expect(r.controller.transient.undoWindowOpen, isFalse);
    });

    test('Neustart: Tausch und Entfernen bleiben am selben Tag gespeichert, '
        'am nächsten Tag nicht', () async {
      await ready();
      r.session.swapItem('a');
      r.session.removeItem('b');
      await r.controller.idle;

      await r.restart();
      expect(await r.session.start(), SessionStart.ready);
      await r.session.ensureFramework();
      expect(state().day.swapped, <String, String>{'a': 'e'});
      expect(state().day.removed, <String>['b']);
      expect(listed(), <String>['e']);

      await r.restart();
      r.clock.set(DateTime(2026, 10, 8, 9));
      await r.session.start();
      await r.session.ensureFramework();
      expect(state().day.swapped, isEmpty);
      expect(state().day.removed, isEmpty);
    });
  });
}

List<PlanItem> planItemsForDayOf(AppState s, Rig r) {
  final Plan? p = r.session.framework?.plan;
  if (p == null) return const <PlanItem>[];
  return planItemsForDayFromState(p, s);
}

List<PlanItem> planItemsForDayFromState(Plan p, AppState s) =>
    planItemsForDay(plan: p, day: s.day, timeChoice: s.prefs.timeChoice);
