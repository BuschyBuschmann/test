// Auswahl-Panels des Plan-Editors (Ergänzung 6, 1.3, 9.3): Phase wählen,
// Basisübung wählen, Vorlage übernehmen. Jedes ist ein `FormPanel` (Sheet am
// Handy, Seitenpanel ab 840 dp) mit einer Radiogruppe (`ChoiceRow`); ein Tipp
// wählt **und schließt**. Der Fokus kehrt zum Auslöser zurück.
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show PlanTemplateOption;
import '../../l10n/strings_physio_de.dart';
import '../../logic/plan_draft.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/choice_row.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/info_chip.dart';
import '../../theme/cura_icons.dart';
import '../../ui/components/notice_card.dart';
import '../shell/physio_chrome.dart';
import '../state/new_patient_controller.dart' show TemplatesState;
import '../state/plan_edit_controller.dart';

/// Wählt eine Phase des Plans; `null`, wenn das Panel ohne Wahl geschlossen
/// wird.
Future<String?> pickPhase({
  required BuildContext context,
  required String title,
  required List<DraftPhase> phases,
  required String? selectedId,
  FocusNode? trigger,
}) => showFormPanel<String>(
  context: context,
  title: title,
  trigger: trigger,
  bodyBuilder: (BuildContext panel) => _ChoiceList(
    options: <_Option>[
      for (int i = 0; i < phases.length; i++)
        _Option(phases[i].id, SP.phaseValue(i + 1, phases[i].title)),
    ],
    selectedId: selectedId,
    onPicked: (String id) => Navigator.of(panel).pop(id),
  ),
);

/// Wählt die Basisübung einer leichteren Variante.
Future<String?> pickBase({
  required BuildContext context,
  required List<(String, String)> options,
  required String? selectedId,
  FocusNode? trigger,
}) => showFormPanel<String>(
  context: context,
  title: SP.baseLabel,
  trigger: trigger,
  bodyBuilder: (BuildContext panel) => _ChoiceList(
    options: <_Option>[
      for (final (String id, String name) in options) _Option(id, name),
    ],
    selectedId: selectedId,
    onPicked: (String id) => Navigator.of(panel).pop(id),
  ),
);

class _Option {
  const _Option(this.id, this.label);

  final String id;
  final String label;
}

class _ChoiceList extends StatelessWidget {
  const _ChoiceList({
    required this.options,
    required this.selectedId,
    required this.onPicked,
  });

  final List<_Option> options;
  final String? selectedId;
  final ValueChanged<String> onPicked;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (int i = 0; i < options.length; i++) ...<Widget>[
        ChoiceRow(
          title: options[i].label,
          selected: options[i].id == selectedId,
          autofocus:
              options[i].id == selectedId || (selectedId == null && i == 0),
          semanticLabel: SP.optionLabel(
            options[i].label,
            options[i].id == selectedId,
            i,
            options.length,
          ),
          onSelected: () => onPicked(options[i].id),
        ),
        const SizedBox(height: CuraSpace.s2),
      ],
    ],
  );
}

/// „Vorlage übernehmen“ (nur bei leerem Plan, Entscheidung E8). Gibt `true`
/// zurück, wenn eine Vorlage übernommen wurde.
Future<bool?> showTemplatePanel({
  required BuildContext context,
  required PlanEditController controller,
  FocusNode? trigger,
}) {
  if (controller.templatesState == TemplatesState.initial ||
      controller.templatesState == TemplatesState.error) {
    controller.loadTemplates();
  }
  return showFormPanel<bool>(
    context: context,
    title: SP.applyTemplate,
    trigger: trigger,
    bodyBuilder: (BuildContext panel) => _TemplateBody(
      controller: controller,
      onApplied: () => Navigator.of(panel).pop(true),
    ),
  );
}

class _TemplateBody extends StatefulWidget {
  const _TemplateBody({required this.controller, required this.onApplied});

  final PlanEditController controller;
  final VoidCallback onApplied;

  @override
  State<_TemplateBody> createState() => _TemplateBodyState();
}

class _TemplateBodyState extends State<_TemplateBody> {
  bool _failed = false;

  void _apply(PlanTemplateOption t) {
    if (widget.controller.applyTemplate(t)) {
      widget.onApplied();
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, _) {
        final PlanEditController c = widget.controller;
        final Widget list;
        switch (c.templatesState) {
          case TemplatesState.initial:
          case TemplatesState.loading:
            list = const PhysioLoadingView(label: SP.templatesLoading, rows: 3);
          case TemplatesState.error:
            list = NoticeCard(
              kind: NoticeKind.error,
              title: SP.templatesFailed,
              message: '',
              action: SecondaryButton(
                label: SP.retry,
                onPressed: c.loadTemplates,
              ),
            );
          case TemplatesState.ready:
            final List<PlanTemplateOption> all = c.templates;
            list = all.isEmpty
                ? const NoticeCard(
                    kind: NoticeKind.info,
                    message: SP.templateNoneAvailable,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int i = 0; i < all.length; i++) ...<Widget>[
                        ChoiceRow(
                          title: all[i].name,
                          subtitle: SP.templateSummary(
                            all[i].injuryLabel,
                            all[i].phaseCount,
                            all[i].itemCount,
                          ),
                          selected: false,
                          autofocus: i == 0,
                          trailing: all[i].isCuraOneExample
                              ? InfoChip(
                                  icon: CuraIcons.info,
                                  label: SP.exampleChip,
                                )
                              : null,
                          semanticLabel: SP.choicePosition(
                            all[i].name,
                            SP.templateSummary(
                              all[i].injuryLabel,
                              all[i].phaseCount,
                              all[i].itemCount,
                            ),
                            i,
                            all.length,
                          ),
                          onSelected: () => _apply(all[i]),
                        ),
                        const SizedBox(height: CuraSpace.s2),
                      ],
                    ],
                  );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              SP.applyTemplateHint,
              style: t.secondary.copyWith(color: col.text2),
            ),
            const SizedBox(height: CuraSpace.s3),
            if (_failed) ...<Widget>[
              const NoticeCard(
                kind: NoticeKind.error,
                title: SP.templateApplyFailed,
                message: '',
              ),
              const SizedBox(height: CuraSpace.s3),
            ],
            list,
            const SizedBox(height: CuraSpace.s4),
          ],
        );
      },
    );
  }
}
