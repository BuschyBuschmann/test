import 'dart:async';

// Schutz der Shell (Review F2-L6R): Tab-Reihenfolge, Browser- und
// System-Zurück, Kontowechsel, Sperre während des Speicherns, Rückfragen der
// Formulare. Nur Daten aus `PhysioFakeBackend.standard`.
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/physio/shell/physio_chrome.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_snackbar.dart';
import 'package:curaone/ui/components/info_chip.dart';
import 'package:curaone/ui/components/side_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'physio_test_support.dart';
import 'physio_ui_test.dart' show pumpFrames, pumpPhysio;
import 'plan_editor_page_test.dart' show openPlan;

const Size kDesk = Size(1280, 900);

Future<PhysioSession> _anna(WidgetTester t, PhysioFakeBackend f) async =>
    (await t.runAsync(() => signedInSession(f)))!;

Future<void> _openPatient(WidgetTester t, String who) async {
  final Finder row = find.textContaining(who).first;
  await t.ensureVisible(row);
  await t.pump();
  await t.tap(row);
  await pumpFrames(t, 8);
}

Finder _nav(String label) =>
    find.descendant(of: find.byType(SideNav), matching: find.text(label));

Finder _button(String label) => find.widgetWithText(PrimaryButton, label);

/// Wo der Fokus steht: `skip`, `nav`, `inhalt` oder `-`.
String _zone() {
  final BuildContext? c = FocusManager.instance.primaryFocus?.context;
  if (c == null) return '-';
  String zone = 'inhalt';
  bool page = false;
  c.visitAncestorElements((Element e) {
    if (e.widget is PhysioPageFrame) page = true;
    if (e.widget is SideNav || e.widget is BottomNav) zone = 'nav';
    if (e.widget.runtimeType.toString() == '_SkipLink') zone = 'skip';
    return zone == 'inhalt';
  });
  return zone == 'inhalt' && !page ? '-' : zone;
}

Future<void> _tab(WidgetTester t, {bool back = false}) async {
  if (back) await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await t.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await t.pump();
}

/// Folge der Bereiche ohne Wiederholung, z. B. `inhalt, skip, nav, inhalt`.
Future<List<String>> _zones(
  WidgetTester t,
  int presses, {
  bool back = false,
}) async {
  final List<String> out = <String>[_zone()];
  for (int i = 0; i < presses; i++) {
    await _tab(t, back: back);
    final String z = _zone();
    if (z != out.last) out.add(z);
  }
  return out;
}

/// Zeichnet Aufrufe an die Plattform auf (`SystemNavigator.pop`).
List<String> _recordPlatform(WidgetTester t) {
  final List<String> calls = <String>[];
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall m) async {
      calls.add(m.method);
      return null;
    },
  );
  addTearDown(
    () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return calls;
}

Future<void> _switchAccount(
  WidgetTester t,
  PhysioFakeBackend f,
  PhysioSession s,
) async {
  f.expireSession();
  await pumpFrames(t, 4);
  await t.runAsync(() async {
    await s.signIn(
      PhysioFakeBackend.otherPracticeEmail,
      PhysioFakeBackend.demoPassword,
    );
    await settle();
  });
  await pumpFrames(t, 20);
}

/// Macht den offenen Plan ungespeichert (Rechner: Pfeil in der Zeile).
Future<void> _dirtyPlan(WidgetTester t) async {
  final Finder down = find.byTooltip(SP.moveDown);
  await t.ensureVisible(down.first);
  await t.pump();
  await t.tap(down.first);
  await pumpFrames(t, 4);
  expect(find.text(SP.planUnsaved), findsOneWidget);
}

