// `AppointmentSheet` „Neuer Termin“ / „Termin bearbeiten“ (Plan 9 „Akte“, R5,
// R8, R10, R12, B3-A5; Design-Brief v3 7.12): Titel (Pflicht), Datum, Uhrzeit
// (Pflicht) und Ort (freiwillig). Ein Sheet (`CuraSheetRoute`) mit festem Kopf,
// scrollendem Mittelteil und fester Fußleiste („Speichern“). Opak, kein Blur.
//
// - Reine Darstellung: der Baustein kennt weder Sitzung noch Warteschlange.
//   Speichern und Löschen laufen über [onSave] und [onDelete]; das Sheet
//   schließt danach mit [AppointmentSheetResult], damit der Aufrufer die
//   Rückmeldung (Snackbar, Ansage) zeigen kann.
// - Datum: `showCuraDatePicker` von „heute minus 1 Jahr“ bis „heute plus 3
//   Jahre“ (R10; ein vorhandener, weiter entfernter Termin bleibt wählbar).
//   Uhrzeit: `showCuraTimePicker` im Eingabemodus Tastatur (R5).
// - „Speichern“ ist nur bei `AppointmentDraft.canSave` aktiv. Ein fehlendes
//   Pflichtfeld nennt ein Hinweis (eine Zeile aus Symbol und Text, kein
//   Kasten: „Titel fehlt“), aber erst, wenn der Nutzer das Feld berührt und
//   wieder verlassen hat (Fokus weg bzw. Datums-/Uhrzeitwähler geschlossen);
//   wer gerade tippt, bekommt keinen Fehler vorgehalten.
// - Das Sheet schließt nach dem ersten Speichern; ein zweiter Tipp (Doppeltipp)
//   ruft [onSave] nicht noch einmal auf und legt so keinen zweiten Termin an.
// - Schließen mit Änderungen (X, Zurück, Escape, Scrim, Wischen) fragt über den
//   `DiscardDialog` „Änderungen verwerfen?“; Vergleich über
//   `AppointmentDraft.sameContentAs` (R12).
// - „Termin löschen“ steht nur beim Ändern und öffnet den
//   `AppointmentDeleteDialog`; erst die Bestätigung ruft [onDelete] auf.
import 'package:flutter/material.dart';

import '../../l10n/strings_de.dart';
import '../../logic/clock.dart';
import '../../logic/date_format.dart';
import '../../logic/framework.dart';
import '../../logic/record_view.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/field_hint.dart';
import '../components/input_field.dart';
import '../components/sheet_title_bar.dart';
import '../data_sheet/discard_dialog.dart';
import '../routes/cura_date_picker.dart';
import '../routes/cura_sheet_route.dart';
import '../routes/cura_time_picker.dart';
import '../routes/route_focus.dart';
import 'appointment_delete_dialog.dart';

/// Ergebnis der Sheet-Route; `null` = ohne Speichern geschlossen.
enum AppointmentSheetResult { saved, deleted }

/// Grenzen des Datumswählers (R10): „heute minus 1 Jahr“ bis „heute plus 3
/// Jahre“; ein vorhandener Termin außerhalb bleibt wählbar.
class AppointmentDateRange {
  const AppointmentDateRange({
    required this.first,
    required this.last,
    required this.initial,
  });

  factory AppointmentDateRange.from({
    required LocalDay today,
    LocalDay? saved,
  }) {
    DateTime first = DateTime(today.year - 1, today.month, today.day);
    DateTime last = DateTime(today.year + 3, today.month, today.day);
    final DateTime todayDate = DateTime(today.year, today.month, today.day);
    DateTime initial = todayDate;
    if (saved != null) {
      final DateTime s = DateTime(saved.year, saved.month, saved.day);
      if (s.isBefore(first)) first = s;
      if (s.isAfter(last)) last = s;
      initial = s;
    }
    return AppointmentDateRange(first: first, last: last, initial: initial);
  }

  final DateTime first;
  final DateTime last;
  final DateTime initial;
}

class AppointmentSheet extends StatefulWidget {
  const AppointmentSheet({
    super.key,
    required this.today,
    required this.onSave,
    this.appointment,
    this.onDelete,
  });

  /// Der heutige Ortstag (aus der `Clock`) für die Grenzen des Datumswählers.
  final LocalDay today;

  /// Der zu ändernde eigene Termin; `null` = neuer Termin.
  final Appointment? appointment;

  /// Wird genau einmal mit dem gültigen Entwurf aufgerufen; das Sheet schließt
  /// danach.
  final ValueChanged<AppointmentDraft> onSave;

  /// Wird nach der Bestätigung im Löschdialog aufgerufen. Ohne Wert (oder bei
  /// einem neuen Termin) gibt es den Knopf „Termin löschen“ nicht.
  final VoidCallback? onDelete;

