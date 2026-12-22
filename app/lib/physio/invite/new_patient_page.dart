// „Neuer Patient“ (Brief E-V3-10, 7.1 bis 7.3; Plan F2-7, 6.6): Vorname und
// Verletzung (oder Plan-Vorlage) sind die zwei Pflichtangaben, „Mehr Angaben“
// klappt Nachname und Datum der Verletzung auf. Ein Tipp auf „Anlegen“ führt zur
// Zugangsanzeige. Die Logik liegt im `NewPatientController` (Tor gegen
// Doppeltipp, nur die letzte Antwort zählt); diese Seite zeigt nur seinen
// Zustand und behält die Eingaben bei Fehlern.
//
// Nach dem Anlegen wird die Patientenliste neu geladen (Review F2-7bR M8) und
// steht auf „Meine Patienten“. Der Code liegt nur im Controller und in der
// Anzeige; beim Verlassen der Seite verschwindet er. Mit Eingaben fragt das
// Verlassen nach; während „Anlegen“ läuft, ist es gesperrt.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show PlanTemplateOption;
import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart' show LocalDay;
import '../../logic/new_patient_form.dart' show NewPatientIssue;
import '../../logic/physio_error_kind.dart';
import '../../logic/physio_patient_list.dart' show PatientListTab;
import '../../logic/text_trim.dart' show isBlankText;
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/choice_row.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_card.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/info_chip.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/settings_row.dart';
import '../../ui/routes/cura_date_picker.dart';
import '../shell/physio_chrome.dart';
import '../shell/placeholder_pages.dart';
import '../shell/reference_date_hint.dart';
import '../state/new_patient_controller.dart';
import '../state/patient_page_controller.dart';
import '../state/physio_scope.dart';
import '../state/physio_session.dart';
import 'access_screen.dart';
import 'invite_sharing.dart';

class NewPatientPage extends StatefulWidget {
  const NewPatientPage({
    super.key,
    this.sharer = const SystemInviteSharer(),
    this.newId,
  });

  final InviteSharer sharer;

  /// Erzeugt die Anlege-ID (Tests); sonst eine neue UUID.
  final String Function()? newId;

  @override
  State<NewPatientPage> createState() => _NewPatientPageState();
}

