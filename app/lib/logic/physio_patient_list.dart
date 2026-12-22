// Patientenliste des Physios (Plan F2-7, PB-A): Zeilenmodell aus einer Zeile der
// Sicht `v_patient_list`, Reiter, Suche, Sortierung, Status. Uhr nur als
// Parameter. Reine Dart-Logik.
import 'clock.dart';
import 'framework.dart' show PatientStatus;
import 'json_support.dart';
import 'physio_warnings.dart';
import 'text_trim.dart';

/// Reiter der Liste (N-4): eigene Patienten oder die ganze Praxis.
enum PatientListTab { mine, practice }

/// Zustand der Einladung für die Anzeige (nur bei `invited` von Bedeutung).
enum InvitationState {
  /// Keine offene Einladung (widerrufen oder eingelöst).
  none,
  open,
  expired,
}

/// Anzeigestatus einer Zeile.
enum PatientListStatus {
  invitedOpen,
  invitedExpired,

  /// Eingeladen, aber ohne offene Einladung (Code neu erzeugen nötig).
  invitedNoCode,
  active,
  deleting,
  accessDeleted,
}

class PatientListRow {
  const PatientListRow({
    required this.patientId,
    required this.firstName,
    required this.status,
    this.practiceId,
    this.lastName,
    this.mainPhysioId,
    this.boundAt,
    this.createdAt,
    this.injuryId,
    this.injuryLabel,
    this.injuryStartedOn,
    this.phaseTitle,
    this.phasePosition,
    this.phaseCount,
    this.lastAppointmentAt,
    this.invitationExpiresAt,
    this.warnings = WarningSummary.none,
  });

  /// Eine Zeile von `v_patient_list` (Spaltennamen der Datenbank).
  factory PatientListRow.fromViewRow(Json j) {
    final PatientStatus? status = PatientStatus.fromDb(
      optStringOrNull(j, 'status'),
    );
    if (status == null) unreadable('patient_list.status: unbekannter Wert');
    return PatientListRow(
      patientId: reqString(j, 'patient_id'),
      practiceId: optStringOrNull(j, 'practice_id'),
      firstName: reqString(j, 'first_name'),
      lastName: trimmedOrNull(optStringOrNull(j, 'last_name')),
      status: status,
      mainPhysioId: optStringOrNull(j, 'main_physio_id'),
      boundAt: optInstant(j, 'bound_at'),
      createdAt: optInstant(j, 'created_at'),
      injuryId: optStringOrNull(j, 'injury_id'),
      injuryLabel: optStringOrNull(j, 'injury_label'),
      injuryStartedOn: optDay(j, 'injury_started_on'),
      phaseTitle: optStringOrNull(j, 'phase_title'),
      phasePosition: optIntOrNull(j, 'phase_position'),
      phaseCount: optIntOrNull(j, 'phase_count'),
      lastAppointmentAt: optInstant(j, 'last_appointment_at'),
      invitationExpiresAt: optInstant(j, 'invitation_expires_at'),
      warnings: summarizeWarnings(
        optInt(j, 'unseen_warning_count', 0),
        optStringList(j, 'unseen_warning_reasons'),
      ),
    );
  }

  final String patientId;
  final String? practiceId;
  final String firstName;
  final String? lastName;
  final PatientStatus status;
  final String? mainPhysioId;
  final DateTime? boundAt;
  final DateTime? createdAt;

  /// `null` ohne aktive Verletzung.
  final String? injuryId;
  final String? injuryLabel;
  final LocalDay? injuryStartedOn;
  final String? phaseTitle;

  /// Position der aktuellen Phase, **0-basiert** wie `phases.position` in
  /// `v_patient_list` (Migration 10, A2). Angezeigt wird [phaseNumber].
  final int? phasePosition;
  final int? phaseCount;

  /// Letzter vergangener Termin, den ein Physio angelegt hat (O-30).
  final DateTime? lastAppointmentAt;

  /// Ablauf der offenen Einladung, `null` ohne offene Einladung.
  final DateTime? invitationExpiresAt;
  final WarningSummary warnings;

  /// „Vorname Nachname“ (ohne Nachnamen nur der Vorname).
  String get displayName =>
      lastName == null ? firstName : '$firstName $lastName';

  /// Nummer der aktuellen Phase für die Anzeige, 1-basiert („Phase 1“). Die
  /// einzige Stelle, die [phasePosition] umrechnet.
  int? get phaseNumber => phasePosition == null ? null : phasePosition! + 1;

  bool isMine(String physioId) => mainPhysioId == physioId;

  bool get hasWarning => warnings.hasWarning;
}

/// Zustand der Einladung zum Zeitpunkt [now]: ohne Ablaufzeit `none`, ab dem
/// Ablaufzeitpunkt `expired` (gleich = abgelaufen).
InvitationState invitationStateOf(PatientListRow row, DateTime now) {
  final DateTime? expires = row.invitationExpiresAt;
  if (expires == null) return InvitationState.none;
  return now.isBefore(expires) ? InvitationState.open : InvitationState.expired;
}

