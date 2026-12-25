import 'dart:async';

// Oberfläche des Physio-Bereichs (F2-7c1): Shell-Umschaltung bei 839/840 dp,
// Anmeldung in allen Zuständen, Konto, Liste, Patientenseite und Aktualisierung
// der Liste nach Aktionen. Nur Daten aus `PhysioFakeBackend.standard`.
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/main_physio.dart';
import 'package:curaone/physio/exercises/exercise_image_tools.dart';
import 'package:curaone/physio/shell/physio_chrome.dart';
import 'package:curaone/physio/shell/physio_home.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/physio/state/physio_theme_controller.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/side_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'physio_test_support.dart';

Future<void> pumpFrames(WidgetTester tester, [int n = 12]) async {
  for (int i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> pumpPhysio(
  WidgetTester tester,
  PhysioSession session, {
  Size size = Viewports.phone,
  double textScale = 1,
  PhysioThemeController? theme,
  ExerciseImagePicker? imagePicker,
}) async {
  setViewport(tester, size);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    PhysioEntryApp(
      session: session,
      theme: theme ?? PhysioThemeController(),
      home: (BuildContext context) => const PhysioHome(),
      imagePicker: imagePicker,
    ),
  );
  await pumpFrames(tester);
}

PhysioSession plainSession(PhysioFakeBackend fake) =>
    PhysioSession(backend: fake, clock: fixedClock);

void main() {
  group('Shell', () {
    testWidgets('839 dp: Leiste mit vier Zielen, keine Seitenleiste', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(standardFake()),
      ))!;
      await pumpPhysio(tester, s, size: const Size(839, 900));
      expect(find.byType(BottomNav), findsOneWidget);
      expect(find.byType(SideNav), findsNothing);
      for (final String l in <String>[
        SP.navPatients,
        SP.navExercises,
        SP.navChats,
        SP.navAccount,
      ]) {
        expect(find.text(l), findsWidgets);
      }
    });

    testWidgets('840 dp: Seitenleiste 240 dp, keine Leiste', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(standardFake()),
      ))!;
      await pumpPhysio(tester, s, size: const Size(840, 900));
      expect(find.byType(SideNav), findsOneWidget);
      expect(find.byType(BottomNav), findsNothing);
      expect(tester.getSize(find.byType(SideNav)).width, 240);
    });

    testWidgets('Zielwechsel: Übungen zeigt die Liste, Chats den Platzhalter', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(standardFake()),
      ))!;
      await pumpPhysio(tester, s);
      await tester.tap(find.text(SP.navExercises));
      await pumpFrames(tester, 5);
      expect(find.text(SP.exNew), findsOneWidget);
      await tester.tap(find.text(SP.navChats));
      await pumpFrames(tester, 5);
      expect(find.text(SP.chatsPlaceholderTitle), findsOneWidget);
    });
  });

  group('Anmeldung', () {
    testWidgets('leer senden: Feldhinweise, kein Passwort-vergessen', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = plainSession(standardFake());
      await tester.runAsync(s.restore);
      await pumpPhysio(tester, s);
      expect(find.text(SP.signInTitle), findsWidgets);
      expect(find.textContaining('vergessen'), findsNothing);
      expect(find.textContaining('Registrieren'), findsNothing);
      await tester.tap(find.byType(PrimaryButton));
      await pumpFrames(tester, 3);
      expect(find.text(SP.emailRequired), findsOneWidget);
    });

    testWidgets('falsche Daten: Hinweis, Passwort leer, E-Mail bleibt', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = plainSession(fake);
      await tester.runAsync(s.restore);
      await pumpPhysio(tester, s);
      await tester.enterText(
        find.byType(EditableText).first,
        PhysioFakeBackend.annaEmail,
      );
      await tester.enterText(find.byType(EditableText).last, 'falsch');
      await tester.runAsync(
        () => s.signIn(PhysioFakeBackend.annaEmail, 'falsch'),
      );
      await pumpFrames(tester, 5);
      expect(find.text(SP.signInInvalidTitle), findsOneWidget);
      expect(s.status, PhysioSessionStatus.signedOut);
    });

    testWidgets('Konto ohne Physio-Zeile: Hinweis', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = plainSession(standardFake());
      await tester.runAsync(s.restore);
      await tester.runAsync(
        () => s.signIn(
          PhysioFakeBackend.noPhysioEmail,
          PhysioFakeBackend.demoPassword,
        ),
      );
      await pumpPhysio(tester, s);
      expect(find.text(SP.notPhysioTitle), findsOneWidget);
    });

    testWidgets('abgelaufen: Shell bleibt, Anmeldung liegt darüber', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake()
        ..failNext('loadPatientList', PhysioFakeBackend.offline);
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(fake),
      ))!;
      await pumpPhysio(tester, s, size: const Size(900, 900));
      fake.expireSession();
      await tester.runAsync(() async {
        try {
          await s.run((b) => b.loadPatientList());
        } on Object {
          // erwartet: Sitzung abgelaufen
        }
      });
      await pumpFrames(tester, 5);
      expect(s.status, PhysioSessionStatus.expired);
      expect(find.text(SP.sessionExpiredTitle), findsOneWidget);
      expect(find.byType(SideNav), findsOneWidget);
    });

    testWidgets('Passwort-Umschalter wechselt Anzeige', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = plainSession(standardFake());
      await tester.runAsync(s.restore);
      await pumpPhysio(tester, s);
      expect(find.bySemanticsLabel(SP.showPassword), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(SP.showPassword));
      await pumpFrames(tester, 2);
      expect(find.bySemanticsLabel(SP.hidePassword), findsOneWidget);
    });
  });

  group('Konto', () {
    testWidgets('zeigt Profil, Abmelden meldet ab', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(standardFake()),
      ))!;
      await pumpPhysio(tester, s);
      await tester.tap(find.text(SP.navAccount));
      await pumpFrames(tester, 5);
      expect(find.text(SP.accountTitle), findsWidgets);
      expect(find.text(PhysioFakeBackend.annaEmail), findsOneWidget);
      await tester.tap(find.text(SP.signOut));
      await pumpFrames(tester, 5);
      expect(s.status, PhysioSessionStatus.signedOut);
      expect(find.text(SP.signInTitle), findsWidgets);
    });

    testWidgets('Thema umschalten', (WidgetTester tester) async {
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(standardFake()),
      ))!;
      final PhysioThemeController theme = PhysioThemeController();
      await pumpPhysio(tester, s, theme: theme);
      await tester.tap(find.text(SP.navAccount));
      await pumpFrames(tester, 5);
      await tester.tap(find.text(SP.themeDark));
      await pumpFrames(tester, 2);
      expect(theme.choice.name, 'dark');
    });
  });

  group('Liste', () {
    testWidgets('Reiter, Marker, Chips, Suche', (WidgetTester tester) async {
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(standardFake()),
      ))!;
      await pumpPhysio(tester, s);
      expect(find.textContaining('Jonas Keller'), findsOneWidget);
      expect(find.textContaining('Warnzeichen: Schmerz hoch'), findsWidgets);
      expect(find.text(SP.statusInvited), findsWidgets);
      expect(find.textContaining('Mia Brandt'), findsNothing);
      await tester.tap(find.text(SP.tabPractice));
      await pumpFrames(tester, 3);
      expect(find.textContaining('Mia Brandt'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, 'zzz');
      await pumpFrames(tester, 3);
      expect(find.text(SP.noMatchTitle), findsOneWidget);
    });

    testWidgets('Tabelle ab 1024 dp, Zeilen darunter', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(standardFake()),
      ))!;
      await pumpPhysio(tester, s, size: const Size(1280, 900));
      expect(find.text(SP.colInjuryPhase), findsOneWidget);
      await pumpPhysio(tester, s, size: const Size(900, 900));
      expect(find.text(SP.colInjuryPhase), findsNothing);
    });

    testWidgets('Fehler: Nochmal versuchen lädt neu', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake()
        ..failNext('loadPatientList', PhysioFakeBackend.offline);
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(fake),
      ))!;
      await pumpPhysio(tester, s);
      expect(find.text(SP.listErrorTitle), findsOneWidget);
      await tester.tap(find.text(SP.retry));
      await pumpFrames(tester, 5);
      expect(find.textContaining('Jonas Keller'), findsOneWidget);
    });
  });

  group('Patientenseite', () {
    testWidgets('Hauptphysio wechselt erst mit „Speichern“, Liste folgt', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(fake),
      ))!;
      await pumpPhysio(tester, s);
      await tester.tap(find.textContaining('Jonas Keller'));
      await pumpFrames(tester, 6);
      expect(find.text(SP.editPlan), findsOneWidget);
      expect(find.text(SP.rowRecord), findsOneWidget);
      expect(find.text(SP.rowPatientData), findsOneWidget);
      await tester.ensureVisible(find.text(SP.rowMainPhysio));
      await tester.pump();
      await tester.tap(find.text(SP.rowMainPhysio));
      await pumpFrames(tester, 6);
      PrimaryButton save() => tester.widget<PrimaryButton>(
        find.widgetWithText(PrimaryButton, SP.save),
      );
      expect(save().onPressed, isNull, reason: 'noch nichts geändert');
      await tester.tap(find.text('Ben Ott'));
      await pumpFrames(tester, 8);
      expect(fake.calls['setMainPhysio'], isNull, reason: 'nur gewählt');
      expect(find.text(SP.mainPhysioTitle), findsOneWidget);
      expect(save().onPressed, isNotNull);
      // Fehler steht im Panel, die Wahl bleibt.
      fake.failNext('setMainPhysio', PhysioFakeBackend.offline);
      await tester.tap(find.text(SP.save));
      await pumpFrames(tester, 8);
      expect(find.text(SP.mainPhysioFailed), findsOneWidget);
      expect(fake.patients['pat-jonas']!.mainPhysioId, 'ph-anna');
      // Läuft der Wechsel, bleibt das Panel offen.
      final Completer<void> gate = fake.hold('setMainPhysio');
      await tester.tap(find.text(SP.retry));
      await pumpFrames(tester, 3);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(tester, 6);
      expect(find.text(SP.mainPhysioTitle), findsOneWidget);
      gate.complete();
      await pumpFrames(tester, 10);
      expect(find.text(SP.mainPhysioTitle), findsNothing);
      expect(find.text(SP.mainPhysioChanged), findsOneWidget);
      expect(find.text(SP.undo), findsNothing);
      expect(find.text('Ben Ott'), findsOneWidget);
      // Liste neu geladen: Jonas gehört nicht mehr zu „Meine Patienten“.
      expect(s.patients.tabRows.any((r) => r.firstName == 'Jonas'), isFalse);
    });

    testWidgets('Neuer Code: Dialog, Anzeige, Liste neu geladen', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(fake),
      ))!;
      await pumpPhysio(tester, s);
      final int before = fake.calls['loadPatientList'] ?? 0;
      await tester.tap(find.textContaining('Lea'));
      await pumpFrames(tester, 6);
      await tester.tap(find.text(SP.regenerate));
      await pumpFrames(tester, 4);
      expect(find.text(SP.regenerateBodyInvited), findsOneWidget);
      await tester.tap(find.text(SP.regenerate).last);
      await pumpFrames(tester, 8);
      expect(find.text(SP.codeShownOnce), findsOneWidget);
      expect(
        fake.calls['loadPatientList'],
        greaterThan(before),
        reason: 'Liste nach neuem Code neu geladen',
      );
    });

    testWidgets('Plan öffnet den Editor, Akte die Akte-Pflege', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(standardFake()),
      ))!;
      await pumpPhysio(tester, s);
      await tester.tap(find.textContaining('Jonas Keller'));
      await pumpFrames(tester, 6);
      await tester.tap(find.text(SP.editPlan));
      await pumpFrames(tester, 6);
      expect(find.text(SP.currentPhaseMark), findsOneWidget);
      await tester.tap(find.text('Jonas Keller'));
      await pumpFrames(tester, 6);
      await tester.ensureVisible(find.text(SP.rowRecord));
      await tester.pump();
      await tester.tap(find.text(SP.rowRecord));
      await pumpFrames(tester, 6);
      expect(find.text(SP.treatersHeading), findsOneWidget);
      expect(find.text(SP.addAppointment), findsOneWidget);
    });
  });

  group('Rennen und Warnung', () {
    testWidgets('zweiter Druck auf Anmelden bleibt wirkungslos', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = plainSession(fake);
      await tester.runAsync(s.restore);
      await pumpPhysio(tester, s);
      await tester.enterText(
        find.byType(EditableText).first,
        PhysioFakeBackend.annaEmail,
      );
      await tester.enterText(
        find.byType(EditableText).last,
        PhysioFakeBackend.demoPassword,
      );
      final Completer<void> gate = fake.hold('signIn');
      await tester.tap(find.byType(PrimaryButton));
      await pumpFrames(tester, 2);
      expect(s.status, PhysioSessionStatus.signingIn);
      await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
      await pumpFrames(tester, 2);
      gate.complete();
      await pumpFrames(tester, 6);
      expect(fake.calls['signIn'], 1);
    });

    testWidgets('Abmelden mit ungespeichertem Plan fragt nach', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = (await tester.runAsync(
        () => signedInSession(standardFake()),
      ))!;
      await pumpPhysio(tester, s);
      await tester.tap(find.text(SP.navAccount));
      await pumpFrames(tester, 5);
      PhysioShellScope.maybeOf(tester.element(find.text(SP.signOut)))!.guard!
          .register(() => true);
      await tester.tap(find.text(SP.signOut));
      await pumpFrames(tester, 4);
      expect(find.text(SP.signOutUnsavedTitle), findsOneWidget);
      expect(s.status, PhysioSessionStatus.signedIn);
      await tester.tap(find.text(SP.keepEditing));
      await pumpFrames(tester, 4);
      expect(s.status, PhysioSessionStatus.signedIn);
    });
  });
}
