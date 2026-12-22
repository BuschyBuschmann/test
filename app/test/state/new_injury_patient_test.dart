// Patienten-App nach „Neue Verletzung“ des Physios (Plan F2-8, L7-A14, nur die
// App-Seite; die Datenbankseite prüft T87). Der Server (`FakePatientBackend`)
// liefert nach dem Wechsel die neue Verletzung mit ihrem Plan; die App zeigt ihn
// beim nächsten Laden in Heute und Pfad, der Streak bleibt (B-26), und offline
// erfasste Einträge gehen unverändert hinaus: Die App schreibt nie eine
// Verletzung in ihre Einträge, der Server ordnet sie zu (Trigger `set_injury_id`).
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/path_derivation.dart';
import 'package:curaone/ui/today/today_screen.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_rig.dart';
import '../support/framework_builders.dart';
import '../support/pump_app.dart';

Future<void> _settle([int rounds = 5]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Der Stand des Servers nach `start_new_injury`: die alte Verletzung ist
/// abgeschlossen (die Patienten-App sieht nur noch offene), die neue hat einen
/// eigenen Plan mit eigenen Phasen und Übungen.
Framework _afterSwitch(Framework f) {
  final Plan fresh = Plan(
    id: 'plan-2',
    injuryId: 'inj-2',
    version: 1,
    currentPhaseId: 'np1',
    closed: false,
    phases: <Phase>[
      phase('np1', 0, title: 'Neustart'),
      phase('np2', 1),
    ],
    items: <PlanItem>[
      item('n1', phaseId: 'np1', sets: 2, reps: 8),
      item('n2', phaseId: 'np1', position: 1, sets: 3, reps: 10),
    ],
  );
  return Framework(
    patient: f.patient,
    injury: const Injury(
      id: 'inj-2',
      label: 'Meniskus',
      referenceDate: LocalDay(2026, 10, 7),
      startedOn: LocalDay(2026, 10, 7),
    ),
    plan: fresh,
    exercises: <Exercise>[
      for (final PlanItem i in fresh.items)
        Exercise(
          id: i.exerciseId,
          name: 'Neue Übung ${i.id}',
          description: 'Beschreibung ${i.id}',
        ),
    ],
    treaters: f.treaters,
    appointments: f.appointments,
    history: f.history,
    questions: f.questions,
  );
}

void main() {
  late Rig r;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  AppState state() => r.controller.state;

  group('Session', () {
    setUp(() {
      r = Rig();
      addTearDown(() => r.dispose());
    });

    test(
      'nächstes Laden: neue Verletzung, neuer Plan, Pfad aus dem neuen Plan, '
      'Streak bleibt',
      () async {
        await r.bind();
        await r.controller.idle;
        await r.session.checkItem('a');
        await _settle();
        await r.session.drainNow();
        final AppState before = state();
        expect(before.streak.count, greaterThan(0));
        expect(r.session.framework!.injury!.id, 'inj-1');
        expect(r.session.framework!.plan!.id, 'plan-1');

        r.backend.framework = _afterSwitch(r.backend.framework!);
        // Bis zum nächsten Laden bleibt der alte Stand (kein Hinweis der App).
        expect(r.session.framework!.plan!.id, 'plan-1');
        await r.session.refreshFramework();

        expect(r.session.framework!.injury!.label, 'Meniskus');
        expect(r.session.framework!.plan!.id, 'plan-2');
        final DerivedPath path = r.session.derivedPath();
        expect(path.available, isTrue);
        expect(path.fromPlan, isTrue);
        expect(path.phaseTitle, 'Neustart');
        expect(state().streak, before.streak, reason: 'B-26: Streak bleibt');
      },
    );

    test('offline erfasste Einträge gehen nach dem Wechsel unverändert hinaus, '
        'ohne Verletzung im Eintrag', () async {
      await r.bind();
      await r.controller.idle;
      r.backend.sent.clear();
      r.backend.scriptedFailures.addAll(List<Object?>.filled(50, netFail));
      await r.session.checkItem('a');
      await _settle();
      final List<OutboxEntry> waiting = List<OutboxEntry>.of(
        r.session.sender.outbox.entries,
      );
      expect(waiting, isNotEmpty, reason: 'offline: Einträge warten');
      expect(r.backend.sent, isEmpty);

      // Währenddessen wechselt der Physio die Verletzung; später ist das Netz
      // wieder da.
      r.backend.framework = _afterSwitch(r.backend.framework!);
      r.backend.scriptedFailures.clear();
      await r.session.refreshFramework();
      await _settle();
      await r.session.drainNow();
      await _settle();

      expect(r.session.sender.outbox.isEmpty, isTrue);
      expect(r.backend.sent.map((OutboxEntry e) => e.id), <String>[
        for (final OutboxEntry e in waiting) e.id,
      ]);
      for (final OutboxEntry e in r.backend.sent) {
        expect(e.payload.containsKey('injury_id'), isFalse);
      }
    });
  });

  group('Oberfläche', () {
    testWidgets('Heute zeigt nach dem Laden die Übungen des neuen Plans', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() async {
        r = Rig();
        await r.bind();
        await r.controller.idle;
        await r.restart();
      });
      addTearDown(() => r.dispose());
      await pumpCura(
        tester,
        r.controller,
        session: r.session,
        size: Viewports.phone,
      );
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(find.text('Übung a'), findsOneWidget);
      expect(find.text('Neue Übung n1'), findsNothing);

      await tester.runAsync(() async {
        r.backend.framework = _afterSwitch(r.backend.framework!);
        await r.session.refreshFramework();
      });
      await tester.pumpAndSettle();

      expect(find.text('Neue Übung n1'), findsOneWidget);
      expect(find.text('Neue Übung n2'), findsOneWidget);
      expect(find.text('Übung a'), findsNothing);
    });
  });
}
