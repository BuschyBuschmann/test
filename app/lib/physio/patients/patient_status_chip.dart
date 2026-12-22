// Status-Chip eines Patienten (Ergänzung 6, 6.1, 8.1): Symbol und Wort, für
// Liste und Patientenseite gleich. „Verbunden“ trägt den Haken in Moos
// (E-V3-10a Nr. 4); „Code abgelaufen“ ist eine Aufgabe, kein Warten, deshalb
// Warndreieck auf neutraler Fläche (kein Rot).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/physio_patient_list.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../ui/components/info_chip.dart';

/// Wort des Status (auch für das Label der Zeile).
String patientStatusText(PatientListStatus s) => switch (s) {
  PatientListStatus.invitedOpen ||
  PatientListStatus.invitedNoCode => SP.statusInvited,
  PatientListStatus.invitedExpired => SP.statusCodeExpired,
  PatientListStatus.deleting => SP.statusDeleting,
  PatientListStatus.accessDeleted => SP.statusAccessDeleted,
  PatientListStatus.active => SP.statusConnected,
};

class PatientStatusChip extends StatelessWidget {
  const PatientStatusChip({super.key, required this.status});

  final PatientListStatus status;

  @override
  Widget build(BuildContext context) => InfoChip(
    icon: switch (status) {
      PatientListStatus.invitedOpen ||
      PatientListStatus.invitedNoCode => CuraIcons.clock,
      PatientListStatus.invitedExpired => CuraIcons.alertTriangle,
      PatientListStatus.deleting => CuraIcons.hourglass,
      PatientListStatus.accessDeleted => CuraIcons.lock,
      PatientListStatus.active => CuraIcons.checkCircle,
    },
    iconColor: status == PatientListStatus.active
        ? CuraColors.of(context).leadText
        : null,
    label: patientStatusText(status),
  );
}
