// Abbildung der Datenbankzeilen (snake_case, PostgREST) auf die Modelle der App.
// Rein; wirft [UnreadableDataException] bei unbrauchbaren Zeilen. Die Spalten
// stehen hier einzeln (Spalten-Grants: `select=*` auf `patients` scheitert).
import '../logic/exercise_image.dart' show ImageKind;
import '../logic/framework.dart';
import '../logic/json_support.dart';

// Spaltenlisten für die Abfragen (`select`), je Tabelle genau die gelesenen.
const String kPatientColumns = 'id,first_name,last_name,status,bound_at';
const String kInjuryColumns = 'id,label,reference_date,started_on,closed_on';
const String kPlanColumns =
    'id,injury_id,current_phase_id,version,closed,updated_at';
const String kPhaseColumns = 'id,position,title,planned_weeks';
const String kPlanItemColumns =
    'id,phase_id,exercise_id,position,sets,reps,duration_sec,weight_kg,'
    'pause_sec,load_note,release,release_on,release_with_phase_id,'
    'easier_variant_of';
const String kExerciseColumns =
    'id,name,description,is_example,short_instruction,materials,locations';

/// Bildzeilen beim Patienten (Migration 12; RLS: nur Übungen des aktuellen
/// Plans). `storage_path` setzt der Server; die App liefert nie einen Pfad.
const String kPatientExerciseImageColumns =
    'id,exercise_id,kind,position,alt_text,storage_path';
const String kTreaterColumns = 'id,role,name,phone,email,address,note';
const String kAppointmentColumns =
    'id,treater_id,starts_at,title,location,created_by_role';
const String kHistoryColumns = 'id,kind,title,occurred_on,note';

/// Eigene Fragen an den Physio (Migration 09, nur SELECT; F2-6b2).
const String kQuestionColumns = 'id,text,created_at,status,discussed_at';

PatientInfo patientFromRow(Json r) {
  final PatientStatus? status = PatientStatus.fromDb(reqString(r, 'status'));
  if (status == null) unreadable('patients.status: unbekannter Wert');
  return PatientInfo(
    id: reqString(r, 'id'),
    firstName: reqString(r, 'first_name'),
    lastName: optStringOrNull(r, 'last_name'),
    status: status,
    boundAt: optInstant(r, 'bound_at'),
  );
}

Injury injuryFromRow(Json r) => Injury(
  id: reqString(r, 'id'),
  label: reqString(r, 'label'),
  referenceDate: reqDay(r, 'reference_date'),
  startedOn: reqDay(r, 'started_on'),
  closedOn: optDay(r, 'closed_on'),
);

Phase phaseFromRow(Json r) => Phase(
  id: reqString(r, 'id'),
  position: reqInt(r, 'position'),
  title: reqString(r, 'title'),
  plannedWeeks: inRange(reqInt(r, 'planned_weeks'), 1, 52, 'planned_weeks'),
);

PlanItem planItemFromRow(Json r) {
  final Release? release = Release.fromDb(reqString(r, 'release'));
  if (release == null) unreadable('plan_items.release: unbekannter Wert');
  return PlanItem(
    id: reqString(r, 'id'),
    phaseId: reqString(r, 'phase_id'),
    exerciseId: reqString(r, 'exercise_id'),
    position: reqInt(r, 'position'),
    sets: optIntOrNull(r, 'sets'),
    reps: optIntOrNull(r, 'reps'),
    durationSec: optIntOrNull(r, 'duration_sec'),
    weightKg: optDoubleOrNull(r, 'weight_kg'),
    pauseSec: optIntOrNull(r, 'pause_sec'),
    loadNote: optStringOrNull(r, 'load_note'),
    release: release,
    releaseOn: optDay(r, 'release_on'),
    releaseWithPhaseId: optStringOrNull(r, 'release_with_phase_id'),
    easierVariantOf: optStringOrNull(r, 'easier_variant_of'),
  );
}

Plan planFromRows(Json planRow, List<Json> phaseRows, List<Json> itemRows) =>
    Plan(
      id: reqString(planRow, 'id'),
      injuryId: reqString(planRow, 'injury_id'),
      version: reqInt(planRow, 'version'),
      currentPhaseId: optStringOrNull(planRow, 'current_phase_id'),
      closed: optBool(planRow, 'closed', false),
      updatedAt: optInstant(planRow, 'updated_at'),
      phases: <Phase>[for (final Json p in phaseRows) phaseFromRow(p)],
      items: <PlanItem>[for (final Json i in itemRows) planItemFromRow(i)],
    );

