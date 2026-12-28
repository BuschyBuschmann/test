// Bausteine des Physio-Bereichs (F2-7c1): Symbole, Seitenleiste mit Tastatur,
// Formular-Panel (Handy: Sheet, ab 840 dp: Seitenpanel, Esc, Fokusrückgabe).
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/ui/components/form_panel.dart';
import 'package:curaone/ui/components/side_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  test('Symbole des Physio-Bereichs: Namen eindeutig, nicht in all', () {
    final List<String> names = CuraIcons.physio
        .map((CuraIconData i) => i.name)
        .toList();
    expect(names.toSet().length, names.length);
    for (final CuraIconData i in CuraIcons.physio) {
      expect(CuraIcons.all.contains(i), isFalse);
    }
  });

  testWidgets('SideNav: Pfeil unten bewegt den Fokus, Enter wählt', (
    WidgetTester tester,
  ) async {
    int selected = 0;
    await pumpApp(
      tester,
      StatefulBuilder(
        builder: (BuildContext context, StateSetter set) => SideNav(
          items: <SideNavItem>[
            SideNavItem(
              icon: CuraIcons.users,
              label: 'Eins',
              selectedLabel: 'Eins, aktuell',
            ),
            SideNavItem(
              icon: CuraIcons.user,
              label: 'Zwei',
              selectedLabel: 'Zwei, aktuell',
            ),
          ],
          selectedIndex: selected,
          onSelected: (int i) => set(() => selected = i),
          groupLabel: 'Bereiche',
          brand: 'Marke',
        ),
      ),
      size: const Size(900, 700),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(selected, 0, reason: 'Pfeil bewegt nur den Fokus');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, 1);
  });

  // F2-12: Die Seitenleiste wächst mit der Schrift (240 dp bis 130 %, 280 dp
  // ab 150 %); „Patienten“ bricht auch bei 200 % nicht mitten im Wort um, das
  // Symbol wächst höchstens bis 32 dp.
  for (final (double scale, double width) in <(double, double)>[
    (1.0, 240),
    (1.3, 240),
    (1.5, 280),
    (2.0, 280),
  ]) {
    testWidgets('SideNav bei ${(scale * 100).round()} %: ${width.toInt()} dp, '
        'Wort ungebrochen', (WidgetTester tester) async {
      await pumpApp(
        tester,
        SideNav(
          items: <SideNavItem>[
            SideNavItem(
              icon: CuraIcons.users,
              label: 'Patienten',
              selectedLabel: 'Patienten, aktuell',
            ),
            SideNavItem(
              icon: CuraIcons.user,
              label: 'Übungen',
              selectedLabel: 'Übungen, aktuell',
            ),
          ],
          selectedIndex: 0,
          onSelected: (int _) {},
          groupLabel: 'Bereiche',
          brand: 'Marke',
        ),
        size: const Size(1024, 768),
        textScale: scale,
      );
      expect(tester.getSize(find.byType(SideNav)).width, width);
      for (final String word in <String>['Patienten', 'Übungen']) {
        final RenderParagraph p = tester.renderObject<RenderParagraph>(
          find.text(word),
        );
        expect(
          p.size.height,
          lessThan(1.5 * p.getMaxIntrinsicHeight(double.infinity)),
          reason: '$word bricht bei ${(scale * 100).round()} % um',
        );
      }
      final Size icon = tester.getSize(
        find
            .descendant(
              of: find.byType(SideNav),
              matching: find.byWidgetPredicate(
                (Widget w) => w is CustomPaint && w.painter != null,
              ),
            )
            .first,
      );
      expect(icon.width, lessThanOrEqualTo(32));
    });
  }

  for (final (Size size, bool side) in <(Size, bool)>[
    (const Size(390, 800), false),
    (const Size(900, 800), true),
  ]) {
    testWidgets('FormPanel bei ${size.width.toInt()} dp, Esc schließt', (
      WidgetTester tester,
    ) async {
      final FocusNode trigger = FocusNode();
      addTearDown(trigger.dispose);
      await pumpApp(
        tester,
        Builder(
          builder: (BuildContext context) => TextButton(
            focusNode: trigger,
            onPressed: () => showFormPanel<void>(
              context: context,
              title: 'Titel',
              trigger: trigger,
              bodyBuilder: (BuildContext c) => const Text('Inhalt'),
            ),
            child: const Text('Öffnen'),
          ),
        ),
        size: size,
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Inhalt'), findsOneWidget);
      if (side) {
        expect(
          tester.getTopRight(find.text('Titel')).dx,
          lessThanOrEqualTo(900),
        );
        expect(formPanelIsSide(tester.element(find.text('Inhalt'))), isTrue);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Inhalt'), findsNothing);
      expect(trigger.hasFocus, isTrue);
    });
  }
}
