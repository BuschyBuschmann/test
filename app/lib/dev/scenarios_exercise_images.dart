// Szenarien „Übungsbilder beim Patienten“ (L8, F2-9d; Brief E-V3-12, 7 und 14;
// UI-L8-33 bis UI-L8-38). Präfix `ex-img-`.
//
// Jedes Szenario ist ein bestehendes Szenario der Patienten-App im
// Backend-Modus (`sh-board`, `sh-detail`, `se-count-0`) mit demselben Weg und
// denselben Texten; nur der Plan der Übungen bekommt Bilder, Kurzanleitung und
// Belastungshinweis, und das Fake-Backend liefert die Bilddateien nach
// [ImageDownloadSeed] aus (normal, hängt, scheitert, offline). Die Bilder sind
// kleine, erzeugte Farbflächen ([previewJpeg]): bei jedem Lauf dieselben Bytes.
import 'dart:typed_data';

import '../logic/exercise_image.dart' show ImageKind, exerciseImagePath;
import '../logic/framework.dart';
import 'preview_images.dart';
import 'scenario_core.dart';
import 'scenarios_session.dart';
import 'scenarios_today_plan.dart';

/// Praxis der Bildpfade (nur für den Dateinamen im Fake-Speicher).
const String _practice = 'practice-1';

/// Was eine Übung an Bildern und Texten bekommt.
class _Spec {
  const _Spec({
    this.images = 0,
    this.alt = const <String?>[],
    this.shortInstruction,
    this.description,
    this.loadNote,
  });

  final int images;
  final List<String?> alt;
  final String? shortInstruction;
  final String? description;
  final String? loadNote;
}

const String _kurz = 'Rücken gerade, Knie über dem Fuß, langsam bewegen.';
const String _lang =
    'Aufrecht auf die Stuhlkante setzen, Füße hüftbreit. Langsam aufstehen, '
    'oben kurz die Hüfte strecken und mit Kontrolle wieder absetzen. Das Knie '
    'bleibt über dem Fuß, der Rücken gerade.';
const String _note = 'Nur bis zur Schmerzgrenze, nicht ins Hohlkreuz fallen.';

const List<String?> _alt2 = <String?>[
  'Startposition: Sitzen auf der Stuhlkante, Arme vor der Brust',
  'Endposition: aufrecht stehen, Hüfte gestreckt',
];

/// Übungen mit Bildern: `i1` zwei (mit Bildbeschreibung), `i2` und `i3` eines.
const Map<String, _Spec> _all = <String, _Spec>{
  'i1': _Spec(
    images: 2,
    alt: _alt2,
    shortInstruction: _kurz,
    description: _lang,
    loadNote: _note,
  ),
  'i2': _Spec(images: 1, shortInstruction: 'Rücken an der Wand lassen.'),
  'i3': _Spec(images: 1),
};

/// Nur `i1` mit Bild (gemischte Liste: die anderen zeigen den Rückfall).
const Map<String, _Spec> _mixed = <String, _Spec>{
  'i1': _Spec(images: 2, alt: _alt2, shortInstruction: _kurz),
};

/// `i1` mit vier Bildern (Höchstzahl).
const Map<String, _Spec> _four = <String, _Spec>{
  'i1': _Spec(
    images: 4,
    alt: <String?>[
      'Startposition: Sitzen auf der Stuhlkante',
      'Zwischenposition: Oberkörper nach vorn',
      'Zwischenposition: Gesäß hebt ab',
      'Endposition: aufrecht stehen',
    ],
    shortInstruction: _kurz,
    description: _lang,
    loadNote: _note,
  ),
};

/// `i1` ohne Bild, aber mit allen Texten (Detail ohne Bildbereich).
const Map<String, _Spec> _textOnly = <String, _Spec>{
  'i1': _Spec(shortInstruction: _kurz, description: _lang, loadNote: _note),
};

ImageKind _kind(int i) =>
    i == 0 ? ImageKind.start : (i == 1 ? ImageKind.end : ImageKind.other);

