// Korrekturpaket F2-9K2 (Design-Abnahme und Review von L8): Mehrfachauswahl
// als Haken statt Radio, Vorschau mit Bildern, Position von „Speichern“
// (839/840/1023/1024 dp), Filterknopf mit Tipp-Aktion, „Bild hinzufügen“ bei
// erreichtem Limit, Zuweisen (Zeilen, Grund, Zähler im Fuß), Kachel im
// Plan-Katalog, Meldungen zur Dateiauswahl.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show CheckedState, Tristate;

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/logic/exercise_form.dart';
import 'package:curaone/logic/exercise_image.dart';
import 'package:curaone/physio/exercises/exercise_image_section.dart';
import 'package:curaone/physio/exercises/exercise_image_tools.dart';
import 'package:curaone/physio/exercises/exercise_preview.dart';
import 'package:curaone/physio/exercises/exercise_thumbnails.dart';
import 'package:curaone/physio/shell/physio_chrome.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/theme/cura_component_metrics.dart' show CuraPhysioDim;
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/choice_row.dart';
import 'package:curaone/ui/components/switch_row.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/exercise_image_tile.dart';
import 'package:curaone/ui/components/exercise_image_view.dart';
import 'package:curaone/ui/components/exercise_pick_row.dart';
import 'package:curaone/ui/components/image_draft_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'physio_test_support.dart';
import 'physio_ui_test.dart' show pumpFrames, pumpPhysio;
import 'plan_editor_page_test.dart' show openPlan;

Uint8List _fixture(String name) =>
    File('test/fixtures/images/$name').readAsBytesSync();

class _Picker implements ExerciseImagePicker {
  final List<List<PickedImageFile>> next = <List<PickedImageFile>>[];
  Object? failWith;

  @override
  Future<List<PickedImageFile>> pick({required bool multiple}) async {
    if (failWith != null) throw failWith!;
    return next.isEmpty ? <PickedImageFile>[] : next.removeAt(0);
  }
}

Future<PhysioSession> _session(
  WidgetTester tester,
  PhysioFakeBackend fake,
) async => (await tester.runAsync(() => signedInSession(fake)))!;

Future<void> _openList(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(BottomNav),
      matching: find.text(SP.navExercises),
    ),
  );
  await pumpFrames(tester, 8);
}

Future<PhysioSession> _openNew(
  WidgetTester tester, {
  Size size = Viewports.phone,
  double textScale = 1,
  ExerciseImagePicker? picker,
}) async {
  final PhysioSession s = await _session(tester, standardFake());
  await pumpPhysio(
    tester,
    s,
    size: size,
    textScale: textScale,
    imagePicker: picker,
  );
  // Ab 840 dp steht die Seitenleiste statt der Leiste.
  final Finder nav = find.descendant(
    of: find.byType(BottomNav),
    matching: find.text(SP.navExercises),
  );
  if (nav.evaluate().isNotEmpty) {
    await tester.tap(nav);
  } else {
    await tester.tap(find.text(SP.navExercises).first);
  }
  await pumpFrames(tester, 8);
  await tester.tap(find.text(SP.exNew).first);
  await pumpFrames(tester, 8);
  return s;
}

