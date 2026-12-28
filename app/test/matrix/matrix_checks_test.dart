// Selbsttest der Matrix-Prüffunktionen (schnell, ohne Tag): jede Prüfung muss
// einen absichtlichen Verstoß erkennen und die korrekte Form durchlassen.
// Sonst wäre eine grüne Matrix wertlos.
import 'package:curaone/dev/scenarios.dart';
import 'package:curaone/dev/text_probe.dart';
import 'package:curaone/theme/contrast.dart' show contrastRatio;
import 'package:curaone/ui/components/cura_card.dart';
import 'package:curaone/ui/components/manny_bubble.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/ui/components/content_frame.dart';
import 'package:curaone/ui/routes/cura_sheet_route.dart';

import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;
import 'package:flutter_test/flutter_test.dart'
    as flutter_test
    show testWidgets;

import '../support/pump_app.dart';
import 'matrix_checks.dart';
import 'matrix_harness.dart';

Widget _tap(double w, double h, {Key? key}) => Semantics(
  key: key,
  button: true,
  label: 'Ziel',
  onTap: () {},
  child: GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: () {},
    child: SizedBox(width: w, height: h),
  ),
);

Scenario _scenario({
  bool primary = false,
  bool nav = false,
  bool header = false,
  bool chatFooter = false,
}) => Scenario(
  id: 'synthetisch',
  builder: (BuildContext c, ScenarioEnv e) => const SizedBox(),
  expectsPrimary: primary,
  expectsNav: nav,
  expectsHeader: header,
  expectsChatFooter: chatFooter,
);

ProbedText _text(
  String text, {
  TextGround ground = TextGround.opaque,
  Color? groundColor,
  required Color color,
  double size = 16,
  int weight = 400,
  bool icon = false,
  double opacity = 1,
}) => ProbedText(
  text: text,
  rect: const Rect.fromLTWH(0, 0, 10, 10),
  color: color,
  sizeSp: size,
  weight: weight,
  ground: ground,
  groundColor: ground == TextGround.opaque
      ? (groundColor ?? Colors.white)
      : null,
  onScreen: true,
  isIcon: icon,
  opacity: opacity,
);

