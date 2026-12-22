// Sitzung des Physio-Bereichs (Plan F2-7, L6-A2, A14): Rollenprüfung nach der
// Anmeldung, nie eine Patienten-Sitzung als Physio, Ablauf mit erhaltenem
// Entwurf, Kontowechsel und Abmelden verwerfen alles.
import 'dart:async';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/logic/plan_draft.dart';
import 'package:curaone/physio/state/patient_list_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/physio/state/plan_edit_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  group('Wiederherstellen', () {
    test('ohne gespeicherte Sitzung: abgemeldet', () async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = PhysioSession(backend: fake, clock: fixedClock);
      expect(s.status, PhysioSessionStatus.restoring);
      await s.restore();
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(s.notice, SignInNotice.none);
      expect(s.profile, isNull);
    });

    test('anonyme Patienten-Sitzung wird nie als Physio übernommen und '
        'bleibt bestehen', () async {
      final PhysioFakeBackend fake = standardFake()..signInAs('anon-1');
      final PhysioSession s = PhysioSession(backend: fake, clock: fixedClock);
      await s.restore();
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(s.profile, isNull);
      expect(fake.signOutCalls, 0, reason: 'Patientenbindung bleibt');
      expect(fake.currentUserId, 'anon-1');
      // Aufrufe sind ohne Anmeldung gesperrt
      expect(() => s.run((b) => b.loadPatientList()), throwsA(anything));
    });

    test(
      'Konto ohne Physio-Zeile: abmelden, Hinweis „kein Physio-Konto“',
      () async {
        final PhysioFakeBackend fake = standardFake()..signInAs('user-x');
        final PhysioSession s = PhysioSession(backend: fake, clock: fixedClock);
        await s.restore();
        expect(s.status, PhysioSessionStatus.signedOut);
        expect(s.notice, SignInNotice.notPhysio);
        expect(fake.currentUserId, isNull);
        expect(fake.signOutCalls, 1);
      },
    );

    test('Physio-Sitzung: angemeldet, Liste lädt', () async {
      final PhysioFakeBackend fake = standardFake()..signInAs('ph-anna');
      final PhysioSession s = PhysioSession(backend: fake, clock: fixedClock);
      await s.restore();
      await settle();
      expect(s.status, PhysioSessionStatus.signedIn);
      expect(s.profile!.practiceName, 'Physio am Markt');
      expect(s.patients.state, ListLoadState.ready);
    });

    test('Server nicht erreichbar: abgemeldet mit Hinweis offline', () async {
      final PhysioFakeBackend fake = standardFake()..signInAs('ph-anna');
      fake.failNext('restoreSession', PhysioFakeBackend.offline);
      final PhysioSession s = PhysioSession(backend: fake, clock: fixedClock);
      await s.restore();
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(s.notice, SignInNotice.offline);
    });
  });

  group('Anmelden', () {
    late PhysioFakeBackend fake;
    late PhysioSession s;

    setUp(() async {
      fake = standardFake();
      s = PhysioSession(backend: fake, clock: fixedClock);
      await s.restore();
    });

    test('Eingaben fehlen: Fehler ohne Aufruf', () async {
      expect(await s.signIn('  ', ''), <SignInIssue>[
        SignInIssue.emailRequired,
        SignInIssue.passwordRequired,
      ]);
      expect(await s.signIn('anna@', 'x'), <SignInIssue>[
        SignInIssue.emailInvalid,
      ]);
      expect(fake.calls['signIn'], isNull);
    });

    test('E-Mail wird getrimmt, Passwort nicht', () async {
      expect(
        await s.signIn('\u00A0${PhysioFakeBackend.annaEmail} ', 'richtig'),
        isEmpty,
      );
      expect(s.status, PhysioSessionStatus.signedIn);
      expect(s.lastEmail, PhysioFakeBackend.annaEmail);
      await s.signOut();
      await s.signIn(PhysioFakeBackend.annaEmail, ' richtig');
      expect(s.notice, SignInNotice.invalidCredentials);
    });

    test('falsches Passwort: Hinweis, abgemeldet', () async {
      await s.signIn(PhysioFakeBackend.annaEmail, 'falsch');
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(s.notice, SignInNotice.invalidCredentials);
    });

    test('kein Physio-Konto: sofort abmelden, nichts übernehmen', () async {
      await s.signIn(PhysioFakeBackend.noPhysioEmail, 'richtig');
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(s.notice, SignInNotice.notPhysio);
      expect(s.profile, isNull);
      expect(fake.currentUserId, isNull);
      expect(fake.signOutCalls, 1);
    });

    test('Rollenprüfung scheitert (offline): trotzdem abmelden', () async {
      fake.failNext('roleCheck', PhysioFakeBackend.offline);
      await s.signIn(PhysioFakeBackend.annaEmail, 'richtig');
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(s.notice, SignInNotice.offline);
      expect(fake.currentUserId, isNull);
    });

    test('zu viele Versuche und offline', () async {
      fake.failNext('signIn', PhysioFakeBackend.rateLimited);
      await s.signIn(PhysioFakeBackend.annaEmail, 'richtig');
      expect(s.notice, SignInNotice.rateLimited);
      fake.failNext('signIn', PhysioFakeBackend.offline);
      await s.signIn(PhysioFakeBackend.annaEmail, 'richtig');
      expect(s.notice, SignInNotice.offline);
    });

    test('Doppeltipp: nur eine Anmeldung', () async {
      final Completer<void> gate = fake.hold('signIn');
      final Future<List<SignInIssue>> a = s.signIn(
        PhysioFakeBackend.annaEmail,
        'richtig',
      );
      final Future<List<SignInIssue>> b = s.signIn(
        PhysioFakeBackend.annaEmail,
        'richtig',
      );
      expect(s.status, PhysioSessionStatus.signingIn);
      gate.complete();
      await Future.wait(<Future<List<SignInIssue>>>[a, b]);
      expect(fake.calls['signIn'], 1);
      expect(s.status, PhysioSessionStatus.signedIn);
    });
  });

  group('Ablauf, Kontowechsel, Abmelden', () {
    late PhysioFakeBackend fake;
    late PhysioSession s;
    late PlanEditController plan;

    setUp(() async {
      fake = standardFake();
      s = await signedInSession(fake);
      plan = PlanEditController(s, 'pat-jonas');
      await plan.load();
      plan.edit(
        (PlanDraft d) => d.addPhase(title: 'Rückkehr', plannedWeeks: 2),
      );
      expect(plan.isDirty, isTrue);
    });

    test(
      'Sitzung läuft ab: Entwurf bleibt, gleicher Physio arbeitet weiter',
      () async {
        fake.expireSession();
        await settle();
        expect(s.status, PhysioSessionStatus.expired);
        expect(s.notice, SignInNotice.sessionExpired);
        expect(s.profile, isNotNull);
        expect(plan.isDirty, isTrue);

        // Speichern während des Ablaufs: Fehler, Entwurf bleibt
        await plan.save();
        expect(plan.saveState, PlanSaveState.failed);
        expect(plan.saveError, PhysioErrorKind.sessionExpired);
        expect(plan.isDirty, isTrue);

        await s.signIn(s.lastEmail!, PhysioFakeBackend.demoPassword);
        expect(s.status, PhysioSessionStatus.signedIn);
        expect(plan.isDirty, isTrue);
        await plan.save();
        expect(plan.saveState, PlanSaveState.saved);
        expect(fake.plans['plan-pat-jonas']!.phases, hasLength(3));
      },
    );

    test(
      'falsches Passwort bei Ablauf: bleibt abgelaufen, Entwurf bleibt',
      () async {
        fake.expireSession();
        await settle();
        await s.signIn(PhysioFakeBackend.annaEmail, 'falsch');
        expect(s.status, PhysioSessionStatus.expired);
        expect(s.notice, SignInNotice.invalidCredentials);
        expect(plan.isDirty, isTrue);
      },
    );

    test('anderes Konto nach Ablauf: alles verworfen', () async {
      fake.expireSession();
      await settle();
      await s.signIn(
        PhysioFakeBackend.benEmail,
        PhysioFakeBackend.demoPassword,
      );
      await settle();
      expect(s.profile!.id, 'ph-ben');
      expect(plan.draft, isNull);
      expect(plan.isDirty, isFalse);
    });

    test('Abmelden verwirft Liste, Entwurf und E-Mail', () async {
      expect(s.patients.allRows, isNotEmpty);
      await s.signOut();
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(s.patients.allRows, isEmpty);
      expect(plan.draft, isNull);
      expect(s.lastEmail, isNull);
      expect(fake.currentUserId, isNull);
      // Abmelden ist kein „Ablauf“
      await settle();
      expect(s.status, PhysioSessionStatus.signedOut);
    });

    test('401 mit erfolgreicher Erneuerung: Aufruf wird wiederholt', () async {
      fake
        ..refreshSucceeds = true
        ..expireSession(emitEvent: false);
      await plan.save();
      expect(plan.saveState, PlanSaveState.saved);
      expect(s.status, PhysioSessionStatus.signedIn);
      expect(fake.calls['refreshSession'], 1);
    });

    test('401 ohne Erneuerung: abgelaufen', () async {
      fake.expireSession(emitEvent: false);
      await s.patients.load();
      expect(s.status, PhysioSessionStatus.expired);
      expect(s.patients.error, PhysioErrorKind.sessionExpired);
      expect(s.patients.allRows, isNotEmpty, reason: 'Liste bleibt sichtbar');
    });

    test('zurück im Tab ohne lokale Sitzung: abgelaufen', () async {
      fake.dropSessionLocally();
      s.onResumed();
      expect(s.status, PhysioSessionStatus.expired);
    });

    test(
      'Abmelden während einer Anmeldung: späte Antwort wird verworfen',
      () async {
        await s.signOut();
        final int before = fake.signOutCalls;
        final Completer<void> gate = fake.hold('roleCheck');
        final Future<List<SignInIssue>> pending = s.signIn(
          PhysioFakeBackend.annaEmail,
          'richtig',
        );
        await settle();
        expect(s.status, PhysioSessionStatus.signingIn);
        await s.signOut();
        gate.complete();
        await pending;
        await settle();
        expect(s.status, PhysioSessionStatus.signedOut);
        expect(s.profile, isNull);
        expect(fake.currentUserId, isNull);
        expect(
          fake.signOutCalls,
          before + 1,
          reason: 'die späte Anmeldung wird am Server beendet',
        );
      },
    );
  });

  test('ohne Konfiguration: keine Aufrufe, kein Anmelden', () async {
    final PhysioSession s = PhysioSession.notConfigured(clock: fixedClock);
    expect(s.status, PhysioSessionStatus.notConfigured);
    expect(await s.signIn('a@b.de', 'x'), isEmpty);
    await s.restore();
    await s.signOut();
    expect(s.status, PhysioSessionStatus.notConfigured);
    expect(() => s.run<void>((PhysioBackend b) async {}), throwsA(anything));
  });
  group('Korrekturen F2-7b2K', () {
    test('M1: Abmelden ohne eigene Physio-Sitzung beendet die anonyme '
        'Patientensitzung nicht', () async {
      final PhysioFakeBackend fake = standardFake()..signInAs('anon-1');
      final PhysioSession s = PhysioSession(backend: fake, clock: fixedClock);
      await s.restore();
      await s.signOut();
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(fake.signOutCalls, 0);
      expect(fake.currentUserId, 'anon-1');
    });

    test('M1: Abmelden aus „abgelaufen“ beendet am Server', () async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await signedInSession(fake);
      fake.expireSession();
      await settle();
      expect(s.status, PhysioSessionStatus.expired);
      final int before = fake.signOutCalls;
      await s.signOut();
      expect(fake.signOutCalls, before + 1);
    });

    test('M3: Zeitüberschreitung bei der Anmeldung: entstandene Sitzung '
        'wird beendet', () async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = PhysioSession(backend: fake, clock: fixedClock);
      await s.restore();
      fake.failNext('signIn', PhysioFakeBackend.timeout, afterEffect: true);
      await s.signIn(PhysioFakeBackend.annaEmail, 'richtig');
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(s.notice, SignInNotice.failed);
      expect(fake.currentUserId, isNull);
      expect(fake.signOutCalls, 1);
    });

    test('M3: unklarer Fehler ohne neue Sitzung lässt die anonyme '
        'Patientensitzung bestehen', () async {
      final PhysioFakeBackend fake = standardFake()..signInAs('anon-1');
      final PhysioSession s = PhysioSession(backend: fake, clock: fixedClock);
      await s.restore();
      fake.failNext('signIn', PhysioFakeBackend.offline);
      await s.signIn(PhysioFakeBackend.annaEmail, 'richtig');
      expect(s.notice, SignInNotice.offline);
      expect(fake.currentUserId, 'anon-1');
      expect(fake.signOutCalls, 0);
    });

    test(
      'M7: Erneuerung nicht möglich: Fehler weiter, nicht abgelaufen',
      () async {
        final PhysioFakeBackend fake = standardFake();
        final PhysioSession s = await signedInSession(fake);
        fake
          ..refreshUnavailable = true
          ..expireSession(emitEvent: false);
        await s.patients.load();
        expect(s.status, PhysioSessionStatus.signedIn);
        expect(s.patients.error, isNotNull);
        expect(s.patients.allRows, isNotEmpty);
        expect(fake.calls['refreshSession'], 1);
      },
    );

    test(
      'M7: erneutes 401 nach erfolgreicher Erneuerung: abgelaufen',
      () async {
        final PhysioFakeBackend fake = standardFake();
        final PhysioSession s = await signedInSession(fake);
        const BackendFailure unauthorized = BackendFailure(
          FailureKind.auth,
          httpStatus: 401,
        );
        fake
          ..failNext('loadPatientList', unauthorized)
          ..failNext('loadPatientList', unauthorized);
        await s.patients.load();
        expect(fake.calls['refreshSession'], 1);
        expect(s.status, PhysioSessionStatus.expired);
      },
    );
  });
}