void main() {
  group('Mehrfachauswahl: Haken statt Radio', () {
    testWidgets('ChoiceRow.multi: checked, keine exklusive Gruppe', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        Column(
          children: <Widget>[
            ChoiceRow.multi(
              title: 'Zuhause',
              selected: true,
              onSelected: () {},
            ),
            ChoiceRow(title: 'Praxis', selected: true, onSelected: () {}),
          ],
        ),
      );
      final SemanticsData multi = tester
          .getSemantics(find.widgetWithText(ChoiceRow, 'Zuhause'))
          .getSemanticsData();
      expect(multi.flagsCollection.isChecked, CheckedState.isTrue);
      expect(multi.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
      final SemanticsData radio = tester
          .getSemantics(find.widgetWithText(ChoiceRow, 'Praxis'))
          .getSemanticsData();
      expect(radio.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      handle.dispose();
    });

    testWidgets('gesperrte Zeile ist nicht aktiv und nicht anwählbar', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        const ChoiceRow.multi(
          title: 'Mia Brandt',
          subtitle: 'Plan ohne Phase',
          selected: false,
          onSelected: null,
        ),
      );
      final SemanticsData d = tester
          .getSemantics(find.byType(ChoiceRow))
          .getSemanticsData();
      expect(d.flagsCollection.isEnabled, Tristate.isFalse);
      expect(d.hasAction(SemanticsAction.tap), isFalse);
      handle.dispose();
    });

    testWidgets('Ort im Baukasten, Filter und Patientenauswahl sind Haken', (
      WidgetTester tester,
    ) async {
      await _openNew(tester);
      final Finder places = find.byWidgetPredicate(
        (Widget w) => w is ChoiceRow && w.title == SP.locationLabel('home'),
      );
      await tester.ensureVisible(places);
      expect(places, findsOneWidget);
      expect(tester.widget<ChoiceRow>(places).multi, isTrue);
      await tester.tap(places);
      await pumpFrames(tester, 3);
      expect(tester.widget<ChoiceRow>(places).selected, isTrue);

      // Patientenauswahl
      await tester.tap(find.text(SP.exPatientsPick));
      await pumpFrames(tester, 8);
      final Finder rows = find.byType(ChoiceRow);
      expect(rows, findsWidgets);
      for (final Element e in rows.evaluate()) {
        expect((e.widget as ChoiceRow).multi, isTrue);
      }
    });

    testWidgets('Filter „Ort“ in der Liste sind Haken', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      await tester.tap(find.text(SP.exFilter).first);
      await pumpFrames(tester, 8);
      final Finder rows = find.byType(ChoiceRow);
      expect(rows, findsNWidgets(3));
      for (final Element e in rows.evaluate()) {
        expect((e.widget as ChoiceRow).multi, isTrue);
      }
    });
  });

  group('Vorschau', () {
    ExerciseForm form({int images = 2}) => ExerciseForm.initial()
        .copyWith(
          name: 'Kniebeuge',
          description: 'Beschreibung',
          shortInstruction: 'Kurz',
          sets: 3,
          reps: 12,
        )
        .addMaterial('Stuhl')
        .form
        .toggleLocation('home')
        .withImages(<ImageDraft>[
          for (int i = 0; i < images; i++) ImageDraft(id: 'img$i'),
        ]);

    Future<void> pumpPreview(WidgetTester tester, ExerciseForm f) async {
      final Uint8List bytes = _fixture('plain.png');
      await pumpApp(
        tester,
        SingleChildScrollView(
          child: ExercisePreview(
            form: f,
            imageOf: (ImageDraft d) => MemoryImage(bytes),
          ),
        ),
      );
    }

    testWidgets('Liste: Kachel mit Bild 1, Meta mit Dauer', (
      WidgetTester tester,
    ) async {
      await pumpPreview(tester, form());
      final ExerciseImageTile tile = tester.widget(
        find.byType(ExerciseImageTile),
      );
      expect(tile.image, isA<MemoryImage>());
      expect(find.textContaining('3 × 12\u00A0Wdh.'), findsOneWidget);
      expect(find.textContaining(SP.previewMinutes(1)), findsNothing);
      expect(
        find.textContaining(' Min · Stuhl'),
        findsOneWidget,
        reason: 'Meta: Umfang · Dauer · Material',
      );
    });

    testWidgets('Detail: alle Bilder untereinander, Name, Chips', (
      WidgetTester tester,
    ) async {
      await pumpPreview(tester, form());
      await tester.tap(find.text(SP.exPreviewDetail));
      await pumpFrames(tester, 3);
      expect(find.byType(ExerciseImageView), findsNWidgets(2));
      final double first = tester
          .getTopLeft(find.byType(ExerciseImageView).first)
          .dy;
      final double second = tester
          .getTopLeft(find.byType(ExerciseImageView).last)
          .dy;
      expect(second, greaterThan(first));
      expect(find.text('Kniebeuge'), findsOneWidget);
      expect(find.text('Beschreibung'), findsOneWidget);
      expect(find.text('Stuhl'), findsWidgets);
    });

    testWidgets('Session: Bild 1 im contain-Rahmen', (
      WidgetTester tester,
    ) async {
      await pumpPreview(tester, form());
      await tester.tap(find.text(SP.exPreviewSession));
      await pumpFrames(tester, 3);
      final ExerciseImageBox box = tester.widget(find.byType(ExerciseImageBox));
      expect(box.fit, BoxFit.contain);
      expect(box.image, isA<MemoryImage>());
      expect(find.text('Kurz'), findsOneWidget);
    });

    testWidgets('ohne Bilder: Rückfall, nie leer', (WidgetTester tester) async {
      await pumpPreview(tester, form(images: 0));
      final ExerciseImageTile tile = tester.widget(
        find.byType(ExerciseImageTile),
      );
      expect(tile.image, isNull);
    });
  });

  group('Speichern: Position nach Fensterbreite', () {
    Finder footerSave() => find.descendant(
      of: find.byType(PhysioFixedFooter),
      matching: find.widgetWithText(PrimaryButton, SP.save),
    );

    for (final double width in <double>[839, 840, 1023]) {
      testWidgets('${width.toInt()} dp: fester Fuß', (
        WidgetTester tester,
      ) async {
        await _openNew(tester, size: Size(width, 900));
        expect(footerSave(), findsOneWidget);
      });
    }

    testWidgets('1024 dp: oben rechts im Kopf, kein fester Fuß', (
      WidgetTester tester,
    ) async {
      await _openNew(tester, size: const Size(1024, 900));
      expect(footerSave(), findsNothing);
      final Finder save = find.widgetWithText(PrimaryButton, SP.save);
      expect(save, findsOneWidget);
      final Offset p = tester.getTopRight(save);
      expect(p.dy, lessThan(200), reason: 'im Kopf, nicht am Ende');
      final double heading = tester.getTopLeft(find.text(SP.exNew).first).dy;
      expect((p.dy - heading).abs(), lessThan(40));
    });

    testWidgets('1024 dp mit großer Schrift: „Speichern“ steht am Ende, nicht '
        'im Kopf und nicht im festen Fuß', (WidgetTester tester) async {
      await _openNew(tester, size: const Size(1024, 900), textScale: 2);
      expect(footerSave(), findsNothing);
      final Finder save = find.widgetWithText(PrimaryButton, SP.save);
      expect(save, findsOneWidget);
      final double heading = tester.getTopLeft(find.text(SP.exNew).first).dy;
      expect(
        tester.getTopRight(save).dy - heading,
        greaterThan(200),
        reason: 'am Ende des Inhalts',
      );
    });
  });

  group('Liste', () {
    testWidgets('Filterknopf hat die Tipp-Aktion', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      final SemanticsNode node = tester.getSemantics(
        find.bySemanticsLabel(SP.exFilterSemantics(0)),
      );
      final SemanticsData d = node.getSemanticsData();
      expect(d.hasAction(SemanticsAction.tap), isTrue);
      expect(d.label, contains(SP.exFilter));
      handle.dispose();
    });

    testWidgets('„Neue Übung“ steht oben unter dem Untertitel, kein Fuß', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      expect(find.byType(PhysioFixedFooter), findsNothing);
      expect(find.text(SP.exNew), findsOneWidget);
      final double button = tester.getTopLeft(find.text(SP.exNew)).dy;
      final double segments = tester.getTopLeft(find.text(SP.exSourceAll)).dy;
      expect(button, lessThan(segments));
    });

    testWidgets('aktiver Filter: Zeile unter der Suche mit Zurücksetzen', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      expect(find.text(SP.exFilterReset), findsNothing);
      await tester.tap(find.text(SP.exFilter).first);
      await pumpFrames(tester, 8);
      await tester.tap(find.text(SP.locationLabel('home')).last);
      await pumpFrames(tester, 4);
      await tester.tap(find.text(SP.done).last);
      await pumpFrames(tester, 8);
      expect(
        find.text(SP.exFilterLine(<String>[SP.locationLabel('home')], null)),
        findsOneWidget,
      );
      await tester.tap(find.text(SP.exFilterReset));
      await pumpFrames(tester, 6);
      expect(find.text(SP.exFilterReset), findsNothing);
      expect(find.text(SP.exFilterCount(1)), findsNothing);
    });

    testWidgets('offline: Titel „Keine Verbindung“', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      fake.failNext('loadExercises', PhysioFakeBackend.offline);
      await pumpPhysio(tester, s);
      await _openList(tester);
      expect(find.text(SP.offlineTitle), findsOneWidget);
      expect(find.text(SP.exListFailed), findsNothing);
    });

    testWidgets('ohne Lieferant steht in jeder Zeile der Rückfall', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpPhysio(tester, s);
      await _openList(tester);
      final Finder tiles = find.byType(ExerciseImageTile);
      expect(tiles, findsWidgets);
      for (final Element e in tiles.evaluate()) {
        expect(
          (e.widget as ExerciseImageTile).image,
          isNull,
          reason: 'ohne Lieferant der Rückfall',
        );
      }
    });
  });

  group('Plan-Katalog', () {
    testWidgets('jede Zeile hat die Bildkachel 48 dp (Rückfall ohne Bild)', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await openPlan(tester, s);
      await tester.ensureVisible(find.text(SP.addExercise).last);
      await tester.pump();
      await tester.tap(find.text(SP.addExercise).last);
      await pumpFrames(tester, 8);
      final Finder rows = find.byType(ExercisePickRow);
      expect(rows, findsWidgets);
      final Finder tiles = find.descendant(
        of: rows,
        matching: find.byType(ExerciseImageTile),
      );
      expect(tiles, findsNWidgets(rows.evaluate().length));
      expect(tester.getSize(tiles.first), const Size(48, 48));
    });

    testWidgets('mit Lieferant zeigt die Zeile das Titelbild', (
      WidgetTester tester,
    ) async {
      final MemoryImage img = MemoryImage(_fixture('plain.png'));
      await pumpApp(
        tester,
        ExerciseThumbnailScope(
          lookup: (String id) => id == 'a' ? img : null,
          child: Builder(
            builder: (BuildContext context) => ExercisePickRow(
              name: 'Brücke',
              semanticLabel: 'Brücke',
              image: ExerciseThumbnailScope.imageOf(context, 'a'),
            ),
          ),
        ),
      );
      expect(
        tester.widget<ExerciseImageTile>(find.byType(ExerciseImageTile)).image,
        same(img),
      );
    });
  });

  group('Bilder im Baukasten', () {
    PickedImageFile jpg(String name) =>
        PickedImageFile(name: name, bytes: _fixture('orient_6.jpg'));

    Future<_Picker> addFour(WidgetTester tester) async {
      final _Picker picker = _Picker();
      await _openNew(tester, picker: picker);
      picker.next.add(<PickedImageFile>[
        for (int i = 0; i < 4; i++) jpg('f$i.jpg'),
      ]);
      final Finder add = find.text(SP.exImageAdd);
      await tester.ensureVisible(add);
      await tester.pump();
      await tester.tap(add);
      await pumpFrames(tester, 8);
      return picker;
    }

    testWidgets('Limit erreicht: Knopf bleibt, gesperrt, mit Grund im Namen', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await addFour(tester);
      expect(find.byType(ImageDraftRow), findsNWidgets(kExerciseMaxImages));
      final Finder add = find.widgetWithText(SecondaryButton, SP.exImageAdd);
      expect(add, findsOneWidget);
      expect(tester.widget<SecondaryButton>(add).onPressed, isNull);
      final SemanticsData d = tester
          .getSemantics(
            find.bySemanticsLabel(SP.exImageAddLimitSpoken(kExerciseMaxImages)),
          )
          .getSemanticsData();
      expect(d.flagsCollection.isEnabled, Tristate.isFalse);
      expect(d.flagsCollection.isButton, isTrue);
      handle.dispose();
    });

    testWidgets('Dateimeldung hat „Meldung schließen“ und verschwindet', (
      WidgetTester tester,
    ) async {
      final _Picker picker = _Picker();
      await _openNew(tester, picker: picker);
      picker.next.add(<PickedImageFile>[
        PickedImageFile(
          name: 'text.gif',
          bytes: Uint8List.fromList('GIF89a....'.codeUnits),
        ),
      ]);
      await tester.ensureVisible(find.text(SP.exImageAdd));
      await tester.pump();
      await tester.tap(find.text(SP.exImageAdd));
      await pumpFrames(tester, 6);
      expect(find.text(SP.exFileFormat('text.gif')), findsOneWidget);
      final Finder close = find.byTooltip(SP.exMessageClose);
      expect(close, findsOneWidget);
      expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
      await tester.tap(close);
      await pumpFrames(tester, 4);
      expect(find.text(SP.exFileFormat('text.gif')), findsNothing);
    });

    testWidgets('unlesbare Datei: Meldung, gültige bleiben', (
      WidgetTester tester,
    ) async {
      final _Picker picker = _Picker();
      await _openNew(tester, picker: picker);
      picker.next.add(<PickedImageFile>[
        jpg('gut.jpg'),
        PickedImageFile(name: 'weg.jpg', bytes: Uint8List(0), unreadable: true),
      ]);
      await tester.ensureVisible(find.text(SP.exImageAdd));
      await tester.pump();
      await tester.tap(find.text(SP.exImageAdd));
      await pumpFrames(tester, 6);
      expect(find.byType(ImageDraftRow), findsOneWidget);
      expect(find.text(SP.exFileUnreadable('weg.jpg')), findsOneWidget);
    });

    testWidgets('Auswahl wirft: eigene Meldung, nichts bricht', (
      WidgetTester tester,
    ) async {
      final _Picker picker = _Picker()..failWith = StateError('x');
      await _openNew(tester, picker: picker);
      await tester.ensureVisible(find.text(SP.exImageAdd));
      await tester.pump();
      await tester.tap(find.text(SP.exImageAdd));
      await pumpFrames(tester, 6);
      expect(find.text(SP.exPickFailed), findsOneWidget);
      expect(find.byType(ImageDraftRow), findsNothing);
    });

    test('zu viele Pixel: eigene Meldung, nicht „höchstens 20 MB“', () {
      final String text = imageRejectionText(
        'groß.jpg',
        ImageProblem.tooManyPixels,
      );
      expect(text, SP.exFilePixels('groß.jpg', 50));
      expect(text, isNot(contains('20')));
      expect(
        imageRejectionText('groß.jpg', ImageProblem.tooLarge),
        SP.exFileTooLarge('groß.jpg', 20),
      );
    });

    test(
      'Bild-Panel: „Fertig“ läuft mit bei schmalem oder niedrigem Fenster',
      () {
        const double w = CuraPhysioDim.imagePanelFooterAlongBelow;
        const double h = CuraPhysioDim.imagePanelFooterAlongBelowHeight;
        expect(
          imagePanelFooterAlong(const Size(w - 1, 900), side: false),
          isTrue,
        );
        expect(imagePanelFooterAlong(const Size(w, 900), side: false), isFalse);
        expect(imagePanelFooterAlong(Size(w, h - 1), side: false), isTrue);
        expect(imagePanelFooterAlong(Size(w, h), side: false), isFalse);
        expect(imagePanelFooterAlong(Size(1024, h - 1), side: true), isTrue);
        expect(
          imagePanelFooterAlong(const Size(1024, 900), side: true),
          isFalse,
        );
      },
    );

    for (final (String, Size, bool) v in <(String, Size, bool)>[
      ('Querformat 800x400: Fuß läuft mit', const Size(800, 400), true),
      ('Hochformat 390x800: Fuß fest', const Size(390, 800), false),
    ]) {
      testWidgets('Bild-Panel ${v.$1}', (WidgetTester tester) async {
        final _Picker picker = _Picker();
        await _openNew(tester, size: v.$2, picker: picker);
        picker.next.add(<PickedImageFile>[jpg('a.jpg')]);
        await tester.ensureVisible(find.text(SP.exImageAdd));
        await tester.pump();
        await tester.tap(find.text(SP.exImageAdd));
        await pumpFrames(tester, 6);
        await tester.tap(find.byType(ImageDraftRow));
        await pumpFrames(tester, 8);
        final Finder done = find.widgetWithText(PrimaryButton, SP.exImageDone);
        expect(done, findsOneWidget);
        final bool inScroll = find
            .ancestor(of: done, matching: find.byType(Scrollable))
            .evaluate()
            .isNotEmpty;
        expect(inScroll, v.$3);
      });
    }

    testWidgets('Bild-Panel: Untertitel mit Übungsname und „Fertig“', (
      WidgetTester tester,
    ) async {
      final _Picker picker = _Picker();
      await _openNew(tester, picker: picker);
      final Finder name = find.byWidgetPredicate(
        (Widget w) => w is EditableText,
      );
      await tester.enterText(name.first, 'Hüftheben');
      await tester.pump();
      picker.next.add(<PickedImageFile>[jpg('a.jpg')]);
      await tester.ensureVisible(find.text(SP.exImageAdd));
      await tester.pump();
      await tester.tap(find.text(SP.exImageAdd));
      await pumpFrames(tester, 6);
      await tester.tap(find.byType(ImageDraftRow));
      await pumpFrames(tester, 8);
      expect(find.text(SP.exImageDone), findsOneWidget);
      expect(find.text('Hüftheben'), findsWidgets);
      await tester.tap(find.text(SP.exImageDone));
      await pumpFrames(tester, 8);
      expect(find.text(SP.exImageDone), findsNothing);
    });
  });

  group('Zeileneinzug im Baukasten', () {
    testWidgets('Ort-Haken fluchtet mit der Überschrift', (
      WidgetTester tester,
    ) async {
      await _openNew(tester);
      final Finder row = find.byWidgetPredicate(
        (Widget w) => w is ChoiceRow && w.multi,
      );
      await tester.ensureVisible(row.first);
      await tester.pump();
      expect(
        tester.getTopLeft(row.first).dx,
        tester.getTopLeft(find.text(SP.exSectionPlace).first).dx,
      );
    });

    testWidgets('Schalter „Damit anfangen“ fluchtet mit der Überschrift', (
      WidgetTester tester,
    ) async {
      await _openNew(tester);
      await tester.ensureVisible(find.text(SP.exPatientsPick));
      await tester.pump();
      await tester.tap(find.text(SP.exPatientsPick));
      await pumpFrames(tester, 8);
      await tester.tap(find.textContaining('Jonas').last);
      await pumpFrames(tester, 4);
      await tester.tap(find.text(SP.exApply).last);
      await pumpFrames(tester, 8);
      final Finder sw = find.byType(SwitchRow);
      expect(sw, findsOneWidget);
      await tester.ensureVisible(sw);
      await tester.pump();
      expect(
        tester.getTopLeft(find.text(SP.exStartNow)).dx,
        tester.getTopLeft(find.text(SP.exSectionAssign).first).dx,
      );
    });
  });

  group('Zuweisen', () {
    Future<void> pick(WidgetTester tester) async {
      await tester.ensureVisible(find.text(SP.exPatientsPick));
      await tester.pump();
      await tester.tap(find.text(SP.exPatientsPick));
      await pumpFrames(tester, 8);
    }

    testWidgets('Fuß des Pickers zählt mit, Zeile nennt Phase und Wirkung', (
      WidgetTester tester,
    ) async {
      await _openNew(tester);
      await pick(tester);
      expect(find.text(SP.exSelectedCount(0)), findsOneWidget);
      await tester.tap(find.textContaining('Jonas').last);
      await pumpFrames(tester, 4);
      expect(find.text(SP.exSelectedCount(1)), findsWidgets);
      await tester.tap(find.text(SP.exApply).last);
      await pumpFrames(tester, 8);
      // Eine Zeile: Name und Satz „Phase 2 · Belastung · ab sofort“.
      expect(find.text('Jonas Keller'), findsOneWidget);
      expect(find.textContaining('Phase 2 · Belastung'), findsOneWidget);
      // Der Satz steht nur einmal (kein Wert „2 · Belastung“ rechts).
      expect(find.text('2 · Belastung'), findsNothing);
      // Linksbündig mit der Überschrift (x = Seitenrand).
      expect(
        tester.getTopLeft(find.text('Jonas Keller')).dx,
        tester.getTopLeft(find.text(SP.exSectionAssign).first).dx,
      );
    });

    testWidgets('gesperrter Patient: nicht wählbar, Grund als Wort', (
      WidgetTester tester,
    ) async {
      await _openNew(tester);
      await pick(tester);
      final Finder locked = find.byWidgetPredicate(
        (Widget w) => w is ChoiceRow && w.onSelected == null,
      );
      expect(locked, findsWidgets, reason: 'Mia hat einen Plan ohne Phase');
      for (final Element e in locked.evaluate()) {
        expect((e.widget as ChoiceRow).subtitle, isNotNull);
      }
    });
  });
}
