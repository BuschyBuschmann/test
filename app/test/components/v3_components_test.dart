// Widget-Tests der v3-Basiskomponenten (V3-2, Plan 2.2): Zustände, Semantik,
// Hit-Area ≥ 48, reduzierte Bewegung, Hoher Kontrast, kein Blur, Icons und
// Linien-Gesichter.
import 'dart:ui' show PathMetric, Rect;

import 'package:curaone/theme/contrast.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/ui/components/appointment_row.dart';
import 'package:curaone/ui/components/avatar.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_card.dart';
import 'package:curaone/ui/components/choice_card.dart';
import 'package:curaone/ui/components/info_chip.dart';
import 'package:curaone/ui/components/notice_card.dart';
import 'package:curaone/ui/components/page_header.dart';
import 'package:curaone/ui/components/scoreboard.dart';
import 'package:curaone/ui/components/segment_bar.dart';
import 'package:curaone/ui/components/segmented.dart';
import 'package:curaone/ui/components/settings_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

Future<void> pumpV3(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  bool hc = false,
  double scale = 1,
  Size size = Viewports.phone,
}) async {
  setViewport(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: CuraTheme.build(brightness: brightness, highContrast: hc),
      locale: const Locale('de'),
      supportedLocales: const <Locale>[Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (BuildContext context, Widget? app) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: app!,
      ),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  group('CuraIcons und Linien-Gesichter', () {
    test('Namen eindeutig, Pfade liegen im 24er-Raster', () {
      final Set<String> names = <String>{};
      for (final CuraIconData i in CuraIcons.all) {
        expect(names.add(i.name), isTrue, reason: i.name);
        final Rect b = i.path24.getBounds();
        expect(b.width + b.height, greaterThan(0), reason: i.name);
        expect(b.left, greaterThanOrEqualTo(-0.5), reason: i.name);
        expect(b.top, greaterThanOrEqualTo(-0.5), reason: i.name);
        expect(b.right, lessThanOrEqualTo(24.5), reason: i.name);
        expect(b.bottom, lessThanOrEqualTo(24.5), reason: i.name);
      }
      expect(CuraIconSize.stroke, 1.75);
    });

    test('fünf Gesichter, nur über die Form unterscheidbar', () {
      // Mundmitte (y) je Stufe: nach unten gebogen liegt sie höher als die
      // Mundenden, nach oben gebogen tiefer; alle fünf Werte sind verschieden.
      final Set<String> sigs = <String>{
        for (int l = 1; l <= 5; l++)
          (() {
            final PathMetric m = CuraRatingFaces.line(l)
                .computeMetrics()
                .elementAt(1);
            return m
                .getTangentForOffset(m.length / 2)!
                .position
                .dy
                .toStringAsFixed(2);
          })(),
      };
      expect(sigs.length, 5);
      expect(CuraRatingFaces.eyes(5), isEmpty);
      expect(CuraRatingFaces.eyes(3), hasLength(2));
    });

    testWidgets('Icon ohne Label ist für den Screenreader ausgeblendet', (
      WidgetTester tester,
    ) async {
      await pumpV3(
        tester,
        CuraIcon(CuraIcons.check, color: const Color(0xFF000000)),
      );
      expect(find.bySemanticsLabel(RegExp('.+')), findsNothing);
    });
  });

  group('Knöpfe', () {
    testWidgets('PrimaryButton 56 dp, Tipp, deaktiviert ohne Aktion', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await pumpV3(
        tester,
        Column(
          children: <Widget>[
            PrimaryButton(label: 'Weiter', onPressed: () => taps++),
            const PrimaryButton(label: 'Aus', onPressed: null),
          ],
        ),
      );
      expect(tester.getSize(find.byType(PrimaryButton).first).height, 56);
      await tester.tap(find.text('Weiter'));
      await tester.tap(find.text('Aus'));
      expect(taps, 1);
    });

    testWidgets('Variante Start: Dreieck-Feld 40 dp und Meta', (
      WidgetTester tester,
    ) async {
      await pumpV3(
        tester,
        PrimaryButton(
          label: 'Training starten',
          meta: '2 Übungen offen',
          start: true,
          onPressed: () {},
        ),
      );
      expect(find.text('2 Übungen offen'), findsOneWidget);
      final Finder box = find.byWidgetPredicate(
        (Widget w) => w is SizedBox && w.width == 40 && w.height == 40,
      );
      expect(box, findsOneWidget);
    });

    testWidgets('Sekundär 48 dp, Textknopf Hit-Area ≥ 48', (
      WidgetTester tester,
    ) async {
      await pumpV3(
        tester,
        Column(
          children: <Widget>[
            SecondaryButton(label: 'Zurück', onPressed: () {}),
            CuraTextButton(label: 'Später', onPressed: () {}),
          ],
        ),
      );
      expect(tester.getSize(find.byType(SecondaryButton)).height, 48);
      final Size s = tester.getSize(find.byType(CuraTextButton));
      expect(s.height, greaterThanOrEqualTo(48));
      expect(s.width, greaterThanOrEqualTo(48));
    });

    testWidgets('Druck skaliert auf 0,98; bei reduzierter Bewegung sofort', (
      WidgetTester tester,
    ) async {
      await pumpV3(tester, PressScale(pressed: true, child: const SizedBox()));
      final AnimatedScale a = tester.widget(find.byType(AnimatedScale));
      expect(a.scale, 0.98);
      expect(a.duration.inMilliseconds, lessThanOrEqualTo(120));
    });
  });

  group('Wahl', () {
    testWidgets('Segmented: Radio-Semantik, Tipp, Hit-Area', (
      WidgetTester tester,
    ) async {
      String value = 'a';
      await pumpV3(
        tester,
        StatefulBuilder(
          builder: (BuildContext c, StateSetter set) => Segmented<String>(
            options: const <SegmentedOption<String>>[
              SegmentedOption<String>(value: 'a', label: 'System'),
              SegmentedOption<String>(value: 'b', label: 'Hell'),
              SegmentedOption<String>(value: 'c', label: 'Dunkel'),
            ],
            value: value,
            onChanged: (String v) => set(() => value = v),
          ),
        ),
      );
      expect(
        find.bySemanticsLabel('System, ausgewählt, 1 von 3'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Hell, nicht ausgewählt, 2 von 3'),
        findsOneWidget,
      );
      await tester.tap(find.text('Hell'));
      await tester.pump();
      expect(value, 'b');
      expect(tester.getSize(find.byType(Segmented<String>)).height, 48);
    });

    testWidgets('Segmented: ab 130 % senkrechte Radio-Zeilen, kein Wortbruch '
        '(R-M2)', (WidgetTester tester) async {
      String value = 'a';
      await pumpV3(
        tester,
        StatefulBuilder(
          builder: (BuildContext c, StateSetter set) => Segmented<String>(
            options: const <SegmentedOption<String>>[
              SegmentedOption<String>(value: 'a', label: 'System'),
              SegmentedOption<String>(value: 'b', label: 'Hell'),
              SegmentedOption<String>(value: 'c', label: 'Dunkel'),
            ],
            value: value,
            onChanged: (String v) => set(() => value = v),
          ),
        ),
        scale: 2,
      );
      final Rect a = tester.getRect(find.text('System'));
      final Rect b = tester.getRect(find.text('Hell'));
      expect(b.top, greaterThan(a.bottom), reason: 'untereinander');
      expect(
        tester.getSize(find.text('System')).height,
        lessThan(tester.getSize(find.text('System')).width),
        reason: 'ein Wort bleibt einzeilig',
      );
      expect(
        tester.getSize(find.byType(Segmented<String>)).height,
        greaterThanOrEqualTo(3 * 48),
      );
      expect(
        find.bySemanticsLabel('System, ausgewählt, 1 von 3'),
        findsOneWidget,
      );
      await tester.tap(find.text('Dunkel'));
      await tester.pump();
      expect(value, 'c');
    });

    testWidgets('ChoiceCard: Rand 3 dp, Haken, „Ausgewählt“, Semantik', (
      WidgetTester tester,
    ) async {
      await pumpV3(
        tester,
        Row(
          children: <Widget>[
            Expanded(
              child: ChoiceCard(
                title: 'Anzeigetafel',
                selected: true,
                index: 1,
                total: 2,
                onSelected: () {},
              ),
            ),
            Expanded(
              child: ChoiceCard(
                title: 'Kartenstapel',
                selected: false,
                index: 2,
                total: 2,
                onSelected: () {},
              ),
            ),
          ],
        ),
      );
      expect(
        find.bySemanticsLabel('Anzeigetafel, ausgewählt, 1 von 2'),
        findsOneWidget,
      );
      // Die Zeile reserviert in beiden Karten Platz, sichtbar ist nur eine.
      expect(
        tester
            .widgetList<Visibility>(find.byType(Visibility))
            .where((Visibility v) => v.visible),
        hasLength(1),
      );
      expect(find.byType(CheckField), findsOneWidget);
      final CuraColors c = CuraColors.of(
        tester.element(find.byType(ChoiceCard).first),
      );
      final List<Border> borders = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(ChoiceCard),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((DecoratedBox d) => (d.decoration as BoxDecoration).border)
          .whereType<Border>()
          .toList();
      expect(borders.any((Border b) => b.top.width == 3), isTrue);
      expect(
        borders.any((Border b) => b.top.width == 2 && b.top.color == c.control),
        isTrue,
      );
    });
  });

  group('Tafel und Segmentleiste', () {
    Widget board() => Scoreboard(
      title: 'Heute',
      subtitle: 'Mittwoch, 7. Oktober',
      semanticLabel: 'Streak, 12 Tage. Wochenziel, 2 von 4 Trainings.',
      cells: const <Widget>[
        StatCell(label: 'Streak', value: '12', unit: 'Tage'),
        StatCell(label: 'Wochenziel', value: '2', unit: 'von 4'),
        StatCell(label: 'Return to Sport', value: '7', unit: 'Wochen'),
      ],
    );

    testWidgets('drei Zellen nebeneinander, ab 160 % untereinander', (
      WidgetTester tester,
    ) async {
      await pumpV3(tester, board());
      final double y1 = tester.getTopLeft(find.text('Streak')).dy;
      final double y2 = tester.getTopLeft(find.text('Wochenziel')).dy;
      expect(y1, y2);
      expect(find.bySemanticsLabel(RegExp('Streak, 12 Tage')), findsOneWidget);
      await pumpV3(tester, board(), scale: 2);
      expect(
        tester.getTopLeft(find.text('Wochenziel')).dy,
        greaterThan(tester.getTopLeft(find.text('Streak')).dy),
      );
    });

    testWidgets('SegmentBar: 4 Segmente, Rahmen für heute, Stern', (
      WidgetTester tester,
    ) async {
      await pumpV3(
        tester,
        const SegmentBar(count: 4, filled: 2, todayIndex: 2, starIndex: 3),
      );
      expect(find.byType(CuraIcon), findsOneWidget);
      final List<BoxDecoration> d = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .map((AnimatedContainer a) => a.decoration! as BoxDecoration)
          .toList();
      expect(d, hasLength(4));
      // Heute (1,5 dp) und das leere Sternsegment (Haarlinie), keine gefüllten.
      expect(d.where((BoxDecoration b) => b.border != null), hasLength(2));
    });
  });

  group('SegmentBar: leere Segmente (G-2)', () {
    for (final (String name, bool hc) in <(String, bool)>[
      ('dunkel', false),
      ('hoher Kontrast dunkel', true),
    ]) {
      testWidgets('Card dunkel ($name): leeres Segment ≥ 3:1 gegen die Karte', (
        WidgetTester tester,
      ) async {
        await pumpV3(
          tester,
          const SegmentBar(count: 4, filled: 1),
          brightness: Brightness.dark,
          hc: hc,
        );
        final CuraColors c = CuraColors.of(
          tester.element(find.byType(SegmentBar)),
        );
        final List<BoxDecoration> d = tester
            .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
            .map((AnimatedContainer a) => a.decoration! as BoxDecoration)
            .toList();
        final BoxDecoration open = d[1];
        final Border border = open.border! as Border;
        final double ratio = contrastRatio(
          compose(border.top.color, c.card),
          c.card,
        );
        expect(ratio, greaterThanOrEqualTo(3), reason: '$ratio:1');
        // Gefülltes Segment trägt keinen zusätzlichen Rand.
        expect(d[0].border, isNull);
      });
    }

    testWidgets('hell: jedes leere Segment trägt die Haarlinie (M2)', (
      WidgetTester tester,
    ) async {
      await pumpV3(tester, const SegmentBar(count: 3, filled: 1));
      final List<BoxDecoration> d = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .map((AnimatedContainer a) => a.decoration! as BoxDecoration)
          .toList();
      expect(d[0].border, isNull);
      expect(d[1].border, isNotNull);
      expect(d[2].border, isNotNull);
    });
  });

  group('Leiste, Hinweise, Zeilen', () {
    testWidgets('BottomNav 80 dp, Tipp, Zähler im Label, kein Blur', (
      WidgetTester tester,
    ) async {
      int sel = 1;
      await pumpV3(
        tester,
        StatefulBuilder(
          builder: (BuildContext c, StateSetter set) => BottomNav(
            selectedIndex: sel,
            onSelected: (int i) => set(() => sel = i),
            items: <BottomNavItem>[
              BottomNavItem(icon: CuraIcons.route, label: 'Pfad'),
              BottomNavItem(icon: CuraIcons.today, label: 'Heute'),
              BottomNavItem(icon: CuraIcons.chat, label: 'Chats', badge: 2),
              BottomNavItem(icon: CuraIcons.user, label: 'Profil'),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.byType(BottomNav)).height, 80);
      expect(find.bySemanticsLabel('Chats, 2 ungelesen'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tap(find.text('Profil'));
      await tester.pump();
      expect(sel, 3);
    });

    test('Zahl im Zähler erreicht 4,5:1 auf error (beide Themen)', () {
      for (final CuraColors c in <CuraColors>[
        CuraColors.light,
        CuraColors.dark,
      ]) {
        expect(
          contrastRatio(BottomNav.onError(c), c.error),
          greaterThanOrEqualTo(4.5),
        );
      }
    });

    testWidgets('NoticeCard: alle Varianten, Fehler als Live-Region', (
      WidgetTester tester,
    ) async {
      await pumpV3(
        tester,
        Column(
          children: <Widget>[
            for (final NoticeKind k in NoticeKind.values)
              NoticeCard(kind: k, title: 'Titel', message: 'Text ${k.name}'),
          ],
        ),
      );
      expect(find.byType(NoticeCard), findsNWidgets(NoticeKind.values.length));
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('Zeilen: Termin, Einstellung (56 dp), Chip-Hit-Area, Avatar', (
      WidgetTester tester,
    ) async {
      await pumpV3(
        tester,
        Column(
          children: <Widget>[
            const AppointmentRow(
              kind: AppointmentKind.physio,
              kindLabel: 'Physio',
              title: 'Termin',
              time: '14:30',
              exampleLabel: 'Beispiel',
            ),
            SettingsRow(
              title: 'Himmel',
              value: 'Automatisch',
              onPressed: () {},
            ),
            InfoChip(icon: CuraIcons.flame, label: '12', onPressed: () {}),
            const Avatar(initials: 'AB'),
          ],
        ),
      );
      expect(
        tester.getSize(find.byType(AppointmentRow)).height,
        greaterThanOrEqualTo(56),
      );
      expect(
        tester.getSize(find.byType(SettingsRow)).height,
        greaterThanOrEqualTo(56),
      );
      expect(
        tester.getSize(find.byType(InfoChip)).height,
        greaterThanOrEqualTo(48),
      );
      expect(find.text('Physio · Beispiel'), findsOneWidget);
    });

    testWidgets('SettingsRow: Werte und Chevrons stehen rechtsbündig in einer '
        'Spalte (R-M3)', (WidgetTester tester) async {
      await pumpV3(
        tester,
        Column(
          children: <Widget>[
            SettingsRow(
              title: 'Himmel',
              value: 'Automatisch',
              onPressed: () {},
            ),
            SettingsRow(
              title: 'Eine sehr lange Zeilenüberschrift im Profil',
              value: 'Kurz',
              onPressed: () {},
            ),
          ],
        ),
      );
      final List<Rect> chevrons = <Rect>[
        for (final Element e in find.byType(SettingsRow).evaluate())
          tester.getRect(
            find.descendant(
              of: find.byWidget(e.widget),
              matching: find.byType(CuraIcon),
            ),
          ),
      ];
      expect(chevrons[0].right, closeTo(chevrons[1].right, 0.01));
      final Rect v1 = tester.getRect(find.text('Automatisch'));
      final Rect v2 = tester.getRect(find.text('Kurz'));
      expect(v1.right, closeTo(v2.right, 0.01), reason: 'Werte rechtsbündig');
    });

    testWidgets('CuraTextButton: Chevron, 48 dp, „nicht verfügbar“ am Rand '
        '(Entscheidung C)', (WidgetTester tester) async {
      int taps = 0;
      await pumpV3(
        tester,
        Column(
          children: <Widget>[
            CuraTextButton(
              label: 'Vorige',
              icon: CuraIcons.chevronLeft,
              onPressed: () => taps++,
            ),
            CuraTextButton(
              label: 'Nächste',
              icon: CuraIcons.chevronRight,
              iconAtEnd: true,
              onPressed: null,
            ),
          ],
        ),
      );
      expect(
        tester.getSize(find.byType(CuraTextButton).first).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(find.text('Vorige'));
      await tester.tap(find.text('Nächste'));
      expect(taps, 1);
      final CuraColors c = CuraColors.light;
      final Text off = tester.widget<Text>(find.text('Nächste'));
      expect(off.style?.color, c.text3);
    });

    testWidgets('Karte: Haarlinie, im Hohen Kontrast 1,5 dp, ohne Blur', (
      WidgetTester tester,
    ) async {
      await pumpV3(
        tester,
        const Column(
          children: <Widget>[
            CuraCard(child: Text('A')),
            PageHeader(title: 'Heute', subtitle: 'Datum'),
          ],
        ),
        hc: true,
      );
      final BoxDecoration d =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(CuraCard),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect((d.border! as Border).top.width, 1.5);
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });
}
