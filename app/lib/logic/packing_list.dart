// Packliste der geführten Session (Plan F2-5, Abschnitt 3; Ausschnitt 2, 8.5,
// T-4, TR-2.1, O-36). Reine Dart-Logik (KONVENTIONEN 3).
//
// - Material der Übungen der Session (nur offene, A2), getrimmt und ohne
//   Groß-/Kleinschreibung zusammengeführt; angezeigt in der Schreibweise des
//   ersten Vorkommens; stabile Reihenfolge (erstes Vorkommen in der
//   Reihenfolge der Übungen und ihres Materials).
// - Je Material die betroffenen Positionen (für „fehlt etwas: Übung
//   tauschen“).
// - Ohne Material gibt es keinen Packlisten-Schritt (A3).
// - Tausch-Ziel: `planSwapTarget` (nur freigegebene Positionen derselben
//   Phase, nie eine Variante, nicht gelistet, nicht abgehakt).
import 'day_program.dart' show DayProgramState;
import 'framework.dart';
import 'plan_training.dart';

/// Eine Zeile der Packliste.
class PackingEntry {
  const PackingEntry({
    required this.key,
    required this.label,
    required this.itemIds,
  });

  /// Schlüssel zum Abhaken: getrimmt, in Kleinbuchstaben.
  final String key;

  /// Anzeige in der Schreibweise des ersten Vorkommens.
  final String label;

  /// Positionen, die dieses Material brauchen (Reihenfolge der Übungen).
  final List<String> itemIds;

  @override
  bool operator ==(Object other) =>
      other is PackingEntry &&
      other.key == key &&
      other.label == label &&
      _sameList(other.itemIds, itemIds);

  @override
  int get hashCode => Object.hash(key, label, Object.hashAll(itemIds));

  @override
  String toString() => 'PackingEntry($label, $itemIds)';
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Schlüssel eines Materials (getrimmt, ohne Groß-/Kleinschreibung).
String packingKey(String material) => material.trim().toLowerCase();

/// Packliste für die Positionen [items] (gelistete IDs) mit den Übungen aus
/// [exerciseById]. Leere Einträge und Übungen ohne Katalog-Eintrag tragen
/// nichts bei. Leer: kein Packlisten-Schritt.
List<PackingEntry> packingList({
  required Iterable<({String itemId, String exerciseId})> items,
  required Exercise? Function(String exerciseId) exerciseById,
}) {
  final List<String> order = <String>[];
  final Map<String, String> labels = <String, String>{};
  final Map<String, List<String>> owners = <String, List<String>>{};
  for (final ({String itemId, String exerciseId}) i in items) {
    final Exercise? ex = exerciseById(i.exerciseId);
    if (ex == null) continue;
    for (final String raw in ex.materials) {
      final String label = raw.trim();
      if (label.isEmpty) continue;
      final String key = packingKey(label);
      if (!labels.containsKey(key)) {
        order.add(key);
        labels[key] = label;
        owners[key] = <String>[];
      }
      final List<String> list = owners[key]!;
      if (!list.contains(i.itemId)) list.add(i.itemId);
    }
  }
  return List<PackingEntry>.unmodifiable(<PackingEntry>[
    for (final String key in order)
      PackingEntry(
        key: key,
        label: labels[key]!,
        itemIds: List<String>.unmodifiable(owners[key]!),
      ),
  ]);
}

/// Tausch-Ziel für die Position [itemId] am Tag [day], wenn ihr Material
/// fehlt (V2-45): dieselbe Regel wie Tauschen auf Heute ([planSwapTarget]).
/// `null`: kein Kandidat (Hinweistext statt Knopf).
/// [pain] wie bei [planSwapTarget] (Schmerz des heutigen Tages-Check-ups).
PlanItem? packingSwapTarget({
  required Plan plan,
  required DayProgramState day,
  required int timeChoice,
  required String itemId,
  int? pain,
}) => planSwapTarget(
  plan: plan,
  day: day,
  timeChoice: timeChoice,
  itemId: itemId,
  pain: pain,
);
