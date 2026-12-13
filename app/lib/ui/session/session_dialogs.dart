// Dialog „Training beenden?“ und Sheet „Schmerz melden“ (Brief E-V3-8, 5).
// Beenden ist kein Abschluss (E2): der Dialog sagt das ehrlich und sicher
// zuerst „Weitermachen“.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/session_machine.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_dialog.dart';
import '../components/manny.dart';
import '../components/sheet_title_bar.dart';
import '../routes/cura_dialog_route.dart';
import '../routes/cura_sheet_route.dart';

/// `true`: „Beenden“; sonst (Weitermachen, Escape, Scrim, Zurück) `false`.
Future<bool> showEndDialog(
  BuildContext context, {
  required bool anyDone,
}) async {
  final bool? result = await Navigator.of(context).push<bool>(
    CuraDialogRoute<bool>(
      context: context,
      builder: (BuildContext dialogContext) => CuraDialog(
        title: S.endTitle,
        message: anyDone ? S.endBodyDone : S.endBodyNone,
        actions: <Widget>[
          PrimaryButton(
            label: S.endContinue,
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          SecondaryButton(
            label: S.endConfirm,
            expand: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}

/// Sheet „Schmerz melden“; liefert das gewählte Ereignis (`acceptVariant`,
/// `abortExercise`) oder `null` für „Zurück“ (Schließen, Wegziehen).
CuraSheetRoute<SessionEvent> painSheetRoute(
  BuildContext context, {
  required bool hasVariant,
}) {
  return CuraSheetRoute<SessionEvent>(
    context: context,
    routeLabel: S.reportPain,
    builder: (BuildContext sheetContext) {
      final CuraColors c = CuraColors.of(sheetContext);
      final CuraTypography t = CuraTypography.of(sheetContext);
      void pick(SessionEvent? e) => Navigator.of(sheetContext).pop(e);
      return CuraSheetFrame(
        header: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.only(top: CuraSpace.s2),
              child: MannyIllustration(
                height: CuraSessionDim.mannyPain,
                pose: MannyPose.troestend,
                excludeSemantics: true,
              ),
            ),
            Focus(
              autofocus: true,
              child: const SheetTitleBar(title: S.reportPain),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.only(bottom: CuraSpace.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                hasVariant ? S.painBodyVariant : S.painBodyNone,
                style: t.body.copyWith(color: c.text1),
              ),
              const SizedBox(height: CuraSpace.s4),
              if (hasVariant) ...<Widget>[
                SecondaryButton(
                  label: S.painVariant,
                  onPressed: () => pick(SessionEvent.acceptVariant),
                ),
                const SizedBox(height: CuraSpace.s2),
              ],
              SecondaryButton(
                label: S.painAbort,
                onPressed: () => pick(SessionEvent.abortExercise),
              ),
              const SizedBox(height: CuraSpace.s2),
              CuraTextButton(label: S.painBack, onPressed: () => pick(null)),
            ],
          ),
        ),
      );
    },
  );
}
