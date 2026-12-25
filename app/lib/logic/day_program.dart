// Tagesprogramm (Plan 7.5): Zustand, Ableitung der Übungsliste, Tauschen,
// Entfernen, Eigene Übung, Überschrift.
import '../l10n/strings_de.dart';
import 'clock.dart';
import 'equality.dart';
import 'json_support.dart';
import 'placeholder_pools.dart';
import 'streak.dart';

/// Eigene Übung (persistiert in `day.custom`).
class CustomExercise {
  const CustomExercise({
    required this.id,
    required this.name,
    required this.reps,
    required this.minutes,
  });

  /// Baut aus Eingaben des Dialogs (N-16): Name ist Pflicht (getrimmt, sonst
  /// `null`); leere Wiederholungen → Vorgabe „3 × 10“; Dauer keine positive
  /// ganze Zahl → Vorgabe 5.
  static CustomExercise? fromInput({
    required String id,
    required String name,
    String reps = '',
    String minutes = '',
  }) {
    final String n = name.trim();
    if (n.isEmpty) return null;
    final String r = reps.trim();
    final int? m = int.tryParse(minutes.trim());
    return CustomExercise(
      id: id,
      name: n,
      reps: r.isEmpty ? S.customDefaultReps : r,
      minutes: (m == null || m <= 0) ? S.customDefaultMinutes : m,
    );
  }

  factory CustomExercise.fromJson(Json j) {
    final int minutes = reqInt(j, 'minutes');
    if (minutes < 0) unreadable('custom.minutes: negativ');
    return CustomExercise(
      id: reqString(j, 'id'),
      name: reqString(j, 'name'),
      reps: reqString(j, 'reps'),
      minutes: minutes,
    );
  }

  final String id;
  final String name;
  final String reps;
  final int minutes;

  Json toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'reps': reps,
    'minutes': minutes,
  };

  @override
  bool operator ==(Object other) =>
      other is CustomExercise &&
      other.id == id &&
      other.name == name &&
      other.reps == reps &&
      other.minutes == minutes;

  @override
  int get hashCode => Object.hash(id, name, reps, minutes);
}

/// Wie eine Übung heute gegenüber dem Plan des Physios geändert ist (Kürzung
/// bei Schmerz, Ergänzung 5, 6.2). Nur Texte; die Zahlen kommen aus der
/// Berechnung (`shortenedInfoOf`).
class ShortenedInfo {
  const ShortenedInfo.shortened({
    required String this.amountText,
    required String this.detailText,
  }) : lighterOf = null;

  const ShortenedInfo.lighter(String this.lighterOf)
    : amountText = null,
      detailText = null;

  /// „2 × 12 statt 3 × 12“; `null` bei einer leichteren Variante.
  final String? amountText;

  /// Zeile im Übungsdetail („Heute gekürzt: … Dein Physio hat … geplant.“);
  /// `null` bei einer leichteren Variante.
  final String? detailText;

  /// Name der Übung, die die leichtere Variante ersetzt; sonst `null`.
  final String? lighterOf;

  bool get isLighter => lighterOf != null;

  @override
  bool operator ==(Object other) =>
      other is ShortenedInfo &&
      other.amountText == amountText &&
      other.detailText == detailText &&
      other.lighterOf == lighterOf;

  @override
  int get hashCode => Object.hash(amountText, detailText, lighterOf);
}

/// Eine angezeigte Übung (abgeleitet, nicht gespeichert).
class DisplayedExercise {
  const DisplayedExercise({
    required this.id,
    required this.name,
    required this.reps,
    required this.minutes,
    required this.isCustom,
    this.shortened,
    this.exerciseId,
  });

  /// Basis-ID (auch nach „Tauschen“) bzw. ID der eigenen Übung.
  final String id;
  final String name;
  final String reps;
  final int minutes;
  final bool isCustom;

  /// Heute gekürzt bzw. durch eine leichtere Variante ersetzt (Backend-Modus,
  /// Schmerz ab der Schwelle); `null` sonst. [reps] bleibt die gezeigte Menge
  /// (Timer und Zähler arbeiten mit ihr).
  final ShortenedInfo? shortened;

  /// Übung (`exercises.id`) hinter der Plan-Position, nur im Backend-Modus
  /// (Bilder, Beschreibung); `null` im Demo-Modus.
  final String? exerciseId;

  /// Eigene Übungen haben keine Alternativen (kein „Tauschen“).
  bool get canSwap => !isCustom;

  @override
  bool operator ==(Object other) =>
      other is DisplayedExercise &&
      other.id == id &&
      other.name == name &&
      other.reps == reps &&
      other.minutes == minutes &&
      other.isCustom == isCustom &&
      other.shortened == shortened &&
      other.exerciseId == exerciseId;

  @override
  int get hashCode =>
      Object.hash(id, name, reps, minutes, isCustom, shortened, exerciseId);
}

