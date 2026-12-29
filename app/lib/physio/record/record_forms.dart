// Formulare der Akte-Pflege (Ergänzung 6, 10; F2-7d2): Behandler, Termin und
// Eintrag der Krankengeschichte als Inhalt eines `FormPanel` (Sheet am Handy,
// Seitenpanel ab 840 dp). Je Formular ein Modell ([RecordFormModel]): es hält
// Eingaben, Zustand (Speichern, Löschen, Fehler) und meldet ungespeicherte
// Eingaben dem `PhysioUnsavedGuard`. Den Inhalt zeigt [RecordFormBody], den
// festen Knopf „Speichern“ [RecordFormFooter].
//
// - Prüfung beim Senden (Speichern bleibt aktiv, Brief 10.5); Unicode-Trim und
//   Pflichtfelder entscheidet der `RecordController`.
// - Ein zweiter Tipp während des Speicherns bleibt wirkungslos (Modell und
//   Controller haben je ein Tor).
// - Schließen mit Eingaben fragt „Änderungen verwerfen?“.
// - Löschen fragt in einem Dialog, „Abbrechen“ hat den Anfangsfokus.
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart'
    show TextCapitalization, TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show PhysioAppointment;

import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart' show LocalDay;
import '../../logic/framework.dart' show HistoryEntry, Treater;
import '../../logic/physio_error_kind.dart';
import '../../logic/text_trim.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/choice_row.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_dialog.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/info_chip.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/settings_row.dart';
import '../../ui/routes/cura_date_picker.dart';
import '../../ui/routes/cura_dialog_route.dart';
import '../../ui/routes/cura_time_picker.dart';
import '../../ui/routes/route_focus.dart';
import '../shell/physio_chrome.dart';
import '../state/record_controller.dart';

/// Was ein Formular dem Aufrufer zurückgibt (`null` = ohne Speichern zu).
enum RecordFormOutcome { saved, deleted }

// ---------------------------------------------------------------------------
// Modell
// ---------------------------------------------------------------------------

abstract class RecordFormModel extends ChangeNotifier {
  RecordFormModel(this.controller, PhysioUnsavedGuard? guard) : _guard = guard {
    _guard?.register(_isDirty, message: SP.discardFormBody, isBusy: () => busy);
  }

  final RecordController controller;
  final PhysioUnsavedGuard? _guard;
  bool _isDirty() => !_closed && dirty;

  bool _closed = false;
  bool _disposed = false;

  /// Speichern oder Löschen läuft.
  bool busy = false;
  bool deleting = false;

  /// Fehler des letzten Schreibens (Eingaben bleiben).
  PhysioErrorKind? failure;
  bool failureWasDelete = false;
  Set<RecordIssue> issues = <RecordIssue>{};

  final FocusNode deleteNode = FocusNode(debugLabel: 'Akte löschen');

  /// `null` = neuer Eintrag.
  String? get existingId;
  bool get isEdit => existingId != null;

  /// Unterscheiden sich die Eingaben vom Stand beim Öffnen?
  bool get dirty;

  Future<RecordWrite> performSave();
  Future<RecordWrite> performDelete();

  /// Ist die Pflicht für [issue] inzwischen erfüllt (Hinweis weicht)?
  bool satisfied(RecordIssue issue);

  /// Fokusziele in der Reihenfolge der Felder.
  List<(RecordIssue, FocusNode)> get focusOrder;

  String get deleteLabel;
  String get deleteTitle;
  String get deleteBody;

  List<Widget> fields(BuildContext context);

  /// Ab jetzt zählt nichts mehr als ungespeichert (gespeichert oder verworfen).
  void markClosed() => _closed = true;

