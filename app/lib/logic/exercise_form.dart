// Entwurf einer Übung im Baukasten (Plan F2-9, 2; Brief-Ergänzung 8, 4):
// Felder, Prüfung (jede Meldung nennt ihr Feld; Pflicht Name und Beschreibung
// nach Unicode-Trim, Längen in Codepunkten wie `char_length` am Server, Zahlen
// wie `plan_validation.dart`), Material ohne Leerwerte und Dubletten, Orte,
// Bilderliste, Payload für `INSERT`/`UPDATE`, „Kopie anlegen“ und die
// Vergleiche „ungespeichert“ und „gleicher Inhalt“. Kein Text von Name oder
// Beschreibung in `toString`. Reine Dart-Logik.
import 'exercise_image.dart';
import 'exercise_list.dart';
import 'ids.dart';
import 'json_support.dart';
import 'plan_validation.dart' show kMaxPlanInt, kMaxWeightKg;
import 'text_trim.dart';

/// Höchstlängen in Zeichen (Nutzerentscheid; Server-Trigger gleich).
const int kExerciseNameMaxLength = 100;
const int kExerciseDescriptionMaxLength = 2000;
const int kExerciseShortInstructionMaxLength = 300;

/// Ab diesem Anteil der Grenze erscheint der Zähler (90 %, wie Notiz).
int exerciseHintFromLength(int max) => max * 9 ~/ 10;

/// Sentinel für „nicht ändern“ in `copyWith`.
const Object _keep = Object();

enum ExerciseIssueCode {
  /// Name oder Beschreibung leer (auch nur Unicode-Leerraum).
  missing('invalid_text'),

  /// Text länger als die Grenze.
  tooLong('text_too_long'),

  /// Zahl nicht leer und nicht > 0 (oder zu groß).
  numberNotPositive('invalid_value'),

  /// Gewicht nicht leer und nicht in (0; 9999,99].
  weightOutOfRange('invalid_value'),

  /// Mehr als [kExerciseMaxImages] Bilder.
  imageLimit('image_limit');

  const ExerciseIssueCode(this.serverCode);

  /// Fehlertext, mit dem der Server diese Verletzung ablehnen würde.
  final String serverCode;
}

/// Eine Verletzung, einem Feld zugeordnet (`name`, `description`,
/// `shortInstruction`, `sets`, `reps`, `durationSec`, `weightKg`, `pauseSec`,
/// `images`, bei Bildern mit [imageId] und Feld `altText`).
class ExerciseIssue {
  const ExerciseIssue(this.code, this.field, {this.imageId});

  final ExerciseIssueCode code;
  final String field;
  final String? imageId;

  @override
  bool operator ==(Object other) =>
      other is ExerciseIssue &&
      other.code == code &&
      other.field == field &&
      other.imageId == imageId;

  @override
  int get hashCode => Object.hash(code, field, imageId);

  @override
  String toString() => 'ExerciseIssue($code, $field, $imageId)';
}

/// Länge in Zeichen nach dem Trimmen (Codepunkte).
int exerciseTextLength(String? text) =>
    text == null ? 0 : trimUnicode(text).runes.length;

/// Zeichen bis zur Grenze; negativ: so viele zu viel.
int exerciseCharsLeft(String? text, int max) => max - exerciseTextLength(text);

/// Der Zähler soll erscheinen (ab 90 % der Grenze, auch darüber).
bool exerciseShowsCounter(String? text, int max) =>
    exerciseTextLength(text) >= exerciseHintFromLength(max);

/// Ergebnis von [ExerciseForm.addMaterial].
enum MaterialAdd {
  added,

  /// Nichts außer Leerraum.
  empty,

  /// Schon vorhanden (ohne Beachtung der Groß-/Kleinschreibung).
  duplicate,
}

class MaterialAddResult {
  const MaterialAddResult(this.form, this.outcome, {this.text});

  final ExerciseForm form;
  final MaterialAdd outcome;

  /// Der getrimmte Eintrag; bei [MaterialAdd.duplicate] der vorhandene (für
  /// „{Material} ist schon dabei“).
  final String? text;
}

