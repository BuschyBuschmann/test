// Entwurf des Plans zum Bearbeiten im Plan-Editor (Plan F2-7, P-3). Phasen und
// Positionen tragen stabile, vom Client erzeugte IDs; alle Operationen liefern
// einen neuen, unveränderlichen Entwurf samt Hinweisen auf Folgen. Der
// Entwurf bleibt im Speicher (nie in den lokalen Speicher, A14). Das Senden
// geschieht über [PlanDraft.toSavePayload] im Format von `save_plan`; geprüft
// wird mit `validatePlanDraft` (plan_validation.dart). Reine Dart-Logik.
import 'dart:convert';

import 'clock.dart';
import 'framework.dart';
import 'ids.dart';
import 'json_support.dart';
import 'text_trim.dart';

/// Sentinel für „Feld nicht ändern“ in `copyWith` (damit `null` setzen geht).
const Object _keep = Object();

class DraftPhase {
  const DraftPhase({
    required this.id,
    required this.title,
    required this.plannedWeeks,
  });

  final String id;
  final String title;
  final int plannedWeeks;

  DraftPhase copyWith({String? title, int? plannedWeeks}) => DraftPhase(
    id: id,
    title: title ?? this.title,
    plannedWeeks: plannedWeeks ?? this.plannedWeeks,
  );
}

class DraftItem {
  const DraftItem({
    required this.id,
    required this.phaseId,
    required this.exerciseId,
    this.sets,
    this.reps,
    this.durationSec,
    this.weightKg,
    this.pauseSec,
    this.loadNote,
    this.release = Release.active,
    this.releaseOn,
    this.releaseWithPhaseId,
    this.easierVariantOf,
  });

  final String id;
  final String phaseId;
  final String exerciseId;
  final int? sets;
  final int? reps;
  final int? durationSec;
  final double? weightKg;
  final int? pauseSec;
  final String? loadNote;
  final Release release;
  final LocalDay? releaseOn;
  final String? releaseWithPhaseId;
  final String? easierVariantOf;

  /// Ändert Felder; ein nicht genannter Parameter bleibt, ein genannter
  /// `null` setzt das Feld zurück. `id` ändert sich nie.
  DraftItem copyWith({
    String? phaseId,
    String? exerciseId,
    Object? sets = _keep,
    Object? reps = _keep,
    Object? durationSec = _keep,
    Object? weightKg = _keep,
    Object? pauseSec = _keep,
    Object? loadNote = _keep,
    Release? release,
    Object? releaseOn = _keep,
    Object? releaseWithPhaseId = _keep,
    Object? easierVariantOf = _keep,
  }) => DraftItem(
    id: id,
    phaseId: phaseId ?? this.phaseId,
    exerciseId: exerciseId ?? this.exerciseId,
    sets: identical(sets, _keep) ? this.sets : sets as int?,
    reps: identical(reps, _keep) ? this.reps : reps as int?,
    durationSec: identical(durationSec, _keep)
        ? this.durationSec
        : durationSec as int?,
    weightKg: identical(weightKg, _keep) ? this.weightKg : weightKg as double?,
    pauseSec: identical(pauseSec, _keep) ? this.pauseSec : pauseSec as int?,
    loadNote: identical(loadNote, _keep) ? this.loadNote : loadNote as String?,
    release: release ?? this.release,
    releaseOn: identical(releaseOn, _keep)
        ? this.releaseOn
        : releaseOn as LocalDay?,
    releaseWithPhaseId: identical(releaseWithPhaseId, _keep)
        ? this.releaseWithPhaseId
        : releaseWithPhaseId as String?,
    easierVariantOf: identical(easierVariantOf, _keep)
        ? this.easierVariantOf
        : easierVariantOf as String?,
  );
}

/// Vorgaben einer Übung, mit denen eine neue Position beginnt (Spalten
/// `default_*` und `pause_sec` von `exercises`).
class ExerciseDefaults {
  const ExerciseDefaults({
    required this.exerciseId,
    this.sets,
    this.reps,
    this.durationSec,
    this.weightKg,
    this.pauseSec,
  });

  final String exerciseId;
  final int? sets;
  final int? reps;
  final int? durationSec;
  final double? weightKg;
  final int? pauseSec;
}

