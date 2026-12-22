// Formular „Neue Verletzung“ (F2-8, PB-7, Brief 7, 6): Pflichtangabe, Unicode-
// Trim und die ID für `start_new_injury`. Der Server vergleicht eine
// wiederholte ID nur nach dem Patienten (gleicher Patient = Erfolg ohne
// Wirkung); die App erzeugt bei geänderten Eingaben nach einem Sendeversuch
// eine neue ID (wie „Neuer Patient“). `expectedInjuryId` ist die Verletzung,
// die der Physio beim Öffnen als aktiv sah (Konfliktprüfung am Server). Uhr
// nur als Parameter. Reine Dart-Logik.
import 'dart:convert';

import 'clock.dart';
import 'ids.dart';
import 'text_trim.dart';

enum NewInjuryIssue {
  /// Weder Verletzung noch Vorlage.
  injuryOrTemplateRequired,
}

/// Parameter für `start_new_injury` (ohne Nutzdaten in `toString`).
class NewInjuryRequest {
  const NewInjuryRequest({
    required this.patientId,
    required this.id,
    required this.localDay,
    this.expectedInjuryId,
    this.label,
    this.templateId,
    this.referenceDate,
  });

  final String patientId;

  /// Anlege-ID (`p_id`).
  final String id;

  /// Als aktiv gesehene Verletzung; `null` bei Patient ohne aktive Verletzung.
  final String? expectedInjuryId;
  final String? label;
  final String? templateId;

  /// Prüfwert „Tag“ des Geräts (`p_local_day`).
  final LocalDay localDay;
  final LocalDay? referenceDate;

  Map<String, Object?> toRpcParams() => <String, Object?>{
    'p_patient_id': patientId,
    'p_id': id,
    'p_expected_injury_id': expectedInjuryId,
    'p_label': label,
    'p_template_id': templateId,
    'p_local_day': localDay.toString(),
    'p_reference_date': referenceDate?.toString(),
  };

  @override
  String toString() => 'NewInjuryRequest($id)';
}

class NewInjuryPreparation {
  const NewInjuryPreparation({
    required this.form,
    this.request,
    this.issues = const <NewInjuryIssue>[],
  });

  final NewInjuryForm form;

  /// `null`, wenn [issues] nicht leer ist.
  final NewInjuryRequest? request;
  final List<NewInjuryIssue> issues;

  bool get isValid => request != null;
}

class NewInjuryForm {
  const NewInjuryForm._({
    required this.patientId,
    required this.expectedInjuryId,
    required this.startId,
    this.label = '',
    this.templateId,
    this.referenceDate,
    this.boundFingerprint,
  });

  /// Leeres Formular für [patientId]; [expectedInjuryId] ist die beim Öffnen
  /// aktive Verletzung.
  factory NewInjuryForm.initial({
    required String patientId,
    String? expectedInjuryId,
    String Function()? newId,
  }) => NewInjuryForm._(
    patientId: patientId,
    expectedInjuryId: expectedInjuryId,
    startId: (newId ?? newUuid)(),
  );

  final String patientId;
  final String? expectedInjuryId;

  /// ID, die der nächste Sendeversuch trägt.
  final String startId;

  /// Eingabe wie getippt (nicht getrimmt).
  final String label;
  final String? templateId;

  /// Datum der Verletzung oder OP; `null` = heute (der Server nimmt dann den
  /// Tag des Geräts).
  final LocalDay? referenceDate;

  /// Fingerabdruck des letzten Sendeversuchs, an den [startId] gebunden ist.
  final String? boundFingerprint;

  String? get _label => trimmedOrNull(label);

  /// Fingerabdruck der normalisierten Eingaben.
  String get fingerprint => jsonEncode(<Object?>[
    _label,
    templateId,
    referenceDate?.toString(),
    expectedInjuryId,
  ]);

  bool get wasSubmitted => boundFingerprint != null;

  /// Es gibt Eingaben, die beim Schließen verworfen würden.
  bool get isDirty =>
      _label != null || templateId != null || referenceDate != null;

  List<NewInjuryIssue> get issues => <NewInjuryIssue>[
    if (_label == null && templateId == null)
      NewInjuryIssue.injuryOrTemplateRequired,
  ];

  bool get isValid => issues.isEmpty;

  /// Ändert Eingaben; für [templateId] und [referenceDate] setzt
  /// `clearTemplate`/`clearReferenceDate` auf „keine“. Ändert sich nach einem
  /// Sendeversuch der Fingerabdruck, bekommt das Formular eine neue ID.
  NewInjuryForm copyWith({
    String? label,
    String? templateId,
    bool clearTemplate = false,
    LocalDay? referenceDate,
    bool clearReferenceDate = false,
    String Function()? newId,
  }) {
    final NewInjuryForm changed = NewInjuryForm._(
      patientId: patientId,
      expectedInjuryId: expectedInjuryId,
      startId: startId,
      label: label ?? this.label,
      templateId: clearTemplate ? null : (templateId ?? this.templateId),
      referenceDate: clearReferenceDate
          ? null
          : (referenceDate ?? this.referenceDate),
      boundFingerprint: boundFingerprint,
    );
    final String? bound = boundFingerprint;
    if (bound != null && changed.fingerprint != bound) {
      return NewInjuryForm._(
        patientId: patientId,
        expectedInjuryId: expectedInjuryId,
        startId: (newId ?? newUuid)(),
        label: changed.label,
        templateId: changed.templateId,
        referenceDate: changed.referenceDate,
      );
    }
    return changed;
  }

  /// Bereitet den Aufruf vor und bindet die ID an den Fingerabdruck. Der Tag
  /// kommt aus [clock].
  NewInjuryPreparation prepare(Clock clock) {
    final List<NewInjuryIssue> found = issues;
    if (found.isNotEmpty) {
      return NewInjuryPreparation(form: this, issues: found);
    }
    return NewInjuryPreparation(
      form: NewInjuryForm._(
        patientId: patientId,
        expectedInjuryId: expectedInjuryId,
        startId: startId,
        label: label,
        templateId: templateId,
        referenceDate: referenceDate,
        boundFingerprint: fingerprint,
      ),
      request: NewInjuryRequest(
        patientId: patientId,
        id: startId,
        expectedInjuryId: expectedInjuryId,
        label: _label,
        templateId: templateId,
        localDay: LocalDay.from(clock()),
        referenceDate: referenceDate,
      ),
    );
  }

  @override
  String toString() => 'NewInjuryForm($startId)';
}
