// `DisplaySheet` (Design-Brief v3 5.2; Mockup `v4d-profil-darstellung`): das
// Sheet „Darstellung“ aus dem Profil, opak (`card`, kein Blur). In dieser
// Reihenfolge:
//
// 1. **Thema:** `Segmented` System, Hell, Dunkel (Standard System).
// 2. **Heute-Ansicht:** zwei Wahlkarten mit Mini-Vorschau, Anzeigetafel
//    (Standard) und Kartenstapel.
// 3. **Pfad-Ansicht:** zwei Wahlkarten, Eisberg (Standard) und Spielplan.
// 4. **Himmel im Eisberg:** Zeile „Himmel“ mit Wert und Auswahl-Sheet
//    ([SkySheet]) samt Hinweis; **nur bei Pfad-Ansicht Eisberg** sichtbar.
// 5. **Ton und Vibration:** zwei Schalter.
//
// Jede Änderung wirkt sofort und wird über den [DisplayController] gespeichert
// (`curaone.display.v1`); die Ansichten selbst baut V3-5 bis V3-7, die Wahl
// steht bis dahin im Dokument. Das Sheet schließt mit „Fertig“. Ton und
// Vibration wirken erst, wenn es Töne und Rückmeldungen gibt (ab L4).
import 'package:flutter/material.dart';

import '../../l10n/strings_de.dart';
import '../../logic/display_settings.dart';
import '../../state/display_controller.dart';
import '../../state/display_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';
import '../components/cura_choice_card.dart';
import '../components/probe_keys.dart';
import '../components/segmented.dart';
import '../components/settings_row.dart';
import '../components/sheet_title_bar.dart';
import '../components/switch_row.dart';
import '../routes/cura_sheet_route.dart';
import '../routes/route_focus.dart';
import 'choice_pair.dart';
import 'sky_sheet.dart';
import 'view_previews.dart';

class DisplaySheet extends StatefulWidget {
  const DisplaySheet({super.key});

  static CuraSheetRoute<void> route(BuildContext context) {
    return CuraSheetRoute<void>(
      context: context,
      routeLabel: S.displayTitle,
      builder: (BuildContext context) => const DisplaySheet(),
    );
  }

  static const List<SegmentedOption<ThemeChoice>>
  _themes = <SegmentedOption<ThemeChoice>>[
    SegmentedOption<ThemeChoice>(
      value: ThemeChoice.system,
      label: S.themeSystem,
    ),
    SegmentedOption<ThemeChoice>(value: ThemeChoice.light, label: S.themeLight),
    SegmentedOption<ThemeChoice>(value: ThemeChoice.dark, label: S.themeDark),
  ];

  @override
  State<DisplaySheet> createState() => _DisplaySheetState();
}

class _DisplaySheetState extends State<DisplaySheet> {
  final FocusNode _skyFocus = FocusNode(debugLabel: 'Darstellung: Himmel');

  @override
  void dispose() {
    _skyFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DisplayController display = DisplayScope.of(context);
    final DisplaySettings settings = display.settings;
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography type = CuraTypography.of(context);
    Widget section(String title, Widget child) => Padding(
      padding: const EdgeInsets.only(top: CuraSpace.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(title, style: type.body.copyWith(color: colors.text2)),
          ),
          const SizedBox(height: CuraSpace.s2),
          child,
        ],
      ),
    );
    Widget group(String label, Widget child) => Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: child,
    );
    return CuraSheetFrame(
      header: const SheetTitleBar(title: S.displayTitle),
      body: Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            section(
              S.displayThemeSection,
              Segmented<ThemeChoice>(
                options: DisplaySheet._themes,
                value: settings.theme,
                groupLabel: S.displayThemeSection,
                onChanged: display.setTheme,
              ),
            ),
            section(
              S.displayTodayView,
              group(
                S.displayTodayView,
                ChoicePair(
                  cards: <Widget>[
                    CuraChoiceCard(
                      title: S.todayViewBoard,
                      preview: const BoardPreview(),
                      selected: settings.todayView == TodayView.board,
                      index: 1,
                      total: 2,
                      onSelected: () => display.setTodayView(TodayView.board),
                    ),
                    CuraChoiceCard(
                      title: S.todayViewCards,
                      preview: const CardsPreview(),
                      selected: settings.todayView == TodayView.cards,
                      index: 2,
                      total: 2,
                      onSelected: () => display.setTodayView(TodayView.cards),
                    ),
                  ],
                ),
              ),
            ),
            section(
              S.displayPathView,
              group(
                S.displayPathView,
                ChoicePair(
                  cards: <Widget>[
                    CuraChoiceCard(
                      title: S.pathViewIceberg,
                      preview: const IcebergPreview(),
                      selected: settings.pathView == PathView.iceberg,
                      index: 1,
                      total: 2,
                      onSelected: () => display.setPathView(PathView.iceberg),
                    ),
                    CuraChoiceCard(
                      title: S.pathViewSchedule,
                      preview: const SchedulePreview(),
                      selected: settings.pathView == PathView.schedule,
                      index: 2,
                      total: 2,
                      onSelected: () => display.setPathView(PathView.schedule),
                    ),
                  ],
                ),
              ),
            ),
            if (settings.pathView == PathView.iceberg)
              section(
                S.displaySkySection,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    CuraCard(
                      padding: EdgeInsets.zero,
                      child: SettingsRow(
                        title: S.displayWorldLabel,
                        value: SkySheet.nameOf(settings.world),
                        focusNode: _skyFocus,
                        onPressed: () => pushReturningFocus<void>(
                          Navigator.of(context),
                          SkySheet.route(context),
                          trigger: _skyFocus,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: CuraSpace.s2),
                      child: Text(
                        S.displayWorldHint,
                        style: type.secondary.copyWith(color: colors.text2),
                      ),
                    ),
                  ],
                ),
              ),
            section(
              S.displaySoundVibration,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SwitchRow(
                    title: S.displaySound,
                    hint: S.displaySoundHint,
                    value: settings.sound,
                    onChanged: display.setSound,
                  ),
                  const SizedBox(height: CuraSpace.s2),
                  SwitchRow(
                    title: S.displayVibration,
                    hint: S.displayVibrationHint,
                    value: settings.vibration,
                    onChanged: display.setVibration,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      footer: PrimaryButton(
        key: ProbeKeys.primary,
        label: S.done,
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}