void main() {
  Future<void> pump(WidgetTester tester, Widget child, {Size? size}) async {
    await pumpApp(tester, child, size: size ?? Viewports.phone);
    await tester.pumpAndSettle();
  }

  // Jeder Test mit Semantik-Baum; ein Handle je Test, am Ende freigegeben.
  void testWidgets(String name, Future<void> Function(WidgetTester) body) {
    flutter_test.testWidgets(name, (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await body(tester);
      } finally {
        handle.dispose();
      }
    });
  }

  group('M-Layout', () {
    testWidgets('Layout-Exception wird erkannt', (WidgetTester tester) async {
      await pump(
        tester,
        Row(
          children: <Widget>[
            SizedBox(width: 500, height: 10),
            SizedBox(width: 500, height: 10),
          ],
        ),
      );
      expect(takeLayoutExceptions(tester), isNotEmpty);
      expect(takeLayoutExceptions(tester), isEmpty);
    });

    testWidgets('Tap-Ziel unter 48 dp', (WidgetTester tester) async {
      await pump(tester, Center(child: _tap(24, 24)));
      expect(await checkTapTargetSize(tester), isNotEmpty);
      await pump(tester, Center(child: _tap(48, 48)));
      expect(await checkTapTargetSize(tester), isEmpty);
    });

    testWidgets('Abstand zwischen Tap-Zielen', (WidgetTester tester) async {
      await pump(
        tester,
        Column(
          children: <Widget>[
            _tap(48, 48),
            const SizedBox(height: 4),
            _tap(48, 48),
          ],
        ),
      );
      expect(await checkTapTargetGaps(tester), isNotEmpty);
      await pump(
        tester,
        Column(
          children: <Widget>[
            _tap(48, 48),
            const SizedBox(height: 8),
            _tap(48, 48),
          ],
        ),
      );
      expect(await checkTapTargetGaps(tester), isEmpty);
    });

    testWidgets('verschachtelte Tap-Ziele zählen nicht', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        Center(
          child: Semantics(
            onTap: () {},
            child: SizedBox(
              width: 120,
              height: 120,
              child: Center(child: _tap(48, 48)),
            ),
          ),
        ),
      );
      expect(await checkTapTargetGaps(tester), isEmpty);
    });

    testWidgets('Schriftgröße und Gewicht', (WidgetTester tester) async {
      await pump(
        tester,
        const Column(
          children: <Widget>[
            Text('klein', style: TextStyle(fontSize: 12)),
            Text(
              'dünn',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w300),
            ),
            Text(
              'passt',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
            ),
          ],
        ),
      );
      final List<Finding> f = checkTextStyles(probe(tester));
      expect(f.length, 2);
      expect(
        f.map((Finding x) => x.message).join(),
        allOf(contains('klein'), contains('dünn')),
      );
    });

    testWidgets('Primärbutton: fehlt, außerhalb, verdeckt', (
      WidgetTester tester,
    ) async {
      await pump(tester, const SizedBox());
      expect(checkPrimary(tester, _scenario(primary: true)), isNotEmpty);
      expect(checkPrimary(tester, _scenario()), isEmpty);

      await pump(
        tester,
        Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              top: 830,
              child: _tap(100, 56, key: PreviewKeys.primary),
            ),
          ],
        ),
      );
      expect(checkPrimary(tester, _scenario(primary: true)), isNotEmpty);

      await pump(
        tester,
        Stack(
          children: <Widget>[
            Positioned(
              left: 20,
              top: 100,
              child: _tap(100, 56, key: PreviewKeys.primary),
            ),
            const Positioned.fill(child: ColoredBox(color: Colors.black)),
          ],
        ),
      );
      expect(checkPrimary(tester, _scenario(primary: true)), isNotEmpty);

      await pump(
        tester,
        Stack(
          children: <Widget>[
            Positioned(
              left: 20,
              top: 100,
              child: _tap(100, 56, key: PreviewKeys.primary),
            ),
          ],
        ),
      );
      expect(checkPrimary(tester, _scenario(primary: true)), isEmpty);
    });

    testWidgets('Leiste: Marker fehlt, Leiste nicht ganz im Bild', (
      WidgetTester tester,
    ) async {
      await pump(tester, const SizedBox());
      expect(
        checkNavMarker(
          tester,
          _scenario(nav: true),
        ).map((Finding f) => f.check),
        contains('Marker fehlt'),
      );
      expect(checkNavMarker(tester, _scenario()), isEmpty);
      await pump(
        tester,
        Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 80,
              child: KeyedSubtree(
                key: PreviewKeys.nav,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      );
      expect(checkNavMarker(tester, _scenario(nav: true)), isEmpty);
      await pump(
        tester,
        Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              right: 0,
              bottom: -20,
              height: 80,
              child: KeyedSubtree(
                key: PreviewKeys.nav,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      );
      expect(
        checkNavMarker(
          tester,
          _scenario(nav: true),
        ).map((Finding f) => f.check),
        contains('Leiste sichtbar'),
      );
    });

    testWidgets('Sichtfläche ist ein Richtwert', (WidgetTester tester) async {
      await pump(
        tester,
        Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 100,
              child: KeyedSubtree(
                key: PreviewKeys.header,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 180,
              height: 90,
              child: KeyedSubtree(
                key: PreviewKeys.nav,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      );
      final List<Finding> f = checkVisibleArea(tester, _scenario());
      expect(f, hasLength(1));
      expect(f.single.advisory, isTrue);
    });

    Widget pinnedPlan(ScrollController ctrl, {required double navTop}) => Stack(
      children: <Widget>[
        KeyedSubtree(
          key: const ValueKey<String>('scroll'),
          child: CustomScrollView(
            controller: ctrl,
            slivers: <Widget>[
              const SliverToBoxAdapter(child: SizedBox(height: 300)),
              SliverPersistentHeader(
                pinned: true,
                delegate: _FixedHead(
                  40,
                  const KeyedSubtree(
                    key: ValueKey<String>('pinned-head'),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 2000)),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: navTop,
          height: 80,
          child: KeyedSubtree(
            key: PreviewKeys.nav,
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );

    testWidgets('Sichtfläche: pinned-head nur bei weggescrollter Tafel, '
        'Fläche ab pinned-head.bottom; sonst fehlt der Kopf-Marker', (
      WidgetTester tester,
    ) async {
      final ScrollController ctrl = ScrollController();
      addTearDown(ctrl.dispose);
      // Tafel weggescrollt, Zeile oben festgehalten: Fläche 150 − 40 = 110 dp
      // (ab Bildschirmrand gerechnet wären es 150, die alte Ausnahme übersah
      // das) -> Richtwert-Befund.
      await pump(tester, pinnedPlan(ctrl, navTop: 150));
      ctrl.jumpTo(400);
      await tester.pump();
      final List<Finding> away = checkVisibleArea(
        tester,
        _scenario(header: true, nav: true),
      );
      expect(away, hasLength(1));
      expect(away.single.advisory, isTrue);
      expect(away.single.message, contains('110 dp'));
      // Genug Platz: grün.
      await pump(tester, pinnedPlan(ctrl, navTop: 400));
      ctrl.jumpTo(400);
      await tester.pump();
      expect(
        checkVisibleArea(tester, _scenario(header: true, nav: true)),
        isEmpty,
      );
      // Gegenprobe: nicht gescrollt (hoher Bildschirm), kein `header`, keine
      // weggescrollte Tafel: der Kopf fehlt.
      final ScrollController ctrl2 = ScrollController();
      addTearDown(ctrl2.dispose);
      await pump(tester, const SizedBox()); // Scrollstand verwerfen
      await pump(tester, pinnedPlan(ctrl2, navTop: 400));
      final List<Finding> missing = checkVisibleArea(
        tester,
        _scenario(header: true, nav: true),
      );
      expect(missing.map((Finding f) => f.check), contains('Marker fehlt'));
    });

    Widget scrollBoard(double bottomPad) => Stack(
      children: <Widget>[
        SingleChildScrollView(
          key: PreviewKeys.scroll,
          padding: EdgeInsets.only(bottom: bottomPad),
          child: Column(
            children: <Widget>[
              for (int i = 0; i < 14; i++) ...<Widget>[
                _tap(300, 48),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 100,
          child: KeyedSubtree(
            key: PreviewKeys.nav,
            child: const ColoredBox(color: Colors.black),
          ),
        ),
      ],
    );

    testWidgets('Erreichbarkeit nach Scrollen: Reserve fehlt / vorhanden', (
      WidgetTester tester,
    ) async {
      await pump(tester, scrollBoard(0));
      expect(await checkReachability(tester), isNotEmpty);
      await pump(tester, scrollBoard(100));
      expect(await checkReachability(tester), isEmpty);
    });

    testWidgets('feste Bedienelemente im Kopf gelten als erreichbar', (
      WidgetTester tester,
    ) async {
      Widget board({required bool inHeader}) => Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 100,
            child: KeyedSubtree(
              key: PreviewKeys.header,
              child: inHeader
                  ? Align(alignment: Alignment.topLeft, child: _tap(48, 48))
                  : const SizedBox.expand(),
            ),
          ),
          if (!inHeader) Positioned(left: 0, top: 80, child: _tap(48, 48)),
        ],
      );
      // Im Kopf: erlaubt. Ein festes Ziel, das nur teilweise im Kopf liegt
      // oder darüber, bleibt ein Befund.
      await pump(tester, board(inHeader: true));
      expect(await checkReachability(tester), isEmpty);
      await pump(tester, board(inHeader: false));
      expect(await checkReachability(tester), isNotEmpty);
    });

    testWidgets('kein BackdropFilter', (WidgetTester tester) async {
      Widget blur() => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 1, sigmaY: 1),
        child: const SizedBox(width: 10, height: 10),
      );
      await pump(tester, const SizedBox(width: 10, height: 10));
      expect(checkNoBackdrop(tester), isEmpty);
      await pump(tester, Column(children: <Widget>[blur()]));
      expect(checkNoBackdrop(tester), isNotEmpty);
      await pump(tester, Column(children: <Widget>[blur(), blur(), blur()]));
      expect(checkNoBackdrop(tester), isNotEmpty);
    });

    testWidgets('Chat-Fuß höchstens 40 %', (WidgetTester tester) async {
      Widget footer(double h) => Align(
        alignment: Alignment.bottomCenter,
        child: KeyedSubtree(
          key: PreviewKeys.chatFooter,
          child: SizedBox(width: 390, height: h),
        ),
      );
      await pump(tester, footer(500));
      expect(checkChatFooter(tester, _scenario()), isNotEmpty);
      await pump(tester, footer(300));
      expect(checkChatFooter(tester, _scenario()), isEmpty);
    });
  });

  group('Textkontrast aus exakten Paaren (V3-8)', () {
    final CuraColors c = CuraColors.light;
    const Size v = Size(390, 844);
    TextProbe p(List<ProbedText> t) => TextProbe(texts: t, view: v);

    // Textfarbe mit echtem Kontrast von etwa 2,3:1 auf Weiß.
    const Color blass = Color(0xFFAEAEAE);

    test(
      'Gegenprobe: echte 2,3:1 auf Weiß werden rot, mit dem Paar im Befund',
      () {
        expect(contrastRatio(blass, Colors.white), closeTo(2.3, 0.15));
        final List<Finding> f = checkTextContrast(
          p(<ProbedText>[_text('Blass', color: blass)]),
        );
        expect(f, hasLength(1));
        expect(f.single.check, 'Kontrast Text/Untergrund');
        expect(f.single.message, contains('"Blass"'));
        expect(f.single.message, contains('#AEAEAE'));
        expect(f.single.message, contains('#FFFFFF'));
        expect(f.single.advisory, isFalse);
      },
    );

    test('Grenze: 4,5:1 besteht, 4,4:1 nicht; großer Text und Symbole 3:1', () {
      // text2 hell auf card ist das Brief-Paar (≥ 4,5)
      expect(
        checkTextContrast(
          p(<ProbedText>[
            _text('a', color: c.text2, groundColor: c.card),
            _text('a', color: c.text1, groundColor: c.page),
          ]),
        ),
        isEmpty,
      );
      // 3:1-Grau auf Weiß: Text 16 sp und 18 sp fallen durch (WCAG: groß ab
      // 24 sp bzw. 18,66 sp mit Gewicht 700), 24 sp, 19 sp/700 und Symbol nicht
      const Color grey3 = Color(0xFF949494);
      expect(contrastRatio(grey3, Colors.white), closeTo(3.0, 0.1));
      expect(
        checkTextContrast(p(<ProbedText>[_text('a', color: grey3)])),
        hasLength(1),
      );
      expect(
        checkTextContrast(p(<ProbedText>[_text('a', color: grey3, size: 18)])),
        hasLength(1),
      );
      expect(
        checkTextContrast(p(<ProbedText>[_text('a', color: grey3, size: 24)])),
        isEmpty,
      );
      expect(
        checkTextContrast(
          p(<ProbedText>[_text('a', color: grey3, size: 19, weight: 700)]),
        ),
        isEmpty,
      );
      expect(
        checkTextContrast(
          p(<ProbedText>[_text('a', color: grey3, icon: true)]),
        ),
        isEmpty,
      );
      // Symbol unter 3:1 fällt durch
      expect(
        checkTextContrast(
          p(<ProbedText>[_text('a', color: blass, icon: true)]),
        ),
        hasLength(1),
      );
    });

    test(
      'Ausnahmen: unsichtbare Schrift, Bild-Untergrund, nicht sichtbar; '
      'Gegenprobe: halbtransparente Schrift wird komponiert und gemessen',
      () {
        // Alpha und Opacity-Vorfahren werden über den Untergrund gelegt
        // (MINOR-3): Schwarz 30 % auf Weiß ist blass und fällt durch ...
        expect(
          checkTextContrast(
            p(<ProbedText>[
              _text('a', color: Colors.black.withValues(alpha: 0.3)),
            ]),
          ),
          hasLength(1),
        );
        expect(
          checkTextContrast(
            p(<ProbedText>[_text('a', color: Colors.black, opacity: 0.3)]),
          ),
          hasLength(1),
        );
        // ... Schwarz 90 % besteht, Deckkraft 0 (Platzhalter) und Alpha 0 sind
        // unsichtbar und zählen nicht.
        expect(
          checkTextContrast(
            p(<ProbedText>[
              _text('a', color: Colors.black.withValues(alpha: 0.9)),
              _text('b', color: Colors.black, opacity: 0),
              _text('c', color: Colors.black.withValues(alpha: 0)),
            ]),
          ),
          isEmpty,
        );
        expect(
          checkTextContrast(
            p(<ProbedText>[_text('a', color: blass, ground: TextGround.image)]),
          ),
          isEmpty,
        );
        final ProbedText hidden = ProbedText(
          text: 'a',
          rect: const Rect.fromLTWH(0, 0, 10, 10),
          color: blass,
          sizeSp: 16,
          weight: 400,
          ground: TextGround.opaque,
          groundColor: Colors.white,
          onScreen: false,
          isIcon: false,
        );
        expect(checkTextContrast(p(<ProbedText>[hidden])), isEmpty);
      },
    );

    testWidgets(
      'Sonde: Untergrund ist die Farbe der nächsten deckenden Fläche',
      (WidgetTester tester) async {
        await pump(
          tester,
          ColoredBox(
            color: c.page,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Auf Seite'),
                CuraCard(
                  child: Text('Auf Karte', style: TextStyle(color: c.text1)),
                ),
                CuraCard(
                  tone: CuraCardTone.lead,
                  child: Text('Auf Moos', style: TextStyle(color: c.onLead)),
                ),
                CuraCard(
                  tone: CuraCardTone.raised,
                  child: CuraCard(child: Text('Verschachtelt')),
                ),
              ],
            ),
          ),
        );
        final TextProbe pr = probe(tester);
        Color? g(String t) =>
            pr.texts.firstWhere((ProbedText x) => x.text == t).groundColor;
        expect(g('Auf Seite'), c.page);
        expect(g('Auf Karte'), c.card);
        expect(g('Auf Moos'), c.lead);
        expect(g('Verschachtelt'), c.card, reason: 'die innere Karte gewinnt');
        expect(checkTextContrast(pr), isEmpty);
      },
    );

    testWidgets('Sonde misst Symbole und Bedienränder (MINOR-1); Gegenproben: '
        'control auf #E6E6E6 und Moos-Schrift auf Moos werden rot', (
      WidgetTester tester,
    ) async {
      Future<List<Finding>> run(Widget w) async {
        await pump(tester, w);
        return checkTextContrast(probe(tester));
      }

      Widget iconOn(Color ground, Color color) => ColoredBox(
        color: ground,
        child: CuraIcon(CuraIcons.check, color: color),
      );
      Widget borderOn(Color ground) => ColoredBox(
        color: ground,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: c.control, width: 2),
          ),
          child: const SizedBox(width: 40, height: 40),
        ),
      );
      const Color grau = Color(0xFFE6E6E6);
      // Symbol: Gegenprobe rot, Normalfall grün.
      final List<Finding> bad = await run(iconOn(grau, c.control));
      expect(bad.map((Finding f) => f.check), contains('Kontrast Symbol/Rand'));
      expect(await run(iconOn(Colors.white, c.control)), isEmpty);
      // Rand (control) auf dem Untergrund außerhalb.
      final List<Finding> badBorder = await run(borderOn(grau));
      expect(
        badBorder.map((Finding f) => f.check),
        contains('Kontrast Symbol/Rand'),
      );
      expect(await run(borderOn(Colors.white)), isEmpty);
      // Rand jeder Bedienfarbe, nicht nur `control` (Re-Review M-1): Alpha wird
      // über den Untergrund komponiert.
      Widget borderColored(Color ground, Color color) => ColoredBox(
        color: ground,
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: color, width: 2)),
          child: const SizedBox(width: 40, height: 40),
        ),
      );
      expect(
        (await run(
          borderColored(Colors.white, c.control.withValues(alpha: 0.2)),
        )).map((Finding f) => f.check),
        contains('Kontrast Symbol/Rand'),
        reason: 'control mit Alpha 0,2 auf Weiß: unter 3:1',
      );
      expect(
        (await run(borderColored(Colors.white, const Color(0xFFF2F2F2))))
            .map((Finding f) => f.check),
        contains('Kontrast Symbol/Rand'),
        reason: '#F2F2F2 auf Weiß',
      );
      expect(await run(borderColored(Colors.white, c.text1)), isEmpty);
      expect(
        await run(borderColored(Colors.white, c.text1.withValues(alpha: 0.7))),
        isEmpty,
        reason: 'text1 70 % (HC-control) auf Weiß: über 3:1',
      );
      // Zierlinien (Haarlinie, Kartenrand) sind kein Bedienrand: nicht rot.
      expect(await run(borderColored(Colors.white, c.hair)), isEmpty);
      expect(await run(borderColored(Colors.white, c.cardBorder)), isEmpty);
      // Rand = eigene Füllung (Schalter „an“) zählt als Fläche gegen den
      // Außengrund (kein Ausnahmefall mehr): die alte Spur #4B5A1C auf `card`
      // dunkel (2,25:1) ist rot, die aufgehellte `lead` dunkel (≥ 3:1) grün.
      Widget filled(Color ground, Color fill) => ColoredBox(
        color: ground,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: fill, width: 2),
          ),
          child: const SizedBox(width: 40, height: 40),
        ),
      );
      final CuraColors dk = CuraColors.dark;
      expect(
        (await run(filled(dk.card, const Color(0xFF4B5A1C))))
            .map((Finding f) => f.check),
        contains('Kontrast Symbol/Rand'),
        reason: 'alte Spur 2,25:1 gegen card dunkel',
      );
      expect(await run(filled(dk.card, dk.lead)), isEmpty);
      // Moos-Schrift (leadText) auf einer Moosfläche wie lead: 1:1.
      expect(
        (await run(iconOn(c.lead, c.leadText))).map((Finding f) => f.check),
        contains('Kontrast Symbol/Rand'),
      );
      expect(await run(iconOn(c.lead, c.onLead)), isEmpty);
    });

    testWidgets('Sonde: halbtransparente Füllung wird über dem Untergrund '
        'komponiert', (WidgetTester tester) async {
      await pump(
        tester,
        const ColoredBox(
          color: Color(0xFF000000),
          child: ColoredBox(
            color: Color(0x80FFFFFF),
            child: Text('Grau', style: TextStyle(color: Color(0xFFFFFFFF))),
          ),
        ),
      );
      final ProbedText t = probe(tester).texts
          .firstWhere((ProbedText x) => x.text == 'Grau');
      expect(t.ground, TextGround.opaque);
      // Weiß 50 % über Schwarz = Grau #808080 (nicht Weiß, nicht Schwarz).
      expect(t.groundColor!.r, closeTo(0.5, 0.01));
      expect(t.groundColor!.g, closeTo(0.5, 0.01));
      // Weißer Text auf #808080: 3,95:1, unter 4,5: Befund mit dem echten Paar.
      expect(checkTextContrast(probe(tester)), hasLength(1));
    });

    testWidgets('Sonde: Verlauf und Bild sind kein bekannter Untergrund', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[Color(0xFF000000), Color(0xFFFFFFFF)],
            ),
          ),
          child: Text('Auf Verlauf'),
        ),
      );
      final ProbedText t = probe(tester).texts
          .firstWhere((ProbedText x) => x.text == 'Auf Verlauf');
      expect(t.ground, TextGround.image);
      expect(t.groundColor, isNull);
    });

    testWidgets('echter Mangel in der Oberfläche wird gefunden (Text 2,3:1 auf '
        'der Karte), die richtige Schrift nicht', (WidgetTester tester) async {
      await pump(
        tester,
        ColoredBox(
          color: c.page,
          child: CuraCard(
            child: const Text('Blass', style: TextStyle(color: blass)),
          ),
        ),
      );
      expect(checkTextContrast(probe(tester)), hasLength(1));
      await pump(
        tester,
        ColoredBox(
          color: c.page,
          child: CuraCard(
            child: Text('Gut', style: TextStyle(color: c.text1)),
          ),
        ),
      );
      expect(checkTextContrast(probe(tester)), isEmpty);
    });

    testWidgets('Dunkles Thema: dieselbe Messung mit den Paaren des dunklen '
        'Satzes', (WidgetTester tester) async {
      final CuraColors d = CuraColors.dark;
      await pump(
        tester,
        ColoredBox(
          color: d.page,
          child: CuraCard(
            child: Text('Hell auf dunkel', style: TextStyle(color: d.text1)),
          ),
        ),
      );
      // Die Hülle von `pump` ist hell; die Karte liest `CuraColors` des Themes.
      final ProbedText t = probe(tester).texts
          .firstWhere((ProbedText x) => x.text == 'Hell auf dunkel');
      expect(t.groundColor, CuraColors.light.card);
      // Mit dunklem Theme (pumpScenario-Weg, Preview-App) gilt der dunkle Satz:
      final Scenario s = scenarioById('cmp-surfaces')!;
      await pumpScenario(tester, s, dark: true);
      final TextProbe pd = probe(tester);
      expect(
        pd.texts.any((ProbedText x) => x.groundColor == d.card),
        isTrue,
        reason: 'Texte stehen im dunklen Thema auf dem dunklen card',
      );
    });

    testWidgets(
      'inaktives Bedienelement: 3:1 statt 4,5:1; derselbe Text als gewöhnlicher '
      'Text bleibt ein Befund; zu blasse Schrift im inaktiven Knopf auch',
      (WidgetTester tester) async {
        final CuraColors d = CuraColors.dark;
        // Dunkles Thema: text3 auf raised ist 4,56:1 (F: text3 angehoben);
        // `control` auf raised (3,2:1) ist das Paar zwischen 3:1 und 4,5:1.
        expect(contrastRatio(d.text3, d.raised), closeTo(4.56, 0.05));
        expect(contrastRatio(d.control, d.raised), closeTo(3.2, 0.1));
        await pumpScenario(tester, scenarioById('cmp-buttons')!, dark: true);
        final TextProbe pd = probe(tester);
        final ProbedText off = pd.texts.firstWhere(
          (ProbedText t) => t.text == 'Heute erledigt',
        );
        expect(off.inactive, isTrue);
        expect(off.groundColor, d.raised);
        expect(checkTextContrast(pd), isEmpty);
        // Gegenprobe: dasselbe Paar als gewöhnlicher Text (nicht inaktiv).
        final List<Finding> normal = checkTextContrast(
          TextProbe(
            texts: <ProbedText>[
              ProbedText(
                text: 'gewöhnlich',
                rect: off.rect,
                color: d.control,
                sizeSp: 16,
                weight: 400,
                ground: TextGround.opaque,
                groundColor: off.groundColor,
                onScreen: true,
                isIcon: false,
              ),
            ],
            view: pd.view,
          ),
        );
        expect(normal, hasLength(1));
        // Zu blass auch im inaktiven Knopf (unter 3:1) bleibt ein Befund.
        final List<Finding> faint = checkTextContrast(
          TextProbe(
            texts: <ProbedText>[
              ProbedText(
                text: 'zu blass',
                rect: off.rect,
                color: const Color(0xFF999999),
                sizeSp: 16,
                weight: 400,
                ground: TextGround.opaque,
                groundColor: const Color(0xFFFFFFFF),
                onScreen: true,
                isIcon: false,
                inactive: true,
              ),
            ],
            view: pd.view,
          ),
        );
        expect(faint, hasLength(1));
      },
    );

    testWidgets(
      'Eisberg: der Kopf über dem Himmel hat keinen lesbaren Untergrund '
      '(kein falscher Befund im dunklen Thema), der Rest der Seite schon',
      (WidgetTester tester) async {
        await pumpScenario(
          tester,
          scenarioById('iceberg-current')!,
          dark: true,
        );
        final TextProbe pd = probe(tester);
        final ProbedText title = pd.texts.firstWhere(
          (ProbedText t) => t.text == 'Woche 5',
        );
        expect(title.ground, TextGround.image);
        expect(checkTextContrast(pd), isEmpty);
        // Der Titel steht im Himmel: Seite dunkel, Titelschrift dunkel. Ohne die
        // Einstufung wäre das ein Scheinbefund (1,04:1 gegen `page`).
        expect(contrastRatio(title.color, CuraColors.dark.page), lessThan(1.1));
      },
    );

    testWidgets('Blase von Manny: deckende Karte, echtes Paar 18:1, kein '
        'Befund (vorher 1,69:1 aus der Pixelmessung)', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        ColoredBox(
          color: c.page,
          child: Align(
            alignment: Alignment.topLeft,
            child: MannyBubble(
              text: 'Moin Jakob, los geht\'s. Dein Weg beginnt hier.',
              onClose: () {},
            ),
          ),
        ),
      );
      final ProbedText t = probe(tester).texts
          .firstWhere((ProbedText x) => x.text.startsWith('Moin'));
      expect(t.ground, TextGround.opaque);
      expect(t.groundColor, c.card);
      expect(contrastRatio(t.color, t.groundColor!), greaterThan(15));
      expect(checkTextContrast(probe(tester)), isEmpty);
    });
  });

  group('M-Modus', () {
    testWidgets('Hoher Kontrast: Blur und Karten-Rand 1,5 dp', (
      WidgetTester tester,
    ) async {
      // Normales Thema: die Karte hat nur die Haarlinie, also kein HC-Zustand.
      await pump(tester, const CuraCard(child: Text('x')));
      expect(
        checkHighContrast(tester).map((Finding f) => f.check),
        contains('HC Karten-Rand 1,5 dp'),
      );
      // HC-Thema: die Karte trägt den Rand 1,5 dp.
      await pumpApp(
        tester,
        const CuraCard(child: Text('x')),
        highContrast: true,
      );
      await tester.pumpAndSettle(); // Theme-Übergang (200 ms)
      expect(checkHighContrast(tester), isEmpty);

      await pump(
        tester,
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 1, sigmaY: 1),
          child: const SizedBox(width: 5, height: 5),
        ),
      );
      expect(
        checkHighContrast(tester).map((Finding f) => f.check),
        contains('HC kein Blur'),
      );
    });

    testWidgets('Bewegung reduzieren: laufende Animation', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, const _Spinner());
      await tester.pump(const Duration(milliseconds: 121));
      expect(
        checkReducedMotion(
          tester,
          allowProgress: false,
        ).map((Finding f) => f.check),
        contains('RM ohne laufende Animation'),
      );
    });

    testWidgets(
      'Bewegung reduzieren: aufgeschobener LayoutBuilder-Frame ist keine Animation',
      (WidgetTester tester) async {
        final ValueNotifier<int> tab = ValueNotifier<int>(0);
        addTearDown(tab.dispose);
        await pumpApp(
          tester,
          ValueListenableBuilder<int>(
            valueListenable: tab,
            builder: (BuildContext context, int i, Widget? child) {
              return ContentFrame(
                child: Stack(
                  children: <Widget>[
                    for (int k = 0; k < 2; k++)
                      ExcludeFocus(excluding: k != i, child: const Text('Tab')),
                  ],
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        tab.value = 1;
        // Wie in der Matrix: 121 ms und ein weiterer Frame.
        await tester.pump(const Duration(milliseconds: 121));
        await tester.pump(const Duration(milliseconds: 1));
        expect(
          checkReducedMotion(
            tester,
            allowProgress: false,
          ).map((Finding f) => f.check),
          isNot(contains('RM ohne laufende Animation')),
        );
      },
    );

    testWidgets('Fortschrittsanzeige ist erlaubt', (WidgetTester tester) async {
      await pumpApp(tester, const CircularProgressIndicator());
      await tester.pump(const Duration(milliseconds: 121));
      final List<Finding> f = checkReducedMotion(tester, allowProgress: true);
      // CuraMotion.reduced ist hier nicht gesetzt (kein RM-Override): nur dieser Befund
      expect(
        f.map((Finding x) => x.check),
        isNot(contains('RM ohne laufende Animation')),
      );
      expect(
        checkReducedMotion(
          tester,
          allowProgress: false,
        ).map((Finding x) => x.check),
        contains('RM ohne laufende Animation'),
      );
    });
  });

  group('M-Kontrast', () {
    testWidgets('Sonde erkennt zu geringen Kontrast im echten Baum', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        const ColoredBox(
          color: Color(0xFF777777),
          child: Center(
            child: Text(
              'Blass',
              style: TextStyle(color: Color(0xFF7A7A7A), fontSize: 16),
            ),
          ),
        ),
      );
      expect(checkTextContrast(probe(tester)), isNotEmpty);
    });

    testWidgets('Leiste (BottomNav): aktives und inaktives Label bestehen die '
        'exakte Messung in allen vier Sätzen', (WidgetTester tester) async {
      final Scenario nav = scenarioById('cmp-nav')!;
      for (final (bool hc, bool dark) in <(bool, bool)>[
        (false, false),
        (true, false),
        (false, true),
        (true, true),
      ]) {
        await pumpScenario(tester, nav, hc: hc, dark: dark);
        expect(
          checkTextContrast(probe(tester)),
          isEmpty,
          reason: 'hc=$hc dunkel=$dark',
        );
      }
    });
  });

  group('Gegenproben aus Review R-U2 (E1 bis E4)', () {
    Widget navOverlay() => Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 100,
      child: KeyedSubtree(
        key: PreviewKeys.nav,
        child: const AbsorbPointer(child: ColoredBox(color: Colors.black)),
      ),
    );

    Widget lazyList(double endPad) => Stack(
      children: <Widget>[
        ListView.builder(
          key: PreviewKeys.scroll,
          padding: EdgeInsets.only(bottom: endPad),
          itemCount: 40,
          itemExtent: 56,
          itemBuilder: (BuildContext c, int i) => Center(child: _tap(300, 48)),
        ),
        navOverlay(),
      ],
    );

    testWidgets(
      'E2/MAJOR-1: lazy ListView.builder ohne Endabstand wird erkannt',
      (WidgetTester tester) async {
        await pump(tester, lazyList(0));
        // Nur ein Teil der 40 Einträge ist gebaut: der Scan muss den ganzen Weg gehen.
        final List<Finding> f = await checkReachability(tester);
        expect(f, isNotEmpty, reason: 'letzte Einträge liegen unter der Nav');
        await pump(tester, lazyList(100));
        expect(await checkReachability(tester), isEmpty);
      },
    );

    testWidgets('MAJOR-1: Abstandsprüfung sieht auch nicht gebaute Einträge', (
      WidgetTester tester,
    ) async {
      Widget list(int tight) => ListView.builder(
        key: PreviewKeys.scroll,
        itemCount: 40,
        itemExtent: 56,
        itemBuilder: (BuildContext c, int i) =>
            Center(child: _tap(300, i == tight ? 54 : 48)),
      );
      await pump(tester, list(30));
      expect(
        await checkTapTargetGaps(tester),
        isNotEmpty,
        reason: 'Eintrag 30: 2 dp',
      );
      await pump(tester, list(-1));
      expect(await checkTapTargetGaps(tester), isEmpty);
    });

    // Leiste fest unten (48 dp hoch, y 796 bis 844 im 844-dp-Fenster).
    Widget withBar({required double bottomPad, required int rows}) => Stack(
      children: <Widget>[
        SingleChildScrollView(
          key: PreviewKeys.scroll,
          padding: EdgeInsets.only(bottom: bottomPad),
          child: Column(
            children: <Widget>[
              for (int i = 0; i < rows; i++) ...<Widget>[
                _tap(300, 48),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 0, child: _tap(400, 48)),
      ],
    );

    testWidgets('F2-12: Scrollende hält 8 dp Abstand zur Leiste', (
      WidgetTester tester,
    ) async {
      await pump(tester, withBar(bottomPad: 0, rows: 30));
      expect(
        await checkScrollEndClearance(tester),
        isNotEmpty,
        reason: 'unterster Inhalt endet an der Leiste: 0 dp Luft',
      );
      await pump(tester, withBar(bottomPad: 56, rows: 30));
      expect(await checkScrollEndClearance(tester), isEmpty);
    });

    testWidgets(
      'F2-12: Ziel mit Restweg knapp über der Leiste ist in der Ruhelage '
      'kein Abstandsbefund, ohne Restweg schon',
      (WidgetTester tester) async {
        // Zeilen à 60 dp: Zeile 13 liegt bei 780 bis 828 und ragt in die
        // Leiste (ab 796); mit Restweg rückt sie beim Scrollen frei.
        await pump(tester, withBar(bottomPad: 56, rows: 30));
        expect(await checkTapTargetGaps(tester), isEmpty);
        // Ohne Restweg (kurzer Inhalt) bleibt der Abstand streng.
        Widget shortPage(double rows) => Stack(
          fit: StackFit.expand,
          children: <Widget>[
            SingleChildScrollView(
              key: PreviewKeys.scroll,
              child: Column(
                children: <Widget>[
                  SizedBox(height: rows),
                  _tap(300, 48),
                ],
              ),
            ),
            Positioned(left: 0, right: 0, bottom: 0, child: _tap(400, 48)),
          ],
        );
        await pump(tester, shortPage(744));
        expect(await checkTapTargetGaps(tester), isNotEmpty);
      },
    );

    testWidgets(
      'Punkt 5: fester Kopf-Button gegen Listeneintrag in der Ruhelage',
      (WidgetTester tester) async {
        Widget board(double top) => Stack(
          children: <Widget>[
            SingleChildScrollView(
              key: PreviewKeys.scroll,
              padding: EdgeInsets.only(top: top),
              child: Column(children: <Widget>[_tap(300, 48)]),
            ),
            Positioned(left: 0, top: 0, child: _tap(48, 48)),
          ],
        );
        await pump(tester, board(50));
        expect(await checkTapTargetGaps(tester), isNotEmpty);
        await pump(tester, board(56));
        expect(await checkTapTargetGaps(tester), isEmpty);
      },
    );

    Widget grey(String t, double top) => Positioned(
      left: 20,
      top: top,
      child: ColoredBox(
        color: const Color(0xFF222222),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            t,
            // Echter Verstoß: 2,3:1 auf #222222.
            style: const TextStyle(color: Color(0xFF5A5A5A), fontSize: 16),
          ),
        ),
      ),
    );

    testWidgets(
      'E3/MAJOR-2: gleichnamiger Inhaltstext mit 2,3:1 bleibt ein Befund '
      '(Namensgleichheit mit einem Leistenziel schützt nicht)',
      (WidgetTester tester) async {
        await pump(
          tester,
          Stack(
            children: <Widget>[
              grey('Heute', 100),
              grey('Woche', 200),
              grey('Pfad', 300),
            ],
          ),
        );
        final List<Finding> f = checkTextContrast(probe(tester));
        final String all = f.map((Finding x) => x.message).join('\n');
        expect(all, contains('"Heute"'));
        expect(all, contains('"Woche"'));
        expect(all, contains('"Pfad"'));
      },
    );

    testWidgets('E4/MAJOR-3: Marker fehlt bei gesetztem Flag', (
      WidgetTester tester,
    ) async {
      await pump(tester, const SizedBox());
      expect(
        checkNavMarker(
          tester,
          _scenario(nav: true),
        ).map((Finding f) => f.check),
        contains('Marker fehlt'),
      );
      expect(
        checkVisibleArea(
          tester,
          _scenario(header: true),
        ).map((Finding f) => f.check),
        contains('Marker fehlt'),
      );
      expect(
        checkChatFooter(
          tester,
          _scenario(chatFooter: true),
        ).map((Finding f) => f.check),
        contains('Marker fehlt'),
      );
      expect(checkNavMarker(tester, _scenario()), isEmpty);
    });

    testWidgets(
      'vorübergehende Snackbar: scrollender Inhalt darf darunter liegen, '
      'dauerhafte Overlays und feste Ziele nicht (V3-8)',
      (WidgetTester tester) async {
        // Inhalt: ein 240 dp hohes Ziel in einem Scrollbereich von 300 dp, das
        // Overlay deckt 200 dp davon.
        Widget board(Key overlayKey, {bool fixedTarget = false}) => Stack(
          children: <Widget>[
            SizedBox(
              height: 300,
              child: SingleChildScrollView(
                key: PreviewKeys.scroll,
                child: Column(
                  children: <Widget>[
                    _tap(300, 240),
                    const SizedBox(height: 400),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 40,
              height: 200,
              child: KeyedSubtree(
                key: overlayKey,
                child: const AbsorbPointer(
                  child: ColoredBox(color: Colors.black),
                ),
              ),
            ),
            if (fixedTarget) Positioned(left: 20, top: 60, child: _tap(48, 48)),
          ],
        );
        await pump(tester, board(const ValueKey<String>('overlay:snackbar')));
        expect(
          await checkReachability(tester),
          isEmpty,
          reason: 'Snackbar schließt sich selbst: der Inhalt bleibt erreichbar',
        );
        await pump(tester, board(PreviewKeys.nav));
        expect(
          await checkReachability(tester),
          isNotEmpty,
          reason: 'ein dauerhaftes Overlay (Leiste) verdeckt das Ziel immer',
        );
        await pump(
          tester,
          board(const ValueKey<String>('overlay:snackbar'), fixedTarget: true),
        );
        expect(
          await checkReachability(tester),
          isNotEmpty,
          reason: 'ein festes Ziel unter der Snackbar ist ein Befund',
        );
      },
    );

    testWidgets('E-V3-3: überlappende Hit-Areas der Routenknoten sind erlaubt, überlappende '
        'Ziele sonst nicht', (WidgetTester tester) async {
      // Zwei 48-dp-Ziele, 40 dp Mittelpunktabstand: überlappen sich.
      Widget two() => Stack(
        children: <Widget>[
          Positioned(left: 20, top: 100, child: _tap(48, 48)),
          Positioned(left: 60, top: 100, child: _tap(48, 48)),
        ],
      );
      await pump(tester, two());
      expect(
        await checkTapTargetGaps(tester),
        isNotEmpty,
        reason: 'gewöhnliche Ziele: Abstand ≥ 8 dp gilt',
      );
      // Dieselbe Überlappung in der echten Szene (12 Wochen): erlaubt.
      final Scenario twelve = scenarioById('iceberg-weeks-12')!;
      await pumpScenario(tester, twelve);
      expect(
        tapTargets(tester).where((TapTarget t) => t.isRouteNode).length,
        greaterThan(10),
        reason: 'die Routenknoten sind als solche erkannt',
      );
      expect(await checkTapTargetGaps(tester), isEmpty);
    });

    test('E-V3-3: Mittelpunktabstand ≥ 32 dp ersetzt die Abstandsregel', () {
      TapTarget node(double cx) => TapTarget(
        'Woche 1, erledigt',
        Rect.fromCenter(center: Offset(cx, 100), width: 48, height: 48),
        false,
        false,
        true,
        isRouteNode: true,
      );
      expect(routeNodeDistanceFinding(node(100), node(133)), isNull);
      expect(routeNodeDistanceFinding(node(100), node(132)), isNull);
      expect(routeNodeDistanceFinding(node(100), node(131)), isNotNull);
      expect(routeNodeDistanceFinding(node(100), node(110)), isNotNull);
    });

    testWidgets(
      'E-V3-4: seitliches Scrollen nur in der Reiterreihe (ab 5 Phasen) und im '
      'Phasenwischen, nie auf der Seite',
      (WidgetTester tester) async {
        // Gegenprobe: ein horizontaler Scrollbereich außerhalb der Reiterreihe
        // wird gemeldet.
        await pump(
          tester,
          SizedBox(
            height: 80,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                for (int i = 0; i < 10; i++) const SizedBox(width: 100),
              ],
            ),
          ),
        );
        expect(checkNoPageHorizontalScroll(tester), isNotEmpty);
        // Sechs Phasen: die Reiterreihe scrollt, die Seite nicht.
        await pumpScenario(tester, scenarioById('iceberg-phases-6')!);
        expect(
          find
              .byWidgetPredicate(
                (Widget w) => w is Scrollable && w.axis == Axis.horizontal,
              )
              .evaluate(),
          isNotEmpty,
          reason: 'bei sechs Phasen scrollt die Reiterreihe seitlich',
        );
        expect(checkNoPageHorizontalScroll(tester), isEmpty);
        // Vier Phasen (Beispielpfad): gar kein seitliches Scrollen.
        await pumpScenario(tester, scenarioById('iceberg-current')!);
        expect(checkNoPageHorizontalScroll(tester), isEmpty);
      },
    );

    testWidgets('E-V3-4: angeschnittene Reiter der scrollenden Reiterreihe sind erreichbar, '
        'sonst gilt die Größenregel weiter', (WidgetTester tester) async {
      await pumpScenario(
        tester,
        scenarioById('iceberg-phases-6')!,
        size: Viewports.small,
      );
      expect(await checkTapTargetSize(tester), isEmpty);
      expect(await checkReachability(tester), isEmpty);
      // Gegenprobe: Ohne scrollende Reiterreihe gilt die Größenregel weiter.
      await pump(tester, Center(child: _tap(30, 30)));
      expect(await checkTapTargetSize(tester), isNotEmpty);
    });

    testWidgets('Snackbar-Leiste zählt als Overlay, nicht der Vollbild-Host', (
      WidgetTester tester,
    ) async {
      final Scenario snack = scenarioById('cmp-snackbar')!;
      await pumpScenario(tester, snack);
      final Rect? r = overlayRects()['snackbar'];
      expect(r, isNotNull);
      expect(r!.height, lessThan(120));
      expect(r.width, lessThan(viewSize(tester).width));
    });
  });

  group('Text-Sonde: Untergrund und Verdeckung (R-U2 Punkt 12)', () {
    testWidgets('Sheet (CuraSheetFrame) gilt als deckend (card 100 %), auch ohne Typnamen '
        '(Release-fest)', (WidgetTester tester) async {
      await pump(
        tester,
        const Stack(
          children: <Widget>[
            Align(
              alignment: Alignment.bottomCenter,
              child: CuraSheetFrame(header: Text('Kopf'), body: Text('Inhalt')),
            ),
          ],
        ),
      );
      final TextProbe p = probe(tester);
      final Iterable<ProbedText> texts = p.texts.where(
        (ProbedText t) => t.text == 'Kopf' || t.text == 'Inhalt',
      );
      expect(texts, hasLength(2));
      for (final ProbedText t in texts) {
        expect(t.ground, TextGround.opaque);
      }
    });

    testWidgets(
      'Sheet im kompakten Zustand (wenig Platz über der Tastatur) ist deckend',
      (WidgetTester tester) async {
        await pump(
          tester,
          const Stack(
            children: <Widget>[
              Align(
                alignment: Alignment.bottomCenter,
                child: CuraSheetScope(
                  compact: true,
                  keyboardVisible: true,
                  child: SizedBox(
                    height: 300,
                    child: CuraSheetFrame(
                      header: Text('Kopf'),
                      body: Text('Inhalt'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
        final Iterable<ProbedText> texts = probe(tester).texts
            .where((ProbedText t) => t.text == 'Kopf' || t.text == 'Inhalt');
        expect(texts, hasLength(2));
        for (final ProbedText t in texts) {
          expect(t.ground, TextGround.opaque);
        }
      },
    );

    testWidgets(
      'headerRect: der Kopf einer überdeckten Route (Pfad unter dem Sheet) '
      'zählt nicht',
      (WidgetTester tester) async {
        await pump(
          tester,
          const Align(
            alignment: Alignment.topCenter,
            child: KeyedSubtree(
              key: ValueKey<String>('header'),
              child: SizedBox(width: 100, height: 60),
            ),
          ),
        );
        expect(headerRect(), isNotNull);
        final BuildContext ctx = tester.element(
          find.byType(KeyedSubtree).first,
        );
        showDialog<void>(
          context: ctx,
          builder: (BuildContext c) => const SizedBox(width: 10, height: 10),
        );
        await tester.pumpAndSettle();
        expect(
          headerRect(),
          isNull,
          reason: 'der Kopf liegt unter dem Scrim der oberen Route',
        );
      },
    );

    testWidgets(
      'Text außerhalb des Scroll-Sichtfensters ist nicht sichtbar, angeschnittener nur mit dem sichtbaren Teil',
      (WidgetTester tester) async {
        await pump(
          tester,
          SizedBox(
            height: 100,
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  const SizedBox(height: 80, child: Text('Oben')),
                  const SizedBox(height: 40, child: Text('Angeschnitten')),
                  const SizedBox(height: 300),
                  const Text('Weit unten'),
                ],
              ),
            ),
          ),
        );
        final TextProbe p = probe(tester);
        ProbedText byText(String t) =>
            p.texts.firstWhere((ProbedText x) => x.text == t);
        expect(byText('Oben').onScreen, isTrue);
        final ProbedText cut = byText('Angeschnitten');
        expect(cut.onScreen, isTrue);
        expect(cut.rect.bottom, lessThanOrEqualTo(100.5));
        expect(byText('Weit unten').onScreen, isFalse);
      },
    );

    testWidgets(
      'Text unter einer anderen Route (Scrim) zählt nicht als sichtbar',
      (WidgetTester tester) async {
        await pump(
          tester,
          Builder(
            builder: (BuildContext context) => Column(
              children: <Widget>[
                const Text('Unten'),
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const Dialog(child: Text('Oben')),
                  ),
                  child: const Text('Öffnen'),
                ),
              ],
            ),
          ),
        );
        expect(
          probe(tester).texts
              .firstWhere((ProbedText t) => t.text == 'Unten')
              .onScreen,
          isTrue,
        );
        await tester.tap(find.text('Öffnen'));
        await tester.pumpAndSettle();
        final TextProbe p = probe(tester);
        expect(
          p.texts.firstWhere((ProbedText t) => t.text == 'Oben').onScreen,
          isTrue,
        );
        expect(
          p.texts.firstWhere((ProbedText t) => t.text == 'Unten').onScreen,
          isFalse,
          reason: 'unter dem Scrim',
        );
      },
    );
  });
  group('Gegenproben aus Re-Review R-U2-RR (N1 bis N3)', () {
    Widget navOverlay() => Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 100,
      child: KeyedSubtree(
        key: PreviewKeys.nav,
        child: const AbsorbPointer(child: ColoredBox(color: Colors.black)),
      ),
    );

    testWidgets(
      'N1/E2b: zweiter, nicht markierter Scrollbereich wird geprüft',
      (WidgetTester tester) async {
        Widget board(double endPad) => Stack(
          children: <Widget>[
            Column(
              children: <Widget>[
                SizedBox(
                  height: 300,
                  child: SingleChildScrollView(
                    key: PreviewKeys.scroll,
                    child: Column(
                      children: <Widget>[
                        for (int i = 0; i < 3; i++) ...<Widget>[
                          _tap(300, 48),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: EdgeInsets.only(bottom: endPad),
                    itemCount: 40,
                    itemBuilder: (BuildContext c, int i) => Padding(
                      padding: EdgeInsets.only(bottom: endPad > 0 ? 8 : 2),
                      child: Center(child: _tap(300, 48)),
                    ),
                  ),
                ),
              ],
            ),
            navOverlay(),
          ],
        );
        await pump(tester, board(0));
        expect(
          await checkReachability(tester),
          isNotEmpty,
          reason: 'Ende unter der Nav',
        );
        expect(
          await checkTapTargetGaps(tester),
          isNotEmpty,
          reason: '2 dp Abstand',
        );
        await pump(tester, board(100));
        expect(await checkReachability(tester), isEmpty);
        expect(await checkTapTargetGaps(tester), isEmpty);
      },
    );

    testWidgets('N2/E2c: Ziel höher als der Scrollbereich wird gemeldet', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        ListView(
          key: PreviewKeys.scroll,
          children: <Widget>[
            _tap(300, 1000),
            const SizedBox(height: 8),
            _tap(300, 48),
          ],
        ),
      );
      final List<Finding> reach = await checkReachability(tester);
      expect(
        reach.map((Finding f) => f.check),
        contains('Ziel nicht vollständig sichtbar'),
      );
      // Gegenprobe: ein Ziel, das ganz hineinpasst, ist kein Befund.
      await pump(
        tester,
        ListView(
          key: PreviewKeys.scroll,
          children: <Widget>[
            _tap(300, 700),
            const SizedBox(height: 8),
            _tap(300, 48),
          ],
        ),
      );
      expect(await checkReachability(tester), isEmpty);
    });

    testWidgets(
      'Ausnahme: nur Eingabefeld mit Zeilenobergrenze ist kein „höher als Bereich“',
      (WidgetTester tester) async {
        final String long = List<String>.filled(80, 'Zeile').join('\n');
        Widget field({required int? maxLines}) => TextField(
          controller: TextEditingController(text: long),
          minLines: 3,
          maxLines: maxLines,
        );
        Future<List<String>> checks(int? maxLines) async {
          await pump(
            tester,
            ListView(
              key: PreviewKeys.scroll,
              children: <Widget>[
                field(maxLines: maxLines),
                const SizedBox(height: 8),
                _tap(300, 48),
              ],
            ),
          );
          return (await checkReachability(tester))
              .map((Finding f) => f.check)
              .toList();
        }

        expect(
          await checks(6),
          isNot(contains('Ziel nicht vollständig sichtbar')),
          reason: 'Feld mit Zeilenobergrenze: Ausnahme',
        );
        // Gegenprobe: ohne Obergrenze wächst das Feld über den Bereich, das
        // bleibt ein Befund.
        expect(await checks(null), contains('Ziel nicht vollständig sichtbar'));
      },
    );

    Widget stdList(int tight) => ListView.builder(
      key: PreviewKeys.scroll,
      itemCount: 40,
      itemBuilder: (BuildContext c, int i) => Padding(
        padding: EdgeInsets.only(bottom: i == tight ? 2 : 8),
        child: Center(child: _tap(300, 48)),
      ),
    );

    testWidgets(
      'N3/E2a: Standard-Semantik-Indizes: kein Fehlalarm, echter 2-dp-Verstoß erkannt',
      (WidgetTester tester) async {
        await pump(tester, stdList(-1));
        expect(
          await checkTapTargetGaps(tester),
          isEmpty,
          reason: 'Zellen berühren sich, Ziele 8 dp',
        );
        expect(await checkReachability(tester), isEmpty);
        await pump(tester, stdList(30));
        final List<Finding> f = await checkTapTargetGaps(tester);
        expect(f, isNotEmpty);
        expect(f.first.message, contains('2.0 dp'));
      },
    );
  });

  group('Gegenproben aus Review R-U3 (MAJOR-2, MINOR-1, MINOR-2)', () {
    Widget overlayBox(Key key, double w, double h) => KeyedSubtree(
      key: key,
      child: SizedBox(width: w, height: h),
    );

    testWidgets('MAJOR-2: Kopf-Ziel vollständig unter einem Overlay ist ein '
        'Befund', (WidgetTester tester) async {
      Widget board({required bool covered}) => Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 100,
            child: KeyedSubtree(
              key: PreviewKeys.header,
              child: Align(alignment: Alignment.topLeft, child: _tap(48, 48)),
            ),
          ),
          Positioned(
            left: covered ? 0 : 100,
            top: covered ? 0 : 200,
            child: overlayBox(PreviewKeys.bubble, 200, 60),
          ),
        ],
      );
      await pump(tester, board(covered: true));
      expect(await checkReachability(tester), isNotEmpty);
      await pump(tester, board(covered: false));
      expect(await checkReachability(tester), isEmpty);
    });

    testWidgets('MAJOR-2: festes Inhaltsziel unter einem Overlay ist ein '
        'Befund, teilweise wie vollständig', (WidgetTester tester) async {
      for (final double w in <double>[30, 200]) {
        await pump(
          tester,
          Stack(
            children: <Widget>[
              Positioned(left: 0, top: 300, child: _tap(48, 48)),
              Positioned(
                left: 0,
                top: 300,
                child: overlayBox(PreviewKeys.bubble, w, 48),
              ),
            ],
          ),
        );
        expect(
          await checkReachability(tester),
          isNotEmpty,
          reason: 'Overlay $w dp breit',
        );
      }
    });

    testWidgets('MAJOR-2: Ziel im Overlay-Teilbaum zählt zum Overlay, kein '
        'Befund', (WidgetTester tester) async {
      await pump(
        tester,
        Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              top: 300,
              child: KeyedSubtree(key: PreviewKeys.bubble, child: _tap(48, 48)),
            ),
          ],
        ),
      );
      final List<TapTarget> t = tapTargets(tester);
      expect(t.single.inOverlay, isTrue);
      expect(await checkReachability(tester), isEmpty);
    });

    testWidgets('MINOR-1: lazy Liste mit ungleichen Höhen: das erreichte '
        'Maximum zählt, kein Fehlalarm', (WidgetTester tester) async {
      await pump(
        tester,
        ListView(
          key: PreviewKeys.scroll,
          children: <Widget>[
            for (int i = 0; i < 40; i++)
              SizedBox(
                height: i < 10 ? 56 : 300,
                child: Center(child: _tap(300, 48)),
              ),
          ],
        ),
      );
      final ScrollPosition p = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final double estimate = p.maxScrollExtent;
      final List<ScrollScan> scans = await scanAll(tester);
      expect(
        scans.single.reachedMax,
        greaterThan(estimate),
        reason: 'der Ruhe-Schätzwert liegt unter dem echten Ende',
      );
      expect(await checkReachability(tester), isEmpty);
    });
  });

  group('N1: Zielgröße über den ganzen Scrollweg', () {
    testWidgets('20×20-Ziel bei 1500 dp in einer Liste wird gemeldet', (
      WidgetTester tester,
    ) async {
      Widget list({required double size}) => ListView(
        key: PreviewKeys.scroll,
        children: <Widget>[
          for (int i = 0; i < 40; i++)
            SizedBox(
              height: 60,
              child: Center(child: _tap(300, i == 25 ? size : 48)),
            ),
        ],
      );
      await pump(tester, list(size: 20));
      final List<Finding> f = await checkTapTargetSize(tester);
      expect(f, isNotEmpty, reason: 'Ziel Nr. 25 liegt bei 1500 dp');
      await pump(tester, list(size: 48));
      expect(await checkTapTargetSize(tester), isEmpty);
    });
  });

  group('probeKeyedRects: nur sichtbare Teilbäume (R-U3 MINOR-2)', () {
    const ValueKey<String> mark = ValueKey<String>('overlay:probe-test');

    Widget home() => Center(
      child: KeyedSubtree(
        key: mark,
        child: const SizedBox(width: 40, height: 40),
      ),
    );

    testWidgets('Marker unter einer durchscheinenden Route (Dialog) zählt', (
      WidgetTester tester,
    ) async {
      await pump(tester, home());
      final BuildContext ctx = tester.element(find.byKey(mark));
      showDialog<void>(
        context: ctx,
        builder: (BuildContext c) => const SizedBox(width: 10, height: 10),
      );
      await tester.pumpAndSettle();
      expect(probeKeyedRects(prefix: 'overlay:'), contains(mark.value));
    });

    testWidgets('Marker unter einer opaken Route zählt nicht', (
      WidgetTester tester,
    ) async {
      await pump(tester, home());
      final BuildContext ctx = tester.element(find.byKey(mark));
      Navigator.of(ctx).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext c) => const Scaffold(body: SizedBox()),
        ),
      );
      await tester.pumpAndSettle();
      expect(probeKeyedRects(prefix: 'overlay:'), isNot(contains(mark.value)));
    });

    testWidgets('Marker in einer lazy Liste im Sichtfenster zählt', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        ListView.builder(
          itemCount: 100,
          itemExtent: 56,
          itemBuilder: (BuildContext c, int i) => i == 1
              ? KeyedSubtree(key: mark, child: const SizedBox(height: 56))
              : const SizedBox(height: 56),
        ),
      );
      expect(probeKeyedRects(prefix: 'overlay:'), contains(mark.value));
    });

    testWidgets('L1K: Textsonde im IndexedStack prüft nur das angezeigte Ziel '
        '(auch bei Index ≠ 0)', (WidgetTester tester) async {
      Widget tabs(int index) => IndexedStack(
        index: index,
        children: const <Widget>[
          Text('Erstes Ziel', textDirection: TextDirection.ltr),
          Text('Zweites Ziel', textDirection: TextDirection.ltr),
          Text('Drittes Ziel', textDirection: TextDirection.ltr),
        ],
      );
      for (int i = 0; i < 3; i++) {
        await pump(tester, tabs(i));
        final List<String> texts = <String>[
          for (final ProbedText t in probe(tester).texts)
            if (t.onScreen) t.text,
        ];
        const List<String> names = <String>[
          'Erstes Ziel',
          'Zweites Ziel',
          'Drittes Ziel',
        ];
        expect(texts, contains(names[i]), reason: 'Index $i: $texts');
        expect(texts.where(names.contains).toList(), <String>[
          names[i],
        ], reason: 'nur das sichtbare Ziel, Index $i');
      }
    });

    testWidgets('L1K: Gegenprobe der Sonde: unvollständige Sonde ist ein '
        'Befund', (WidgetTester tester) async {
      await pump(
        tester,
        const Column(
          children: <Widget>[
            Text('Eins', textDirection: TextDirection.ltr),
            Text('Zwei', textDirection: TextDirection.ltr),
          ],
        ),
      );
      expect(checkProbeNotEmpty(tester, probe(tester)), isEmpty);
      // Eine Sonde, der Texte fehlen (hier: leer), schlägt an.
      const TextProbe empty = TextProbe(
        texts: <ProbedText>[],
        view: Size(390, 844),
      );
      expect(checkProbeNotEmpty(tester, empty), hasLength(2));
      // Ohne Text im Baum (Symbol-Tafel ohne Schrift) ist nichts zu finden.
      await pump(tester, const SizedBox.shrink());
      expect(checkProbeNotEmpty(tester, empty), isEmpty);
    });

    testWidgets('L1K2: Gegenprobe: gleiche Anzahl, aber andere Texte ist ein '
        'Befund', (WidgetTester tester) async {
      await pump(
        tester,
        const Column(
          children: <Widget>[
            Text('Eins', textDirection: TextDirection.ltr),
            Text('Zwei', textDirection: TextDirection.ltr),
          ],
        ),
      );
      final TextProbe real = probe(tester);
      final TextProbe swapped = TextProbe(
        texts: <ProbedText>[real.texts.first, real.texts.first],
        view: real.view,
      );
      expect(swapped.texts.length, real.texts.length);
      final List<Finding> f = checkProbeNotEmpty(tester, swapped);
      expect(f, hasLength(1));
      expect(f.single.message, contains('"Zwei"'));
      expect(f.single.message, isNot(contains('"Eins"')));
    });

    testWidgets('Marker in einem inaktiven Tab ist ausgeschlossen', (
      WidgetTester tester,
    ) async {
      Widget tabs(int index) => IndexedStack(
        index: index,
        children: <Widget>[
          KeyedSubtree(key: mark, child: const SizedBox(width: 40, height: 40)),
          const SizedBox(width: 40, height: 40),
        ],
      );
      await pump(tester, tabs(0));
      expect(probeKeyedRects(prefix: 'overlay:'), contains(mark.value));
      await pump(tester, tabs(1));
      expect(probeKeyedRects(prefix: 'overlay:'), isNot(contains(mark.value)));
    });
  });

  _u3aMatrixTests(testWidgets, pump);
}

