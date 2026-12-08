// `RecordTreaterRow` (Plan 9 „Akte“, B3-A3; Design-Brief v3 4 `Avatar`, 7.12):
// ein Behandler der Karte „Behandler“. Initialen-Avatar (keine Fotos), Name,
// Rolle als Wort und der Kontakt (`treaterContactLines`) als **Text** ohne
// Anruf-, Mail- oder Karten-Aktion. Die Zeile ist nicht tippbar.
//
// Screenreader: ein Knoten („Behandler, Dr. Muster, Physio, 0711 123456“).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/framework.dart';
import '../../logic/profile_summary.dart';
import '../../logic/record_view.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/avatar.dart';

class RecordTreaterRow extends StatelessWidget {
  const RecordTreaterRow({super.key, required this.treater});

  final Treater treater;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<String> contact = treaterContactLines(treater);
    final String initial = nameInitial(treater.name);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: S.recordTreaterLabel(
        name: treater.name,
        role: treater.role,
        contact: contact,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Ohne Namen (nicht erwartet, Spalte ist Pflicht): kein Avatar.
            if (initial.isNotEmpty) ...<Widget>[
              Avatar(initials: initial),
              const SizedBox(width: CuraSpace.s3),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    treater.name,
                    style: t.bodyStrong.copyWith(color: c.text1),
                  ),
                  Text(
                    treater.role,
                    style: t.secondary.copyWith(color: c.text2),
                  ),
                  for (final String line in contact)
                    Text(line, style: t.secondary.copyWith(color: c.text2)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
