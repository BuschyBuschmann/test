// Übungsbilder beim Patienten (F2-9c2; Brief E-V3-12, 7; UI-L8-35 bis -38):
// Liste (Kachel 48 dp), Übungsdetail (Bilder untereinander, Beschreibung,
// Angaben, Belastungshinweis), Session (Titelbild), Zustände Laden, Fehler,
// offline, Alt-Text, Datenschutz. Die echte `CuraApp` mit Sitzung und
// `FakePatientBackend`; Bilder sind synthetische Testdateien.
import 'dart:async';
import 'dart:io';

import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/state/exercise_image_store.dart';
import 'package:curaone/ui/components/exercise_image_tile.dart';
import 'package:curaone/ui/components/exercise_image_view.dart';
import 'package:curaone/ui/exercise_images/patient_exercise_images.dart';
import 'package:curaone/ui/session/session_screen.dart';
import 'package:curaone/ui/today/components/exercise_detail_sheet.dart';
import 'package:curaone/ui/today/today_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_rig.dart';
import '../support/framework_builders.dart';
import '../support/precache_images.dart';
import '../support/pump_app.dart';

const String pathA1 = 'pr/ex-a/i1.jpg';
const String pathA2 = 'pr/ex-a/i2.jpg';

ExerciseImageRef imgA1() => const ExerciseImageRef(
  id: 'i1',
  path: pathA1,
  position: 0,
  altText: 'Startposition, Knie gebeugt',
);
ExerciseImageRef imgA2() =>
    const ExerciseImageRef(id: 'i2', path: pathA2, position: 1);

/// Übung a mit zwei Bildern und Belastungshinweis, Übung b ohne Bild.
Framework withImages({bool images = true}) {
  final Framework base = sampleFramework(
    plan0: plan(
      items: <PlanItem>[
        const PlanItem(
          id: 'a',
          phaseId: 'ph1',
          exerciseId: 'ex-a',
          position: 0,
          sets: 3,
          reps: 10,
          loadNote: 'Nur bis zur Schmerzgrenze',
        ),
        item('b', position: 1, durationSec: 30, sets: 2, pauseSec: 30),
      ],
    ),
  );
  if (!images) return base;
  return base.copyWith(
    exercises: <Exercise>[
      for (final Exercise e in base.exercises)
        e.id == 'ex-a' ? e.withImages(<ExerciseImageRef>[imgA1(), imgA2()]) : e,
    ],
  );
}

