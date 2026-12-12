// Sicht der Akte „Mein Plan und meine Verletzung“ (F2-4b3, Plan 9 „Akte“,
// A7 bis A9, B3-A2 bis B3-A9): reine Logik ohne Flutter.
//
// - [RecordOverview]: Verletzung, Woche/Phase, Plan-Überblick, Plan-Stand.
// - [appointmentEntries]: Termine des Frameworks, überlagert mit der
//   Ausgangswarteschlange (eigene, noch nicht gesendete Anlagen, Änderungen
//   und Löschungen), samt Zustand für den `StatusChip`.
// - [groupAppointments], [sortedHistory]: Reihenfolgen der Listen.
// - [AppointmentDraft]: Entwurf des Sheets „Termin“ (Pflichtfelder,
//   `starts_at` als UTC-Zeitpunkt der gewählten Ortszeit).
// - Kategorie nach Autor (R1), Arten-Wörter der Krankengeschichte (R4).
import '../l10n/strings_de.dart';
import 'clock.dart';
import 'date_format.dart';
import 'framework.dart';
import 'json_support.dart';
import 'outbox.dart';
import 'path_derivation.dart';

/// Eine Zeile des Plan-Überblicks (Phase, Wochen, Zahl der Übungen).
class PlanPhaseLine {
  const PlanPhaseLine({
    required this.phaseId,
    required this.title,
    required this.weeks,
    required this.exerciseCount,
    required this.isCurrent,
  });

  final String phaseId;
  final String title;
  final int weeks;

  /// Freigegebene Positionen ohne leichtere Varianten (R6); vorbereitete
  /// zählen nicht.
  final int exerciseCount;
  final bool isCurrent;
}

/// Karte 1 der Akte: Verletzung und Plan-Überblick.
class RecordOverview {
  const RecordOverview({
    required this.injuryLabel,
    required this.hasPlan,
    required this.week,
    required this.phase,
    required this.phaseTitle,
    required this.phaseLines,
    required this.planUpdatedOn,
  });

  /// Verletzung und Plan aus dem Framework; [path] ist der abgeleitete Pfad
  /// (Woche, Phase). Ohne Plan oder ohne Phasen (`hasPlan == false`) zeigt die
  /// Oberfläche die `PlanPendingCard` statt des Überblicks.
  factory RecordOverview.from(Framework framework, DerivedPath path) {
    final Plan? plan = framework.plan;
    final bool hasPlan = plan != null && plan.phases.isNotEmpty;
    final Phase? current = hasPlan ? plan.currentPhase : null;
    final List<PlanPhaseLine> lines = <PlanPhaseLine>[];
    if (hasPlan) {
      for (final Phase p in plan.phases) {
        lines.add(
          PlanPhaseLine(
            phaseId: p.id,
            title: p.title,
            weeks: p.plannedWeeks,
            exerciseCount: _exerciseCount(plan, p.id),
            isCurrent: current != null && p.id == current.id,
          ),
        );
      }
    }
    final DateTime? updated = plan?.updatedAt;
    return RecordOverview(
      injuryLabel: framework.injury?.label,
      hasPlan: hasPlan,
      // Ohne Verletzungsdatum gibt es keine „Woche N“ (der Pfad zählt dann ab
      // heute und lieferte immer Woche 1).
      week: hasPlan && path.available && framework.injury != null
          ? path.week
          : 0,
      phase: hasPlan && path.available ? path.phase : 0,
      phaseTitle: hasPlan ? (path.phaseTitle ?? current?.title) : null,
      phaseLines: List<PlanPhaseLine>.unmodifiable(lines),
      planUpdatedOn: updated == null ? null : LocalDay.from(updated.toLocal()),
    );
  }

  static int _exerciseCount(Plan plan, String phaseId) {
    int n = 0;
    for (final PlanItem i in plan.items) {
      if (i.phaseId == phaseId &&
          i.release == Release.active &&
          i.easierVariantOf == null) {
        n++;
      }
    }
    return n;
  }

  /// Name der aktiven Verletzung; `null` = „Noch keine Verletzung
  /// eingetragen.“
  final String? injuryLabel;

