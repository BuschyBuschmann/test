// Ziel „Übungen“ des Physio-Bereichs (Plan F2-9, 2; Brief-Ergänzung 8, 2):
// die Übung als Datensatz, Katalog und Praxis trennen, alphabetisch sortieren
// (deutsche Ordnung ohne Akzente), suchen in Name und Material, Filter nach Ort
// und Bild, Zahlen für den Untertitel, Vorschläge für das Material. Reine
// Dart-Logik; Texte stehen in `strings_physio_de.dart`.
import 'exercise_image.dart';
import 'text_trim.dart';

/// Orte einer Übung in der Reihenfolge der Anzeige (Spalte
/// `exercises.locations`, `CHECK` am Server).
const List<String> kExerciseLocations = <String>['home', 'practice', 'gym'];

/// Eine Übung mit allen Feldern, die der Baukasten kennt. [practiceId] ist
/// `null` für Katalog-Übungen.
class ExerciseRecord {
  const ExerciseRecord({
    required this.id,
    required this.name,
    this.practiceId,
    this.description = '',
    this.shortInstruction,
    this.isExample = false,
    this.sets,
    this.reps,
    this.durationSec,
    this.weightKg,
    this.pauseSec,
    this.materials = const <String>[],
    this.locations = const <String>[],
    this.images = const <ExerciseImageInfo>[],
    this.updatedAt,
  });

  final String id;
  final String name;
  final String? practiceId;

  /// In der Liste nicht nötig; dann leer.
  final String description;
  final String? shortInstruction;
  final bool isExample;
  final int? sets;
  final int? reps;
  final int? durationSec;
  final double? weightKg;
  final int? pauseSec;
  final List<String> materials;
  final List<String> locations;
  final List<ExerciseImageInfo> images;

  /// `updated_at` als Text, wie geladen (Konfliktschutz, Plan 1.2); nie als
  /// `DateTime` umgerechnet.
  final String? updatedAt;

  /// Katalog-Übung: nur lesen.
  bool get isCatalog => practiceId == null;

  bool get hasImage => images.isNotEmpty;

  /// Das Bild für Liste und Session.
  ExerciseImageInfo? get titleImage => mainImage(images);

  /// Pfad der Datei von [titleImage] im Bucket; `null` ohne Bild und bei
  /// Katalog-Übungen (sie haben keine Bilder).
  String? get titleImagePath {
    final ExerciseImageInfo? i = titleImage;
    final String? practice = practiceId;
    return i == null || practice == null
        ? null
        : exerciseImagePath(practice, id, i.id);
  }

  ExerciseRecord withImages(List<ExerciseImageInfo> next) => ExerciseRecord(
    id: id,
    name: name,
    practiceId: practiceId,
    description: description,
    shortInstruction: shortInstruction,
    isExample: isExample,
    sets: sets,
    reps: reps,
    durationSec: durationSec,
    weightKg: weightKg,
    pauseSec: pauseSec,
    materials: materials,
    locations: locations,
    images: next,
    updatedAt: updatedAt,
  );

  /// Keine Vorgabe gesetzt.
  bool get hasNoDefaults =>
      sets == null &&
      reps == null &&
      durationSec == null &&
      weightKg == null &&
      pauseSec == null;

  /// Ohne Text von Name und Beschreibung.
  @override
  String toString() => 'ExerciseRecord($id)';
}

/// Quelle im Segment „Alle · Deine Praxis · Katalog“.
enum ExerciseSource { all, practice, catalog }

/// Filter „Bild“.
enum ExerciseImageFilter { all, withImage, withoutImage }

/// Filter der Liste (bleiben innerhalb der Sitzung erhalten). Die Quelle ist
/// bewusst kein Filter.
class ExerciseFilter {
  const ExerciseFilter({
    this.locations = const <String>{},
    this.image = ExerciseImageFilter.all,
  });

  /// Gewählte Orte; eine Übung passt, wenn sie **einen** davon hat.
  final Set<String> locations;
  final ExerciseImageFilter image;

  /// Anzahl aktiver Filter für „Filter · N“: Ort zählt als einer, Bild als
  /// einer.
  int get activeCount =>
      (locations.isEmpty ? 0 : 1) + (image == ExerciseImageFilter.all ? 0 : 1);

  bool get isActive => activeCount > 0;

