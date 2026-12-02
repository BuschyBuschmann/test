import 'package:curaone/dev/scenarios.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../matrix/matrix_checks.dart';
import '../matrix/matrix_harness.dart';
import '../support/pump_app.dart';

void main() {
  for (final Scenario s in kScenarios.where(
    (Scenario s) =>
        s.id.startsWith('iceberg') ||
        s.id.startsWith('path-bubble') ||
        s.id == 'path-celebration' ||
        s.id == 'shell-tab-path',
  )) {
    for (final Size size in Viewports.matrix) {
      for (final double scale in <double>[1, 2]) {
        testWidgets('dbg ${s.id} ${size.width} $scale', (
          WidgetTester tester,
        ) async {
          final SemanticsHandle h = tester.ensureSemantics();
          await pumpScenario(tester, s, size: size, scale: scale);
          final List<Finding> f = <Finding>[
            ...takeLayoutExceptions(tester),
            ...await checkTapTargetSize(tester),
            ...await checkTapTargetGaps(tester),
            ...await checkReachability(tester),
            ...takeLayoutExceptions(tester),
          ];
          for (final Finding x in f.where((Finding x) => !x.advisory)) {
            // ignore: avoid_print
            print('FIND ${s.id} ${size.width} $scale: $x');
          }
          await tester.pumpWidget(const SizedBox.shrink());
          h.dispose();
        });
      }
    }
  }
}
