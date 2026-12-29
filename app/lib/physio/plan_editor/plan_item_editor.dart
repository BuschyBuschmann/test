// Position im Plan bearbeiten (Ergänzung 6, 9.3): der Inhalt des Panels „Übung
// im Plan“ (Sheet am Handy, Seitenpanel 840 bis 1023 dp) und der rechten
// Spalte ab 1024 dp. Felder von oben nach unten: Reihenfolge, Sätze,
// Wiederholungen, Dauer je Satz, Gewicht, Pause, Schätzung, Belastungshinweis,
// Phase, Freischaltung, Rolle, „Übung entfernen“. Änderungen gelten sofort im
// Entwurf (kein eigener Speichern-Knopf). Leere Zahlenfelder gelten als nicht
// vorgegeben. Nur lesen (abgeschlossener Plan) zeigt dieselben Werte ohne
// Bedienung.
import 'package:flutter/services.dart' show TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart' show LocalDay;
import '../../logic/framework.dart' show Release;
import '../../logic/plan_draft.dart';
import '../../logic/plan_validation.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/choice_card.dart';
import '../../ui/components/choice_row.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/settings_row.dart';
import '../../ui/routes/cura_date_picker.dart';
import '../shell/physio_chrome.dart' show physioLargeText;
import '../state/plan_edit_controller.dart';
import 'plan_editor_text.dart';
import 'plan_number_field.dart';
import 'plan_pickers.dart';

/// Felder, zu denen die Prüfliste springt.
enum PlanField {
  phaseTitle,
  phaseWeeks,
  sets,
  reps,
  duration,
  weight,
  pause,
  loadNote,
  phase,
  releaseDate,
  releasePhase,
  base,
}

class PlanItemEditor extends StatefulWidget {
  const PlanItemEditor({
    super.key,
    required this.controller,
    required this.itemId,
    required this.modes,
    required this.today,
    required this.onMoveBy,
    required this.onRemove,
    required this.onClose,
    this.initialFocus,
  });

  final PlanEditController controller;
  final String itemId;

  /// Gemerkte Freischaltungs-Wahl je Position (gehört der Seite, damit die
  /// Prüfliste „Datum fehlt“ bzw. „Phase fehlt“ genau benennen kann).
  final Map<String, ReleaseMode> modes;
  final LocalDay today;

  /// „Nach oben“ (-1) und „Nach unten“ (+1).
  final ValueChanged<int> onMoveBy;

  /// Fragt nach und entfernt; `true`, wenn die Position entfernt wurde.
  final Future<bool> Function() onRemove;

  /// Schließt das Panel bzw. kehrt in der Spalte zur Liste zurück (auch wenn
  /// die Position nicht mehr existiert).
  final VoidCallback onClose;
  final PlanField? initialFocus;

  @override
  State<PlanItemEditor> createState() => _PlanItemEditorState();
}

class _PlanItemEditorState extends State<PlanItemEditor> {
  final Map<PlanField, FocusNode> _nodes = <PlanField, FocusNode>{};
  late final TextEditingController _sets;
  late final TextEditingController _reps;
  late final TextEditingController _duration;
  late final TextEditingController _weight;
  late final TextEditingController _pause;
  late final TextEditingController _note;
  late bool _variantChosen;
  bool _goneSent = false;

  PlanEditController get _c => widget.controller;

  FocusNode _node(PlanField f) =>
      _nodes.putIfAbsent(f, () => FocusNode(debugLabel: 'Position ${f.name}'));

