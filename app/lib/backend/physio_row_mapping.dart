// Abbildung der Datenbankzeilen und RPC-Antworten des Physio-Bereichs (Plan
// F2-7, 2 unten). Rein; wirft [UnreadableDataException] bei unbrauchbaren
// Zeilen. Spalten stehen einzeln (Spalten-Grants, nie `select=*`).
import '../logic/framework.dart';
import '../logic/json_support.dart';
import '../logic/plan_draft.dart' show ExerciseDefaults;
import 'physio_backend.dart';

/// Spalten der Sicht `v_patient_list` (Vertrag aus Migration 10).
const String kPatientListColumns =
    'patient_id,practice_id,first_name,last_name,status,main_physio_id,'
    'bound_at,created_at,injury_id,injury_label,injury_started_on,'
    'phase_title,phase_position,phase_count,last_appointment_at,'
    'invitation_expires_at,unseen_warning_count,unseen_warning_reasons';

/// Spalten der Sichten aus Migration 11 (Vertrag: `supabase/tests/README.md`,
/// „Hinweise für L7“; ein Test gleicht sie mit der Migration ab).
const String kWellbeingColumns =
    'patient_id,injury_id,last_local_day,pain,wellbeing,motivation,swelling,'
    'limitations,mood,unseen_warning_count';
const String kWarningMessageColumns =
    'patient_id,reason_code,injury_id,created_at,local_days,sign_ids,'
    'checkup_ids,unseen,pain,previous_pain';
const String kPainTrendColumns =
    'patient_id,injury_id,local_day,pain,wellbeing,motivation,swelling,'
    'limitations,mood';
const String kTrainingSinceColumns =
    'patient_id,injury_id,last_appointment_at,counted_from,'
    'counted_from_reason,training_days,streak_after,streak_local_day,skipped';
const String kTrainingDayColumns =
    'patient_id,injury_id,local_day,done_count,planned_count,rating';
const String kExerciseFeedbackColumns =
    'patient_id,injury_id,exercise_key,exercise_id,exercise_name,local_day,'
    'easy_count,right_count,hard_count,pain_count,weight_increased_count';
const String kInjuryHistoryColumns =
    'patient_id,injury_id,label,reference_date,started_on,closed_on,plan_id,'
    'current_phase_id,phases,training_days,note_count';
const String kPracticeNoteColumns =
    'id,patient_id,injury_id,injury_label,author_id,author_name,created_at,'
    'text';
const String kPatientQuestionColumns =
    'id,patient_id,injury_id,injury_label,text,created_at,status,'
    'discussed_at,discussed_by,discussed_by_name';

const String kPhysioColumns = 'id,practice_id,display_name';
const String kPracticeColumns = 'id,name';

/// Name des Patienten für den Plan-Editor (Spalten-Grant auf `patients`).
const String kPatientNameColumns = 'id,first_name,last_name';

const String kExerciseOptionColumns =
    'id,practice_id,name,is_example,materials,locations,default_sets,'
    'default_reps,default_duration_sec,default_weight_kg,pause_sec';

const String kTemplateColumns =
    'id,practice_id,name,injury_label,is_example,payload';

/// Termine mit Autor (die Physio-Akte braucht `created_by`).
const String kPhysioAppointmentColumns =
    'id,treater_id,starts_at,title,location,created_by_role,created_by';

PhysioProfile physioProfileFromRows(
  Json physio,
  Json practice, {
  String? email,
}) => PhysioProfile(
  id: reqString(physio, 'id'),
  displayName: reqString(physio, 'display_name'),
  practiceId: reqString(physio, 'practice_id'),
  practiceName: reqString(practice, 'name'),
  email: email,
);

PracticePhysio practicePhysioFromRow(Json r) => PracticePhysio(
  id: reqString(r, 'id'),
  displayName: reqString(r, 'display_name'),
);

ExerciseOption exerciseOptionFromRow(Json r) {
  final String id = reqString(r, 'id');
  return ExerciseOption(
    id: id,
    name: reqString(r, 'name'),
    practiceId: optStringOrNull(r, 'practice_id'),
    isExample: optBool(r, 'is_example', false),
    materials: optStringList(r, 'materials'),
    locations: <String>[
      for (final String l in optStringList(r, 'locations'))
        if (kExerciseLocations.contains(l)) l,
    ],
    defaults: ExerciseDefaults(
      exerciseId: id,
      sets: optIntOrNull(r, 'default_sets'),
      reps: optIntOrNull(r, 'default_reps'),
      durationSec: optIntOrNull(r, 'default_duration_sec'),
      weightKg: optDoubleOrNull(r, 'default_weight_kg'),
      pauseSec: optIntOrNull(r, 'pause_sec'),
    ),
  );
}

PlanTemplateOption templateFromRow(Json r) {
  final Json payload = asJson(r['payload'], 'plan_templates.payload');
  // Unlesbare Vorlage früh erkennen (Liste der Phasen ist Pflicht).
  reqJsonList(payload, 'phases');
  return PlanTemplateOption(
    id: reqString(r, 'id'),
    name: reqString(r, 'name'),
    injuryLabel: optStringOrNull(r, 'injury_label'),
    practiceId: optStringOrNull(r, 'practice_id'),
    isExample: optBool(r, 'is_example', false),
    payload: payload,
  );
}

PhysioAppointment physioAppointmentFromRow(Json r) {
  final AppointmentAuthor? author = AppointmentAuthor.fromDb(
    reqString(r, 'created_by_role'),
  );
  if (author == null) unreadable('appointments.created_by_role: unbekannt');
  return PhysioAppointment(
    id: reqString(r, 'id'),
    startsAt: reqInstant(r, 'starts_at'),
    title: reqString(r, 'title'),
    author: author,
    createdBy: optStringOrNull(r, 'created_by'),
    treaterId: optStringOrNull(r, 'treater_id'),
    location: optStringOrNull(r, 'location'),
  );
}

/// Die eine Zeile einer `RETURNS TABLE`-Funktion. Angenommen (X2-L6, nicht
/// gegen echtes PostgREST geprüft): eine Liste mit genau einer Zeile oder die
/// Zeile selbst. Alles andere ist unlesbar.
Json singleRpcRow(Object? answer, String function) {
  if (answer is List) {
    if (answer.length != 1) unreadable('$function: genau eine Zeile erwartet');
    return asJson(answer.single, function);
  }
  return asJson(answer, function);
}

InvitationCode invitationFromRpc(Object? answer, String function) {
  final Json row = singleRpcRow(answer, function);
  return InvitationCode(
    code: reqString(row, 'code'),
    expiresAt: reqInstant(row, 'expires_at'),
  );
}

NewPatientResult newPatientFromRpc(Object? answer) {
  final Json row = singleRpcRow(answer, 'create_patient');
  return NewPatientResult(
    patientId: reqString(row, 'patient_id'),
    invitation: InvitationCode(
      code: reqString(row, 'code'),
      expiresAt: reqInstant(row, 'expires_at'),
    ),
  );
}

/// Ganzzahl einer `RETURNS integer`-Funktion: der Wert selbst, eine Liste
/// mit genau einem Wert oder eine Zeile mit dem Funktionsnamen als Schlüssel.
int intFromRpc(Object? answer, String function) {
  if (answer is int) return answer;
  if (answer is num && answer == answer.roundToDouble()) return answer.toInt();
  if (answer is List && answer.length == 1) {
    return intFromRpc(answer.single, function);
  }
  if (answer is Map && answer.length == 1 && answer[function] != null) {
    return intFromRpc(answer[function], function);
  }
  return unreadable('$function: Zahl erwartet');
}
