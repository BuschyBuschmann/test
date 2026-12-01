// Platzhalterseite „Datenschutzerklärung“ (Design-Brief v3 7.1, Schritt 3): wird
// vor dem echten Einsatz durch den juristisch geprüften Text ersetzt.
//
// Aufbau wie alle Seiten: Zurück-Pfeil (48 dp, Anfangsfokus) über dem Titel
// (`PageHeader`, Überschrift Ebene 1), der Text in einer `CuraCard`. Grund
// `page`, keine Welt, kein Blur.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_card.dart';
import '../components/cura_icon_button.dart';
import '../components/page_header.dart';
import '../components/probe_keys.dart';
import '../components/screen_frame.dart';

class PrivacyPlaceholderPage extends StatelessWidget {
  const PrivacyPlaceholderPage({super.key});

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ScreenFrame(
      world: false,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            KeyedSubtree(
              key: ProbeKeys.header,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CuraSpace.s2,
                  CuraSpace.s2,
                  CuraSpace.pageMargin,
                  CuraSpace.s2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Zurück-Pfeil über dem Titel: „Datenschutzerklärung“
                    // bekommt die volle Breite und bricht nicht mitten im Wort.
                    CuraIconButton(
                      icon: CuraIcons.arrowLeft,
                      tooltip: S.back,
                      autofocus: true,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: CuraSpace.s2),
                      child: const PageHeader(title: S.privacyTitle),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: ProbeKeys.scroll,
                padding: const EdgeInsets.fromLTRB(
                  CuraSpace.pageMargin,
                  CuraSpace.s2,
                  CuraSpace.pageMargin,
                  CuraSpace.pageMargin,
                ),
                child: CuraCard(
                  child: Text(
                    S.privacyPlaceholderBody,
                    style: t.body.copyWith(color: c.text1),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
