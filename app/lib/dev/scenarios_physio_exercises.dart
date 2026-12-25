// Physio-Szenarien `ph-ex-*`: Übungen (Liste, Katalog-Übung, Baukasten, Bilder,
// Zuweisung, Speichern, Ändern, Vorschau; F2-9d, Brief E-V3-12, 14). Nur
// Prüfumgebung. Daten aus `PhysioFakeBackend.standard`, ergänzt um eine
// reichere Praxis-Auswahl (`_rich`); Bilder sind synthetische Farbflächen aus
// `preview_images.dart` (keine Fotos).
import 'dart:typed_data';

import '../l10n/strings_physio_de.dart';
import '../logic/exercise_image.dart';
import '../logic/framework.dart' show Phase;
import '../logic/plan_draft.dart' show ExerciseDefaults;
import '../physio/exercises/exercise_image_tools.dart' show PickedImageFile;
import '../backend/physio_backend.dart' show ExerciseOption;
import 'physio_fake_backend.dart';
import 'physio_preview.dart';
import 'preview_images.dart';
import 'scenarios_physio_support.dart';

// ---------------------------------------------------------------------------
// Daten
// ---------------------------------------------------------------------------

const String kExBand = 'Seitschritt mit Band';
const String kExBecken = 'Beckenheben einbeinig';
const String kExSchulter = 'Schulterkreisen mit Stab';
const String kExLang =
    'Dehnung der Wadenmuskulatur an der Wand im Stehen mit gestrecktem Knie';
const String kExRudern = 'Rudern mit Theraband';
const String kExKniebeuge = 'Kniebeuge am Stuhl';
const String kExBruecke = 'Brücke';

/// Namen der Übungen, die die Szenarien in der Liste zeigen (die Matrix ordnet
/// damit Zeilen der Übungsliste ein).
const Set<String> kPhysioExerciseScenarioNames = <String>{
  kExBand,
  kExBecken,
  kExSchulter,
  kExLang,
  kExRudern,
  kExKniebeuge,
  kExBruecke,
};

const String _altBand =
    'Ausgangsposition: seitlich stehen, das Band liegt um beide Knöchel.';

void _setExercise(
  PhysioFakeBackend f,
  ExerciseOption option, {
  String description = 'Ruhig und kontrolliert ausführen.',
  String? shortInstruction,
}) {
  final int at = f.exercises.indexWhere(
    (ExerciseOption e) => e.id == option.id,
  );
  if (at < 0) {
    f.exercises.add(option);
  } else {
    f.exercises[at] = option;
  }
  f.exerciseExtras[option.id] = FakeExerciseExtra(
    description: description,
    shortInstruction: shortInstruction,
    updatedAt: DateTime.utc(2026, 11, 2, 9),
  );
}

/// Bilder einer Übung der Praxis: Zeilen und Dateien im Fake.
void _images(
  PhysioFakeBackend f,
  String exerciseId,
  int count, {
  List<String?> alt = const <String?>[],
  int seed = 0,
}) {
  final String practice = f.exercises
      .firstWhere((ExerciseOption e) => e.id == exerciseId)
      .practiceId!;
  for (int i = 0; i < count; i++) {
    final String id = 'img-$exerciseId-$i';
    f.exerciseImages[id] = FakeImageRow(
      id: id,
      exerciseId: exerciseId,
      kind: i == 0
          ? ImageKind.start
          : (i == 1 ? ImageKind.end : ImageKind.other),
      position: i,
      altText: i < alt.length ? alt[i] : null,
    );
    f.files[exerciseImagePath(practice, exerciseId, id)] = FakeStoredFile(
      previewJpeg(seed: seed + i, height: i.isOdd ? 480 : 360),
      f.now,
    );
  }
}

