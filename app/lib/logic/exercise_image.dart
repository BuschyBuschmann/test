// Bilder einer Übung (Plan F2-9, 2 und 4; Brief-Ergänzung 8, 4.3/4.4): Angabe
// und Entwurf der Bilder, Titelbild, Format an den ersten Bytes, Größen- und
// Pixelgrenzen vor dem Dekodieren, Auswahl mehrerer Dateien bis zur Grenze,
// Bildbeschreibung (Alt-Text), Reihenfolge, Ersetzen, Entfernen mit Rückgängig
// und der Abgleich „gespeichert ↔ Entwurf“ (was hochzuladen, zu ändern, zu
// löschen ist). Die Bildaufbereitung selbst (verkleinern, JPEG kodieren) ist
// nicht Teil dieser Datei. Reine Dart-Logik, Bytes als `List<int>`.
import 'backend_failure.dart';
import 'text_trim.dart';

/// Höchstzahl Bilder je Übung (Nutzerentscheid: 4, Trigger am Server).
const int kExerciseMaxImages = 4;

/// Höchstlänge der Bildbeschreibung in Zeichen (Nutzerentscheid).
const int kImageAltMaxLength = 200;

/// Ab dieser Länge erscheint der Zähler (80 %, Brief: ab 160 Zeichen).
const int kImageAltHintFromLength = kImageAltMaxLength * 8 ~/ 10;

/// Eingangsgrenze vor der Aufbereitung (Plan 4.2, Vorschlag): 20 MB.
/// Bytes je MB (Anzeige der Grenzen).
const int kBytesPerMb = 1024 * 1024;

const int kImageMaxInputBytes = 20 * 1024 * 1024;

/// Eingangsgrenze in Pixeln (Plan 4.2, Vorschlag): 50 Megapixel.
const int kImageMaxInputPixels = 50 * 1000 * 1000;

/// Größe des aufbereiteten Bildes (Bucket-Grenze 5 MiB).
const int kImageMaxUploadBytes = 5 * 1024 * 1024;

/// Dateiformate, soweit an den ersten Bytes erkennbar.
enum ImageFormat {
  jpeg,
  png,
  webp,

  /// HEIC/HEIF: erkannt, aber abgelehnt (Plan 4.2).
  heic,
  unknown;

  /// Format, das die App annimmt.
  bool get isAccepted =>
      this == ImageFormat.jpeg ||
      this == ImageFormat.png ||
      this == ImageFormat.webp;
}

/// Lage eines Bildes (Spalte `exercise_images.kind`).
enum ImageKind {
  start,
  end,
  other;

  String get dbName => name;

  static ImageKind? fromDb(String? value) {
    for (final ImageKind k in ImageKind.values) {
      if (k.name == value) return k;
    }
    return null;
  }
}

/// Ein gespeichertes Bild (Zeile aus `exercise_images`, ohne Pfad).
class ExerciseImageInfo {
  const ExerciseImageInfo({
    required this.id,
    required this.position,
    this.kind = ImageKind.other,
    this.altText,
  });

  final String id;
  final int position;
  final ImageKind kind;

  /// Bildbeschreibung; `null` = keine.
  final String? altText;

  @override
  bool operator ==(Object other) =>
      other is ExerciseImageInfo &&
      other.id == id &&
      other.position == position &&
      other.kind == kind &&
      other.altText == altText;

  @override
  int get hashCode => Object.hash(id, position, kind, altText);

  /// Ohne Text der Beschreibung.
  @override
  String toString() => 'ExerciseImageInfo($id, $position, ${kind.name})';
}