  /// Plan mit mindestens einer Phase vorhanden.
  final bool hasPlan;

  /// „Woche N“ und Phase P (1-basiert); 0 ohne Plan, `week` auch 0 ohne
  /// Verletzungsdatum.
  final int week;
  final int phase;
  final String? phaseTitle;
  final List<PlanPhaseLine> phaseLines;

  /// Ortstag der letzten Planänderung; `null` ohne Angabe (alter
  /// Zwischenspeicher): der Satz „Zuletzt von deinem Physio geändert“ entfällt.
  final LocalDay? planUpdatedOn;

  /// „Zuletzt von deinem Physio geändert: 3. Sept. 2026“; `null` ohne Angabe.
  String? get planUpdatedText {
    final LocalDay? d = planUpdatedOn;
    return d == null ? null : S.recordPlanUpdated(formatDateShortYear(d));
  }
}

// ---------------------------------------------------------------------------
// Termine
// ---------------------------------------------------------------------------

/// Zustand eines eigenen Termins in der Warteschlange (Ziel des `StatusChip`).
enum AppointmentSync {
  /// Nicht in der Warteschlange (Framework-Stand): kein Chip.
  none,

  /// Eingereiht, noch kein Versuch (R9): „Wird gesendet“.
  sending,

  /// Mindestens ein Versuch ohne Erfolg (R9): „Wartet auf Verbindung“.
  waiting,
}

/// Termin der Akte mit Zustand der Warteschlange.
class AppointmentEntry {
  const AppointmentEntry({
    required this.appointment,
    this.sync = AppointmentSync.none,
    this.attempts = 0,
  });

  final Appointment appointment;
  final AppointmentSync sync;

  /// Höchste Zahl der Versuche unter den Einträgen dieses Termins; 0 ohne
  /// Eintrag.
  final int attempts;

  bool get pending => sync != AppointmentSync.none;
}

/// Termine des Frameworks, überlagert mit der Warteschlange (Plan „Reine
/// Logik“, R9). Einträge in Einfügereihenfolge:
/// - `appointment_upsert` des eigenen Patienten legt einen eigenen Termin an
///   oder ersetzt den eigenen mit derselben ID (Autor `patient`);
/// - `appointment_delete` entfernt einen eigenen Termin (ohne Chip);
/// - zurückgestellte, gehaltene, fremde (andere `patient_id`) und unlesbare
///   Einträge wirken nicht; Termine des Physios (`physio`, `seed`) bleiben
///   unverändert, auch bei gleicher ID.
/// Reihenfolge der Ergebnisse: Framework-Termine, dann neu angelegte in
/// Einfügereihenfolge; die Gruppierung sortiert danach ([groupAppointments]).
List<AppointmentEntry> appointmentEntries(
  Framework framework,
  Outbox outbox,
  String patientId,
) {
  // Insertion-ordered map (LinkedHashMap).
  final Map<String, AppointmentEntry> byId = <String, AppointmentEntry>{
    for (final Appointment a in framework.appointments)
      a.id: AppointmentEntry(appointment: a),
  };
  for (final OutboxEntry e in outbox.entries) {
    if (e.deferred || e.isBlocked) continue;
    if (e.kind == OutboxKind.appointmentUpsert) {
      final Appointment? a = _appointmentFromPayload(e.payload, patientId);
      if (a == null) continue;
      final AppointmentEntry? existing = byId[a.id];
      if (existing != null && !existing.appointment.isOwn) continue;
      // Mehrere Einträge derselben ID (Anlegen, dann Ändern): Hat irgendeiner
      // schon Versuche, wartet der Termin auf die Verbindung, nicht nur der
      // letzte.
      final int before = existing?.attempts ?? 0;
      final int attempts = e.attempts > before ? e.attempts : before;
      byId[a.id] = AppointmentEntry(
        appointment: a,
        sync: attempts > 0 ? AppointmentSync.waiting : AppointmentSync.sending,
        attempts: attempts,
      );
    } else if (e.kind == OutboxKind.appointmentDelete) {
      final Object? id = e.payload['id'];
      if (id is! String) continue;
      final AppointmentEntry? existing = byId[id];
      if (existing == null || !existing.appointment.isOwn) continue;
      byId.remove(id);
    }
  }
  return List<AppointmentEntry>.unmodifiable(byId.values);
}

