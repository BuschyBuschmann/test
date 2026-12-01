// `MannyLookSheet` (Design-Brief v3 4 und 7.11): das Sheet der Profil-Zeile
// „Manny-Look“. Opak (`card`, kein Blur) mit zwei Wahlkarten (Mit Brille, Ohne
// Brille; Manny als Vorschau), dem Hinweis „Gilt für die ganze App“ und dem
// Button „Fertig“.
//
// **Wechsel ohne Neustart:** Ein Tipp auf eine Karte speichert die Wahl sofort
// (`AppController.setMannyLook`); die Zeile im Hintergrund, Pfad, Heute, Chats
// und Chat-Vollbild lesen die Variante aus dem Zustand und zeigen sie ohne
// weiteres Zutun. Der Screenreader hört „Manny-Look: Ohne Brille“.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../l10n/strings_de.dart';
import '../../logic/manny_look.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_choice_card.dart';
import '../components/manny.dart';
import '../components/probe_keys.dart';
import '../components/sheet_title_bar.dart';
import '../routes/cura_sheet_route.dart';
import 'choice_pair.dart';

class MannyLookSheet extends StatelessWidget {
  const MannyLookSheet({super.key});

  static CuraSheetRoute<void> route(BuildContext context) {
    return CuraSheetRoute<void>(
      context: context,
      routeLabel: S.lookSheetTitle,
      builder: (BuildContext context) => const MannyLookSheet(),
    );
  }

  static const List<MannyLook> _order = <MannyLook>[
    MannyLook.brille,
    MannyLook.ohne,
  ];

  void _choose(BuildContext context, MannyLook look) {
    AppScope.of(context).setMannyLook(look);
    SemanticsService.sendAnnouncement(
      View.of(context),
      S.mannyLookEcho(
        look == MannyLook.brille ? S.mannyLookWith : S.mannyLookWithout,
      ),
      Directionality.of(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppController controller = AppScope.of(context);
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography type = CuraTypography.of(context);
    return CuraSheetFrame(
      header: const SheetTitleBar(title: S.lookSheetTitle),
      body: Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              container: true,
              explicitChildNodes: true,
              label: S.mannyLookGroup,
              child: ChoicePair(
                cards: <Widget>[
                  for (int i = 0; i < _order.length; i++)
                    CuraChoiceCard(
                      title: _order[i] == MannyLook.brille
                          ? S.mannyLookWith
                          : S.mannyLookWithout,
                      preview: ExcludeSemantics(
                        child: Center(
                          child: MannyIllustration(
                            height: CuraSize.mannyChoiceStackedImage,
                            look: _order[i],
                            excludeSemantics: true,
                          ),
                        ),
                      ),
                      selected: controller.state.mannyLook == _order[i],
                      index: i + 1,
                      total: _order.length,
                      onSelected: () => _choose(context, _order[i]),
                    ),
                ],
              ),
            ),
            const SizedBox(height: CuraSpace.s4),
            Text(
              S.lookSheetHint,
              style: type.secondary.copyWith(color: colors.text2),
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
