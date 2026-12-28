// Bilder im Baukasten (F2-9c1; Brief E-V3-12, 4.3 und 4.4): Auswahl mit
// Prüfung sofort bei der Auswahl, Meldungen je Datei, Limit, Bildzeilen mit
// Zustand als Wort, Bild-Panel (Beschreibung, Reihenfolge, Ersetzen, Entfernen
// mit Rückgängig), Hochladen mit Abbrechen und „Nochmal versuchen“, Tausch
// beim Speichern. Dateien sind die echten Testbilder aus
// `test/fixtures/images/`; gespeichert wird im Fake.
import 'dart:async';
import 'dart:io';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/exercise_image.dart';
import 'package:curaone/logic/exercise_image_prepare.dart';
import 'package:curaone/physio/exercises/exercise_image_tools.dart';
import 'package:curaone/physio/state/exercise_image_files.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_text_field.dart';
import 'package:curaone/ui/components/image_draft_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';
import 'physio_ui_test.dart' show pumpFrames, pumpPhysio;

Uint8List _fixture(String name) =>
    File('test/fixtures/images/$name').readAsBytesSync();

PickedImageFile _file(String name, [String? fixture]) =>
    PickedImageFile(name: name, bytes: _fixture(fixture ?? 'orient_6.jpg'));

class _Picker implements ExerciseImagePicker {
  final List<List<PickedImageFile>> next = <List<PickedImageFile>>[];
  final List<bool> multiples = <bool>[];

  @override
  Future<List<PickedImageFile>> pick({required bool multiple}) async {
    multiples.add(multiple);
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

Future<void> _tapText(
  WidgetTester tester,
  String text, {
  int frames = 6,
}) async {
  final Finder f = find.text(text).first;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await pumpFrames(tester, frames);
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  final Finder f = find.byWidgetPredicate(
    (Widget w) => w is CuraTextField && w.label == label,
  );
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.enterText(
    find.descendant(of: f, matching: find.byType(EditableText)),
    text,
  );
  await tester.pump();
}

void main() {
  late Future<PreparedImage> Function(Uint8List) savedPrepare;

  setUp(() {
    savedPrepare = StagedImageFiles.defaultPrepare;
    // Ohne Isolate: unter `FakeAsync` käme dessen Antwort nicht an.
    StagedImageFiles.defaultPrepare = (Uint8List b) async =>
        prepareImageForUpload(b);
  });
  tearDown(() => StagedImageFiles.defaultPrepare = savedPrepare);

  Future<(PhysioSession, PhysioFakeBackend, _Picker)> openNew(
    WidgetTester tester, {
    PhysioFakeBackend? backend,
    bool withPicker = true,
  }) async {
    final PhysioFakeBackend fake = backend ?? standardFake();
    final PhysioSession s = await _session(tester, fake);
    final _Picker picker = _Picker();
    await pumpPhysio(tester, s, imagePicker: withPicker ? picker : null);
    await _openList(tester);
    await tester.tap(find.text(SP.exNew).first);
    await pumpFrames(tester, 8);
    await _type(tester, SP.exRequiredLabel(SP.exNameLabel), 'Hüftheben');
    await _type(tester, SP.exRequiredLabel(SP.exDescLabel), 'Auf den Rücken');
    return (s, fake, picker);
  }

  Future<void> addFiles(
    WidgetTester tester,
    _Picker picker,
    List<PickedImageFile> files,
  ) async {
    picker.next.add(files);
    await _tapText(tester, SP.exImageAdd);
  }

  group('Auswahl', () {
    testWidgets('ohne Dateiauswahl gibt es kein „Bild hinzufügen“', (
      WidgetTester tester,
    ) async {
      await openNew(tester, withPicker: false);
      expect(find.text(SP.exImageAdd), findsNothing);
      expect(
        find.text(SP.exImagesCount(0, kExerciseMaxImages)),
        findsOneWidget,
      );
    });

    testWidgets('Mehrfachauswahl: gültige als Zeilen, ungültige mit Meldung', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend _, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[
        _file('a.jpg'),
        PickedImageFile(
          name: 'text.gif',
          bytes: Uint8List.fromList('GIF89a....'.codeUnits),
        ),
        _file('b.png', 'plain.png'),
        PickedImageFile(
          name: 'riesig.jpg',
          bytes: Uint8List(0),
          oversize: true,
        ),
        PickedImageFile(
          name: 'kaputt.jpg',
          bytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0, 0, 4]),
        ),
      ]);
      expect(picker.multiples, <bool>[true]);
      expect(find.byType(ImageDraftRow), findsNWidgets(2));
      expect(find.text(SP.exImageTitleMain(1)), findsOneWidget);
      expect(find.text(SP.exImageTitle(2)), findsOneWidget);
      expect(find.text(SP.exImagePending), findsNWidgets(2));
      expect(
        find.text(SP.exImagesCount(2, kExerciseMaxImages)),
        findsOneWidget,
      );
      expect(find.text(SP.exFileFormat('text.gif')), findsOneWidget);
      expect(find.text(SP.exFileTooLarge('riesig.jpg', 20)), findsOneWidget);
      expect(find.text(SP.exFileUnreadable('kaputt.jpg')), findsOneWidget);
    });

