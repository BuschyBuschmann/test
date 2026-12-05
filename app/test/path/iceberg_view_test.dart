// Eisberg je Phase (V3-6; Brief 7.6, E-V3-1 bis E-V3-4, 8, 9): Reiter,
// Startreiter, Manny, Karte unten, Ziel-Reiter, Spielplan bei zu langer Phase,
// Bild (vorhanden, fehlt, Fehler, einmal dekodiert), Hoher Kontrast,
// Labels → Liste ab 130 %, Tipp zum nächsten Mittelpunkt, Spiegelung, kein
// seitliches Scrollen bei 6 Phasen.
import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:curaone/dev/scenario_core.dart' show ScenarioEnv;
import 'package:curaone/dev/scenarios_iceberg.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/manny_occasions.dart' show MannyPose;
import 'package:curaone/logic/path_generator.dart';
import 'package:curaone/logic/path_model.dart';
import 'package:curaone/logic/path_view_model.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/theme/iceberg_route.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/path/iceberg/goal_tab.dart';
import 'package:curaone/ui/path/iceberg/iceberg_card.dart';
import 'package:curaone/ui/path/iceberg/iceberg_path_view.dart';
import 'package:curaone/ui/path/iceberg/iceberg_scene.dart';
import 'package:curaone/ui/path/iceberg/phase_tabs.dart';
import 'package:curaone/ui/path/path_host.dart';
import 'package:curaone/ui/path/schedule/finale_card.dart';
import 'package:curaone/ui/path/schedule/week_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

final LocalDay _today = LocalDay.from(ScenarioEnv.defaultNow);

/// Beispielpfad: [days] seit der Verletzung, [done] erledigte Units.
PathViewModel _sample({int days = 30, List<String> done = const <String>[]}) =>
    PathViewModel.fromProgress(
      computePathProgress(
        injuryDate: _today.addDays(-days),
        today: _today,
        completedUnitIds: done,
      ),
    );

List<String> _beforeBoss() => <String>[
  for (final PathUnit u in kSamplePath)
    if (u.kind != UnitKind.boss) u.id,
];

class _Calls {
  int today = 0;
  int manny = 0;
  final List<String> hints = <String>[];
  int scrolls = 0;
}