/// Reichere Auswahl der Praxis: fünf Übungen, drei mit Bild, eine mit langem
/// Namen und ohne Vorgaben; Beschreibungen für die Katalog-Übungen.
void _rich(PhysioFakeBackend f) {
  _setExercise(
    f,
    const ExerciseOption(
      id: 'ex-kniebeuge',
      name: kExKniebeuge,
      isExample: true,
      materials: <String>['Stuhl'],
      locations: <String>['home'],
      defaults: ExerciseDefaults(
        exerciseId: 'ex-kniebeuge',
        sets: 3,
        reps: 12,
        pauseSec: 60,
      ),
    ),
    description:
        'Aufrecht vor den Stuhl stellen, die Füße hüftbreit. Langsam setzen, '
        'kurz berühren und wieder aufstehen. Das Knie bleibt über dem Fuß.',
    shortInstruction: 'Knie über dem Fuß, Rücken gerade.',
  );
  _setExercise(
    f,
    const ExerciseOption(
      id: 'ex-bruecke',
      name: kExBruecke,
      materials: <String>['Matte'],
      locations: <String>['home', 'practice'],
      defaults: ExerciseDefaults(
        exerciseId: 'ex-bruecke',
        sets: 3,
        durationSec: 30,
        pauseSec: 45,
      ),
    ),
    description: 'Auf den Rücken legen, Füße aufstellen, Becken anheben.',
  );
  _setExercise(
    f,
    const ExerciseOption(
      id: 'ex-band',
      name: kExBand,
      practiceId: 'practice-1',
      materials: <String>['Band'],
      locations: <String>['practice'],
      defaults: ExerciseDefaults(exerciseId: 'ex-band', sets: 2, reps: 10),
    ),
    description:
        'Das Band um die Knöchel legen und seitlich gegen den Widerstand '
        'gehen. Die Knie bleiben leicht gebeugt.',
    shortInstruction: 'Kleine Schritte, Spannung im Band halten.',
  );
  _setExercise(
    f,
    const ExerciseOption(
      id: 'ex-becken',
      name: kExBecken,
      practiceId: 'practice-1',
      materials: <String>['Matte'],
      locations: <String>['home', 'practice'],
      defaults: ExerciseDefaults(
        exerciseId: 'ex-becken',
        sets: 3,
        reps: 8,
        pauseSec: 45,
      ),
    ),
    description: 'Ein Bein anheben und das Becken auf der Matte hochdrücken.',
    shortInstruction: 'Becken gerade halten.',
  );
  _setExercise(
    f,
    const ExerciseOption(
      id: 'ex-schulter',
      name: kExSchulter,
      practiceId: 'practice-1',
      materials: <String>['Stab'],
      locations: <String>['home'],
      defaults: ExerciseDefaults(
        exerciseId: 'ex-schulter',
        sets: 2,
        durationSec: 40,
      ),
    ),
    description: 'Den Stab mit gestreckten Armen langsam kreisen lassen.',
  );
  _setExercise(
    f,
    const ExerciseOption(
      id: 'ex-lang',
      name: kExLang,
      practiceId: 'practice-1',
      defaults: ExerciseDefaults(exerciseId: 'ex-lang'),
    ),
    description:
        'An der Wand abstützen, ein Bein nach hinten stellen und die Ferse '
        'am Boden lassen, bis die Dehnung in der Wade spürbar ist.',
  );
  _setExercise(
    f,
    const ExerciseOption(
      id: 'ex-rudern',
      name: kExRudern,
      practiceId: 'practice-1',
      materials: <String>['Theraband', 'Tür'],
      locations: <String>['home'],
      defaults: ExerciseDefaults(exerciseId: 'ex-rudern', sets: 3, reps: 15),
    ),
    description: 'Das Band an der Tür befestigen und zum Bauch heranziehen.',
    shortInstruction: 'Schultern tief, Ellbogen am Körper.',
  );
  _images(f, 'ex-band', 2, alt: <String?>[_altBand]);
  _images(f, 'ex-becken', 1, seed: 2);
  _images(
    f,
    'ex-rudern',
    kExerciseMaxImages,
    alt: <String?>['Ausgangsposition', null, 'Zwischenposition', null],
    seed: 1,
  );
}

/// Alle Übungen der Praxis entfernen (Katalog bleibt).
void _noPractice(PhysioFakeBackend f) {
  f.exercises.removeWhere((ExerciseOption e) => e.practiceId != null);
}

/// Keine Übung (weder Katalog noch Praxis).
void _noExercises(PhysioFakeBackend f) => f.exercises.clear();

/// Pläne mit zwei Phasen für Mia und Tom, damit sie wählbar sind (Jonas hat
/// sie schon; Lea bleibt ohne Phase, Ida ohne aktive Verletzung).
void _phases(PhysioFakeBackend f) {
  for (final String p in <String>['pat-mia', 'pat-tom']) {
    final FakePlanRow plan = f.plans['plan-$p']!;
    plan.phases = <Phase>[
      Phase(id: '$p-p1', position: 0, title: 'Aufbau', plannedWeeks: 4),
      Phase(id: '$p-p2', position: 1, title: 'Belastung', plannedWeeks: 6),
    ];
    plan.currentPhaseId = '$p-p1';
  }
}

void _richPhases(PhysioFakeBackend f) {
  _rich(f);
  _phases(f);
}

// ---------------------------------------------------------------------------
// Dateien der Dateiauswahl
// ---------------------------------------------------------------------------

PickedImageFile _jpg(String name, {int seed = 0, bool tall = false}) =>
    PickedImageFile(
      name: name,
      bytes: previewJpeg(seed: seed, height: tall ? 480 : 360),
    );

List<List<PickedImageFile>> _pickTwo() => <List<PickedImageFile>>[
  <PickedImageFile>[
    _jpg('ausfallschritt-1.jpg'),
    _jpg('ausfallschritt-2.jpg', seed: 1, tall: true),
  ],
];

