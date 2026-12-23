// Zuweisung einer Übung an Patienten beim Speichern (Plan F2-9, 1.3 und 2;
// Brief-Ergänzung 8, 4.7 und 5.1): Auswahl Patient und Phase, „Damit anfangen“,
// Prüfung, Payload für `assign_exercise` mit stabilen `item_id`s. Voreinstellung:
// „Damit anfangen“ = ja, Phase = aktuelle Phase des Patienten (ohne aktuelle die
// erste). Nach einem Sendeversuch bleiben die IDs, solange sich die Eingaben
// nicht ändern (Wiederholung nach unklarer Antwort = Erfolg ohne Wirkung am
// Server); bei geänderten Eingaben bekommen alle Einträge neue IDs. Der Server
// setzt die Zahlen aus den Vorgaben der Übung, deshalb enthält der Payload
// keine Wertschlüssel. Patientennamen stehen nie in `toString`. Reine
// Dart-Logik.
import 'clock.dart';
import 'framework.dart' show PatientStatus;
import 'ids.dart';
import 'json_support.dart';

/// Obergrenze der Einträge je Aufruf (Server: 1 bis 200).
const int kMaxAssignments = 200;

/// Eine Phase des aktuellen Plans eines Patienten.
class AssignPhase {
  const AssignPhase({
    required this.id,
    required this.title,
    required this.position,
  });

  final String id;
  final String title;

  /// 0-basierte Stelle im Plan.
  final int position;
}

/// Warum ein Patient nicht wählbar ist (Wort in Zeile 2 der Auswahl).
enum AssignBlock {
  /// Kein aktueller (offener) Plan.
  noActiveInjury,

  /// Der Plan hat keine Phase.
  planWithoutPhase,
  accessDeleted,
  deleting,
}

/// Ein Patient der Praxis mit dem, was die Zuweisung braucht
/// (`loadAssignTargets`).
class AssignTarget {
  AssignTarget({
    required this.patientId,
    required this.displayName,
    required this.status,
    required this.hasActivePlan,
    Iterable<AssignPhase> phases = const <AssignPhase>[],
    this.currentPhaseId,
    this.alreadyInPlan = false,
    this.injuryLabel,
  }) : phases = List<AssignPhase>.unmodifiable(
         <AssignPhase>[...phases]..sort(
           (AssignPhase a, AssignPhase b) => a.position.compareTo(b.position),
         ),
       );

  final String patientId;
  final String displayName;
  final PatientStatus status;

  /// Es gibt einen aktuellen, nicht abgeschlossenen Plan.
  final bool hasActivePlan;

  /// Phasen des aktuellen Plans in Planreihenfolge.
  final List<AssignPhase> phases;
  final String? currentPhaseId;

  /// Die Übung steht schon im aktuellen Plan („Schon im Plan“, wählbar).
  final bool alreadyInPlan;
  final String? injuryLabel;

  /// Grund, warum der Patient nicht wählbar ist; `null` = wählbar („Eingeladen“
  /// und „Verbunden“ sind wählbar).
  AssignBlock? get block {
    if (status == PatientStatus.accessDeleted) return AssignBlock.accessDeleted;
    if (status == PatientStatus.deleting) return AssignBlock.deleting;
    if (!hasActivePlan) return AssignBlock.noActiveInjury;
    if (phases.isEmpty) return AssignBlock.planWithoutPhase;
    return null;
  }

  bool get isSelectable => block == null;

  AssignPhase? phaseById(String? id) {
    if (id == null) return null;
    for (final AssignPhase p in phases) {
      if (p.id == id) return p;
    }
    return null;
  }

  AssignPhase? get currentPhase => phaseById(currentPhaseId);

  /// Voreinstellung: die aktuelle Phase, sonst die erste; `null` ohne Phasen.
  AssignPhase? get defaultPhase =>
      currentPhase ?? (phases.isEmpty ? null : phases.first);

  @override
  String toString() => 'AssignTarget($patientId)';
}

/// Was der Patient von der Zuweisung hat (für Zeile 2 und den Hinweis zur
/// Folge von „Damit anfangen“).
enum AssignEffect {
  /// Aktiv in der aktuellen Phase: erscheint heute.
  visibleNow,

  /// Aktiv, aber in einer späteren Phase: erscheint erst, wenn sie aktuell ist
  /// (Regel `isReleased`, Plan 6.7).
  visibleWhenPhaseReached,

  /// Aktiv in einer früheren Phase: erscheint nicht in „Heute“.
  inEarlierPhase,