List<String> _cleanMaterials(Iterable<String> raw) {
  final Set<String> seen = <String>{};
  final List<String> out = <String>[];
  for (final String m in raw) {
    final String t = trimUnicode(m);
    if (t.isNotEmpty && seen.add(materialKey(t))) out.add(t);
  }
  return out;
}

List<String> _cleanLocations(Iterable<String> raw) => <String>[
  for (final String l in kExerciseLocations)
    if (raw.contains(l)) l,
];

/// Der Zustand des Baukastens. Unveränderlich; jede Änderung liefert ein
/// neues Formular. [id] ist die Client-ID der Übung und bleibt für alle
/// Sendeversuche gleich (idempotentes `INSERT`, `23505` = Wiederholung).
class ExerciseForm {
  ExerciseForm._({
    required this.id,
    this.name = '',
    this.description = '',
    this.shortInstruction = '',
    this.sets,
    this.reps,
    this.durationSec,
    this.weightKg,
    this.pauseSec,
    this.materials = const <String>[],
    this.locations = const <String>[],
    this.images = const <ImageDraft>[],
    this.record,
    this.copiedFromName,
    String baseline = '',
    // ignore: prefer_initializing_formals
  }) : _baseline = baseline;

  /// Neue, leere Übung mit frischer ID.
  factory ExerciseForm.initial({String Function()? newId}) {
    final ExerciseForm f = ExerciseForm._(id: (newId ?? newUuid)());
    return f._withBaseline(f.contentKey());
  }

  /// Übung der Praxis zum Ändern. Die Bilder kommen aus [record].
  factory ExerciseForm.fromRecord(ExerciseRecord record) {
    final ExerciseForm f = ExerciseForm._(
      id: record.id,
      name: record.name,
      description: record.description,
      shortInstruction: record.shortInstruction ?? '',
      sets: record.sets,
      reps: record.reps,
      durationSec: record.durationSec,
      weightKg: record.weightKg,
      pauseSec: record.pauseSec,
      materials: _cleanMaterials(record.materials),
      locations: _cleanLocations(record.locations),
      images: <ImageDraft>[
        for (final ExerciseImageInfo i in sortedImages(record.images))
          ImageDraft.stored(i),
      ],
      record: record,
    );
    return f._withBaseline(f.contentKey());
  }

  /// „Kopie anlegen“: neue Übung mit Texten, Vorgaben, Material und Ort der
  /// Vorlage, frischer ID, ohne Bilder und ohne Beispiel-Kennzeichen. Der Name
  /// ist [nameBuilder] von dem der Vorlage (Standard: „{Name} (Kopie)“).
  /// Ist der Name dadurch länger als die Grenze, meldet die Prüfung es, der
  /// Name wird nie still gekürzt. Eine unveränderte Kopie gilt nicht als
  /// ungespeichert (nichts Getipptes geht verloren).
  factory ExerciseForm.copyOf(
    ExerciseRecord template, {
    String Function()? newId,
    String Function(String name)? nameBuilder,
  }) {
    final String copyName = (nameBuilder ?? (String n) => '$n (Kopie)')(
      template.name,
    );
    final ExerciseForm f = ExerciseForm._(
      id: (newId ?? newUuid)(),
      name: copyName,
      description: template.description,
      shortInstruction: template.shortInstruction ?? '',
      sets: template.sets,
      reps: template.reps,
      durationSec: template.durationSec,
      weightKg: template.weightKg,
      pauseSec: template.pauseSec,
      materials: _cleanMaterials(template.materials),
      locations: _cleanLocations(template.locations),
      copiedFromName: template.name,
    );
    return f._withBaseline(f.contentKey());
  }

  final String id;

  /// Eingabe wie getippt (getrimmt wird beim Prüfen und im Payload).
  final String name;
  final String description;
  final String shortInstruction;
  final int? sets;
  final int? reps;
  final int? durationSec;
  final double? weightKg;
  final int? pauseSec;
  final List<String> materials;

  /// Codes aus [kExerciseLocations] in fester Reihenfolge.
  final List<String> locations;

  /// Bilder in Anzeigereihenfolge; Bild 1 ist das Titelbild.
  final List<ImageDraft> images;

