// „Neuer Patient“ und Zugangsanzeige (F2-7c2): Formular, Zustände, Rennen,
// QR-Code mit Maßen, Teilen mit Rückfall „Link kopieren“, abgelaufener Code und
// Neuladen der Liste (M8). Nur Daten aus `PhysioFakeBackend.standard`.
import 'dart:async';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/logic/display_settings.dart' show ThemeChoice;
import 'package:curaone/main_physio.dart';
import 'package:curaone/physio/invite/access_screen.dart';
import 'package:curaone/physio/invite/invite_sharing.dart';
import 'package:curaone/physio/invite/new_patient_page.dart';
import 'package:curaone/physio/shell/physio_home.dart';
import 'package:curaone/physio/state/new_patient_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/physio/state/physio_theme_controller.dart';
import 'package:curaone/theme/cura_component_metrics.dart';
import 'package:curaone/ui/components/access_tile.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../support/pump_app.dart';
import 'physio_test_support.dart';

const String _base = 'https://app.example/i';

class _FakeSharer extends InviteSharer {
  _FakeSharer({this.canShare = true, this.fails = false});

  @override
  final bool canShare;
  final bool fails;
  final List<String> shared = <String>[];

  @override
  Future<void> share(String text, {Rect? origin}) async {
    if (fails) throw StateError('kein System-Teilen');
    shared.add(text);
  }
}