  /// Die Sheet-Route; Ergebnis siehe [AppointmentSheetResult].
  static CuraSheetRoute<AppointmentSheetResult> route(
    BuildContext context, {
    required LocalDay today,
    required ValueChanged<AppointmentDraft> onSave,
    Appointment? appointment,
    VoidCallback? onDelete,
  }) {
    return CuraSheetRoute<AppointmentSheetResult>(
      context: context,
      routeLabel: appointment == null
          ? S.appointmentSheetNew
          : S.appointmentSheetEdit,
      builder: (BuildContext context) => AppointmentSheet(
        today: today,
        appointment: appointment,
        onSave: onSave,
        onDelete: onDelete,
      ),
    );
  }

  @override
  State<AppointmentSheet> createState() => _AppointmentSheetState();
}

class _AppointmentSheetState extends State<AppointmentSheet> {
  late final AppointmentDraft _initial;
  late AppointmentDraft _draft;
  late final TextEditingController _title;
  late final TextEditingController _location;
  final FocusNode _titleFocus = FocusNode(debugLabel: 'Termin-Titel');
  final FocusNode _dateFocus = FocusNode(debugLabel: 'Termin-Datum');
  final FocusNode _timeFocus = FocusNode(debugLabel: 'Termin-Uhrzeit');
  final FocusNode _deleteFocus = FocusNode(debugLabel: 'Termin löschen');
  bool _discardOpen = false;
  bool _deleteOpen = false;

  /// Felder, die der Nutzer berührt und wieder verlassen hat: nur für sie
  /// nennt ein Hinweis, dass sie fehlen.
  final Set<AppointmentDraftField> _left = <AppointmentDraftField>{};
  final Map<FocusNode, bool> _hadFocus = <FocusNode, bool>{};

  /// Gespeichert oder gelöscht: das Sheet schließt, nichts wird wiederholt.
  bool _done = false;

  bool get _isEdit => widget.appointment != null;

  @override
  void initState() {
    super.initState();
    final Appointment? a = widget.appointment;
    _initial = a == null
        ? const AppointmentDraft.empty()
        : AppointmentDraft.fromAppointment(a);
    _draft = _initial;
    _title = TextEditingController(text: _draft.title);
    _location = TextEditingController(text: _draft.location);
    _watch(_titleFocus, AppointmentDraftField.title);
    _watch(_dateFocus, AppointmentDraftField.date);
    _watch(_timeFocus, AppointmentDraftField.time);
  }

  /// Fokus war da und ist weg: das Feld gilt als verlassen.
  void _watch(FocusNode node, AppointmentDraftField field) {
    node.addListener(() {
      final bool had = _hadFocus[node] ?? false;
      _hadFocus[node] = node.hasFocus;
      if (had && !node.hasFocus) {
        _leave(field);
      } else if (mounted) {
        // Fokus gewonnen: ein Titel-Hinweis weicht, solange man tippt.
        setState(() {});
      }
    });
  }

  void _leave(AppointmentDraftField field) {
    if (!mounted || _left.contains(field)) return;
    setState(() => _left.add(field));
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _titleFocus.dispose();
    _dateFocus.dispose();
    _timeFocus.dispose();
    _deleteFocus.dispose();
    super.dispose();
  }

  bool get _dirty => !_draft.sameContentAs(_initial);

  void _update(AppointmentDraft draft) => setState(() => _draft = draft);

  Future<void> _pickDate() async {
    final AppointmentDateRange range = AppointmentDateRange.from(
      today: widget.today,
      saved: _draft.date,
    );
    final DateTime? picked = await showCuraDatePicker(
      context: context,
      initialDate: range.initial,
      firstDate: range.first,
      lastDate: range.last,
      currentDate: DateTime(
        widget.today.year,
        widget.today.month,
        widget.today.day,
      ),
    );
    if (!mounted) return;
    if (picked != null) _update(_draft.copyWith(date: LocalDay.from(picked)));
    _leave(AppointmentDraftField.date);
    _dateFocus.requestFocus();
  }

