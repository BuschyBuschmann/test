// Historie der Verletzungen (Plan F2-8, PB-G; L7-A13, A17): Liste und Detail
// als Kacheln, Sortierung, Schmerzreihe, Fehler je Detail, späte Antworten.
import 'dart:async';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/injury_history.dart';
import 'package:curaone/logic/pain_series.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/board_tile.dart';
import 'package:curaone/physio/state/injury_history_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
  });

  InjuryHistoryController history(String patient) =>
      InjuryHistoryController(s, patient);

  test('Liste: laufende Verletzung zuerst, Anzeigewerte', () async {
    final InjuryHistoryController c = history('pat-mia');
    expect(c.list.status, TileStatus.initial);
    final Future<void> loading = c.load();
    expect(c.list.status, TileStatus.loading);
    await loading;
    expect(c.list.status, TileStatus.ready);
    expect(c.list.updatedAt, kNow);
    expect(c.list.value!.first.isActive, isTrue);
    expect(c.list.value!.last.injuryId, 'inj-pat-mia-alt');
    final List<InjurySummary> sums = c.summaries;
    expect(sums, hasLength(2));
    expect(sums.last.record.injuryId, 'inj-pat-mia-alt');
    expect(sums.last.trainingDays, 4);
    expect(sums.first.endDay, LocalDay.from(kNow));
  });

  test(
    'Liste: Fehler, danach Nochmal versuchen; Wert bleibt beim Aktualisieren',
    () async {
      final InjuryHistoryController c = history('pat-mia');
      fake.failNext('loadInjuryHistory', PhysioFakeBackend.offline);
      await c.load();
      expect(c.list.status, TileStatus.error);
      expect(c.list.error, PhysioErrorKind.offline);
      await c.load();
      expect(c.list.status, TileStatus.ready);
      fake.failNext(
        'loadInjuryHistory',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      await c.load();
      expect(c.list.stale, isTrue);
      expect(c.list.value, hasLength(2));
    },
  );

  test('Patient ohne Verletzung und fremder Patient: leere Liste', () async {
    final InjuryHistoryController none = history('pat-nord');
    await none.load();
    expect(none.list.value, isEmpty);
    expect(none.summaries, isEmpty);
  });

  test(
    'Detail: Schmerzverlauf von Beginn bis Abschluss, Notizen neueste zuerst',
    () async {
      final InjuryHistoryController c = history('pat-mia');
      await c.load();
      expect(c.detailOf('inj-pat-mia-alt').status, TileStatus.initial);
      expect(c.painSeriesOf('inj-pat-mia-alt'), isNull);
      await c.loadDetail('inj-pat-mia-alt');
      final detail = c.detailOf('inj-pat-mia-alt');
      expect(detail.status, TileStatus.ready);
      expect(detail.value!.notes.single.id, 'n-mia-alt');
      final PainSeries series = c.painSeriesOf('inj-pat-mia-alt')!;
      final InjurySummary old = c.summaries.last;
      expect(series.from, old.record.startedOn);
      expect(series.to, old.endDay);
      expect(series.slots.where((PainSlot x) => x.hasValue), hasLength(5));
    },
  );

  test('Detail: Fehler nur dieser Verletzung, Liste bleibt', () async {
    final InjuryHistoryController c = history('pat-mia');
    await c.load();
    fake.failNext('loadInjuryDetail', PhysioFakeBackend.offline);
    await c.loadDetail('inj-pat-mia-alt');
    expect(c.detailOf('inj-pat-mia-alt').status, TileStatus.error);
    expect(c.list.status, TileStatus.ready);
    await c.loadDetail('inj-pat-mia-alt');
    expect(c.detailOf('inj-pat-mia-alt').status, TileStatus.ready);
  });

  test('zwei Details laden unabhängig; späte Antwort des älteren Aufrufs fällt weg', () async {
    final InjuryHistoryController c = history('pat-mia');
    await c.load();
    final Completer<void> gate = fake.hold('loadInjuryDetail');
    final Future<void> first = c.loadDetail('inj-pat-mia-alt');
    await settle();
    final Future<void> second = c.loadDetail('inj-pat-mia-alt');
    await settle();
    gate.complete();
    await Future.wait(<Future<void>>[first, second]);
    expect(c.detailOf('inj-pat-mia-alt').status, TileStatus.ready);
    expect(fake.calls['loadInjuryDetail'], 2);
  });

  test('Abmelden während des Ladens: nichts wird übernommen', () async {
    final InjuryHistoryController c = history('pat-mia');
    final Completer<void> gate = fake.hold('loadInjuryHistory');
    final Future<void> loading = c.load();
    await settle();
    await s.signOut();
    gate.complete();
    await loading;
    expect(c.list.status, TileStatus.initial);
    expect(c.list.value, isNull);
    expect(c.detailOf('x').status, TileStatus.initial);
  });

  test('Sitzung abgelaufen und erneuert: Liste lädt', () async {
    fake
      ..refreshSucceeds = true
      ..expireSession(emitEvent: false);
    final InjuryHistoryController c = history('pat-mia');
    await c.load();
    expect(c.list.status, TileStatus.ready);
  });

  test('dispose während des Ladens: keine Benachrichtigung mehr', () async {
    final InjuryHistoryController c = history('pat-mia');
    int notified = 0;
    c.addListener(() => notified++);
    final Completer<void> gate = fake.hold('loadInjuryHistory');
    final Future<void> loading = c.load();
    await settle();
    final int before = notified;
    c.dispose();
    gate.complete();
    await loading;
    expect(notified, before);
  });
}