/// Folgen einer Operation, die der Editor dem Physio melden soll.
enum DraftNotice {
  /// Die gelöschte Phase war die aktuelle; die erste verbleibende gilt jetzt.
  currentPhaseReset,

  /// Positionen mit Freischaltung „mit Phase“ auf eine gelöschte Phase: die
  /// Angabe ist entfernt, die Freischaltung bleibt „vorbereitet“ und ist
  /// unvollständig, bis Datum oder Phase gewählt ist (nie stillschweigend
  /// freigeschaltet).
  releasesCleared,

  /// Leichtere Varianten verloren ihre Basisposition und sind normale
  /// Positionen.
  variantsDetached,

  /// Mit der Phase wurden Positionen gelöscht.
  itemsRemoved,

  /// „Leichtere Variante“ nicht gesetzt (Ziel ungültig).
  variantRejected,
}

/// Ergebnis einer Operation: neuer Entwurf und Hinweise.
class DraftEdit {
  const DraftEdit(this.draft, [this.notices = const <DraftNotice>{}]);

  final PlanDraft draft;
  final Set<DraftNotice> notices;

  bool has(DraftNotice n) => notices.contains(n);
}

/// Phasen, die beim Vorrücken der aktuellen Phase übergangen werden (Ausschnitt
/// 2.4.6, E-V3-7: eine verlassene Phase ohne erledigte Einheit erscheint beim
/// Patienten als „ausgelassen“).
class PhaseSkipWarning {
  const PhaseSkipWarning(this.passedPhaseIds);

  /// Von der bisherigen aktuellen Phase (einschließlich) bis zur neuen
  /// (ausschließlich), in Planreihenfolge.
  final List<String> passedPhaseIds;
}

/// Hinweis, wenn die aktuelle Phase von [oldCurrentId] auf [newCurrentId]
/// nach vorn rückt; `null` bei Rückschritt, gleicher oder unbekannter Phase
/// oder fehlender bisheriger aktueller Phase.
PhaseSkipWarning? phaseSkipWarning(
  List<DraftPhase> phases,
  String? oldCurrentId,
  String? newCurrentId,
) {
  if (oldCurrentId == null || newCurrentId == null) return null;
  final int from = phases.indexWhere((DraftPhase p) => p.id == oldCurrentId);
  final int to = phases.indexWhere((DraftPhase p) => p.id == newCurrentId);
  if (from < 0 || to < 0 || to <= from) return null;
  return PhaseSkipWarning(<String>[
    for (int i = from; i < to; i++) phases[i].id,
  ]);
}

class PlanDraft {
  PlanDraft._({
    required this.planId,
    required this.currentPhaseId,
    required List<DraftPhase> phases,
    required List<DraftItem> items,
    required this.baseline,
  }) : phases = List<DraftPhase>.unmodifiable(phases),
       items = List<DraftItem>.unmodifiable(items);

  /// Entwurf aus dem geladenen Plan; [isDirty] ist danach `false`.
  factory PlanDraft.fromPlan(Plan plan) {
    final List<DraftPhase> phases = <DraftPhase>[
      for (final Phase p in plan.phases)
        DraftPhase(id: p.id, title: p.title, plannedWeeks: p.plannedWeeks),
    ];
    final List<DraftItem> items = <DraftItem>[
      for (final Phase p in plan.phases)
        for (final PlanItem i in plan.itemsOfPhase(p.id))
          DraftItem(
            id: i.id,
            phaseId: i.phaseId,
            exerciseId: i.exerciseId,
            sets: i.sets,
            reps: i.reps,
            durationSec: i.durationSec,
            weightKg: i.weightKg,
            pauseSec: i.pauseSec,
            loadNote: i.loadNote,
            release: i.release,
            releaseOn: i.releaseOn,
            releaseWithPhaseId: i.releaseWithPhaseId,
            easierVariantOf: i.easierVariantOf,
          ),
    ];
    final PlanDraft raw = PlanDraft._(
      planId: plan.id,
      currentPhaseId: plan.currentPhase?.id,
      phases: phases,
      items: items,
      baseline: '',
    );
    return raw._withBaseline(raw._canonical());
  }

