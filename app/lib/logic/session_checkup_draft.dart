// Check-up nach der Einheit (Plan F2-5, 8.6, A8, A11, A12, A15; Brief-
// Ergänzung 4, Abschnitt 6 und 7): Entwurf, Pflichtfrage, Positionen,
// Vorbelegung aus dem Schmerz-Merker, stabile Check-up-ID und der Zustand des
// Eintrags auf Heute. Reine Dart-Logik ohne Flutter (KONVENTIONEN 3); keine
// Texte (die Oberfläche beschriftet).
//
// Vertrag mit `submit_session_checkup` (Migration 08): eine Position trägt
// **nur** die Schlüssel [kCheckupItemKeys]; `plan_item_id` höchstens einmal;
// `skip_reason` nur bei einer in dieser Session übersprungenen Übung. Ein
// neues Feld braucht zuerst eine Migration.
//
// „Keine Wahl“ heißt „keine Angabe“ (der Schlüssel fehlt). Der Schalter
// „Gewicht erhöht“ kennt nur „an“ (`true`) und „aus“ (keine Angabe): `false`
// wird nie gesendet, weil „aus“ nicht von „nicht gefragt“ zu unterscheiden
// ist (Entscheidung F2-5c1 zu Brief 6.1).
import 'ids.dart';
import 'json_support.dart';
import 'session_machine.dart';

/// Schlüssel einer Position, die der Server annimmt (Migration 08).
const Set<String> kCheckupItemKeys = <String>{
  'plan_item_id',
  'exercise_id',
  'difficulty',
  'weight_increased',
  'skip_reason',
};

/// Gleichbleibende ID des Check-ups einer Session (Plan A8): aus der
/// Session-ID abgeleitet, nicht aus erratbaren Werten wie Tag, Patient oder
/// Zähler. So ist „Check-up nach Wiederöffnen“ idempotent und es gibt höchstens
/// einen je Session (der Server hält zusätzlich `UNIQUE (training_session_id)`).
String checkupIdFor(String sessionId) => uuidFromSeed('checkup|$sessionId');

/// Schwierigkeit einer erledigten Übung (Vierfachwahl); [wire] ist der Wert
/// der Datenbank.
enum CheckupDifficulty {
  easy('easy'),
  right('right'),
  hard('hard'),
  pain('pain');

  const CheckupDifficulty(this.wire);
  final String wire;
}

/// Grund einer übersprungenen Übung (nur für `skipped`-Ergebnisse).
enum SkipReason {
  time('time'),
  pain('pain'),
  material('material'),
  other('other');

  const SkipReason(this.wire);
  final String wire;
}

/// Eine Übung der Details (erledigt oder übersprungen) mit den Antworten.
class CheckupBlock {
  const CheckupBlock({
    required this.itemId,
    required this.exerciseId,
    this.exerciseName,
    required this.skipped,
    required this.item,
    this.difficulty,
    this.weightIncreased = false,
    this.skipReason,
  });

  /// Gelistete Plan-Position (`plan_item_id`).
  final String itemId;

  /// Ausgeführte Übung (bei „Leichtere Variante“ deren Übung, E6).
  final String exerciseId;
  final String? exerciseName;

  /// Übersprungen (sonst erledigt).
  final bool skipped;

  /// Vorgaben, nach denen die Übung lief (für die Umfangszeile).
  final SessionItem item;

  final CheckupDifficulty? difficulty;
  final bool weightIncreased;
  final SkipReason? skipReason;

  /// „Gewicht erhöht“ gibt es nur bei einer erledigten Übung mit Gewicht im
  /// Plan (A11).
  bool get hasWeight => !skipped && item.weightKg != null;

