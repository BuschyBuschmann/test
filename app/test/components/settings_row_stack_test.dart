// `SettingsRow.stackLongValue` (F2-L6D, Befund 11): Passt der Wert nicht in
// eine Zeile neben den Titel, steht er darunter; ohne den Schalter bleibt die
// Zeile der Patienten-App unverändert.
import 'package:curaone/ui/components/choice_row.dart';
import 'package:curaone/ui/components/settings_row.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  double width = 390,
  double scale = 1,
}) async {
  setViewport(t, Size(width, 800));
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: CuraTheme.build(),
      home: Material(child: Column(children: <Widget>[child])),
    ),
  );
}

void main() {
  const String title = 'Akte';
  const String long = '1 Behandler · 3 Termine · 1 Eintrag und noch mehr';
  const String short = 'Keine';

  bool below(WidgetTester t, String value) =>
      t.getTopLeft(find.text(value)).dy >=
      t.getBottomLeft(find.text(title)).dy - 0.5;

  testWidgets('langer Wert unter der Bezeichnung, kurzer daneben', (
    WidgetTester t,
  ) async {
    await _pump(
      t,
      SettingsRow(
        title: title,
        value: long,
        stackLongValue: true,
        onPressed: () {},
      ),
    );
    expect(below(t, long), isTrue);
    await _pump(
      t,
      SettingsRow(
        title: title,
        value: short,
        stackLongValue: true,
        onPressed: () {},
      ),
    );
    expect(below(t, short), isFalse);
  });

  testWidgets('ohne Schalter bleibt der Wert rechts', (WidgetTester t) async {
    await _pump(t, SettingsRow(title: title, value: long, onPressed: () {}));
    expect(below(t, long), isFalse);
  });

  testWidgets('Auswahlzeile: Zusatz ab 130 % und unter 360 dp unter dem Text', (
    WidgetTester t,
  ) async {
    Widget row() => ChoiceRow(
      title: title,
      subtitle: short,
      selected: false,
      onSelected: () {},
      trailing: const Text('Chip'),
    );
    bool under() =>
        t.getTopLeft(find.text('Chip')).dy >=
        t.getBottomLeft(find.text(short)).dy;
    await _pump(t, row());
    expect(under(), isFalse);
    await _pump(t, row(), scale: 1.3);
    expect(under(), isTrue);
    await _pump(t, row(), width: 359);
    expect(under(), isTrue);
  });
}