  /// Vorbereitet, ab Datum.
  preparedOnDate,

  /// Vorbereitet, mit der gewählten Phase.
  preparedWithPhase,
}

enum AssignReleaseKind { onDate, withPhase }

/// Eine Zeile der Zuweisung.
class AssignEntry {
  const AssignEntry({required this.patientId, required this.phaseId});

  final String patientId;
  final String phaseId;

  @override
  bool operator ==(Object other) =>
      other is AssignEntry &&
      other.patientId == patientId &&
      other.phaseId == phaseId;

  @override
  int get hashCode => Object.hash(patientId, phaseId);

  @override
  String toString() => 'AssignEntry($patientId, $phaseId)';
}

enum AssignIssueCode {
  /// Mehr als [kMaxAssignments] Einträge.
  tooMany('invalid_payload'),

  /// Patient ist nicht (mehr) in der Liste.
  patientUnknown('not_allowed'),

  /// Patient nicht wählbar ([AssignTarget.block]).
  patientBlocked('invalid_payload'),

  /// Phase gehört nicht (mehr) zum Plan des Patienten.
  phaseUnknown('foreign_id'),

  /// „Damit anfangen“ aus, aber weder „Ab Datum“ noch „Mit Phase“ gewählt.
  releaseKindMissing('invalid_release'),

  /// „Ab Datum“ ohne Datum.
  dateMissing('invalid_release'),

  /// „Ab Datum“ liegt vor heute.
  datePast('invalid_release');

  const AssignIssueCode(this.serverCode);

  /// Fehlertext des Servers, der diese Verletzung träfe.
  final String serverCode;
}

/// Verletzung; [patientId] bei Zeilen eines Patienten, Feld `phaseId`,
/// `patient`, `release`, `releaseOn` oder `entries`.
class AssignIssue {
  const AssignIssue(this.code, this.field, {this.patientId});

  final AssignIssueCode code;
  final String field;
  final String? patientId;

  @override
  bool operator ==(Object other) =>
      other is AssignIssue &&
      other.code == code &&
      other.field == field &&
      other.patientId == patientId;

  @override
  int get hashCode => Object.hash(code, field, patientId);

  @override
  String toString() => 'AssignIssue($code, $field, $patientId)';
}

/// Sendefertige Zuweisung.
class AssignRequest {
  const AssignRequest({required this.exerciseId, required this.assignments});

  final String exerciseId;

  /// Elemente für `p_assignments`.
  final List<Json> assignments;

  @override
  String toString() => 'AssignRequest($exerciseId, ${assignments.length})';
}

class AssignPreparation {
  const AssignPreparation({
    required this.assignment,
    this.request,
    this.issues = const <AssignIssue>[],
  });

  /// Zuweisung nach dem Versuch (bei Erfolg an die IDs gebunden).
  final ExerciseAssignment assignment;

  /// `null`, wenn [issues] nicht leer ist.
  final AssignRequest? request;
  final List<AssignIssue> issues;

  bool get isValid => request != null;
}

/// Auswahl und Einstellungen der Zuweisung (Entwurf, nie im Speicher des
/// Geräts). Unveränderlich.
class ExerciseAssignment {
  const ExerciseAssignment._({
    this.entries = const <AssignEntry>[],
    this.startNow = true,
    this.releaseKind,
    this.releaseOn,
    this.itemIds = const <String, String>{},
    this.boundSignature,
  });

  /// Leere Zuweisung: „Damit anfangen“ an.
  const ExerciseAssignment.empty() : this._();

  /// Gewählte Patienten mit Phase, in Auswahlreihenfolge.
  final List<AssignEntry> entries;

  /// „Damit anfangen“: `true` = `active`, `false` = `prepared`.
  final bool startNow;

  /// Nur bei `startNow == false`.
  final AssignReleaseKind? releaseKind;
  final LocalDay? releaseOn;

  /// Positions-IDs je Patient (leer bis zum ersten Sendeversuch).
  final Map<String, String> itemIds;

  /// Signatur der Eingaben, an die [itemIds] gebunden sind.
  final String? boundSignature;

  bool get isEmpty => entries.isEmpty;
  int get count => entries.length;

  bool isSelected(String patientId) =>
      entries.any((AssignEntry e) => e.patientId == patientId);

  AssignEntry? entryOf(String patientId) {
    for (final AssignEntry e in entries) {
      if (e.patientId == patientId) return e;
    }
    return null;
  }

  /// Es gibt etwas, das beim Schließen verworfen würde.
  bool get isDirty => entries.isNotEmpty;