  void changed() {
    if (_disposed) return;
    if (issues.isNotEmpty) {
      issues = <RecordIssue>{
        for (final RecordIssue i in issues)
          if (!satisfied(i)) i,
      };
    }
    notifyListeners();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<RecordFormOutcome?> save() async {
    if (busy) return null;
    busy = true;
    deleting = false;
    failure = null;
    _notify();
    final RecordWrite r = await performSave();
    busy = false;
    if (r.busy) {
      _notify();
      return null;
    }
    if (r.issues.isNotEmpty) {
      issues = r.issues.toSet();
      _notify();
      _focusFirstIssue();
      return null;
    }
    if (r.error != null) {
      failure = r.error;
      failureWasDelete = false;
      _notify();
      return null;
    }
    issues = <RecordIssue>{};
    _closed = true;
    _notify();
    return RecordFormOutcome.saved;
  }

  Future<RecordFormOutcome?> remove() async {
    if (busy || !isEdit) return null;
    busy = true;
    deleting = true;
    failure = null;
    _notify();
    final RecordWrite r = await performDelete();
    busy = false;
    deleting = false;
    if (r.busy) {
      _notify();
      return null;
    }
    if (r.error != null) {
      failure = r.error;
      failureWasDelete = true;
      _notify();
      return null;
    }
    _closed = true;
    _notify();
    return RecordFormOutcome.deleted;
  }

  void _focusFirstIssue() {
    for (final (RecordIssue issue, FocusNode node) in focusOrder) {
      if (issues.contains(issue)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_disposed && node.canRequestFocus) node.requestFocus();
        });
        return;
      }
    }
  }

  /// Controller der Textfelder; Änderungen melden sich beim Modell.
  void watch(Iterable<TextEditingController> all) {
    for (final TextEditingController c in all) {
      c.addListener(changed);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _guard?.unregister(_isDirty);
    deleteNode.dispose();
    super.dispose();
  }
}

TextEditingController _text(String? initial) =>
    TextEditingController(text: initial ?? '');

/// Eine Zeile Kontakt oder Notiz; mehrzeilig wächst das Feld.
const int _multiStart = 2;
const int _multiGrow = 6;

// ---------------------------------------------------------------------------
// Behandler
// ---------------------------------------------------------------------------

class TreaterFormModel extends RecordFormModel {
  TreaterFormModel(super.controller, super.guard, {Treater? existing})
    : _existing = existing,
      role = _text(existing?.role),
      name = _text(existing?.name),
      phone = _text(existing?.phone),
      email = _text(existing?.email),
      address = _text(existing?.address),
      note = _text(existing?.note),
      _initial = <String>[
        existing?.role ?? '',
        existing?.name ?? '',
        existing?.phone ?? '',
        existing?.email ?? '',
        existing?.address ?? '',
        existing?.note ?? '',
      ] {
    watch(_all);
  }

  final Treater? _existing;
  final List<String> _initial;
  final TextEditingController role;
  final TextEditingController name;
  final TextEditingController phone;
  final TextEditingController email;
  final TextEditingController address;
  final TextEditingController note;
  final FocusNode roleNode = FocusNode(debugLabel: 'Behandler Rolle');
  final FocusNode nameNode = FocusNode(debugLabel: 'Behandler Name');

  List<TextEditingController> get _all => <TextEditingController>[
    role,
    name,
    phone,
    email,
    address,
    note,
  ];

  @override
  String? get existingId => _existing?.id;

  @override
  bool get dirty {
    final List<TextEditingController> all = _all;
    for (int i = 0; i < all.length; i++) {
      if (all[i].text != _initial[i]) return true;
    }
    return false;
  }

  @override
  bool satisfied(RecordIssue issue) => switch (issue) {
    RecordIssue.roleRequired => !isBlankText(role.text),
    RecordIssue.nameRequired => !isBlankText(name.text),
    _ => false,
  };

  @override
  List<(RecordIssue, FocusNode)> get focusOrder => <(RecordIssue, FocusNode)>[
    (RecordIssue.roleRequired, roleNode),
    (RecordIssue.nameRequired, nameNode),
  ];

  @override
  Future<RecordWrite> performSave() => controller.saveTreater(
    TreaterFields(
      id: existingId,
      role: role.text,
      name: name.text,
      phone: phone.text,
      email: email.text,
      address: address.text,
      note: note.text,
    ),
  );

  @override
  Future<RecordWrite> performDelete() => controller.deleteTreater(existingId!);

  @override
  String get deleteLabel => SP.deleteTreater;
  @override
  String get deleteTitle => SP.deleteTreaterTitle;
  @override
  String get deleteBody => SP.deleteTreaterBody;

