// `OutlookRow` (Design-Brief v3 4, 7.5): der gesperrte Ausblick hinter Return
// to Sport. Mindestens 48 dp, Rand 1,5 dp gestrichelt `control`, Schloss und
// „Prävention & Gesundheitssport“. Der Tipp öffnet den Hinweis aus
// Ergänzung 3. Der Text bricht bei großer Schrift um.
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/cura_pressable.dart';
import 'dashed_border.dart';

class OutlookRow extends StatelessWidget {
  const OutlookRow({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraPressable(
      onPressed: onPressed,
      semanticLabel: S.outlookLabel,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) {
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
          child: DashedBorder(
            color: c.control,
            radius: CuraRadius.control,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CuraSpace.s4,
                vertical: CuraSpace.s2,
              ),
              child: Row(
                children: <Widget>[
                  CuraIcon(CuraIcons.lock, color: c.text2),
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(
                    child: Text(
                      S.outlookTitle,
                      style: t.body.copyWith(color: c.text2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