    testWidgets('HEIC bekommt die Formatmeldung', (WidgetTester tester) async {
      final (PhysioSession _, PhysioFakeBackend _, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[
        PickedImageFile(
          name: 'foto.heic',
          bytes: Uint8List.fromList(<int>[
            0, 0, 0, 24, ...'ftypheic'.codeUnits, 0, 0, 0, 0, //
            ...'mif1heic'.codeUnits,
          ]),
        ),
      ]);
      expect(find.byType(ImageDraftRow), findsNothing);
      expect(find.text(SP.exFileFormat('foto.heic')), findsOneWidget);
    });

    testWidgets(
      'Limit 4: Rest wird gemeldet, „Bild hinzufügen“ bleibt gesperrt',
      (WidgetTester tester) async {
        final (PhysioSession _, PhysioFakeBackend _, _Picker picker) =
            await openNew(tester);
        await addFiles(tester, picker, <PickedImageFile>[
          for (int i = 0; i < 6; i++) _file('f$i.jpg'),
        ]);
        expect(find.byType(ImageDraftRow), findsNWidgets(kExerciseMaxImages));
        expect(
          find.text(SP.exFileOverLimit(2, kExerciseMaxImages)),
          findsOneWidget,
        );
        final Finder add = find.widgetWithText(SecondaryButton, SP.exImageAdd);
        expect(add, findsOneWidget);
        expect(tester.widget<SecondaryButton>(add).onPressed, isNull);
        expect(
          find.text(SP.exImageLimitHint(kExerciseMaxImages)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Limit 4: gesperrter „Bild hinzufügen“ bleibt per Tab erreichbar, '
      'Semantik „nicht verfügbar“, Aktivieren öffnet nichts',
      (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        final (PhysioSession _, PhysioFakeBackend _, _Picker picker) =
            await openNew(tester);
        await addFiles(tester, picker, <PickedImageFile>[
          for (int i = 0; i < 4; i++) _file('f$i.jpg'),
        ]);
        expect(
          tester.getSemantics(
            find.bySemanticsLabel(SP.exImageAddLimitSpoken(kExerciseMaxImages)),
          ),
          matchesSemantics(
            label: SP.exImageAddLimitSpoken(kExerciseMaxImages),
            isButton: true,
            hasEnabledState: true,
            isEnabled: false,
            isFocusable: true,
            hasTapAction: true,
          ),
        );

        bool onAdd() =>
            FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<SecondaryButton>()
                ?.label ==
            SP.exImageAdd;
        for (int i = 0; i < 60 && !onAdd(); i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        expect(onAdd(), isTrue);
        final int picks = picker.multiples.length;
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await pumpFrames(tester, 4);
        expect(picker.multiples.length, picks);
        expect(find.byType(ImageDraftRow), findsNWidgets(kExerciseMaxImages));
        handle.dispose();
      },
    );

    testWidgets('Abbruch der Auswahl: nichts geschieht', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend _, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[]);
      expect(find.byType(ImageDraftRow), findsNothing);
      expect(find.text(SP.exFileFormat('x')), findsNothing);
    });
  });