  String get _signature => <Object?>[
    startNow,
    startNow ? null : releaseKind?.name,
    startNow || releaseKind != AssignReleaseKind.onDate ? null : releaseOn,
    for (final AssignEntry e in entries) '${e.patientId}@${e.phaseId}',
  ].join('|');

  ExerciseAssignment _next({
    List<AssignEntry>? entries,
    bool? startNow,
    Object? releaseKind = _keep,
    Object? releaseOn = _keep,
  }) {
    final ExerciseAssignment n = ExerciseAssignment._(
      entries: List<AssignEntry>.unmodifiable(entries ?? this.entries),
      startNow: startNow ?? this.startNow,
      releaseKind: identical(releaseKind, _keep)
          ? this.releaseKind
          : releaseKind as AssignReleaseKind?,
      releaseOn: identical(releaseOn, _keep)
          ? this.releaseOn
          : releaseOn as LocalDay?,
      itemIds: itemIds,
      boundSignature: boundSignature,
    );
    final String? bound = boundSignature;
    if (bound != null && n._signature != bound) {
      // Eingaben geändert: neue IDs beim nächsten Versuch.
      return ExerciseAssignment._(
        entries: n.entries,
        startNow: n.startNow,
        releaseKind: n.releaseKind,
        releaseOn: n.releaseOn,
      );
    }
    return n;
  }

  /// Wählt einen Patienten (Voreinstellung: aktuelle Phase). Nicht wählbar,
  /// schon gewählt oder über [kMaxAssignments]: unverändert.
  ExerciseAssignment select(AssignTarget target) {
    final AssignPhase? phase = target.defaultPhase;
    if (!target.isSelectable ||
        phase == null ||
        isSelected(target.patientId) ||
        entries.length >= kMaxAssignments) {
      return this;
    }
    return _next(
      entries: <AssignEntry>[
        ...entries,
        AssignEntry(patientId: target.patientId, phaseId: phase.id),
      ],
    );
  }

  /// „Nicht zuweisen“ bzw. Haken weg.
  ExerciseAssignment deselect(String patientId) => _next(
    entries: <AssignEntry>[
      for (final AssignEntry e in entries)
        if (e.patientId != patientId) e,
    ],
  );

  /// „Übernehmen“ im Patienten-Panel: genau [chosen] sind danach gewählt;
  /// bereits Gewählte behalten ihre Phase und Stelle, neue kommen in der
  /// Reihenfolge von [chosen] ans Ende. Nicht wählbare werden übersprungen.
  ExerciseAssignment applySelection(Iterable<AssignTarget> chosen) {
    final List<AssignTarget> list = chosen.toList();
    final Set<String> keep = <String>{
      for (final AssignTarget t in list)
        if (t.isSelectable) t.patientId,
    };
    ExerciseAssignment out = _next(
      entries: <AssignEntry>[
        for (final AssignEntry e in entries)
          if (keep.contains(e.patientId)) e,
      ],
    );
    for (final AssignTarget t in list) {
      out = out.select(t);
    }
    return out;
  }

  /// Phase für einen gewählten Patienten setzen; unbekannter Patient oder
  /// Phase außerhalb von [target]: unverändert.
  ExerciseAssignment setPhase(AssignTarget target, String phaseId) {
    if (!isSelected(target.patientId) || target.phaseById(phaseId) == null) {
      return this;
    }
    return _next(
      entries: <AssignEntry>[
        for (final AssignEntry e in entries)
          e.patientId == target.patientId
              ? AssignEntry(patientId: e.patientId, phaseId: phaseId)
              : e,
      ],
    );
  }

  /// Schalter „Damit anfangen“ (ein Schalter für alle).
  ExerciseAssignment withStartNow(bool value) => _next(startNow: value);

  /// „Ab Datum“ oder „Mit Phase“ (nur bei „Damit anfangen“ aus).
  ExerciseAssignment withReleaseKind(AssignReleaseKind? kind) =>
      _next(releaseKind: kind);

  ExerciseAssignment withReleaseOn(LocalDay? day) => _next(releaseOn: day);

