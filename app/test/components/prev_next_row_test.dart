// `PrevNextRow` (N-2): nebeneinander links/rechts; bei Umbruch steht das
// zweite Kind in der zweiten Zeile rechtsbündig.

import 'package:curaone/ui/today/components/prev_next_row.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(double width, List<double> sizes) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: width,
      child: PrevNextRow(
        runSpacing: 8,
        children: <Widget>[
          SizedBox(
            key: const ValueKey<String>('a'),
            width: sizes[0],
            height: 48,
          ),
          SizedBox(
            key: const ValueKey<String>('b'),
            width: sizes[1],
            height: 48,
          ),
        ],
      ),
    ),
  ),
);

void main() {
  const Key a = ValueKey<String>('a');
  const Key b = ValueKey<String>('b');

  testWidgets('passt in eine Zeile: Vorige links, Nächste rechts', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(300, <double>[100, 100]));
    expect(tester.getRect(find.byKey(a)).left, 0);
    expect(tester.getRect(find.byKey(b)).right, 300);
    expect(
      tester.getRect(find.byKey(a)).top,
      tester.getRect(find.byKey(b)).top,
    );
    expect(tester.getSize(find.byType(PrevNextRow)).height, 48);
  });

  testWidgets('Umbruch: Nächste steht in der zweiten Zeile rechtsbündig', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(200, <double>[120, 120]));
    final Rect ra = tester.getRect(find.byKey(a));
    final Rect rb = tester.getRect(find.byKey(b));
    expect(ra.left, 0);
    expect(rb.right, 200, reason: 'rechtsbündig, nicht links');
    expect(rb.top, ra.bottom + 8);
    expect(tester.getSize(find.byType(PrevNextRow)).height, 48 + 8 + 48);
  });
}
