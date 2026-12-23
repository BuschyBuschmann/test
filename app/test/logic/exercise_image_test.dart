import 'package:curaone/logic/exercise_image.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> ascii(String s) => s.codeUnits;

List<int> be32(int v) => <int>[
  (v >> 24) & 0xFF,
  (v >> 16) & 0xFF,
  (v >> 8) & 0xFF,
  v & 0xFF,
];

List<int> pngBytes(int w, int h) => <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  ...be32(13), ...ascii('IHDR'), ...be32(w), ...be32(h), 8, 6, 0, 0, 0,
];

List<int> jpegBytes(
  int w,
  int h, {
  int sof = 0xC0,
  bool withApp = true,
}) => <int>[
  0xFF, 0xD8, //
  if (withApp) ...<int>[0xFF, 0xE1, 0x00, 0x06, 1, 2, 3, 4],
  0xFF, 0xC4, 0x00, 0x04, 9, 9, // Huffman-Tabelle, keine Größe
  0xFF, sof, 0x00, 0x0B, 8, h >> 8, h & 0xFF, w >> 8, w & 0xFF, 1, 1, 0x11, 0,
  0xFF, 0xD9,
];

List<int> le(int v, int n) => <int>[
  for (int i = 0; i < n; i++) (v >> (8 * i)) & 0xFF,
];

List<int> webpHead(String chunk, List<int> data) => <int>[
  ...ascii('RIFF'), ...le(4 + 8 + data.length, 4), ...ascii('WEBP'), //
  ...ascii(chunk), ...le(data.length, 4), ...data,
];

List<int> webpX(int w, int h) =>
    webpHead('VP8X', <int>[0, 0, 0, 0, ...le(w - 1, 3), ...le(h - 1, 3)]);

List<int> webpLossy(int w, int h) => webpHead('VP8 ', <int>[
  0,
  0,
  0,
  0x9D,
  0x01,
  0x2A,
  ...le(w, 2),
  ...le(h, 2),
  0,
  0,
]);

List<int> webpLossless(int w, int h) =>
    webpHead('VP8L', <int>[0x2F, ...le((w - 1) | ((h - 1) << 14), 4), 0]);

List<int> heicBytes([String brand = 'heic']) => <int>[
  0,
  0,
  0,
  24,
  ...ascii('ftyp'),
  ...ascii(brand),
  0,
  0,
  0,
  0,
  1,
  2,
  3,
  4,
];

ExerciseImageInfo info(
  String id,
  int pos, [
  ImageKind k = ImageKind.other,
  String? alt,
]) => ExerciseImageInfo(id: id, position: pos, kind: k, altText: alt);