Future<void> pumpFrames(WidgetTester tester, [int n = 12]) async {
  for (int i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> pumpApp2(
  WidgetTester tester,
  PhysioSession session,
  WidgetBuilder page, {
  Size size = Viewports.phone,
  double textScale = 1,
  PhysioThemeController? theme,
}) async {
  setViewport(tester, size);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    PhysioEntryApp(
      session: session,
      theme: theme ?? PhysioThemeController(),
      home: (BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Builder(builder: page),
      ),
    ),
  );
  await pumpFrames(tester);
}

Future<PhysioSession> _session(
  WidgetTester tester,
  PhysioFakeBackend fake,
) async => (await tester.runAsync(
  () => signedInSession(fake, inviteLinkBase: _base),
))!;

/// Seite „Neuer Patient“ allein (ohne Shell und Liste).
Future<void> pumpPage(
  WidgetTester tester,
  PhysioSession s, {
  InviteSharer? sharer,
  Size size = Viewports.phone,
  double textScale = 1,
}) => pumpApp2(
  tester,
  s,
  (BuildContext context) =>
      NewPatientPage(sharer: sharer ?? _FakeSharer(), newId: () => 'fresh-id'),
  size: size,
  textScale: textScale,
);

Future<void> typeInto(WidgetTester tester, int index, String text) async {
  await tester.enterText(find.byType(EditableText).at(index), text);
  await tester.pump();
}

Finder button(String label) => find.widgetWithText(PrimaryButton, label);

List<MethodCall> _mockClipboard(WidgetTester tester) {
  final List<MethodCall> calls = <MethodCall>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      calls.add(call);
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return calls;
}

String _clipboardText(List<MethodCall> calls) =>
    (calls
                .lastWhere((MethodCall c) => c.method == 'Clipboard.setData')
                .arguments
            as Map<Object?, Object?>)['text']!
        as String;

void main() {
  group('Formular', () {
    testWidgets('leer: Anlegen gesperrt, Hinweis nennt die Pflichtangaben', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPage(tester, s);
      expect(find.text(SP.newPatientHint), findsOneWidget);
      final CuraPressableProbe probe = CuraPressableProbe(tester);
      expect(probe.disabled(SP.create), isTrue);
      // Nachname und Bezugsdatum stehen nicht im Hauptweg.
      expect(find.text(SP.lastNameLabel), findsNothing);
      expect(find.text(SP.moreDetails), findsOneWidget);
      // Genau zwei Textfelder.
      expect(find.byType(EditableText), findsNWidgets(2));
    });

    testWidgets('Enter bei ungültiger Eingabe nennt das fehlende Feld', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPage(tester, s);
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, '');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text(SP.injuryOrTemplateRequired), findsOneWidget);
      expect(find.text(SP.firstNameRequired), findsNothing);
      await typeInto(tester, 0, '   ');
      await typeInto(tester, 1, 'Knie');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text(SP.firstNameRequired), findsOneWidget);
    });

    testWidgets('Vorlage füllt die Verletzung und erlaubt Anlegen', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpPage(tester, s);
      await typeInto(tester, 0, 'Paula');
      await tester.tap(find.text(SP.templateLabel));
      await pumpFrames(tester, 8);
      expect(find.text(SP.templateWithout), findsOneWidget);
      expect(find.text(SP.templateEmptyPlan), findsOneWidget);
      expect(find.text(SP.templateGroupExamples), findsOneWidget);
      expect(find.text(SP.exampleChip), findsWidgets);
      await tester.tap(find.text('Kreuzband Basis'));
      await pumpFrames(tester, 8);
      expect(find.text(SP.injuryFromTemplate), findsOneWidget);
      final TextField injury = tester.widget<TextField>(
        find.byType(TextField).at(1),
      );
      expect(injury.controller!.text, 'Kreuzband');
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 8);
      expect(fake.calls['createPatient'], 1);
      expect(find.byType(QrImageView), findsOneWidget);
    });

    testWidgets('Mehr Angaben: Nachname und Bezugsdatum gehen mit', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpPage(tester, s);
      await tester.tap(find.text(SP.moreDetails));
      await pumpFrames(tester, 3);
      expect(find.text(SP.lastNameLabel), findsOneWidget);
      expect(find.text(SP.referenceDateLabel), findsOneWidget);
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Knie');
      await typeInto(tester, 2, 'Wolf');
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 8);
      expect(fake.patients['fresh-id']!.lastName, 'Wolf');
    });

    testWidgets('320 dp und 200 %: nichts läuft über, Knopf erreichbar', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPage(tester, s, size: Viewports.small, textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(SP.moreDetails));
      await pumpFrames(tester, 3);
      await tester.ensureVisible(find.text(SP.create));
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.widgetWithText(PrimaryButton, SP.create)).height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  group('Anlegen: Zustände und Rennen', () {
    testWidgets('ein Tipp bis zum QR-Code, zwei Pflichtangaben', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpPage(tester, s);
      expect(find.byType(EditableText), findsNWidgets(2));
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Kreuzband');
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 8);
      expect(find.text(SP.accessFor('Paula')), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(fake.calls['createPatient'], 1);
    });

    testWidgets('Doppeltipp ruft nur einmal auf, Knopf zeigt „Wird angelegt“', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpPage(tester, s);
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Kreuzband');
      final Completer<void> gate = fake.hold('createPatient');
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 2);
      expect(find.bySemanticsLabel(RegExp(SP.creating)), findsWidgets);
      await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
      await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
      await pumpFrames(tester, 2);
      // Felder sind schreibgeschützt.
      expect(
        tester.widget<TextField>(find.byType(TextField).first).readOnly,
        isTrue,
      );
      gate.complete();
      await pumpFrames(tester, 8);
      expect(fake.calls['createPatient'], 1);
      expect(find.byType(QrImageView), findsOneWidget);
    });

    testWidgets('verspätete Antwort nach Abmelden wird verworfen', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpPage(tester, s);
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Kreuzband');
      final Completer<void> gate = fake.hold('createPatient');
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 2);
      await tester.runAsync(s.signOut);
      await pumpFrames(tester, 2);
      gate.complete();
      await pumpFrames(tester, 8);
      expect(find.byType(QrImageView), findsNothing);
      expect(find.textContaining(SP.accessFor('Paula')), findsNothing);
      // Das Formular ist leer und bereit für den nächsten Patienten.
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
    });

    testWidgets('Fehler: Eingaben bleiben, „Nochmal versuchen“ gelingt', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpPage(tester, s);
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Kreuzband');
      fake.failNext('createPatient', PhysioFakeBackend.offline);
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 8);
      expect(find.text(SP.offlineTitle), findsOneWidget);
      expect(find.text(SP.inputsKept), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'Paula',
      );
      expect(find.byType(QrImageView), findsNothing);
      await tester.tap(find.widgetWithText(SecondaryButton, SP.retry));
      await pumpFrames(tester, 8);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(fake.calls['createPatient'], 2);
      expect(
        fake.patients.keys.where((String k) => k == 'fresh-id'),
        hasLength(1),
      );
    });

    testWidgets('Serverfehler: eigener Titel, kein „Keine Verbindung“', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpPage(tester, s);
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Kreuzband');
      fake.failNext('createPatient', PhysioFakeBackend.timeout);
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 8);
      expect(find.text(SP.newPatientFailed), findsOneWidget);
      expect(find.text(SP.offlineTitle), findsNothing);
    });
  });

  group('Zugangsanzeige', () {
    Future<PhysioSession> created(
      WidgetTester tester, {
      InviteSharer? sharer,
      Size size = Viewports.phone,
      double textScale = 1,
    }) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPage(
        tester,
        s,
        sharer: sharer,
        size: size,
        textScale: textScale,
      );
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Kreuzband');
      await tester.ensureVisible(button(SP.create));
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 8);
      return s;
    }

    testWidgets('QR 264 dp weiß, Code >= 200 dp mit Ruhezone, Text, Link', (
      WidgetTester tester,
    ) async {
      await created(tester);
      expect(find.text(SP.accessIntro('Paula')), findsOneWidget);
      final Size tile = tester.getSize(find.byType(AccessTile));
      expect(tile, const Size(264, 264));
      final QrImageView qr = tester.widget<QrImageView>(
        find.byType(QrImageView),
      );
      expect(qr.size, greaterThanOrEqualTo(CuraPhysioDim.qrMinSize));
      final Size drawn = tester.getSize(find.byType(QrImageView));
      // Ruhezone: mindestens vier Module je Seite (Link wie im Code).
      final String link = tester
          .widget<SelectableText>(
            find.byWidgetPredicate(
              (Widget w) =>
                  w is SelectableText &&
                  (w.data ?? '').startsWith('$_base/?einladung='),
            ),
          )
          .data!;
      final int modules = QrCode.fromData(
        data: link,
        errorCorrectLevel: QrErrorCorrectLevel.M,
      ).moduleCount;
      final double module = drawn.width / modules;
      expect(
        (tile.width - drawn.width) / 2,
        greaterThanOrEqualTo(4 * module - 0.01),
      );
      expect(drawn.width, greaterThanOrEqualTo(CuraPhysioDim.qrMinSize));
      expect(qr.backgroundColor, const Color(0xFFFFFFFF));
      expect(find.text(SP.codeLabel), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'^[0-9A-Z]{5}-[0-9A-Z]{5}$')),
        findsOneWidget,
      );
      expect(find.textContaining('$_base/?einladung='), findsOneWidget);
      expect(find.textContaining('Gültig bis'), findsOneWidget);
      expect(find.text(SP.codeShownOnce), findsOneWidget);
      // Der QR-Code trägt eine Beschriftung ohne Code und Link.
      expect(find.bySemanticsLabel(SP.qrLabel('Paula')), findsWidgets);
    });

    testWidgets('Code wird buchstabenweise vorgelesen', (
      WidgetTester tester,
    ) async {
      expect(SP.codeSpoken('K7M2Q-9XH4T'), 'K 7 M 2 Q Strich 9 X H 4 T');
    });

    testWidgets('Teilen schickt den Link allein im Satz, Kopieren geht auch', (
      WidgetTester tester,
    ) async {
      final List<MethodCall> clip = _mockClipboard(tester);
      final _FakeSharer sharer = _FakeSharer();
      await created(tester, sharer: sharer);
      await tester.tap(find.text(SP.share));
      await pumpFrames(tester, 3);
      expect(sharer.shared, hasLength(1));
      expect(sharer.shared.single, startsWith('Dein Zugang zu CuraOne: '));
      expect(sharer.shared.single, contains('$_base/?einladung='));
      await tester.tap(find.text(SP.copyLink));
      await pumpFrames(tester, 3);
      expect(_clipboardText(clip), startsWith('$_base/?einladung='));
    });

    testWidgets('System-Teilen scheitert: Rückfall auf Link kopieren', (
      WidgetTester tester,
    ) async {
      final List<MethodCall> clip = _mockClipboard(tester);
      await created(tester, sharer: _FakeSharer(fails: true));
      await tester.tap(find.text(SP.share));
      await pumpFrames(tester, 3);
      expect(_clipboardText(clip), startsWith('$_base/?einladung='));
    });

    testWidgets('ohne Teilen (Web): „Link kopieren“ ist die Hauptaktion', (
      WidgetTester tester,
    ) async {
      final List<MethodCall> clip = _mockClipboard(tester);
      await created(tester, sharer: _FakeSharer(canShare: false));
      expect(find.text(SP.share), findsNothing);
      expect(button(SP.copyLink), findsOneWidget);
      await tester.tap(button(SP.copyLink));
      await pumpFrames(tester, 3);
      expect(_clipboardText(clip), startsWith('$_base/?einladung='));
    });

    testWidgets('320 dp, 200 %: Kachel bleibt 264 dp, nichts läuft über', (
      WidgetTester tester,
    ) async {
      await created(tester, size: Viewports.small, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(AccessTile)), const Size(264, 264));
      await tester.ensureVisible(find.text(SP.done));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Kachel bleibt weiß im Dunkel und mit Hohem Kontrast', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      final PhysioThemeController theme = PhysioThemeController();
      await theme.set(ThemeChoice.dark);
      await pumpApp2(
        tester,
        s,
        (BuildContext context) => AccessScreen(
          initial: AccessCode(
            patientId: 'p',
            firstName: 'Paula',
            code: 'K7M2Q-9XH4T',
            expiresAt: kNow.add(const Duration(days: 3)),
            link: '$_base/?einladung=K7M2Q-9XH4T',
          ),
          title: SP.accessFor('Paula'),
          onDone: () {},
          sharer: _FakeSharer(),
        ),
        theme: theme,
      );
      final QrImageView qr = tester.widget<QrImageView>(
        find.byType(QrImageView),
      );
      expect(qr.backgroundColor, const Color(0xFFFFFFFF));
      expect(qr.eyeStyle.color, const Color(0xFF000000));
    });

    testWidgets(
      'abgelaufen: kein QR, „Neuen Code erzeugen“ liefert neuen Code',
      (WidgetTester tester) async {
        final PhysioSession s = await _session(tester, standardFake());
        int calls = 0;
        AccessCode make(DateTime exp, String code) => AccessCode(
          patientId: 'p',
          firstName: 'Paula',
          code: code,
          expiresAt: exp,
          link: '$_base/?einladung=$code',
        );
        await pumpApp2(
          tester,
          s,
          (BuildContext context) => AccessScreen(
            initial: make(
              kNow.subtract(const Duration(days: 1)),
              'AAAAA-AAAAA',
            ),
            title: SP.newCodeFor('Paula'),
            onDone: () {},
            sharer: _FakeSharer(),
            onRegenerate: () async {
              calls++;
              return calls == 1
                  ? null
                  : make(kNow.add(const Duration(days: 14)), 'BBBBB-BBBBB');
            },
          ),
        );
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text(SP.statusCodeExpired), findsOneWidget);
        expect(find.text('AAAAA-AAAAA'), findsNothing);
        // Erst ein Fehler, dann „Nochmal versuchen“.
        await tester.tap(button(SP.regenerate));
        await pumpFrames(tester, 4);
        expect(find.text(SP.regenerateFailed), findsOneWidget);
        await tester.tap(button(SP.retry));
        await pumpFrames(tester, 4);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(find.text('BBBBB-BBBBB'), findsOneWidget);
        expect(calls, 2);
      },
    );
  });

  group('Mit Shell und Liste', () {
    Future<(PhysioFakeBackend, PhysioSession)> open(
      WidgetTester tester, {
      Size size = Viewports.phone,
    }) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpApp2(
        tester,
        s,
        (BuildContext context) => const PhysioHome(),
        size: size,
      );
      await tester.tap(find.widgetWithText(PrimaryButton, SP.newPatient));
      await pumpFrames(tester, 8);
      return (fake, s);
    }

    testWidgets('Anlegen lädt die Liste neu, Fertig zeigt den Patienten', (
      WidgetTester tester,
    ) async {
      final (PhysioFakeBackend fake, PhysioSession _) = await open(tester);
      expect(find.text(SP.newPatientTitle), findsWidgets);
      final int before = fake.calls['loadPatientList'] ?? 0;
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Kreuzband');
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 8);
      expect(
        fake.calls['loadPatientList'],
        greaterThan(before),
        reason: 'Liste nach dem Anlegen neu geladen (M8)',
      );
      await tester.tap(find.text(SP.done));
      await pumpFrames(tester, 8);
      expect(find.textContaining('Paula'), findsWidgets);
      expect(find.text(SP.listTitle), findsWidgets);
    });

    testWidgets('Neuer Code der Patientenseite zeigt dieselbe Anzeige', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpApp2(tester, s, (BuildContext context) => const PhysioHome());
      await tester.tap(find.textContaining('Lea'));
      await pumpFrames(tester, 6);
      await tester.tap(find.text(SP.regenerate));
      await pumpFrames(tester, 4);
      await tester.tap(find.text(SP.regenerate).last);
      await pumpFrames(tester, 8);
      expect(find.text(SP.newCodeFor('Lea')), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text(SP.share), findsOneWidget);
      expect(find.text(SP.copyLink), findsOneWidget);
      await tester.tap(find.text(SP.done));
      await pumpFrames(tester, 8);
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text(SP.regenerate), findsOneWidget);
    });

    testWidgets('Zurück während des Speicherns ist gesperrt', (
      WidgetTester tester,
    ) async {
      final (PhysioFakeBackend fake, PhysioSession _) = await open(tester);
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Kreuzband');
      final Completer<void> gate = fake.hold('createPatient');
      await tester.tap(button(SP.create));
      await pumpFrames(tester, 2);
      await tester.binding.handlePopRoute();
      await pumpFrames(tester, 4);
      expect(find.text(SP.newPatientTitle), findsWidgets);
      gate.complete();
      await pumpFrames(tester, 8);
      expect(find.byType(QrImageView), findsOneWidget);
    });

    testWidgets('Rechner: Formular 480 dp links, Seitenleiste bleibt', (
      WidgetTester tester,
    ) async {
      await open(tester, size: const Size(1280, 800));
      final Size card = tester.getSize(
        find
            .ancestor(
              of: find.byType(EditableText).first,
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(card.width, lessThanOrEqualTo(480));
      expect(find.text(SP.navPatients), findsWidgets);
      await typeInto(tester, 0, 'Paula');
      await typeInto(tester, 1, 'Kreuzband');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await pumpFrames(tester, 8);
      expect(find.byType(QrImageView), findsOneWidget);
    });
  });
}

/// Hilfe: ist der Knopf mit diesem Label deaktiviert?
class CuraPressableProbe {
  CuraPressableProbe(this.tester);
  final WidgetTester tester;

  bool disabled(String label) =>
      tester.widget<PrimaryButton>(button(label)).onPressed == null;
}
