// `SkySheet` (Design-Brief v3 5.2, Punkt 4): Auswahl-Sheet der Zeile „Himmel“
// in „Darstellung“. Fünf Zeilen als Radio-Gruppe (Automatisch, Morgen, Mittag,
// Abend, Nacht); die gewählte trägt ein Haken-Feld und im Screenreader-Label
// „ausgewählt“ (nie nur Farbe). Die Wahl wirkt sofort (`DisplayController`),
// das Sheet schließt danach. Der Himmel gilt nur im Eisberg.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/world_time.dart';
import '../../state/display_controller.dart';
import '../../state/display_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_choice_card.dart';
import '../components/cura_pressable.dart';
import '../components/sheet_title_bar.dart';
import '../routes/cura_sheet_route.dart';

class SkySheet extends StatelessWidget {
  const SkySheet({super.key});

  static CuraSheetRoute<void> route(BuildContext context) {
    return CuraSheetRoute<void>(
      context: context,
      routeLabel: S.displayWorldLabel,
      builder: (BuildContext context) => const SkySheet(),
    );
  }

  /// Anzeigename der Wahl („Automatisch“, „Morgen“ …).
  static String nameOf(WorldChoice choice) => switch (choice) {
    WorldChoice.automatic => S.worldAutomatic,
    WorldChoice.morning => S.worldMorning,
    WorldChoice.midday => S.worldMidday,
    WorldChoice.evening => S.worldEvening,
    WorldChoice.night => S.worldNight,
  };

  @override
  Widget build(BuildContext context) {
    final DisplayController display = DisplayScope.of(context);
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    const List<WorldChoice> choices = WorldChoice.values;
    return CuraSheetFrame(
      header: const SheetTitleBar(title: S.displayWorldLabel),
      body: Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s4),
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: S.skySheetGroup,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < choices.length; i++) ...<Widget>[
                // 8 dp zwischen den Zielen (Brief 3.3).
                if (i > 0) const SizedBox(height: CuraSpace.s2),
                _SkyRow(
                  name: nameOf(choices[i]),
                  selected: display.settings.world == choices[i],
                  index: i + 1,
                  total: choices.length,
                  colors: c,
                  type: t,
                  onSelected: () {
                    display.setWorld(choices[i]);
                    Navigator.of(context).maybePop();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SkyRow extends StatelessWidget {
  const _SkyRow({
    required this.name,
    required this.selected,
    required this.index,
    required this.total,
    required this.colors,
    required this.type,
    required this.onSelected,
  });

  final String name;
  final bool selected;
  final int index;
  final int total;
  final CuraColors colors;
  final CuraTypography type;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: S.choiceCardLabel(name, selected, index, total),
      onTap: onSelected,
      excludeSemantics: true,
      child: CuraPressable(
        onPressed: onSelected,
        ringRadius: CuraRadius.control,
        builder: (BuildContext context, bool pressed) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CuraSize.settingsRow),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: pressed ? colors.raised : null,
              borderRadius: BorderRadius.circular(CuraRadius.control),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CuraSpace.s2,
                vertical: CuraSpace.s2,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      name,
                      style: (selected ? type.bodyStrong : type.body).copyWith(
                        color: colors.text1,
                      ),
                    ),
                  ),
                  if (selected) const CheckField(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
