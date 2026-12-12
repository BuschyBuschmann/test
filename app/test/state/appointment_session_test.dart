// Eigene Termine über die Sitzung (F2-4b3 Paket B3-2; B3-A5, B3-A6, B3-A7,
// B3-A8, B3-A11, B3-A16): Schreibtor, Terminsicht (Framework, gesendet aber
// noch nicht neu geladen, Warteschlange), Reihenfolge, Neustart, Neubindung.
// Läuft über die echte Verdrahtung (`buildProductionBackend`) mit
// `FakePatientBackend`, das Termine wie der Server spiegelt.
import 'dart:async';

import 'package:curaone/data/state_store.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/record_view.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/backend_rig.dart';
import '../support/framework_builders.dart';

Future<void> settle([int rounds = 10]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

AppointmentDraft draft(
  String title, {
  int day = 14,
  int hour = 9,
  int minute = 30,
  String location = '',
}) => AppointmentDraft(
  title: title,
  date: LocalDay(2026, 10, day),
  time: DraftTime(hour, minute),
  location: location,
);

bool isAppointmentKind(OutboxEntry e) =>
    e.kind == OutboxKind.appointmentUpsert ||
    e.kind == OutboxKind.appointmentDelete;

void main() {
  late Rig r;

  /// Netz weg: jedes `send` scheitert vorübergehend.
  bool offline = false;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    offline = false;
    r = Rig();
    r.backend.onSend = (OutboxEntry e) async {
      if (offline) throw netFail;
    };
    addTearDown(() => r.dispose());
  });

  BackendSession session() => r.session;

  List<AppointmentEntry> view() => session().appointmentEntries();

  List<AppointmentEntry> withId(String id) => <AppointmentEntry>[
    for (final AppointmentEntry e in view())
      if (e.appointment.id == id) e,
  ];

  AppointmentEntry only(String id) {
    final List<AppointmentEntry> found = withId(id);
    expect(found, hasLength(1), reason: 'genau einmal in der Sicht: $id');
    return found.single;
  }

  List<OutboxEntry> queued() => <OutboxEntry>[
    for (final OutboxEntry e in session().sender.outbox.entries)
      if (isAppointmentKind(e)) e,
  ];

  List<OutboxKind> sentKinds() => <OutboxKind>[
    for (final OutboxEntry e in r.backend.sent) e.kind,
  ];

  Appointment? serverRow(String id) {
    for (final Appointment a
        in r.backend.framework?.appointments ?? <Appointment>[]) {
      if (a.id == id) return a;
    }
    return null;
  }

  Future<void> flush() async {
    await settle();
    await session().drainNow();
    await settle();
  }

  Future<void> ready() async {
    await r.bind();
    await r.controller.idle;
    r.backend.sent.clear();
    r.backend.calls.clear();
  }

  /// Hält nur das nächste `fetchFramework` an (die Antwort ist schon erzeugt:
  /// sie zeigt den Stand beim Aufruf).
  Completer<void> holdNextFetch() {
    final Completer<void> gate = Completer<void>();
    bool used = false;
    r.backend.beforeFrameworkReturn = () async {
      if (used) return;
      used = true;
      await gate.future;
    };
    return gate;
  }

  /// Eigener Termin, gesendet und neu geladen (Framework-Stand).
  Future<String> ownSentAppointment([String title = 'Arzt']) async {
    final AppointmentWrite w = await session().saveOwnAppointment(draft(title));
    expect(w.write, PlanWrite.applied);
    await flush();
    expect(serverRow(w.appointmentId!), isNotNull);
    expect(session().sentAppointmentCount, 0);
    return w.appointmentId!;
  }

  group('Anlegen, Ändern, Löschen (B3-A5, B3-A6, B3-A7)', () {
    test('offline: sofort sichtbar, Chip `sending` dann `waiting`, genau ein '
        'Upsert mit stabiler ID; Ändern ersetzt, unveränderter Inhalt ist '
        'wirkungslos', () async {
      await ready();
      offline = true;
      final AppointmentDraft d = draft('Arzt');
      final Future<AppointmentWrite> f = session().saveOwnAppointment(d);
      // Ohne `await`: der Eintrag steht schon in Warteschlange und Sicht.
      final List<AppointmentEntry> own = <AppointmentEntry>[
        for (final AppointmentEntry e in view())
          if (e.appointment.isOwn) e,
      ];
      expect(own, hasLength(1));
      expect(own.single.sync, AppointmentSync.sending);
      final AppointmentWrite w = await f;
      expect(w.write, PlanWrite.applied);
      final String id = w.appointmentId!;
      expect(own.single.appointment.id, id);

      await settle();
      expect(only(id).sync, AppointmentSync.waiting);
      expect(queued(), hasLength(1));
      final OutboxEntry e = queued().single;
      expect(e.kind, OutboxKind.appointmentUpsert);
      expect(e.payload['id'], id);
      expect(e.payload['patient_id'], kPatientId);
      expect(e.payload['starts_at'], d.startsAtUtc!.toIso8601String());
      expect(e.payload['title'], 'Arzt');
      expect(e.payload['location'], isNull);
      expect(e.payload['treater_id'], isNull);

      // Ändern: dieselbe ID, Titel und Ort getrimmt.
      final AppointmentWrite edit = await session().saveOwnAppointment(
        draft(' Arzt neu ', hour: 10, location: ' Praxis '),
        id: id,
      );
      expect(edit.write, PlanWrite.applied);
      expect(edit.appointmentId, id);
      expect(only(id).appointment.title, 'Arzt neu');
      expect(only(id).appointment.location, 'Praxis');
      expect(queued(), hasLength(2));
      expect(
        <Object?>{for (final OutboxEntry q in queued()) q.payload['id']},
        {id},
      );

      // Doppeltipp mit gleichem Inhalt: nichts eingereiht.
      final AppointmentWrite again = await session().saveOwnAppointment(
        draft('Arzt neu', hour: 10, location: 'Praxis'),
        id: id,
      );
      expect(again.write, PlanWrite.unchanged);
      expect(queued(), hasLength(2));

      offline = false;
      await flush();
      expect(sentKinds(), <OutboxKind>[
        OutboxKind.appointmentUpsert,
        OutboxKind.appointmentUpsert,
      ]);
      expect(queued(), isEmpty);
      expect(serverRow(id)?.title, 'Arzt neu');
      expect(serverRow(id)?.author, AppointmentAuthor.patient);
      expect(only(id).sync, AppointmentSync.none);
      expect(only(id).appointment.title, 'Arzt neu');
    });

    test('Löschen einer ausstehenden Anlage: Zeile sofort weg, Doppeltipp '
        'wirkungslos, am Server Anlage dann Löschung und kein Rest', () async {
      await ready();
      offline = true;
      final String id = (await session().saveOwnAppointment(draft('Arzt')))
          .appointmentId!;
      expect(await session().deleteOwnAppointment(id), PlanWrite.applied);
      expect(withId(id), isEmpty);
      expect(await session().deleteOwnAppointment(id), PlanWrite.unchanged);
      expect(
        <OutboxKind>[for (final OutboxEntry e in queued()) e.kind],
        <OutboxKind>[
          OutboxKind.appointmentUpsert,
          OutboxKind.appointmentDelete,
        ],
      );

      offline = false;
      await flush();
      expect(sentKinds(), <OutboxKind>[
        OutboxKind.appointmentUpsert,
        OutboxKind.appointmentDelete,
      ]);
      expect(serverRow(id), isNull);
      expect(r.backend.appointmentIds, isEmpty);
      expect(withId(id), isEmpty);
      expect(session().sentAppointmentCount, 0);
    });

    test('Doppelstunde (Sommerzeit-Ende): ändern erhält den gespeicherten '
        'Zeitpunkt, unverändert gilt nicht als geändert', () async {
      await ready();
      // 2026-10-25 01:30Z ist in Europe/Berlin 02:30 (CET), die zweite
      // „02:30“ der Nacht. Gegen feste UTC-Werte, in jeder Zeitzone gültig.
      final DateTime at = DateTime.utc(2026, 10, 25, 1, 30);
      final Framework base = r.backend.framework!;
      r.backend.framework = Framework(
        patient: base.patient,
        injury: base.injury,
        plan: base.plan,
        exercises: base.exercises,
        treaters: base.treaters,
        appointments: <Appointment>[
          ...base.appointments,
          Appointment(
            id: 'dz',
            startsAt: at,
            title: 'Arzt',
            author: AppointmentAuthor.patient,
          ),
        ],
        history: base.history,
      );
      await session().refreshFramework();
      final Appointment stored = only('dz').appointment;
      expect(stored.startsAt, at);

      // Unverändert gespeichert: keine Änderung.
      final AppointmentDraft same = AppointmentDraft.fromAppointment(stored);
      expect(
        (await session().saveOwnAppointment(same, id: 'dz')).write,
        PlanWrite.unchanged,
      );
      expect(queued(), isEmpty);

      // Nur den Titel geändert: `starts_at` bleibt der gespeicherte Wert.
      final AppointmentWrite w = await session().saveOwnAppointment(
        same.copyWith(title: 'Hausarzt'),
        id: 'dz',
      );
      expect(w.write, PlanWrite.applied);
      final OutboxEntry e = queued().single;
      expect(e.payload['starts_at'], at.toIso8601String());
      expect(e.payload['title'], 'Hausarzt');
      await flush();
      expect(serverRow('dz')!.startsAt, at);
    });

    test('Löschen eines gesendeten Termins: genau ein Delete', () async {
      await ready();
      final String id = await ownSentAppointment();
      r.backend.sent.clear();
      expect(await session().deleteOwnAppointment(id), PlanWrite.applied);
      expect(withId(id), isEmpty);
      await flush();
      expect(sentKinds(), <OutboxKind>[OutboxKind.appointmentDelete]);
      expect(serverRow(id), isNull);
      expect(withId(id), isEmpty);
    });

    test('FIFO: ein Haken davor geht vor dem Termin hinaus', () async {
      await ready();
      offline = true;
      expect(await session().checkItem('a'), PlanWrite.applied);
      await session().saveOwnAppointment(draft('Arzt'));
      offline = false;
      await flush();
      expect(sentKinds(), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.appointmentUpsert,
      ]);
    });

    test('Termine des Physios: weder ändern noch löschen; unbekannte ID und '
        'unvollständiger Entwurf wirkungslos', () async {
      await ready();
      expect(only('ap1').appointment.isOwn, isFalse);
      expect(
        (await session().saveOwnAppointment(draft('X'), id: 'ap1')).write,
        PlanWrite.unchanged,
      );
      expect(await session().deleteOwnAppointment('ap1'), PlanWrite.unchanged);
      expect(
        (await session().saveOwnAppointment(
          draft('X'),
          id: 'gibt-es-nicht',
        )).write,
        PlanWrite.unchanged,
      );
      expect(
        await session().deleteOwnAppointment('gibt-es-nicht'),
        PlanWrite.unchanged,
      );
      expect(
        (await session().saveOwnAppointment(
          const AppointmentDraft(title: '  '),
        )).write,
        PlanWrite.unchanged,
      );
      expect(queued(), isEmpty);
      expect(only('ap1').appointment.title, 'Kontrolle');
    });

    test('Server-Regel im Fake: ein Upsert/Delete auf die ID des Physios '
        'ändert dessen Termin nicht, auch nicht in der Sicht', () async {
      await ready();
      final Future<String?> f = session().records!.saveAppointment(
        appointmentId: 'ap1',
        startsAt: DateTime.utc(2026, 10, 20, 9),
        title: 'Überschrieben',
      );
      expect(only('ap1').appointment.title, 'Kontrolle');
      await f;
      await flush();
      await session().records!.deleteAppointment('ap1');
      await flush();
      await session().refreshFramework();
      expect(serverRow('ap1')?.title, 'Kontrolle');
      expect(serverRow('ap1')?.author, AppointmentAuthor.physio);
      expect(only('ap1').appointment.title, 'Kontrolle');
      expect(r.backend.appointmentIds, isEmpty);
    });

    test('ohne Bindung: Tor zu; Sicht leer', () async {
      expect(
        (await session().saveOwnAppointment(draft('Arzt'))).write,
        PlanWrite.blocked,
      );
      expect(await session().deleteOwnAppointment('x'), PlanWrite.blocked);
      expect(view(), isEmpty);
    });
  });

  group('Nach dem Senden (B3-A8)', () {
    test('gesendet, aber noch nicht neu geladen: ohne Lücke, ohne Duplikat, '
        'ohne Chip; das Neuladen übernimmt', () async {
      await ready();
      final List<int> counts = <int>[];
      String? id;
      int count() => <AppointmentEntry>[
        for (final AppointmentEntry e in view())
          if (e.appointment.title == 'Neu') e,
      ].length;
      session().addListener(() => counts.add(count()));
      final StreamSubscription<Outbox> sub = session().sender.changes.listen(
        (_) => counts.add(count()),
      );
      addTearDown(sub.cancel);
      final Completer<void> gate = holdNextFetch();

      id = (await session().saveOwnAppointment(draft('Neu'))).appointmentId;
      await settle();
      // Gesendet, Neuladen hängt: die Warteschlange ist leer, der Termin
      // steht aus der Überlagerung da.
      expect(r.backend.calls, contains('fetchFramework'));
      expect(queued(), isEmpty);
      expect(session().sentAppointmentCount, 1);
      expect(
        session().framework!.appointments.any((Appointment a) => a.id == id),
        isFalse,
      );
      expect(only(id!).sync, AppointmentSync.none);
      expect(only(id).appointment.author, AppointmentAuthor.patient);

      gate.complete();
      await settle();
      expect(session().sentAppointmentCount, 0);
      expect(
        session().framework!.appointments.any((Appointment a) => a.id == id),
        isTrue,
      );
      expect(only(id).sync, AppointmentSync.none);
      expect(counts, isNotEmpty);
      expect(counts.every((int c) => c == 1), isTrue, reason: '$counts');
    });

    test('ein älteres Laden, das nach dem neueren endet, wird nicht '
        'übernommen', () async {
      await ready();
      // A beginnt vor dem Senden und kennt den Termin nicht.
      final Completer<void> gate = holdNextFetch();
      final Future<void> older = session().refreshFramework();
      await settle();
      final String id = (await session().saveOwnAppointment(draft('Arzt')))
          .appointmentId!;
      await settle();
      // B (nach dem Senden) ist übernommen.
      expect(session().sentAppointmentCount, 0);
      expect(only(id).sync, AppointmentSync.none);
      gate.complete();
      await older;
      await settle();
      expect(only(id).sync, AppointmentSync.none);
      expect(
        session().framework!.appointments.any((Appointment a) => a.id == id),
        isTrue,
      );
    });

    test('ein älteres frisches Laden A (begann vor dem Senden) endet VOR dem '
        'Neuladen B; B hängt noch: der Termin steht genau einmal da', () async {
      await ready();
      // Die ersten beiden Ladevorgänge hängen einzeln: A (vor dem Senden) und
      // B (das Neuladen nach dem Senden).
      final List<Completer<void>> gates = <Completer<void>>[
        Completer<void>(),
        Completer<void>(),
      ];
      int started = 0;
      r.backend.beforeFrameworkReturn = () async {
        if (started < gates.length) await gates[started++].future;
      };
      final Future<void> older = session().refreshFramework();
      await settle();
      expect(started, 1, reason: 'A hängt');
      final String id = (await session().saveOwnAppointment(draft('Arzt')))
          .appointmentId!;
      await settle();
      expect(started, 2, reason: 'B (nach dem Senden) hängt');
      expect(session().sentAppointmentCount, 1);
      expect(only(id).sync, AppointmentSync.none);

      // A endet zuerst und kennt den Termin nicht: er darf nicht verschwinden.
      gates[0].complete();
      await older;
      await settle();
      expect(session().sentAppointmentCount, 1, reason: 'Überlagerung bleibt');
      expect(only(id).sync, AppointmentSync.none);

      // B endet: der Termin steht im Framework, die Überlagerung ist weg.
      gates[1].complete();
      await settle();
      expect(session().sentAppointmentCount, 0);
      expect(only(id).sync, AppointmentSync.none);
      expect(
        session().framework!.appointments.any((Appointment a) => a.id == id),
        isTrue,
      );
    });

    test('das frische Laden ersetzt die Überlagerung: ein danach am Server '
        'entfernter Termin ist weg', () async {
      await ready();
      final String id = await ownSentAppointment();
      // Ein anderes Gerät löscht ihn (Stand am Server).
      r.backend.framework = sampleFramework();
      await session().refreshFramework();
      expect(withId(id), isEmpty);
    });

    test('ein Zwischenspeicher-Stand (`stale`) räumt die Überlagerung nicht '
        'ab', () async {
      await ready();
      r.backend.fetchFrameworkError = netFail;
      final String id = (await session().saveOwnAppointment(draft('Arzt')))
          .appointmentId!;
      await settle();
      expect(session().frameworkStale, isTrue);
      expect(session().sentAppointmentCount, 1);
      expect(only(id).sync, AppointmentSync.none);

      r.backend.fetchFrameworkError = null;
      await session().refreshFramework();
      expect(session().frameworkStale, isFalse);
      expect(session().sentAppointmentCount, 0);
      expect(only(id).sync, AppointmentSync.none);
    });

    test('dauerhaft abgelehnt (R9): der Termin verschwindet ohne Meldung; '
        'eine abgelehnte Änderung zeigt wieder den Framework-Stand', () async {
      await ready();
      const BackendFailure denied = BackendFailure(
        FailureKind.rejected,
        sqlState: '42501',
      );
      r.backend.scriptedFailures.add(denied);
      final String id = (await session().saveOwnAppointment(draft('Arzt')))
          .appointmentId!;
      await flush();
      await session().refreshFramework();
      expect(withId(id), isEmpty);
      expect(serverRow(id), isNull);
      expect(session().sentAppointmentCount, 0);

      final String kept = await ownSentAppointment('Bleibt');
      r.backend.scriptedFailures.add(denied);
      await session().saveOwnAppointment(draft('Geändert'), id: kept);
      await flush();
      await session().refreshFramework();
      expect(only(kept).appointment.title, 'Bleibt');
    });
  });

  group('Schreibtor (B3-A11): nichts eingereiht, keine Zustandsänderung', () {
    /// Alle drei Wege bei geschlossenem Tor; Warteschlange und Sicht sind
    /// unmittelbar nach dem Aufruf unverändert.
    Future<void> expectBlocked(String ownId) async {
      final Outbox before = session().sender.outbox;
      final List<AppointmentEntry> viewBefore = view();
      final Future<AppointmentWrite> a = session().saveOwnAppointment(
        draft('Neu'),
      );
      final Future<AppointmentWrite> b = session().saveOwnAppointment(
        draft('Geändert'),
        id: ownId,
      );
      final Future<PlanWrite> c = session().deleteOwnAppointment(ownId);
      expect(identical(session().sender.outbox, before), isTrue);
      expect(view().length, viewBefore.length);
      expect((await a).write, PlanWrite.blocked);
      expect((await b).write, PlanWrite.blocked);
      expect(await c, PlanWrite.blocked);
      expect(session().canWrite, isFalse);
    }

    test('Kontrolle: offenes Tor schreibt', () async {
      await ready();
      final String id = await ownSentAppointment();
      expect(session().canWrite, isTrue);
      expect(
        (await session().saveOwnAppointment(draft('Neu'), id: id)).write,
        PlanWrite.applied,
      );
    });

    test('„Alles löschen“ läuft', () async {
      await ready();
      final String id = await ownSentAppointment();
      r.backend.deleteGate = Completer<void>();
      final Future<void> deleting = r.controller.deleteAll();
      await settle();
      expect(r.controller.isDeleting, isTrue);
      await expectBlocked(id);
      r.backend.deleteGate!.complete();
      await deleting;
      await flush();
      expect(queued(), isEmpty);
    });

    test('`dataGone` (Konto gelöscht, lokales Aufräumen offen)', () async {
      await ready();
      final String id = await ownSentAppointment();
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await expectLater(r.controller.deleteAll(), throwsA(anything));
      expect(r.controller.isDataGone, isTrue);
      await expectBlocked(id);
      await settle();
      expect(queued(), isEmpty);
    });

    test('Bindung gelöst: während des Aufräumens', () async {
      await ready();
      final String id = await ownSentAppointment();
      final Future<void> lost = session().handleBindingLost();
      expect(session().isBound, isTrue);
      await expectBlocked(id);
      await lost;
      await settle();
      expect(queued(), isEmpty);
      expect(session().isBound, isFalse);
    });

    test('nach gelöster Bindung: `blocked`, nicht `unavailable`', () async {
      await ready();
      final String id = await ownSentAppointment();
      await session().handleBindingLost();
      expect(session().framework, isNull);
      expect(
        (await session().saveOwnAppointment(draft('Neu'))).write,
        PlanWrite.blocked,
      );
      expect(await session().deleteOwnAppointment(id), PlanWrite.blocked);
      expect(session().sender.outbox.isEmpty, isTrue);
    });

    test('Neubindung läuft', () async {
      await ready();
      final String id = await ownSentAppointment();
      r.backend.redeemGate = Completer<void>();
      final Future<Object?> redeeming = session().redeem('ABCDE-FGHJK');
      await settle();
      expect(session().isBound, isTrue);
      await expectBlocked(id);
      r.backend.redeemGate!.complete();
      await redeeming;
    });
  });

  group('Neubindung, Löschen, Neustart', () {
    test('Neubindung an einen anderen Patienten: Warteschlange und '
        'Überlagerung leer, nichts des alten Kontos geht hinaus', () async {
      await ready();
      // Ein gesendeter, nicht neu geladener und ein ausstehender Termin.
      final Completer<void> gate = holdNextFetch();
      final String sent = (await session().saveOwnAppointment(
        draft('Gesendet'),
      )).appointmentId!;
      await settle();
      expect(session().sentAppointmentCount, 1);
      offline = true;
      final String pending = (await session().saveOwnAppointment(
        draft('Wartet'),
      )).appointmentId!;
      await settle();
      expect(queued(), hasLength(1));
      offline = false;

      r.backend.patientId = 'patient-2';
      r.backend.framework = sampleFramework(patientId: 'patient-2');
      r.backend.sent.clear();
      await session().redeem('ABCDE-FGHJK');
      gate.complete();
      await settle();
      await session().ensureFramework();
      await flush();

      expect(session().controller.state.account?.patientId, 'patient-2');
      expect(session().sentAppointmentCount, 0);
      expect(queued(), isEmpty);
      expect(withId(sent), isEmpty);
      expect(withId(pending), isEmpty);
      expect(
        r.backend.sent.where(isAppointmentKind),
        isEmpty,
        reason: 'kein Termin des alten Kontos nach der Neubindung',
      );
      expect(
        <String>[for (final AppointmentEntry e in view()) e.appointment.id],
        <String>['ap1'],
      );
    });

    test('„Alles löschen“ leert Warteschlange mit offenen Terminen und '
        'Überlagerung (B3-A16)', () async {
      await ready();
      final Completer<void> gate = holdNextFetch();
      await session().saveOwnAppointment(draft('Gesendet'));
      await settle();
      expect(session().sentAppointmentCount, 1);
      offline = true;
      await session().saveOwnAppointment(draft('Wartet'));
      await settle();
      expect(queued(), hasLength(1));
      offline = false;

      await r.controller.deleteAll();
      gate.complete();
      await settle();
      expect(session().sender.outbox.isEmpty, isTrue);
      expect(session().sentAppointmentCount, 0);
      expect(view(), isEmpty);
    });

    test('Neustart: ausstehende Termine bleiben in der Warteschlange '
        '(Reihenfolge, Chip `waiting`) und gehen danach hinaus', () async {
      await ready();
      offline = true;
      final String id = (await session().saveOwnAppointment(draft('Arzt')))
          .appointmentId!;
      await session().saveOwnAppointment(draft('Arzt neu'), id: id);
      final String gone = (await session().saveOwnAppointment(draft('Weg')))
          .appointmentId!;
      await session().deleteOwnAppointment(gone);
      await settle();
      await r.controller.idle;

      await r.restart();
      expect(await session().start(), SessionStart.ready);
      await session().ensureFramework();
      await settle();
      expect(
        <OutboxKind>[for (final OutboxEntry e in queued()) e.kind],
        <OutboxKind>[
          OutboxKind.appointmentUpsert,
          OutboxKind.appointmentUpsert,
          OutboxKind.appointmentUpsert,
          OutboxKind.appointmentDelete,
        ],
      );
      expect(only(id).appointment.title, 'Arzt neu');
      // Persistiert: der erste Eintrag hat Versuche. Hat irgendein Eintrag
      // der ID Versuche, wartet der Termin (B3-3-Korrektur), auch wenn die
      // Änderung dahinter noch nie versucht wurde.
      expect(queued().first.attempts, greaterThan(0));
      expect(only(id).sync, AppointmentSync.waiting);
      expect(withId(gone), isEmpty);

      offline = false;
      await flush();
      expect(queued(), isEmpty);
      expect(serverRow(id)?.title, 'Arzt neu');
      expect(serverRow(gone), isNull);
      expect(only(id).sync, AppointmentSync.none);
    });

    test('bekannte Grenze: nach dem Senden offline neu gestartet, ohne '
        'frisches Laden, fehlt der Termin bis zum nächsten Laden', () async {
      await ready();
      r.backend.fetchFrameworkError = netFail;
      final String id = (await session().saveOwnAppointment(draft('Arzt')))
          .appointmentId!;
      await settle();
      expect(only(id).sync, AppointmentSync.none);
      await r.controller.idle;

      await r.restart();
      await session().start();
      await session().ensureFramework();
      await settle();
      expect(session().frameworkStale, isTrue);
      expect(withId(id), isEmpty);

      r.backend.fetchFrameworkError = null;
      await session().refreshFramework();
      expect(only(id).sync, AppointmentSync.none);
    });
  });
}
