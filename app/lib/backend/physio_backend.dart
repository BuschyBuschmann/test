// Die eine Schnittstelle des Physio-Bereichs zum Backend (Plan F2-7, 2 unten).
// Ohne Supabase-Typen: die Umsetzung steht in `supabase_physio_backend.dart`,
// Tests und Szenarien nutzen `PhysioFakeBackend` (lib/dev). Der Physio-Bereich
// ist nur online (E6): kein Zwischenspeicher, keine Warteschlange.
//
// Fehler: [BackendFailure] (Netz, Server, abgelehnt; 401 als
// [FailureKind.auth]) und [NotPhysioException] (Anmeldung gelang, aber das
// Konto hat keine `physios`-Zeile; die Sitzung ist dann schon beendet).
// Meldungstexte und `toString` enthalten nie Nutzdaten (A14).
import 'dart:typed_data';

import '../logic/account.dart' show SessionRefresh;
import '../logic/backend_failure.dart';
import '../logic/clock.dart';
import '../logic/exercise_assignment.dart';
import '../logic/exercise_form.dart';
import '../logic/exercise_image.dart';
import '../logic/exercise_list.dart' hide kExerciseLocations;
import '../logic/framework.dart';
import '../logic/injury_history.dart';
import '../logic/json_support.dart';
import '../logic/new_injury_form.dart';
import '../logic/new_patient_form.dart';
import '../logic/note_form.dart';
import '../logic/pain_series.dart';
import '../logic/patient_board.dart';
import '../logic/physio_patient_list.dart';
import '../logic/plan_draft.dart' show ExerciseDefaults;

// ---------------------------------------------------------------------------
// Konto und Sitzung
// ---------------------------------------------------------------------------

/// Angemeldeter Physio: Zeile aus `physios` plus Praxisname und E-Mail des
/// Auth-Kontos.
class PhysioProfile {
  const PhysioProfile({
    required this.id,
    required this.displayName,
    required this.practiceId,
    required this.practiceName,
    this.email,
  });

  final String id;
  final String displayName;
  final String practiceId;
  final String practiceName;
  final String? email;

  @override
  String toString() => 'PhysioProfile($id)';
}

/// Die Anmeldung gelang, das Konto hat aber keinen Zugang zum Physio-Bereich
/// (keine `physios`-Zeile, z. B. eine anonyme Patientensitzung). Die
/// Umsetzung hat die Sitzung vor dem Werfen beendet (L6-A2).
class NotPhysioException implements Exception {
  const NotPhysioException();

  @override
  String toString() => 'NotPhysioException';
}

enum RestoreKind {
  /// Keine gespeicherte Sitzung.
  none,

  /// Gespeicherte Sitzung ist anonym (Patienten-App am selben Ursprung): wird
  /// nicht übernommen und nicht beendet (sie gehört dem Patienten, Risiko 6).
  anonymous,

  /// Gespeicherte Sitzung eines Physios.
  physio,

  /// Gespeicherte Sitzung eines Kontos ohne `physios`-Zeile: beendet.
  notPhysio,
}

class SessionRestore {
  const SessionRestore(this.kind, [this.profile]);

  static const SessionRestore none = SessionRestore(RestoreKind.none);

  final RestoreKind kind;

  /// Nur bei [RestoreKind.physio].
  final PhysioProfile? profile;
}

/// Ereignis der Sitzung von außen (nicht vom Physio ausgelöst).
enum PhysioAuthEvent {
  /// Die Sitzung ist weg (Erneuerung gescheitert, in einem anderen Fenster
  /// abgemeldet).
  signedOut,
}

/// Ein Physio der eigenen Praxis (Auswahl „Hauptphysio“).
class PracticePhysio {
  const PracticePhysio({required this.id, required this.displayName});

  final String id;
  final String displayName;
}

// ---------------------------------------------------------------------------
// Plan-Editor
// ---------------------------------------------------------------------------

/// Übung aus Katalog (`practiceId == null`) oder eigener Praxis, mit den
/// Vorgaben für neue Positionen (Spalten `default_*`, `pause_sec`).
class ExerciseOption {
  const ExerciseOption({
    required this.id,
    required this.name,
    required this.defaults,
    this.practiceId,
    this.isExample = false,
    this.materials = const <String>[],
    this.locations = const <String>[],
  });