  @override
  List<Widget> fields(BuildContext context) => <Widget>[
    CuraTextField(
      label: SP.recRole,
      controller: role,
      focusNode: roleNode,
      readOnly: busy,
      textInputAction: TextInputAction.next,
    ),
    if (issues.contains(RecordIssue.roleRequired))
      const FieldHint(text: SP.treaterRoleRequired),
    const SizedBox(height: CuraSpace.s2),
    _Suggestions(
      labels: const <String>[
        SP.roleSuggestionPhysio,
        SP.roleSuggestionDoctor,
        SP.roleSuggestionOrtho,
      ],
      target: role,
      enabled: !busy,
    ),
    const SizedBox(height: CuraSpace.s3),
    CuraTextField(
      label: SP.recName,
      controller: name,
      focusNode: nameNode,
      readOnly: busy,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
    ),
    if (issues.contains(RecordIssue.nameRequired))
      const FieldHint(text: SP.treaterNameRequired),
    const SizedBox(height: CuraSpace.s3),
    CuraTextField(
      label: SP.recPhone,
      controller: phone,
      readOnly: busy,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.next,
    ),
    const SizedBox(height: CuraSpace.s3),
    CuraTextField(
      label: SP.recEmail,
      controller: email,
      readOnly: busy,
      keyboardType: TextInputType.emailAddress,
      textCapitalization: TextCapitalization.none,
      textInputAction: TextInputAction.next,
    ),
    const SizedBox(height: CuraSpace.s3),
    CuraTextField(
      label: SP.recAddress,
      controller: address,
      readOnly: busy,
      keyboardType: TextInputType.multiline,
      startLines: _multiStart,
      growLines: _multiGrow,
    ),
    const SizedBox(height: CuraSpace.s3),
    CuraTextField(
      label: SP.recNote,
      controller: note,
      readOnly: busy,
      keyboardType: TextInputType.multiline,
      startLines: _multiStart,
      growLines: _multiGrow,
    ),
  ];