List<List<PickedImageFile>> _pickOne() => <List<PickedImageFile>>[
  <PickedImageFile>[_jpg('start.jpg', seed: 3)],
];

List<List<PickedImageFile>> _pickMessages() => <List<PickedImageFile>>[
  <PickedImageFile>[
    PickedImageFile(
      name: 'urlaub-gross.jpg',
      bytes: Uint8List(0),
      oversize: true,
    ),
    PickedImageFile(name: 'animation.gif', bytes: previewGifBytes()),
    PickedImageFile(name: 'kaputt.jpg', bytes: previewUnreadableJpeg()),
    _jpg('gut-1.jpg'),
    _jpg('gut-2.jpg', seed: 1),
    _jpg('gut-3.jpg', seed: 2),
    _jpg('gut-4.jpg', seed: 3),
  ],
];

List<List<PickedImageFile>> _pickOverLimit() => <List<PickedImageFile>>[
  <PickedImageFile>[
    _jpg('extra-1.jpg'),
    _jpg('extra-2.jpg', seed: 1),
    _jpg('extra-3.jpg', seed: 2),
  ],
];

// ---------------------------------------------------------------------------
// Wege
// ---------------------------------------------------------------------------

/// Reiter „Übungen“ der Shell; wartet auf „Neue Übung“.
final List<PhysioStep> _toList = <PhysioStep>[
  const PhysioStep.tap(SP.navExercises),
  const PhysioStep.waitFor(SP.exNew),
];

/// Neue Übung (leerer Baukasten).
final List<PhysioStep> _toNew = <PhysioStep>[
  ..._toList,
  const PhysioStep.tap(SP.exNew),
  const PhysioStep.waitFor(SP.exSectionAssign),
];

/// Übung der Praxis zum Ändern öffnen.
List<PhysioStep> _toEdit(String name) => <PhysioStep>[
  ..._toList,
  PhysioStep.tap(name),
  const PhysioStep.waitFor(SP.exChangesApply),
  // Die gespeicherten Bilder laden nach dem Öffnen (Vorschau, Bildzeilen).
  const PhysioStep.pause(40),
];

/// Katalog-Übung (nur lesen).
List<PhysioStep> _toCatalog(String name) => <PhysioStep>[
  ..._toList,
  PhysioStep.tap(name),
  const PhysioStep.waitFor(SP.exCatalogTitle),
];

/// Name, Beschreibung und Kurzanleitung eintragen (Felder 0 bis 2).
List<PhysioStep> _fillText({String name = 'Ausfallschritt vorwärts'}) =>
    <PhysioStep>[
      PhysioStep.type(0, name),
      const PhysioStep.type(
        1,
        'Aufrecht stehen, mit einem Bein einen großen Schritt nach vorn '
        'machen und das hintere Knie langsam absenken.',
      ),
      const PhysioStep.type(2, 'Oberkörper aufrecht, Knie über dem Fuß.'),
    ];

/// Werte der Vorgaben (Felder 3 bis 7).
final List<PhysioStep> _fillValues = <PhysioStep>[
  const PhysioStep.type(3, '3'),
  const PhysioStep.type(4, '10'),
  const PhysioStep.type(7, '45'),
];

/// Die Übung speichern („Speichern“ in der festen Leiste bzw. am Ende).
const PhysioStep _save = PhysioStep.tap(SP.save);

/// Bilder-Abschnitt in den Blick (Überschrift oben im Fenster).
const PhysioStep _toImages = PhysioStep.reveal(
  SP.exSectionImages,
  alignment: 0.02,
);

/// Zuweisen-Abschnitt in den Blick.
const PhysioStep _toAssign = PhysioStep.reveal(
  SP.exSectionAssign,
  alignment: 0.02,
);

const String _jonas = kJonas;
const String _mia = 'Mia Brandt';
const String _tom = 'Tom Özdemir';

/// Patientenauswahl öffnen und Patienten [names] wählen, danach „Übernehmen“.
List<PhysioStep> _pickPatients(List<String> names) => <PhysioStep>[
  const PhysioStep.waitFor(SP.exPatientsPick),
  const PhysioStep.tap(SP.exPatientsPick),
  const PhysioStep.waitFor(SP.exApply),
  for (final String n in names) PhysioStep.tap(n),
  const PhysioStep.tap(SP.exApply),
  const PhysioStep.waitFor(SP.exPatientsChange),
];

/// Neue Übung mit Text, Bild und gewählten Patienten (für die Zeilen des
/// Speicherns).
List<PhysioStep> _readyToSave(List<String> patients) => <PhysioStep>[
  ..._toNew,
  ..._fillText(),
  ..._fillValues,
  _toAssign,
  ..._pickPatients(patients),
];