  /// Entwurf aus beliebigen Teilen, ohne Prüfung (z. B. um einen im Speicher
  /// gehaltenen Entwurf wiederherzustellen oder ungültige Zustände zu prüfen);
  /// [isDirty] ist danach `false`.
  factory PlanDraft.raw({
    required String planId,
    required String? currentPhaseId,
    required List<DraftPhase> phases,
    required List<DraftItem> items,
  }) {
    final PlanDraft d = PlanDraft._(
      planId: planId,
      currentPhaseId: currentPhaseId,
      phases: phases,
      items: items,
      baseline: '',
    );
    return d._withBaseline(d._canonical());
  }

  /// Entwurf aus einer Vorlage (`plan_templates.payload`, 0-basierte Indizes
  /// für `release_with_phase` und `easier_variant_of`); alle IDs sind neu. Der
  /// geladene Stand ist ein leerer Plan, [isDirty] ist also bei Inhalt `true`.
  /// Unlesbare Vorlage: [UnreadableDataException].
  factory PlanDraft.fromTemplatePayload(
    Json payload, {
    required String planId,
    String Function()? newId,
  }) {
    final String Function() gen = newId ?? newUuid;
    final List<Json> phaseJson = reqJsonList(payload, 'phases');
    final List<String> phaseIds = <String>[for (final _ in phaseJson) gen()];
    final List<DraftPhase> phases = <DraftPhase>[];
    final List<DraftItem> items = <DraftItem>[];
    for (int p = 0; p < phaseJson.length; p++) {
      final Json pj = phaseJson[p];
      phases.add(
        DraftPhase(
          id: phaseIds[p],
          title: reqString(pj, 'title'),
          plannedWeeks: inRange(
            reqInt(pj, 'planned_weeks'),
            1,
            52,
            'planned_weeks',
          ),
        ),
      );
      final List<Json> itemJson = optJsonList(pj, 'items');
      final List<String> itemIds = <String>[for (final _ in itemJson) gen()];
      for (int k = 0; k < itemJson.length; k++) {
        final Json ij = itemJson[k];
        final Release? release = Release.fromDb(
          optString(ij, 'release', 'active'),
        );
        if (release == null) unreadable('template.release: unbekannter Wert');
        final int? rwp = optIntOrNull(ij, 'release_with_phase');
        if (rwp != null && (rwp < 0 || rwp >= phaseIds.length)) {
          unreadable('template.release_with_phase: außerhalb');
        }
        final int? variant = optIntOrNull(ij, 'easier_variant_of');
        if (variant != null && (variant < 0 || variant >= itemIds.length)) {
          unreadable('template.easier_variant_of: außerhalb');
        }
        items.add(
          DraftItem(
            id: itemIds[k],
            phaseId: phaseIds[p],
            exerciseId: reqString(ij, 'exercise_id'),
            sets: optIntOrNull(ij, 'sets'),
            reps: optIntOrNull(ij, 'reps'),
            durationSec: optIntOrNull(ij, 'duration_sec'),
            weightKg: optDoubleOrNull(ij, 'weight_kg'),
            pauseSec: optIntOrNull(ij, 'pause_sec'),
            loadNote: optStringOrNull(ij, 'load_note'),
            release: release,
            releaseOn: optDay(ij, 'release_on'),
            releaseWithPhaseId: rwp == null ? null : phaseIds[rwp],
            easierVariantOf: variant == null ? null : itemIds[variant],
          ),
        );
      }
    }
    final PlanDraft empty = PlanDraft._(
      planId: planId,
      currentPhaseId: null,
      phases: const <DraftPhase>[],
      items: const <DraftItem>[],
      baseline: '',
    );
    return PlanDraft._(
      planId: planId,
      currentPhaseId: phases.isEmpty ? null : phases.first.id,
      phases: phases,
      items: items,
      baseline: empty._canonical(),
    );
  }

  final String planId;
  final String? currentPhaseId;

  /// In Planreihenfolge.
  final List<DraftPhase> phases;

  /// Reihenfolge je Phase = Reihenfolge in dieser Liste.
  final List<DraftItem> items;

  /// Kanonische Form des geladenen Stands (Vergleich für [isDirty]).
  final String baseline;

  PlanDraft _withBaseline(String baseline) => PlanDraft._(
    planId: planId,
    currentPhaseId: currentPhaseId,
    phases: phases,
    items: items,
    baseline: baseline,
  );