  /// Ort an- oder abwählen.
  ExerciseFilter toggleLocation(String code) {
    final Set<String> next = <String>{...locations};
    if (!next.remove(code)) next.add(code);
    return ExerciseFilter(
      locations: Set<String>.unmodifiable(next),
      image: image,
    );
  }

  ExerciseFilter withImage(ExerciseImageFilter value) =>
      ExerciseFilter(locations: locations, image: value);

  /// Gewählte Orte in der Reihenfolge der Anzeige (für die Zeile „Ort: …“).
  List<String> get orderedLocations => <String>[
    for (final String l in kExerciseLocations)
      if (locations.contains(l)) l,
  ];

  ExerciseFilter reset() => const ExerciseFilter();

  bool matches(ExerciseRecord e) {
    if (locations.isNotEmpty && !e.locations.any(locations.contains)) {
      return false;
    }
    switch (image) {
      case ExerciseImageFilter.all:
        return true;
      case ExerciseImageFilter.withImage:
        return e.hasImage;
      case ExerciseImageFilter.withoutImage:
        return !e.hasImage;
    }
  }
}

const Map<String, String> _fold = <String, String>{
  'ä': 'a', 'ö': 'o', 'ü': 'u', 'ß': 'ss', 'à': 'a', 'á': 'a', 'â': 'a', //
  'ã': 'a', 'å': 'a', 'ā': 'a', 'ă': 'a', 'ą': 'a', 'æ': 'ae', 'ç': 'c', //
  'ć': 'c', 'č': 'c', 'ď': 'd', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ē': 'e', 'ė': 'e', 'ę': 'e', 'ě': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', //
  'ï': 'i', 'ī': 'i', 'ł': 'l', 'ñ': 'n', 'ń': 'n', 'ň': 'n', 'ò': 'o', //
  'ó': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o', 'ō': 'o', 'œ': 'oe', 'ř': 'r', //
  'ś': 's', 'š': 's', 'ť': 't', 'ù': 'u', 'ú': 'u', 'û': 'u', 'ū': 'u', //
  'ů': 'u', 'ý': 'y', 'ÿ': 'y', 'ź': 'z', 'ż': 'z', 'ž': 'z', //
};

/// Vergleichsform für Suche und Sortierung: Unicode-Leerraum außen entfernt,
/// Kleinschreibung, Akzente und Umlaute weg (ä = a, ß = ss, é = e).
String foldText(String text) {
  final StringBuffer out = StringBuffer();
  for (final String ch in trimUnicode(text).toLowerCase().split('')) {
    out.write(_fold[ch] ?? ch);
  }
  return out.toString();
}

/// Alphabetisch (ohne Groß-/Kleinschreibung und Akzente), dann nach ID.
int compareExercises(ExerciseRecord a, ExerciseRecord b) {
  final int c = foldText(a.name).compareTo(foldText(b.name));
  return c != 0 ? c : a.id.compareTo(b.id);
}

/// Jedes durch Leerraum getrennte Suchwort muss in Name oder Material
/// vorkommen (ohne Beachtung von Groß-/Kleinschreibung und Akzenten). Leere
/// Suche trifft alle.
bool exerciseMatchesQuery(ExerciseRecord e, String query) {
  final String q = foldText(query);
  if (q.isEmpty) return true;
  final String hay = foldText('${e.name} ${e.materials.join(' ')}');
  for (final String token in q.split(RegExp(r'\s+'))) {
    if (token.isNotEmpty && !hay.contains(token)) return false;
  }
  return true;
}

/// Warum die Liste leer ist.
enum ExerciseListEmpty {
  /// Sie ist nicht leer.
  none,

  /// Es gibt gar keine Übung (Katalog und Praxis).
  noExercises,

  /// Die Suche trifft nichts.
  noMatchQuery,

  /// Die Filter treffen nichts (ohne Suche).
  noMatchFilter,

  /// Die gewählte Quelle hat nichts (ohne Suche und Filter).
  noMatchSource,
}

class ExerciseListView {
  const ExerciseListView({
    required this.practice,
    required this.catalog,
    required this.totalCount,
    required this.practiceCount,
    required this.emptyReason,
    required this.showsPracticeEmptyRow,
  });

  /// Gruppe „Deine Praxis“, sortiert, nach Quelle, Suche und Filter.
  final List<ExerciseRecord> practice;