class _NewPatientPageState extends State<NewPatientPage> {
  NewPatientController? _c;
  PatientPageController? _regeneration;
  PhysioUnsavedGuard? _guard;
  final TextEditingController _first = TextEditingController();
  final TextEditingController _last = TextEditingController();
  final TextEditingController _injury = TextEditingController();
  final FocusNode _templateRow = FocusNode(debugLabel: 'Zeile Plan-Vorlage');
  final FocusNode _errorCard = FocusNode(
    debugLabel: 'Fehler beim Anlegen',
    skipTraversal: true,
  );
  bool _more = false;
  bool _listRefreshed = false;
  NewPatientState _lastState = NewPatientState.editing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final PhysioUnsavedGuard? g = PhysioShellScope.maybeOf(context)?.guard;
    if (!identical(g, _guard)) {
      _guard?.unregister(_dirty);
      _guard = g;
      _guard?.register(_dirty, message: SP.discardFormBody, isBusy: _saving);
    }
    if (_c != null) return;
    final PhysioSession session = PhysioScope.of(context);
    final NewPatientController controller = NewPatientController(
      session,
      newId: widget.newId,
    );
    _c = controller;
    controller
      ..addListener(_onChanged)
      ..loadTemplates();
  }

  @override
  void dispose() {
    _guard?.unregister(_dirty);
    _c?.removeListener(_onChanged);
    _c?.dispose();
    _regeneration?.dispose();
    _first.dispose();
    _last.dispose();
    _injury.dispose();
    _templateRow.dispose();
    _errorCard.dispose();
    super.dispose();
  }

  NewPatientController get ctl => _c!;

  bool _saving() => _c?.isSaving ?? false;

  /// Eingaben, die beim Verlassen verloren gingen.
  bool _dirty() {
    final NewPatientController? c = _c;
    if (c == null || c.state == NewPatientState.created) return false;
    final f = c.form;
    return !isBlankText(f.firstName) ||
        !isBlankText(f.lastName) ||
        !isBlankText(f.injuryLabel) ||
        f.templateId != null ||
        f.referenceDate != null;
  }

  Future<void> _onPop(bool didPop) async {
    if (didPop || _saving()) return;
    final NavigatorState navigator = Navigator.of(context);
    final bool discard = await askPhysioDiscard(
      context,
      message: SP.discardFormBody,
    );
    if (discard && mounted && !_saving()) navigator.pop();
  }

  /// Hält die Felder und den Controller gleich (Vorlage füllt die Verletzung,
  /// Abmelden leert das Formular) und meldet Zustandswechsel.
  void _onChanged() {
    final f = ctl.form;
    if (_first.text != f.firstName) _first.text = f.firstName;
    if (_last.text != f.lastName) _last.text = f.lastName;
    if (_injury.text != f.injuryLabel) _injury.text = f.injuryLabel;
    final NewPatientState now = ctl.state;
    if (now == _lastState) return;
    _lastState = now;
    if (now == NewPatientState.failed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _errorCard.requestFocus();
      });
      // Ohne Antwort kann der Patient trotzdem angelegt sein (M8).
      if (ctl.error == PhysioErrorKind.timeout) {
        PhysioScope.of(context).patients.load();
      }
    } else if (now == NewPatientState.created) {
      _refreshList();
    } else if (now == NewPatientState.editing) {
      _listRefreshed = false;
    }
  }

  /// Die Liste zeigt sonst den neuen Patienten nicht (M8) und steht auf dem
  /// Reiter, in dem er als Hauptphysio-Patient erscheint.
  void _refreshList() {
    if (_listRefreshed) return;
    _listRefreshed = true;
    final PhysioSession session = PhysioScope.of(context);
    session.patients
      ..setTab(PatientListTab.mine)
      ..load();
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
      bodyBuilder: (BuildContext panel) => _TemplateBody(
        controller: ctl,
        onPicked: (PlanTemplateOption? t) {
          ctl.selectTemplate(t);
          Navigator.of(panel).pop();
        },
      ),
    );
  }

  Future<void> _pickDate() async {
    final PhysioSession session = PhysioScope.of(context);
    final LocalDay today = LocalDay.from(session.clock());
    final LocalDay base = ctl.form.referenceDate ?? today;
    final DateTime? d = await showCuraDatePicker(
      context: context,
      initialDate: DateTime(base.year, base.month, base.day),
      firstDate: DateTime(today.year - 20),
      lastDate: DateTime(today.year + 1, 12, 31),
    );
    if (d != null && mounted) {
      ctl.setReferenceDate(LocalDay(d.year, d.month, d.day));
    }
  }

  /// „Neuen Code erzeugen“ auf der Zugangsanzeige eines abgelaufenen Codes.
  Future<AccessCode?> _regenerate(AccessCode current) async {
    final PhysioSession session = PhysioScope.of(context);
    final PatientPageController ctrl = _regeneration ??= PatientPageController(
      session,
      current.patientId,
    );
    if (ctrl.overview == null) await ctrl.load();
    await ctrl.regenerateInvitation();
    // Auch die Liste kennt dann den neuen Code (M8).
    if (ctrl.newCode != null) session.patients.load();
    return ctrl.newCode;
  }

  void _finish() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctl,
      builder: (BuildContext context, _) {
        final AccessCode? code = ctl.result;
        if (ctl.state == NewPatientState.created && code != null) {
          return AccessScreen(
            initial: code,
            title: SP.accessFor(code.firstName),
            onDone: _finish,
            onRegenerate: () => _regenerate(code),
            sharer: widget.sharer,
          );
        }
        return PopScope<Object?>(
          canPop: !ctl.isSaving && !_dirty(),
          onPopInvokedWithResult: (bool didPop, Object? _) => _onPop(didPop),
          child: _form(context),
        );
      },
    );
  }

  Widget _form(BuildContext context) {
    final bool wide = PhysioShellScope.wideOf(context);
    final bool keyboard = PhysioShellScope.keyboardOf(context);
    final bool fixedButton = !wide && !keyboard && !physioLargeText(context);
    return PhysioPageFrame(
      docTitle: SP.docTitle(SP.newPatientTitle),
      builder: (BuildContext context, double width) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: CuraSpace.s6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const PhysioBackRow(label: SP.listTitle),
                  const PhysioHeading(
                    title: SP.newPatientTitle,
                    autofocus: false,
                  ),
                  const SizedBox(height: CuraSpace.s4),
                  if (ctl.state == NewPatientState.failed) ...<Widget>[
                    _errorCardWidget(),
                    const SizedBox(height: CuraSpace.s3),
                  ],
                  _fields(context, wide, fixedButton),
                ],
              ),
            ),
          ),
          if (fixedButton)
            PhysioFixedFooter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: CuraSpace.s3),
                child: _submitButton(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _errorCardWidget() {
    final bool offline = ctl.error == PhysioErrorKind.offline;
    return Focus(
      focusNode: _errorCard,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: NoticeCard(
          kind: NoticeKind.error,
          icon: offline ? CuraIcons.wifiOff : null,
          title: offline ? SP.offlineTitle : SP.newPatientFailed,
          message: SP.inputsKept,
          action: SecondaryButton(label: SP.retry, onPressed: ctl.submit),
        ),
      ),
    );
  }

  Widget _submitButton() {
    final bool invalid = !ctl.form.isValid;
    return PrimaryButton(
      label: SP.create,
      busy: ctl.isSaving,
      busyStatus: SP.creating,
      semanticHint: invalid ? SP.newPatientHint : null,
      onPressed: ctl.canSubmit || ctl.isSaving ? ctl.submit : null,
    );
  }

  Widget _fields(BuildContext context, bool wide, bool fixedButton) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool busy = ctl.isSaving;
    final List<NewPatientIssue> issues = ctl.issues;
    final PlanTemplateOption? template = ctl.selectedTemplate;
    final PhysioSession session = PhysioScope.of(context);
    final LocalDay today = LocalDay.from(session.clock());
    final LocalDay? ref = ctl.form.referenceDate;
    final Widget column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CuraTextField(
          label: SP.firstNameLabel,
          controller: _first,
          autofocus: true,
          readOnly: busy,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          onChanged: ctl.setFirstName,
        ),
        if (issues.contains(NewPatientIssue.firstNameRequired))
          const FieldHint(text: SP.firstNameRequired),
        const SizedBox(height: CuraSpace.s3),
        CuraTextField(
          label: SP.injuryLabel,
          hintText: SP.injuryHint,
          controller: _injury,
          readOnly: busy,
          textInputAction: TextInputAction.done,
          onChanged: ctl.setInjuryLabel,
          onSubmitted: (_) => ctl.submit(),
        ),
        if (ctl.injuryFromTemplate)
          Padding(
            padding: const EdgeInsets.only(top: CuraSpace.s2),
            child: Text(
              SP.injuryFromTemplate,
              style: t.secondary.copyWith(color: col.text2),
            ),
          ),
        if (issues.contains(NewPatientIssue.injuryOrTemplateRequired))
          const FieldHint(text: SP.injuryOrTemplateRequired),
        const SizedBox(height: CuraSpace.s3),
        SettingsRow(
          title: SP.templateLabel,
          value: template?.name ?? SP.templateNone,
          focusNode: _templateRow,
          onPressed: busy ? null : _pickTemplate,
        ),
        const SizedBox(height: CuraSpace.s2),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CuraTextButton(
            label: SP.moreDetails,
            icon: _more ? CuraIcons.chevronUp : CuraIcons.chevronDown,
            flushStart: true,
            onPressed: () => setState(() => _more = !_more),
          ),
        ),
        if (_more) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          CuraTextField(
            label: SP.lastNameLabel,
            controller: _last,
            readOnly: busy,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onChanged: ctl.setLastName,
          ),
          const SizedBox(height: CuraSpace.s3),
          SettingsRow(
            title: SP.referenceDateLabel,
            value: ref == null
                ? SP.referenceDateToday
                : SP.dateShort(ref.year, ref.month, ref.day, today.year),
            stackLongValue: true,
            onPressed: busy ? null : _pickDate,
          ),
          const ReferenceDateHint(),
          if (ref != null) ...<Widget>[
            // Abstand ≥ 8 dp zur Zeile darüber (UI-L6-65).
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
        ],
        if (!ctl.form.isValid) ...<Widget>[
          const SizedBox(height: CuraSpace.s4),
          Text(
            SP.newPatientHint,
            style: t.secondary.copyWith(color: col.text2),
          ),
        ],
        if (!fixedButton) ...<Widget>[
          const SizedBox(height: CuraSpace.s4),
          _submitButton(),
        ],
      ],
    );
    if (!wide) return column;
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CuraPhysioDim.newPatientFormWidth,
        ),
        child: CuraCard(child: column),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Panel Plan-Vorlage