/// Rücknahmebasis (F2-4b2): Zustand **vor dem ersten Haken** des Tages im
/// Backend-Modus. Der letzte Haken zurück spielt ihn wieder ein (Streak,
/// erledigte Einheiten, Puls, Feier). Bewusst ohne Typen aus `app_state.dart`
/// (kein Importkreis); Feier als Tag und Einheit.
class DayUndoBase {
  const DayUndoBase({
    required this.streak,
    this.completedUnitIds = const <String>[],
    this.pulsePending,
    this.celebrationDay,
    this.celebrationUnitId,
  });

  factory DayUndoBase.fromJson(Json j) {
    final Json? celebration = optJson(j, 'celebration');
    return DayUndoBase(
      streak: StreakState.fromJson(optJson(j, 'streak') ?? <String, Object?>{}),
      completedUnitIds: optStringList(j, 'completedUnitIds'),
      pulsePending: optStringOrNull(j, 'pulsePending'),
      celebrationDay: celebration == null ? null : reqDay(celebration, 'day'),
      celebrationUnitId: celebration == null
          ? null
          : optStringOrNull(celebration, 'unitId'),
    );
  }

  final StreakState streak;
  final List<String> completedUnitIds;
  final String? pulsePending;

  /// Tag der ausstehenden Feier; `null` = keine Feier vor dem ersten Haken.
  final LocalDay? celebrationDay;
  final String? celebrationUnitId;

  Json toJson() => <String, Object?>{
    'streak': streak.toJson(),
    'completedUnitIds': completedUnitIds,
    'pulsePending': pulsePending,
    'celebration': celebrationDay == null
        ? null
        : <String, Object?>{
            'day': celebrationDay.toString(),
            'unitId': celebrationUnitId,
          },
  };

  @override
  bool operator ==(Object other) =>
      other is DayUndoBase &&
      other.streak == streak &&
      listEquals(other.completedUnitIds, completedUnitIds) &&
      other.pulsePending == pulsePending &&
      other.celebrationDay == celebrationDay &&
      other.celebrationUnitId == celebrationUnitId;

  @override
  int get hashCode => Object.hash(
    streak,
    Object.hashAll(completedUnitIds),
    pulsePending,
    celebrationDay,
    celebrationUnitId,
  );
}

/// Programm eines Kalendertags. `dayKey` ist die **einzige** Quelle für den
/// zuletzt gesehenen Tag (Plan 6.1).
class DayProgramState {
  const DayProgramState({
    required this.dayKey,
    this.removed = const <String>[],
    this.swaps = const <String, int>{},
    this.custom = const <CustomExercise>[],
    this.done = false,
    this.checked = const <String>[],
    this.swapped = const <String, String>{},
    this.undoBase,
  });

  /// Frisches Programm ohne Tagesänderungen.
  factory DayProgramState.fresh(LocalDay day) => DayProgramState(dayKey: day);

  /// [fallbackDay] wird nur benutzt, wenn `dayKey` im Dokument fehlt.
  factory DayProgramState.fromJson(Json j, LocalDay fallbackDay) {
    final Json swapsJson = optJson(j, 'swaps') ?? <String, Object?>{};
    final Map<String, int> swaps = <String, int>{};
    for (final MapEntry<String, Object?> e in swapsJson.entries) {
      final Object? v = e.value;
      if (v is! int || v < 0) unreadable('day.swaps: Zahl ≥ 0 erwartet');
      swaps[e.key] = v;
    }
    final Json swappedJson = optJson(j, 'swapped') ?? <String, Object?>{};
    final Map<String, String> swapped = <String, String>{};
    for (final MapEntry<String, Object?> e in swappedJson.entries) {
      final Object? v = e.value;
      if (v is! String) unreadable('day.swapped: Text erwartet');
      swapped[e.key] = v;
    }
    final Json? undo = optJson(j, 'undoBase');
    return DayProgramState(
      dayKey: optDay(j, 'dayKey') ?? fallbackDay,
      removed: optStringList(j, 'removed'),
      swaps: swaps,
      custom: <CustomExercise>[
        for (final Json c in optJsonList(j, 'custom'))
          CustomExercise.fromJson(c),
      ],
      done: optBool(j, 'done', false),
      checked: optStringList(j, 'checked'),
      swapped: swapped,
      undoBase: undo == null ? null : DayUndoBase.fromJson(undo),
    );
  }

  final LocalDay dayKey;

  /// Entfernte Basis-IDs (bleiben beim Zeitwechsel erhalten).
  final List<String> removed;

  /// Basis-ID → Anzahl Tausch-Schritte.
  final Map<String, int> swaps;
  final List<CustomExercise> custom;
  final bool done;

  /// Backend-Modus (F2-4b2): abgehakte Plan-Positionen (IDs) des Tages. Im
  /// Demo-Modus leer. `done` ist dort der Abschluss („Fertig für heute“).
  final List<String> checked;