/// Hauptbild für Liste und Session: das erste `start`-Bild (kleinste
/// Position), sonst das mit der kleinsten Position; `null` ohne Bilder.
/// Gleiche Position: kleinere ID zuerst (stabil).
ExerciseImageInfo? mainImage(Iterable<ExerciseImageInfo> images) {
  int cmp(ExerciseImageInfo a, ExerciseImageInfo b) {
    final int c = a.position.compareTo(b.position);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  ExerciseImageInfo? best;
  ExerciseImageInfo? bestStart;
  for (final ExerciseImageInfo i in images) {
    if (best == null || cmp(i, best) < 0) best = i;
    if (i.kind == ImageKind.start &&
        (bestStart == null || cmp(i, bestStart) < 0)) {
      bestStart = i;
    }
  }
  return bestStart ?? best;
}

/// Bilder in Anzeigereihenfolge (Position, dann ID).
List<ExerciseImageInfo> sortedImages(Iterable<ExerciseImageInfo> images) =>
    <ExerciseImageInfo>[...images]
      ..sort((ExerciseImageInfo a, ExerciseImageInfo b) {
        final int c = a.position.compareTo(b.position);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

// ---------------------------------------------------------------------------
// Format und Größe an den Bytes
// ---------------------------------------------------------------------------

bool _hasAscii(List<int> b, int at, String s) {
  if (b.length < at + s.length) return false;
  for (int i = 0; i < s.length; i++) {
    if (b[at + i] != s.codeUnitAt(i)) return false;
  }
  return true;
}

const List<String> _heicBrands = <String>[
  'heic',
  'heix',
  'hevc',
  'hevx',
  'heim',
  'heis',
  'hevm',
  'hevs',
  'mif1',
  'msf1',
  'heif',
];

/// Erkennt das Format an den ersten Bytes, nie an Endung oder gemeldetem Typ.
ImageFormat detectImageFormat(List<int> b) {
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return ImageFormat.jpeg;
  }
  if (b.length >= 8 &&
      b[0] == 0x89 &&
      _hasAscii(b, 1, 'PNG') &&
      b[4] == 0x0D &&
      b[5] == 0x0A &&
      b[6] == 0x1A &&
      b[7] == 0x0A) {
    return ImageFormat.png;
  }
  if (_hasAscii(b, 0, 'RIFF') && _hasAscii(b, 8, 'WEBP')) {
    return ImageFormat.webp;
  }
  if (_hasAscii(b, 4, 'ftyp')) {
    for (final String brand in _heicBrands) {
      if (_hasAscii(b, 8, brand)) return ImageFormat.heic;
    }
  }
  return ImageFormat.unknown;
}

/// Breite und Höhe in Pixeln.
class ImageSize {
  const ImageSize(this.width, this.height);

  final int width;
  final int height;

  int get pixels => width * height;

  @override
  bool operator ==(Object other) =>
      other is ImageSize && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => 'ImageSize($width × $height)';
}

int _be16(List<int> b, int at) => (b[at] << 8) | b[at + 1];
int _be32(List<int> b, int at) =>
    (b[at] * 0x1000000) + (b[at + 1] << 16) + (b[at + 2] << 8) + b[at + 3];
int _le16(List<int> b, int at) => b[at] | (b[at + 1] << 8);
int _le24(List<int> b, int at) => b[at] | (b[at + 1] << 8) | (b[at + 2] << 16);
int _le32(List<int> b, int at) =>
    b[at] + (b[at + 1] << 8) + (b[at + 2] << 16) + (b[at + 3] * 0x1000000);

/// Liest die Bildgröße aus dem Kopf, ohne zu dekodieren. `null`, wenn der Kopf
/// unvollständig oder kaputt ist oder das Format keine Größe liefert.
ImageSize? readImageSize(List<int> b, ImageFormat format) {
  switch (format) {
    case ImageFormat.png:
      // Signatur (8), Länge (4), „IHDR“ (4), Breite, Höhe.
      if (b.length < 24 || !_hasAscii(b, 12, 'IHDR')) return null;
      return _sized(_be32(b, 16), _be32(b, 20));
    case ImageFormat.jpeg:
      return _jpegSize(b);
    case ImageFormat.webp:
      return _webpSize(b);
    case ImageFormat.heic:
    case ImageFormat.unknown:
      return null;
  }
}

ImageSize? _sized(int w, int h) => (w <= 0 || h <= 0) ? null : ImageSize(w, h);

ImageSize? _jpegSize(List<int> b) {
  int i = 2;
  while (i + 3 < b.length) {
    if (b[i] != 0xFF) return null;
    while (i < b.length && b[i] == 0xFF) {
      i++; // Füllbytes
    }
    if (i >= b.length) return null;
    final int marker = b[i++];
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD9)) continue;
    if (i + 1 >= b.length) return null;
    final int len = _be16(b, i);
    if (len < 2) return null;
    final bool isSof =
        marker >= 0xC0 &&
        marker <= 0xCF &&
        marker != 0xC4 &&
        marker != 0xC8 &&
        marker != 0xCC;
    if (isSof) {
      if (i + 6 >= b.length) return null;
      return _sized(_be16(b, i + 5), _be16(b, i + 3));
    }
    if (marker == 0xDA) return null; // Bilddaten ohne Rahmenkopf
    i += len;
  }
  return null;
}

