// Panel „Neue Verletzung“ (Brief E-V3-11, 6) aus der Historie, nach dem Muster
// „Neuer Patient“: Verletzung (Anfangsfokus), Plan-Vorlage und Datum der
// Verletzung oder OP (vorbelegt „Heute“). Über dem Knopf steht, welche
// Verletzung heute abgeschlossen wird. „Neue Verletzung anlegen“ fragt vor dem
// Aufruf nach (nicht umkehrbar, tauscht beim Patienten den Plan; Anfangsfokus
// „Abbrechen“). Die Logik liegt im `NewInjuryController`.
//
// Läuft der Aufruf, ist das Panel nicht schließbar und es gibt keinen zweiten
// Aufruf. Bei einem Fehler bleiben die Eingaben (Karte im Panel, „Nochmal
// versuchen“ mit derselben Anfrage). Wurde die Verletzung inzwischen gewechselt,
// lädt „Neu laden“ die Historie und übernimmt die Eingaben für die jetzt aktive
// Verletzung. Mit Eingaben fragt das Schließen nach; das Panel meldet sich bei
// `PhysioUnsavedGuard` an.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show PlanTemplateOption;
import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart';
import '../../logic/injury_history.dart';
import '../../logic/physio_error_kind.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_dialog.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/settings_row.dart';
import '../../ui/routes/cura_date_picker.dart';
import '../../ui/routes/cura_dialog_route.dart';
import '../invite/template_panel.dart';
import '../shell/physio_chrome.dart';
import '../shell/reference_date_hint.dart';
import '../state/injury_history_controller.dart';
import '../state/new_injury_controller.dart';
import '../state/new_patient_controller.dart' show TemplatesState;

/// Die laufende Verletzung der geladenen Historie; `null` ohne Liste oder ohne
/// laufende Verletzung.
InjuryRecord? activeInjuryOf(InjuryHistoryController history) {
  for (final InjuryRecord r in history.list.value ?? const <InjuryRecord>[]) {
    if (r.isActive) return r;
  }
  return null;
}

