// Abschnitt „Zuweisen“ des Baukastens (Brief E-V3-12, 4.7): optional, beim
// Speichern bekommen die gewählten Patienten die Übung am Ende der gewählten
// Phase ihres Plans. Alles oder nichts: scheitert ein Patient, wird bei keinem
// etwas geändert. „Damit anfangen“ ist ein Schalter für alle; aus, braucht die
// Übung „Ab Datum“ oder „Mit Phase“. Die Wirkung steht je Patient als Satz
// („Phase 2 · Belastung · ab sofort“).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart';
import '../../logic/exercise_assignment.dart';
import '../../logic/physio_error_kind.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/choice_card.dart';
import '../../ui/components/choice_row.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_pressable.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/settings_row.dart';
import '../../ui/components/switch_row.dart';
import '../../ui/routes/cura_date_picker.dart';
import '../state/exercise_edit_controller.dart';
import '../state/physio_scope.dart';

AssignTarget? _targetOf(Iterable<AssignTarget> targets, String id) {
  for (final AssignTarget t in targets) {
    if (t.patientId == id) return t;
  }
  return null;
}

String _blockText(AssignBlock b) => switch (b) {
  AssignBlock.noActiveInjury => SP.exBlockNoInjury,
  AssignBlock.planWithoutPhase => SP.exBlockNoPhase,
  AssignBlock.accessDeleted => SP.exBlockAccess,
  AssignBlock.deleting => SP.exBlockDeleting,
};

/// Zeile der Prüfliste zu einer Verletzung der Zuweisung.
String assignIssueLine(AssignIssue i, List<AssignTarget> targets) {
  final String name = i.patientId == null
      ? ''
      : _targetOf(targets, i.patientId!)?.displayName ?? '';
  return switch (i.code) {
    AssignIssueCode.releaseKindMissing => SP.exIssueRelease,
    AssignIssueCode.dateMissing => SP.exIssueDate,
    AssignIssueCode.datePast => SP.exIssueDatePast,
    AssignIssueCode.phaseUnknown => SP.exIssuePatient(name),
    AssignIssueCode.patientBlocked ||
    AssignIssueCode.patientUnknown => SP.exIssuePatientBlocked(name),
    AssignIssueCode.tooMany => SP.exAssignFailedFallback,
  };
}

String _reasonOf(PhysioErrorKind k) => switch (k) {
  PhysioErrorKind.noPhase => SP.exReasonNoPhase,
  PhysioErrorKind.planClosed => SP.exReasonPlanClosed,
  PhysioErrorKind.foreignId => SP.exReasonPhaseGone,
  PhysioErrorKind.notAllowed => SP.exReasonForeign,
  PhysioErrorKind.invalidRelease => SP.exReasonDatePast,
  _ => SP.exReasonOther,
};

/// Eine Zeile je abgelehntem Patienten („Jonas Keller: Der Plan ist
/// abgeschlossen“).
List<String> assignErrorLines(ExerciseEditController c) => <String>[
  for (final MapEntry<String, PhysioErrorKind> e
      in c.assignPatientErrors.entries)
    SP.exAssignReasonLine(
      _targetOf(c.targets, e.key)?.displayName ?? '',
      _reasonOf(e.value),
    ),
];

class ExerciseAssignSection extends StatelessWidget {
  const ExerciseAssignSection({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.showIssues,
    required this.onAnnounce,
  });

  final ExerciseEditController controller;
  final FocusNode focusNode;
  final bool showIssues;
  final ValueChanged<String> onAnnounce;

  ExerciseEditController get c => controller;

  /// „Phase 2 · Belastung · ab sofort“; `null`, wenn die Phase fehlt.
  String? _effectLine(BuildContext context, AssignTarget t) {
    final AssignEntry? e = c.assignment.entryOf(t.patientId);
    final AssignPhase? p = t.phaseById(e?.phaseId);
    final AssignEffect? effect = c.assignment.effectFor(t);
    if (p == null || effect == null) return null;
    final String tail = switch (effect) {
      AssignEffect.visibleNow => SP.exEffectNow,
      AssignEffect.visibleWhenPhaseReached => SP.exEffectLater(p.position + 1),
      AssignEffect.inEarlierPhase => SP.exEffectEarlier,
      AssignEffect.preparedOnDate =>
        c.assignment.releaseOn == null
            ? SP.exEffectNoDate
            : SP.exEffectDate(_day(context, c.assignment.releaseOn!)),
      AssignEffect.preparedWithPhase => SP.exEffectPhase(p.position + 1),
    };
    return SP.exAssignLine(p.position + 1, p.title, tail);
  }

  String _day(BuildContext context, LocalDay d) {
    final int year = PhysioScope.of(context).clock().year;
    return SP.dateShort(d.year, d.month, d.day, year);
  }