void main() {
  group('Tab-Reihenfolge (MAJOR 1)', () {
    testWidgets('Rechner: Zum Inhalt springen, Seitenleiste, Inhalt', (
      WidgetTester t,
    ) async {
      await pumpPhysio(t, await _anna(t, standardFake()), size: kDesk);
      final List<String> fwd = await _zones(t, 60);
      expect(fwd.join(' '), contains('skip nav inhalt'));
      final List<String> back = await _zones(t, 60, back: true);
      expect(back.join(' '), contains('inhalt nav skip'));
    });

    testWidgets('Handy: Inhalt und Leiste, vorwärts und rückwärts', (
      WidgetTester t,
    ) async {
      await pumpPhysio(t, await _anna(t, standardFake()));
      final List<String> fwd = await _zones(t, 60);
      expect(fwd.join(' '), contains('inhalt nav inhalt'));
      final List<String> back = await _zones(t, 60, back: true);
      expect(back.join(' '), contains('nav inhalt nav'));
    });

    testWidgets('auch auf einer Unterseite erreicht Tab die Seitenleiste', (
      WidgetTester t,
    ) async {
      await pumpPhysio(t, await _anna(t, standardFake()), size: kDesk);
      await _openPatient(t, 'Jonas Keller');
      expect((await _zones(t, 40)).join(' '), contains('skip nav inhalt'));
    });

    testWidgets('Panel hält den Fokus', (WidgetTester t) async {
      await pumpPhysio(t, await _anna(t, standardFake()), size: kDesk);
      await _openPatient(t, 'Jonas Keller');
      await t.ensureVisible(find.text(SP.rowPatientData));
      await t.pump();
      await t.tap(find.text(SP.rowPatientData));
      await pumpFrames(t, 6);
      final List<String> z = await _zones(t, 30);
      expect(z, isNot(contains('nav')));
      expect(z, isNot(contains('skip')));
    });

    testWidgets('Skip-Link springt in den Inhalt', (WidgetTester t) async {
      await pumpPhysio(t, await _anna(t, standardFake()), size: kDesk);
      for (int i = 0; i < 60 && _zone() != 'skip'; i++) {
        await _tab(t);
      }
      expect(_zone(), 'skip');
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await pumpFrames(t, 2);
      expect(_zone(), 'inhalt');
    });
  });

  group('Browser- und System-Zurück (MAJOR 3)', () {
    testWidgets('ungespeicherter Plan: Rückfrage, App bleibt', (
      WidgetTester t,
    ) async {
      await openPlan(t, await _anna(t, standardFake()), size: kDesk);
      await _dirtyPlan(t);
      final List<String> sys = _recordPlatform(t);
      await t.binding.handlePopRoute();
      await pumpFrames(t, 6);
      expect(find.text(SP.discardTitle), findsOneWidget);
      expect(sys, isNot(contains('SystemNavigator.pop')));
      await t.tap(find.text(SP.keepEditing));
      await pumpFrames(t, 6);
      expect(find.text(SP.planUnsaved), findsOneWidget);
      await t.binding.handlePopRoute();
      await pumpFrames(t, 6);
      await t.tap(find.text(SP.discardConfirm));
      await pumpFrames(t, 6);
      expect(find.text(SP.rowRecord), findsOneWidget, reason: 'Patientenseite');
    });

    testWidgets('ohne Änderungen eine Seite zurück, am Anfang verlassen', (
      WidgetTester t,
    ) async {
      await openPlan(t, await _anna(t, standardFake()));
      final List<String> sys = _recordPlatform(t);
      await t.binding.handlePopRoute();
      await pumpFrames(t, 6);
      expect(find.text(SP.rowRecord), findsOneWidget);
      await t.binding.handlePopRoute();
      await pumpFrames(t, 6);
      expect(find.text(SP.rowRecord), findsNothing);
      expect(sys, isNot(contains('SystemNavigator.pop')));
      await t.binding.handlePopRoute();
      await pumpFrames(t, 2);
      expect(sys, contains('SystemNavigator.pop'));
    });

    testWidgets('unter der Anmeldung bleibt der Entwurf', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      final PhysioSession s = await _anna(t, f);
      await openPlan(t, s, size: kDesk);
      await _dirtyPlan(t);
      _recordPlatform(t);
      f.expireSession();
      await pumpFrames(t, 6);
      await t.binding.handlePopRoute();
      await pumpFrames(t, 6);
      expect(find.text(SP.discardTitle), findsNothing);
      await t.runAsync(() async {
        await s.signIn(
          PhysioFakeBackend.annaEmail,
          PhysioFakeBackend.demoPassword,
        );
        await settle();
      });
      await pumpFrames(t, 8);
      expect(
        find.text(SP.planUnsaved).hitTestable(),
        findsOneWidget,
        reason: 'gleiches Konto: Entwurf bleibt',
      );
    });
  });

  group('Kontowechsel (MAJOR 2)', () {
    testWidgets('Zugangscode des alten Kontos verschwindet', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      final PhysioSession s = await _anna(t, f);
      await pumpPhysio(t, s);
      await _openPatient(t, 'Lea');
      await t.ensureVisible(find.text(SP.regenerate));
      await t.tap(find.text(SP.regenerate));
      await pumpFrames(t, 5);
      await t.tap(find.text(SP.regenerate).last);
      await pumpFrames(t, 8);
      final String shown = t
          .widget<SelectableText>(find.byType(SelectableText).first)
          .data!;
      await _switchAccount(t, f, s);
      expect(s.profile?.email, PhysioFakeBackend.otherPracticeEmail);
      expect(find.text(shown, skipOffstage: false), findsNothing);
      expect(find.byType(SelectableText, skipOffstage: false), findsNothing);
      expect(find.text(SP.listTitle), findsWidgets);
    });

    testWidgets('Plan-Editor und Liste des alten Kontos verschwinden', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      final PhysioSession s = await _anna(t, f);
      await openPlan(t, s, size: kDesk);
      await _dirtyPlan(t);
      await _switchAccount(t, f, s);
      expect(find.textContaining('Jonas', skipOffstage: false), findsNothing);
      expect(find.text(SP.planLoading, skipOffstage: false), findsNothing);
      expect(find.byType(SideNav), findsOneWidget);
    });

    testWidgets('Abmelden: der nächste Physio beginnt in der Liste', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      final PhysioSession s = await _anna(t, f);
      await pumpPhysio(t, s, size: kDesk);
      await _openPatient(t, 'Jonas Keller');
      await t.runAsync(() async {
        await s.signOut();
        await s.signIn(
          PhysioFakeBackend.otherPracticeEmail,
          PhysioFakeBackend.demoPassword,
        );
        await settle();
      });
      await pumpFrames(t, 10);
      expect(find.textContaining('Jonas', skipOffstage: false), findsNothing);
      expect(find.text(SP.listTitle), findsWidgets);
    });
  });

  group('Sperre während des Speicherns (MAJOR 4)', () {
    testWidgets('Plan: kein Verwerfen, kein Zielwechsel, kein Zurück', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      await openPlan(t, await _anna(t, f), size: kDesk);
      await _dirtyPlan(t);
      _recordPlatform(t);
      final Completer<void> gate = f.hold('savePlan');
      await t.ensureVisible(_button(SP.save).first);
      await t.tap(_button(SP.save).first);
      await pumpFrames(t, 2);
      await t.tap(_nav(SP.navExercises));
      await pumpFrames(t, 4);
      // Sofort nach dem Tippen: weder Rückfrage noch Zielwechsel, dafür die
      // Rückmeldung. (Erst `handlePopRoute` schlösse eine Rückfrage vorher.)
      expect(find.text(SP.discardTitle), findsNothing);
      expect(find.text(SP.exercisesPlaceholderTitle), findsNothing);
      expect(find.text(SP.navBusy), findsOneWidget);
      await t.binding.handlePopRoute();
      await pumpFrames(t, 4);
      expect(find.text(SP.discardTitle), findsNothing);
      expect(find.text(SP.exercisesPlaceholderTitle), findsNothing);
      gate.complete();
      await pumpFrames(t, 6);
      expect(find.text(SP.planSaved), findsOneWidget);
      await t.tap(_nav(SP.navExercises));
      await pumpFrames(t, 6);
      expect(find.text(SP.exercisesPlaceholderTitle), findsOneWidget);
    });

    testWidgets('Plan: im Zustand „Speichert“ sind alle Änderungen gesperrt', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      await openPlan(t, await _anna(t, f), size: kDesk);
      await _dirtyPlan(t);
      await t.tap(find.text('Kniebeuge am Stuhl').first);
      await pumpFrames(t, 6);
      final Finder remove = find.widgetWithText(
        SecondaryButton,
        SP.removeExercise,
      );
      expect(remove, findsOneWidget);
      expect(t.widget<SecondaryButton>(remove).onPressed, isNotNull);
      final Completer<void> gate = f.hold('savePlan');
      await t.ensureVisible(_button(SP.save).first);
      await t.tap(_button(SP.save).first);
      await pumpFrames(t, 3);
      expect(t.widget<SecondaryButton>(remove).onPressed, isNull);
      for (final Widget w in t.widgetList(
        find.widgetWithText(SecondaryButton, SP.addExercise),
      )) {
        expect((w as SecondaryButton).onPressed, isNull);
      }
      // Auch ein Tipp darauf ändert nichts.
      await t.ensureVisible(remove);
      await t.tap(remove, warnIfMissed: false);
      await pumpFrames(t, 4);
      expect(find.text(SP.removeExerciseTitle), findsNothing);
      gate.complete();
      await pumpFrames(t, 6);
    });

    testWidgets('Abbau im Frame eines Zielwechsels: kein Zugriff danach', (
      WidgetTester t,
    ) async {
      // Der Beobachter merkt den Routennamen nach dem Frame; ist die Shell
      // dann schon abgebaut, darf er nicht mehr auf den Notifier schreiben.
      await pumpPhysio(t, await _anna(t, standardFake()), size: kDesk);
      await t.tap(_nav(SP.navExercises));
      await t.pumpWidget(const SizedBox.shrink());
      await pumpFrames(t, 2);
      expect(t.takeException(), isNull);
    });

    testWidgets('Rückfrage offen, während das Speichern beginnt', (
      WidgetTester t,
    ) async {
      // Die Rückfrage steht schon, dann läuft ein Schreibvorgang: „Verwerfen“
      // darf nicht verlassen.
      await pumpPhysio(t, await _anna(t, standardFake()), size: kDesk);
      bool busy = false;
      final PhysioUnsavedGuard guard = PhysioShellScope.maybeOf(
        t.element(find.byType(PhysioHeading).first),
      )!.guard!;
      guard.register(() => true, isBusy: () => busy);
      await t.tap(_nav(SP.navExercises));
      await pumpFrames(t, 5);
      expect(find.text(SP.discardTitle), findsOneWidget);
      busy = true;
      await t.tap(find.text(SP.discardConfirm));
      await pumpFrames(t, 5);
      expect(find.text(SP.exercisesPlaceholderTitle), findsNothing);
    });

    testWidgets('Akte: Seitenleiste wartet auf den Server', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      await pumpPhysio(t, await _anna(t, f), size: kDesk);
      await _openPatient(t, 'Jonas Keller');
      await t.ensureVisible(find.text(SP.rowRecord));
      await t.pump();
      await t.tap(find.text(SP.rowRecord));
      await pumpFrames(t, 8);
      await t.ensureVisible(find.text(SP.addHistory));
      await t.tap(find.text(SP.addHistory));
      await pumpFrames(t, 8);
      final Finder fields = find.byType(EditableText);
      for (int i = 0; i < fields.evaluate().length; i++) {
        await t.enterText(fields.at(i), 'Befund');
      }
      await t.pump();
      final Completer<void> gate = f.hold('saveHistoryEntry');
      await t.tap(_button(SP.save));
      await pumpFrames(t, 3);
      expect(f.calls['saveHistoryEntry'], 1);
      await t.tap(_nav(SP.navExercises), warnIfMissed: false);
      await pumpFrames(t, 5);
      expect(find.text(SP.discardTitle), findsNothing);
      expect(find.text(SP.exercisesPlaceholderTitle), findsNothing);
      gate.complete();
      await pumpFrames(t, 8);
      expect(find.text(SP.recordSaved), findsOneWidget);
    });

    testWidgets('Neuer Patient: Anlegen sperrt, der Code erscheint', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      final PhysioSession s = await _anna(t, f);
      await pumpPhysio(t, s, size: kDesk);
      await t.tap(find.text(SP.newPatient).first);
      await pumpFrames(t, 8);
      await t.enterText(find.byType(EditableText).at(0), 'Zora');
      await t.enterText(find.byType(EditableText).at(1), 'Knie');
      await t.pump();
      final Completer<void> gate = f.hold('createPatient');
      await t.tap(_button(SP.create));
      await pumpFrames(t, 3);
      await t.tap(_nav(SP.navExercises));
      await pumpFrames(t, 5);
      expect(find.text(SP.discardTitle), findsNothing);
      expect(find.text(SP.exercisesPlaceholderTitle), findsNothing);
      gate.complete();
      await pumpFrames(t, 8);
      expect(find.text(SP.accessFor('Zora')), findsWidgets);
      expect(s.patients.allRows.any((r) => r.firstName == 'Zora'), isTrue);
    });

    testWidgets('Neuer Patient: Zielwechsel und Zurück fragen nach', (
      WidgetTester t,
    ) async {
      await pumpPhysio(t, await _anna(t, standardFake()), size: kDesk);
      await t.tap(find.text(SP.newPatient).first);
      await pumpFrames(t, 8);
      _recordPlatform(t);
      await t.enterText(find.byType(EditableText).at(0), 'Zora');
      await t.pump();
      await t.tap(_nav(SP.navExercises));
      await pumpFrames(t, 5);
      expect(find.text(SP.discardTitle), findsOneWidget);
      expect(find.text(SP.discardFormBody), findsOneWidget);
      await t.tap(find.text(SP.keepEditing));
      await pumpFrames(t, 5);
      await t.binding.handlePopRoute();
      await pumpFrames(t, 5);
      expect(find.text(SP.discardTitle), findsOneWidget);
      await t.tap(find.text(SP.discardConfirm));
      await pumpFrames(t, 6);
      expect(find.text(SP.searchHint), findsOneWidget);
    });

    testWidgets('Anlegen ohne Antwort: die Liste wird neu geladen', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      final PhysioSession s = await _anna(t, f);
      await pumpPhysio(t, s, size: kDesk);
      await t.tap(find.text(SP.newPatient).first);
      await pumpFrames(t, 8);
      await t.enterText(find.byType(EditableText).at(0), 'Zora');
      await t.enterText(find.byType(EditableText).at(1), 'Knie');
      await t.pump();
      f.failNext('createPatient', PhysioFakeBackend.timeout, afterEffect: true);
      await t.tap(_button(SP.create));
      await pumpFrames(t, 8);
      expect(find.text(SP.newPatientFailed), findsOneWidget);
      expect(s.patients.allRows.any((r) => r.firstName == 'Zora'), isTrue);
    });

    testWidgets('Neuer Code: Zurück wartet auf den Server', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      await pumpPhysio(t, await _anna(t, f), size: kDesk);
      await _openPatient(t, 'Lea');
      _recordPlatform(t);
      await t.tap(find.text(SP.regenerate));
      await pumpFrames(t, 5);
      final Completer<void> gate = f.hold('regenerateInvitation');
      await t.tap(find.text(SP.regenerate).last);
      await pumpFrames(t, 3);
      await t.binding.handlePopRoute();
      await t.tap(_nav(SP.navExercises));
      await pumpFrames(t, 5);
      expect(find.text(SP.exercisesPlaceholderTitle), findsNothing);
      gate.complete();
      await pumpFrames(t, 8);
      expect(find.text(SP.codeShownOnce), findsOneWidget);
    });
  });

  group('Panel Patientendaten (MAJOR 7)', () {
    Future<PhysioFakeBackend> open(WidgetTester t) async {
      final PhysioFakeBackend f = standardFake();
      await pumpPhysio(t, await _anna(t, f), size: kDesk);
      await _openPatient(t, 'Jonas Keller');
      await t.ensureVisible(find.text(SP.rowPatientData));
      await t.pump();
      await t.tap(find.text(SP.rowPatientData));
      await pumpFrames(t, 6);
      return f;
    }

    testWidgets('Escape mit Eingaben fragt nach, ohne schließt es', (
      WidgetTester t,
    ) async {
      await open(t);
      await t.enterText(find.byType(EditableText).first, 'Neumann');
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 6);
      expect(find.text(SP.discardTitle), findsOneWidget);
      await t.tap(find.text(SP.keepEditing));
      await pumpFrames(t, 6);
      expect(find.text('Neumann'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 6);
      await t.tap(find.text(SP.discardConfirm));
      await pumpFrames(t, 6);
      expect(find.byType(EditableText), findsNothing);
      await t.ensureVisible(find.text(SP.rowPatientData));
      await t.pump();
      await t.tap(find.text(SP.rowPatientData));
      await pumpFrames(t, 6);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 6);
      expect(find.text(SP.discardTitle), findsNothing);
      expect(find.byType(EditableText), findsNothing);
    });

    testWidgets('beim Speichern offen, Fehler im Panel, danach vergessen', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = await open(t);
      await t.enterText(find.byType(EditableText).first, 'Neumann');
      final Completer<void> gate = f.hold('updatePatientData');
      f.failNext(
        'updatePatientData',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      await t.tap(_button(SP.save));
      await pumpFrames(t, 2);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 5);
      expect(find.byType(EditableText), findsWidgets, reason: 'bleibt offen');
      gate.complete();
      await pumpFrames(t, 8);
      expect(find.text(SP.patientDataFailed), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 6);
      await t.tap(find.text(SP.discardConfirm));
      await pumpFrames(t, 6);
      await t.ensureVisible(find.text(SP.rowPatientData));
      await t.pump();
      await t.tap(find.text(SP.rowPatientData));
      await pumpFrames(t, 6);
      expect(find.text(SP.patientDataFailed), findsNothing);
      // MINOR 4: Das Speichern ist nicht atomar; die Wiederholung schreibt
      // alles noch einmal und endet vollständig.
      await t.enterText(find.byType(EditableText).first, 'Neumann');
      await t.pump();
      await t.tap(_button(SP.save));
      await pumpFrames(t, 10);
      expect(find.byType(EditableText), findsNothing);
      expect(find.text(SP.patientDataSaved), findsOneWidget);
      expect(f.patients['pat-jonas']!.lastName, 'Neumann');
    });
  });

  group('Patientenseite (Design-Abnahme)', () {
    testWidgets('Letzter Termin, Chip „Verbunden“, Hauptphysio mit Namen', (
      WidgetTester t,
    ) async {
      final PhysioSession s = await _anna(t, standardFake());
      await pumpPhysio(t, s);
      await _openPatient(t, 'Jonas Keller');
      expect(find.textContaining('Letzter Termin'), findsOneWidget);
      // E-V3-11, Abweichung (a): „Verbunden“ steht nur noch in der Karte
      // Zugang, nicht mehr als Chip im Kopf.
      expect(find.widgetWithText(InfoChip, SP.statusConnected), findsNothing);
      expect(find.textContaining('Verbunden seit'), findsOneWidget);
      expect(find.text('Anna Meyer (du)'), findsOneWidget);
    });

    testWidgets('anderer Hauptphysio: Name geladen, bei Fehler Ersatzwort', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend f = standardFake();
      final PhysioSession s = await _anna(t, f);
      await pumpPhysio(t, s);
      await t.tap(find.text(SP.tabPractice));
      await pumpFrames(t, 4);
      await _openPatient(t, 'Mia Brandt');
      expect(find.text('Ben Ott'), findsOneWidget);
      await t.tap(find.text(SP.listTitle).first);
      await pumpFrames(t, 6);
      f.failNext('loadPracticePhysios', PhysioFakeBackend.offline);
      await _openPatient(t, 'Mia Brandt');
      expect(find.text(SP.mainPhysioUnknown), findsOneWidget);
    });
  });

  group('Fester Fußknopf', () {
    testWidgets('Liste ab 130 %: „Neuer Patient“ im Scrollinhalt', (
      WidgetTester t,
    ) async {
      final PhysioSession s = await _anna(t, standardFake());
      await pumpPhysio(t, s);
      Finder inScroll() => find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: _button(SP.newPatient),
      );
      expect(_button(SP.newPatient), findsOneWidget);
      expect(inScroll(), findsNothing);
      await pumpPhysio(t, s, textScale: 1.3);
      expect(inScroll(), findsOneWidget);
    });

    testWidgets('Snackbar steht über „Speichern“', (WidgetTester t) async {
      await openPlan(t, await _anna(t, standardFake()), size: Viewports.phone);
      PhysioShellScope.maybeOf(t.element(_button(SP.save)))!.snackbars
          .show(const CuraSnackbarMessage(text: 'Probe'));
      await pumpFrames(t, 6);
      expect(
        t.getRect(find.text('Probe')).bottom,
        lessThanOrEqualTo(t.getRect(_button(SP.save)).top),
      );
    });
  });
}