Exercise exerciseFromRow(Json r) => Exercise(
  id: reqString(r, 'id'),
  name: reqString(r, 'name'),
  description: reqString(r, 'description'),
  isExample: optBool(r, 'is_example', false),
  shortInstruction: optStringOrNull(r, 'short_instruction'),
  materials: optStringList(r, 'materials'),
  locations: <String>[
    for (final String l in optStringList(r, 'locations'))
      if (kExerciseLocations.contains(l)) l,
  ],
);

/// Eine Bildzeile; `exercise_id` ordnet sie der Übung zu.
({String exerciseId, ExerciseImageRef image}) exerciseImageRefFromRow(Json r) {
  final String? alt = optStringOrNull(r, 'alt_text')?.trim();
  return (
    exerciseId: reqString(r, 'exercise_id'),
    image: ExerciseImageRef(
      id: reqString(r, 'id'),
      path: reqString(r, 'storage_path'),
      position: reqInt(r, 'position'),
      kind: ImageKind.fromDb(optStringOrNull(r, 'kind')) ?? ImageKind.other,
      altText: alt == null || alt.isEmpty ? null : alt,
    ),
  );
}

/// Ordnet [rows] den Übungen zu (Bilder je Übung nach Position, dann ID).
List<Exercise> exercisesWithImages(
  List<Exercise> exercises,
  List<({String exerciseId, ExerciseImageRef image})> rows,
) {
  if (rows.isEmpty) return exercises;
  final Map<String, List<ExerciseImageRef>> byExercise =
      <String, List<ExerciseImageRef>>{};
  for (final ({String exerciseId, ExerciseImageRef image}) r in rows) {
    byExercise
        .putIfAbsent(r.exerciseId, () => <ExerciseImageRef>[])
        .add(r.image);
  }
  return <Exercise>[
    for (final Exercise e in exercises)
      byExercise[e.id] == null
          ? e
          : e.withImages(
              byExercise[e.id]!..sort((ExerciseImageRef a, ExerciseImageRef b) {
                final int c = a.position.compareTo(b.position);
                return c != 0 ? c : a.id.compareTo(b.id);
              }),
            ),
  ];
}

Treater treaterFromRow(Json r) => Treater(
  id: reqString(r, 'id'),
  role: reqString(r, 'role'),
  name: reqString(r, 'name'),
  phone: optStringOrNull(r, 'phone'),
  email: optStringOrNull(r, 'email'),
  address: optStringOrNull(r, 'address'),
  note: optStringOrNull(r, 'note'),
);

Appointment appointmentFromRow(Json r) {
  final AppointmentAuthor? author = AppointmentAuthor.fromDb(
    reqString(r, 'created_by_role'),
  );
  if (author == null) unreadable('appointments.created_by_role: unbekannt');
  return Appointment(
    id: reqString(r, 'id'),
    startsAt: reqInstant(r, 'starts_at'),
    title: reqString(r, 'title'),
    author: author,
    treaterId: optStringOrNull(r, 'treater_id'),
    location: optStringOrNull(r, 'location'),
  );
}

HistoryEntry historyFromRow(Json r) => HistoryEntry(
  id: reqString(r, 'id'),
  kind: reqString(r, 'kind'),
  title: reqString(r, 'title'),
  occurredOn: optDay(r, 'occurred_on'),
  note: optStringOrNull(r, 'note'),
);

PatientQuestion questionFromRow(Json r) {
  final QuestionStatus? status = QuestionStatus.fromDb(reqString(r, 'status'));
  if (status == null) unreadable('patient_questions.status: unbekannter Wert');
  return PatientQuestion(
    id: reqString(r, 'id'),
    text: reqString(r, 'text'),
    createdAt: reqInstant(r, 'created_at'),
    status: status,
    discussedAt: optInstant(r, 'discussed_at'),
  );
}

/// `warning_raised` aus der Antwort von `submit_daily_checkup`
/// (`RETURNS boolean`, Migration 09). Gegen den echten PostgREST-Pfad nicht
/// ausprobiert (Plan X2-L5): angenommen wird der Wert selbst, eine Liste mit
/// genau einem Wert oder eine Zeile mit dem Funktionsnamen als Schlüssel. Jede
/// andere Form gilt als `false` (dann fehlt nur der Hinweis, der Check-up ist
/// trotzdem gespeichert; Plan E4).
bool warningRaisedFromRpc(Object? answer) {
  if (answer is bool) return answer;
  if (answer is List && answer.length == 1) {
    return warningRaisedFromRpc(answer.single);
  }
  if (answer is Map && answer.length == 1) {
    return answer['submit_daily_checkup'] == true;
  }
  return false;
}