// ---------------------------------------------------------------------------
// Szenarien
// ---------------------------------------------------------------------------

final List<PhysioScenario> kPhysioExerciseScenarios = <PhysioScenario>[
  // --- Liste -----------------------------------------------------------------
  PhysioScenario('ph-ex-list', prepare: _rich, steps: _toList),
  PhysioScenario(
    'ph-ex-list-practice',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toList,
      const PhysioStep.tap(SP.exSourcePractice, nth: 0),
    ],
  ),
  PhysioScenario(
    'ph-ex-list-catalog',
    prepare: _rich,
    steps: <PhysioStep>[..._toList, const PhysioStep.tap(SP.exSourceCatalog)],
  ),
  PhysioScenario(
    'ph-ex-list-practice-empty',
    prepare: _noPractice,
    steps: _toList,
  ),
  PhysioScenario('ph-ex-list-empty', prepare: _noExercises, steps: _toList),
  PhysioScenario(
    'ph-ex-list-search',
    prepare: _rich,
    steps: <PhysioStep>[..._toList, const PhysioStep.type(0, 'band')],
  ),
  PhysioScenario(
    'ph-ex-list-search-none',
    prepare: _rich,
    steps: <PhysioStep>[..._toList, const PhysioStep.type(0, 'zzz')],
  ),
  PhysioScenario(
    'ph-ex-list-filter',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toList,
      const PhysioStep.tap(SP.exFilter),
      const PhysioStep.waitFor(SP.exFilterPlace),
      const PhysioStep.tap('Zuhause', nth: -1),
    ],
  ),
  PhysioScenario(
    'ph-ex-list-filter-image',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toList,
      const PhysioStep.tap(SP.exFilter),
      const PhysioStep.waitFor(SP.exFilterPlace),
      const PhysioStep.tap('Zuhause', nth: -1),
      const PhysioStep.tap(SP.exImageWith),
    ],
  ),
  PhysioScenario(
    'ph-ex-list-filter-active',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toList,
      const PhysioStep.tap(SP.exFilter),
      const PhysioStep.waitFor(SP.exFilterPlace),
      const PhysioStep.tap('Zuhause', nth: -1),
      const PhysioStep.tap(SP.exImageWith),
      const PhysioStep.tap(SP.done),
      PhysioStep.waitFor(SP.exFilterCount(2)),
    ],
  ),
  PhysioScenario(
    'ph-ex-list-filter-none',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toList,
      const PhysioStep.tap(SP.exFilter),
      const PhysioStep.waitFor(SP.exFilterPlace),
      const PhysioStep.tap('Fitnessstudio'),
      const PhysioStep.tap(SP.done),
      const PhysioStep.waitFor(SP.exNoMatchFilter),
    ],
  ),
  PhysioScenario(
    'ph-ex-list-loading',
    loops: true,
    quickSteps: true,
    prepare: (PhysioFakeBackend f) => f.hold('loadExercises'),
    steps: <PhysioStep>[const PhysioStep.tap(SP.navExercises)],
  ),
  PhysioScenario(
    'ph-ex-list-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadExercises', PhysioFakeBackend.timeout),
    steps: <PhysioStep>[
      const PhysioStep.tap(SP.navExercises),
      const PhysioStep.waitFor(SP.exListFailed),
    ],
  ),
  PhysioScenario(
    'ph-ex-list-offline',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadExercises', PhysioFakeBackend.offline),
    steps: <PhysioStep>[
      const PhysioStep.tap(SP.navExercises),
      const PhysioStep.waitFor(SP.offlineTitle),
    ],
  ),

  // --- Katalog-Übung ---------------------------------------------------------
  PhysioScenario(
    'ph-ex-catalog',
    prepare: _rich,
    steps: _toCatalog(kExKniebeuge),
  ),
  PhysioScenario(
    'ph-ex-catalog-plain',
    prepare: _rich,
    steps: _toCatalog(kExBruecke),
  ),
  PhysioScenario(
    'ph-ex-copy',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toCatalog(kExKniebeuge),
      const PhysioStep.tap(SP.exCopyAction),
      const PhysioStep.waitFor(SP.exSectionAssign),
    ],
  ),

  // --- Baukasten neu ---------------------------------------------------------
  PhysioScenario('ph-ex-new', prepare: _rich, steps: _toNew),
  PhysioScenario(
    'ph-ex-new-filled',
    prepare: _rich,
    steps: <PhysioStep>[..._toNew, ..._fillText(), ..._fillValues],
  ),
  PhysioScenario(
    'ph-ex-new-errors',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toNew,
      _save,
      const PhysioStep.waitFor(SP.exValidationTitle),
    ],
  ),
  PhysioScenario(
    'ph-ex-new-errors-values',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toNew,
      const PhysioStep.type(0, 'Ausfallschritt vorwärts'),
      const PhysioStep.type(3, '0'),
      const PhysioStep.type(6, '0'),
      _save,
      const PhysioStep.waitFor(SP.exValidationTitle),
    ],
  ),
  PhysioScenario(
    'ph-ex-new-values-error',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toNew,
      ..._fillText(),
      const PhysioStep.type(3, '0'),
      const PhysioStep.type(6, '0'),
      _save,
      const PhysioStep.waitFor(SP.exValidationTitle),
      const PhysioStep.reveal(SP.exSectionValues, alignment: 0.02),
    ],
  ),
  PhysioScenario(
    'ph-ex-new-counter',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toNew,
      PhysioStep.type(0, 'Einbeiniges Gleichgewicht ${'x' * 71}'),
      const PhysioStep.type(1, 'Beschreibung'),
      PhysioStep.type(2, 'k' * 280),
      const PhysioStep.reveal(SP.exSectionExercise, alignment: 0.02),
    ],
  ),
  PhysioScenario(
    'ph-ex-new-too-long',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toNew,
      PhysioStep.type(0, 'Einbeiniges Gleichgewicht ${'x' * 90}'),
      PhysioStep.type(1, 'b' * 2040),
      PhysioStep.type(2, 'k' * 320),
      _save,
      const PhysioStep.waitFor(SP.exValidationTitle),
      const PhysioStep.reveal(SP.exSectionExercise, alignment: 0.02),
    ],
  ),
  PhysioScenario(
    'ph-ex-new-material',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toNew,
      const PhysioStep.type(8, 'Stuhl'),
      const PhysioStep.submit(8),
      const PhysioStep.type(8, 'Tür'),
      const PhysioStep.submit(8),
      const PhysioStep.reveal(SP.exSectionMaterial, alignment: 0.02),
    ],
  ),
  PhysioScenario(
    'ph-ex-new-place',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toNew,
      const PhysioStep.reveal(SP.exSectionPlace, alignment: 0.02),
      const PhysioStep.tap('Zuhause'),
      const PhysioStep.tap('Fitnessstudio'),
    ],
  ),
  PhysioScenario(
    'ph-ex-new-discard',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toNew,
      ..._fillText(),
      const PhysioStep.tap(SP.navExercises, nth: -1),
      const PhysioStep.waitFor(SP.discardTitle),
    ],
  ),

  // --- Bilder ----------------------------------------------------------------
  PhysioScenario(
    'ph-ex-img-empty',
    prepare: _rich,
    picks: _pickTwo(),
    steps: <PhysioStep>[..._toNew, _toImages],
  ),
  PhysioScenario(
    'ph-ex-img-stored',
    prepare: _rich,
    picks: _pickOne(),
    steps: <PhysioStep>[..._toEdit(kExBand), _toImages],
  ),
  PhysioScenario(
    'ph-ex-img-pending',
    prepare: _rich,
    picks: _pickTwo(),
    steps: <PhysioStep>[
      ..._toNew,
      _toImages,
      const PhysioStep.tap(SP.exImageAdd),
      const PhysioStep.waitFor(SP.exImagePending),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-full',
    prepare: _rich,
    picks: _pickOne(),
    steps: <PhysioStep>[..._toEdit(kExRudern), _toImages],
  ),
  PhysioScenario(
    'ph-ex-img-messages',
    prepare: _rich,
    picks: _pickMessages(),
    steps: <PhysioStep>[
      ..._toNew,
      _toImages,
      const PhysioStep.tap(SP.exImageAdd),
      const PhysioStep.waitFor(SP.exImagePending),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-limit-message',
    prepare: _rich,
    picks: _pickOverLimit(),
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      _toImages,
      const PhysioStep.tap(SP.exImageAdd),
      PhysioStep.waitFor(SP.exFileOverLimit(1, kExerciseMaxImages)),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-running',
    loops: true,
    quickSteps: true,
    prepare: (PhysioFakeBackend f) {
      _rich(f);
      f.hold('uploadExerciseImageFile');
    },
    picks: _pickTwo(),
    steps: <PhysioStep>[
      ..._toNew,
      ..._fillText(),
      _toImages,
      const PhysioStep.tap(SP.exImageAdd),
      const PhysioStep.waitFor(SP.exImagePending),
      _save,
      const PhysioStep.waitFor(SP.exImageRunning),
      _toImages,
    ],
  ),
  PhysioScenario(
    'ph-ex-img-failed',
    prepare: (PhysioFakeBackend f) {
      _rich(f);
      f.failNext('uploadExerciseImageFile', PhysioFakeBackend.offline);
    },
    picks: _pickTwo(),
    steps: <PhysioStep>[
      ..._toNew,
      ..._fillText(),
      _toImages,
      const PhysioStep.tap(SP.exImageAdd),
      const PhysioStep.waitFor(SP.exImagePending),
      _save,
      const PhysioStep.waitFor(SP.exImageFailed, contains: true),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-cancelled',
    loops: true,
    quickSteps: true,
    prepare: (PhysioFakeBackend f) {
      _rich(f);
      f.hold('uploadExerciseImageFile');
    },
    picks: _pickTwo(),
    steps: <PhysioStep>[
      ..._toNew,
      ..._fillText(),
      _toImages,
      const PhysioStep.tap(SP.exImageAdd),
      const PhysioStep.waitFor(SP.exImagePending),
      _save,
      const PhysioStep.waitFor(SP.exImageRunning),
      const PhysioStep.tap(SP.exImageCancel, nth: 0),
      const PhysioStep.waitFor(SP.exImageCancelled, contains: true),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-replacing',
    prepare: _rich,
    picks: _pickOne(),
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      _toImages,
      PhysioStep.tap(SP.exImageTitleMain(1)),
      const PhysioStep.waitFor(SP.exImageReplace),
      const PhysioStep.tap(SP.exImageReplace),
      const PhysioStep.waitFor(SP.exImageReplacing, contains: true),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-panel',
    prepare: _rich,
    picks: _pickOne(),
    steps: <PhysioStep>[
      ..._toEdit(kExRudern),
      _toImages,
      PhysioStep.tap(SP.exImageTitle(3)),
      const PhysioStep.waitFor(SP.exImageAltLabel),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-panel-first',
    prepare: _rich,
    picks: _pickOne(),
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      _toImages,
      PhysioStep.tap(SP.exImageTitleMain(1)),
      const PhysioStep.waitFor(SP.exImageAltLabel),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-panel-last',
    prepare: _rich,
    picks: _pickOne(),
    steps: <PhysioStep>[
      ..._toEdit(kExRudern),
      _toImages,
      PhysioStep.tap(SP.exImageTitle(4)),
      const PhysioStep.waitFor(SP.exImageAltLabel),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-panel-moved',
    prepare: _rich,
    picks: _pickOne(),
    steps: <PhysioStep>[
      ..._toEdit(kExRudern),
      _toImages,
      PhysioStep.tap(SP.exImageTitle(2)),
      const PhysioStep.waitFor(SP.exImageAltLabel),
      const PhysioStep.tap(SP.moveUp),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-panel-alt',
    prepare: _rich,
    picks: _pickOne(),
    steps: <PhysioStep>[
      ..._toEdit(kExRudern),
      _toImages,
      PhysioStep.tap(SP.exImageTitle(2)),
      const PhysioStep.waitFor(SP.exImageAltLabel),
      PhysioStep.type(
        -1,
        'Ellbogen gebeugt, das Band ist gespannt und die Schultern sind '
        'entspannt. ${'Mehr Text ' * 17}',
      ),
    ],
  ),
  PhysioScenario(
    'ph-ex-img-removed',
    prepare: _rich,
    picks: _pickOne(),
    steps: <PhysioStep>[
      ..._toEdit(kExRudern),
      _toImages,
      PhysioStep.tap(SP.exImageTitle(2)),
      const PhysioStep.waitFor(SP.exImageRemove),
      const PhysioStep.tap(SP.exImageRemove),
      const PhysioStep.waitFor(SP.exImageRemoved),
    ],
  ),

  // --- Zuweisen --------------------------------------------------------------
  PhysioScenario(
    'ph-ex-assign-empty',
    prepare: _richPhases,
    steps: <PhysioStep>[..._toNew, _toAssign],
  ),
  PhysioScenario(
    'ph-ex-assign-picker',
    prepare: _richPhases,
    steps: <PhysioStep>[
      ..._toNew,
      _toAssign,
      const PhysioStep.tap(SP.exPatientsPick),
      const PhysioStep.waitFor(SP.exApply),
    ],
  ),
  PhysioScenario(
    'ph-ex-assign-two',
    prepare: _richPhases,
    steps: <PhysioStep>[
      ..._toNew,
      _toAssign,
      ..._pickPatients(<String>[_jonas, _mia]),
      _toAssign,
    ],
  ),
  PhysioScenario(
    'ph-ex-assign-phase',
    prepare: _richPhases,
    steps: <PhysioStep>[
      ..._toNew,
      _toAssign,
      ..._pickPatients(<String>[_jonas, _mia]),
      const PhysioStep.tap(_mia),
      const PhysioStep.waitFor('Phase von Mia Brandt'),
    ],
  ),
  PhysioScenario(
    'ph-ex-assign-start-off',
    prepare: _richPhases,
    steps: <PhysioStep>[
      ..._toNew,
      _toAssign,
      ..._pickPatients(<String>[_jonas, _mia]),
      const PhysioStep.tap(SP.exStartNow),
      const PhysioStep.waitFor(SP.releaseOnDate),
      const PhysioStep.reveal(SP.exStartNow, alignment: 0.02),
    ],
  ),
  PhysioScenario(
    'ph-ex-assign-date',
    prepare: _richPhases,
    steps: <PhysioStep>[
      ..._toNew,
      _toAssign,
      ..._pickPatients(<String>[_jonas, _mia]),
      const PhysioStep.tap(SP.exStartNow),
      const PhysioStep.tap(SP.releaseOnDate),
      const PhysioStep.tap(SP.dateLabel),
      const PhysioStep.pause(20),
      const PhysioStep.tap('28'),
      const PhysioStep.tap(SP.exApply, optional: true),
      const PhysioStep.reveal(SP.exStartNow, alignment: 0.02),
    ],
  ),
  PhysioScenario(
    'ph-ex-assign-with-phase',
    prepare: _richPhases,
    steps: <PhysioStep>[
      ..._toNew,
      _toAssign,
      ..._pickPatients(<String>[_jonas, _mia]),
      const PhysioStep.tap(SP.exStartNow),
      const PhysioStep.tap(SP.releaseWithPhase),
      const PhysioStep.reveal(SP.exStartNow, alignment: 0.02),
    ],
  ),
  PhysioScenario(
    'ph-ex-assign-issues',
    prepare: _richPhases,
    steps: <PhysioStep>[
      ..._toNew,
      ..._fillText(),
      _toAssign,
      ..._pickPatients(<String>[_jonas, _mia]),
      const PhysioStep.tap(SP.exStartNow),
      _save,
      const PhysioStep.waitFor(SP.exValidationTitle),
    ],
  ),
  PhysioScenario(
    'ph-ex-assign-error',
    prepare: _richPhases,
    steps: <PhysioStep>[
      ..._readyToSave(<String>[_jonas, _mia, _tom]),
      PhysioStep.run((PhysioWorld w) async {
        // Drei Pläne ändern sich, bevor gespeichert wird.
        w.fake.plans['plan-pat-jonas']!.closed = true;
        w.fake.plans['plan-pat-mia']!.phases = <Phase>[];
        w.fake.plans['plan-pat-tom']!.closed = true;
      }),
      _save,
      const PhysioStep.waitFor(SP.exAssignPartialTitle),
    ],
  ),
  PhysioScenario(
    'ph-ex-assign-offline',
    prepare: (PhysioFakeBackend f) {
      _richPhases(f);
      f.failNext('assignExercise', PhysioFakeBackend.offline);
    },
    steps: <PhysioStep>[
      ..._readyToSave(<String>[_jonas, _mia]),
      _save,
      const PhysioStep.waitFor(SP.exAssignPartialTitle),
    ],
  ),

  // --- Speichern -------------------------------------------------------------
  PhysioScenario(
    'ph-ex-save-running',
    loops: true,
    quickSteps: true,
    prepare: (PhysioFakeBackend f) {
      _rich(f);
      f.hold('createExercise');
    },
    steps: <PhysioStep>[..._toNew, ..._fillText(), ..._fillValues, _save],
  ),
  PhysioScenario(
    'ph-ex-save-error',
    prepare: (PhysioFakeBackend f) {
      _rich(f);
      f.failNext('createExercise', PhysioFakeBackend.timeout);
    },
    steps: <PhysioStep>[
      ..._toNew,
      ..._fillText(),
      ..._fillValues,
      _save,
      const PhysioStep.waitFor(SP.exSaveFailed),
    ],
  ),
  PhysioScenario(
    'ph-ex-save-offline',
    prepare: (PhysioFakeBackend f) {
      _rich(f);
      f.failNext('createExercise', PhysioFakeBackend.offline);
    },
    steps: <PhysioStep>[
      ..._toNew,
      ..._fillText(),
      ..._fillValues,
      _save,
      const PhysioStep.waitFor(SP.offlineTitle),
    ],
  ),
  PhysioScenario(
    'ph-ex-save-conflict',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      const PhysioStep.type(0, 'Seitschritt mit Miniband'),
      PhysioStep.run((PhysioWorld w) async {
        // Ein anderer Physio hat die Übung inzwischen gespeichert.
        w.fake.exerciseExtras['ex-band']!.updatedAt = DateTime.utc(
          2026,
          12,
          21,
          9,
        );
        w.fake.exerciseExtras['ex-band']!.description = 'Anders beschrieben.';
      }),
      _save,
      const PhysioStep.waitFor(SP.exConflictTitle),
    ],
  ),
  PhysioScenario(
    'ph-ex-save-expired',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toNew,
      ..._fillText(),
      ..._fillValues,
      PhysioStep.run((PhysioWorld w) async => w.fake.expireSession()),
      _save,
      const PhysioStep.pause(30),
      const PhysioStep.blur(),
    ],
  ),

  // --- Ändern ----------------------------------------------------------------
  PhysioScenario('ph-ex-edit', prepare: _rich, steps: _toEdit(kExBand)),
  PhysioScenario(
    'ph-ex-edit-changed',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      const PhysioStep.type(0, 'Seitschritt mit Miniband'),
    ],
  ),
  PhysioScenario(
    'ph-ex-edit-loading',
    loops: true,
    quickSteps: true,
    prepare: (PhysioFakeBackend f) {
      _rich(f);
      f.hold('loadExercise');
    },
    steps: <PhysioStep>[..._toList, const PhysioStep.tap(kExBand)],
  ),
  PhysioScenario(
    'ph-ex-edit-error',
    prepare: (PhysioFakeBackend f) {
      _rich(f);
      f.failNext('loadExercise', PhysioFakeBackend.timeout);
    },
    steps: <PhysioStep>[
      ..._toList,
      const PhysioStep.tap(kExBand),
      const PhysioStep.waitFor(SP.exLoadFailed),
    ],
  ),
  PhysioScenario(
    'ph-ex-edit-offline',
    prepare: (PhysioFakeBackend f) {
      _rich(f);
      f.failNext('loadExercise', PhysioFakeBackend.offline);
    },
    steps: <PhysioStep>[
      ..._toList,
      const PhysioStep.tap(kExBand),
      const PhysioStep.waitFor(SP.offlineTitle),
    ],
  ),
  PhysioScenario(
    'ph-ex-edit-not-found',
    prepare: _rich,
    steps: <PhysioStep>[
      ..._toList,
      PhysioStep.run((PhysioWorld w) async {
        w.fake.exercises.removeWhere((ExerciseOption e) => e.id == 'ex-band');
      }),
      const PhysioStep.tap(kExBand),
      const PhysioStep.waitFor(SP.exNotFoundTitle),
    ],
  ),

  // --- Vorschau --------------------------------------------------------------
  PhysioScenario(
    'ph-ex-preview',
    prepare: _rich,
    sizes: PhysioSizes.desktopOnly,
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      // Ab 130 % Schrift steht die Vorschau nicht in einer Spalte (Matrix).
      const PhysioStep.pause(10),
    ],
  ),
  PhysioScenario(
    'ph-ex-preview-detail',
    prepare: _rich,
    sizes: PhysioSizes.desktopOnly,
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      const PhysioStep.tap(SP.exPreviewDetail, optional: true),
    ],
  ),
  PhysioScenario(
    'ph-ex-preview-session',
    prepare: _rich,
    sizes: PhysioSizes.desktopOnly,
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      const PhysioStep.tap(SP.exPreviewSession, optional: true),
    ],
  ),
  PhysioScenario(
    'ph-ex-preview-no-image',
    prepare: _rich,
    sizes: PhysioSizes.desktopOnly,
    steps: <PhysioStep>[
      ..._toEdit(kExSchulter),
      const PhysioStep.tap(SP.exPreviewDetail, optional: true),
    ],
  ),
  PhysioScenario(
    'ph-ex-preview-empty',
    prepare: _rich,
    sizes: PhysioSizes.desktopOnly,
    steps: <PhysioStep>[
      ..._toNew,
      const PhysioStep.tap(SP.exPreviewDetail, optional: true),
    ],
  ),
  PhysioScenario(
    'ph-ex-preview-panel',
    prepare: _rich,
    sizes: PhysioSizes.phoneOnly,
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      const PhysioStep.tap(SP.exPreviewShow),
      const PhysioStep.waitFor(SP.exPreviewHint),
    ],
  ),
  PhysioScenario(
    'ph-ex-preview-panel-detail',
    prepare: _rich,
    sizes: PhysioSizes.phoneOnly,
    steps: <PhysioStep>[
      ..._toEdit(kExBand),
      const PhysioStep.tap(SP.exPreviewShow),
      const PhysioStep.waitFor(SP.exPreviewHint),
      const PhysioStep.tap(SP.exPreviewDetail),
    ],
  ),
  PhysioScenario(
    'ph-ex-preview-panel-empty',
    prepare: _rich,
    sizes: PhysioSizes.phoneOnly,
    steps: <PhysioStep>[
      ..._toNew,
      const PhysioStep.tap(SP.exPreviewShow),
      const PhysioStep.waitFor(SP.exPreviewHint),
    ],
  ),

  // --- Plan-Editor: Katalogzeilen mit und ohne Bildkachel ----------------------
  PhysioScenario(
    'ph-ex-plan-catalog',
    prepare: _rich,
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      const PhysioStep.tap(SP.addExercise, optional: true),
      const PhysioStep.waitFor(SP.searchExercise),
    ],
  ),
];