Appointment? _appointmentFromPayload(Json p, String patientId) {
  final Object? id = p['id'];
  final Object? owner = p['patient_id'];
  final Object? title = p['title'];
  final Object? startsAt = p['starts_at'];
  if (id is! String || title is! String || startsAt is! String) return null;
  if (owner != patientId) return null;
  final DateTime? at = DateTime.tryParse(startsAt);
  if (at == null) return null;
  final Object? treater = p['treater_id'];
  final Object? location = p['location'];
  return Appointment(
    id: id,
    startsAt: at.toUtc(),
    title: title,
    author: AppointmentAuthor.patient,
    treaterId: treater is String ? treater : null,
    location: location is String ? location : null,
  );
}

/// Kommende und vergangene Termine (R11).
class AppointmentGroups {
  const AppointmentGroups({required this.upcoming, required this.past});

  /// Beginn jetzt oder später, aufsteigend.
  final List<AppointmentEntry> upcoming;

  /// Beginn vor jetzt, absteigend (jüngster zuerst).
  final List<AppointmentEntry> past;

  bool get isEmpty => upcoming.isEmpty && past.isEmpty;
}

/// Gruppiert gegen [now] (Zeitpunkt aus der `Clock`, Regel 17). Gleiche
/// Beginnzeiten behalten ihre Reihenfolge.
AppointmentGroups groupAppointments(
  Iterable<AppointmentEntry> entries,
  DateTime now,
) {
  final List<AppointmentEntry> up = <AppointmentEntry>[];
  final List<AppointmentEntry> past = <AppointmentEntry>[];
  for (final AppointmentEntry e in entries) {
    (e.appointment.startsAt.isBefore(now) ? past : up).add(e);
  }
  int byStart(AppointmentEntry a, AppointmentEntry b) =>
      a.appointment.startsAt.compareTo(b.appointment.startsAt);
  return AppointmentGroups(
    upcoming: List<AppointmentEntry>.unmodifiable(
      _stableSort<AppointmentEntry>(up, byStart),
    ),
    past: List<AppointmentEntry>.unmodifiable(
      _stableSort<AppointmentEntry>(
        past,
        (AppointmentEntry a, AppointmentEntry b) => byStart(b, a),
      ),
    ),
  );
}

List<T> _stableSort<T>(List<T> list, int Function(T a, T b) compare) {
  final List<MapEntry<int, T>> indexed = <MapEntry<int, T>>[
    for (int i = 0; i < list.length; i++) MapEntry<int, T>(i, list[i]),
  ];
  indexed.sort((MapEntry<int, T> a, MapEntry<int, T> b) {
    final int c = compare(a.value, b.value);
    return c != 0 ? c : a.key.compareTo(b.key);
  });
  return <T>[for (final MapEntry<int, T> e in indexed) e.value];
}

/// Kategorie-Wort (R1): „Physio“ bei `physio` und `seed`, sonst „Termin“.
String appointmentCategoryLabel(Appointment a) =>
    a.author == AppointmentAuthor.patient
    ? S.categoryAppointment
    : S.categoryPhysio;

/// Herkunft: nur der Patient bearbeitet seine eigenen Termine (A4).
String appointmentOriginLabel(Appointment a) =>
    a.isOwn ? S.recordFromYou : S.recordReadOnlyFromPhysio;

String _two(int v) => v.toString().padLeft(2, '0');

/// „14:30“ in Ortszeit.
String formatAppointmentTime(DateTime startsAt) {
  final DateTime t = startsAt.toLocal();
  return '${_two(t.hour)}:${_two(t.minute)}';
}

