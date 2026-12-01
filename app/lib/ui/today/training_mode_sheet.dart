// `TrainingModeSheet` (Brief v3 4, 7.2; Plan V3-7, RF-B3 a): „Wie willst du
// trainieren?“ mit den drei Modi, das Bestätigungs-Sheet des Knopfs „Training
// eintragen“. Im ersten Ausschnitt ist nur **Manuell** aktiv („Ich trainiere
// selbst und trage es ein“, `CuraChoiceCard`, gewählt); Passiv und Aktiv sind
// sichtbar, aber nicht bedienbar mit dem Zusatz „Folgt“. Die Fußleiste
// „Eintragen“ (`PrimaryButton`) bestätigt den Modus Manuell. Die Feedback-
// Abfrage gehört nicht in den Ausschnitt.
//
// Entscheidung SK-1: Das Sheet bleibt als Bestätigungsschritt. Der Hauptknopf auf
// Heute heißt „Training eintragen“, das Sheet fragt mit „Eintragen“ nach (kein
// zweiter, gleichnamiger Knopf). Es schützt vor einem Fehltipp, weil das
// Rückgängig nur 8 s dauert, und zeigt, dass Passiv und Aktiv folgen.
//
// Aufbau: `CuraSheetFrame` (fester Kopf `SheetTitleBar`, scrollender Mittelteil,
// feste Fußleiste). Die Route öffnet [TodayScreen] über
// [TrainingModeSheet.route] und meldet sie im Register der Heute-Routen an,
// damit ein Tageswechsel sie schließen kann.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';
import '../components/cura_choice_card.dart';
import '../components/probe_keys.dart';
import '../components/sheet_title_bar.dart';
import '../routes/cura_sheet_route.dart';

class TrainingModeSheet extends StatelessWidget {
  const TrainingModeSheet({super.key, required this.onLog});

  /// „Eintragen“.
  final VoidCallback onLog;

  /// Die Sheet-Route; [onLog] bekommt den Kontext der Route (zum Schließen).
  static CuraSheetRoute<void> route(
    BuildContext context, {
    required void Function(BuildContext sheetContext) onLog,
  }) {
    return CuraSheetRoute<void>(
      context: context,
      routeLabel: S.trainingSheetTitle,
      builder: (BuildContext sheetContext) =>
          TrainingModeSheet(onLog: () => onLog(sheetContext)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CuraSheetFrame(
      header: const SheetTitleBar(title: S.trainingSheetTitle),
      body: Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            CuraChoiceCard(
              title: S.modeManual,
              detail: S.modeManualHint,
              selected: true,
              onSelected: () {},
              index: 1,
              total: 3,
            ),
            const SizedBox(height: CuraSpace.s3),
            _DisabledMode(icon: CuraIcons.heartPulse, title: S.modePassive),
            const SizedBox(height: CuraSpace.s3),
            _DisabledMode(icon: CuraIcons.play, title: S.modeActive),
          ],
        ),
      ),
      footer: PrimaryButton(
        key: ProbeKeys.primary,
        label: S.trainingSheetConfirm,
        onPressed: onLog,
      ),
    );
  }
}

/// Passiv und Aktiv: sichtbar, nicht bedienbar, mit dem Zusatz „Folgt“ (Text,
/// nicht nur gedimmt). Nie ein Fokusziel.
class _DisabledMode extends StatelessWidget {
  const _DisabledMode({required this.icon, required this.title});

  final CuraIconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      enabled: false,
      label: S.modeDisabledLabel(title),
      excludeSemantics: true,
      child: CuraCard(
        tone: CuraCardTone.raised,
        padding: const EdgeInsets.all(CuraSpace.s3),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
          child: Row(
            children: <Widget>[
              CuraIcon(icon, color: c.text2),
              const SizedBox(width: CuraDim.buttonGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(title, style: t.heading.copyWith(color: c.text1)),
                    Text(
                      S.modeSoon,
                      style: t.secondary.copyWith(color: c.text2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