  Future<void> _pickPatients(BuildContext context) {
    return showFormPanel<void>(
      context: context,
      title: SP.exPatientsTitle,
      trigger: focusNode,
      bodyBuilder: (BuildContext panel) => _PatientPanel(controller: c),
      footerBuilder: (BuildContext panel) => ListenableBuilder(
        listenable: c,
        builder: (BuildContext panel, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: CuraSpace.s2),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  SP.exSelectedCount(c.assignment.count),
                  style: CuraTypography.of(panel).secondary
                      .copyWith(color: CuraColors.of(panel).text2),
                ),
              ),
            ),
            PrimaryButton(
              label: SP.exApply,
              onPressed: () => Navigator.of(panel).maybePop(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPhase(BuildContext context, AssignTarget t) {
    return showFormPanel<void>(
      context: context,
      title: SP.exPhaseOf(t.displayName),
      bodyBuilder: (BuildContext panel) => ListenableBuilder(
        listenable: c,
        builder: (BuildContext panel, _) {
          final String? current = c.assignment.entryOf(t.patientId)?.phaseId;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < t.phases.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: CuraSpace.s2),
                ChoiceRow(
                  title: SP.phaseValue(
                    t.phases[i].position + 1,
                    t.phases[i].title,
                  ),
                  subtitle: t.phases[i].id == t.currentPhaseId
                      ? SP.currentPhaseMark
                      : null,
                  selected: t.phases[i].id == current,
                  semanticLabel: SP.optionLabel(
                    SP.phaseValue(t.phases[i].position + 1, t.phases[i].title),
                    t.phases[i].id == t.currentPhaseId,
                    i,
                    t.phases.length,
                  ),
                  onSelected: () {
                    c.updateAssignment(
                      (ExerciseAssignment a) => a.setPhase(t, t.phases[i].id),
                    );
                    Navigator.of(panel).maybePop();
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime now = PhysioScope.of(context).clock();
    final LocalDay today = LocalDay.from(now);
    final LocalDay? have = c.assignment.releaseOn;
    final DateTime? picked = await showCuraDatePicker(
      context: context,
      initialDate: have == null
          ? DateTime(today.year, today.month, today.day)
          : DateTime(have.year, have.month, have.day),
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 2, today.month, today.day),
      // „Heute“-Markierung folgt der injizierten Uhr, nicht DateTime.now().
      currentDate: DateTime(today.year, today.month, today.day),
    );
    if (picked == null) return;
    c.updateAssignment(
      (ExerciseAssignment a) =>
          a.withReleaseOn(LocalDay(picked.year, picked.month, picked.day)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final ExerciseAssignment a = c.assignment;
    final List<Widget> out = <Widget>[
      Text(SP.exAssignHelp, style: t.secondary.copyWith(color: colors.text2)),
      const SizedBox(height: CuraSpace.s3),
    ];
    switch (c.targetsState) {
      case ExerciseTargetsState.initial:
      case ExerciseTargetsState.loading:
        out.add(
          Semantics(
            liveRegion: true,
            child: Text(
              SP.exTargetsLoading,
              style: t.secondary.copyWith(color: colors.text2),
            ),
          ),
        );
        return _wrap(out);
      case ExerciseTargetsState.error:
        out.add(
          NoticeCard(
            kind: NoticeKind.error,
            icon: c.targetsError == PhysioErrorKind.offline
                ? CuraIcons.wifiOff
                : null,
            title: SP.exTargetsFailed,
            message: '',
            action: SecondaryButton(label: SP.retry, onPressed: c.loadTargets),
          ),
        );
        return _wrap(out);
      case ExerciseTargetsState.ready:
        break;
    }
    if (c.targets.isEmpty) {
      out.add(
        Text(SP.exNoPatients, style: t.body.copyWith(color: colors.text2)),
      );
      return _wrap(out);
    }
    out.add(
      SecondaryButton(
        label: a.isEmpty ? SP.exPatientsPick : SP.exPatientsChange,
        focusNode: focusNode,
        onPressed: c.canEdit ? () => _pickPatients(context) : null,
      ),
    );
    if (!a.isEmpty) {
      out
        ..add(const SizedBox(height: CuraSpace.s2))
        ..add(
          Text(
            SP.exSelectedCount(a.count),
            style: t.secondary.copyWith(color: colors.text2),
          ),
        );
      for (final AssignEntry e in a.entries) {
        final AssignTarget? target = _targetOf(c.targets, e.patientId);
        if (target == null) continue;
        final PhysioErrorKind? err = c.assignPatientErrors[e.patientId];
        // Fehlt die Phase, steht der Grund an ihrer Stelle (nicht zweimal
        // „fehlt“); sonst die Wirkung als Satz.
        final String? effect = _effectLine(context, target);
        final String reason = err == null ? SP.exPhaseMissing : _reasonOf(err);
        out
          ..add(const SizedBox(height: CuraSpace.s1))
          ..add(
            _AssignRow(
              name: target.displayName,
              line: effect ?? reason,
              onPressed: target.phases.length > 1 && c.canEdit
                  ? () => _pickPhase(context, target)
                  : null,
            ),
          );
        if (err != null && effect != null) {
          out.add(FieldHint(text: _reasonOf(err)));
        }
      }
      out
        ..add(const SizedBox(height: CuraSpace.s4))
        ..add(
          SwitchRow(
            flush: true,
            title: SP.exStartNow,
            hint: a.startNow ? SP.exStartNowOn : SP.exStartNowOff,
            value: a.startNow,
            onChanged: (bool v) =>
                c.updateAssignment((ExerciseAssignment x) => x.withStartNow(v)),
          ),
        );
      if (!a.startNow) {
        out
          ..add(const SizedBox(height: CuraSpace.s3))
          ..add(
            ChoiceCard(
              title: SP.releaseOnDate,
              selected: a.releaseKind == AssignReleaseKind.onDate,
              index: 0,
              total: 2,
              onSelected: () => c.updateAssignment(
                (ExerciseAssignment x) =>
                    x.withReleaseKind(AssignReleaseKind.onDate),
              ),
            ),
          )
          ..add(const SizedBox(height: CuraSpace.s2))
          ..add(
            ChoiceCard(
              title: SP.releaseWithPhase,
              detail: SP.exWithPhaseExplain,
              selected: a.releaseKind == AssignReleaseKind.withPhase,
              index: 1,
              total: 2,
              onSelected: () => c.updateAssignment(
                (ExerciseAssignment x) =>
                    x.withReleaseKind(AssignReleaseKind.withPhase),
              ),
            ),
          );
        if (a.releaseKind == AssignReleaseKind.onDate) {
          out
            ..add(const SizedBox(height: CuraSpace.s2))
            ..add(
              SettingsRow(
                title: SP.dateLabel,
                value: a.releaseOn == null
                    ? SP.exDateMissingShort
                    : _day(context, a.releaseOn!),
                onPressed: () => _pickDate(context),
              ),
            );
        }
      }
      out
        ..add(const SizedBox(height: CuraSpace.s3))
        ..add(
          Text(
            SP.exWillAssign(a.count),
            style: t.secondary.copyWith(color: colors.text2),
          ),
        );
    }
    return _wrap(out);
  }

  Widget _wrap(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

/// Panel „Patienten“: Suche und Auswahl mehrerer Patienten; Nicht wählbare
/// stehen mit dem Grund da.
class _PatientPanel extends StatefulWidget {
  const _PatientPanel({required this.controller});

  final ExerciseEditController controller;

  @override
  State<_PatientPanel> createState() => _PatientPanelState();
}

class _PatientPanelState extends State<_PatientPanel> {
  final TextEditingController _query = TextEditingController();

  ExerciseEditController get c => widget.controller;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _toggle(AssignTarget t) {
    final bool on = c.assignment.isSelected(t.patientId);
    c.updateAssignment(
      (ExerciseAssignment a) => on ? a.deselect(t.patientId) : a.select(t),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String q = _query.text.trim().toLowerCase();
    return ListenableBuilder(
      listenable: c,
      builder: (BuildContext context, _) {
        final List<AssignTarget> shown = <AssignTarget>[
          for (final AssignTarget t in c.targets)
            if (q.isEmpty || t.displayName.toLowerCase().contains(q)) t,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            CuraTextField(
              label: SP.exSearchPatient,
              controller: _query,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: CuraSpace.s3),
            for (int i = 0; i < shown.length; i++)
              _row(shown[i], i, shown.length),
          ],
        );
      },
    );
  }

  Widget _row(AssignTarget t, int index, int total) {
    final bool selected = c.assignment.isSelected(t.patientId);
    final AssignBlock? block = t.block;
    final String? line = block != null
        ? _blockText(block)
        : (t.alreadyInPlan ? SP.exAlreadyInPlan : t.injuryLabel);
    return ChoiceRow.multi(
      flush: true,
      title: t.displayName,
      subtitle: line,
      selected: selected,
      semanticLabel: SP.exPatientRowLabel(
        t.displayName,
        line,
        selected,
        index,
        total,
      ),
      onSelected: block == null ? () => _toggle(t) : null,
    );
  }
}

/// Zeile je Patient im Abschnitt „Zuweisen“: Name `bodyStrong`, darunter die
/// Wirkung als Satz („Phase 2 · Belastung · ab sofort“) bzw. der Grund; bei
/// mehreren Phasen ein Tipp zum Ändern (Chevron). Linksbündig mit den
/// Überschriften (kein Einzug).
class _AssignRow extends StatelessWidget {
  const _AssignRow({
    required this.name,
    required this.line,
    required this.onPressed,
  });

  final String name;
  final String line;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraPressable(
      onPressed: onPressed,
      ringRadius: CuraRadius.control,
      semanticLabel: SP.exAssignRowLabel(name, line, onPressed != null),
      builder: (BuildContext context, bool pressed) => DecoratedBox(
        decoration: BoxDecoration(
          color: pressed ? c.raised : null,
          borderRadius: BorderRadius.circular(CuraRadius.control),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CuraSize.settingsRow),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(name, style: t.bodyStrong.copyWith(color: c.text1)),
                      Text(line, style: t.secondary.copyWith(color: c.text2)),
                    ],
                  ),
                ),
                if (onPressed != null) ...<Widget>[
                  const SizedBox(width: CuraSpace.s2),
                  CuraIcon(
                    CuraIcons.chevronRight,
                    color: c.text2,
                    size: CuraIconSize.row,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