  @override
  void initState() {
    super.initState();
    final DraftItem? i = _c.draft?.itemById(widget.itemId);
    _sets = TextEditingController(text: i?.sets?.toString() ?? '');
    _reps = TextEditingController(text: i?.reps?.toString() ?? '');
    _duration = TextEditingController(text: i?.durationSec?.toString() ?? '');
    _weight = TextEditingController(
      text: i?.weightKg == null ? '' : SP.weightText(i!.weightKg!),
    );
    _pause = TextEditingController(text: i?.pauseSec?.toString() ?? '');
    _note = TextEditingController(text: i?.loadNote ?? '');
    _variantChosen = i?.easierVariantOf != null;
    final PlanField? f = widget.initialFocus;
    if (f != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _node(_focusTarget(f)).requestFocus();
      });
    }
  }

  PlanField _focusTarget(PlanField f) {
    if (f != PlanField.releaseDate && f != PlanField.releasePhase) return f;
    final DraftItem? i = _c.draft?.itemById(widget.itemId);
    if (i == null) return f;
    return releaseModeOf(i, widget.modes[i.id]) == ReleaseMode.phase
        ? PlanField.releasePhase
        : PlanField.releaseDate;
  }

  @override
  void dispose() {
    for (final TextEditingController t in <TextEditingController>[
      _sets,
      _reps,
      _duration,
      _weight,
      _pause,
      _note,
    ]) {
      t.dispose();
    }
    for (final FocusNode n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  // --- Änderungen ----------------------------------------------------------

  void _update(DraftItem Function(DraftItem) change) =>
      _c.edit((PlanDraft d) => d.updateItem(widget.itemId, change));

  Future<void> _pickPhase(DraftItem item) async {
    final PlanDraft d = _c.draft!;
    final String? id = await pickPhase(
      context: context,
      title: SP.phaseLabel,
      phases: d.phases,
      selectedId: item.phaseId,
      trigger: _node(PlanField.phase),
    );
    if (id == null || id == item.phaseId || !mounted) return;
    _c.edit((PlanDraft x) => x.moveItemToPhase(widget.itemId, id));
  }

  void _chooseRelease(DraftItem item, ReleaseMode m) {
    widget.modes[item.id] = m;
    _update(
      (DraftItem i) => switch (m) {
        ReleaseMode.now => i.copyWith(
          release: Release.active,
          releaseOn: null,
          releaseWithPhaseId: null,
        ),
        ReleaseMode.date => i.copyWith(
          release: Release.prepared,
          releaseWithPhaseId: null,
        ),
        ReleaseMode.phase => i.copyWith(
          release: Release.prepared,
          releaseOn: null,
        ),
      },
    );
  }

  Future<void> _pickDate(DraftItem item) async {
    final LocalDay base = item.releaseOn ?? widget.today;
    final DateTime? d = await showCuraDatePicker(
      context: context,
      initialDate: DateTime(base.year, base.month, base.day),
      firstDate: DateTime(widget.today.year - 1),
      lastDate: DateTime(widget.today.year + 2, 12, 31),
      currentDate: DateTime(
        widget.today.year,
        widget.today.month,
        widget.today.day,
      ),
    );
    if (d == null || !mounted) return;
    _update(
      (DraftItem i) => i.copyWith(releaseOn: LocalDay(d.year, d.month, d.day)),
    );
    _node(PlanField.releaseDate).requestFocus();
  }

  Future<void> _pickReleasePhase(DraftItem item) async {
    final String? id = await pickPhase(
      context: context,
      title: SP.releaseWithPhase,
      phases: _c.draft!.phases,
      selectedId: item.releaseWithPhaseId,
      trigger: _node(PlanField.releasePhase),
    );
    if (id == null || !mounted) return;
    _update((DraftItem i) => i.copyWith(releaseWithPhaseId: id));
  }

  Future<void> _pickBase(DraftItem item, List<DraftItem> candidates) async {
    final PlanDraft d = _c.draft!;
    final String? id = await pickBase(
      context: context,
      options: <(String, String)>[
        for (final DraftItem i in candidates) (i.id, _nameOf(i)),
      ],
      selectedId: item.easierVariantOf,
      trigger: _node(PlanField.base),
    );
    if (id == null || !mounted) return;
    if (d.itemById(widget.itemId) == null) return;
    _c.edit((PlanDraft x) => x.setEasierVariant(widget.itemId, id));
  }

  String _nameOf(DraftItem i) =>
      _c.exercise(i.exerciseId)?.name ?? SP.unknownExercise;

  void _gone() {
    if (_goneSent) return;
    _goneSent = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onClose();
    });
  }

  // --- Bausteine -------------------------------------------------------------

  Widget _label(BuildContext context, String text) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      header: true,
      child: Text(text, style: t.heading.copyWith(color: c.text1)),
    );
  }

  Widget _pair(bool sideBySide, Widget a, Widget b) {
    if (!sideBySide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          a,
          const SizedBox(height: CuraSpace.s3),
          b,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: a),
        const SizedBox(width: CuraSpace.s3),
        Expanded(child: b),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (BuildContext context, _) {
        final PlanDraft? d = _c.draft;
        final DraftItem? item = d?.itemById(widget.itemId);
        if (d == null || item == null) {
          _gone();
          return const SizedBox.shrink();
        }
        _goneSent = false;
        return _form(context, d, item);
      },
    );
  }

  Widget _form(BuildContext context, PlanDraft d, DraftItem item) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool readOnly = _c.readOnly;
    final bool locked = !_c.canEdit;
    final PlanValidation all = validatePlanDraft(d);
    final bool attempted = _c.validation != null;
    final ReleaseMode? remembered = widget.modes[item.id];
    final ReleaseMode mode = releaseModeOf(item, remembered);

    String? issue(String field, {bool always = false}) {
      for (final PlanIssue i in all.forField(item.id, field)) {
        if (attempted || always) return issueMessage(i, mode: remembered);
      }
      return null;
    }

    final List<DraftItem> inPhase = d.itemsOfPhase(item.phaseId);
    final int index = inPhase.indexWhere((DraftItem i) => i.id == item.id);
    final int phaseIndex = d.phases.indexWhere(
      (DraftPhase p) => p.id == item.phaseId,
    );
    final DraftPhase? phase = phaseIndex < 0 ? null : d.phases[phaseIndex];
    final List<DraftItem> variants = <DraftItem>[
      for (final DraftItem i in d.items)
        if (i.easierVariantOf == item.id) i,
    ];
    final List<DraftItem> candidates = <DraftItem>[
      for (final DraftItem i in inPhase)
        if (i.id != item.id && i.easierVariantOf == null) i,
    ];
    final DraftItem? base = item.easierVariantOf == null
        ? null
        : d.itemById(item.easierVariantOf!);
    final bool wantsVariant = _variantChosen || item.easierVariantOf != null;
    final bool large = physioLargeText(context);
    final DraftPhase? releasePhase = item.releaseWithPhaseId == null
        ? null
        : d.phaseById(item.releaseWithPhaseId!);
    final int releasePhaseNo = releasePhase == null
        ? 0
        : d.phases.indexOf(releasePhase) + 1;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final bool pair =
            box.maxWidth >= CuraPhysioDim.planFieldPairMinWidth && !large;
        final bool tilesRow =
            box.maxWidth >= CuraPhysioDim.planTilesRowMinWidth && !large;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!readOnly) ...<Widget>[
              _label(context, SP.orderLabel),
              const SizedBox(height: CuraSpace.s2),
              _pair(
                pair,
                SecondaryButton(
                  label: SP.moveUp,
                  icon: CuraIcons.arrowUp,
                  semanticLabel: index <= 0 ? SP.moveUpAtStart : SP.moveUp,
                  onPressed: !locked && index > 0
                      ? () => widget.onMoveBy(-1)
                      : null,
                ),
                SecondaryButton(
                  label: SP.moveDown,
                  icon: CuraIcons.arrowDown,
                  semanticLabel: index < 0 || index >= inPhase.length - 1
                      ? SP.moveDownAtEnd
                      : SP.moveDown,
                  onPressed: !locked && index >= 0 && index < inPhase.length - 1
                      ? () => widget.onMoveBy(1)
                      : null,
                ),
              ),
              const SizedBox(height: CuraSpace.s4),
            ],
            _pair(
              pair,
              PlanNumberField(
                label: SP.setsLabel,
                controller: _sets,
                focusNode: _node(PlanField.sets),
                readOnly: locked,
                issueText: issue('sets', always: true),
                onChanged: (String v) =>
                    _update((DraftItem i) => i.copyWith(sets: parsePlanInt(v))),
              ),
              PlanNumberField(
                label: SP.repsLabel,
                controller: _reps,
                focusNode: _node(PlanField.reps),
                readOnly: locked,
                issueText: issue('reps', always: true),
                onChanged: (String v) =>
                    _update((DraftItem i) => i.copyWith(reps: parsePlanInt(v))),
              ),
            ),
            const SizedBox(height: CuraSpace.s3),
            _pair(
              pair,
              PlanNumberField(
                label: SP.durationLabel,
                controller: _duration,
                focusNode: _node(PlanField.duration),
                readOnly: locked,
                issueText: issue('durationSec', always: true),
                onChanged: (String v) => _update(
                  (DraftItem i) => i.copyWith(durationSec: parsePlanInt(v)),
                ),
              ),
              PlanNumberField(
                label: SP.weightLabel,
                controller: _weight,
                focusNode: _node(PlanField.weight),
                readOnly: locked,
                decimal: true,
                issueText: issue('weightKg', always: true),
                onChanged: (String v) => _update(
                  (DraftItem i) => i.copyWith(weightKg: parsePlanWeight(v)),
                ),
              ),
            ),
            const SizedBox(height: CuraSpace.s3),
            // Im Lesemodus (abgeschlossener Plan) keine leeren Eingabefelder
            // und kein Eingabehinweis: nur, was vorgegeben ist.
            if (!readOnly || item.pauseSec != null) ...<Widget>[
              _pair(
                pair,
                PlanNumberField(
                  label: SP.pauseLabel,
                  controller: _pause,
                  focusNode: _node(PlanField.pause),
                  readOnly: locked,
                  issueText: issue('pauseSec', always: true),
                  textInputAction: TextInputAction.next,
                  onChanged: (String v) => _update(
                    (DraftItem i) => i.copyWith(pauseSec: parsePlanInt(v)),
                  ),
                ),
                const SizedBox.shrink(),
              ),
              const SizedBox(height: CuraSpace.s2),
            ],
            if (!readOnly) ...<Widget>[
              Text(
                SP.leaveEmptyHint,
                style: t.secondary.copyWith(color: col.text2),
              ),
            ],
            const SizedBox(height: CuraSpace.s1),
            Text(
              SP.durationApprox(planItemMinutes(item)),
              style: t.secondary.copyWith(color: col.text1),
            ),
            const SizedBox(height: CuraSpace.s4),
            if (!readOnly || (item.loadNote ?? '').isNotEmpty) ...<Widget>[
              CuraTextField(
                label: SP.loadNoteLabel,
                controller: _note,
                focusNode: _node(PlanField.loadNote),
                readOnly: locked,
                startLines: 3,
                growLines: 6,
                keyboardType: TextInputType.multiline,
                onChanged: (String v) => _update(
                  (DraftItem i) => i.copyWith(loadNote: v.isEmpty ? null : v),
                ),
              ),
              const SizedBox(height: CuraSpace.s4),
            ],
            SettingsRow(
              title: SP.phaseLabel,
              value: phase == null
                  ? null
                  : SP.phaseValue(phaseIndex + 1, phase.title),
              focusNode: _node(PlanField.phase),
              onPressed: locked || d.phases.length < 2
                  ? null
                  : () => _pickPhase(item),
            ),
            const SizedBox(height: CuraSpace.s4),
            ..._releaseSection(
              context,
              d,
              item,
              mode,
              locked: locked,
              tilesRow: tilesRow,
              dateIssue: issue('release'),
              phaseIssue: issue('releaseWithPhaseId') ?? issue('release'),
              releasePhaseNo: releasePhaseNo,
              releasePhaseTitle: releasePhase?.title,
            ),
            const SizedBox(height: CuraSpace.s4),
            ..._roleSection(
              context,
              item,
              variants: variants,
              base: base,
              candidates: candidates,
              wantsVariant: wantsVariant,
              locked: locked,
              readOnly: readOnly,
              issueText: issue('easierVariantOf'),
            ),
            if (!readOnly) ...<Widget>[
              const SizedBox(height: CuraSpace.s6),
              SecondaryButton(
                label: SP.removeExercise,
                icon: CuraIcons.trash,
                onPressed: locked
                    ? null
                    : () async {
                        if (await widget.onRemove()) widget.onClose();
                      },
              ),
            ],
            const SizedBox(height: CuraSpace.s4),
          ],
        );
      },
    );
  }

  List<Widget> _releaseSection(
    BuildContext context,
    PlanDraft d,
    DraftItem item,
    ReleaseMode mode, {
    required bool locked,
    required bool tilesRow,
    required String? dateIssue,
    required String? phaseIssue,
    required int releasePhaseNo,
    required String? releasePhaseTitle,
  }) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    Widget tile(ReleaseMode m, String title, int index) => ChoiceCard(
      title: title,
      selected: mode == m,
      index: index + 1,
      total: ReleaseMode.values.length,
      onSelected: locked ? () {} : () => _chooseRelease(item, m),
    );
    final List<Widget> tiles = <Widget>[
      tile(ReleaseMode.now, SP.releaseNow, 0),
      tile(ReleaseMode.date, SP.releaseOnDate, 1),
      tile(ReleaseMode.phase, SP.releaseWithPhase, 2),
    ];
    final int year = widget.today.year;
    return <Widget>[
      _label(context, SP.releaseLabel),
      const SizedBox(height: CuraSpace.s2),
      if (tilesRow)
        // `IntrinsicHeight`: Im scrollenden Sheet ist die Höhe unbegrenzt; ohne
        // sie erzwingt `stretch` eine unendliche Höhe (Layoutfehler bei 839 dp
        // Breite, gefunden von der Matrix F2-7e).
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < tiles.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: CuraSpace.s2),
                Expanded(child: tiles[i]),
              ],
            ],
          ),
        )
      else
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < tiles.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: CuraSpace.s2),
              tiles[i],
            ],
          ],
        ),
      if (mode == ReleaseMode.date) ...<Widget>[
        const SizedBox(height: CuraSpace.s3),
        SettingsRow(
          title: SP.dateLabel,
          value: item.releaseOn == null
              ? null
              : SP.dateShort(
                  item.releaseOn!.year,
                  item.releaseOn!.month,
                  item.releaseOn!.day,
                  year,
                ),
          focusNode: _node(PlanField.releaseDate),
          onPressed: locked ? null : () => _pickDate(item),
        ),
        if (dateIssue != null) FieldHint(text: dateIssue),
      ],
      if (mode == ReleaseMode.phase) ...<Widget>[
        const SizedBox(height: CuraSpace.s3),
        SettingsRow(
          title: SP.phaseLabel,
          value: releasePhaseTitle == null
              ? null
              : SP.phaseValue(releasePhaseNo, releasePhaseTitle),
          focusNode: _node(PlanField.releasePhase),
          onPressed: locked || d.phases.isEmpty
              ? null
              : () => _pickReleasePhase(item),
        ),
        if (phaseIssue != null) FieldHint(text: phaseIssue),
      ],
      const SizedBox(height: CuraSpace.s2),
      Text(SP.releaseExplain, style: t.secondary.copyWith(color: col.text2)),
    ];
  }

  List<Widget> _roleSection(
    BuildContext context,
    DraftItem item, {
    required List<DraftItem> variants,
    required DraftItem? base,
    required List<DraftItem> candidates,
    required bool wantsVariant,
    required bool locked,
    required bool readOnly,
    required String? issueText,
  }) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    // Eine Basisübung zeigt ihre Variante nur lesend (Brief 9.3 Nr. 6).
    if (variants.isNotEmpty) {
      return <Widget>[
        _label(context, SP.roleLabel),
        const SizedBox(height: CuraSpace.s2),
        for (final DraftItem v in variants)
          Padding(
            padding: const EdgeInsets.only(bottom: CuraSpace.s1),
            child: Text(
              SP.hasVariantChip(_nameOf(v)),
              style: t.body.copyWith(color: col.text1),
            ),
          ),
      ];
    }
    return <Widget>[
      _label(context, SP.roleLabel),
      const SizedBox(height: CuraSpace.s2),
      ChoiceRow(
        title: SP.roleNormal,
        selected: !wantsVariant,
        onSelected: locked
            ? null
            : () {
                setState(() => _variantChosen = false);
                _c.edit((PlanDraft d) => d.clearEasierVariant(widget.itemId));
              },
        semanticLabel: SP.optionLabel(SP.roleNormal, !wantsVariant, 0, 2),
      ),
      ChoiceRow(
        title: SP.roleVariant,
        selected: wantsVariant,
        onSelected: locked ? null : () => setState(() => _variantChosen = true),
        semanticLabel: SP.optionLabel(SP.roleVariant, wantsVariant, 1, 2),
      ),
      if (wantsVariant) ...<Widget>[
        const SizedBox(height: CuraSpace.s2),
        SettingsRow(
          title: SP.baseLabel,
          value: base == null ? null : _nameOf(base),
          focusNode: _node(PlanField.base),
          onPressed: locked || candidates.isEmpty
              ? null
              : () => _pickBase(item, candidates),
        ),
        if (issueText != null)
          FieldHint(text: issueText)
        else if (base == null)
          Padding(
            padding: const EdgeInsets.only(top: CuraSpace.s2),
            child: Text(
              candidates.isEmpty ? SP.baseNone : SP.baseChoose,
              style: t.secondary.copyWith(color: col.text2),
            ),
          ),
        const SizedBox(height: CuraSpace.s2),
        Text(SP.variantExplain, style: t.secondary.copyWith(color: col.text2)),
      ],
    ];
  }
}
