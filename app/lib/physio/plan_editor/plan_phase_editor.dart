// Phase bearbeiten (Ergänzung 6, 9.3): Inhalt des Panels „Phase bearbeiten“.
// Titel, geplante Wochen (1 bis 52), „Aktuelle Phase“ (lässt sich nur
// einschalten; die Phase davor verliert den Status), Reihenfolge der Phase
// und „Phase löschen“. Rückt die aktuelle Phase vor und lässt Phasen aus,
// steht der Hinweis „wird übersprungen“ im Panel. Änderungen gelten sofort im
// Entwurf.
import 'dart:convert';

import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/plan_draft.dart';
import '../../logic/plan_validation.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/switch_row.dart';
import '../state/plan_edit_controller.dart';
import 'plan_editor_text.dart';
import 'plan_number_field.dart';

/// Phase, in der beim Öffnen des Panels ein Feld den Fokus bekommt.
enum PhaseField { title, weeks }

class PlanPhaseEditor extends StatefulWidget {
  const PlanPhaseEditor({
    super.key,
    required this.controller,
    required this.phaseId,
    required this.onDelete,
    required this.onClose,
    this.autofocusTitle = false,
    this.initialFocus,
  });

  final PlanEditController controller;
  final String phaseId;

  /// Fragt nach und löscht; `true`, wenn gelöscht wurde.
  final Future<bool> Function() onDelete;
  final VoidCallback onClose;

  /// Neue Phase: der Titel hat den Anfangsfokus.
  final bool autofocusTitle;
  final PhaseField? initialFocus;

  @override
  State<PlanPhaseEditor> createState() => _PlanPhaseEditorState();
}

class _PlanPhaseEditorState extends State<PlanPhaseEditor> {
  late final TextEditingController _title;
  late final TextEditingController _weeks;
  final FocusNode _titleNode = FocusNode(debugLabel: 'Phase Titel');
  final FocusNode _weeksNode = FocusNode(debugLabel: 'Phase Wochen');
  bool _goneSent = false;

  PlanEditController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    final DraftPhase? p = _c.draft?.phaseById(widget.phaseId);
    _title = TextEditingController(text: p?.title ?? '');
    _weeks = TextEditingController(
      text: p == null || p.plannedWeeks <= 0 ? '' : '${p.plannedWeeks}',
    );
    final PhaseField? f =
        widget.initialFocus ??
        (widget.autofocusTitle ? PhaseField.title : null);
    if (f != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        (f == PhaseField.title ? _titleNode : _weeksNode).requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _weeks.dispose();
    _titleNode.dispose();
    _weeksNode.dispose();
    super.dispose();
  }

  String? _baselineCurrent(PlanDraft d) {
    try {
      final Object? j = jsonDecode(d.baseline);
      if (j is Map<String, Object?>) return j['current_phase_id'] as String?;
    } on FormatException {
      return null;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (BuildContext context, _) {
        final PlanDraft? d = _c.draft;
        final DraftPhase? p = d?.phaseById(widget.phaseId);
        if (d == null || p == null) {
          if (!_goneSent) {
            _goneSent = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) widget.onClose();
            });
          }
          return const SizedBox.shrink();
        }
        _goneSent = false;
        return _form(context, d, p);
      },
    );
  }

  Widget _form(BuildContext context, PlanDraft d, DraftPhase p) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool locked = !_c.canEdit;
    final bool attempted = _c.validation != null;
    final int index = d.phases.indexWhere((DraftPhase x) => x.id == p.id);
    final bool current = d.currentPhaseId == p.id;
    final PlanValidation all = validatePlanDraft(d);
    String? issue(String field) {
      if (!attempted) return null;
      for (final PlanIssue i in all.forField(p.id, field)) {
        return issueMessage(i);
      }
      return null;
    }

    final PhaseSkipWarning? skip = phaseSkipWarning(
      d.phases,
      _baselineCurrent(d),
      d.currentPhaseId,
    );
    final bool showSkip = current && skip != null;
    final int items = d.itemsOfPhase(p.id).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CuraTextField(
          label: SP.phaseTitleLabel,
          controller: _title,
          focusNode: _titleNode,
          readOnly: locked,
          textInputAction: TextInputAction.next,
          onChanged: (String v) =>
              _c.edit((PlanDraft x) => x.updatePhase(p.id, title: v)),
        ),
        if (issue('title') != null) FieldHint(text: issue('title')!),
        const SizedBox(height: CuraSpace.s3),
        PlanNumberField(
          label: SP.plannedWeeksLabel,
          controller: _weeks,
          focusNode: _weeksNode,
          readOnly: locked,
          issueText: issue('plannedWeeks'),
          onChanged: (String v) => _c.edit(
            (PlanDraft x) =>
                x.updatePhase(p.id, plannedWeeks: parsePlanInt(v) ?? 0),
          ),
        ),
        const SizedBox(height: CuraSpace.s3),
        SwitchRow(
          title: SP.currentPhaseLabel,
          value: current,
          hint: current ? SP.keepOtherCurrent : null,
          onChanged: (bool on) {
            if (locked || !on) return;
            _c.edit((PlanDraft x) => x.setCurrentPhase(p.id));
          },
        ),
        if (showSkip) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          NoticeCard(
            kind: NoticeKind.info,
            message: SP.skipWarning(<String>[
              for (final String id in skip.passedPhaseIds)
                if (id != p.id) d.phaseById(id)?.title ?? '',
            ]),
          ),
        ],
        const SizedBox(height: CuraSpace.s4),
        Semantics(
          header: true,
          child: Text(
            SP.orderLabel,
            style: t.heading.copyWith(color: col.text1),
          ),
        ),
        const SizedBox(height: CuraSpace.s2),
        Row(
          children: <Widget>[
            Expanded(
              child: SecondaryButton(
                label: SP.moveUp,
                icon: CuraIcons.arrowUp,
                semanticLabel: index <= 0 ? SP.moveUpAtStart : SP.moveUp,
                onPressed: !locked && index > 0
                    ? () =>
                          _c.edit((PlanDraft x) => x.movePhase(p.id, index - 1))
                    : null,
              ),
            ),
            const SizedBox(width: CuraSpace.s2),
            Expanded(
              child: SecondaryButton(
                label: SP.moveDown,
                icon: CuraIcons.arrowDown,
                semanticLabel: index >= d.phases.length - 1
                    ? SP.moveDownAtEnd
                    : SP.moveDown,
                onPressed: !locked && index < d.phases.length - 1
                    ? () =>
                          _c.edit((PlanDraft x) => x.movePhase(p.id, index + 1))
                    : null,
              ),
            ),
          ],
        ),
        if (!_c.readOnly) ...<Widget>[
          const SizedBox(height: CuraSpace.s6),
          SecondaryButton(
            label: SP.deletePhase,
            icon: CuraIcons.trash,
            semanticHint: SP.deletePhaseBody(items),
            onPressed: locked
                ? null
                : () async {
                    if (await widget.onDelete()) widget.onClose();
                  },
          ),
        ],
        const SizedBox(height: CuraSpace.s4),
      ],
    );
  }
}
