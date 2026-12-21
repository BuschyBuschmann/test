// `PainSlider` und `CheckupEntryCard` (Variante Tag), F2-6c1 (Brief E-V3-9,
// Abschnitte 2 und 3.3; UI-L5-1, -2, -5, -9, -39): Bedienung ohne Ziehen,
// Zahl als Text, Semantik, Ziele ab 48 dp, keine Farbskala, Umbruch bei Enge.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/ui/checkup/checkup_entry_card.dart';
import 'package:curaone/ui/components/pain_slider.dart';
import 'package:curaone/ui/components/status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  Widget slider(int? value, ValueChanged<int> on, {FocusNode? node}) => Padding(
    padding: const EdgeInsets.all(16),
    child: PainSlider(value: value, onChanged: on, focusNode: node),
  );

  Future<void> pumpSlider(
    WidgetTester tester, {
    int? start,
    List<int>? log,
    Size size = Viewports.phone,
    double textScale = 1,
    FocusNode? node,
  }) async {
    int? value = start;
    await pumpApp(
      tester,
      StatefulBuilder(
        builder: (BuildContext context, StateSetter set) =>
            SingleChildScrollView(
              child: slider(value, (int v) {
                log?.add(v);
                set(() => value = v);
              }, node: node),
            ),
      ),
      size: size,
      textScale: textScale,
    );
  }

  group('PainSlider', () {
    testWidgets('ohne Wert: „noch nicht gewählt“; + setzt 1, − setzt 0', (
      WidgetTester tester,
    ) async {
      final List<int> log = <int>[];
      await pumpSlider(tester, log: log);
      expect(find.text(S.dcPainNone), findsOneWidget);
      expect(find.text(S.dcPainLow), findsOneWidget);
      expect(find.text(S.dcPainHigh), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(S.dcPainPlus));
      await tester.pumpAndSettle();
      expect(log, <int>[1]);
      expect(find.text(S.dcPainValue(1)), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(S.dcPainMinus));
      await tester.pumpAndSettle();
      expect(log, <int>[1, 0]);
      expect(find.text(S.dcPainValue(0)), findsOneWidget);
    });

    testWidgets('vor der Wahl setzt − auf 0', (WidgetTester tester) async {
      final List<int> log = <int>[];
      await pumpSlider(tester, log: log);
      await tester.tap(find.bySemanticsLabel(S.dcPainMinus));
      await tester.pumpAndSettle();
      expect(log, <int>[0]);
    });

    testWidgets('0 und 10 sind Grenzen; Zahl springt (kein Hochzählen)', (
      WidgetTester tester,
    ) async {
      final List<int> log = <int>[];
      await pumpSlider(tester, start: 10, log: log);
      await tester.tap(find.bySemanticsLabel(S.dcPainPlus));
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      await tester.tap(find.bySemanticsLabel(S.dcPainMinus));
      // Sofort, ohne Zwischenschritt: die Zahl springt.
      await tester.pump();
      expect(find.text(S.dcPainValue(9)), findsOneWidget);
    });

    testWidgets('Tippen auf die Spur setzt den Wert', (
      WidgetTester tester,
    ) async {
      final List<int> log = <int>[];
      await pumpSlider(tester, start: 3, log: log);
      // Ganz links: 0, ganz rechts: 10.
      final Finder track = find.byType(LayoutBuilder).last;
      final Rect r = tester.getRect(track);
      await tester.tapAt(Offset(r.left + 1, r.center.dy));
      await tester.pumpAndSettle();
      expect(log.last, 0);
      await tester.tapAt(Offset(r.right - 1, r.center.dy));
      await tester.pumpAndSettle();
      expect(log.last, 10);
      await tester.tapAt(Offset(r.center.dx, r.center.dy));
      await tester.pumpAndSettle();
      expect(log.last, inInclusiveRange(4, 6));
    });

    testWidgets('Pfeiltasten ±1, Seite hoch/runter ±2 am Griff', (
      WidgetTester tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      final List<int> log = <int>[];
      await pumpSlider(tester, start: 5, log: log, node: node);
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump();
      // Der Wert bleibt im Test fest bei 5; jede Taste rechnet von dort.
      expect(log, <int>[6, 4, 7, 3]);
    });

    testWidgets('Semantik: Slider „Schmerz“ mit Wert, Schritt auf und ab', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<int> log = <int>[];
      await pumpSlider(tester, start: 3, log: log);
      expect(find.bySemanticsLabel(S.dcPainName), findsOneWidget);
      final SemanticsNode node = tester.getSemantics(
        find.bySemanticsLabel(S.dcPainName),
      );
      expect(node.flagsCollection.isSlider, isTrue);
      expect(node.value, S.dcPainValueSpoken(3));
      expect(node.increasedValue, S.dcPainValueSpoken(4));
      expect(node.decreasedValue, S.dcPainValueSpoken(2));
      tester.semantics.increase(find.semantics.byLabel(S.dcPainName));
      await tester.pumpAndSettle();
      expect(log, <int>[4]);
      handle.dispose();
    });

    testWidgets('Ziele ab 48 dp, keine Farbskala (ein Ton), 11 Marken', (
      WidgetTester tester,
    ) async {
      await pumpSlider(tester, start: 4);
      for (final String l in <String>[S.dcPainMinus, S.dcPainPlus]) {
        final Size s = tester.getSize(find.bySemanticsLabel(l));
        expect(s.width, greaterThanOrEqualTo(48));
        expect(s.height, greaterThanOrEqualTo(48));
      }
      final Size track = tester.getSize(find.byType(LayoutBuilder).last);
      expect(track.height, greaterThanOrEqualTo(48));
      // Kein Verlauf irgendwo im Regler.
      final Iterable<Decoration> gradients = find
          .descendant(
            of: find.byType(PainSlider),
            matching: find.byType(DecoratedBox),
          )
          .evaluate()
          .map((Element e) => (e.widget as DecoratedBox).decoration)
          .where((Decoration d) => d is BoxDecoration && d.gradient != null);
      expect(gradients, isEmpty);
    });

    testWidgets('320 dp und 200 %: nichts läuft über, Knöpfe unter der Spur', (
      WidgetTester tester,
    ) async {
      await pumpSlider(tester, start: 7, size: Viewports.small, textScale: 2);
      expect(tester.takeException(), isNull);
      final double minusY = tester
          .getTopLeft(find.bySemanticsLabel(S.dcPainMinus))
          .dy;
      final double trackY = tester
          .getTopLeft(find.byType(LayoutBuilder).last)
          .dy;
      expect(minusY, greaterThan(trackY));
      expect(
        tester.getSize(find.byType(PainSlider)).width,
        lessThanOrEqualTo(320),
      );
    });
  });

  group('CheckupEntryCard Tag (UI-L5-1, -2, -5)', () {
    Future<void> pumpCard(
      WidgetTester tester,
      DailyEntry entry, {
      Size size = Viewports.phone,
      double textScale = 1,
      VoidCallback? onOpen,
      VoidCallback? onSkip,
    }) => pumpApp(
      tester,
      Padding(
        padding: const EdgeInsets.all(16),
        child: CheckupEntryCard.day(
          day: entry,
          onOpen: onOpen ?? () {},
          onSkip: onSkip ?? () {},
        ),
      ),
      size: size,
      textScale: textScale,
    );

    testWidgets('angeboten: Titel, „6 kurze Fragen“, „Heute nicht“, „Los“; '
        'Höhe ab 68 dp', (WidgetTester tester) async {
      int opened = 0;
      int skipped = 0;
      await pumpCard(
        tester,
        const DailyEntry(DailyEntryStatus.offered),
        onOpen: () => opened++,
        onSkip: () => skipped++,
      );
      expect(find.text(S.dcEntryTitle), findsOneWidget);
      expect(find.text(S.checkupCount), findsOneWidget);
      expect(
        tester.getSize(find.byType(CheckupEntryCard)).height,
        greaterThanOrEqualTo(68),
      );
      await tester.tap(find.bySemanticsLabel(S.dcGoLabel));
      await tester.tap(find.bySemanticsLabel(S.dcSkipLabel));
      expect(opened, 1);
      expect(skipped, 1);
      expect(
        tester.getSize(find.bySemanticsLabel(S.dcSkipLabel)).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('begonnen: „Frage 3 von 6“ und „Weiter“', (
      WidgetTester tester,
    ) async {
      await pumpCard(
        tester,
        const DailyEntry(DailyEntryStatus.begun, questionNumber: 3),
      );
      expect(find.text(S.dcEntryProgress(3)), findsOneWidget);
      expect(find.text(S.dcEntryContinue), findsOneWidget);
      expect(find.text(S.checkupGo), findsNothing);
      expect(find.text(S.checkupCount), findsNothing);
      expect(find.text(S.checkupSkip), findsOneWidget);
    });

    testWidgets('gespeichert: Zeile mit Chip, ohne „Los“ und „Heute nicht“; '
        'offline mit Zusatzzeile', (WidgetTester tester) async {
      for (final (DailyEntryStatus s, StatusKind k)
          in <(DailyEntryStatus, StatusKind)>[
            (DailyEntryStatus.sending, StatusKind.sending),
            (DailyEntryStatus.waiting, StatusKind.waiting),
            (DailyEntryStatus.sent, StatusKind.sent),
          ]) {
        await pumpCard(tester, DailyEntry(s));
        expect(find.text(S.checkupDone), findsOneWidget);
        expect(find.text(StatusChip.labelFor(k)), findsOneWidget);
        expect(find.text(S.checkupGo), findsNothing);
        expect(find.text(S.checkupSkip), findsNothing);
        expect(
          find.text(S.dcOfflineLine),
          s == DailyEntryStatus.waiting ? findsOneWidget : findsNothing,
        );
      }
    });

    testWidgets('320 dp und 200 %: „Los“ voll breit über „Heute nicht“', (
      WidgetTester tester,
    ) async {
      await pumpCard(
        tester,
        const DailyEntry(DailyEntryStatus.offered),
        size: Viewports.small,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final Rect go = tester.getRect(find.bySemanticsLabel(S.dcGoLabel));
      final Rect skip = tester.getRect(find.bySemanticsLabel(S.dcSkipLabel));
      expect(go.top, lessThan(skip.top));
      expect(go.height, greaterThanOrEqualTo(48));
      expect(skip.height, greaterThanOrEqualTo(48));
      final Rect card = tester.getRect(find.byType(CheckupEntryCard));
      expect(go.width, greaterThan(card.width - 48));
    });
  });
}