  CheckupBlock _with({
    CheckupDifficulty? difficulty,
    bool clearDifficulty = false,
    bool? weightIncreased,
    SkipReason? skipReason,
    bool clearSkipReason = false,
  }) => CheckupBlock(
    itemId: itemId,
    exerciseId: exerciseId,
    exerciseName: exerciseName,
    skipped: skipped,
    item: item,
    difficulty: clearDifficulty ? null : (difficulty ?? this.difficulty),
    weightIncreased: weightIncreased ?? this.weightIncreased,
    skipReason: clearSkipReason ? null : (skipReason ?? this.skipReason),
  );

  /// Die Position für `p_items`; `null`, wenn nichts angegeben ist (dann wird
  /// nichts gesendet). Genau die Schlüssel [kCheckupItemKeys], null-Werte
  /// fehlen.
  Json? toItem() {
    if (skipped) {
      final SkipReason? r = skipReason;
      if (r == null) return null;
      return <String, Object?>{
        'plan_item_id': itemId,
        'exercise_id': exerciseId,
        'skip_reason': r.wire,
      };
    }
    final CheckupDifficulty? d = difficulty;
    final bool w = hasWeight && weightIncreased;
    if (d == null && !w) return null;
    return <String, Object?>{
      'plan_item_id': itemId,
      'exercise_id': exerciseId,
      if (d != null) 'difficulty': d.wire,
      if (w) 'weight_increased': true,
    };
  }
}

/// Entwurf des Check-ups nach der Einheit. Unveränderlich; jede Änderung
/// liefert einen neuen Entwurf (das Sheet hält ihn im Speicher, bis der
/// Abschluss schließt, Brief 6.1).
class CheckupDraft {
  const CheckupDraft._({
    required this.sessionId,
    required this.blocks,
    this.rating,
    required this.prefilled,
  });

  /// Entwurf für die abgeschlossene Session [s]: je erledigter und je
  /// übersprungener Übung ein Block (Reihenfolge der Session), vorbelegt aus
  /// dem Schmerz-Merker (Variante gewählt → „Schmerz“ in der Vierfachwahl,
  /// Übung abgebrochen → Grund „Schmerz“; A15). Es gibt keine Vorbelegung der
  /// Bewertung.
  factory CheckupDraft.forSession(SessionState s) {
    final List<CheckupBlock> blocks = <CheckupBlock>[];
    bool prefilled = false;
    for (int i = 0; i < s.items.length; i++) {
      final ItemProgress p = s.progress[i];
      if (p.outcome == ItemOutcome.open) continue;
      final SessionItem target = s.targetOf(i);
      final bool skipped = p.outcome == ItemOutcome.skipped;
      final CheckupDifficulty? difficulty = !skipped && p.painDifficulty
          ? CheckupDifficulty.pain
          : null;
      final SkipReason? reason = p.painSkipReason ? SkipReason.pain : null;
      if (difficulty != null || reason != null) prefilled = true;
      blocks.add(
        CheckupBlock(
          itemId: s.items[i].itemId,
          exerciseId: target.exerciseId,
          exerciseName: target.exerciseName,
          skipped: skipped,
          item: target,
          difficulty: difficulty,
          skipReason: reason,
        ),
      );
    }
    return CheckupDraft._(
      sessionId: s.sessionId,
      blocks: List<CheckupBlock>.unmodifiable(blocks),
      prefilled: prefilled,
    );
  }

  /// Session, zu der dieser Entwurf gehört (Check-up nur für sie).
  final String sessionId;
  final List<CheckupBlock> blocks;

  /// Pflichtfrage „Wie lief’s?“: 1 (sehr schlecht) bis 5 (sehr gut); `null`
  /// bis zur Wahl.
  final int? rating;

  /// Die Details tragen eine Vorbelegung aus „Schmerz melden“.
  final bool prefilled;

  /// „Speichern“ erst nach der Pflichtantwort.
  bool get canSave => rating != null;

  /// Die Zeile „Details je Übung?“ gibt es nur mit einer erledigten oder
  /// übersprungenen Übung.
  bool get hasDetails => blocks.isNotEmpty;

