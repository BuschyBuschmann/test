// Plan-Editor (Plan F2-7, P-3; L6-A10 bis A12, A14): Speichern mit Version,
// Tor, Konflikt mit „Neu laden“, verlorene Antwort, abgeschlossener Plan,
// Entwurf nie still überschrieben.
import 'dart:async';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/logic/plan_draft.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/physio/state/plan_edit_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;
  late PlanEditController c;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
    c = PlanEditController(s, 'pat-jonas');
    await c.load();
  });

  FakePlanRow serverPlan() => fake.plans['plan-pat-jonas']!;

  bool addPhase() => c.edit(
    (PlanDraft d) =>
        d.addPhase(title: 'Rückkehr', plannedWeeks: 2, id: 'ph-new'),
  );

  test('Laden: Entwurf, Version, Übungen aus Katalog und Praxis', () {
    expect(c.state, PlanEditState.ready);
    expect(c.version, 1);
    expect(c.readOnly, isFalse);
    expect(c.isDirty, isFalse);
    expect(c.canSave, isFalse);
    expect(
      c.data!.exercises.map((ExerciseOption e) => e.id),
      isNot(contains('ex-nord')),
    );
    expect(c.exercise('ex-band')!.practiceId, 'practice-1');
  });

  test('Speichern: Version steigt, Entwurf ist danach sauber', () async {
    addPhase();
    final String? item = c.addExercise('ph-new', c.exercise('ex-band')!);
    expect(item, isNotNull);
    expect(c.draft!.itemById(item!)!.sets, 2, reason: 'Vorgaben der Übung');
    expect(c.canSave, isTrue);
    await c.save();
    expect(c.saveState, PlanSaveState.saved);
    expect(c.version, 2);
    expect(c.isDirty, isFalse);
    expect(serverPlan().version, 2);
    expect(serverPlan().phases.map((p) => p.id), contains('ph-new'));
    expect(serverPlan().items.map((i) => i.id), contains(item));
    // nächste Änderung: „gespeichert“ verschwindet
    c.edit((PlanDraft d) => d.updatePhase('ph-new', plannedWeeks: 3));
    expect(c.saveState, PlanSaveState.idle);
  });

  test(
    'Prüfung vor dem Senden: kein Aufruf, Fehler verschwinden beim Ändern',
    () async {
      c.edit(
        (PlanDraft d) => d.addPhase(title: '   ', plannedWeeks: 2, id: 'leer'),
      );
      await c.save();
      expect(c.saveState, PlanSaveState.invalid);
      expect(c.validation!.isValid, isFalse);
      expect(fake.calls['savePlan'], isNull);
      c.edit((PlanDraft d) => d.updatePhase('leer', title: 'Gut'));
      expect(c.validation!.isValid, isTrue);
      expect(c.saveState, PlanSaveState.idle);
    },
  );

  test(
    'Tor: Doppeltipp speichert einmal, Ändern während des Speicherns gesperrt',
    () async {
      addPhase();
      final Completer<void> gate = fake.hold('savePlan');
      final Future<void> a = c.save();
      final Future<void> b = c.save();
      expect(c.isSaving, isTrue);
      expect(
        c.edit((PlanDraft d) => d.updatePhase('ph-new', plannedWeeks: 9)),
        isFalse,
      );
      expect(await c.load(discardDraft: true).then((_) => c.isSaving), isTrue);
      gate.complete();
      await Future.wait(<Future<void>>[a, b]);
      expect(fake.calls['savePlan'], 1);
      expect(c.version, 2);
    },
  );

  test('Konflikt: Entwurf bleibt, „Neu laden“ verwirft ihn', () async {
    addPhase();
    // ein anderer Physio speichert dazwischen
    serverPlan()
      ..phases = <Phase>[...serverPlan().phases]
      ..version = 5;
    await c.save();
    expect(c.saveState, PlanSaveState.conflict);
    expect(c.saveError, PhysioErrorKind.conflict);
    expect(c.isDirty, isTrue);
    expect(c.draft!.phaseById('ph-new'), isNotNull);
    // ohne ausdrückliches Verwerfen lädt nichts
    await c.load();
    expect(c.draft!.phaseById('ph-new'), isNotNull);
    await c.reload();
    expect(c.version, 5);
    expect(c.isDirty, isFalse);
    expect(c.draft!.phaseById('ph-new'), isNull);
    expect(c.saveState, PlanSaveState.idle);
  });

  test(
    'Antwort verloren: Wiederholung erkennt den eigenen Stand als gespeichert',
    () async {
      addPhase();
      fake.failNext('savePlan', PhysioFakeBackend.timeout, afterEffect: true);
      await c.save();
      expect(c.saveState, PlanSaveState.failed);
      expect(c.saveError, PhysioErrorKind.timeout);
      expect(serverPlan().version, 2, reason: 'Server hat gespeichert');
      await c.save();
      expect(c.saveState, PlanSaveState.saved);
      expect(c.version, 2);
      expect(c.isDirty, isFalse);
      expect(serverPlan().version, 2, reason: 'nicht doppelt gespeichert');
    },
  );

  test(
    'abgeschlossener Plan: nur lesen, gespeicherter Stand, kein Marker',
    () async {
      addPhase();
      serverPlan().closed = true;
      await c.save();
      expect(c.saveState, PlanSaveState.closed);
      expect(c.readOnly, isTrue);
      expect(c.canEdit, isFalse);
      expect(c.isDirty, isFalse, reason: 'nie „Nicht gespeichert“');
      expect(c.draft!.phaseById('ph-new'), isNull, reason: 'Stand des Servers');
      expect(c.draft!.phases, hasLength(2));
    },
  );

  test('Server lehnt ab (Variante): Fehlerklasse, Entwurf bleibt', () async {
    addPhase();
    fake.failNext(
      'savePlan',
      const BackendFailure(
        FailureKind.rejected,
        sqlState: '22023',
        message: 'invalid_easier_variant',
      ),
    );
    await c.save();
    expect(c.saveState, PlanSaveState.failed);
    expect(c.saveError, PhysioErrorKind.invalidEasierVariant);
    expect(c.isDirty, isTrue);
  });

  test('Vorlage nur in einen leeren Plan', () async {
    final PlanTemplateOption tpl = (await s.run(
      (PhysioBackend b) => b.loadTemplates(),
    )).firstWhere((PlanTemplateOption t) => t.id == 'tpl-kreuzband');
    expect(c.applyTemplate(tpl), isFalse, reason: 'Plan hat schon Phasen');
    final PlanEditController lea = PlanEditController(s, 'pat-lea');
    await lea.load();
    expect(lea.draft!.phases, isEmpty);
    expect(lea.applyTemplate(tpl), isTrue);
    expect(lea.draft!.phases, hasLength(2));
    await lea.save();
    expect(lea.saveState, PlanSaveState.saved);
    expect(fake.plans['plan-pat-lea']!.currentPhaseId, isNotNull);
  });

  test(
    'fremder Patient: nicht gefunden; ohne aktive Verletzung: nur lesen',
    () async {
      final PlanEditController nord = PlanEditController(s, 'pat-nord');
      await nord.load();
      expect(nord.state, PlanEditState.notFound);
      final PlanEditController ida = PlanEditController(s, 'pat-ida');
      await ida.load();
      expect(ida.state, PlanEditState.ready);
      expect(ida.readOnly, isTrue);
      expect(
        ida.edit((PlanDraft d) => d.addPhase(title: 'x', plannedWeeks: 1)),
        isFalse,
      );
    },
  );

  test(
    'Abmelden während des Speicherns: späte Antwort wird verworfen',
    () async {
      addPhase();
      final Completer<void> gate = fake.hold('savePlan');
      final Future<void> pending = c.save();
      await settle();
      await s.signOut();
      gate.complete();
      await pending;
      expect(c.draft, isNull);
      expect(c.saveState, PlanSaveState.idle);
      expect(c.version, isNull);
    },
  );
}