  /// Geladene Übung beim Ändern (mit `updatedAt` für den Konfliktschutz);
  /// `null` bei neuer Übung und bei Kopie.
  final ExerciseRecord? record;

  /// Name der Vorlage bei „Kopie anlegen“ (für „Kopie von {Name}“).
  final String? copiedFromName;

  final String _baseline;

  /// Übung existiert schon in der Datenbank (Ändern statt Anlegen).
  bool get isEdit => record != null;

  bool get isCopy => copiedFromName != null;

  ExerciseForm _withBaseline(String key) => ExerciseForm._(
    id: id,
    name: name,
    description: description,
    shortInstruction: shortInstruction,
    sets: sets,
    reps: reps,
    durationSec: durationSec,
    weightKg: weightKg,
    pauseSec: pauseSec,
    materials: materials,
    locations: locations,
    images: images,
    record: record,
    copiedFromName: copiedFromName,
    baseline: key,
  );

  /// Ändert Felder; ein nicht genannter Parameter bleibt, ein genannter `null`
  /// setzt Zahlen zurück. Material und Orte laufen über die eigenen Methoden,
  /// Bilder über [withImages].
  ExerciseForm copyWith({
    String? name,
    String? description,
    String? shortInstruction,
    Object? sets = _keep,
    Object? reps = _keep,
    Object? durationSec = _keep,
    Object? weightKg = _keep,
    Object? pauseSec = _keep,
  }) => _next(
    name: name ?? this.name,
    description: description ?? this.description,
    shortInstruction: shortInstruction ?? this.shortInstruction,
    sets: identical(sets, _keep) ? this.sets : sets as int?,
    reps: identical(reps, _keep) ? this.reps : reps as int?,
    durationSec: identical(durationSec, _keep)
        ? this.durationSec
        : durationSec as int?,
    weightKg: identical(weightKg, _keep) ? this.weightKg : weightKg as double?,
    pauseSec: identical(pauseSec, _keep) ? this.pauseSec : pauseSec as int?,
  );

  ExerciseForm _next({
    String? name,
    String? description,
    String? shortInstruction,
    required int? sets,
    required int? reps,
    required int? durationSec,
    required double? weightKg,
    required int? pauseSec,
    List<String>? materials,
    List<String>? locations,
    List<ImageDraft>? images,
  }) => ExerciseForm._(
    id: id,
    name: name ?? this.name,
    description: description ?? this.description,
    shortInstruction: shortInstruction ?? this.shortInstruction,
    sets: sets,
    reps: reps,
    durationSec: durationSec,
    weightKg: weightKg,
    pauseSec: pauseSec,
    materials: materials ?? this.materials,
    locations: locations ?? this.locations,
    images: images ?? this.images,
    record: record,
    copiedFromName: copiedFromName,
    baseline: _baseline,
  );

  ExerciseForm _with({
    List<String>? materials,
    List<String>? locations,
    List<ImageDraft>? images,
  }) => _next(
    sets: sets,
    reps: reps,
    durationSec: durationSec,
    weightKg: weightKg,
    pauseSec: pauseSec,
    materials: materials,
    locations: locations,
    images: images,
  );

  // --- Material -----------------------------------------------------------

  /// Fügt einen Eintrag am Ende an (getrimmt; leer und doppelt nicht).
  MaterialAddResult addMaterial(String text) {
    final String t = trimUnicode(text);
    if (t.isEmpty) return MaterialAddResult(this, MaterialAdd.empty);
    final String key = materialKey(t);
    for (final String m in materials) {
      if (materialKey(m) == key) {
        return MaterialAddResult(this, MaterialAdd.duplicate, text: m);
      }
    }
    return MaterialAddResult(
      _with(materials: List<String>.unmodifiable(<String>[...materials, t])),
      MaterialAdd.added,
      text: t,
    );
  }

  /// Entfernt den Eintrag (ohne Beachtung der Groß-/Kleinschreibung).
  ExerciseForm removeMaterial(String text) {
    final String key = materialKey(text);
    return _with(
      materials: List<String>.unmodifiable(<String>[
        for (final String m in materials)
          if (materialKey(m) != key) m,
      ]),
    );
  }