/// Gegenproben zu den Matrix-Anpassungen aus U3a: Scrollbereiche in Overlays
/// und Render-Ziele unter einer opaken Route.
void _u3aMatrixTests(
  void Function(String, Future<void> Function(WidgetTester)) testWidgets,
  Future<void> Function(WidgetTester, Widget, {Size? size}) pump,
) {
  group(
    'U3a: Scrollbereich in einem Overlay, Ziele unter einer opaken Route',
    () {
      testWidgets(
        'ein innerer Scrollbereich im Overlay ist kein Inhaltsbereich',
        (WidgetTester tester) async {
          final Widget list = SingleChildScrollView(
            key: PreviewKeys.scroll,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < 30; i++)
                  SizedBox(height: 100, child: Center(child: _tap(120, 48))),
              ],
            ),
          );
          Widget board({required bool innerScroll}) => Stack(
            children: <Widget>[
              Positioned.fill(child: list),
              if (innerScroll)
                Positioned(
                  left: 20,
                  top: 200,
                  width: 150,
                  height: 100,
                  child: KeyedSubtree(
                    key: PreviewKeys.bubble,
                    child: const SingleChildScrollView(
                      child: SizedBox(height: 400, child: Text('lang')),
                    ),
                  ),
                ),
            ],
          );
          await pump(tester, board(innerScroll: false));
          final int plain = (await scanAll(tester)).length;
          expect(plain, 1);
          await pump(tester, board(innerScroll: true));
          // Der Scrollbereich der Blase zählt nicht als eigener Inhaltsbereich:
          // nur der markierte Hauptbereich wird durchlaufen.
          expect((await scanAll(tester)).length, 1);
        },
      );

      testWidgets('ein Scrollbereich ohne Overlay bleibt im Scan (kein '
          'Ausblenden aus Versehen)', (WidgetTester tester) async {
        await pump(
          tester,
          Column(
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  key: PreviewKeys.scroll,
                  child: SizedBox(
                    height: 2000,
                    child: Center(child: _tap(48, 48)),
                  ),
                ),
              ),
              SizedBox(
                height: 120,
                child: SingleChildScrollView(
                  child: SizedBox(
                    height: 400,
                    child: Center(child: _tap(48, 48)),
                  ),
                ),
              ),
            ],
          ),
        );
        expect((await scanAll(tester)).length, 2);
      });

      testWidgets('Tap-Render-Ziele unter einer opaken Route zählen nicht als '
          'innere Ziele der Zeilen darüber', (WidgetTester tester) async {
        // Home mit einer scrollenden Liste (Ziel 48 × 48), darüber eine opake
        // Route mit einer Liste, deren Zeile größer ist.
        final GlobalKey<NavigatorState> nav = GlobalKey<NavigatorState>();
        setViewport(tester, Viewports.phone);
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: nav,
            home: Scaffold(
              body: ListView(
                children: <Widget>[
                  for (int i = 0; i < 10; i++)
                    SizedBox(height: 100, child: Center(child: _tap(48, 48))),
                ],
              ),
            ),
          ),
        );
        unawaited(
          nav.currentState!.push<void>(
            PageRouteBuilder<void>(
              opaque: true,
              pageBuilder:
                  (BuildContext c, Animation<double> a, Animation<double> b) =>
                      Scaffold(
                        body: ListView(
                          key: PreviewKeys.scroll,
                          children: <Widget>[
                            for (int i = 0; i < 10; i++)
                              SizedBox(
                                height: 100,
                                child: Semantics(
                                  button: true,
                                  label: 'Zeile $i',
                                  onTap: () {},
                                  child: const SizedBox(
                                    width: 390,
                                    height: 100,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final List<TapTarget> rows = tapTargets(tester)
            .where((TapTarget t) => t.label.startsWith('Zeile'))
            .toList();
        expect(rows, isNotEmpty);
        for (final TapTarget t in rows) {
          expect(
            t.rect.width,
            390,
            reason: '${t.label}: ganze Zeile, kein Ziel von darunter',
          );
        }
      });
    },
  );

  group('Sammelknoten (UI-V3-69, Re-Review M-3)', () {
    Widget labels(int n, double heightShare, {bool tappable = false}) => Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 360,
        height: 800 * heightShare,
        child: MergeSemantics(
          child: Column(
            children: <Widget>[
              for (int i = 0; i < n; i++)
                tappable
                    ? Semantics(
                        button: true,
                        label: 'Knopf $i',
                        onTap: () {},
                        child: const SizedBox(height: 20, width: 100),
                      )
                    : Text('Label $i'),
            ],
          ),
        ),
      ),
    );

    testWidgets('Normalfall: einzelne Labels und Knöpfe bleiben grün', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        Column(children: <Widget>[_tap(200, 48), const Text('Titel')]),
      );
      expect(checkNoCollectorNode(tester), isEmpty);
      // Zwei Zeilen auf kleiner Fläche (Titel und Meta): grün.
      await pump(tester, labels(2, 0.1));
      expect(checkNoCollectorNode(tester), isEmpty);
    });

    testWidgets('Gegenprobe: > 50 % Fläche mit mehrzeiligem Label wird rot', (
      WidgetTester tester,
    ) async {
      await pump(tester, labels(2, 0.7));
      expect(
        checkNoCollectorNode(tester).map((Finding f) => f.check),
        contains('Semantik-Sammelknoten'),
      );
    });

    testWidgets('Gegenprobe: 45 % Fläche mit drei Labels wird rot', (
      WidgetTester tester,
    ) async {
      await pump(tester, labels(3, 0.45));
      final List<Finding> f = checkNoCollectorNode(tester);
      expect(f, isNotEmpty);
      expect(f.first.message, contains('3 Labels verschmolzen'));
    });

    testWidgets(
      'Gegenprobe: zwei tippbare Kinder verschmolzen, kleine Fläche',
      (WidgetTester tester) async {
        await pump(tester, labels(2, 0.1, tappable: true));
        final List<Finding> f = checkNoCollectorNode(tester);
        expect(f, isNotEmpty);
        expect(f.first.message, contains('tippbare Kinder'));
        // Bei großer Schrift läuft Kriterium 3 weiter (Gegenprobe der
        // früheren Abschaltung bei scale > 1) ...
        final List<Finding> big = checkNoCollectorNode(tester, scale: 2);
        expect(big, isNotEmpty);
        expect(big.first.message, contains('tippbare Kinder'));
      },
    );

    testWidgets('bei Skalierung > 1 entfallen nur die Flächenkriterien', (
      WidgetTester tester,
    ) async {
      // ... die Flächenkriterien 1 und 2 aber nicht: großer Einzelknopf und
      // drei Labels auf großer Fläche bleiben bei 200 % grün, bei 100 % rot.
      await pump(tester, labels(2, 0.7));
      expect(checkNoCollectorNode(tester), isNotEmpty);
      expect(checkNoCollectorNode(tester, scale: 2), isEmpty);
      await pump(tester, labels(3, 0.45));
      expect(checkNoCollectorNode(tester), isNotEmpty);
      expect(checkNoCollectorNode(tester, scale: 2), isEmpty);
    });
  });

  group('Abschluss-Review R-AB (R-AB-3, R-AB-4, R-AB-6)', () {
    Widget bubbleOver(double left, double top, double w, double h) =>
        Positioned(
          left: left,
          top: top,
          width: w,
          height: h,
          child: KeyedSubtree(
            key: PreviewKeys.bubble,
            child: const SizedBox.expand(),
          ),
        );

    testWidgets('R-AB-3: Ziel dauerhaft unter overlay:bubble (kein Scrollweg) '
        'ist ein Befund', (WidgetTester tester) async {
      Widget board({required bool covered}) => Stack(
        children: <Widget>[
          SingleChildScrollView(
            key: PreviewKeys.scroll,
            child: Column(
              children: <Widget>[const SizedBox(height: 100), _tap(300, 48)],
            ),
          ),
          bubbleOver(0, covered ? 100 : 400, 400, 48),
        ],
      );
      await pump(tester, board(covered: true));
      expect(await checkReachability(tester), isNotEmpty);
      await pump(tester, board(covered: false));
      expect(await checkReachability(tester), isEmpty);
    });

    testWidgets('R-AB-3: Blase deckt ein Ziel nur in der Ruhelage; durch '
        'Nutzerscrollen frei erreichbar → kein Befund', (
      WidgetTester tester,
    ) async {
      // Ruhelage 0: das erste Ziel (y 0 … 48) liegt unter der Blase; weiter
      // unten ist die Liste frei, das Ziel scrollt aus dem Bereich der Blase.
      await pump(
        tester,
        Stack(
          children: <Widget>[
            SingleChildScrollView(
              key: PreviewKeys.scroll,
              padding: const EdgeInsets.only(top: 100, bottom: 900),
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < 6; i++) ...<Widget>[
                    _tap(300, 48),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
            bubbleOver(0, 90, 400, 70),
          ],
        ),
      );
      expect(await checkReachability(tester), isEmpty);
    });

    testWidgets('R-AB-3: Hit-Test in der Ruhelage bleibt hart', (
      WidgetTester tester,
    ) async {
      // Das Ziel steht in der Ruhelage frei laut Rechteck, wird aber von einem
      // Overlay-losen Deckel getroffen: der Hit-Test meldet es.
      await pump(
        tester,
        Stack(
          children: <Widget>[
            SingleChildScrollView(
              key: PreviewKeys.scroll,
              child: Column(children: <Widget>[_tap(300, 48)]),
            ),
            Positioned(
              left: 0,
              top: 0,
              width: 400,
              height: 48,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
              ),
            ),
          ],
        ),
      );
      expect(await checkReachability(tester), isNotEmpty);
    });

    testWidgets('R-AB-4: Eingabefeld mit grauer Schrift auf grauem Grund '
        'bleibt ein Befund', (WidgetTester tester) async {
      await pump(
        tester,
        ColoredBox(
          color: const Color(0xFF777777),
          child: Center(
            child: SizedBox(
              width: 300,
              child: TextField(
                controller: TextEditingController(text: 'Wert im Feld'),
                style: const TextStyle(color: Color(0xFF7A7A7A), fontSize: 20),
              ),
            ),
          ),
        ),
      );
      // Der Eingabewert steht im `EditableText`; die Sonde liest ihn mit.
      final List<Finding> f = checkTextContrast(probe(tester));
      expect(f, isNotEmpty);
      expect(f.map((Finding x) => x.message).join(), contains('Wert im Feld'));
    });

    testWidgets('R-AB-6: clipped() — Ziel in einem zweiten Scrollbereich ohne '
        'Scrollweg wird gegen ein festes Ziel geprüft', (
      WidgetTester tester,
    ) async {
      Widget board({required double gap}) => Stack(
        children: <Widget>[
          // Bereich A: lang, mit Scrollweg (Scan-Fenster).
          Positioned(
            left: 0,
            top: 0,
            width: 200,
            height: 300,
            child: SingleChildScrollView(
              key: PreviewKeys.scroll,
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < 12; i++) ...<Widget>[
                    _tap(150, 48),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
          // Bereich B: kürzer als die Fläche, kein Scrollweg.
          Positioned(
            left: 220,
            top: 400,
            width: 160,
            height: 200,
            child: SingleChildScrollView(child: _tap(150, 48)),
          ),
          // Festes Ziel im Abstand [gap] über dem Ziel in B.
          Positioned(left: 220, top: 400 - 48 - gap, child: _tap(150, 48)),
        ],
      );
      await pump(tester, board(gap: 2));
      final List<Finding> near = await checkTapTargetGaps(tester);
      expect(
        near.where((Finding f) => f.message.contains('220.0')),
        isNotEmpty,
        reason: 'Abstand 2 dp zwischen festem Ziel und Ziel in B: $near',
      );
      await pump(tester, board(gap: 8));
      final List<Finding> ok = await checkTapTargetGaps(tester);
      expect(ok.where((Finding f) => f.message.contains('220.0')), isEmpty);
    });

    group('checkTodayRow', () {
      Widget today({
        double rowBottom = 80,
        double primaryBottom = 88,
        double primaryLeft = 16,
        double primaryWidth = 358,
        bool withNav = true,
      }) => Stack(
        children: <Widget>[
          if (withNav)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 80,
              child: KeyedSubtree(
                key: PreviewKeys.nav,
                child: const SizedBox.expand(),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: rowBottom,
            height: 73,
            child: KeyedSubtree(
              key: PreviewKeys.primaryRow,
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: primaryLeft,
            bottom: primaryBottom,
            width: primaryWidth,
            height: 56,
            child: KeyedSubtree(
              key: PreviewKeys.primary,
              child: const SizedBox.expand(),
            ),
          ),
        ],
      );

      testWidgets('richtige Anordnung: kein Befund; jede Abweichung einzeln '
          'ein Befund', (WidgetTester tester) async {
        final Scenario s = _scenario();
        await pump(tester, today());
        expect(checkTodayRow(tester, s), isEmpty);
        // Reihe nicht bündig über der Leiste
        await pump(tester, today(rowBottom: 100, primaryBottom: 108));
        expect(
          checkTodayRow(tester, s).map((Finding f) => f.check),
          contains('Startleiste bündig über der Leiste'),
        );
        // Knopf nicht 8 dp über der Unterkante
        await pump(tester, today(primaryBottom: 100));
        expect(
          checkTodayRow(tester, s).map((Finding f) => f.check),
          contains('Startknopf 8 dp über der Unterkante der Reihe'),
        );
        // Knopf füllt die Reihe nicht (Seitenrand 16 dp)
        await pump(tester, today(primaryWidth: 280));
        expect(
          checkTodayRow(tester, s).map((Finding f) => f.check),
          contains('Startknopf füllt die Reihe (Seitenrand 16 dp)'),
        );
        await pump(tester, today(primaryLeft: 30, primaryWidth: 344));
        expect(
          checkTodayRow(tester, s).map((Finding f) => f.check),
          contains('Startknopf füllt die Reihe (Seitenrand 16 dp)'),
        );
      });

      testWidgets('ohne Leiste ist es nicht die Reihe von Heute (Onboarding, '
          'Fußleiste mit demselben Marker): kein Befund', (
        WidgetTester tester,
      ) async {
        await pump(tester, today(withNav: false, rowBottom: 20));
        expect(checkTodayRow(tester, _scenario()), isEmpty);
      });

      testWidgets('ohne Reihe (Heute D, ab 130 % Schrift) gibt es nichts zu '
          'prüfen', (WidgetTester tester) async {
        await pump(tester, const SizedBox());
        expect(checkTodayRow(tester, _scenario()), isEmpty);
      });
    });

    group('checkPrimary ab 130 % (Heute A)', () {
      testWidgets('bis 130 % muss der Marker da sein, danach nicht', (
        WidgetTester tester,
      ) async {
        final Scenario heute = Scenario(
          id: 'synthetisch',
          builder: (BuildContext c, ScenarioEnv e) => const SizedBox(),
          expectsPrimary: true,
          primaryBarBelowScale: 1.3,
        );
        await pump(tester, const SizedBox());
        expect(checkPrimary(tester, heute, scale: 1), isNotEmpty);
        expect(checkPrimary(tester, heute, scale: 1.29), isNotEmpty);
        expect(checkPrimary(tester, heute, scale: 1.3), isEmpty);
        expect(checkPrimary(tester, heute, scale: 2), isEmpty);
      });
    });
  });
}

class _Spinner extends StatefulWidget {
  const _Spinner();

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _c, child: const SizedBox(width: 10, height: 10));
}

class _FixedHead extends SliverPersistentHeaderDelegate {
  _FixedHead(this.h, this.child);
  final double h;
  final Widget child;

  @override
  double get minExtent => h;
  @override
  double get maxExtent => h;
  @override
  Widget build(BuildContext c, double shrink, bool overlaps) =>
      SizedBox(height: h, child: child);
  @override
  bool shouldRebuild(covariant _FixedHead old) => false;
}