void main() {
  group('Format an den ersten Bytes', () {
    test('JPEG, PNG, WebP, HEIC, unbekannt', () {
      expect(detectImageFormat(jpegBytes(10, 10)), ImageFormat.jpeg);
      expect(detectImageFormat(pngBytes(10, 10)), ImageFormat.png);
      expect(detectImageFormat(webpX(10, 10)), ImageFormat.webp);
      expect(detectImageFormat(heicBytes()), ImageFormat.heic);
      expect(detectImageFormat(heicBytes('mif1')), ImageFormat.heic);
      expect(detectImageFormat(heicBytes('avif')), ImageFormat.unknown);
      expect(detectImageFormat(ascii('GIF89a......')), ImageFormat.unknown);
      expect(detectImageFormat(<int>[]), ImageFormat.unknown);
      expect(detectImageFormat(<int>[0xFF, 0xD8]), ImageFormat.unknown);
      expect(ImageFormat.heic.isAccepted, isFalse);
      expect(ImageFormat.webp.isAccepted, isTrue);
    });
  });

  group('Größe aus dem Kopf', () {
    test('PNG', () {
      expect(
        readImageSize(pngBytes(640, 480), ImageFormat.png),
        const ImageSize(640, 480),
      );
      expect(readImageSize(pngBytes(0, 5), ImageFormat.png), isNull);
      expect(
        readImageSize(pngBytes(5, 5).sublist(0, 20), ImageFormat.png),
        isNull,
      );
      final List<int> bad = pngBytes(5, 5)..[12] = 0x58;
      expect(readImageSize(bad, ImageFormat.png), isNull);
    });
    test('JPEG: überspringt APP- und Tabellensegmente, auch progressiv', () {
      expect(
        readImageSize(jpegBytes(4000, 3000), ImageFormat.jpeg),
        const ImageSize(4000, 3000),
      );
      expect(
        readImageSize(
          jpegBytes(300, 200, sof: 0xC2, withApp: false),
          ImageFormat.jpeg,
        ),
        const ImageSize(300, 200),
      );
      expect(
        readImageSize(<int>[0xFF, 0xD8, 0xFF, 0xDA, 0, 2], ImageFormat.jpeg),
        isNull,
      );
      expect(
        readImageSize(jpegBytes(10, 10).sublist(0, 14), ImageFormat.jpeg),
        isNull,
      );
    });
    test('WebP: VP8X, VP8, VP8L', () {
      expect(
        readImageSize(webpX(1200, 800), ImageFormat.webp),
        const ImageSize(1200, 800),
      );
      expect(
        readImageSize(webpLossy(321, 123), ImageFormat.webp),
        const ImageSize(321, 123),
      );
      expect(
        readImageSize(webpLossless(16384, 77), ImageFormat.webp),
        const ImageSize(16384, 77),
      );
      expect(
        readImageSize(webpX(10, 10).sublist(0, 25), ImageFormat.webp),
        isNull,
      );
    });
    test('HEIC und unbekannt liefern keine Größe', () {
      expect(readImageSize(heicBytes(), ImageFormat.heic), isNull);
      expect(readImageSize(<int>[1], ImageFormat.unknown), isNull);
    });
  });

  group('Eingangsprüfung', () {
    test('gültig mit Größe', () {
      final ImageCheck c = checkImageBytes(jpegBytes(4000, 3000));
      expect(c.isOk, isTrue);
      expect(c.size!.pixels, 12000000);
      expect(c.format, ImageFormat.jpeg);
    });
    test('leer, Format, HEIC, kaputter Kopf', () {
      expect(checkImageBytes(<int>[]).problem, ImageProblem.empty);
      expect(
        checkImageBytes(ascii('GIF89a......')).problem,
        ImageProblem.unsupportedFormat,
      );
      expect(checkImageBytes(heicBytes()).problem, ImageProblem.heic);
      expect(
        checkImageBytes(<int>[0xFF, 0xD8, 0xFF, 0xD9]).problem,
        ImageProblem.unreadable,
      );
      expect(checkImageBytes(pngBytes(0, 0)).problem, ImageProblem.unreadable);
    });
    test('Pixelgrenze 50 Megapixel: genau passt, eins mehr nicht', () {
      expect(checkImageBytes(pngBytes(10000, 5000)).isOk, isTrue);
      expect(
        checkImageBytes(pngBytes(10000, 5001)).problem,
        ImageProblem.tooManyPixels,
      );
      expect(
        checkImageBytes(pngBytes(0xFFFFFF, 0xFFFFFF)).problem,
        ImageProblem.tooManyPixels,
      );
    });
    test('Byte-Grenze 20 MB vor dem Dekodieren', () {
      final List<int> ok = <int>[
        ...pngBytes(10, 10),
        ...List<int>.filled(kImageMaxInputBytes - 29, 0),
      ];
      expect(ok.length, kImageMaxInputBytes);
      expect(checkImageBytes(ok).isOk, isTrue);
      expect(checkImageBytes(<int>[...ok, 0]).problem, ImageProblem.tooLarge);
      // zu groß geht vor Format (HEIC in 21 MB: „zu groß“)
      expect(
        checkImageBytes(<int>[
          ...heicBytes(),
          ...List<int>.filled(kImageMaxInputBytes, 0),
        ]).problem,
        ImageProblem.tooLarge,
      );
    });
    test('Ergebnis vor dem Upload: JPEG und höchstens 5 MiB', () {
      expect(checkUploadBytes(jpegBytes(10, 10)).isOk, isTrue);
      expect(
        checkUploadBytes(pngBytes(10, 10)).problem,
        ImageProblem.unsupportedFormat,
      );
      expect(checkUploadBytes(<int>[]).problem, ImageProblem.empty);
      final List<int> big = <int>[
        ...jpegBytes(10, 10),
        ...List<int>.filled(kImageMaxUploadBytes, 0),
      ];
      expect(checkUploadBytes(big).problem, ImageProblem.tooLarge);
      final List<int> edge = <int>[...jpegBytes(10, 10)];
      edge.addAll(List<int>.filled(kImageMaxUploadBytes - edge.length, 0));
      expect(checkUploadBytes(edge).isOk, isTrue);
    });
  });

  group('Auswahl mehrerer Dateien', () {
    PickedImage ok(String n) => PickedImage(
      name: n,
      check: const ImageCheck(format: ImageFormat.jpeg),
    );
    PickedImage bad(String n, ImageProblem p) => PickedImage(
      name: n,
      check: ImageCheck(problem: p),
    );

    test('ungültige abgelehnt, gültige in Reihenfolge bis zur Grenze', () {
      final ImageSelection s = selectImages(
        existing: 1,
        picks: <PickedImage>[
          ok('a'),
          bad('b', ImageProblem.heic),
          ok('c'),
          ok('d'),
          ok('e'),
          ok('f'),
        ],
      );
      expect(s.accepted, <int>[0, 2, 3]);
      expect(s.rejected.single.name, 'b');
      expect(s.rejected.single.problem, ImageProblem.heic);
      expect(s.overLimit, 2);
    });
    test('Grenze erreicht: nichts mehr; Abbruch (leer): nichts', () {
      expect(
        selectImages(existing: 4, picks: <PickedImage>[ok('a')]).overLimit,
        1,
      );
      expect(
        selectImages(existing: 4, picks: <PickedImage>[ok('a')]).accepted,
        isEmpty,
      );
      final ImageSelection none = selectImages(
        existing: 2,
        picks: const <PickedImage>[],
      );
      expect(none.accepted, isEmpty);
      expect(none.rejected, isEmpty);
      expect(none.overLimit, 0);
    });
    test('ungültige zählen nicht gegen die Grenze', () {
      final ImageSelection s = selectImages(
        existing: 3,
        picks: <PickedImage>[bad('x', ImageProblem.tooLarge), ok('a'), ok('b')],
      );
      expect(s.accepted, <int>[1]);
      expect(s.overLimit, 1);
    });
  });

  group('Bildbeschreibung', () {
    test('Grenze 200 nach dem Trimmen, Zähler ab 160', () {
      expect(kExerciseMaxImages, 4);
      expect(altTextTooLong('x' * 200), isFalse);
      expect(altTextTooLong('x' * 201), isTrue);
      expect(altTextTooLong('\u00A0${'x' * 200}\v'), isFalse);
      expect(altTextShowsCounter('x' * 159), isFalse);
      expect(altTextShowsCounter('x' * 160), isTrue);
      expect(altTextCharsLeft('x' * 212), -12);
      expect(altTextLength(null), 0);
    });
    test('Codepunkte statt UTF-16', () {
      expect(altTextTooLong('😀' * 200), isFalse);
      expect(altTextTooLong('😀' * 201), isTrue);
    });
    test('normalisieren: leer wird null', () {
      expect(normalizeAltText('  \u00A0 '), isNull);
      expect(normalizeAltText(null), isNull);
      expect(normalizeAltText('  Start \n'), 'Start');
    });
  });

  group('Titelbild', () {
    test('erstes start, sonst kleinste Position', () {
      expect(mainImage(const <ExerciseImageInfo>[]), isNull);
      expect(
        mainImage(<ExerciseImageInfo>[
          info('b', 2),
          info('a', 0, ImageKind.end),
          info('c', 1),
        ])!.id,
        'a',
      );
      expect(
        mainImage(<ExerciseImageInfo>[
          info('a', 0),
          info('c', 3, ImageKind.start),
          info('b', 2, ImageKind.start),
        ])!.id,
        'b',
      );
    });
    test('gleiche Position: kleinere ID', () {
      expect(
        mainImage(<ExerciseImageInfo>[info('z', 1), info('m', 1)])!.id,
        'm',
      );
    });
    test('sortedImages', () {
      expect(
        sortedImages(<ExerciseImageInfo>[
          info('b', 2),
          info('a', 0),
          info('c', 1),
        ]).map((ExerciseImageInfo i) => i.id),
        <String>['a', 'c', 'b'],
      );
    });
  });

  group('Entwurf der Bilderliste', () {
    List<ImageDraft> three() =>
        addImage(addImage(addImage(<ImageDraft>[], 'a'), 'b'), 'c');
    List<String> ids(List<ImageDraft> l) =>
        l.map((ImageDraft d) => d.id).toList();

    test('Hinzufügen bis zur Grenze, keine doppelte ID', () {
      final List<ImageDraft> four = addImage(three(), 'd');
      expect(four.length, 4);
      expect(canAddImage(four), isFalse);
      expect(addImage(four, 'e'), same(four));
      expect(addImage(three(), 'a').length, 3);
    });
    test('Reihenfolge: nach oben und unten, Rand unverändert', () {
      final List<ImageDraft> l = three();
      expect(ids(moveImage(l, 'c', -1)), <String>['a', 'c', 'b']);
      expect(ids(moveImage(l, 'a', 1)), <String>['b', 'a', 'c']);
      expect(canMoveImage(l, 'a', -1), isFalse);
      expect(canMoveImage(l, 'c', 1), isFalse);
      expect(moveImage(l, 'a', -1), same(l));
      expect(moveImage(l, 'zz', 1), same(l));
    });
    test('Beschreibung setzen', () {
      final List<ImageDraft> l = setImageAltText(three(), 'b', 'Start');
      expect(l[1].altText, 'Start');
      expect(l[0].altText, isNull);
    });
    test('Entfernen und Rückgängig an alter Stelle; Bild 2 wird Titelbild', () {
      final List<ImageDraft> l = three();
      final ImageRemoval r = removeImage(l, 'a');
      expect(ids(r.drafts), <String>['b', 'c']);
      expect(r.index, 0);
      expect(ids(restoreImage(r.drafts, r)), <String>['a', 'b', 'c']);
      expect(removeImage(l, 'zz').removed, isNull);
      expect(removeImage(l, 'zz').drafts, same(l));
      // Grenze und Dublette beim Rückgängig
      final List<ImageDraft> full = addImage(addImage(r.drafts, 'x'), 'y');
      expect(restoreImage(full, r), same(full));
      expect(restoreImage(l, r), same(l));
    });
    test('Ersetzen an gleicher Stelle, Verweis auf das gespeicherte Bild', () {
      final List<ImageDraft> stored = <ImageDraft>[
        ImageDraft.stored(info('s1', 0, ImageKind.start, 'Start')),
        ImageDraft.stored(info('s2', 1)),
      ];
      final List<ImageDraft> r1 = replaceImage(stored, 's1', 'n1');
      expect(ids(r1), <String>['n1', 's2']);
      expect(r1[0].isStored, isFalse);
      expect(r1[0].replacesId, 's1');
      expect(r1[0].altText, 'Start');
      expect(r1[0].kind, ImageKind.start);
      // erneut ersetzen: Verweis bleibt auf das gespeicherte
      expect(replaceImage(r1, 'n1', 'n2')[0].replacesId, 's1');
      // neues Bild ersetzen: kein Verweis
      final List<ImageDraft> fresh = addImage(<ImageDraft>[], 'f');
      expect(replaceImage(fresh, 'f', 'g')[0].replacesId, isNull);
      expect(replaceImage(stored, 'zz', 'n'), same(stored));
      expect(replaceImage(stored, 's1', 's2'), same(stored));
    });
  });

  group('Abgleich gespeichert gegen Entwurf', () {
    final List<ExerciseImageInfo> stored = <ExerciseImageInfo>[
      info('a', 0, ImageKind.start),
      info('b', 1),
      info('c', 2, ImageKind.end, 'Ende'),
    ];
    List<ImageDraft> fromStored() => <ImageDraft>[
      for (final ExerciseImageInfo i in stored) ImageDraft.stored(i),
    ];

    test('Lage: Bild 1 ist start, später start wird other', () {
      expect(kindAtIndex(0, ImageKind.other), ImageKind.start);
      expect(kindAtIndex(1, ImageKind.start), ImageKind.other);
      expect(kindAtIndex(1, ImageKind.end), ImageKind.end);
      expect(kindAtIndex(2, ImageKind.other), ImageKind.other);
    });
    test('unverändert: nichts zu tun', () {
      expect(planImageChanges(stored, fromStored()).isEmpty, isTrue);
    });
    test('neu, geändert, entfernt, ersetzt', () {
      List<ImageDraft> d = fromStored();
      d = setImageAltText(d, 'b', ' Neu ');
      d = removeImage(d, 'c').drafts;
      d = addImage(d, 'n');
      d = replaceImage(d, 'a', 'r');
      final ImageChanges ch = planImageChanges(stored, d);
      expect(ch.toUpload.map((ImageDraft x) => x.id), <String>['r', 'n']);
      expect(ch.toUpdate.single.id, 'b');
      expect(ch.toUpdate.single.altText, 'Neu');
      expect(ch.toRemove, <String>['a', 'c']);
    });
    test('Umordnen ändert Positionen und Lage', () {
      final ImageChanges ch = planImageChanges(
        stored,
        moveImage(fromStored(), 'b', -1),
      );
      expect(ch.toUpload, isEmpty);
      expect(ch.toRemove, isEmpty);
      expect(
        ch.toUpdate.map(
          (ExerciseImageInfo i) => '${i.id}:${i.position}:${i.kind.name}',
        ),
        <String>['b:0:start', 'a:1:other'],
      );
    });
    test('Leerer Alt-Text gegen null ist keine Änderung', () {
      final List<ExerciseImageInfo> s = <ExerciseImageInfo>[
        info('a', 0, ImageKind.start),
      ];
      final List<ImageDraft> d = setImageAltText(
        <ImageDraft>[ImageDraft.stored(s[0])],
        'a',
        '   ',
      );
      expect(planImageChanges(s, d).isEmpty, isTrue);
    });
    test('ImageKind.fromDb', () {
      expect(ImageKind.fromDb('end'), ImageKind.end);
      expect(ImageKind.fromDb('x'), isNull);
    });
  });
}
