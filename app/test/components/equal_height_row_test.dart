// `EqualHeightRow` (E-V3-11, 2.1): Wächst der Inhalt einer Kachel nach dem
// ersten Layout, wächst die Zeile mit (Regression F2-8d: Die Kinder haben im
// zweiten Durchgang feste Grenzen; ihr Inhalt ändert sich, ohne dass die Zeile
// neu misst, und die Kachel lief um 8 dp über).
import 'package:curaone/ui/components/equal_height_row.dart';
import 'package:curaone/ui/components/overview_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

const String _short = 'Kurz.';
const String _long =
    'Kniebeuge sauber, Treppe abwärts noch unsicher. Nächste Woche Krafttest '
    'und danach die Gewichte neu festlegen, wenn das Knie es erlaubt.';

class _Host extends StatefulWidget {
  const _Host({super.key});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  String text = _short;

  void set(String value) => setState(() => text = value);

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 300,
      child: EqualHeightRow(
        flex: const <int>[1, 1],
        gap: 8,
        children: <Widget>[
          OverviewTile(
            title: 'A',
            semanticLabel: 'A',
            onPressed: () {},
            children: const <Widget>[Text('Eine Zeile')],
          ),
          OverviewTile(
            title: 'B',
            semanticLabel: 'B',
            onPressed: () {},
            children: <Widget>[Text(text)],
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('wächst ein Kind nach dem Layout, wächst die Zeile mit', (
    WidgetTester tester,
  ) async {
    final GlobalKey<_HostState> key = GlobalKey<_HostState>();
    await pumpApp(tester, _Host(key: key), size: const Size(400, 600));
    final double before = tester.getSize(find.byType(EqualHeightRow)).height;
    key.currentState!.set(_long);
    await tester.pump();
    expect(tester.takeException(), isNull);
    final double after = tester.getSize(find.byType(EqualHeightRow)).height;
    expect(after, greaterThan(before));
    for (final Element e in find.byType(OverviewTile).evaluate()) {
      expect(
        (e.renderObject! as RenderBox).size.height,
        closeTo(after, 0.01),
        reason: 'beide Kacheln gleich hoch',
      );
    }
    key.currentState!.set(_short);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(EqualHeightRow)).height,
      closeTo(before, 0.01),
    );
  });
}
