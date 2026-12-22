// Panel „Plan-Vorlage“ (Brief E-V3-10, 7.1; E-V3-11, 6): Auswahl einer Vorlage
// für „Neuer Patient“ und „Neue Verletzung“. Die Seiten halten den Zustand und
// übergeben ihn; das Panel zeigt Laden, Fehler und die Liste („Ohne Vorlage“,
// Beispiele von CuraOne, Deine Praxis).
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show PlanTemplateOption;
import '../../l10n/strings_physio_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/choice_row.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/info_chip.dart';
import '../../ui/components/notice_card.dart';
import '../shell/physio_chrome.dart';
import '../state/new_patient_controller.dart' show TemplatesState;

class TemplatePanelBody extends StatelessWidget {
  const TemplatePanelBody({
    super.key,
    required this.state,
    required this.templates,
    required this.chosenId,
    required this.onRetry,
    required this.onPicked,
  });

  final TemplatesState state;
  final List<PlanTemplateOption> templates;

  /// Gewählte Vorlage; `null` = „Ohne Vorlage“.
  final String? chosenId;
  final VoidCallback onRetry;

  /// `null` = „Ohne Vorlage“.
  final ValueChanged<PlanTemplateOption?> onPicked;

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case TemplatesState.initial:
      case TemplatesState.loading:
        return const PhysioLoadingView(label: SP.templatesLoading, rows: 3);
      case TemplatesState.error:
        return NoticeCard(
          kind: NoticeKind.error,
          title: SP.templatesFailed,
          message: '',
          action: SecondaryButton(label: SP.retry, onPressed: onRetry),
        );
      case TemplatesState.ready:
        return _list(context);
    }
  }

  Widget _list(BuildContext context) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<PlanTemplateOption> examples = <PlanTemplateOption>[
      for (final PlanTemplateOption o in templates)
        if (o.isCuraOneExample) o,
    ];
    final List<PlanTemplateOption> own = <PlanTemplateOption>[
      for (final PlanTemplateOption o in templates)
        if (!o.isCuraOneExample) o,
    ];
    final String? chosen = chosenId;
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