  final String id;
  final String name;
  final String? practiceId;
  final bool isExample;
  final List<String> materials;
  final List<String> locations;
  final ExerciseDefaults defaults;

  bool get isCatalog => practiceId == null;
}

/// Plan-Vorlage (`plan_templates`): CuraOne-Beispiele (`practiceId == null`)
/// und eigene der Praxis.
class PlanTemplateOption {
  const PlanTemplateOption({
    required this.id,
    required this.name,
    required this.payload,
    this.injuryLabel,
    this.practiceId,
    this.isExample = false,
  });

  final String id;
  final String name;
  final String? injuryLabel;
  final String? practiceId;
  final bool isExample;

  /// `{"phases": [...]}` mit 0-basierten Indizes (Migration 05).
  final Json payload;

  bool get isCuraOneExample => practiceId == null;

  int get phaseCount => optJsonList(payload, 'phases').length;

  int get itemCount {
    int n = 0;
    for (final Json p in optJsonList(payload, 'phases')) {
      n += optJsonList(p, 'items').length;
    }
    return n;
  }
}

/// Alles, was der Plan-Editor zum Start braucht. Ohne aktive Verletzung oder
/// ohne Plan ist der Editor nur lesend (A12).
class PlanEditData {
  const PlanEditData({
    required this.patientId,
    required this.firstName,
    required this.exercises,
    this.lastName,
    this.injury,
    this.plan,
  });

  final String patientId;
  final String firstName;
  final String? lastName;
  final Injury? injury;
  final Plan? plan;

  /// Katalog und Praxis, nach Name.
  final List<ExerciseOption> exercises;

  bool get readOnly =>
      injury == null ||
      plan == null ||
      plan!.closed ||
      injury!.closedOn != null;
}

// ---------------------------------------------------------------------------
// Neuer Patient, Einladung
// ---------------------------------------------------------------------------

/// Code einer neuen Einladung (Klartext nur in der Antwort, nie gespeichert).
class InvitationCode {
  const InvitationCode({required this.code, required this.expiresAt});

  final String code;
  final DateTime expiresAt;

  @override
  String toString() => 'InvitationCode(…)';
}

class NewPatientResult {
  const NewPatientResult({required this.patientId, required this.invitation});

  final String patientId;
  final InvitationCode invitation;

  @override
  String toString() => 'NewPatientResult($patientId)';
}

// ---------------------------------------------------------------------------
// Patientenseite, Patientendaten
// ---------------------------------------------------------------------------

/// Kopf der Patientenseite: die Zeile der Sicht plus Bezugsdatum und Zahlen.
class PatientOverview {
  const PatientOverview({
    required this.row,
    this.referenceDate,
    this.phaseCount = 0,
    this.itemCount = 0,
    this.treaterCount = 0,
    this.appointmentCount = 0,
    this.historyCount = 0,
  });

  final PatientListRow row;

  /// Bezugsdatum der aktiven Verletzung („Woche N“).
  final LocalDay? referenceDate;
  final int phaseCount;
  final int itemCount;
  final int treaterCount;
  final int appointmentCount;
  final int historyCount;
}

/// Patientendaten ändern (Nachname, Verletzungsname, Bezugsdatum; Spalten-
/// Grants `patients(first_name, last_name)`, `injuries(label,
/// reference_date)`). Werte sind schon getrimmt; `lastName == null` löscht ihn.
class PatientDataChange {
  const PatientDataChange({
    required this.injuryId,
    required this.injuryLabel,
    required this.referenceDate,
    this.lastName,
  });

  final String? lastName;
  final String injuryId;
  final String injuryLabel;
  final LocalDay referenceDate;

  @override
  String toString() => 'PatientDataChange($injuryId)';
}

// ---------------------------------------------------------------------------
// Akte
// ---------------------------------------------------------------------------

/// Termin aus Sicht des Physios: mit Autor (`created_by`), damit nur eigene
/// Termine bearbeitbar sind (RLS, A10).
class PhysioAppointment {
  const PhysioAppointment({
    required this.id,
    required this.startsAt,
    required this.title,
    required this.author,
    this.createdBy,
    this.treaterId,
    this.location,
  });

  final String id;
  final DateTime startsAt;
  final String title;
  final AppointmentAuthor author;
  final String? createdBy;
  final String? treaterId;
  final String? location;