ImageSize? _webpSize(List<int> b) {
  if (b.length < 26) return null;
  if (_hasAscii(b, 12, 'VP8X')) {
    if (b.length < 30) return null;
    return _sized(_le24(b, 24) + 1, _le24(b, 27) + 1);
  }
  if (_hasAscii(b, 12, 'VP8 ')) {
    if (b.length < 30) return null;
    if (b[23] != 0x9D || b[24] != 0x01 || b[25] != 0x2A) return null;
    return _sized(_le16(b, 26) & 0x3FFF, _le16(b, 28) & 0x3FFF);
  }
  if (_hasAscii(b, 12, 'VP8L')) {
    if (b[20] != 0x2F) return null;
    final int v = _le32(b, 21);
    return _sized((v & 0x3FFF) + 1, ((v ~/ 0x4000) & 0x3FFF) + 1);
  }
  return null;
}

/// Grund, eine gewählte Datei nicht aufzunehmen.
enum ImageProblem {
  /// Keine Bytes.
  empty,

  /// Über [kImageMaxInputBytes] (vor der Aufbereitung) bzw. über
  /// [kImageMaxUploadBytes] (danach).
  tooLarge,

  /// Über [kImageMaxInputPixels].
  tooManyPixels,

  /// Weder JPEG, PNG noch WebP.
  unsupportedFormat,

  /// HEIC/HEIF (eigene Meldung).
  heic,

  /// Kopf unlesbar, Größe nicht bestimmbar.
  unreadable,
}

/// Ergebnis der Eingangsprüfung einer gewählten Datei.
class ImageCheck {
  const ImageCheck({
    this.format = ImageFormat.unknown,
    this.size,
    this.problem,
  });

  final ImageFormat format;
  final ImageSize? size;

  /// `null` = annehmbar.
  final ImageProblem? problem;

  bool get isOk => problem == null;
}

/// Eingangsprüfung vor dem Dekodieren, nur an Bytes und Kopf:
/// leer, Größe, Format (JPEG/PNG/WebP; HEIC eigens), lesbarer Kopf, Pixel.
/// Reihenfolge: leer → zu groß → Format → Kopf → Pixel.
ImageCheck checkImageBytes(List<int> bytes) {
  if (bytes.isEmpty) return const ImageCheck(problem: ImageProblem.empty);
  final ImageFormat format = detectImageFormat(bytes);
  if (bytes.length > kImageMaxInputBytes) {
    return ImageCheck(format: format, problem: ImageProblem.tooLarge);
  }
  if (format == ImageFormat.heic) {
    return ImageCheck(format: format, problem: ImageProblem.heic);
  }
  if (!format.isAccepted) {
    return ImageCheck(format: format, problem: ImageProblem.unsupportedFormat);
  }
  final ImageSize? size = readImageSize(bytes, format);
  if (size == null) {
    return ImageCheck(format: format, problem: ImageProblem.unreadable);
  }
  if (size.pixels > kImageMaxInputPixels) {
    return ImageCheck(
      format: format,
      size: size,
      problem: ImageProblem.tooManyPixels,
    );
  }
  return ImageCheck(format: format, size: size);
}