  /// Gruppe „Katalog von CuraOne“, sortiert.
  final List<ExerciseRecord> catalog;

  /// Alle geladenen Übungen (für „{N} Übungen“), unabhängig von Suche, Filter
  /// und Quelle.
  final int totalCount;

  /// Davon eigene (für „{M} aus deiner Praxis“).
  final int practiceCount;

  final ExerciseListEmpty emptyReason;

  /// Statt der Gruppe „Deine Praxis“ die Zeile „Noch keine eigenen Übungen“
  /// mit „Neue Übung“: die Praxis hat keine Übung und die Quelle ist nicht
  /// „Katalog“.
  final bool showsPracticeEmptyRow;

  int get visibleCount => practice.length + catalog.length;
}

/// Baut die sichtbare Liste: Quelle, Suche, Filter, Sortierung, Gruppen.
ExerciseListView buildExerciseList(
  Iterable<ExerciseRecord> all, {
  ExerciseSource source = ExerciseSource.all,
  String query = '',
  ExerciseFilter filter = const ExerciseFilter(),
}) {
  final List<ExerciseRecord> every = <ExerciseRecord>[...all];
  final int own = every.where((ExerciseRecord e) => !e.isCatalog).length;
  final List<ExerciseRecord> practice = <ExerciseRecord>[];
  final List<ExerciseRecord> catalog = <ExerciseRecord>[];
  for (final ExerciseRecord e in every) {
    if (e.isCatalog) {
      if (source == ExerciseSource.practice) continue;
    } else if (source == ExerciseSource.catalog) {
      continue;
    }
    if (!exerciseMatchesQuery(e, query) || !filter.matches(e)) continue;
    (e.isCatalog ? catalog : practice).add(e);
  }
  practice.sort(compareExercises);
  catalog.sort(compareExercises);

  ExerciseListEmpty reason = ExerciseListEmpty.none;
  if (every.isEmpty) {
    reason = ExerciseListEmpty.noExercises;
  } else if (practice.isEmpty && catalog.isEmpty) {
    if (!isBlankText(query)) {
      reason = ExerciseListEmpty.noMatchQuery;
    } else if (filter.isActive) {
      reason = ExerciseListEmpty.noMatchFilter;
    } else {
      reason = ExerciseListEmpty.noMatchSource;
    }
  }
  return ExerciseListView(
    practice: List<ExerciseRecord>.unmodifiable(practice),
    catalog: List<ExerciseRecord>.unmodifiable(catalog),
    totalCount: every.length,
    practiceCount: own,
    emptyReason: reason,
    showsPracticeEmptyRow: own == 0 && source != ExerciseSource.catalog,
  );
}

/// Vorschläge „Schon verwendet“: das Material der Übungen von Praxis und
/// Katalog, häufigstes zuerst (dann alphabetisch), ohne bereits gewähltes
/// (ohne Beachtung der Groß-/Kleinschreibung), höchstens [max]. Als Text
/// erscheint die zuerst gesehene Schreibweise.
List<String> materialSuggestions(
  Iterable<ExerciseRecord> all, {
  Iterable<String> exclude = const <String>[],
  int max = 8,
}) {
  final Set<String> skip = <String>{
    for (final String m in exclude) materialKey(m),
  };
  final Map<String, int> count = <String, int>{};
  final Map<String, String> display = <String, String>{};
  for (final ExerciseRecord e in all) {
    final Set<String> seenHere = <String>{};
    for (final String raw in e.materials) {
      final String text = trimUnicode(raw);
      final String key = materialKey(text);
      if (key.isEmpty || skip.contains(key) || !seenHere.add(key)) continue;
      count[key] = (count[key] ?? 0) + 1;
      display.putIfAbsent(key, () => text);
    }
  }
  final List<String> keys = count.keys.toList()
    ..sort((String a, String b) {
      final int c = count[b]!.compareTo(count[a]!);
      return c != 0 ? c : foldText(a).compareTo(foldText(b));
    });
  return <String>[for (final String k in keys.take(max)) display[k]!];
}

/// Schlüssel zum Erkennen doppelter Materialeinträge: getrimmt, ohne Beachtung
/// der Groß-/Kleinschreibung (Akzente bleiben unterscheidend).
String materialKey(String text) => trimUnicode(text).toLowerCase();