void main() {
  late Rig r;
  late Uint8List png;

  setUpAll(() {
    png = File('test/fixtures/images/plain.png').readAsBytesSync();
  });

  Future<void> pumpToday(
    WidgetTester tester, {
    Framework? fw,
    void Function(Rig rig)? configure,
    bool files = true,
    double textScale = 1,
  }) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.runAsync(() async {
      r = Rig(fw: fw ?? withImages());
      if (files) {
        r.backend.imageFiles[pathA1] = png;
        r.backend.imageFiles[pathA2] = png;
      }
      configure?.call(r);
      await r.bind();
      await r.controller.idle;
      await r.restart();
    });
    addTearDown(() => r.dispose());
    await pumpCura(
      tester,
      r.controller,
      session: r.session,
      textScale: textScale,
    );
    expect(find.byType(TodayScreen), findsOneWidget);
  }

  /// Lässt Abrufe und Dekodieren fertig werden.
  Future<void> loaded(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await precacheImages(tester);
  }

  Finder row(String id) => find.byKey(ValueKey<String>('exercise:$id'));
  Finder tileIn(String id) =>
      find.descendant(of: row(id), matching: find.byType(ExerciseImageTile));

  Future<void> openDetail(WidgetTester tester, String id, String name) async {
    final Finder label = find.descendant(
      of: row(id),
      matching: find.text(name),
    );
    await tester.ensureVisible(label);
    await tester.pumpAndSettle();
    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(find.byType(PlanExerciseDetailSheet), findsOneWidget);
  }

  Finder inSheet(Finder f) =>
      find.descendant(of: find.byType(PlanExerciseDetailSheet), matching: f);

  testWidgets('„Alles löschen“ bzw. Bindungsverlust leert auch die dekodierten '
      'kleinen Fassungen (ImageCache)', (WidgetTester tester) async {
    await pumpToday(tester);
    await loaded(tester);
    final ImageCache cache = PaintingBinding.instance.imageCache;
    final Finder image = find.descendant(
      of: tileIn('a'),
      matching: find.byType(Image),
    );
    final ImageProvider shown = tester.widget<Image>(image).image;
    expect(shown, isA<ResizeImage>());
    final Object key = (await tester.runAsync(
      () => shown.obtainKey(ImageConfiguration.empty),
    ))!;
    expect(cache.containsKey(key), isTrue);
    r.session.images.clear();
    expect(cache.containsKey(key), isFalse);
    expect(cache.currentSize, 0);
    expect(cache.liveImageCount, 0);
    await tester.pump();
    expect(cache.containsKey(key), isFalse, reason: 'auch nach dem Neubau');
  });

  group('Liste', () {
    testWidgets('hat eine Übung ein Bild, zeigen alle Zeilen eine Kachel '
        '(ohne Bild der Rückfall) und keine Nummer', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await loaded(tester);
      expect(find.byType(ExerciseImageTile), findsNWidgets(2));
      expect(
        find.descendant(of: tileIn('a'), matching: find.byType(Image)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tileIn('b'), matching: find.byType(Image)),
        findsNothing,
        reason: 'Übung b hat kein Bild: Rückfall',
      );
      expect(
        find.descendant(of: row('a'), matching: find.text(S.countLabel(1))),
        findsNothing,
      );
      expect(
        tester.getSize(tileIn('a')),
        const Size.square(48),
        reason: 'Kachel 48 dp',
      );
      // Die Zeile bleibt bedienbar, Name und Meta wie im Bestand.
      expect(
        find.descendant(of: row('b'), matching: find.text('Übung b')),
        findsOneWidget,
      );
      await disposeApp(tester);
    });

    testWidgets('kein Bild bei keiner Übung: Nummern bleiben, keine Kacheln', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester, fw: withImages(images: false));
      await loaded(tester);
      expect(find.byType(ExerciseImageTile), findsNothing);
      expect(
        find.descendant(of: row('a'), matching: find.text(S.countLabel(1))),
        findsOneWidget,
      );
      expect(r.backend.downloads, isEmpty);
      await disposeApp(tester);
    });

    testWidgets('Laden: Rückfall ohne Ring und ohne Text; danach das Bild', (
      WidgetTester tester,
    ) async {
      final Completer<void> gate = Completer<void>();
      await pumpToday(
        tester,
        configure: (Rig rig) => rig.backend.beforeDownload = (_) => gate.future,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.descendant(of: tileIn('a'), matching: find.byType(Image)),
        findsNothing,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      gate.complete();
      await loaded(tester);
      expect(
        find.descendant(of: tileIn('a'), matching: find.byType(Image)),
        findsOneWidget,
      );
      await disposeApp(tester);
    });

    for (final (String, Object) c in <(String, Object)>[
      ('Fehler', const BackendFailure(FailureKind.rejected, httpStatus: 404)),
      ('offline', const BackendFailure(FailureKind.unreachable)),
    ]) {
      testWidgets('${c.$1}: Rückfall, kein Fehlertext, Zeile bedienbar', (
        WidgetTester tester,
      ) async {
        await pumpToday(
          tester,
          configure: (Rig rig) => rig.backend.downloadError = c.$2,
        );
        await loaded(tester);
        expect(
          find.descendant(of: tileIn('a'), matching: find.byType(Image)),
          findsNothing,
        );
        expect(find.text(S.exerciseImageFailed), findsNothing);
        expect(find.text(S.exerciseImageOffline), findsNothing);
        await openDetail(tester, 'b', 'Übung b');
        expect(tester.takeException(), isNull);
        await disposeApp(tester);
      });
    }
  });

  group('Detail', () {
    testWidgets('Bilder untereinander mit Label, Beschreibung, Angaben und '
        'Belastungshinweis', (WidgetTester tester) async {
      await pumpToday(tester);
      await loaded(tester);
      await openDetail(tester, 'a', 'Übung a');
      await loaded(tester);
      final Finder views = inSheet(find.byType(ExerciseImageView));
      expect(views, findsNWidgets(2));
      expect(
        tester.getTopLeft(views.at(1)).dy,
        greaterThan(tester.getBottomLeft(views.at(0)).dy),
        reason: 'untereinander',
      );
      expect(
        tester.getSize(views.at(0)).height,
        lessThanOrEqualTo(280),
        reason: 'höchstens 280 dp',
      );
      // Alt-Text bzw. Name der Übung im Label.
      expect(
        find.bySemanticsLabel(
          S.exerciseImageLabel(1, 2, 'Startposition, Knie gebeugt'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(S.exerciseImageLabel(2, 2, 'Übung a')),
        findsOneWidget,
      );
      expect(inSheet(find.text('Beschreibung a')), findsOneWidget);
      expect(inSheet(find.text('Band')), findsOneWidget);
      expect(inSheet(find.text('Zuhause')), findsOneWidget);
      expect(inSheet(find.text(S.exerciseLoadNoteTitle)), findsOneWidget);
      expect(inSheet(find.text('Nur bis zur Schmerzgrenze')), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('ohne Bild: kein Bildblock, keine leeren Zeilen (kein '
        'Belastungshinweis ohne Angabe)', (WidgetTester tester) async {
      await pumpToday(tester);
      await loaded(tester);
      await openDetail(tester, 'b', 'Übung b');
      expect(inSheet(find.byType(PatientImageView)), findsNothing);
      expect(inSheet(find.text('Beschreibung b')), findsOneWidget);
      expect(inSheet(find.text(S.exerciseLoadNoteTitle)), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Laden: Fläche 180 dp, erst nach 300 ms ein Ring', (
      WidgetTester tester,
    ) async {
      final Completer<void> gate = Completer<void>();
      await pumpToday(tester);
      await loaded(tester);
      r.session.images.clear();
      r.backend.beforeDownload = (_) => gate.future;
      final Finder label = find.descendant(
        of: row('a'),
        matching: find.text('Übung a'),
      );
      await tester.ensureVisible(label);
      await tester.pumpAndSettle();
      await tester.tap(label);
      // Kein pumpAndSettle: der Ring dreht sich ohne Ende.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final Finder views = inSheet(find.byType(PatientImageView));
      expect(views, findsNWidgets(2));
      expect(tester.getSize(views.first).height, 180);
      expect(inSheet(find.byType(CircularProgressIndicator)), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(inSheet(find.byType(CircularProgressIndicator)), findsWidgets);
      gate.complete();
      await loaded(tester);
      expect(inSheet(find.byType(ExerciseImageView)), findsNWidgets(2));
      await disposeApp(tester);
    });

    testWidgets('Fehler: Hinweis und „Nochmal versuchen“, ohne Rot; der '
        'Versuch lädt das Bild', (WidgetTester tester) async {
      await pumpToday(
        tester,
        configure: (Rig rig) => rig.backend.downloadError =
            const BackendFailure(FailureKind.rejected, httpStatus: 404),
      );
      await loaded(tester);
      await openDetail(tester, 'a', 'Übung a');
      await loaded(tester);
      // Scheitern alle Bilder, steht ein Block statt je einer Fläche.
      expect(inSheet(find.text(S.exerciseImagesFailed)), findsOneWidget);
      expect(inSheet(find.text(S.exerciseImageFailed)), findsNothing);
      expect(inSheet(find.byType(PatientImageView)), findsNothing);
      expect(inSheet(find.text(S.retry)), findsOneWidget);
      // Beschreibung und Werte bleiben.
      expect(inSheet(find.text('Beschreibung a')), findsOneWidget);
      // Kein Rot: weder Text noch Symbol tragen die Fehlerfarbe.
      final Color error = Theme.of(
        tester.element(find.byType(PlanExerciseDetailSheet)),
      ).colorScheme.error;
      for (final Text t in tester.widgetList<Text>(
        inSheet(find.text(S.exerciseImagesFailed)),
      )) {
        expect(t.style?.color, isNot(error));
        expect(t.style?.color, isNot(const Color(0xFFFF0000)));
      }
      r.backend.downloadError = null;
      await tester.tap(inSheet(find.text(S.retry)).first);
      await loaded(tester);
      expect(inSheet(find.byType(ExerciseImageView)), findsNWidgets(2));
      expect(inSheet(find.text(S.exerciseImagesFailed)), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('offline: „Bilder brauchen eine Verbindung.“ ohne Knopf, '
        'Beschreibung bleibt', (WidgetTester tester) async {
      await pumpToday(
        tester,
        configure: (Rig rig) => rig.backend.downloadError =
            const BackendFailure(FailureKind.unreachable),
      );
      await loaded(tester);
      await openDetail(tester, 'a', 'Übung a');
      await loaded(tester);
      expect(inSheet(find.text(S.exerciseImageOffline)), findsOneWidget);
      expect(inSheet(find.text(S.retry)), findsNothing);
      expect(inSheet(find.text('Beschreibung a')), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('320 dp und 200 %: nichts läuft über', (
      WidgetTester tester,
    ) async {
      setViewport(tester, Viewports.small);
      await pumpToday(tester, textScale: 2);
      await loaded(tester);
      await openDetail(tester, 'a', 'Übung a');
      await loaded(tester);
      expect(tester.takeException(), isNull);
      await disposeApp(tester);
    });
  });

  group('Session', () {
    /// Eine Aktion mit Schreibweg (Warteschlange braucht echte Zeit).
    Future<void> tapAct(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text).first);
      await tester.tap(find.text(text).first);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> startToExercise(WidgetTester tester) async {
      await tapAct(tester, S.trainingStart);
      // Packliste (Material Band).
      expect(find.text(S.packTitle), findsOneWidget);
      await tapAct(tester, S.packGo);
      expect(find.byType(SessionScreen), findsOneWidget);
    }

    testWidgets('Titelbild der Übung, Bildbeschreibung wird einmal '
        'angesagt, der Bereich ist sonst ausgeblendet', (
      WidgetTester tester,
    ) async {
      final List<Object?> announced = <Object?>[];
      tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
            dynamic message,
          ) async {
            announced.add(message);
            return null;
          });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<dynamic>(
              SystemChannels.accessibility,
              null,
            ),
      );
      await pumpToday(tester);
      await loaded(tester);
      await startToExercise(tester);
      await loaded(tester);
      final Finder image = find.descendant(
        of: find.byType(SessionScreen),
        matching: find.byType(ExerciseImageBox),
      );
      expect(image, findsOneWidget);
      expect(
        find.descendant(of: image, matching: find.byType(Image)),
        findsOneWidget,
      );
      expect(
        announced.where(
          (Object? m) => '$m'.contains('Startposition, Knie gebeugt'),
        ),
        hasLength(1),
      );
      // Rebuilds (Takt) sagen sie nicht erneut an.
      await tester.pump(const Duration(seconds: 2));
      expect(
        announced.where(
          (Object? m) => '$m'.contains('Startposition, Knie gebeugt'),
        ),
        hasLength(1),
      );
      await disposeApp(tester);
    });

    testWidgets('Fehler: der Rückfall bleibt, ohne Hinweis, nichts wartet', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        configure: (Rig rig) => rig.backend.downloadError =
            const BackendFailure(FailureKind.unreachable),
      );
      await loaded(tester);
      await startToExercise(tester);
      await loaded(tester);
      expect(find.byType(ExerciseImageBox), findsNothing);
      expect(find.text(S.exerciseImageFailed), findsNothing);
      expect(find.text(S.exerciseImageOffline), findsNothing);
      expect(find.text('0 / 10'), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Start der Session lädt die Titelbilder im Hintergrund vor', (
      WidgetTester tester,
    ) async {
      final Completer<void> gate = Completer<void>();
      await pumpToday(tester);
      await loaded(tester);
      r.session.images.clear();
      r.backend.downloads.clear();
      r.backend.beforeDownload = (_) => gate.future;
      await tapAct(tester, S.trainingStart);
      // Der Start wartet nicht auf das Bild: die Packliste steht da.
      expect(find.text(S.packTitle), findsOneWidget);
      expect(r.backend.downloads, contains(pathA1));
      gate.complete();
      await loaded(tester);
      await disposeApp(tester);
    });
  });

  group('Datenschutz', () {
    testWidgets('Bilder nur mit Sitzung: ohne Bindung liefert das Backend '
        'nichts, die App zeigt den Rückfall', (WidgetTester tester) async {
      await pumpToday(tester);
      await loaded(tester);
      expect(r.session.images.phaseOf('i1'), ExerciseImagePhase.ready);
      // Bindung weg: der Server verweigert, der Speicher bleibt leer.
      r.backend.bound = false;
      r.session.images.clear();
      final ExerciseImageStore store = r.session.images;
      store.request(imgA1());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      expect(store.phaseOf('i1'), ExerciseImagePhase.failed);
      expect(store.providerOf('i1'), isNull);
      await disposeApp(tester);
    });

    testWidgets('nur Pfade von Bildzeilen des Plans werden abgerufen', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await loaded(tester);
      expect(
        r.backend.downloads.toSet().difference(<String>{pathA1, pathA2}),
        isEmpty,
      );
      await disposeApp(tester);
    });

    testWidgets('„Alles löschen“ und Bindungsverlust leeren den Bildspeicher', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await loaded(tester);
      expect(r.session.images.length, greaterThan(0));
      await tester.runAsync(() => r.session.handleBindingLost());
      expect(r.session.images.length, 0);
      await disposeApp(tester);
    });
  });
}
