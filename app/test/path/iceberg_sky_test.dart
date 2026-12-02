// Himmel über dem Eisberg (V3-6; Brief 3.7; UI-V3-39 Anzeige, UI-V3-40):
// `SkyHost` wechselt per Minuten-Timer an der Grenzzeit **ohne Überblendung**,
// nie während einer Eingabe; die Einstellung „Himmel“ wirkt sofort; ein fester
// Himmel bleibt; im Eisberg zeichnet der Himmel die Phase in einem Bild.
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/logic/world_time.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/state/display_scope.dart';
import 'package:curaone/state/sky_scope.dart';
import 'package:curaone/theme/iceberg_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _now = DateTime(2026, 10, 7, 16, 59, 30);

Future<DisplayController> _pump(
  WidgetTester tester, {
  WorldChoice world = WorldChoice.automatic,
}) async {
  final DisplayController d = DisplayController(
    worldClock: WorldClock(() => _now),
    initial: DisplaySettings(world: world),
  );
  addTearDown(d.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: DisplayScope(
        controller: d,
        child: SkyHost(
          child: Builder(
            builder: (BuildContext context) => SizedBox.expand(
              child: CustomPaint(
                key: const ValueKey<String>('sky'),
                painter: SkyPainter(
                  phase: SkyScope.of(context),
                  highContrast: false,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return d;
}

WorldPhase _phase(WidgetTester tester) =>
    (tester
                .widget<CustomPaint>(find.byKey(const ValueKey<String>('sky')))
                .painter!
            as SkyPainter)
        .phase;

void main() {
  setUp(() => _now = DateTime(2026, 10, 7, 16, 59, 30));

  testWidgets('Minuten-Timer: an der Grenzzeit 17:00 wird es Abend, in einem '
      'Bild, ohne Animation', (WidgetTester tester) async {
    await _pump(tester);
    expect(_phase(tester), WorldPhase.midday);
    _now = DateTime(2026, 10, 7, 17, 0, 30);
    await tester.pump(const Duration(minutes: 1));
    expect(_phase(tester), WorldPhase.evening);
    expect(tester.binding.transientCallbackCount, 0);
    expect(find.byType(AnimatedSwitcher), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('nie während einer Eingabe: der Wechsel wartet bis zum '
      'Loslassen', (WidgetTester tester) async {
    await _pump(tester);
    final TestGesture g = await tester.startGesture(const Offset(10, 10));
    _now = DateTime(2026, 10, 7, 17, 0, 30);
    await tester.pump(const Duration(minutes: 1));
    expect(_phase(tester), WorldPhase.midday);
    await g.up();
    await tester.pump();
    expect(_phase(tester), WorldPhase.evening);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Einstellung wirkt sofort; ein fester Himmel bleibt '
      '(UI-V3-40)', (WidgetTester tester) async {
    final DisplayController d = await _pump(tester);
    d.setWorld(WorldChoice.night);
    await tester.pump();
    expect(_phase(tester), WorldPhase.night);
    _now = DateTime(2026, 10, 8, 7);
    await tester.pump(const Duration(minutes: 5));
    expect(_phase(tester), WorldPhase.night);
    d.setWorld(WorldChoice.automatic);
    await tester.pump();
    expect(_phase(tester), WorldPhase.morning);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('ohne Einstellung: Mittag, kein Timer', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SkyHost(
          child: Builder(
            builder: (BuildContext context) => Text(SkyScope.of(context).name),
          ),
        ),
      ),
    );
    expect(find.text('midday'), findsOneWidget);
    await tester.pump(const Duration(minutes: 2));
    expect(find.text('midday'), findsOneWidget);
  });
}