/// Prüfung des aufbereiteten Ergebnisses vor dem Hochladen: JPEG und höchstens
/// [kImageMaxUploadBytes].
ImageCheck checkUploadBytes(List<int> bytes) {
  if (bytes.isEmpty) return const ImageCheck(problem: ImageProblem.empty);
  final ImageFormat format = detectImageFormat(bytes);
  if (format != ImageFormat.jpeg) {
    return ImageCheck(format: format, problem: ImageProblem.unsupportedFormat);
  }
  if (bytes.length > kImageMaxUploadBytes) {
    return ImageCheck(format: format, problem: ImageProblem.tooLarge);
  }
  return ImageCheck(format: format, size: readImageSize(bytes, format));
}

// ---------------------------------------------------------------------------
// Auswahl mehrerer Dateien
// ---------------------------------------------------------------------------

/// Eine gewählte Datei mit dem Ergebnis der Eingangsprüfung.
class PickedImage {
  const PickedImage({required this.name, required this.check});

  final String name;
  final ImageCheck check;
}

class ImageRejection {
  const ImageRejection(this.name, this.problem);

  final String name;
  final ImageProblem problem;
}

class ImageSelection {
  const ImageSelection({
    required this.accepted,
    required this.rejected,
    required this.overLimit,
  });

  /// Indizes der aufgenommenen Dateien (Auswahlreihenfolge).
  final List<int> accepted;

  /// Je ungültiger Datei eine Meldung (Auswahlreihenfolge).
  final List<ImageRejection> rejected;

  /// Gültige Dateien, die wegen der Grenze nicht aufgenommen wurden.
  final int overLimit;
}

/// Prüft eine Auswahl: ungültige Dateien werden nicht aufgenommen, gültige in
/// Auswahlreihenfolge bis zur Grenze [max] (einschließlich der [existing]
/// Bilder), der Rest zählt als [ImageSelection.overLimit].
ImageSelection selectImages({
  required int existing,
  required List<PickedImage> picks,
  int max = kExerciseMaxImages,
}) {
  final List<int> accepted = <int>[];
  final List<ImageRejection> rejected = <ImageRejection>[];
  int over = 0;
  for (int i = 0; i < picks.length; i++) {
    final ImageProblem? p = picks[i].check.problem;
    if (p != null) {
      rejected.add(ImageRejection(picks[i].name, p));
    } else if (existing + accepted.length >= max) {
      over++;
    } else {
      accepted.add(i);
    }
  }
  return ImageSelection(
    accepted: accepted,
    rejected: rejected,
    overLimit: over,
  );
}

// ---------------------------------------------------------------------------
// Bildbeschreibung
// ---------------------------------------------------------------------------

/// Länge in Zeichen (Codepunkte, getrimmt).
int altTextLength(String? text) =>
    text == null ? 0 : trimUnicode(text).runes.length;

/// Getrimmte Beschreibung; leer → `null`.
String? normalizeAltText(String? text) => trimmedOrNull(text);

bool altTextTooLong(String? text) => altTextLength(text) > kImageAltMaxLength;

bool altTextShowsCounter(String? text) =>
    altTextLength(text) >= kImageAltHintFromLength;

/// Zeichen bis zur Höchstlänge; negativ: so viele zu viel.
int altTextCharsLeft(String? text) => kImageAltMaxLength - altTextLength(text);

// ---------------------------------------------------------------------------
// Entwurf der Bilderliste
// ---------------------------------------------------------------------------

/// Ein Bild im Entwurf. Die Reihenfolge der Liste ist die Anzeigereihenfolge;
/// Bild 1 ist das Titelbild.
class ImageDraft {
  const ImageDraft({
    required this.id,
    this.kind = ImageKind.other,
    this.altText,
    this.isStored = false,
    this.replacesId,
  });

  /// Aus einem gespeicherten Bild.
  factory ImageDraft.stored(ExerciseImageInfo i) => ImageDraft(
    id: i.id,
    kind: i.kind,
    altText: normalizeAltText(i.altText),
    isStored: true,
  );

  /// Client-ID, zugleich Dateiname im Storage.
  final String id;
  final ImageKind kind;
  final String? altText;

  /// Datei liegt schon im Storage und die Zeile in der Datenbank.
  final bool isStored;

  /// Dieses neue Bild ersetzt das gespeicherte mit dieser ID (wird beim
  /// Speichern entfernt).
  final String? replacesId;