  /// Policy `appointments_update`: nur selbst angelegte Physio-Termine.
  bool isEditableBy(String physioId) =>
      author == AppointmentAuthor.physio && createdBy == physioId;

  PhysioAppointment withoutTreater() => PhysioAppointment(
    id: id,
    startsAt: startsAt,
    title: title,
    author: author,
    createdBy: createdBy,
    location: location,
  );
}

class PhysioRecord {
  const PhysioRecord({
    this.treaters = const <Treater>[],
    this.appointments = const <PhysioAppointment>[],
    this.history = const <HistoryEntry>[],
  });

  final List<Treater> treaters;
  final List<PhysioAppointment> appointments;
  final List<HistoryEntry> history;
}

/// Behandler schreiben (Client-ID, Werte getrimmt).
class TreaterInput {
  const TreaterInput({
    required this.id,
    required this.role,
    required this.name,
    this.phone,
    this.email,
    this.address,
    this.note,
  });

  final String id;
  final String role;
  final String name;
  final String? phone;
  final String? email;
  final String? address;
  final String? note;

  Json toValues() => <String, Object?>{
    'role': role,
    'name': name,
    'phone': phone,
    'email': email,
    'address': address,
    'note': note,
  };

  Treater toTreater() => Treater(
    id: id,
    role: role,
    name: name,
    phone: phone,
    email: email,
    address: address,
    note: note,
  );

  @override
  String toString() => 'TreaterInput($id)';
}

/// Termin schreiben; nur die Spalten mit UPDATE-Grant (Migration 03).
class AppointmentInput {
  const AppointmentInput({
    required this.id,
    required this.title,
    required this.startsAt,
    this.treaterId,
    this.location,
  });

  final String id;
  final String title;
  final DateTime startsAt;
  final String? treaterId;
  final String? location;

  Json toValues() => <String, Object?>{
    'treater_id': treaterId,
    'starts_at': startsAt.toUtc().toIso8601String(),
    'title': title,
    'location': location,
  };

  @override
  String toString() => 'AppointmentInput($id)';
}

/// Eintrag der Krankengeschichte schreiben.
class HistoryInput {
  const HistoryInput({
    required this.id,
    required this.kind,
    required this.title,
    this.occurredOn,
    this.note,
  });

  final String id;
  final String kind;
  final String title;
  final LocalDay? occurredOn;
  final String? note;

  Json toValues() => <String, Object?>{
    'kind': kind,
    'title': title,
    'occurred_on': occurredOn?.toString(),
    'note': note,
  };

  HistoryEntry toEntry() => HistoryEntry(
    id: id,
    kind: kind,
    title: title,
    occurredOn: occurredOn,
    note: note,
  );

  @override
  String toString() => 'HistoryInput($id)';
}

// ---------------------------------------------------------------------------
// Übersicht, Historie (Migration 11)
// ---------------------------------------------------------------------------

/// Schmerzverlauf und Notizen **einer** Verletzung (Detail der Historie).
/// Gesundheitsdaten und Notiztexte: nie in `toString`.
class InjuryDetail {
  const InjuryDetail({
    required this.injuryId,
    this.pain = const <PainPoint>[],
    this.notes = const <PracticeNote>[],
  });

  final String injuryId;

  /// Alle Check-up-Tage der Verletzung (aufsteigend nach Tag); den Zeitraum
  /// der Reihe wählt die Anzeige.
  final List<PainPoint> pain;

  /// Notizen der Verletzung, neueste zuerst.
  final List<PracticeNote> notes;

  @override
  String toString() => 'InjuryDetail($injuryId)';
}

// ---------------------------------------------------------------------------
// Übungen, Baukasten, Zuweisung (Migration 12, Plan F2-9, 2)
// ---------------------------------------------------------------------------

/// Fehler eines Patienten bei `assign_exercise` (DETAIL der Antwort: JSON-Liste
/// `[{"patient_id": …, "code": …}]`). Der Code ist einer von `plan_closed`,
/// `no_phase`, `foreign_id`, `invalid_release`, `invalid_value`.
class AssignPatientError {
  const AssignPatientError(this.patientId, this.code);

  final String patientId;
  final String code;

  @override
  bool operator ==(Object other) =>
      other is AssignPatientError &&
      other.patientId == patientId &&
      other.code == code;

  @override
  int get hashCode => Object.hash(patientId, code);

  @override
  String toString() => 'AssignPatientError($patientId, $code)';
}