  @override
  void dispose() {
    for (final TextEditingController c in _all) {
      c.dispose();
    }
    roleNode.dispose();
    nameNode.dispose();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Termin
// ---------------------------------------------------------------------------

class AppointmentFormModel extends RecordFormModel {
  AppointmentFormModel(
    super.controller,
    super.guard, {
    required this.treaters,
    required this.today,
    PhysioAppointment? existing,
  }) : _existing = existing,
       title = _text(existing?.title),
       location = _text(existing?.location),
       date = existing == null
           ? null
           : LocalDay.from(existing.startsAt.toLocal()),
       time = existing == null
           ? null
           : (
               existing.startsAt.toLocal().hour,
               existing.startsAt.toLocal().minute,
             ),
       treaterId = treaters.any((Treater t) => t.id == existing?.treaterId)
           ? existing?.treaterId
           : null {
    _initialTitle = title.text;
    _initialLocation = location.text;
    _initialDate = date;
    _initialTime = time;
    _initialTreater = treaterId;
    watch(<TextEditingController>[title, location]);
  }

  final PhysioAppointment? _existing;
  final List<Treater> treaters;
  final LocalDay today;
  final TextEditingController title;
  final TextEditingController location;
  final FocusNode titleNode = FocusNode(debugLabel: 'Termin Titel');
  final FocusNode dateNode = FocusNode(debugLabel: 'Termin Datum');
  final FocusNode timeNode = FocusNode(debugLabel: 'Termin Uhrzeit');
  LocalDay? date;
  (int, int)? time;
  String? treaterId;
  late final String _initialTitle;
  late final String _initialLocation;
  late final LocalDay? _initialDate;
  late final (int, int)? _initialTime;
  late final String? _initialTreater;

  @override
  String? get existingId => _existing?.id;

  @override
  bool get dirty =>
      title.text != _initialTitle ||
      location.text != _initialLocation ||
      date != _initialDate ||
      time != _initialTime ||
      treaterId != _initialTreater;

  DateTime? get startsAt {
    final LocalDay? d = date;
    final (int, int)? t = time;
    if (d == null || t == null) return null;
    return DateTime(d.year, d.month, d.day, t.$1, t.$2);
  }

  @override
  bool satisfied(RecordIssue issue) => switch (issue) {
    RecordIssue.titleRequired => !isBlankText(title.text),
    RecordIssue.dateRequired => startsAt != null,
    _ => false,
  };

  @override
  List<(RecordIssue, FocusNode)> get focusOrder => <(RecordIssue, FocusNode)>[
    (RecordIssue.titleRequired, titleNode),
    (RecordIssue.dateRequired, date == null ? dateNode : timeNode),
  ];

  @override
  Future<RecordWrite> performSave() => controller.saveAppointment(
    AppointmentFields(
      id: existingId,
      title: title.text,
      startsAt: startsAt,
      treaterId: treaterId,
      location: location.text,
    ),
  );

  @override
  Future<RecordWrite> performDelete() =>
      controller.deleteAppointment(existingId!);

  @override
  String get deleteLabel => SP.deleteAppointment;
  @override
  String get deleteTitle => SP.deleteAppointmentTitle;
  @override
  String get deleteBody => SP.deleteAppointmentBody;

  Future<void> _pickDate(BuildContext context) async {
    final LocalDay base = date ?? today;
    final DateTime first = DateTime(today.year - 5, today.month, today.day);
    final DateTime last = DateTime(today.year + 3, today.month, today.day);
    DateTime initial = DateTime(base.year, base.month, base.day);
    final DateTime lo = initial.isBefore(first) ? initial : first;
    final DateTime hi = initial.isAfter(last) ? initial : last;
    if (initial.isBefore(lo)) initial = lo;
    final DateTime? picked = await showCuraDatePicker(
      context: context,
      initialDate: initial,
      firstDate: lo,
      lastDate: hi,
      currentDate: DateTime(today.year, today.month, today.day),
    );
    if (picked == null || _disposed) return;
    date = LocalDay.from(picked);
    changed();
  }

  Future<void> _pickTime(BuildContext context) async {
    final (int, int)? t = time;
    final picked = await showCuraTimePicker(
      context: context,
      initialTime: t == null ? null : TimeOfDay(hour: t.$1, minute: t.$2),
    );
    if (picked == null || _disposed) return;
    time = (picked.hour, picked.minute);
    changed();
  }

  @override
  List<Widget> fields(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final LocalDay? d = date;
    final (int, int)? tm = time;
    return <Widget>[
      CuraTextField(
        label: SP.recTitleField,
        controller: title,
        focusNode: titleNode,
        readOnly: busy,
        textInputAction: TextInputAction.next,
      ),
      if (issues.contains(RecordIssue.titleRequired))
        const FieldHint(text: SP.recTitleRequired),
      const SizedBox(height: CuraSpace.s3),
      SettingsRow(
        title: SP.recDate,
        value: d == null
            ? null
            : SP.dateShort(d.year, d.month, d.day, today.year),
        semanticLabel: SP.labelWithValue(
          SP.recDate,
          d == null
              ? SP.dateRequired
              : SP.dateShort(d.year, d.month, d.day, today.year),
        ),
        focusNode: dateNode,
        onPressed: busy ? null : () => _pickDate(context),
      ),
      if (issues.contains(RecordIssue.dateRequired) && d == null)
        const FieldHint(text: SP.dateRequired),
      const SizedBox(height: CuraSpace.s2),
      SettingsRow(
        title: SP.recTime,
        value: tm == null ? null : SP.clock(tm.$1, tm.$2),
        semanticLabel: SP.labelWithValue(
          SP.recTime,
          tm == null ? SP.timeRequired : SP.clock(tm.$1, tm.$2),
        ),
        focusNode: timeNode,
        onPressed: busy ? null : () => _pickTime(context),
      ),
      if (issues.contains(RecordIssue.dateRequired) && tm == null)
        const FieldHint(text: SP.timeRequired),
      if (treaters.isNotEmpty) ...<Widget>[
        const SizedBox(height: CuraSpace.s4),
        Semantics(
          header: true,
          child: Text(
            SP.recTreater,
            style: t.secondary.copyWith(color: c.text2),
          ),
        ),
        const SizedBox(height: CuraSpace.s2),
        ChoiceRow(
          title: SP.recNoTreater,
          selected: treaterId == null,
          onSelected: busy
              ? null
              : () {
                  treaterId = null;
                  changed();
                },
        ),
        for (final Treater tr in treaters) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          ChoiceRow(
            title: tr.name,
            subtitle: tr.role,
            selected: treaterId == tr.id,
            onSelected: busy
                ? null
                : () {
                    treaterId = tr.id;
                    changed();
                  },
          ),
        ],
      ],
      const SizedBox(height: CuraSpace.s4),
      CuraTextField(
        label: SP.recLocation,
        controller: location,
        readOnly: busy,
        textInputAction: TextInputAction.done,
      ),
    ];
  }

  @override
  void dispose() {
    title.dispose();
    location.dispose();
    titleNode.dispose();
    dateNode.dispose();
    timeNode.dispose();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Krankengeschichte
// ---------------------------------------------------------------------------

class HistoryFormModel extends RecordFormModel {
  HistoryFormModel(
    super.controller,
    super.guard, {
    required this.today,
    HistoryEntry? existing,
  }) : _existing = existing,
       kind = _text(existing?.kind),
       title = _text(existing?.title),
       note = _text(existing?.note),
       date = existing?.occurredOn {
    _initialKind = kind.text;
    _initialTitle = title.text;
    _initialNote = note.text;
    _initialDate = date;
    watch(<TextEditingController>[kind, title, note]);
  }

  final HistoryEntry? _existing;
  final LocalDay today;
  final TextEditingController kind;
  final TextEditingController title;
  final TextEditingController note;
  final FocusNode kindNode = FocusNode(debugLabel: 'Eintrag Art');
  final FocusNode titleNode = FocusNode(debugLabel: 'Eintrag Titel');
  final FocusNode dateNode = FocusNode(debugLabel: 'Eintrag Datum');
  LocalDay? date;
  late final String _initialKind;
  late final String _initialTitle;
  late final String _initialNote;
  late final LocalDay? _initialDate;

  @override
  String? get existingId => _existing?.id;

  @override
  bool get dirty =>
      kind.text != _initialKind ||
      title.text != _initialTitle ||
      note.text != _initialNote ||
      date != _initialDate;

  @override
  bool satisfied(RecordIssue issue) => switch (issue) {
    RecordIssue.kindRequired => !isBlankText(kind.text),
    RecordIssue.titleRequired => !isBlankText(title.text),
    _ => false,
  };

  @override
  List<(RecordIssue, FocusNode)> get focusOrder => <(RecordIssue, FocusNode)>[
    (RecordIssue.kindRequired, kindNode),
    (RecordIssue.titleRequired, titleNode),
  ];

  @override
  Future<RecordWrite> performSave() => controller.saveHistoryEntry(
    HistoryFields(
      id: existingId,
      kind: kind.text,
      title: title.text,
      occurredOn: date,
      note: note.text,
    ),
  );

  @override
  Future<RecordWrite> performDelete() =>
      controller.deleteHistoryEntry(existingId!);

  @override
  String get deleteLabel => SP.deleteHistory;
  @override
  String get deleteTitle => SP.deleteHistoryTitle;
  @override
  String get deleteBody => SP.deleteHistoryBody;

  Future<void> _pickDate(BuildContext context) async {
    final LocalDay base = date ?? today;
    DateTime initial = DateTime(base.year, base.month, base.day);
    final DateTime first = DateTime(today.year - 80);
    final DateTime last = DateTime(today.year + 1, 12, 31);
    final DateTime lo = initial.isBefore(first) ? initial : first;
    final DateTime hi = initial.isAfter(last) ? initial : last;
    if (initial.isBefore(lo)) initial = lo;
    final DateTime? picked = await showCuraDatePicker(
      context: context,
      initialDate: initial,
      firstDate: lo,
      lastDate: hi,
      currentDate: DateTime(today.year, today.month, today.day),
    );
    if (picked == null || _disposed) return;
    date = LocalDay.from(picked);
    changed();
  }

  @override
  List<Widget> fields(BuildContext context) {
    final LocalDay? d = date;
    return <Widget>[
      CuraTextField(
        label: SP.recKind,
        controller: kind,
        focusNode: kindNode,
        readOnly: busy,
        textInputAction: TextInputAction.next,
      ),
      if (issues.contains(RecordIssue.kindRequired))
        const FieldHint(text: SP.recordKindRequired),
      const SizedBox(height: CuraSpace.s2),
      _Suggestions(
        labels: const <String>[
          SP.kindSuggestionFinding,
          SP.kindSuggestionOp,
          SP.kindSuggestionAccident,
        ],
        target: kind,
        enabled: !busy,
      ),
      const SizedBox(height: CuraSpace.s3),
      CuraTextField(
        label: SP.recTitleField,
        controller: title,
        focusNode: titleNode,
        readOnly: busy,
        textInputAction: TextInputAction.next,
      ),
      if (issues.contains(RecordIssue.titleRequired))
        const FieldHint(text: SP.recTitleRequired),
      const SizedBox(height: CuraSpace.s3),
      SettingsRow(
        title: SP.recDate,
        value: d == null
            ? SP.recDateNone
            : SP.dateShort(d.year, d.month, d.day, today.year),
        semanticLabel: SP.labelWithValue(
          SP.recDate,
          d == null
              ? SP.recDateNone
              : SP.dateShort(d.year, d.month, d.day, today.year),
        ),
        focusNode: dateNode,
        onPressed: busy ? null : () => _pickDate(context),
      ),
      if (d != null) ...<Widget>[
        // Abstand ≥ 8 dp zur Zeile darüber (UI-L6-65).
        const SizedBox(height: CuraSpace.s2),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CuraTextButton(
            label: SP.dateClear,
            flushStart: true,
            onPressed: busy
                ? null
                : () {
                    date = null;
                    changed();
                    dateNode.requestFocus();
                  },
          ),
        ),
      ],
      const SizedBox(height: CuraSpace.s3),
      CuraTextField(
        label: SP.recNote,
        controller: note,
        readOnly: busy,
        keyboardType: TextInputType.multiline,
        startLines: _multiStart,
        growLines: _multiGrow,
      ),
    ];
  }

  @override
  void dispose() {
    kind.dispose();
    title.dispose();
    note.dispose();
    kindNode.dispose();
    titleNode.dispose();
    dateNode.dispose();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Bausteine
// ---------------------------------------------------------------------------

/// Vorschlags-Chips: setzen den Text des Feldes, das Feld bleibt Freitext.
class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.labels,
    required this.target,
    required this.enabled,
  });

  final List<String> labels;
  final TextEditingController target;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: SP.suggestionsLabel,
      child: Wrap(
        spacing: CuraSpace.s2,
        runSpacing: CuraSpace.s2,
        children: <Widget>[
          for (final String label in labels)
            InfoChip(
              icon: CuraIcons.plus,
              label: label,
              onPressed: enabled
                  ? () => target.value = TextEditingValue(
                      text: label,
                      selection: TextSelection.collapsed(offset: label.length),
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}

/// Text des Fehlers beim Speichern oder Löschen.
(String, String) _failureText(RecordFormModel m) {
  final PhysioErrorKind k = m.failure!;
  if (m.failureWasDelete) {
    return switch (k) {
      PhysioErrorKind.offline => (SP.offlineTitle, SP.listOfflineBody),
      PhysioErrorKind.sessionExpired => (
        SP.recordDeleteFailed,
        SP.planSaveSessionBody,
      ),
      _ => (SP.recordDeleteFailed, ''),
    };
  }
  return switch (k) {
    PhysioErrorKind.offline => (SP.offlineTitle, SP.listOfflineBody),
    PhysioErrorKind.timeout ||
    PhysioErrorKind.server => (SP.recordWriteFailed, SP.recordUnclearBody),
    PhysioErrorKind.sessionExpired => (
      SP.recordWriteFailed,
      SP.planSaveSessionBody,
    ),
    PhysioErrorKind.notAllowed => (
      SP.recordWriteFailed,
      SP.recordNotAllowedBody,
    ),
    _ => (SP.recordWriteFailed, SP.inputsKept),
  };
}

Future<void> _runSave(BuildContext context, RecordFormModel m) async {
  final NavigatorState navigator = Navigator.of(context);
  final RecordFormOutcome? outcome = await m.save();
  if (outcome != null && navigator.mounted) navigator.pop(outcome);
}

Future<void> _runDelete(BuildContext context, RecordFormModel m) async {
  final NavigatorState navigator = Navigator.of(context);
  final bool? yes = await pushReturningFocus<bool>(
    navigator,
    CuraDialogRoute<bool>(
      context: context,
      builder: (BuildContext dialog) => CuraDialog(
        title: m.deleteTitle,
        message: m.deleteBody,
        actions: <Widget>[
          CuraTextButton(
            label: SP.cancel,
            autofocus: true,
            onPressed: () => Navigator.of(dialog).pop(false),
          ),
          PrimaryButton(
            label: SP.deleteConfirm,
            onPressed: () => Navigator.of(dialog).pop(true),
          ),
        ],
      ),
    ),
    trigger: m.deleteNode,
  );
  if (yes != true || !navigator.mounted) return;
  final RecordFormOutcome? outcome = await m.remove();
  if (outcome != null && navigator.mounted) navigator.pop(outcome);
}

/// Inhalt des Panels. Besitzt das Modell (gibt es beim Schließen frei).
class RecordFormBody extends StatefulWidget {
  const RecordFormBody({super.key, required this.model});

  final RecordFormModel model;

  @override
  State<RecordFormBody> createState() => _RecordFormBodyState();
}

class _RecordFormBodyState extends State<RecordFormBody> {
  RecordFormModel get m => widget.model;

  @override
  void dispose() {
    m.dispose();
    super.dispose();
  }

  Future<void> _onPop(bool didPop) async {
    if (didPop || m.busy) return;
    final NavigatorState navigator = Navigator.of(context);
    final bool discard = await askPhysioDiscard(
      context,
      message: SP.discardFormBody,
    );
    if (!discard || !navigator.mounted || !mounted || m.busy) return;
    m.markClosed();
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: m,
      builder: (BuildContext context, _) => PopScope<Object?>(
        canPop: !m.busy && !m.dirty,
        onPopInvokedWithResult: (bool didPop, Object? _) => _onPop(didPop),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (m.failure != null) ...<Widget>[
              Builder(
                builder: (BuildContext context) {
                  final (String title, String body) = _failureText(m);
                  final bool offline = m.failure == PhysioErrorKind.offline;
                  return NoticeCard(
                    kind: NoticeKind.error,
                    icon: offline ? CuraIcons.wifiOff : null,
                    title: title,
                    message: body,
                    action: m.failureWasDelete
                        ? null
                        : SecondaryButton(
                            label: SP.retry,
                            onPressed: m.busy
                                ? null
                                : () => _runSave(context, m),
                          ),
                  );
                },
              ),
              const SizedBox(height: CuraSpace.s3),
            ],
            ...m.fields(context),
            if (m.isEdit) ...<Widget>[
              const SizedBox(height: CuraSpace.s6),
              SecondaryButton(
                label: m.deleteLabel,
                icon: CuraIcons.trash,
                focusNode: m.deleteNode,
                busy: m.deleting,
                busyStatus: SP.recordDeleteBusy,
                onPressed: m.busy ? () {} : () => _runDelete(context, m),
              ),
            ],
            const SizedBox(height: CuraSpace.s4),
          ],
        ),
      ),
    );
  }
}

/// Fester Knopf „Speichern“ (Sheet: Fußleiste, Panel: unten).
class RecordFormFooter extends StatelessWidget {
  const RecordFormFooter({super.key, required this.model});

  final RecordFormModel model;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: model,
      builder: (BuildContext context, _) => PrimaryButton(
        label: SP.save,
        busy: model.busy && !model.deleting,
        busyStatus: SP.saving,
        onPressed: model.busy ? () {} : () => _runSave(context, model),
      ),
    );
  }
}