// ---------------------------------------------------------------------------

class _TemplateBody extends StatelessWidget {
  const _TemplateBody({required this.controller, required this.onPicked});

  final NewPatientController controller;

  /// `null` = „Ohne Vorlage“.
  final ValueChanged<PlanTemplateOption?> onPicked;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, _) {
        switch (controller.templatesState) {
          case TemplatesState.initial:
          case TemplatesState.loading:
            return const PhysioLoadingView(label: SP.templatesLoading, rows: 3);
          case TemplatesState.error:
            return NoticeCard(
              kind: NoticeKind.error,
              title: SP.templatesFailed,
              message: '',
              action: SecondaryButton(
                label: SP.retry,
                onPressed: controller.loadTemplates,
              ),
            );
          case TemplatesState.ready:
            return _list(context);
        }
      },
    );
  }

  Widget _list(BuildContext context) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<PlanTemplateOption> examples = <PlanTemplateOption>[
      for (final PlanTemplateOption o in controller.templates)
        if (o.isCuraOneExample) o,
    ];
    final List<PlanTemplateOption> own = <PlanTemplateOption>[
      for (final PlanTemplateOption o in controller.templates)
        if (!o.isCuraOneExample) o,
    ];
    final String? chosen = controller.form.templateId;
    final int total = 1 + examples.length + own.length;
    int index = 0;

    Widget row(PlanTemplateOption o) {
      final int position = index++;
      final String summary = SP.templateSummary(
        o.injuryLabel,
        o.phaseCount,
        o.itemCount,
      );
      return Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s2),
        child: ChoiceRow(
          title: o.name,
          subtitle: summary,
          selected: chosen == o.id,
          autofocus: chosen == o.id,
          semanticLabel: SP.choicePosition(o.name, summary, position, total),
          trailing: o.isCuraOneExample
              ? InfoChip(icon: CuraIcons.info, label: SP.exampleChip)
              : null,
          onSelected: () => onPicked(o),
        ),
      );
    }

    Widget group(String title, List<PlanTemplateOption> items) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: CuraSpace.s3),
          Semantics(
            header: true,
            child: Text(title, style: t.secondary.copyWith(color: col.text2)),
          ),
          const SizedBox(height: CuraSpace.s2),
          for (final PlanTemplateOption o in items) row(o),
        ],
      );
    }

    final int nonePosition = index++;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: CuraSpace.s2),
          child: ChoiceRow(
            title: SP.templateWithout,
            subtitle: SP.templateEmptyPlan,
            selected: chosen == null,
            autofocus: chosen == null,
            semanticLabel: SP.choicePosition(
              SP.templateWithout,
              SP.templateEmptyPlan,
              nonePosition,
              total,
            ),
            onSelected: () => onPicked(null),
          ),
        ),
        if (examples.isNotEmpty) group(SP.templateGroupExamples, examples),
        if (own.isNotEmpty) group(SP.templateGroupPractice, own),
      ],
    );
  }
}