  PlanDraft _next({
    String? Function()? currentPhaseId,
    List<DraftPhase>? phases,
    List<DraftItem>? items,
  }) => PlanDraft._(
    planId: planId,
    currentPhaseId: currentPhaseId == null
        ? this.currentPhaseId
        : currentPhaseId(),
    phases: phases ?? this.phases,
    items: items ?? this.items,
    baseline: baseline,
  );

  DraftPhase? phaseById(String id) {
    for (final DraftPhase p in phases) {
      if (p.id == id) return p;
    }
    return null;
  }

  DraftItem? itemById(String id) {
    for (final DraftItem i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  List<DraftItem> itemsOfPhase(String phaseId) => <DraftItem>[
    for (final DraftItem i in items)
      if (i.phaseId == phaseId) i,
  ];

  /// Weicht der Entwurf vom geladenen Stand ab (Inhalt, nicht Reihenfolge der
  /// Liste über Phasen hinweg)?
  bool get isDirty => _canonical() != baseline;

  // --- Phasen --------------------------------------------------------------

  /// Neue Phase am Ende (oder an [index]). Die erste Phase wird zur aktuellen.
  DraftEdit addPhase({
    required String title,
    required int plannedWeeks,
    String? id,
    int? index,
  }) {
    final DraftPhase p = DraftPhase(
      id: id ?? newUuid(),
      title: title,
      plannedWeeks: plannedWeeks,
    );
    final List<DraftPhase> next = List<DraftPhase>.of(phases)
      ..insert(_clampIndex(index, phases.length), p);
    return DraftEdit(
      _next(phases: next, currentPhaseId: () => currentPhaseId ?? p.id),
    );
  }

  DraftEdit updatePhase(String id, {String? title, int? plannedWeeks}) {
    if (phaseById(id) == null) return DraftEdit(this);
    return DraftEdit(
      _next(
        phases: <DraftPhase>[
          for (final DraftPhase p in phases)
            if (p.id == id)
              p.copyWith(title: title, plannedWeeks: plannedWeeks)
            else
              p,
        ],
      ),
    );
  }

  /// Verschiebt die Phase an die Stelle [toIndex] (0-basiert, nach dem
  /// Herausnehmen gezählt).
  DraftEdit movePhase(String id, int toIndex) {
    final int from = phases.indexWhere((DraftPhase p) => p.id == id);
    if (from < 0) return DraftEdit(this);
    final List<DraftPhase> next = List<DraftPhase>.of(phases);
    final DraftPhase p = next.removeAt(from);
    next.insert(_clampIndex(toIndex, next.length), p);
    return DraftEdit(_next(phases: next));
  }

  /// Löscht Phase samt Positionen (Datenbank: Kaskade). Folgen: aktuelle Phase,
  /// Freischaltungen „mit Phase“ auf diese Phase.
  DraftEdit deletePhase(String id) {
    if (phaseById(id) == null) return DraftEdit(this);
    final Set<DraftNotice> notices = <DraftNotice>{};
    final List<DraftPhase> nextPhases = <DraftPhase>[
      for (final DraftPhase p in phases)
        if (p.id != id) p,
    ];
    final List<DraftItem> kept = <DraftItem>[];
    for (final DraftItem i in items) {
      if (i.phaseId == id) {
        notices.add(DraftNotice.itemsRemoved);
        continue;
      }
      if (i.releaseWithPhaseId == id) {
        notices.add(DraftNotice.releasesCleared);
        kept.add(i.copyWith(releaseWithPhaseId: null));
      } else {
        kept.add(i);
      }
    }
    String? nextCurrent = currentPhaseId;
    if (currentPhaseId == id) {
      nextCurrent = nextPhases.isEmpty ? null : nextPhases.first.id;
      if (nextCurrent != null) notices.add(DraftNotice.currentPhaseReset);
    }
    return DraftEdit(
      _next(phases: nextPhases, items: kept, currentPhaseId: () => nextCurrent),
      notices,
    );
  }

  /// Setzt die aktuelle Phase (nur eine vorhandene).
  DraftEdit setCurrentPhase(String id) {
    if (phaseById(id) == null) return DraftEdit(this);
    return DraftEdit(_next(currentPhaseId: () => id));
  }

  // --- Positionen -----------------------------------------------------------

  /// Neue Position aus einer Übung mit deren Vorgaben, am Ende der Phase (oder
  /// an [index] innerhalb der Phase).
  DraftEdit addItem(
    String phaseId,
    ExerciseDefaults exercise, {
    String? id,
    int? index,
  }) {
    if (phaseById(phaseId) == null) return DraftEdit(this);
    final DraftItem item = DraftItem(
      id: id ?? newUuid(),
      phaseId: phaseId,
      exerciseId: exercise.exerciseId,
      sets: exercise.sets,
      reps: exercise.reps,
      durationSec: exercise.durationSec,
      weightKg: exercise.weightKg,
      pauseSec: exercise.pauseSec,
    );
    final List<DraftItem> inPhase = itemsOfPhase(phaseId);
    final int at = _clampIndex(index, inPhase.length);
    // Einfügeposition in der Gesamtliste: vor dem Element, das jetzt an Stelle
    // `at` der Phase steht, sonst hinter dem letzten Element der Phase.
    final List<DraftItem> next = List<DraftItem>.of(items);
    if (at < inPhase.length) {
      next.insert(next.indexOf(inPhase[at]), item);
    } else if (inPhase.isNotEmpty) {
      next.insert(next.indexOf(inPhase.last) + 1, item);
    } else {
      next.add(item);
    }
    return DraftEdit(_next(items: next));
  }

  /// Ändert die Felder einer Position über [change]. `id`, Phase und leichtere
  /// Variante bleiben unberührt (dafür [moveItemToPhase], [setEasierVariant],
  /// [clearEasierVariant]).
  DraftEdit updateItem(String id, DraftItem Function(DraftItem) change) {
    final DraftItem? old = itemById(id);
    if (old == null) return DraftEdit(this);
    final DraftItem changed = change(old);
    final DraftItem fixed = changed.copyWith(
      phaseId: old.phaseId,
      easierVariantOf: old.easierVariantOf,
    );
    return DraftEdit(
      _next(
        items: <DraftItem>[
          for (final DraftItem i in items)
            if (i.id == id) fixed else i,
        ],
      ),
    );
  }

  /// Verschiebt die Position an die Stelle [toIndex] innerhalb ihrer Phase.
  DraftEdit moveItem(String id, int toIndex) {
    final DraftItem? item = itemById(id);
    if (item == null) return DraftEdit(this);
    final List<DraftItem> inPhase = itemsOfPhase(item.phaseId)
      ..removeWhere((DraftItem i) => i.id == id);
    inPhase.insert(_clampIndex(toIndex, inPhase.length), item);
    return DraftEdit(_next(items: _replacePhaseItems(item.phaseId, inPhase)));
  }

  /// Verschiebt die Position ans Ende (oder an [index]) einer anderen Phase.
  /// Bezüge auf leichtere Varianten (als Variante und als Basis) werden gelöst,
  /// weil sie dieselbe Phase verlangen.
  DraftEdit moveItemToPhase(String id, String phaseId, {int? index}) {
    final DraftItem? item = itemById(id);
    if (item == null || phaseById(phaseId) == null) return DraftEdit(this);
    if (item.phaseId == phaseId) {
      return index == null ? DraftEdit(this) : moveItem(id, index);
    }
    final Set<DraftNotice> notices = <DraftNotice>{};
    final List<DraftItem> rest = <DraftItem>[];
    for (final DraftItem i in items) {
      if (i.id == id) continue;
      if (i.easierVariantOf == id) {
        notices.add(DraftNotice.variantsDetached);
        rest.add(i.copyWith(easierVariantOf: null));
      } else {
        rest.add(i);
      }
    }
    final DraftItem moved = item.copyWith(
      phaseId: phaseId,
      easierVariantOf: null,
    );
    final PlanDraft without = _next(items: rest);
    final List<DraftItem> target = without.itemsOfPhase(phaseId)
      ..insert(_clampIndex(index, without.itemsOfPhase(phaseId).length), moved);
    final List<DraftItem> result = without._replacePhaseItems(phaseId, target);
    return DraftEdit(_next(items: result), notices);
  }

  /// Entfernt die Position; Varianten, die auf sie zeigen, werden normale
  /// Positionen.
  DraftEdit removeItem(String id) {
    if (itemById(id) == null) return DraftEdit(this);
    final Set<DraftNotice> notices = <DraftNotice>{};
    final List<DraftItem> next = <DraftItem>[];
    for (final DraftItem i in items) {
      if (i.id == id) continue;
      if (i.easierVariantOf == id) {
        notices.add(DraftNotice.variantsDetached);
        next.add(i.copyWith(easierVariantOf: null));
      } else {
        next.add(i);
      }
    }
    return DraftEdit(_next(items: next), notices);
  }

  /// Macht [id] zur leichteren Variante von [baseId]. Gültig nur für eine
  /// andere Position derselben Phase, die selbst keine Variante ist, wenn
  /// [id] keine Position als Basis hat und selbst noch keine Variante ist
  /// (keine Ketten, keine Zyklen); sonst bleibt der Entwurf und der Hinweis
  /// [DraftNotice.variantRejected] erscheint.
  DraftEdit setEasierVariant(String id, String baseId) {
    final DraftItem? item = itemById(id);
    final DraftItem? base = itemById(baseId);
    if (item == null) return DraftEdit(this);
    final bool hasVariants = items.any(
      (DraftItem i) => i.easierVariantOf == id,
    );
    if (base == null ||
        base.id == id ||
        base.phaseId != item.phaseId ||
        base.easierVariantOf != null ||
        hasVariants) {
      return DraftEdit(this, const <DraftNotice>{DraftNotice.variantRejected});
    }
    return DraftEdit(
      _next(
        items: <DraftItem>[
          for (final DraftItem i in items)
            if (i.id == id) i.copyWith(easierVariantOf: baseId) else i,
        ],
      ),
    );
  }

  DraftEdit clearEasierVariant(String id) {
    final DraftItem? item = itemById(id);
    if (item == null || item.easierVariantOf == null) return DraftEdit(this);
    return DraftEdit(
      _next(
        items: <DraftItem>[
          for (final DraftItem i in items)
            if (i.id == id) i.copyWith(easierVariantOf: null) else i,
        ],
      ),
    );
  }

  // --- Senden ----------------------------------------------------------------

  /// Payload für `save_plan(p_patient_id, p_expected_version, p_plan)`. Phasen
  /// und Positionen werden lückenlos ab 0 nummeriert (Positionen je Phase);
  /// Titel und Notiz sind getrimmt, eine leere Notiz entfällt.
  Json toSavePayload() => <String, Object?>{
    'plan_id': planId,
    'current_phase_id': phases.isEmpty ? null : currentPhaseId,
    'phases': <Json>[
      for (int p = 0; p < phases.length; p++)
        <String, Object?>{
          'id': phases[p].id,
          'position': p,
          'title': trimUnicode(phases[p].title),
          'planned_weeks': phases[p].plannedWeeks,
        },
    ],
    'items': <Json>[
      for (final DraftPhase p in phases)
        for (int k = 0; k < itemsOfPhase(p.id).length; k++)
          _itemPayload(itemsOfPhase(p.id)[k], k),
    ],
  };

  static Json _itemPayload(DraftItem i, int position) => <String, Object?>{
    'id': i.id,
    'phase_id': i.phaseId,
    'exercise_id': i.exerciseId,
    'position': position,
    'sets': i.sets,
    'reps': i.reps,
    'duration_sec': i.durationSec,
    'weight_kg': i.weightKg,
    'pause_sec': i.pauseSec,
    'load_note': trimmedOrNull(i.loadNote),
    'release': i.release.name,
    'release_on': i.releaseOn?.toString(),
    'release_with_phase_id': i.releaseWithPhaseId,
    'easier_variant_of': i.easierVariantOf,
  };

  String _canonical() => jsonEncode(toSavePayload());

  // --- Hilfen ------------------------------------------------------------------

  /// Ersetzt die Positionen der Phase durch [ordered]; die übrigen behalten
  /// ihre Lage, die Phase erscheint an der Stelle ihres ersten bisherigen
  /// Elements (sonst am Ende).
  List<DraftItem> _replacePhaseItems(String phaseId, List<DraftItem> ordered) {
    final List<DraftItem> result = <DraftItem>[];
    bool inserted = false;
    for (final DraftItem i in items) {
      if (i.phaseId != phaseId) {
        result.add(i);
      } else if (!inserted) {
        result.addAll(ordered);
        inserted = true;
      }
    }
    if (!inserted) result.addAll(ordered);
    return result;
  }
}

int _clampIndex(int? index, int length) {
  if (index == null || index > length) return length;
  if (index < 0) return 0;
  return index;
}