Future<_Calls> _pump(
  WidgetTester tester,
  PathViewModel model, {
  Size size = Viewports.phone,
  double scale = 1,
  bool hc = false,
  bool rm = false,
  Brightness brightness = Brightness.light,
}) async {
  setViewport(tester, size);
  final _Calls calls = _Calls();
  final GlobalKey manny = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: CuraTheme.build(brightness: brightness, highContrast: hc),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(scale),
          highContrast: hc,
          disableAnimations: rm,
        ),
        child: Scaffold(
          body: IcebergPathView(
            model: model,
            header: PathHeaderData(
              title: S.weekTitle(5),
              phaseLine: S.phaseLine(2, S.injuryShortAcl),
              streakCount: 12,
              streakFrozen: false,
              freezes: 2,
            ),
            host: PathHost(
              onOpenToday: () => calls.today++,
              onMannyTap: () => calls.manny++,
              onHint: (String id, Rect _) => calls.hints.add(id),
              onUserScroll: () => calls.scrolls++,
              mannyPose: MannyPose.neutral,
              mannyKey: manny,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

Finder _tab(PathViewModel m, int i) =>
    find.bySemanticsLabel(phaseTabSemantics(m.tabs[i], i, m.tabs.length));

int _selected(WidgetTester tester) =>
    tester.widget<PhaseTabs>(find.byType(PhaseTabs)).selected;

double _page(WidgetTester tester) => tester
    .widget<PageView>(find.byKey(const ValueKey<String>('iceberg-pages')))
    .controller!
    .page!;

final Finder _manny = find.byKey(const ValueKey<String>('path-manny'));

/// Zählt das Laden des Bildes (je Aufruf von `loadImage` eine Dekodierung).
class _CountingImage extends AssetImage {
  const _CountingImage(super.assetName);

  static int loads = 0;

  @override
  ImageStreamCompleter loadImage(
    AssetBundleImageKey key,
    ImageDecoderCallback decode,
  ) {
    loads++;
    return super.loadImage(key, decode);
  }
}

/// Ein Bild, das beim Laden einen Fehler meldet.
class _BrokenImage extends ImageProvider<_BrokenImage> {
  const _BrokenImage();

  @override
  Future<_BrokenImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_BrokenImage>(this);

  @override
  ImageStreamCompleter loadImage(
    _BrokenImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    Future<ImageInfo>.error(StateError('kaputt')),
  );
}

/// Lädt [provider] echt (außerhalb von FakeAsync) in den Bild-Cache.
Future<void> _precache(WidgetTester tester, ImageProvider provider) async {
  await tester.runAsync(() {
    final Completer<void> done = Completer<void>();
    final ImageStream s = provider.resolve(ImageConfiguration.empty);
    s.addListener(
      ImageStreamListener(
        (ImageInfo _, bool _) {
          if (!done.isCompleted) done.complete();
        },
        onError: (Object _, StackTrace? _) {
          if (!done.isCompleted) done.complete();
        },
      ),
    );
    return done.future;
  });
}

void main() {
  tearDown(() => IcebergImageSource.debugProviderOverride = null);

  group('Reiter (UI-V3-47a)', () {
    testWidgets('Semantik: Tab-Rolle, Zustand, „Phase 2, aktuell, Reiter 2 '
        'von 4“; Startreiter = aktuelle Phase', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel m = _sample();
      await _pump(tester, m);
      expect(_selected(tester), 1);
      final SemanticsNode n = tester.getSemantics(
        find.bySemanticsLabel('Phase 2, aktuell, Reiter 2 von 4'),
      );
      final SemanticsData d = n.getSemanticsData();
      expect(d.role, SemanticsRole.tab);
      expect(d.flagsCollection.isSelected, Tristate.isTrue);
      expect(d.hasAction(SemanticsAction.tap), isTrue);
      expect(
        find.bySemanticsLabel('Phase 1, geschafft, Reiter 1 von 4'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Phase 3, gesperrt, Reiter 3 von 4'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(S.goalTabLabel(S.statusLocked, 4, 4)),
        findsOneWidget,
      );
      sem.dispose();
    });

    testWidgets('Tipp und Wischen bleiben synchron', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel m = _sample();
      await _pump(tester, m);
      await tester.tap(_tab(m, 2));
      await tester.pumpAndSettle();
      expect(_selected(tester), 2);
      expect(_page(tester), 2);
      // Wischen nach rechts: zurück zu Phase 2.
      await tester.fling(
        find.byKey(const ValueKey<String>('iceberg-pages')),
        const Offset(300, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(_page(tester), 1);
      expect(_selected(tester), 1);
      sem.dispose();
    });

    testWidgets('Pfeiltasten wechseln Reiter und Fokus', (
      WidgetTester tester,
    ) async {
      final PathViewModel m = _sample();
      await _pump(tester, m);
      // Fokus auf den gewählten Reiter.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      for (
        int i = 0;
        i < 40 &&
            !(FocusManager.instance.primaryFocus?.debugLabel ?? '').startsWith(
              'Reiter',
            );
        i++
      ) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Reiter 1');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_selected(tester), 1);
      expect(_page(tester), 1);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Reiter 2');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_selected(tester), 2);
      expect(_page(tester), 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(_selected(tester), 0);
      expect(_page(tester), 0);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Reiter 1');
    });

    testWidgets('Bewegung reduzieren: kein Schieben, Überblendung ≤ 120 ms', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel m = _sample();
      await _pump(tester, m, rm: true);
      await tester.tap(_tab(m, 0));
      await tester.pump();
      // Die Seite steht sofort (keine Schiebeanimation).
      expect(_page(tester), 0);
      await tester.pump(const Duration(milliseconds: 121));
      expect(tester.binding.transientCallbackCount, 0);
      final FadeTransition fade = tester.widget(
        find
            .ancestor(
              of: find.byKey(const ValueKey<String>('iceberg-pages')),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, 1);
      sem.dispose();
    });

    testWidgets('6 Phasen: Reiterreihe scrollt, die Seite nie seitlich', (
      WidgetTester tester,
    ) async {
      for (final Size size in <Size>[Viewports.phone, Viewports.small]) {
        final PathViewModel m = const IcebergPhaseDemo(
          weeks: <int>[4, 4, 4, 4, 4, 4],
          current: 4,
        ).model(_today);
        await _pump(tester, m, size: size);
        expect(tester.takeException(), isNull);
        final ScrollableState row = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(PhaseTabs),
            matching: find.byType(Scrollable),
          ),
        );
        expect(row.position.axis, Axis.horizontal);
        expect(row.position.maxScrollExtent, greaterThan(0));
        // Der gewählte Reiter ist sichtbar.
        final Rect sel = tester.getRect(
          find.bySemanticsLabel(phaseTabSemantics(m.tabs[3], 3, 7)),
        );
        expect(sel.left, greaterThanOrEqualTo(0));
        expect(sel.right, lessThanOrEqualTo(size.width));
        // Kein Element des Kopfs oder der Karte ragt seitlich hinaus.
        for (final Finder f in <Finder>[
          find.byType(PhaseTabs),
          find.byType(IcebergCard),
        ]) {
          final Rect r = tester.getRect(f);
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(size.width));
        }
        // Vertikale Scrollbereiche der Szene haben die Bildschirmbreite.
        for (final Element e in find.byType(SingleChildScrollView).evaluate()) {
          final SingleChildScrollView v = e.widget as SingleChildScrollView;
          if (v.scrollDirection != Axis.vertical) continue;
          expect(tester.getSize(find.byWidget(v)).width, size.width);
        }
      }
    }, semanticsEnabled: true);
  });

  group('Startreiter, Manny, Karte (UI-V3-46, UI-V3-47)', () {
    testWidgets('Manny nur im Reiter der aktuellen Phase', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel m = _sample();
      final _Calls calls = await _pump(tester, m);
      expect(_manny, findsOneWidget);
      await tester.tap(_manny);
      expect(calls.manny, 1);
      await tester.tap(_tab(m, 0));
      await tester.pumpAndSettle();
      expect(_manny, findsNothing);
      await tester.tap(_tab(m, 2));
      await tester.pumpAndSettle();
      expect(_manny, findsNothing);
      sem.dispose();
    });

    testWidgets('Karte je Reiterzustand; „Zur aktuellen Phase“', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel m = _sample();
      final _Calls calls = await _pump(tester, m);
      final Finder card = find.byType(IcebergCard);
      Finder inCard(String t) =>
          find.descendant(of: card, matching: find.text(t));
      expect(inCard(S.unitTrainingDay(1)), findsOneWidget);
      expect(inCard(S.icebergWeekLine(5, 0, 4)), findsOneWidget);
      expect(inCard(S.start), findsOneWidget);
      await tester.tap(inCard(S.start));
      expect(calls.today, 1);

      await tester.tap(_tab(m, 0));
      await tester.pumpAndSettle();
      expect(inCard(S.phaseDoneWeeks(1, 4)), findsOneWidget);
      expect(inCard(S.start), findsNothing);
      expect(inCard(S.toCurrentPhase), findsOneWidget);
      await tester.tap(inCard(S.toCurrentPhase));
      await tester.pumpAndSettle();
      expect(_selected(tester), 1);
      expect(_page(tester), 1);

      await tester.tap(_tab(m, 2));
      await tester.pumpAndSettle();
      expect(inCard(S.phaseComesInWeek(3, 9)), findsOneWidget);
      expect(inCard(S.toCurrentPhase), findsOneWidget);

      await tester.tap(_tab(m, 3));
      await tester.pumpAndSettle();
      expect(inCard(S.unitBoss), findsOneWidget);
      expect(inCard(S.start), findsNothing);
      expect(inCard(S.toCurrentPhase), findsOneWidget);
      // Untertitel im Kopf folgt dem Reiter.
      expect(
        find.text(S.labelWithMeta(S.unitBoss, S.injuryShortAcl)),
        findsOneWidget,
      );
      sem.dispose();
    });

    testWidgets('Ziel-Reiter: gesperrt (ansehbar), heute (Startreiter, '
        'Starten, Manny freudig), geschafft', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      // gesperrt
      PathViewModel m = _sample();
      await _pump(tester, m);
      await tester.tap(_tab(m, 3));
      await tester.pumpAndSettle();
      expect(find.byType(GoalTab), findsOneWidget);
      expect(find.text(S.rtsAfterPhase(3)), findsOneWidget);
      expect(tester.widget<FinaleCard>(find.byType(FinaleCard)).trophy, isTrue);
      // heute
      m = _sample(days: 200, done: _beforeBoss());
      final _Calls calls = await _pump(tester, m);
      expect(_selected(tester), 3);
      expect(find.text(S.rtsLastTraining), findsOneWidget);
      expect(find.text(S.allPhasesDone(3)), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(IcebergCard),
          matching: find.text(S.start),
        ),
      );
      expect(calls.today, 1);
      final Image goalManny = tester.widget<Image>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('goal-manny')),
          matching: find.byType(Image),
        ),
      );
      expect((goalManny.image as AssetImage).assetName, contains('freudig'));
      // geschafft
      m = _sample(
        days: 200,
        done: <String>[for (final PathUnit u in kSamplePath) u.id],
      );
      await _pump(tester, m);
      expect(_selected(tester), 3);
      expect(find.text(S.doneTitle), findsOneWidget);
      expect(find.text(S.bossDone), findsOneWidget);
      sem.dispose();
    });

    testWidgets('Phase mit 13 Wochen: Spielplan der Phase mit Hinweis', (
      WidgetTester tester,
    ) async {
      final PathViewModel m = const IcebergPhaseDemo(
        weeks: <int>[4, 13, 4],
        current: 2,
        doneInCurrent: 9,
      ).model(_today);
      await _pump(tester, m);
      expect(_selected(tester), 1);
      expect(find.byType(WeekTable), findsOneWidget);
      expect(find.text(S.phaseTooLongHint(13)), findsOneWidget);
      expect(find.byType(IcebergScene), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Szene (UI-V3-42 bis UI-V3-45, 47b, 49, 50)', () {
    testWidgets('gerade Phasen gespiegelt, ungerade nicht', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel m = _sample();
      await _pump(tester, m);
      double flipX() => tester
          .widget<Transform>(find.byKey(const ValueKey<String>('iceberg-flip')))
          .transform
          .storage[0];
      expect(flipX(), -1);
      await tester.tap(_tab(m, 0));
      await tester.pumpAndSettle();
      expect(flipX(), 1);
      sem.dispose();
    });

    testWidgets('Bild vorhanden: Bild statt Code; einmal dekodiert und von '
        'allen Seiten geteilt', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      _CountingImage.loads = 0;
      const ImageProvider image = _CountingImage(IcebergImageSource.asset);
      IcebergImageSource.debugProviderOverride = image;
      await _precache(tester, image);
      final PathViewModel m = _sample();
      await _pump(tester, m);
      expect(IcebergImageSource.debugLiveCount, 1);
      final Finder raw = find.byKey(const ValueKey<String>('iceberg-image'));
      expect(raw, findsOneWidget);
      expect(find.byKey(const ValueKey<String>('iceberg-code')), findsNothing);
      final Object? first = tester.widget<RawImage>(raw).image;
      for (final int i in <int>[0, 2, 1]) {
        await tester.tap(_tab(m, i));
        await tester.pumpAndSettle();
        expect(identical(tester.widget<RawImage>(raw).image, first), isTrue);
      }
      expect(_CountingImage.loads, 1);
      expect(IcebergImageSource.debugLiveCount, 1);
      sem.dispose();
    });

    testWidgets('Bild fehlt oder Fehler: Code-Eisberg ohne Meldung', (
      WidgetTester tester,
    ) async {
      for (final ImageProvider p in <ImageProvider>[
        const AssetImage('assets/eisberg/fehlt.webp'),
        const _BrokenImage(),
      ]) {
        IcebergImageSource.debugProviderOverride = p;
        await _precache(tester, p);
        await _pump(tester, _sample());
        await tester.runAsync(IcebergImageSource.debugAllSettled);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('iceberg-code')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('iceberg-image')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('Hoher Kontrast: immer Code-Eisberg, auch mit Bild', (
      WidgetTester tester,
    ) async {
      const ImageProvider image = AssetImage(IcebergImageSource.asset);
      IcebergImageSource.debugProviderOverride = image;
      await _precache(tester, image);
      await _pump(tester, _sample(), hc: true);
      expect(
        find.byKey(const ValueKey<String>('iceberg-code')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('iceberg-image')), findsNothing);
      expect(IcebergImageSource.debugLiveCount, 0);
    });

    testWidgets('320 dp, eingebettet: Label folgt dem Scrollen des äußeren '
        'Bereichs, ganz sichtbar oder aus (G-1)', (WidgetTester tester) async {
      final Finder label = find.byKey(const ValueKey<String>('iceberg-label'));
      for (final double scale in <double>[1, 1.3]) {
        await _pump(tester, _sample(), size: Viewports.small, scale: scale);
        final ScrollPosition pos = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byKey(ProbeKeys.scroll),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        final double headerBottom = tester
            .getRect(find.byKey(ProbeKeys.header))
            .bottom;
        // Ganz oben (pixels = 0) liegt das Label ganz unter dem Kopf: da.
        pos.jumpTo(0);
        await tester.pumpAndSettle();
        expect(label, findsOneWidget, reason: '$scale: pixels 0');
        final double contentTop = tester.getRect(label).top;
        expect(contentTop, greaterThanOrEqualTo(headerBottom - 0.5));
        int shown = 1;
        int hidden = 0;
        for (final double to in <double>[10, 20, 40, 80, 120, 0]) {
          pos.jumpTo(to.clamp(pos.minScrollExtent, pos.maxScrollExtent));
          await tester.pumpAndSettle();
          final bool fits = contentTop - pos.pixels >= headerBottom - 0.5;
          expect(
            label.evaluate().isNotEmpty,
            fits,
            reason:
                '$scale: pixels ${pos.pixels}: Label ${fits ? "fehlt" : "als Reststreifen"}',
          );
          if (fits) {
            expect(
              tester.getRect(label).top,
              greaterThanOrEqualTo(headerBottom - 0.5),
            );
            shown++;
          } else {
            hidden++;
          }
        }
        // Nicht leer: beide Zustände wurden tatsächlich geprüft.
        expect(shown, greaterThan(1), reason: '$scale');
        expect(hidden, greaterThan(0), reason: '$scale');
        // Echte Geste: nach oben ziehen blendet aus, zurück blendet ein.
        await tester.drag(find.byKey(ProbeKeys.scroll), const Offset(0, -60));
        await tester.pumpAndSettle();
        expect(label, findsNothing, reason: '$scale: nach Drag');
        await tester.drag(find.byKey(ProbeKeys.scroll), const Offset(0, 400));
        await tester.pumpAndSettle();
        expect(label, findsOneWidget, reason: '$scale: zurück');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('320 dp: das Gipfel-Label ist ganz sichtbar oder ausgeblendet, '
        'kein Reststreifen unter dem Kopf (G-1)', (WidgetTester tester) async {
      await _pump(tester, _sample(), size: Viewports.small);
      final Finder label = find.byKey(const ValueKey<String>('iceberg-label'));
      final Rect header = tester.getRect(find.byKey(ProbeKeys.header));
      // Das Label ist Teil der Seite unter dem Kopf.
      if (label.evaluate().isNotEmpty) {
        expect(
          tester.getRect(label).top,
          greaterThanOrEqualTo(header.bottom - 0.5),
          reason: 'Label sichtbar: nicht unter dem Kopf',
        );
      }
      // Gegenprobe: im Bildschirm ohne Verdeckung (Standardhandy) bleibt es.
      await _pump(tester, _sample());
      expect(label, findsOneWidget);
    });

    testWidgets('Labels bis 130 %, darüber die Liste der Meilensteine', (
      WidgetTester tester,
    ) async {
      final Finder label = find.byKey(const ValueKey<String>('iceberg-label'));
      final Finder list = find.byKey(
        const ValueKey<String>('iceberg-milestones'),
      );
      await _pump(tester, _sample(), scale: 1.3);
      // Auf die aktuelle Woche gescrollt liegt das Label teilweise über dem
      // Rand und entfällt (G-1); nach oben gescrollt ist es da.
      await tester.drag(find.byKey(ProbeKeys.scroll), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(label, findsOneWidget);
      expect(list, findsNothing);
      for (final double scale in <double>[1.4, 2]) {
        await _pump(tester, _sample(), scale: scale);
        expect(label, findsNothing, reason: '$scale');
        expect(list, findsOneWidget, reason: '$scale');
        expect(tester.takeException(), isNull);
        // Die Liste lässt sich über die Karte scrollen.
        await tester.scrollUntilVisible(
          list,
          50,
          scrollable: find
              .descendant(
                of: find.byKey(ProbeKeys.scroll),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        final Rect l = tester.getRect(list);
        final Rect c = tester.getRect(find.byType(IcebergCard));
        expect(l.bottom, lessThanOrEqualTo(c.top + 0.5), reason: '$scale');
      }
    });

    testWidgets('Tipp auf überlappende Hit-Areas gilt dem nächsten '
        'Mittelpunkt (E-V3-3)', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel m = const IcebergPhaseDemo(
        weeks: <int>[12, 4],
        current: 1,
      ).model(_today);
      final _Calls calls = await _pump(tester, m);
      Offset center(int week) => tester.getCenter(
        find.bySemanticsLabel(S.nodeLabel(week, S.statusLocked)),
      );
      final Offset a = center(10);
      final Offset b = center(11);
      expect((a - b).distance, lessThan(48));
      // 30 % des Weges von 11 nach 10: in beiden Hit-Areas, näher an 11.
      await tester.tapAt(b + (a - b) * 0.3);
      await tester.pump();
      expect(calls.hints.last, m.phases[0].weeks[10].days.first.id);
      await tester.tapAt(b + (a - b) * 0.7);
      await tester.pump();
      expect(calls.hints.last, m.phases[0].weeks[9].days.first.id);
      sem.dispose();
    });

    testWidgets('Ein alter Zeigerpunkt lenkt eine spätere Aktivierung per '
        'Screenreader nicht um (MINOR-4)', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel m = const IcebergPhaseDemo(
        weeks: <int>[12, 4],
        current: 1,
      ).model(_today);
      final _Calls calls = await _pump(tester, m);
      Offset center(int week) => tester.getCenter(
        find.bySemanticsLabel(S.nodeLabel(week, S.statusLocked)),
      );
      final Offset b = center(11);
      // Zeiger auf Knoten 11, aber ohne Tipp (Abbruch bzw. Wischen): der
      // Zeigerpunkt darf danach nicht mehr gelten.
      final TestGesture g = await tester.startGesture(b);
      await g.cancel();
      await tester.pump();
      await tester.dragFrom(b, const Offset(0, -80));
      await tester.pump();
      final int before = calls.hints.length;
      // Screenreader aktiviert Knoten 10: es muss Knoten 10 sein.
      tester.semantics.tap(
        find.semantics.byLabel(S.nodeLabel(10, S.statusLocked)),
      );
      await tester.pump();
      expect(calls.hints.length, before + 1);
      expect(calls.hints.last, m.phases[0].weeks[9].days.first.id);
      sem.dispose();
    });

    testWidgets('Knoten: heutige Woche → Heute, sonst Hinweis; Fahne erklärt '
        'sich; Reihenfolge nach Woche', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel m = _sample();
      final _Calls calls = await _pump(tester, m);
      await tester.tap(find.bySemanticsLabel(S.nodeWeekProgress(5, 0, 4)));
      expect(calls.today, 1);
      await tester.tap(find.bySemanticsLabel(S.nodeLabel(7, S.statusLocked)));
      expect(calls.hints.last, 'w7-d1');
      await tester.tap(find.bySemanticsLabel(S.hintPhaseEndComesInWeek(8)));
      expect(calls.hints.last, 'p2-end');
      // Traversal: Woche 5 … 8, dann die Fahne.
      final List<String> order = <String>[];
      void walk(SemanticsNode n) {
        final String l = n.getSemanticsData().label;
        if (l.startsWith('Woche ') && l.contains(',') ||
            l.startsWith('Phasen-Abschluss')) {
          order.add(l);
        }
        n.visitChildren((SemanticsNode c) {
          walk(c);
          return true;
        });
      }

      final SemanticsNode root = tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!;
      // Reihenfolge nach Traversal (Sortierschlüssel der Knoten).
      final List<SemanticsNode> scene = <SemanticsNode>[];
      void collect(SemanticsNode n) {
        final List<SemanticsNode> kids = n.debugListChildrenInOrder(
          DebugSemanticsDumpOrder.traversalOrder,
        );
        for (final SemanticsNode c in kids) {
          final String l = c.getSemanticsData().label;
          if ((l.startsWith('Woche ') && l.contains(',')) ||
              l.startsWith('Phasen-Abschluss')) {
            scene.add(c);
          }
          collect(c);
        }
      }

      collect(root);
      walk(root);
      expect(
        scene.map((SemanticsNode n) => n.getSemanticsData().label).toList(),
        <String>[
          S.nodeWeekProgress(5, 0, 4),
          S.nodeLabel(6, S.statusLocked),
          S.nodeLabel(7, S.statusLocked),
          S.nodeLabel(8, S.statusLocked),
          S.hintPhaseEndComesInWeek(8),
        ],
      );
      expect(order, hasLength(5));
      sem.dispose();
    });

    testWidgets('320 dp: der aktuelle Knoten ist sichtbar, die Szene scrollt '
        'nur vertikal', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await _pump(tester, _sample(), size: Viewports.small);
      final Rect node = tester.getRect(
        find.bySemanticsLabel(S.nodeWeekProgress(5, 0, 4)),
      );
      final Rect card = tester.getRect(find.byType(IcebergCard));
      final Rect tabs = tester.getRect(find.byType(PhaseTabs));
      expect(node.top, greaterThanOrEqualTo(tabs.bottom));
      expect(node.bottom, lessThanOrEqualTo(card.top));
      expect(tester.takeException(), isNull);
      sem.dispose();
    });
  });

  test('genau ein Eisberg-Asset in pubspec.yaml (UI-V3-47b)', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(RegExp(r'assets/eisberg/[^\s]+').allMatches(pubspec).length, 1);
    expect(pubspec, contains(IcebergImageSource.asset));
    expect(IcebergRoute.stations, hasLength(12));
  });
}