  Future<void> _pickTime() async {
    final DraftTime? current = _draft.time;
    final TimeOfDay? picked = await showCuraTimePicker(
      context: context,
      initialTime: current == null
          ? null
          : TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (!mounted) return;
    if (picked != null) {
      _update(_draft.copyWith(time: DraftTime(picked.hour, picked.minute)));
    }
    _leave(AppointmentDraftField.time);
    _timeFocus.requestFocus();
  }

  /// Schließversuch mit Änderungen: „Änderungen verwerfen?“.
  Future<void> _confirmDiscard() async {
    if (_discardOpen) return;
    _discardOpen = true;
    final NavigatorState navigator = Navigator.of(context);
    final bool? discard = await navigator.push<bool>(
      DiscardDialog.route(context),
    );
    _discardOpen = false;
    if (discard == true && mounted) navigator.pop();
  }

  void _save() {
    if (_done || !_draft.canSave) return;
    setState(() => _done = true);
    widget.onSave(_draft);
    Navigator.of(context).pop(AppointmentSheetResult.saved);
  }

  Future<void> _confirmDelete() async {
    final VoidCallback? onDelete = widget.onDelete;
    if (_done || _deleteOpen || onDelete == null) return;
    _deleteOpen = true;
    final NavigatorState navigator = Navigator.of(context);
    final bool? yes = await pushReturningFocus<bool>(
      navigator,
      AppointmentDeleteDialog.route(context),
      trigger: _deleteFocus,
    );
    _deleteOpen = false;
    if (yes != true || !mounted || _done) return;
    setState(() => _done = true);
    onDelete();
    navigator.pop(AppointmentSheetResult.deleted);
  }

  /// Beschriftung über einem Feld (`secondary`, `text2`).
  Widget _label(String text) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: CuraSpace.s2),
      child: Text(text, style: t.secondary.copyWith(color: c.text2)),
    );
  }

  Widget _hint(String text) => FieldHint(text: text);

  @override
  Widget build(BuildContext context) {
    final CuraColors colors = CuraColors.of(context);
    final bool dirty = _dirty;
    final List<AppointmentDraftField> missing = <AppointmentDraftField>[
      for (final AppointmentDraftField f in _draft.missing)
        // Der Titel zeigt keinen Hinweis, solange der Cursor darin steht.
        if (_left.contains(f) &&
            !(f == AppointmentDraftField.title && _titleFocus.hasFocus))
          f,
    ];
    final LocalDay? date = _draft.date;
    final DraftTime? time = _draft.time;
    final bool canDelete = _isEdit && widget.onDelete != null;
    final bool largeText =
        MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
        CuraSize.textScaleScrollAlong;
    final bool compact = largeText || CuraSheetScope.compactOf(context);
    // Wenig Platz und Tastatur sichtbar: der Löschen-Abschnitt entfällt, solange
    // die Tastatur steht (wie „Deine Daten“).
    final bool showDelete =
        canDelete &&
        !(CuraSheetScope.compactOf(context) &&
            CuraSheetScope.keyboardVisibleOf(context));
    return PopScope(
      canPop: !dirty || _done,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _confirmDiscard();
      },
      child: CuraSheetFrame(
        header: SheetTitleBar(
          title: _isEdit ? S.appointmentSheetEdit : S.appointmentSheetNew,
        ),
        body: Padding(
          padding: const EdgeInsets.only(bottom: CuraSpace.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(height: compact ? CuraSpace.s2 : CuraSpace.s1),
              InputField(
                label: S.appointmentFieldTitle,
                controller: _title,
                focusNode: _titleFocus,
                textInputAction: TextInputAction.next,
                onChanged: (String v) => _update(_draft.copyWith(title: v)),
              ),
              if (missing.contains(AppointmentDraftField.title))
                _hint(S.appointmentErrorTitle),
              const SizedBox(height: CuraSpace.s4),
              _label(S.appointmentFieldDate),
              DateField(
                valueText: date == null ? null : formatDateFull(date),
                focusNode: _dateFocus,
                semanticLabel: S.labelWithValue(
                  S.appointmentFieldDate,
                  date == null ? S.datePlaceholder : formatDateFull(date),
                ),
                onPressed: _pickDate,
              ),
              if (missing.contains(AppointmentDraftField.date))
                _hint(S.appointmentErrorDate),
              const SizedBox(height: CuraSpace.s4),
              _label(S.appointmentFieldTime),
              DateField(
                valueText: time?.toString(),
                placeholder: S.appointmentTimePlaceholder,
                icon: CuraIcons.clock,
                focusNode: _timeFocus,
                semanticLabel: S.labelWithValue(
                  S.appointmentFieldTime,
                  time?.toString() ?? S.appointmentTimePlaceholder,
                ),
                onPressed: _pickTime,
              ),
              if (missing.contains(AppointmentDraftField.time))
                _hint(S.appointmentErrorTime),
              const SizedBox(height: CuraSpace.s4),
              InputField(
                label: S.appointmentFieldLocation,
                controller: _location,
                textInputAction: TextInputAction.done,
                onChanged: (String v) => _update(_draft.copyWith(location: v)),
              ),
              // `Offstage` statt `if`: Struktur und Fokus der Felder darüber
              // bleiben beim Erscheinen der Tastatur gleich.
              Offstage(
                offstage: !showDelete,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SizedBox(height: CuraSpace.s6),
                    SizedBox(
                      height: CuraSize.hairline,
                      child: ColoredBox(color: colors.hair),
                    ),
                    const SizedBox(height: CuraSpace.s6),
                    SecondaryButton(
                      label: S.appointmentDelete,
                      icon: CuraIcons.trash,
                      focusNode: _deleteFocus,
                      onPressed: _confirmDelete,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        footer: PrimaryButton(
          label: S.appointmentSave,
          onPressed: _draft.canSave && !_done ? _save : null,
        ),
      ),
    );
  }
}