PatientListStatus statusOf(PatientListRow row, DateTime now) {
  switch (row.status) {
    case PatientStatus.invited:
      switch (invitationStateOf(row, now)) {
        case InvitationState.open:
          return PatientListStatus.invitedOpen;
        case InvitationState.expired:
          return PatientListStatus.invitedExpired;
        case InvitationState.none:
          return PatientListStatus.invitedNoCode;
      }
    case PatientStatus.active:
      return PatientListStatus.active;
    case PatientStatus.deleting:
      return PatientListStatus.deleting;
    case PatientStatus.accessDeleted:
      return PatientListStatus.accessDeleted;
  }
}

/// Tage seit dem letzten Termin (Kalendertage in Ortszeit, nie negativ);
/// `null` ohne Termin.
int? daysSinceLastAppointment(PatientListRow row, DateTime now) {
  final DateTime? at = row.lastAppointmentAt;
  if (at == null) return null;
  final int n = LocalDay.from(at.toLocal()).daysUntil(LocalDay.from(now));
  return n < 0 ? 0 : n;
}

/// Zeilen eines Reiters. `mine`: Hauptphysio ist [myPhysioId]; `practice`: alle.
List<PatientListRow> rowsOfTab(
  Iterable<PatientListRow> rows,
  PatientListTab tab,
  String myPhysioId,
) => <PatientListRow>[
  for (final PatientListRow r in rows)
    if (tab == PatientListTab.practice || r.isMine(myPhysioId)) r,
];

/// Schlüssel für die deutsche Ordnung: Kleinschreibung, Umlaute und ß wie
/// DIN 5007-1 (ä = a, ö = o, ü = u, ß = ss).
String germanSortKey(String text) {
  final StringBuffer out = StringBuffer();
  for (final int unit in trimUnicode(text).toLowerCase().runes) {
    switch (unit) {
      case 0xE4: // ä
        out.write('a');
      case 0xF6: // ö
        out.write('o');
      case 0xFC: // ü
        out.write('u');
      case 0xDF: // ß
        out.write('ss');
      default:
        out.writeCharCode(unit);
    }
  }
  return out.toString();
}

/// Suche nach Vor- und Nachname ohne Groß-/Kleinschreibung: Jedes durch
/// Leerraum getrennte Suchwort muss im Namen vorkommen (Reihenfolge egal).
/// Leere Suche trifft alle.
bool matchesSearch(PatientListRow row, String query) {
  final String q = trimUnicode(query);
  if (q.isEmpty) return true;
  final String hay = '${row.firstName} ${row.lastName ?? ''}'.toLowerCase();
  for (final String token in q.toLowerCase().split(RegExp(r'\s+'))) {
    final String t = trimUnicode(token);
    if (t.isNotEmpty && !hay.contains(t)) return false;
  }
  return true;
}

/// Sortierung: Zeilen mit Warnzeichen zuerst, dann Nachname, Vorname (deutsche
/// Ordnung ohne Einfluss der Großschreibung; Zeilen ohne Nachnamen hinter denen
/// mit Nachnamen), zuletzt die ID für eine stabile Reihenfolge.
int comparePatientRows(PatientListRow a, PatientListRow b) {
  if (a.hasWarning != b.hasWarning) return a.hasWarning ? -1 : 1;
  final bool aLast = a.lastName != null;
  final bool bLast = b.lastName != null;
  if (aLast != bLast) return aLast ? -1 : 1;
  if (aLast) {
    final int c = germanSortKey(a.lastName!)
        .compareTo(germanSortKey(b.lastName!));
    if (c != 0) return c;
  }
  final int f = germanSortKey(a.firstName)
      .compareTo(germanSortKey(b.firstName));
  if (f != 0) return f;
  return a.patientId.compareTo(b.patientId);
}

/// Sichtbare Liste: Reiter, Suche im geladenen Bestand, sortiert.
List<PatientListRow> visiblePatientRows(
  Iterable<PatientListRow> rows, {
  required PatientListTab tab,
  required String myPhysioId,
  String query = '',
}) {
  final List<PatientListRow> out = <PatientListRow>[
    for (final PatientListRow r in rowsOfTab(rows, tab, myPhysioId))
      if (matchesSearch(r, query)) r,
  ]..sort(comparePatientRows);
  return out;
}

/// Zahlen für die Reiter (ohne Suche).
class PatientListCounts {
  const PatientListCounts({required this.mine, required this.practice});

  final int mine;
  final int practice;
}

PatientListCounts countPatientRows(
  Iterable<PatientListRow> rows,
  String myPhysioId,
) {
  int mine = 0;
  int all = 0;
  for (final PatientListRow r in rows) {
    all++;
    if (r.isMine(myPhysioId)) mine++;
  }
  return PatientListCounts(mine: mine, practice: all);
}