/// „Mi, 14. Okt.“ in Ortszeit; mit [currentYear] steht das Jahr dabei
/// („Mi, 14. Okt. 2027“), sobald der Termin nicht in diesem Jahr liegt.
String formatAppointmentDate(DateTime startsAt, {int? currentYear}) {
  final DateTime t = startsAt.toLocal();
  final String base = S.appointmentDate(
    S.weekdaysShort[t.weekday - 1],
    t.day,
    S.monthsShort[t.month - 1],
  );
  return currentYear != null && t.year != currentYear
      ? '$base ${t.year}'
      : base;
}

/// „Mi, 14. Okt., 14:30“ in Ortszeit (Jahr wie [formatAppointmentDate]).
String formatAppointmentWhen(DateTime startsAt, {int? currentYear}) =>
    '${formatAppointmentDate(startsAt, currentYear: currentYear)}, '
    '${formatAppointmentTime(startsAt)}';

// ---------------------------------------------------------------------------
// Entwurf (Sheet „Termin“)
// ---------------------------------------------------------------------------

/// Pflichtfelder des Entwurfs, für die Fehlerhinweise.
enum AppointmentDraftField { title, date, time }

/// Uhrzeit ohne Datum (Ortszeit).
class DraftTime {
  const DraftTime(this.hour, this.minute)
    : assert(hour >= 0 && hour < 24),
      assert(minute >= 0 && minute < 60);

  final int hour;
  final int minute;

  @override
  bool operator ==(Object other) =>
      other is DraftTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  /// „09:05“.
  @override
  String toString() => '${_two(hour)}:${_two(minute)}';
}

/// Entwurf eines eigenen Termins. Unveränderlich; die Oberfläche hält den
/// aktuellen Wert und den Ausgangswert ([AppointmentDraft.empty] bzw.
/// [AppointmentDraft.fromAppointment]) für „Änderungen verwerfen?“.
class AppointmentDraft {
  const AppointmentDraft({
    this.title = '',
    this.date,
    this.time,
    this.location = '',
  }) : _kept = null;

  const AppointmentDraft._(
    this._kept, {
    required this.title,
    required this.date,
    required this.time,
    required this.location,
  });

  const AppointmentDraft.empty() : this();

  /// Entwurf zum Ändern: Datum und Uhrzeit in Ortszeit. Der gespeicherte
  /// Zeitpunkt bleibt erhalten, solange Datum und Uhrzeit nicht geändert
  /// werden (Doppelstunde beim Ende der Sommerzeit: 02:30 gibt es zweimal und
  /// lässt sich aus der Ortszeit allein nicht zurückrechnen).
  factory AppointmentDraft.fromAppointment(Appointment a) {
    final DateTime t = a.startsAt.toLocal();
    final LocalDay day = LocalDay.from(t);
    final DraftTime time = DraftTime(t.hour, t.minute);
    return AppointmentDraft._(
      _KeptStart(day, time, a.startsAt.toUtc()),
      title: a.title,
      date: day,
      time: time,
      location: a.location ?? '',
    );
  }

  final String title;
  final LocalDay? date;
  final DraftTime? time;
  final String location;

  /// Ausgangszeitpunkt eines geänderten Termins (nur über
  /// [AppointmentDraft.fromAppointment]).
  final _KeptStart? _kept;

  AppointmentDraft copyWith({
    String? title,
    LocalDay? date,
    DraftTime? time,
    String? location,
  }) => AppointmentDraft._(
    _kept,
    title: title ?? this.title,
    date: date ?? this.date,
    time: time ?? this.time,
    location: location ?? this.location,
  );

  /// Titel ohne Leerraum an den Rändern; Pflicht (DB-`CHECK`, A10).
  String get titleTrimmed => title.trim();

  /// Ort ohne Leerraum an den Rändern; leer = `null` (A10).
  String? get locationOrNull {
    final String t = location.trim();
    return t.isEmpty ? null : t;
  }

  /// Fehlende Pflichtfelder in der Reihenfolge des Formulars.
  List<AppointmentDraftField> get missing => <AppointmentDraftField>[
    if (titleTrimmed.isEmpty) AppointmentDraftField.title,
    if (date == null) AppointmentDraftField.date,
    if (time == null) AppointmentDraftField.time,
  ];

  bool get canSave => missing.isEmpty;

