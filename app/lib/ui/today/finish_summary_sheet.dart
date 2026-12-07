// `FinishSummarySheet` (F2-4b2 B2-5, Nutzerentscheidung F1): die minimale
// Zusammenfassung nach „Fertig für heute“. Nur vorhandene Bausteine:
// `SheetTitleBar` („Training geschafft“), Manny feiernd, „N von M Übungen
// erledigt“, die Streak-Zeile und „Fertig“. Die Ausgestaltung übernimmt die
// Design-Abnahme des `ui-designer`.
//
// Die Zahlen sind eine Momentaufnahme beim Tippen (`done`, `total`, `streak`);
// das Sheet ändert keinen Zustand. Beide Wege („Fertig für heute“ als
// Primärknopf und als Sekundärknopf) öffnen dieselbe Zusammenfassung, ohne
// Rückfrage.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/manny.dart';
import '../components/sheet_title_bar.dart';
import '../routes/cura_sheet_route.dart';

class FinishSummarySheet extends StatelessWidget {
  const FinishSummarySheet({
    super.key,
    required this.done,
    required this.total,
    required this.streak,
    required this.onClose,
  });

  /// Abgehakte Übungen und Länge der Liste beim Abschluss.
  final int done;
  final int total;

  /// Streak in Tagen.
  final int streak;
  final VoidCallback onClose;

  /// Die Sheet-Route (Fokus und Register der Heute-Routen besorgt der
  /// Aufrufer).
  static CuraSheetRoute<void> route(
    BuildContext context, {
    required int done,
    required int total,
    required int streak,
  }) {
    return CuraSheetRoute<void>(
      context: context,
      routeLabel: S.summaryTitle,
      builder: (BuildContext sheetContext) => FinishSummarySheet(
        done: done,
        total: total,
        streak: streak,
        onClose: () => Navigator.of(sheetContext).maybePop(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraSheetFrame(
      header: const SheetTitleBar(title: S.summaryTitle),
      body: Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            const MannyIllustration(
              height: CuraSize.mannyPathHeight,
              pose: MannyPose.feiernd,
              excludeSemantics: true,
            ),
            const SizedBox(height: CuraSpace.s3),
            Text(
              S.summaryDone(done, total),
              textAlign: TextAlign.center,
              style: t.heading.copyWith(color: c.text1),
            ),
            const SizedBox(height: CuraSpace.s1),
            Text(
              S.summaryStreak(streak),
              textAlign: TextAlign.center,
              style: t.body.copyWith(color: c.text2),
            ),
          ],
        ),
      ),
      footer: PrimaryButton(label: S.summaryClose, onPressed: onClose),
    );
  }
}