  ImageDraft withAltText(String? text) => ImageDraft(
    id: id,
    kind: kind,
    altText: text,
    isStored: isStored,
    replacesId: replacesId,
  );

  @override
  bool operator ==(Object other) =>
      other is ImageDraft &&
      other.id == id &&
      other.kind == kind &&
      other.altText == altText &&
      other.isStored == isStored &&
      other.replacesId == replacesId;

  @override
  int get hashCode => Object.hash(id, kind, altText, isStored, replacesId);

  @override
  String toString() => 'ImageDraft($id, ${kind.name}, stored: $isStored)';
}

bool canAddImage(List<ImageDraft> drafts, {int max = kExerciseMaxImages}) =>
    drafts.length < max;

/// Hängt ein neues Bild an (nicht über [max] hinaus: dann unverändert).
List<ImageDraft> addImage(
  List<ImageDraft> drafts,
  String id, {
  int max = kExerciseMaxImages,
}) {
  if (drafts.length >= max || drafts.any((ImageDraft d) => d.id == id)) {
    return drafts;
  }
  return List<ImageDraft>.unmodifiable(<ImageDraft>[
    ...drafts,
    ImageDraft(id: id),
  ]);
}

int indexOfImage(List<ImageDraft> drafts, String id) =>
    drafts.indexWhere((ImageDraft d) => d.id == id);

bool canMoveImage(List<ImageDraft> drafts, String id, int delta) {
  final int i = indexOfImage(drafts, id);
  final int j = i + delta;
  return i >= 0 && j >= 0 && j < drafts.length;
}

/// Verschiebt ein Bild um [delta] Plätze (−1 nach oben, +1 nach unten); am
/// Rand oder bei unbekannter ID unverändert.
List<ImageDraft> moveImage(List<ImageDraft> drafts, String id, int delta) {
  if (!canMoveImage(drafts, id, delta)) return drafts;
  final int i = indexOfImage(drafts, id);
  final List<ImageDraft> out = <ImageDraft>[...drafts];
  final ImageDraft d = out.removeAt(i);
  out.insert(i + delta, d);
  return List<ImageDraft>.unmodifiable(out);
}

/// Setzt die Bildbeschreibung (Eingabe wie getippt; getrimmt wird beim
/// Vergleich und im Payload).
List<ImageDraft> setImageAltText(
  List<ImageDraft> drafts,
  String id,
  String? text,
) => List<ImageDraft>.unmodifiable(<ImageDraft>[
  for (final ImageDraft d in drafts) d.id == id ? d.withAltText(text) : d,
]);

/// Ersetzt das Bild [oldId] an derselben Stelle durch ein neues mit [newId].
/// Beschreibung und Lage bleiben. War das alte selbst ein Ersatz, bleibt der
/// ursprünglich gespeicherte Verweis bestehen; war es neu, verfällt es ohne
/// Spur.
List<ImageDraft> replaceImage(
  List<ImageDraft> drafts,
  String oldId,
  String newId,
) {
  final int i = indexOfImage(drafts, oldId);
  if (i < 0 || drafts.any((ImageDraft d) => d.id == newId)) return drafts;
  final ImageDraft old = drafts[i];
  final String? replaces = old.isStored ? old.id : old.replacesId;
  final List<ImageDraft> out = <ImageDraft>[...drafts];
  out[i] = ImageDraft(
    id: newId,
    kind: old.kind,
    altText: old.altText,
    replacesId: replaces,
  );
  return List<ImageDraft>.unmodifiable(out);
}

/// Ergebnis von [removeImage]: neue Liste samt dem, was für „Rückgängig“
/// gebraucht wird.
class ImageRemoval {
  const ImageRemoval({
    required this.drafts,
    required this.removed,
    required this.index,
  });

  final List<ImageDraft> drafts;
  final ImageDraft? removed;
  final int index;
}