  /// Wirkung für einen gewählten Patienten; `null`, wenn er nicht gewählt ist
  /// oder seine Phase nicht (mehr) bekannt ist.
  AssignEffect? effectFor(AssignTarget target) {
    final AssignEntry? e = entryOf(target.patientId);
    final AssignPhase? phase = target.phaseById(e?.phaseId);
    if (e == null || phase == null) return null;
    if (!startNow) {
      return releaseKind == AssignReleaseKind.onDate
          ? AssignEffect.preparedOnDate
          : AssignEffect.preparedWithPhase;
    }
    final AssignPhase? current = target.currentPhase;
    if (current == null || phase.position == current.position) {
      return AssignEffect.visibleNow;
    }
    return phase.position > current.position
        ? AssignEffect.visibleWhenPhaseReached
        : AssignEffect.inEarlierPhase;
  }

  /// Prüft gegen die geladenen Patienten. [today] ist der lokale Tag
  /// (Uhr als Parameter).
  List<AssignIssue> validate(Iterable<AssignTarget> targets, LocalDay today) {
    final Map<String, AssignTarget> byId = <String, AssignTarget>{
      for (final AssignTarget t in targets) t.patientId: t,
    };
    final List<AssignIssue> out = <AssignIssue>[];
    if (entries.length > kMaxAssignments) {
      out.add(const AssignIssue(AssignIssueCode.tooMany, 'entries'));
    }
    for (final AssignEntry e in entries) {
      final AssignTarget? t = byId[e.patientId];
      if (t == null) {
        out.add(
          AssignIssue(
            AssignIssueCode.patientUnknown,
            'patient',
            patientId: e.patientId,
          ),
        );
        continue;
      }
      if (!t.isSelectable) {
        out.add(
          AssignIssue(
            AssignIssueCode.patientBlocked,
            'patient',
            patientId: e.patientId,
          ),
        );
        continue;
      }
      if (t.phaseById(e.phaseId) == null) {
        out.add(
          AssignIssue(
            AssignIssueCode.phaseUnknown,
            'phaseId',
            patientId: e.patientId,
          ),
        );
      }
    }
    if (entries.isNotEmpty && !startNow) {
      final AssignReleaseKind? kind = releaseKind;
      if (kind == null) {
        out.add(
          const AssignIssue(AssignIssueCode.releaseKindMissing, 'release'),
        );
      } else if (kind == AssignReleaseKind.onDate) {
        final LocalDay? on = releaseOn;
        if (on == null) {
          out.add(const AssignIssue(AssignIssueCode.dateMissing, 'releaseOn'));
        } else if (on.isBefore(today)) {
          out.add(const AssignIssue(AssignIssueCode.datePast, 'releaseOn'));
        }
      }
    }
    return List<AssignIssue>.unmodifiable(out);
  }

  /// Prüft und baut den Payload. Ohne Einträge ist nichts zu tun: gültig,
  /// aber ohne Anfrage (`request == null`, `issues` leer); [isEmpty] vorher
  /// abfragen. Bei Erfolg sind die IDs an die Eingaben gebunden.
  AssignPreparation prepare({
    required String exerciseId,
    required Iterable<AssignTarget> targets,
    required LocalDay today,
    String Function()? newId,
  }) {
    final List<AssignIssue> found = validate(targets, today);
    if (found.isNotEmpty || entries.isEmpty) {
      return AssignPreparation(assignment: this, issues: found);
    }
    final Map<String, String> ids = <String, String>{...itemIds};
    for (final AssignEntry e in entries) {
      ids.putIfAbsent(e.patientId, () => (newId ?? newUuid)());
    }
    final ExerciseAssignment bound = ExerciseAssignment._(
      entries: entries,
      startNow: startNow,
      releaseKind: releaseKind,
      releaseOn: releaseOn,
      itemIds: Map<String, String>.unmodifiable(ids),
      boundSignature: _signature,
    );
    return AssignPreparation(
      assignment: bound,
      request: AssignRequest(
        exerciseId: exerciseId,
        assignments: List<Json>.unmodifiable(<Json>[
          for (final AssignEntry e in entries) _payload(e, ids[e.patientId]!),
        ]),
      ),
    );
  }

  Json _payload(AssignEntry e, String itemId) {
    final bool onDate = !startNow && releaseKind == AssignReleaseKind.onDate;
    final bool withPhase =
        !startNow && releaseKind == AssignReleaseKind.withPhase;
    return <String, Object?>{
      'item_id': itemId,
      'patient_id': e.patientId,
      'phase_id': e.phaseId,
      'release': startNow ? 'active' : 'prepared',
      'release_on': onDate ? releaseOn?.toString() : null,
      // „Mit Phase“: die für diesen Patienten gewählte Phase.
      'release_with_phase_id': withPhase ? e.phaseId : null,
    };
  }

  @override
  String toString() => 'ExerciseAssignment(${entries.length})';
}

const Object _keep = Object();