  /// Die Details klappen von selbst auf, wenn etwas vorbelegt ist (Brief 6.1:
  /// nichts wird unsichtbar mitgeschickt).
  bool get opensDetails => prefilled;

  /// Check-up-ID dieser Session ([checkupIdFor]).
  String get checkupId => checkupIdFor(sessionId);

  CheckupDraft _copy({int? rating, List<CheckupBlock>? blocks}) =>
      CheckupDraft._(
        sessionId: sessionId,
        blocks: blocks ?? this.blocks,
        rating: rating ?? this.rating,
        prefilled: prefilled,
      );

  /// Bewertung wählen; Werte außerhalb 1 bis 5 bleiben ohne Wirkung. Erneutes
  /// Tippen auf die gewählte Stufe ändert nichts (die Pflichtfrage bleibt
  /// beantwortet).
  CheckupDraft withRating(int value) =>
      value < 1 || value > 5 || value == rating ? this : _copy(rating: value);

  CheckupDraft _withBlock(
    String itemId,
    CheckupBlock Function(CheckupBlock) f,
  ) {
    bool changed = false;
    final List<CheckupBlock> next = <CheckupBlock>[
      for (final CheckupBlock b in blocks)
        if (b.itemId == itemId)
          () {
            final CheckupBlock n = f(b);
            if (!identical(n, b)) changed = true;
            return n;
          }()
        else
          b,
    ];
    return changed
        ? _copy(blocks: List<CheckupBlock>.unmodifiable(next))
        : this;
  }

  /// Schwierigkeit einer **erledigten** Übung; erneutes Tippen auf die
  /// gewählte Kachel hebt die Wahl auf (Brief 6.1). Bei einer übersprungenen
  /// Übung wirkungslos.
  CheckupDraft toggleDifficulty(String itemId, CheckupDifficulty d) =>
      _withBlock(itemId, (CheckupBlock b) {
        if (b.skipped) return b;
        return b.difficulty == d
            ? b._with(clearDifficulty: true)
            : b._with(difficulty: d);
      });

  /// „Gewicht erhöht“ an oder aus; nur bei erledigten Übungen mit Gewicht im
  /// Plan (A11), sonst wirkungslos.
  CheckupDraft setWeightIncreased(String itemId, bool value) =>
      _withBlock(itemId, (CheckupBlock b) {
        if (!b.hasWeight || b.weightIncreased == value) return b;
        return b._with(weightIncreased: value);
      });

  /// Grund einer **übersprungenen** Übung; erneutes Tippen hebt die Wahl auf.
  /// Bei einer erledigten Übung wirkungslos (der Server nimmt `skip_reason`
  /// nur bei `skipped` an).
  CheckupDraft toggleSkipReason(String itemId, SkipReason r) =>
      _withBlock(itemId, (CheckupBlock b) {
        if (!b.skipped) return b;
        return b.skipReason == r
            ? b._with(clearSkipReason: true)
            : b._with(skipReason: r);
      });

  /// `p_items`: nur Positionen mit einer Angabe, in Reihenfolge der Session.
  List<Json> toItems() => <Json>[
    for (final CheckupBlock b in blocks)
      if (b.toItem() case final Json item) item,
  ];
}

/// Stand des Eintrags zur Einheit auf Heute (Brief 7): angeboten
/// („Später“), gespeichert und noch in der Warteschlange (`sending`, nach
/// einem Fehlversuch `waiting`) oder gesendet.
enum CheckupEntryStatus { offered, sending, waiting, sent }

/// Eintrag zur Einheit auf Heute (nur Zustand, keine Oberfläche).
class CheckupEntry {
  const CheckupEntry({required this.status, required this.sessionId});

  final CheckupEntryStatus status;
  final String sessionId;

  /// „Los“ ist nur beim angebotenen Eintrag möglich.
  bool get canOpen => status == CheckupEntryStatus.offered;
}