/// Entfernt ein Bild aus dem Entwurf (gelöscht wird erst beim Speichern).
/// Das nächste Bild rückt nach; Bild 1 zu entfernen macht das bisherige
/// Bild 2 zum Titelbild.
ImageRemoval removeImage(List<ImageDraft> drafts, String id) {
  final int i = indexOfImage(drafts, id);
  if (i < 0) return ImageRemoval(drafts: drafts, removed: null, index: -1);
  final List<ImageDraft> out = <ImageDraft>[...drafts]..removeAt(i);
  return ImageRemoval(
    drafts: List<ImageDraft>.unmodifiable(out),
    removed: drafts[i],
    index: i,
  );
}

/// „Rückgängig“ zu [removeImage]: an die alte Stelle (höchstens ans Ende);
/// unverändert, wenn die Grenze erreicht ist oder die ID schon vorkommt.
List<ImageDraft> restoreImage(
  List<ImageDraft> drafts,
  ImageRemoval removal, {
  int max = kExerciseMaxImages,
}) {
  final ImageDraft? d = removal.removed;
  if (d == null ||
      drafts.length >= max ||
      drafts.any((ImageDraft x) => x.id == d.id)) {
    return drafts;
  }
  final List<ImageDraft> out = <ImageDraft>[...drafts];
  out.insert(removal.index.clamp(0, out.length), d);
  return List<ImageDraft>.unmodifiable(out);
}

/// Lage, die ein Bild an Stelle [index] in der Datenbank bekommt: Bild 1 ist
/// immer `start` (damit [mainImage] das Titelbild trifft), ein früheres
/// `start` an anderer Stelle wird `other`, `end` und `other` bleiben.
ImageKind kindAtIndex(int index, ImageKind draftKind) {
  if (index == 0) return ImageKind.start;
  return draftKind == ImageKind.start ? ImageKind.other : draftKind;
}

/// Was beim Speichern mit den Bildern zu tun ist.
class ImageChanges {
  const ImageChanges({
    required this.toUpload,
    required this.toUpdate,
    required this.toRemove,
  });

  /// Neue Bilder in Anzeigereihenfolge (Datei hochladen, dann Zeile eintragen).
  final List<ImageDraft> toUpload;

  /// Gespeicherte Bilder, deren Lage, Reihenfolge oder Beschreibung sich
  /// geändert hat (nur Zeile ändern).
  final List<ExerciseImageInfo> toUpdate;

  /// IDs gespeicherter Bilder, die nicht mehr im Entwurf stehen (ersetzt oder
  /// entfernt): erst Zeile löschen, dann Datei. Sie kommen nach dem Hochladen
  /// der neuen.
  final List<String> toRemove;

  bool get isEmpty => toUpload.isEmpty && toUpdate.isEmpty && toRemove.isEmpty;
}

/// Zielzustand der Zeilen für den Entwurf: Position = Index, Lage nach
/// [kindAtIndex], Beschreibung getrimmt (leer = `null`).
List<ExerciseImageInfo> imageRowsOf(List<ImageDraft> drafts) =>
    <ExerciseImageInfo>[
      for (int i = 0; i < drafts.length; i++)
        ExerciseImageInfo(
          id: drafts[i].id,
          position: i,
          kind: kindAtIndex(i, drafts[i].kind),
          altText: normalizeAltText(drafts[i].altText),
        ),
    ];

/// Vergleicht den gespeicherten Stand mit dem Entwurf.
ImageChanges planImageChanges(
  Iterable<ExerciseImageInfo> stored,
  List<ImageDraft> drafts,
) {
  final Map<String, ExerciseImageInfo> byId = <String, ExerciseImageInfo>{
    for (final ExerciseImageInfo s in stored) s.id: s,
  };
  final List<ExerciseImageInfo> target = imageRowsOf(drafts);
  final List<ImageDraft> upload = <ImageDraft>[];
  final List<ExerciseImageInfo> update = <ExerciseImageInfo>[];
  for (int i = 0; i < drafts.length; i++) {
    final ExerciseImageInfo? old = byId[drafts[i].id];
    if (old == null) {
      upload.add(drafts[i]);
    } else if (old != target[i]) {
      update.add(target[i]);
    }
  }
  final Set<String> keep = <String>{for (final ImageDraft d in drafts) d.id};
  return ImageChanges(
    toUpload: List<ImageDraft>.unmodifiable(upload),
    toUpdate: List<ExerciseImageInfo>.unmodifiable(update),
    toRemove: List<String>.unmodifiable(<String>[
      for (final ExerciseImageInfo s in sortedImages(byId.values))
        if (!keep.contains(s.id)) s.id,
    ]),
  );
}

