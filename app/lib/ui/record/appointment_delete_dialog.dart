// `AppointmentDeleteDialog` „Termin löschen?“ (Plan 9 „Akte“, R8; Design-Brief
// v3 7.12): neutral, Primäraktion „Termin löschen“ (`ink`), „Abbrechen“ als
// `CuraTextButton` mit Anfangsfokus. Opak, kein Blur, weder Kupfer noch
// `error`: Löschen ist hier eine Entscheidung, keine Warnung.
//
// Ergebnis der Route: `true` = löschen, sonst (`false`, Scrim, Zurück) nicht.
// Der Dialog löscht nichts selbst; der Aufrufer (das Sheet) führt es aus.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../components/cura_buttons.dart';
import '../components/cura_dialog.dart';
import '../routes/cura_dialog_route.dart';

class AppointmentDeleteDialog extends StatelessWidget {
  const AppointmentDeleteDialog({super.key});

  static CuraDialogRoute<bool> route(BuildContext context) {
    return CuraDialogRoute<bool>(
      context: context,
      builder: (BuildContext context) => const AppointmentDeleteDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CuraDialog(
      title: S.appointmentDeleteTitle,
      message: S.appointmentDeleteBody,
      actions: <Widget>[
        PrimaryButton(
          label: S.appointmentDelete,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        CuraTextButton(
          label: S.cancel,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
