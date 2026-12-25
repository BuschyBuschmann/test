// Dateiauswahl des Systems über `file_selector` (flutter.dev, BSD-3; Plan
// F2-9, 4.1). Genau die Typliste JPEG, PNG, WebP; am Handy bietet der
// Browser dazu Mediathek und Kamera an. Eine Datei über der Eingangsgrenze
// wird nicht gelesen (kein 20-MB-Puffer für eine Datei, die ohnehin abgelehnt
// wird). Eine nicht lesbare Datei wird je Datei als „unlesbar“ gemeldet.
// Abbruch der Auswahl: leere Liste.
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import '../../logic/exercise_image.dart';
import 'exercise_image_tools.dart';

class FileSelectorImagePicker implements ExerciseImagePicker {
  const FileSelectorImagePicker();

  static const XTypeGroup typeGroup = XTypeGroup(
    label: 'Bilder',
    extensions: <String>['jpg', 'jpeg', 'png', 'webp'],
    mimeTypes: <String>['image/jpeg', 'image/png', 'image/webp'],
    uniformTypeIdentifiers: <String>[
      'public.jpeg',
      'public.png',
      'org.webmproject.webp',
    ],
  );

  @override
  Future<List<PickedImageFile>> pick({required bool multiple}) async {
    final List<XFile> files;
    if (multiple) {
      files = await openFiles(
        acceptedTypeGroups: const <XTypeGroup>[typeGroup],
      );
    } else {
      final XFile? one = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[typeGroup],
      );
      files = <XFile>[?one];
    }
    final List<PickedImageFile> out = <PickedImageFile>[];
    for (final XFile f in files) {
      // Eine Datei, die sich nicht lesen lässt, kippt nicht die ganze Auswahl:
      // sie steht als „unlesbar“ da, die übrigen bleiben gültig.
      try {
        final int size = await f.length();
        if (size > kImageMaxInputBytes) {
          out.add(
            PickedImageFile(name: f.name, bytes: Uint8List(0), oversize: true),
          );
        } else {
          out.add(PickedImageFile(name: f.name, bytes: await f.readAsBytes()));
        }
      } on Object {
        out.add(
          PickedImageFile(name: f.name, bytes: Uint8List(0), unreadable: true),
        );
      }
    }
    return out;
  }
}