/// `assign_exercise` hat alles abgelehnt (alles oder nichts); [patientErrors]
/// nennt je fehlerhaftem Patienten den Grund. [message] ist nur der Code des
/// ersten Fehlers (nie die Liste, damit die Fehlerabbildung ihn eindeutig
/// liest). Ohne Liste (z. B. `foreign_id` für die Übung, `not_allowed`) ist
/// [patientErrors] leer.
class AssignFailure extends BackendFailure {
  const AssignFailure(
    super.kind, {
    super.sqlState,
    super.httpStatus,
    super.message,
    this.patientErrors = const <AssignPatientError>[],
  });

  final List<AssignPatientError> patientErrors;
}

// ---------------------------------------------------------------------------
// Schnittstelle
// ---------------------------------------------------------------------------

abstract class PhysioBackend {
  /// Prüft eine gespeicherte Sitzung beim Start (Rollenprüfung wie bei
  /// [signIn]; eine anonyme Sitzung wird weder übernommen noch beendet).
  Future<SessionRestore> restoreSession();

  /// E-Mail und Passwort, danach **Rollenprüfung**: ohne `physios`-Zeile
  /// wird die Sitzung beendet und [NotPhysioException] geworfen. Scheitert
  /// die Rollenprüfung selbst (Netz), wird die Sitzung ebenfalls beendet und
  /// der Fehler weitergereicht (nie ungeprüft angemeldet).
  Future<PhysioProfile> signIn(String email, String password);

  /// Meldet lokal ab; wirft nicht (offline gelingt es lokal).
  Future<void> signOut();

  /// Erneuert die Sitzung nach einem 401.
  Future<SessionRefresh> refreshSession();

  /// Gibt es (noch) eine Sitzung? Prüft nur lokal, ohne Netz.
  bool get hasSession;

  /// Ereignisse von außen (Sitzung weg).
  Stream<PhysioAuthEvent> get authEvents;

  /// Alle Patienten der Praxis (`v_patient_list`).
  Future<List<PatientListRow>> loadPatientList();

  /// Physios der eigenen Praxis, nach Name.
  Future<List<PracticePhysio>> loadPracticePhysios();

  /// Kopf der Patientenseite; `null`, wenn der Patient nicht (mehr) zur
  /// Praxis gehört.
  Future<PatientOverview?> loadPatient(String patientId);

  /// Plan samt Version, Verletzung und Übungen; `null` wie [loadPatient].
  Future<PlanEditData?> loadPlanForEdit(String patientId);

  /// Vorlagen: CuraOne-Beispiele und eigene der Praxis.
  Future<List<PlanTemplateOption>> loadTemplates();

  /// `save_plan`; liefert die neue Version.
  Future<int> savePlan(String patientId, int expectedVersion, Json payload);

  /// `create_patient`; idempotent über `request.id`.
  Future<NewPatientResult> createPatient(NewPatientRequest request);

  /// `regenerate_invitation`.
  Future<InvitationCode> regenerateInvitation(String patientId);

  /// `set_main_physio`.
  Future<void> setMainPhysio(String patientId, String physioId);

  /// Patientendaten (direkt unter RLS).
  Future<void> updatePatientData(String patientId, PatientDataChange change);

  /// Akte des Patienten.
  Future<PhysioRecord> loadRecord(String patientId);

  /// Anlegen oder Ändern mit Client-ID (doppelte ID = schon angelegt).
  Future<void> saveTreater(String patientId, TreaterInput input);
  Future<void> deleteTreater(String id);
  Future<void> saveAppointment(String patientId, AppointmentInput input);
  Future<void> deleteAppointment(String id);
  Future<void> saveHistoryEntry(String patientId, HistoryInput input);
  Future<void> deleteHistoryEntry(String id);

  // -------------------------------------------------------------------------
  // Übersicht (Sichten und RPCs aus Migration 11, Plan F2-8, 1.6)
  // -------------------------------------------------------------------------
  //
  // Alle Lesewege filtern nach `patientId` (und, wo es um die aktive Verletzung
  // geht, nach `injuryId`); Spalten einzeln. Ein Patient außerhalb der Praxis
  // liefert wie bei RLS leere Ergebnisse. „Heute“ kennt das Backend nicht: die
  // Fenster (`from`) setzt der Aufrufer mit seiner Uhr (R2-23).

