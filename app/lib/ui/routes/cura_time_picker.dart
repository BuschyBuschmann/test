// Uhrzeitwahl der Plattform (Material `TimePickerDialog`, Theme aus
// `CuraTheme`) auf der `CuraDialogRoute`, wie der Datumswähler
// (`showCuraDatePicker`): Einblenden und Scrim aus `CuraMotion` und dem Token
// `scrim`. Eingabemodus Tastatur (R5): Stunde und Minute werden getippt, das
// ist besser zu bedienen und zu testen als das Zifferblatt. Immer 24 Stunden.
// Ohne [initialTime] sind die Felder leer. Rückgabe: die Uhrzeit oder `null` (Abbrechen, Scrim).
import 'package:flutter/material.dart';

import 'cura_dialog_route.dart';

Future<TimeOfDay?> showCuraTimePicker({
  required BuildContext context,
  TimeOfDay? initialTime,
}) {
  return Navigator.of(context, rootNavigator: true).push<TimeOfDay>(
    CuraDialogRoute<TimeOfDay>(
      context: context,
      // 24-Stunden-Anzeige unabhängig von der Geräteeinstellung: Die App zeigt
      // Uhrzeiten überall so („14:30“); ohne das hängte der Wähler ein AM/PM an
      // und „9“ würde zu 21 Uhr.
      builder: (BuildContext context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: TimePickerDialog(
          initialTime: initialTime ?? const TimeOfDay(hour: 12, minute: 0),
          initialEntryMode: TimePickerEntryMode.input,
          emptyInitialInput: initialTime == null,
        ),
      ),
    ),
  );
}
