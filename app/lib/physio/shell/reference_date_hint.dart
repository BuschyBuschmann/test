// Hilfszeile unter „Datum der Verletzung oder OP“ (E-V3-10a Nr. 10): was das
// Datum bewirkt. Steht unter der Zeile in „Neuer Patient“ und in
// „Patientendaten“.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

class ReferenceDateHint extends StatelessWidget {
  const ReferenceDateHint({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    // Bündig mit der Bezeichnung der Zeile darüber.
    padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s4),
    child: Text(
      SP.referenceDateHint,
      style: CuraTypography.of(context).secondary
          .copyWith(color: CuraColors.of(context).text2),
    ),
  );
}