  /// Kachel 2: jüngster Tages-Check-up der aktiven Verletzung und Zahl
  /// ungesehener Meldungen (`v_wellbeing_overview`). Ohne Zeile ein leerer
  /// [WellbeingSnapshot].
  Future<WellbeingSnapshot> loadWellbeing(String patientId);

  /// Kachel 2, Detail: alle Meldungen über alle Verletzungen, gruppiert
  /// (`v_warning_messages`), unsortiert (Reihenfolge: `orderWarningNotices`).
  Future<List<WarningNotice>> loadWarningNotices(String patientId);

  /// Kacheln 2 (Verlauf) und 3: Tages-Check-ups der Verletzung ab [from],
  /// aufsteigend nach Tag (`v_pain_trend`).
  Future<List<CheckupDay>> loadPainTrend(
    String patientId,
    String injuryId,
    LocalDay from,
  );

  /// Kachel 4: Zählung seit dem letzten Termin (`v_training_since_last_
  /// appointment`); `null` ohne aktive Verletzung.
  Future<TrainingSince?> loadTrainingSince(String patientId);

  /// Kachel 4, Detail: Trainingstage der Verletzung ab [from]
  /// (`v_training_days`), aufsteigend nach Tag.
  Future<List<TrainingDay>> loadTrainingDays(
    String patientId,
    String injuryId,
    LocalDay from,
  );

  /// Kachel 5: **Tageszeilen** der Bewertungen ab [from] (`v_exercise_
  /// feedback`); Fenster und Zusammenfassen: `exerciseFeedbackOfDays`.
  Future<List<ExerciseFeedback>> loadExerciseFeedback(
    String patientId,
    String injuryId,
    LocalDay from,
  );

  /// Kachel 6: Plan und Phasen der Verletzung samt Zahl der Übungen je Phase
  /// (eine Zeile von `v_injury_history`); `null`, wenn es sie nicht gibt.
  Future<InjuryRecord?> loadPlanPhases(String patientId, String injuryId);

  /// Kachel 7: Fragen aller Verletzungen (`v_patient_questions`), älteste
  /// zuerst.
  Future<List<PracticeQuestion>> loadQuestions(String patientId);

  /// Kachel 8: Notizen aller Verletzungen (`v_practice_notes`), neueste zuerst.
  Future<List<PracticeNote>> loadNotes(String patientId);

  /// Historie: alle Verletzungen (`v_injury_history`), unsortiert (Reihenfolge:
  /// `sortInjuries`).
  Future<List<InjuryRecord>> loadInjuryHistory(String patientId);

  /// Historie, Detail: Schmerzverlauf und Notizen einer Verletzung.
  Future<InjuryDetail> loadInjuryDetail(String patientId, String injuryId);

  /// `mark_warnings_seen`: nur die übergebenen (angezeigten) Zeichen dieses
  /// Patienten.
  Future<void> markWarningsSeen(String patientId, List<String> signIds);

  /// `mark_question_discussed`; gleicher Zustand erneut ist Erfolg.
  Future<void> setQuestionDiscussed(String questionId, bool discussed);

  /// Notiz anlegen (direkt unter RLS, Client-ID). Eine doppelte ID (`23505`,
  /// Wiederholung nach verlorener Antwort) gilt als Erfolg.
  Future<void> addNote(String patientId, NoteRequest request);

  /// `start_new_injury`; idempotent über `request.id` (gleicher Patient =
  /// Erfolg ohne Wirkung). Fehler: `conflict`, `idempotency_mismatch`,
  /// `invalid_local_day`, `foreign_template`, `injury_or_template_required`.
  Future<void> startNewInjury(NewInjuryRequest request);

  // -------------------------------------------------------------------------
  // Übungen und Baukasten (Migration 12, Plan F2-9, 2 „F2-9b2“)
  // -------------------------------------------------------------------------
  //
  // Katalog und Praxis in einer Liste (ohne Beschreibung). Alle Fehler über
  // [BackendFailure]. Bilddateien (Storage) gehören nicht hierher (F2-9c1);
  // hier nur die Zeilen von `exercise_images`.

  /// Alle sichtbaren Übungen mit Bildzeilen, ohne Beschreibung; liest die
  /// Gesamtzahl mit und lädt seitenweise nach, nie still gekürzt.
  Future<List<ExerciseRecord>> loadExercises();