/// Rückfrage vor dem Wechsel (Anfangsfokus „Abbrechen“); `true` = anlegen.
Future<bool> askCloseInjury(BuildContext context, String? label) async {
  final String name = (label ?? '').trim();
  final bool? result = await Navigator.of(context).push<bool>(
    CuraDialogRoute<bool>(
      context: context,
      builder: (BuildContext dialog) => CuraDialog(
        title: name.isEmpty
            ? SP.closeInjuryTitleBlank
            : SP.closeInjuryTitle(name),
        message: SP.closeInjuryBody,
        actions: <Widget>[
          PrimaryButton(
            label: SP.newInjuryCreate,
            onPressed: () => Navigator.of(dialog).pop(true),
          ),
          CuraTextButton(
            label: SP.cancel,
            autofocus: true,
            onPressed: () => Navigator.of(dialog).pop(false),
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}

/// Gemeinsamer Ablauf von „Neue Verletzung anlegen“: Rückfrage (nur wenn eine
/// Verletzung abgeschlossen wird), dann der Aufruf; bei Erfolg schließt das
/// Panel mit `true`. Doppeltipp (auch vor dem Dialog) bleibt wirkungslos.
class NewInjuryActions {
  NewInjuryActions(this.controller, this.history);

  final NewInjuryController controller;
  final InjuryHistoryController history;
  bool _asking = false;

  bool get isAsking => _asking;

  Future<void> create(BuildContext context, {bool confirm = true}) async {
    if (_asking || controller.isSaving || controller.isCreated) return;
    final NavigatorState navigator = Navigator.of(context);
    final InjuryRecord? active = activeInjuryOf(history);
    if (confirm && active != null && controller.form.isValid) {
      _asking = true;
      final bool ok = await askCloseInjury(context, active.label);
      _asking = false;
      if (!ok || !navigator.mounted) return;
    }
    final bool created = await controller.submit();
    if (created && navigator.mounted) navigator.pop(true);
  }
}

/// Fester Knopf im Fuß des Panels.
class NewInjuryButton extends StatelessWidget {
  const NewInjuryButton({super.key, required this.actions});

  final NewInjuryActions actions;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: actions.controller,
    builder: (BuildContext context, _) {
      final NewInjuryController c = actions.controller;
      return PrimaryButton(
        label: SP.newInjuryCreate,
        busy: c.isSaving,
        busyStatus: SP.creating,
        semanticHint: c.form.isValid ? null : SP.injuryOrTemplateRequired,
        onPressed: c.canSubmit || c.isSaving
            ? () => actions.create(context)
            : null,
      );
    },
  );
}

class NewInjuryPanelBody extends StatefulWidget {
  const NewInjuryPanelBody({
    super.key,
    required this.actions,
    required this.today,
    this.guard,
    this.createInBody = false,
  });

  final NewInjuryActions actions;
  final LocalDay today;
  final PhysioUnsavedGuard? guard;

  /// Ab 130 % Schrift steht der Knopf am Ende des Inhalts statt im Fuß.
  final bool createInBody;

  @override
  State<NewInjuryPanelBody> createState() => _NewInjuryPanelBodyState();
}

class _NewInjuryPanelBodyState extends State<NewInjuryPanelBody> {
  final TextEditingController _injury = TextEditingController();
  final FocusNode _templateRow = FocusNode(debugLabel: 'Zeile Plan-Vorlage');
  final FocusNode _errorCard = FocusNode(
    debugLabel: 'Fehler bei neuer Verletzung',
    skipTraversal: true,
  );
  NewInjuryState _last = NewInjuryState.editing;
  bool _reloading = false;

  NewInjuryController get ctl => widget.actions.controller;
  InjuryHistoryController get history => widget.actions.history;

  bool _dirty() => ctl.hasUnsavedInput;
  bool _busy() => ctl.isBusy;

  @override
  void initState() {
    super.initState();
    widget.guard?.register(_dirty, message: SP.discardFormBody, isBusy: _busy);
    ctl.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.guard?.unregister(_dirty);
    ctl.removeListener(_onChanged);
    ctl.dispose();
    _injury.dispose();
    _templateRow.dispose();
    _errorCard.dispose();
    super.dispose();
  }

  /// Hält das Feld und den Controller gleich (Vorlage füllt die Verletzung,
  /// Abmelden leert das Formular) und setzt den Fokus auf die Fehlerkarte.
  void _onChanged() {
    if (_injury.text != ctl.form.label) _injury.text = ctl.form.label;
    final NewInjuryState now = ctl.state;
    if (now == _last) return;
    _last = now;
    if (now == NewInjuryState.failed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _errorCard.requestFocus();
      });
    }
  }

  Future<void> _onPop(bool didPop) async {
    if (didPop || ctl.isBusy || widget.actions.isAsking) return;
    final NavigatorState navigator = Navigator.of(context);
    final bool discard = await askPhysioDiscard(
      context,
      message: SP.discardFormBody,
    );
    if (!discard || !mounted || ctl.isBusy) return;
    ctl.reset();
    navigator.pop();
  }

  Future<void> _pickTemplate() async {
    if (ctl.templatesState != TemplatesState.ready &&
        ctl.templatesState != TemplatesState.loading) {
      ctl.loadTemplates();
    }
    await showFormPanel<void>(
      context: context,
      title: SP.templateLabel,
      trigger: _templateRow,
      bodyBuilder: (BuildContext panel) => ListenableBuilder(
        listenable: ctl,
        builder: (BuildContext _, Widget? _) => TemplatePanelBody(
          state: ctl.templatesState,
          templates: ctl.templates,
          chosenId: ctl.form.templateId,
          onRetry: ctl.loadTemplates,
          onPicked: (PlanTemplateOption? t) {
            ctl.selectTemplate(t);
            Navigator.of(panel).pop();
          },
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final LocalDay base = ctl.form.referenceDate ?? widget.today;
    final DateTime? d = await showCuraDatePicker(
      context: context,
      initialDate: DateTime(base.year, base.month, base.day),
      firstDate: DateTime(widget.today.year - 20),
      lastDate: DateTime(widget.today.year + 1, 12, 31),
      currentDate: DateTime(
        widget.today.year,
        widget.today.month,
        widget.today.day,
      ),
    );
    if (d != null && mounted) {
      ctl.setReferenceDate(LocalDay(d.year, d.month, d.day));
    }
  }

  /// „Neu laden“: lädt die Historie und übernimmt die Eingaben für die jetzt
  /// aktive Verletzung. Scheitert das Laden, bleibt der Hinweis stehen.
  Future<void> _reload() async {
    if (_reloading) return;
    _reloading = true;
    final String label = ctl.form.label;
    final PlanTemplateOption? template = ctl.selectedTemplate;
    final bool fromTemplate = ctl.injuryFromTemplate;
    final LocalDay? reference = ctl.form.referenceDate;
    await history.load();
    _reloading = false;
    if (!mounted || history.list.stale || history.list.hasError) return;
    ctl.reset(expectedInjuryId: activeInjuryOf(history)?.injuryId);
    if (!fromTemplate && label.trim().isNotEmpty) ctl.setLabel(label);
    if (template != null) ctl.selectTemplate(template);
    if (reference != null) ctl.setReferenceDate(reference);
  }

  Widget _error() {
    if (ctl.isStale) {
      return Focus(
        focusNode: _errorCard,
        child: NoticeCard(
          kind: NoticeKind.error,
          title: SP.injurySwitchedTitle,
          message: SP.injurySwitchedBody,
          action: SecondaryButton(label: SP.reload, onPressed: _reload),
        ),
      );
    }
    final bool offline = ctl.error == PhysioErrorKind.offline;
    final bool clock = ctl.error == PhysioErrorKind.invalidLocalDay;
    return Focus(
      focusNode: _errorCard,
      child: NoticeCard(
        kind: NoticeKind.error,
        icon: offline ? CuraIcons.wifiOff : null,
        title: offline ? SP.offlineTitle : SP.newInjuryFailed,
        message: clock ? SP.newInjuryClockBody : SP.inputsKept,
        action: SecondaryButton(
          label: SP.retry,
          onPressed: () => widget.actions.create(context, confirm: false),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[ctl, history]),
      builder: (BuildContext context, _) {
        final bool busy = ctl.isSaving;
        final LocalDay? ref = ctl.form.referenceDate;
        final PlanTemplateOption? template = ctl.selectedTemplate;
        final InjuryRecord? active = activeInjuryOf(history);
        return PopScope<Object?>(
          canPop: !busy && !ctl.hasUnsavedInput,
          onPopInvokedWithResult: (bool didPop, Object? _) => _onPop(didPop),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (ctl.state == NewInjuryState.failed) ...<Widget>[
                _error(),
                const SizedBox(height: CuraSpace.s3),
              ],
              CuraTextField(
                label: SP.injuryLabel,
                hintText: SP.injuryHint,
                controller: _injury,
                autofocus: true,
                readOnly: busy,
                textInputAction: TextInputAction.done,
                onChanged: ctl.setLabel,
                onSubmitted: (_) => widget.actions.create(context),
              ),
              if (ctl.injuryFromTemplate)
                Padding(
                  padding: const EdgeInsets.only(top: CuraSpace.s2),
                  child: Text(
                    SP.injuryFromTemplate,
                    style: t.secondary.copyWith(color: c.text2),
                  ),
                ),
              if (ctl.issues.isNotEmpty)
                const FieldHint(text: SP.injuryOrTemplateRequired),
              const SizedBox(height: CuraSpace.s3),
              SettingsRow(
                title: SP.templateLabel,
                value: template?.name ?? SP.templateNone,
                focusNode: _templateRow,
                onPressed: busy ? null : _pickTemplate,
              ),
              const SizedBox(height: CuraSpace.s3),
              SettingsRow(
                title: SP.referenceDateLabel,
                value: ref == null
                    ? SP.referenceDateToday
                    : SP.dateShort(
                        ref.year,
                        ref.month,
                        ref.day,
                        widget.today.year,
                      ),
                stackLongValue: true,
                onPressed: busy ? null : _pickDate,
              ),
              const ReferenceDateHint(),
              if (ref != null) ...<Widget>[
                const SizedBox(height: CuraSpace.s2),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CuraTextButton(
                    label: SP.dateClear,
                    flushStart: true,
                    onPressed: busy ? null : () => ctl.setReferenceDate(null),
                  ),
                ),
              ],
              if (active != null) ...<Widget>[
                const SizedBox(height: CuraSpace.s4),
                Text(
                  SP.newInjuryCloses(active.label),
                  style: t.secondary.copyWith(color: c.text2),
                ),
              ],
              if (widget.createInBody) ...<Widget>[
                const SizedBox(height: CuraSpace.s4),
                NewInjuryButton(actions: widget.actions),
              ],
              const SizedBox(height: CuraSpace.s4),
            ],
          ),
        );
      },
    );
  }
}