  /// Backend-Modus: getauschte Positionen, aus-ID → ein-ID.
  final Map<String, String> swapped;

  /// Backend-Modus: Zustand vor dem ersten Haken (für die Rücknahme).
  final DayUndoBase? undoBase;

  DayProgramState copyWith({
    List<String>? removed,
    Map<String, int>? swaps,
    List<CustomExercise>? custom,
    bool? done,
    List<String>? checked,
    Map<String, String>? swapped,
    DayUndoBase? undoBase,
    bool clearUndoBase = false,
  }) {
    return DayProgramState(
      dayKey: dayKey,
      removed: removed ?? this.removed,
      swaps: swaps ?? this.swaps,
      custom: custom ?? this.custom,
      done: done ?? this.done,
      checked: checked ?? this.checked,
      swapped: swapped ?? this.swapped,
      undoBase: clearUndoBase ? null : (undoBase ?? this.undoBase),
    );
  }

  /// Die Schlüssel `checked`, `swapped` und `undoBase` stehen nur bei Inhalt
  /// im Dokument (Demo-JSON und Fixtures bleiben byte-gleich).
  Json toJson() => <String, Object?>{
    'dayKey': dayKey.toString(),
    'removed': removed,
    'swaps': swaps,
    'custom': <Json>[for (final CustomExercise c in custom) c.toJson()],
    'done': done,
    if (checked.isNotEmpty) 'checked': checked,
    if (swapped.isNotEmpty) 'swapped': swapped,
    if (undoBase != null) 'undoBase': undoBase!.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is DayProgramState &&
      other.dayKey == dayKey &&
      listEquals(other.removed, removed) &&
      mapEquals(other.swaps, swaps) &&
      listEquals(other.custom, custom) &&
      other.done == done &&
      listEquals(other.checked, checked) &&
      mapEquals(other.swapped, swapped) &&
      other.undoBase == undoBase;

  @override
  int get hashCode => Object.hash(
    dayKey,
    Object.hashAll(removed),
    Object.hashAll(swaps.entries.map((e) => Object.hash(e.key, e.value))),
    Object.hashAll(custom),
    done,
    Object.hashAll(checked),
    Object.hashAll(swapped.entries.map((e) => Object.hash(e.key, e.value))),
    undoBase,
  );
}

/// Übungsliste: Basis je Zeitwahl, minus `removed`, mit `swaps` ersetzt, plus
/// `custom` am Ende.
List<DisplayedExercise> deriveExercises(DayProgramState d, int timeChoice) {
  final List<ExerciseFamily> base =
      kBaseExercises[timeChoice] ?? kBaseExercises[kDefaultTimeChoice]!;
  return <DisplayedExercise>[
    for (final ExerciseFamily f in base)
      if (!d.removed.contains(f.base.id))
        _displayed(f.atSwapSteps(d.swaps[f.base.id] ?? 0)),
    for (final CustomExercise c in d.custom)
      DisplayedExercise(
        id: c.id,
        name: c.name,
        reps: c.reps,
        minutes: c.minutes,
        isCustom: true,
      ),
  ];
}

DisplayedExercise _displayed(ExerciseDef e) => DisplayedExercise(
  id: e.id,
  name: e.name,
  reps: e.reps,
  minutes: e.minutes,
  isCustom: false,
);

/// Summe der Dauern der angezeigten Übungen (B-6, N-15).
int totalMinutes(List<DisplayedExercise> list) =>
    list.fold(0, (int sum, DisplayedExercise e) => sum + e.minutes);

/// Überschrift „Übungen · ca. N Min“; bei leerer Liste nur „Übungen“ (B-6).
String exercisesHeading(List<DisplayedExercise> list) => list.isEmpty
    ? S.exercisesHeadingEmpty
    : S.exercisesHeading(totalMinutes(list));

/// Ein Tausch-Schritt für die Basisübung [id]. Unbekannte IDs und eigene
/// Übungen bleiben unverändert (A-15).
DayProgramState swapExercise(DayProgramState d, String id) {
  if (familyById(id) == null) return d;
  return d.copyWith(
    swaps: <String, int>{...d.swaps, id: (d.swaps[id] ?? 0) + 1},
  );
}

/// Entfernt eine Basisübung (nur ID merken) oder eine eigene Übung.
DayProgramState removeExercise(DayProgramState d, String id) {
  if (d.custom.any((CustomExercise c) => c.id == id)) {
    return d.copyWith(
      custom: <CustomExercise>[
        for (final CustomExercise c in d.custom)
          if (c.id != id) c,
      ],
    );
  }
  if (familyById(id) == null || d.removed.contains(id)) return d;
  return d.copyWith(removed: <String>[...d.removed, id]);
}

/// Hängt eine eigene Übung am Ende an.
DayProgramState addCustom(DayProgramState d, CustomExercise e) =>
    d.copyWith(custom: <CustomExercise>[...d.custom, e]);