  /// Eine Übung vollständig (mit Beschreibung, `updatedAt` als Text und
  /// Bildzeilen); `null`, wenn es sie nicht gibt oder sie nicht sichtbar ist.
  Future<ExerciseRecord?> loadExercise(String id);

  /// Legt die Übung an (direktes `INSERT` mit Client-ID, nur freigegebene
  /// Spalten, nie `is_example`). `23505` nach verlorener Antwort: nachlesen;
  /// bei gleichem Inhalt gilt es als Erfolg, sonst `conflict`. Liefert die
  /// gespeicherte Übung (mit `updatedAt`).
  Future<ExerciseRecord> createExercise(ExerciseForm form, String practiceId);

  /// Ändert die Übung nur, wenn `updated_at` noch [expectedUpdatedAt] (Text) ist.
  /// Trifft es keine Zeile: nachlesen; gleicher Inhalt = Erfolg (verlorene
  /// Antwort), sonst `conflict`. Liefert die gespeicherte Übung.
  Future<ExerciseRecord> updateExercise(
    ExerciseForm form,
    String expectedUpdatedAt,
  );

  /// Patienten der Praxis mit aktuellem Plan, Phasen, aktueller Phase und der
  /// Angabe, ob [exerciseId] schon im Plan steht (alle Statuswerte, die
  /// Anzeige blendet „Zugang gelöscht“ aus).
  Future<List<AssignTarget>> loadAssignTargets(String exerciseId);

  /// `assign_exercise`: alles oder nichts. Bei Ablehnung mit Liste wirft sie
  /// [AssignFailure]. Eine Wiederholung mit denselben `item_id`s legt nichts
  /// doppelt an.
  Future<void> assignExercise(AssignRequest request);

  /// Bildzeile anlegen (die Datei liegt schon im Speicher). Pfad und Ersteller
  /// setzt der Server. `23505` bei gleicher Zeile = Erfolg.
  Future<void> addExerciseImage(String exerciseId, ExerciseImageInfo image);

  /// Lage, Reihenfolge und Beschreibung einer Bildzeile ändern.
  Future<void> updateExerciseImage(ExerciseImageInfo image);

  /// Bildzeile löschen (idempotent). Die Datei löscht der Aufrufer danach
  /// ([removeExerciseImageFile]). `false`, wenn es keine Zeile mehr gab (ein
  /// Kollege war schneller): die App lädt dann neu.
  Future<bool> removeExerciseImage(String imageId);

  /// `replace_exercise_image` (Plan 1.3a): tauscht die Zeile [oldId] gegen die
  /// neue [newId] in einer Transaktion (auch bei vier Bildern). `kind`,
  /// `position` und `altText` `null` übernehmen den Wert der alten Zeile;
  /// `altText == ''` löscht die Beschreibung. Liefert den `storage_path` der
  /// **alten** Datei; die löscht der Aufrufer danach. Eine Wiederholung nach
  /// verlorener Antwort endet mit Erfolg ohne Wirkung (die Werte der
  /// Wiederholung werden dann ignoriert). `23505 id_in_use` ist ein Fehler.
  Future<String> replaceExerciseImage({
    required String oldId,
    required String newId,
    ImageKind? kind,
    int? position,
    String? altText,
  });

  // -------------------------------------------------------------------------
  // Dateien der Bilder (Storage, Bucket `exercise-images`; Plan 4)
  // -------------------------------------------------------------------------
  //
  // Pfade `<Praxis>/<Übung>/<Bild>.jpg` ([exerciseImagePath]). Fehler als
  // [BackendFailure] mit festem Schlüssel (`storage_too_large`,
  // `storage_type`, `not_allowed`, `storage_not_found`, `storage_exists`,
  // `storage_error`), nie mit Pfad im Text.

  /// Lädt die Datei hoch (`image/jpeg`, ohne Upsert). Gibt es sie schon:
  /// `storage_exists` (409).
  Future<void> uploadExerciseImageFile(String path, Uint8List bytes);

  /// Löscht eine Datei; eine fehlende gilt als gelöscht.
  Future<void> removeExerciseImageFile(String path);

  /// Lädt die Bytes einer Datei (Vorschau im Baukasten).
  Future<Uint8List> downloadExerciseImageFile(String path);

  /// Dateien im Ordner (`<Praxis>/<Übung>`), mit Anlegezeit.
  Future<List<StoredImageFile>> listExerciseImageFiles(String folder);
}