/// Plan, Übungen und Dateien des Szenarios nach [specs].
(Framework, Map<String, Uint8List>) _decorate(
  Framework f,
  Map<String, _Spec> specs,
) {
  final Map<String, Uint8List> files = <String, Uint8List>{};
  final List<Exercise> exercises = <Exercise>[];
  for (final Exercise e in f.exercises) {
    final _Spec? s = specs[e.id.substring(3)];
    if (s == null) {
      exercises.add(e);
      continue;
    }
    final List<ExerciseImageRef> refs = <ExerciseImageRef>[];
    for (int i = 0; i < s.images; i++) {
      final String id = 'img-${e.id}-$i';
      final String path = exerciseImagePath(_practice, e.id, id);
      refs.add(
        ExerciseImageRef(
          id: id,
          path: path,
          position: i,
          kind: _kind(i),
          altText: i < s.alt.length ? s.alt[i] : null,
        ),
      );
      files[path] = previewJpeg(
        seed: i + e.id.length,
        height: i.isOdd ? 480 : 360,
      );
    }
    exercises.add(
      Exercise(
        id: e.id,
        name: e.name,
        description: s.description ?? e.description,
        isExample: e.isExample,
        shortInstruction: s.shortInstruction ?? e.shortInstruction,
        materials: e.materials,
        locations: e.locations,
        images: refs,
      ),
    );
  }
  final Plan? p = f.plan;
  final Plan? plan = p == null
      ? null
      : Plan(
          id: p.id,
          injuryId: p.injuryId,
          version: p.version,
          currentPhaseId: p.currentPhaseId,
          closed: p.closed,
          phases: p.phases,
          updatedAt: p.updatedAt,
          items: <PlanItem>[
            for (final PlanItem i in p.items)
              if (specs[i.exerciseId.substring(3)]?.loadNote != null)
                PlanItem(
                  id: i.id,
                  phaseId: i.phaseId,
                  exerciseId: i.exerciseId,
                  position: i.position,
                  sets: i.sets,
                  reps: i.reps,
                  durationSec: i.durationSec,
                  weightKg: i.weightKg,
                  pauseSec: i.pauseSec,
                  loadNote: specs[i.exerciseId.substring(3)]!.loadNote,
                  release: i.release,
                  releaseOn: i.releaseOn,
                  releaseWithPhaseId: i.releaseWithPhaseId,
                  easierVariantOf: i.easierVariantOf,
                )
              else
                i,
          ],
        );
  return (
    Framework(
      patient: f.patient,
      injury: f.injury,
      plan: plan,
      exercises: exercises,
      treaters: f.treaters,
      appointments: f.appointments,
      history: f.history,
      questions: f.questions,
    ),
    files,
  );
}

/// Das Szenario [base] mit Bildern nach [specs] und Abruf nach [download].
Scenario _ex(
  String id,
  String base,
  Map<String, _Spec> specs, {
  ImageDownloadSeed download = ImageDownloadSeed.normal,
  bool loops = false,
}) {
  final Scenario b = _baseScenario(base);
  return Scenario(
    id: id,
    app: (ScenarioEnv env) {
      final AppSeed seed = b.app!(env);
      final BoundSeed bound = seed.bound!;
      final (Framework, Map<String, Uint8List>) d = _decorate(
        bound.framework,
        specs,
      );
      return seed.withBound(
        bound.withImages(framework: d.$1, files: d.$2, download: download),
      );
    },
    expectsPrimary: b.expectsPrimary,
    primaryBarBelowScale: b.primaryBarBelowScale,
    expectsNav: b.expectsNav,
    expectsHeader: b.expectsHeader,
    loops: loops || b.loops,
  );
}

Scenario _baseScenario(String id) {
  for (final Scenario s in <Scenario>[
    ...kTodayPlanScenarios,
    ...kSessionScenarios,
  ]) {
    if (s.id == id) return s;
  }
  throw StateError('Unbekanntes Basisszenario $id');
}

/// Szenarien dieses Bereichs.
final List<Scenario> kExerciseImageScenarios = <Scenario>[
  // Liste (Heute): alle Zeilen mit Kachel, gemischt, Zustände.
  _ex('ex-img-row', 'sh-board', _all),
  _ex('ex-img-row-mixed', 'sh-board', _mixed),
  _ex(
    'ex-img-row-loading',
    'sh-board',
    _all,
    download: ImageDownloadSeed.loading,
  ),
  _ex(
    'ex-img-row-failed',
    'sh-board',
    _all,
    download: ImageDownloadSeed.failed,
  ),
  _ex(
    'ex-img-row-offline',
    'sh-board',
    _all,
    download: ImageDownloadSeed.offline,
  ),

  // Übungsdetail aus dem Plan: Bilder, Beschreibung, Kurzanleitung, Material,
  // Ort, Belastungshinweis.
  _ex('ex-img-detail', 'sh-detail', _all),
  _ex('ex-img-detail-four', 'sh-detail', _four),
  _ex('ex-img-detail-none', 'sh-detail', _textOnly),
  _ex(
    'ex-img-detail-loading',
    'sh-detail',
    _all,
    download: ImageDownloadSeed.loading,
    loops: true,
  ),
  _ex(
    'ex-img-detail-failed',
    'sh-detail',
    _all,
    download: ImageDownloadSeed.failed,
  ),
  _ex(
    'ex-img-detail-offline',
    'sh-detail',
    _all,
    download: ImageDownloadSeed.offline,
  ),

  // Session: Titelbild über dem Namen, Rückfall ohne Bild.
  _ex('ex-img-session', 'se-count-0', _all),
  _ex('ex-img-session-none', 'se-count-0', _textOnly),
  _ex(
    'ex-img-session-loading',
    'se-count-0',
    _all,
    download: ImageDownloadSeed.loading,
  ),
  _ex(
    'ex-img-session-failed',
    'se-count-0',
    _all,
    download: ImageDownloadSeed.failed,
  ),
];
