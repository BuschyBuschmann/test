// `DiscardDialog` „Änderungen verwerfen?“ (Design-Brief v3 7.12; Ergänzung 1,
// 3.2, UI-57): erscheint, wenn „Deine Daten“ mit ungespeicherten Änderungen
// geschlossen wird (X, Zurück, Escape, Scrim, Wegwischen). „Verwerfen“ ist der
// Primärknopf (`ink`), „Weiter bearbeiten“ ein `CuraTextButton` mit
// Anfangsfokus. Neutral: kein Kupfer, kein `error`, Verwerfen ist keine
// Warnung, nur eine Entscheidung.
//
// Ergebnis der Route: `true` = verwerfen, sonst (`false`, Scrim, Zurück)
// weiter bearbeiten.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../components/cura_buttons.dart';
import '../components/cura_dialog.dart';
import '../routes/cura_dialog_route.dart';

class DiscardDialog extends StatelessWidget {
  const DiscardDialog({super.key});

  static CuraDialogRoute<bool> route(BuildContext context) {
    return CuraDialogRoute<bool>(
      context: context,
      builder: (BuildContext context) => const DiscardDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CuraDialog(
      title: S.discardTitle,
      message: S.discardText,
      actions: <Widget>[
        PrimaryButton(
          label: S.discardConfirm,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        CuraTextButton(
          label: S.discardKeep,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
