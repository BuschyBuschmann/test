// `StaleNotice` (Ergänzung 2, A8): Text mit Zeitangabe, Aktion mit Ring und
// Status, Ansage bei Erfolg, Fokus bleibt bei Misserfolg; `formatStamp`.
import 'dart:async';

import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/date_format.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/components/stale_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  group('formatStamp', () {
    final DateTime now = DateTime(2026, 10, 14, 18, 30);
    test('heute, gestern, sonst Wochentag mit Datum', () {
      expect(formatStamp(DateTime(2026, 10, 14, 9, 12), now), 'heute, 09:12');
      expect(formatStamp(DateTime(2026, 10, 13, 23, 5), now), 'gestern, 23:05');
      expect(
        formatStamp(DateTime(2026, 10, 12, 7, 0), now),
        'Mo, 12. Okt., 07:00',
      );
    });
  });

  group('StaleNotice', () {
    Future<void> pump(
      WidgetTester tester,
      Future<bool> Function() onRefresh,
    ) async {
      await pumpApp(
        tester,
        StaleNotice(
          savedAt: DateTime(2026, 10, 14, 9, 12),
          clock: () => DateTime(2026, 10, 14, 18, 30),
          onRefresh: onRefresh,
        ),
      );
    }

    testWidgets('zeigt Stand, Hinweis und Aktion (≥ 48 dp)', (
      WidgetTester tester,
    ) async {
      await pump(tester, () async => true);
      expect(find.text('Nicht aktuell. Stand: heute, 09:12.'), findsOneWidget);
      expect(find.text(S.staleBody), findsOneWidget);
      expect(find.text(S.refresh), findsOneWidget);
      expect(
        tester.getSize(find.byKey(ProbeKeys.staleRefresh)).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('Vorgang: Ring und Status, Misserfolg: Fokus zurück, '
        'Erfolg: Ansage', (WidgetTester tester) async {
      Completer<bool> pending = Completer<bool>();
      await pump(tester, () => pending.future);
      await tester.tap(find.byKey(ProbeKeys.staleRefresh));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.bySemanticsLabel(S.busyLabel(S.refresh, S.refreshing)),
        findsOneWidget,
      );
      pending.complete(false);
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(StaleNotice), findsOneWidget);
      final BuildContext? focused = FocusManager.instance.primaryFocus?.context;
      expect(focused, isNotNull);
      bool inside = false;
      focused!.visitAncestorElements((Element e) {
        if (e.widget.key == ProbeKeys.staleRefresh) inside = true;
        return !inside;
      });
      expect(inside, isTrue, reason: 'Fokus bleibt auf dem Knopf');
      expect(tester.takeAnnouncements(), isEmpty);

      pending = Completer<bool>();
      await tester.tap(find.byKey(ProbeKeys.staleRefresh));
      await tester.pump();
      pending.complete(true);
      await tester.pump();
      await tester.pump();
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains(S.refreshedAnnouncement),
      );
    });
  });
}
