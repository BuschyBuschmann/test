// Übungsliste des Plan-Editors (Ergänzung 6, 9.4): Suchfeld „Übung suchen“ und
// die Liste aus Katalog und Praxis. Am Handy (Sheet, Seitenpanel bis 1023 dp)
// ist die ganze Zeile das Ziel; am Rechner ab 1024 dp steht die Liste
// dauernd in der rechten Spalte, oben „Hinzufügen zu“ mit der Ziel-Phase und
// je Zeile ein Knopf „Hinzufügen“. Katalog und Praxis kommen mit dem Plan
// (`PlanEditData.exercises`), die Liste hat deshalb keinen eigenen
// Ladezustand.
import 'dart:async';

import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show ExerciseOption;
import '../../l10n/strings_physio_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_icon_button.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/exercise_pick_row.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/settings_row.dart';
import '../exercises/exercise_thumbnails.dart';
import '../state/plan_edit_controller.dart';

class PlanCatalog extends StatefulWidget {
  const PlanCatalog({
    super.key,
    required this.controller,
    required this.onPick,
    this.wide = false,
    this.canAdd = true,
    this.targetValue,
    this.onTargetTap,
    this.targetFocusNode,
    this.searchFocusNode,
  });

  final PlanEditController controller;
  final ValueChanged<ExerciseOption> onPick;

  /// Rechner ab 1024 dp: Knopf je Zeile statt Zeile als Ziel.
  final bool wide;

  /// Es gibt eine Phase, zu der hinzugefügt werden kann.
  final bool canAdd;

  /// Wert der Zeile „Hinzufügen zu“ (nur [wide]), z. B. „1 · Aufbau“.
  final String? targetValue;
  final VoidCallback? onTargetTap;
  final FocusNode? targetFocusNode;
  final FocusNode? searchFocusNode;

  @override
  State<PlanCatalog> createState() => _PlanCatalogState();
}

class _PlanCatalogState extends State<PlanCatalog> {
  final TextEditingController _query = TextEditingController();
  Timer? _announce;

  @override
  void dispose() {
    _announce?.cancel();
    _query.dispose();
    super.dispose();
  }

  List<ExerciseOption> _filtered(List<ExerciseOption> all) {
    final String q = _query.text.trim().toLowerCase();
    if (q.isEmpty) return all;
    return <ExerciseOption>[
      for (final ExerciseOption e in all)
        if (e.name.toLowerCase().contains(q)) e,
    ];
  }

  void _onQuery(String _) {
    setState(() {});
    _announce?.cancel();
    _announce = Timer(CuraPhysioDim.searchAnnounceDelay, () {
      if (!mounted) return;
      final List<ExerciseOption> all =
          widget.controller.data?.exercises ?? const <ExerciseOption>[];
      SemanticsService.sendAnnouncement(
        View.of(context),
        SP.resultCount(_filtered(all).length),
        Directionality.of(context),
      );
    });
  }

  void _clear() {
    _query.clear();
    setState(() {});
    widget.searchFocusNode?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<ExerciseOption> all =
        widget.controller.data?.exercises ?? const <ExerciseOption>[];
    final List<ExerciseOption> shown = _filtered(all);
    final String q = _query.text.trim();
    final bool canAdd = widget.canAdd && widget.controller.canEdit;
    final Widget body;
    if (all.isEmpty) {
      body = const NoticeCard(
        kind: NoticeKind.info,
        title: SP.catalogEmptyTitle,
        message: SP.catalogEmptyBody,
      );
    } else if (shown.isEmpty) {
      body = NoticeCard(
        kind: NoticeKind.info,
        title: SP.noMatchTitle,
        message: SP.exerciseNoMatchBody(q),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final ExerciseOption e in shown)
            _row(e, canAdd: canAdd, key: ValueKey<String>(e.id)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.wide) ...<Widget>[
          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              SP.catalogTitle,
              style: t.title.copyWith(color: c.text1),
            ),
          ),
          const SizedBox(height: CuraSpace.s3),
          if (widget.canAdd)
            SettingsRow(
              title: SP.addTo,
              value: widget.targetValue,
              focusNode: widget.targetFocusNode,
              onPressed: widget.onTargetTap,
            )
          else
            Text(
              SP.catalogNeedPhase,
              style: t.secondary.copyWith(color: c.text2),
            ),
          const SizedBox(height: CuraSpace.s2),
        ],
        CuraTextField(
          label: SP.searchExercise,
          showLabel: false,
          hintText: SP.searchExercise,
          controller: _query,
          focusNode: widget.searchFocusNode,
          textInputAction: TextInputAction.search,
          minHeight: CuraPhysioDim.searchHeight,
          leading: CuraIcon(CuraIcons.search, color: c.text2),
          trailing: _query.text.isEmpty
              ? null
              : CuraIconButton(
                  icon: CuraIcons.close,
                  tooltip: SP.searchClear,
                  onPressed: _clear,
                ),
          onChanged: _onQuery,
        ),
        const SizedBox(height: CuraSpace.s3),
        body,
        const SizedBox(height: CuraSpace.s4),
      ],
    );
  }

  Widget _row(ExerciseOption e, {required bool canAdd, Key? key}) {
    final String detail = SP.exerciseDetail(e.materials, e.locations);
    final String spoken = <String>[
      e.name,
      if (detail.isNotEmpty) detail,
      if (e.isExample) SP.exampleChip,
    ].join(SP.listJoin);
    final Widget row = ExercisePickRow(
      key: key,
      image: ExerciseThumbnailScope.imageOf(context, e.id),
      name: e.name,
      detail: detail.isEmpty ? null : detail,
      exampleLabel: e.isExample ? SP.exampleChip : null,
      semanticLabel: widget.wide ? spoken : SP.addNamedLong(spoken),
      onPressed: widget.wide || !canAdd ? null : () => widget.onPick(e),
      actionLabel: widget.wide ? SP.addAction : null,
      actionSemanticLabel: SP.addNamed(e.name),
      onAction: widget.wide && canAdd ? () => widget.onPick(e) : null,
    );
    // Das Titelbild wird erst geladen, wenn die Zeile zu sehen ist.
    return ThumbnailSight(
      key: key == null ? null : ValueKey<String>('sight-${e.id}'),
      exerciseId: e.id,
      child: row,
    );
  }
}