  /// `starts_at`: der UTC-Zeitpunkt der gewählten Ortszeit; `null`, solange
  /// Datum oder Uhrzeit fehlen. Eine Ortszeit, die es nicht gibt
  /// (Sommerzeit-Lücke), verschiebt die Plattform (A6).
  DateTime? get startsAtUtc {
    final LocalDay? d = date;
    final DraftTime? t = time;
    if (d == null || t == null) return null;
    final _KeptStart? k = _kept;
    if (k != null && k.date == d && k.time == t) return k.startsAt;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute).toUtc();
  }

  /// Gleicher Inhalt (Titel und Ort ohne Randleerraum): für „Änderungen
  /// verwerfen?“ gegen den Ausgangswert.
  bool sameContentAs(AppointmentDraft other) =>
      titleTrimmed == other.titleTrimmed &&
      date == other.date &&
      time == other.time &&
      locationOrNull == other.locationOrNull;
}

/// Ausgangszeitpunkt samt der Ortszeit, aus der er entstand.
class _KeptStart {
  const _KeptStart(this.date, this.time, this.startsAt);

  final LocalDay date;
  final DraftTime time;
  final DateTime startsAt;
}

// ---------------------------------------------------------------------------
// Behandler, Krankengeschichte
// ---------------------------------------------------------------------------

/// Kontaktzeilen eines Behandlers als Text (ohne Aktion): Telefon, E-Mail,
/// Adresse, Notiz; leere Felder entfallen.
List<String> treaterContactLines(Treater t) {
  final List<String> out = <String>[];
  for (final String? v in <String?>[t.phone, t.email, t.address, t.note]) {
    final String? s = v?.trim();
    if (s != null && s.isNotEmpty) out.add(s);
  }
  return out;
}

/// Art eines Eintrags als Wort (R4): „OP“, „Befund“, „Unfall“, sonst der
/// gespeicherte Text unverändert.
String historyKindLabel(String kind) {
  switch (kind.trim().toLowerCase()) {
    case 'op':
      return S.historyKindOp;
    case 'befund':
      return S.historyKindFinding;
    case 'unfall':
      return S.historyKindAccident;
  }
  return kind;
}

/// Absteigend nach Datum (jüngster zuerst), Einträge ohne Datum zuletzt;
/// gleiche Reihenfolge bleibt erhalten.
List<HistoryEntry> sortedHistory(Iterable<HistoryEntry> entries) =>
    List<HistoryEntry>.unmodifiable(
      _stableSort<HistoryEntry>(List<HistoryEntry>.of(entries), (
        HistoryEntry a,
        HistoryEntry b,
      ) {
        final LocalDay? da = a.occurredOn;
        final LocalDay? db = b.occurredOn;
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
      }),
    );

/// Anfangsbuchstabe für den Avatar eines Behandlers: Titel wie „Dr.“,
/// „Prof.“ oder „Dr. med.“ am Anfang des Namens werden übersprungen
/// („Dr. Muster“ → „M“). Besteht der Name nur aus Titeln, zählt der erste
/// Buchstabe.
String treaterInitial(String name) {
  // Eindeutige Titel gelten auch ohne Punkt („prof Klein“), mehrdeutige Kürzel,
  // die auch Vornamen sind („Phil“, „Nat“, „Mag“), nur mit Punkt („phil.“).
  const Set<String> plain = <String>{'dr', 'prof', 'pd'};
  const Set<String> dotted = <String>{
    'med',
    'dipl',
    'ing',
    'mag',
    'rer',
    'nat',
    'phil',
    'habil',
  };
  bool isTitle(String token) {
    final List<String> parts = token
        .toLowerCase()
        .split(RegExp(r'[.\-]'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return false;
    final bool hasDot = token.contains('.');
    return parts.every(
      (String p) => plain.contains(p) || (hasDot && dotted.contains(p)),
    );
  }

  final List<String> tokens = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((String t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return '';
  for (final String t in tokens) {
    if (!isTitle(t)) return String.fromCharCode(t.runes.first).toUpperCase();
  }
  return String.fromCharCode(tokens.first.runes.first).toUpperCase();
}