  // --- Ort ----------------------------------------------------------------

  /// Wählt einen Ort an oder ab (Mehrfachauswahl, feste Reihenfolge); ein
  /// unbekannter Code ändert nichts.
  ExerciseForm toggleLocation(String code) {
    if (!kExerciseLocations.contains(code)) return this;
    final Set<String> next = <String>{...locations};
    if (!next.remove(code)) next.add(code);
    return _with(locations: List<String>.unmodifiable(_cleanLocations(next)));
  }

  // --- Bilder -------------------------------------------------------------

  /// Setzt die Bilderliste (Ergebnis der Funktionen aus `exercise_image.dart`).
  ExerciseForm withImages(List<ImageDraft> next) => _with(images: next);

  // --- Prüfung ------------------------------------------------------------

  List<ExerciseIssue> get issues => validateExerciseForm(this);

  bool get isValid => issues.isEmpty;

  // --- Vergleiche ---------------------------------------------------------

  /// Inhalt als Schlüssel: getrimmte Texte, Zahlen, Material und Ort, Bilder
  /// (ID, Beschreibung, Lage nach Stelle). Ungleiche Schreibweise von Leerraum
  /// am Rand ändert ihn nicht.
  String contentKey() => _canonical(
    name: trimUnicode(name),
    description: trimUnicode(description),
    shortInstruction: trimmedOrNull(shortInstruction),
    sets: sets,
    reps: reps,
    durationSec: durationSec,
    weightKg: weightKg,
    pauseSec: pauseSec,
    materials: _cleanMaterials(materials),
    locations: _cleanLocations(locations),
    images: <Object?>[
      for (final ExerciseImageInfo i in imageRowsOf(images))
        '${i.id}|${i.kind.name}|${i.altText ?? ''}',
    ],
  );

  /// Es gibt Eingaben, die beim Schließen verloren gingen: der Inhalt
  /// unterscheidet sich vom Stand beim Öffnen (neue Übung: leer; Ändern: die
  /// geladene Übung; Kopie: die Vorlage). Gewählte, noch nicht hochgeladene
  /// Bilder zählen mit.
  bool get isDirty => contentKey() != _baseline;

  /// Der Inhalt (ohne Bilder) ist gleich dem der gespeicherten Übung: Nach
  /// einer verlorenen Antwort (`23505` bzw. 0 Zeilen beim Ändern) ist das ein
  /// Erfolg, nicht ein Konflikt. Zahlen, Texte (getrimmt), Material
  /// (Reihenfolge, Schreibweise) und Ort werden verglichen.
  bool sameContentAs(ExerciseRecord other) =>
      _contentWithoutImages(
        trimUnicode(name),
        trimUnicode(description),
        trimmedOrNull(shortInstruction),
        sets,
        reps,
        durationSec,
        weightKg,
        pauseSec,
        _cleanMaterials(materials),
        _cleanLocations(locations),
      ) ==
      _contentWithoutImages(
        trimUnicode(other.name),
        trimUnicode(other.description),
        trimmedOrNull(other.shortInstruction),
        other.sets,
        other.reps,
        other.durationSec,
        other.weightKg,
        other.pauseSec,
        _cleanMaterials(other.materials),
        _cleanLocations(other.locations),
      );

  static String _contentWithoutImages(
    String name,
    String description,
    String? shortInstruction,
    int? sets,
    int? reps,
    int? durationSec,
    double? weightKg,
    int? pauseSec,
    List<String> materials,
    List<String> locations,
  ) => _canonical(
    name: name,
    description: description,
    shortInstruction: shortInstruction,
    sets: sets,
    reps: reps,
    durationSec: durationSec,
    weightKg: weightKg,
    pauseSec: pauseSec,
    materials: materials,
    locations: locations,
    images: const <Object?>[],
  );

  static String _canonical({
    required String name,
    required String description,
    required String? shortInstruction,
    required int? sets,
    required int? reps,
    required int? durationSec,
    required double? weightKg,
    required int? pauseSec,
    required List<String> materials,
    required List<String> locations,
    required List<Object?> images,
  }) =>
      <Object?>[
            name,
            description,
            shortInstruction,
            sets,
            reps,
            durationSec,
            weightKg,
            pauseSec,
            materials,
            locations,
            images,
          ]
          .map((Object? o) => o is List ? '[${o.join('\u0001')}]' : '$o')
          .join('\u0000');