// ---------------------------------------------------------------------------
// Speicherpfad und „eindeutig gescheitert“ (Plan F2-9, 1.3a, 4.4)
// ---------------------------------------------------------------------------

/// Bucket der Übungsbilder (Migration 12).
const String kExerciseImageBucket = 'exercise-images';

/// Älter als diese Frist gilt eine Datei ohne Zeile als Waise (Plan 4.4:
/// schützt laufende Uploads von Kollegen).
const Duration kOrphanAge = Duration(hours: 24);

/// Pfad der Datei im Bucket: `<Praxis>/<Übung>/<Bild>.jpg` (kleingeschriebene
/// UUIDs; so setzt ihn auch der Server in der Bildzeile).
String exerciseImagePath(
  String practiceId,
  String exerciseId,
  String imageId,
) =>
    '${practiceId.toLowerCase()}/${exerciseId.toLowerCase()}/'
    '${imageId.toLowerCase()}.jpg';

/// Ordner einer Übung im Bucket.
String exerciseImageFolder(String practiceId, String exerciseId) =>
    '${practiceId.toLowerCase()}/${exerciseId.toLowerCase()}';

/// Bild-ID aus einem Dateinamen `<ID>.jpg`; `null` bei anderen Namen.
String? imageIdOfFileName(String name) {
  const String ext = '.jpg';
  if (!name.endsWith(ext) || name.length == ext.length) return null;
  return name.substring(0, name.length - ext.length);
}

/// Meldungscodes der Datenbankfunktion `replace_exercise_image` (Plan 1.3a)
/// und der Bildzeilen.
const List<String> kImageRowCodes = <String>[
  'not_allowed',
  'invalid_payload',
  'invalid_value',
  'id_in_use',
  'invalid_text',
  'text_too_long',
  'image_limit',
];

/// **Eindeutig gescheitert** (Plan 4.4): nur eine Datenbankantwort mit
/// SQLSTATE (Fehlerklasse „abgelehnt“) und, bei [requireCode], einem
/// Meldungscode aus [kImageRowCodes]. Zeitüberschreitung, Netzfehler, jeder
/// 5xx (auch 502/504), nicht lesbare Antworten und alles ohne SQLSTATE sind
/// **unklar**: dann bleibt die Datei liegen und die App wiederholt mit
/// denselben IDs.
bool isDefiniteRowFailure(Object error, {bool requireCode = false}) {
  if (error is! BackendFailure) return false;
  if (error.kind != FailureKind.rejected || error.sqlState == null) {
    return false;
  }
  if (error.httpStatus != null && error.httpStatus! >= 500) return false;
  if (!requireCode) return true;
  return kImageRowCodes.any(error.hasMessage);
}

/// `23505 id_in_use`: die neue ID gehört einem anderen Bild (kein Erfolg).
bool isImageIdInUse(Object error) =>
    error is BackendFailure &&
    error.sqlState == '23505' &&
    error.hasMessage('id_in_use');

/// Eine Datei im Ordner einer Übung (Aufräumen).
class StoredImageFile {
  const StoredImageFile({required this.name, required this.createdAt});

  final String name;

  /// `null`, wenn der Server keine Zeit nennt.
  final DateTime? createdAt;
}

/// Dateien ohne Zeile, die älter als [kOrphanAge] sind: ihre Pfade (Ordner
/// plus Name). Ohne bekannte Zeit oder mit unbekanntem Namen wird nichts
/// gelöscht.
List<String> orphanFiles({
  required String folder,
  required Iterable<StoredImageFile> files,
  required Set<String> rowIds,
  required DateTime now,
}) => <String>[
  for (final StoredImageFile f in files)
    if (imageIdOfFileName(f.name) case final String id)
      if (!rowIds.contains(id) &&
          f.createdAt != null &&
          now.difference(f.createdAt!) > kOrphanAge)
        '$folder/${f.name}',
];