  group('Panel', () {
    testWidgets('Reihenfolge, Beschreibung, Entfernen mit Rückgängig', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend _, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[
        _file('a.jpg'),
        _file('b.jpg', 'plain.png'),
      ]);
      await _tapText(tester, SP.exImageTitle(2));
      expect(find.text(SP.exImageAltLabel), findsOneWidget);
      expect(find.text(SP.moveUp), findsOneWidget);
      expect(find.text(SP.exImageReplace), findsOneWidget);
      expect(find.text(SP.exImageRemove), findsOneWidget);
      await _type(tester, SP.exImageAltLabel, 'Seitenansicht');
      await tester.tap(find.text(SP.moveUp));
      await pumpFrames(tester, 4);
      // Das zweite Bild ist jetzt das Titelbild: Panel zeigt es als Bild 1.
      await tester.tap(find.text(SP.exImageRemove));
      await pumpFrames(tester, 8);
      expect(find.byType(ImageDraftRow), findsOneWidget);
      expect(find.text(SP.exImageRemoved), findsOneWidget);
      await tester.tap(find.text(SP.undo));
      await pumpFrames(tester, 6);
      expect(find.byType(ImageDraftRow), findsNWidgets(2));
    });

    testWidgets('Ersetzen: Zeile zeigt „Wird beim Speichern ersetzt“', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend _, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[_file('a.jpg')]);
      await _tapText(tester, SP.exImageTitleMain(1));
      picker.next.add(<PickedImageFile>[_file('neu.jpg', 'plain.png')]);
      await tester.tap(find.text(SP.exImageReplace));
      await pumpFrames(tester, 8);
      expect(picker.multiples.last, isFalse, reason: 'eine Datei');
      expect(find.byType(ImageDraftRow), findsOneWidget);
      // Das Bild war nicht gespeichert: es bleibt „noch nicht hochgeladen“.
      expect(find.text(SP.exImagePending), findsOneWidget);
    });

    testWidgets('Ersetzen mit falschem Format: Meldung, nichts ändert sich', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend _, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[_file('a.jpg')]);
      await _tapText(tester, SP.exImageTitleMain(1));
      picker.next.add(<PickedImageFile>[
        PickedImageFile(
          name: 'x.gif',
          bytes: Uint8List.fromList('GIF89a....'.codeUnits),
        ),
      ]);
      await tester.tap(find.text(SP.exImageReplace));
      await pumpFrames(tester, 6);
      expect(find.text(SP.exFileFormat('x.gif')), findsOneWidget);
    });
  });

  group('Speichern', () {
    testWidgets('lädt hoch, trägt ein, kehrt zur Liste zurück', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend fake, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[
        _file('a.jpg'),
        _file('b.png', 'plain.png'),
      ]);
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 16);
      expect(find.text(SP.exSavedToast), findsOneWidget);
      expect(fake.exerciseImages, hasLength(2));
      expect(fake.files, hasLength(2));
      // Hochgeladen wird das aufbereitete JPEG ohne Metadaten.
      for (final FakeStoredFile f in fake.files.values) {
        expect(detectImageFormat(f.bytes), ImageFormat.jpeg);
        expect(String.fromCharCodes(f.bytes), isNot(contains('Exif')));
      }
    });

    testWidgets('läuft: „Wird hochgeladen“ mit „Hochladen abbrechen“', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend fake, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[_file('a.jpg')]);
      final Completer<void> hold = fake.hold('uploadExerciseImageFile');
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 8);
      expect(find.text(SP.exImageRunning), findsOneWidget);
      expect(find.text(SP.exImageCancel), findsOneWidget);
      await tester.tap(find.text(SP.exImageCancel));
      await pumpFrames(tester, 8);
      expect(find.text(SP.exImageCancelled), findsOneWidget);
      expect(find.text(SP.retry), findsWidgets);
      expect(fake.exerciseImages, isEmpty);
      hold.complete();
      await pumpFrames(tester, 8);
      expect(fake.files, isEmpty, reason: 'ohne Zeile gelöscht');
      // „Nochmal versuchen“ lädt neu hoch.
      await _tapText(tester, SP.retry, frames: 16);
      expect(fake.exerciseImages, hasLength(1));
      expect(fake.files, hasLength(1));
    });

    testWidgets('fehlgeschlagen offline: Ursache am Wort, dann Erfolg', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend fake, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[_file('a.jpg')]);
      fake.failNext('uploadExerciseImageFile', PhysioFakeBackend.offline);
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 12);
      expect(
        find.text(
          '${SP.exImageFailed}${SP.valueSeparator}${SP.exImageCauseOffline}',
        ),
        findsOneWidget,
      );
      // Die Übung ist gespeichert: die Statuszeile widerspricht dem nicht.
      expect(find.text(SP.exSavedOpen), findsOneWidget);
      expect(find.text(SP.exUnsaved), findsNothing);
      await _tapText(tester, SP.retry, frames: 16);
      expect(fake.exerciseImages, hasLength(1));
    });

    testWidgets('vom Server abgelehnt (zu groß): „Datei zu groß“', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend fake, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[_file('a.jpg')]);
      fake.failNext(
        'uploadExerciseImageFile',
        const BackendFailureStub().tooLarge,
      );
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 12);
      expect(
        find.text(
          '${SP.exImageFailed}${SP.valueSeparator}${SP.exImageCauseTooLarge}',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Zeile abgelehnt (Höchstzahl): Ursache in der Bildzeile', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend fake, _Picker picker) =
          await openNew(tester);
      await addFiles(tester, picker, <PickedImageFile>[_file('a.jpg')]);
      fake.failNext(
        'addExerciseImage',
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '23514',
          message: 'image_limit',
        ),
      );
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 12);
      expect(
        find.text(
          '${SP.exImageFailed}${SP.valueSeparator}${SP.exImageCauseLimit}',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Bilder zwischenzeitlich geändert: Hinweis steht in der '
        'Abschlussmeldung', (WidgetTester tester) async {
      final PhysioFakeBackend fake = standardFake();
      String path(String id) => exerciseImagePath('practice-1', 'ex-band', id);
      for (int i = 1; i <= 2; i++) {
        fake.exerciseImages['i$i'] = FakeImageRow(
          id: 'i$i',
          exerciseId: 'ex-band',
          kind: i == 1 ? ImageKind.start : ImageKind.other,
          position: i - 1,
        );
        fake.files[path('i$i')] = FakeStoredFile(
          prepareImageForUpload(_fixture('plain.png')).bytes,
          fixedClock(),
        );
      }
      final PhysioSession s = await _session(tester, fake);
      await pumpPhysio(tester, s, imagePicker: _Picker());
      await _openList(tester);
      await tester.tap(find.text('Seitschritt mit Band').first);
      await pumpFrames(tester, 10);
      await _tapText(tester, SP.exImageTitle(2));
      await tester.tap(find.text(SP.exImageRemove));
      await pumpFrames(tester, 8);
      // Entfernen gebucht, Antwort verloren; danach „Rückgängig“.
      fake.failNext(
        'removeExerciseImage',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 16);
      await tester.tap(find.text(SP.undo));
      await pumpFrames(tester, 6);
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 20);
      expect(
        find.text(SP.exSavedImagesChanged(SP.exSavedToast)),
        findsOneWidget,
      );
    });

    testWidgets('Speichern läuft: Knopf nennt „Wird gespeichert“', (
      WidgetTester tester,
    ) async {
      final (PhysioSession _, PhysioFakeBackend fake, _Picker _) =
          await openNew(tester);
      final Completer<void> hold = fake.hold('createExercise');
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 8);
      expect(find.text(SP.exSaving), findsOneWidget);
      expect(find.text(SP.save), findsNothing);
      expect(find.text(SP.exUnsaved), findsOneWidget);
      hold.complete();
      await pumpFrames(tester, 16);
      expect(find.text(SP.exSaving), findsNothing);
    });

    testWidgets('Entfernen scheitert: Karte sagt „nicht entfernt“, nicht '
        '„Hochladen“', (WidgetTester tester) async {
      final PhysioFakeBackend fake = standardFake();
      String path(String id) => exerciseImagePath('practice-1', 'ex-band', id);
      for (int i = 1; i <= 2; i++) {
        fake.exerciseImages['i$i'] = FakeImageRow(
          id: 'i$i',
          exerciseId: 'ex-band',
          kind: i == 1 ? ImageKind.start : ImageKind.other,
          position: i - 1,
        );
        fake.files[path('i$i')] = FakeStoredFile(
          prepareImageForUpload(_fixture('plain.png')).bytes,
          fixedClock(),
        );
      }
      final PhysioSession s = await _session(tester, fake);
      await pumpPhysio(tester, s, imagePicker: _Picker());
      await _openList(tester);
      await tester.tap(find.text('Seitschritt mit Band').first);
      await pumpFrames(tester, 10);
      await _tapText(tester, SP.exImageTitle(2));
      await tester.tap(find.text(SP.exImageRemove));
      await pumpFrames(tester, 8);
      fake.failNext('removeExerciseImage', PhysioFakeBackend.offline);
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 16);
      expect(find.text(SP.exImagesNotRemovedTitle(1)), findsOneWidget);
      expect(find.text(SP.exImagesNotRemovedBody), findsOneWidget);
      expect(find.text(SP.exImagesMissingTitle(1)), findsNothing);
      expect(fake.exerciseImages, hasLength(2), reason: 'am Server noch da');
    });

    testWidgets('Ersetzen bei vier Bildern tauscht atomar', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      String path(String id) => exerciseImagePath('practice-1', 'ex-band', id);
      for (int i = 1; i <= 4; i++) {
        fake.exerciseImages['i$i'] = FakeImageRow(
          id: 'i$i',
          exerciseId: 'ex-band',
          kind: i == 1 ? ImageKind.start : ImageKind.other,
          position: i - 1,
        );
        fake.files[path('i$i')] = FakeStoredFile(
          prepareImageForUpload(_fixture('plain.png')).bytes,
          fixedClock(),
        );
      }
      final PhysioSession s = await _session(tester, fake);
      final _Picker picker = _Picker();
      await pumpPhysio(tester, s, imagePicker: picker);
      await _openList(tester);
      await tester.tap(find.text('Seitschritt mit Band').first);
      await pumpFrames(tester, 10);
      expect(
        find.text(SP.exImagesCount(4, kExerciseMaxImages)),
        findsOneWidget,
      );
      expect(find.text(SP.exImageStored), findsNWidgets(4));
      await _tapText(tester, SP.exImageTitle(2));
      picker.next.add(<PickedImageFile>[_file('neu.jpg')]);
      await tester.tap(find.text(SP.exImageReplace));
      await pumpFrames(tester, 8);
      expect(find.text(SP.exImageReplacing), findsOneWidget);
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 20);
      expect(find.text(SP.exSavedToast), findsOneWidget);
      expect(fake.exerciseImages, hasLength(4));
      expect(fake.exerciseImages.containsKey('i2'), isFalse);
      expect(fake.calls['replaceExerciseImage'], 1);
      expect(fake.calls['addExerciseImage'], isNull);
      expect(fake.files, hasLength(4));
      expect(fake.files.containsKey(path('i2')), isFalse);
    });
  });
}

/// Hilfsfehler: Server lehnt die Datei als zu groß ab (413).
class BackendFailureStub {
  const BackendFailureStub();

  Object get tooLarge => const BackendFailure(
    FailureKind.rejected,
    httpStatus: 413,
    message: 'storage_too_large',
  );
}