  // --- Payload ------------------------------------------------------------

  Json _columns() => <String, Object?>{
    'name': trimUnicode(name),
    'description': trimUnicode(description),
    'short_instruction': trimmedOrNull(shortInstruction),
    'default_sets': sets,
    'default_reps': reps,
    'default_duration_sec': durationSec,
    'default_weight_kg': weightKg,
    'pause_sec': pauseSec,
    'materials': _cleanMaterials(materials),
    'locations': _cleanLocations(locations),
  };

  /// Zeile für das `INSERT` (nur Spalten, die Physios setzen dürfen; nie
  /// `is_example` oder `created_at`). [practiceId] kennt das Backend.
  Json toInsertPayload(String practiceId) => <String, Object?>{
    'id': id,
    'practice_id': practiceId,
    ..._columns(),
  };

  /// Spalten für das `UPDATE` (ohne `id`, `practice_id`, Beispiel-Kennzeichen,
  /// Zeitstempel). Den Konfliktschutz (`updated_at` als Text) fügt das Backend
  /// aus [record] an.
  Json toUpdatePayload() => _columns();

  /// Zeilen für `exercise_images` aus dem Entwurf: ID, Position (Index) und
  /// Lage nach [kindAtIndex], Beschreibung. Der Pfad kommt vom Server.
  List<Json> imageRowPayloads() => <Json>[
    for (final ExerciseImageInfo i in imageRowsOf(images))
      <String, Object?>{
        'id': i.id,
        'exercise_id': id,
        'kind': i.kind.dbName,
        'position': i.position,
        'alt_text': i.altText,
      },
  ];

  /// Was beim Speichern mit den Bildern zu tun ist (gegen den geladenen Stand).
  ImageChanges imageChanges() =>
      planImageChanges(record?.images ?? const <ExerciseImageInfo>[], images);

  @override
  String toString() => 'ExerciseForm($id)';
}

bool _positiveIntOrNull(int? v) => v == null || (v > 0 && v <= kMaxPlanInt);

/// Prüft den Entwurf; Reihenfolge der Felder wie im Formular.
List<ExerciseIssue> validateExerciseForm(ExerciseForm f) {
  final List<ExerciseIssue> out = <ExerciseIssue>[];
  void text(String field, String value, int max, {bool required = false}) {
    final int n = exerciseTextLength(value);
    if (n == 0) {
      if (required) out.add(ExerciseIssue(ExerciseIssueCode.missing, field));
    } else if (n > max) {
      out.add(ExerciseIssue(ExerciseIssueCode.tooLong, field));
    }
  }

  text('name', f.name, kExerciseNameMaxLength, required: true);
  text(
    'description',
    f.description,
    kExerciseDescriptionMaxLength,
    required: true,
  );
  text(
    'shortInstruction',
    f.shortInstruction,
    kExerciseShortInstructionMaxLength,
  );

  void number(String field, int? v) {
    if (!_positiveIntOrNull(v)) {
      out.add(ExerciseIssue(ExerciseIssueCode.numberNotPositive, field));
    }
  }

  number('sets', f.sets);
  number('reps', f.reps);
  number('durationSec', f.durationSec);
  final double? w = f.weightKg;
  if (w != null && !(w > 0 && w <= kMaxWeightKg)) {
    out.add(
      const ExerciseIssue(ExerciseIssueCode.weightOutOfRange, 'weightKg'),
    );
  }
  number('pauseSec', f.pauseSec);

  if (f.images.length > kExerciseMaxImages) {
    out.add(const ExerciseIssue(ExerciseIssueCode.imageLimit, 'images'));
  }
  for (final ImageDraft d in f.images) {
    if (altTextTooLong(d.altText)) {
      out.add(
        ExerciseIssue(ExerciseIssueCode.tooLong, 'altText', imageId: d.id),
      );
    }
  }
  return List<ExerciseIssue>.unmodifiable(out);
}
