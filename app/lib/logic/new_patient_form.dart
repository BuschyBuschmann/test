// Formular „Neuer Patient“ (Plan F2-7, PB-E, 6.6 Schritt 2): Pflichtfelder,
// Unicode-Trim und die Anlege-ID für `create_patient`. Der Server macht den
// Aufruf über `p_id` idempotent und vergleicht die Eingaben über einen
// Fingerabdruck (Vorname, Nachname, Verletzung, Vorlage, Bezugsdatum; der Tag
// zählt nicht). Dieselbe Regel hier: Wiederholung mit gleichem Fingerabdruck
// behält die ID (die Antwort ging nur verloren), geänderte Eingaben nach einem
// Sendeversuch bekommen eine neue ID (sonst `idempotency_mismatch`). Uhr nur
// als Parameter. Reine Dart-Logik.
import 'dart:convert';

import 'clock.dart';
import 'ids.dart';
import 'text_trim.dart';

enum NewPatientIssue {
  /// Vorname leer (auch nur Leerraum).
  firstNameRequired,

  /// Weder Verletzung noch Vorlage.
  injuryOrTemplateRequired,
}

/// Parameter für `create_patient` (ohne Nutzdaten in `toString`).
class NewPatientRequest {
  const NewPatientRequest({
    required this.id,
    required this.firstName,
    required this.localDay,
    this.lastName,
    this.injuryLabel,
    this.templateId,
    this.referenceDate,
  });

  /// Anlege-ID (`p_id`).
  final String id;
  final String firstName;
  final String? lastName;
  final String? injuryLabel;
  final String? templateId;

  /// Prüfwert „Tag“ des Geräts (`p_local_day`).
  final LocalDay localDay;
  final LocalDay? referenceDate;

  /// Parameter wie `create_patient` sie erwartet.
  Map<String, Object?> toRpcParams() => <String, Object?>{
    'p_id': id,
    'p_first_name': firstName,
    'p_injury_label': injuryLabel,
    'p_template_id': templateId,
    'p_local_day': localDay.toString(),
    'p_last_name': lastName,
    'p_reference_date': referenceDate?.toString(),
  };

  @override
  String toString() => 'NewPatientRequest($id)';
}

/// Ergebnis von [NewPatientForm.prepare].
class NewPatientPreparation {
  const NewPatientPreparation({
    required this.form,
    this.request,
    this.issues = const <NewPatientIssue>[],
  });

  /// Formular nach dem Versuch (bei Erfolg an die ID gebunden).
  final NewPatientForm form;

  /// `null`, wenn [issues] nicht leer ist.
  final NewPatientRequest? request;
  final List<NewPatientIssue> issues;

  bool get isValid => request != null;
}

class NewPatientForm {
  const NewPatientForm._({
    required this.createId,
    this.firstName = '',
    this.lastName = '',
    this.injuryLabel = '',
    this.templateId,
    this.referenceDate,
    this.boundFingerprint,
  });

  /// Leeres Formular mit frischer Anlege-ID.
  factory NewPatientForm.initial({String Function()? newId}) =>
      NewPatientForm._(createId: (newId ?? newUuid)());

  /// Eingabe wie getippt (nicht getrimmt).
  final String firstName;
  final String lastName;
  final String injuryLabel;
  final String? templateId;
  final LocalDay? referenceDate;

  /// ID, die der nächste Sendeversuch trägt.
  final String createId;

  /// Fingerabdruck des letzten Sendeversuchs, an den [createId] gebunden ist.
  final String? boundFingerprint;

  String? get _first => trimmedOrNull(firstName);
  String? get _last => trimmedOrNull(lastName);
  String? get _label => trimmedOrNull(injuryLabel);

  /// Fingerabdruck der normalisierten Eingaben (wie die Serverprüfung; `local_day`
  /// gehört nicht dazu).
  String get fingerprint => jsonEncode(<Object?>[
    _first,
    _last,
    _label,
    templateId,
    referenceDate?.toString(),
  ]);

  /// Ein Sendeversuch war schon an [createId] gebunden.
  bool get wasSubmitted => boundFingerprint != null;

  List<NewPatientIssue> get issues => <NewPatientIssue>[
    if (_first == null) NewPatientIssue.firstNameRequired,
    if (_label == null && templateId == null)
      NewPatientIssue.injuryOrTemplateRequired,
  ];

  bool get isValid => issues.isEmpty;

  /// Ändert Eingaben. Ein genannter Parameter ersetzt den Wert; für
  /// [templateId] und [referenceDate] setzt `clearTemplate`/`clearReferenceDate`
  /// auf „keine“. Ändert sich nach einem Sendeversuch der Fingerabdruck,
  /// bekommt das Formular eine neue ID; bei gleichem Fingerabdruck bleibt sie.
  NewPatientForm copyWith({
    String? firstName,
    String? lastName,
    String? injuryLabel,
    String? templateId,
    bool clearTemplate = false,
    LocalDay? referenceDate,
    bool clearReferenceDate = false,
    String Function()? newId,
  }) {
    final NewPatientForm changed = NewPatientForm._(
      createId: createId,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      injuryLabel: injuryLabel ?? this.injuryLabel,
      templateId: clearTemplate ? null : (templateId ?? this.templateId),
      referenceDate: clearReferenceDate
          ? null
          : (referenceDate ?? this.referenceDate),
      boundFingerprint: boundFingerprint,
    );
    final String? bound = boundFingerprint;
    if (bound != null && changed.fingerprint != bound) {
      return NewPatientForm._(
        createId: (newId ?? newUuid)(),
        firstName: changed.firstName,
        lastName: changed.lastName,
        injuryLabel: changed.injuryLabel,
        templateId: changed.templateId,
        referenceDate: changed.referenceDate,
      );
    }
    return changed;
  }

  /// Bereitet den Aufruf vor: prüft die Pflichtfelder und bindet die ID an den
  /// aktuellen Fingerabdruck. Der Tag kommt aus [clock].
  NewPatientPreparation prepare(Clock clock) {
    final List<NewPatientIssue> found = issues;
    if (found.isNotEmpty) {
      return NewPatientPreparation(form: this, issues: found);
    }
    final NewPatientForm bound = NewPatientForm._(
      createId: createId,
      firstName: firstName,
      lastName: lastName,
      injuryLabel: injuryLabel,
      templateId: templateId,
      referenceDate: referenceDate,
      boundFingerprint: fingerprint,
    );
    return NewPatientPreparation(
      form: bound,
      request: NewPatientRequest(
        id: createId,
        firstName: _first!,
        lastName: _last,
        injuryLabel: _label,
        templateId: templateId,
        localDay: LocalDay.from(clock()),
        referenceDate: referenceDate,
      ),
    );
  }
}
