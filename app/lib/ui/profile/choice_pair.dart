// `ChoicePair` (Design-Brief v3 5.2, 9): zwei Wahlkarten (Ansichten, Manny-
// Look) nebeneinander, bei großer Schrift (über 130 %) untereinander. Beide
// Karten sind gleich hoch.
import 'package:flutter/widgets.dart';

import '../../theme/cura_metrics.dart';

class ChoicePair extends StatelessWidget {
  const ChoicePair({super.key, required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    final bool stacked =
        MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >
        CuraSize.mannyChoiceStackAboveTextScale;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < cards.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: CuraSpace.s3),
            cards[i],
          ],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < cards.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: CuraSpace.s3),
            Expanded(child: cards[i]),
          ],
        ],
      ),
    );
  }
}
