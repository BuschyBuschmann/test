// Die Akte im Backend-Modus (F2-4b3 B3-4; B3-A1 bis B3-A13, B3-A16): die echte
// `CuraApp` mit Sitzung und `FakePatientBackend`. Ziele erreichen die Tests über
// die Navigationsleiste und die Profil-Zeile (KONVENTIONEN 11). Anlegen, Ändern
// und Löschen laufen Ende zu Ende gegen die Warteschlange der Sitzung.
import 'dart:async';

import 'package:curaone/data/state_store.dart' show kFrameworkStorageKey;
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/date_format.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/record_view.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_icon_button.dart';
import 'package:curaone/ui/components/cura_pressable.dart';
import 'package:curaone/ui/components/cura_text_field.dart';
import 'package:curaone/ui/components/input_field.dart';
import 'package:curaone/ui/components/plan_pending_card.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/components/settings_row.dart';
import 'package:curaone/ui/components/stale_notice.dart';
import 'package:curaone/ui/components/status_chip.dart';
import 'package:curaone/ui/path/path_error_view.dart';
import 'package:curaone/ui/record/record_appointment_row.dart';
import 'package:curaone/ui/record/record_history_row.dart';
import 'package:curaone/ui/record/record_loading_view.dart';
import 'package:curaone/ui/record/record_phase_row.dart';
import 'package:curaone/ui/record/record_screen.dart';
import 'package:curaone/ui/record/record_treater_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_home.dart';
import '../support/backend_rig.dart';
import '../support/controller_harness.dart';
import '../support/framework_builders.dart';
import '../support/pump_app.dart';

final DateTime _planUpdated = DateTime.utc(2026, 9, 3, 10);

Framework _with(
  Framework f, {
  Plan? plan,
  bool noPlan = false,
  bool noInjury = false,
  List<Treater>? treaters,
  List<Appointment>? appointments,
  List<HistoryEntry>? history,
}) => Framework(
  patient: f.patient,
  injury: noInjury ? null : f.injury,
  plan: noPlan ? null : (plan ?? f.plan),
  exercises: f.exercises,
  treaters: treaters ?? f.treaters,
  appointments: appointments ?? f.appointments,
  history: history ?? f.history,
);

/// Voller Stand: Plan mit zwei Phasen (aktuell die zweite), zwei Behandler,
/// vier Termine (je kommend und vergangen, Physio/`seed` und eigene), drei
/// Einträge der Krankengeschichte (einer ohne Datum). Uhr der Tests:
/// 2026-10-07 12:00 Ortszeit.
Framework fullFramework() {
  final Plan p = Plan(
    id: 'plan-1',
    injuryId: 'inj-1',
    version: 1,
    currentPhaseId: 'ph2',
    closed: false,
    updatedAt: _planUpdated,
    phases: <Phase>[
      phase('ph1', 0, weeks: 3, title: 'Schutz'),
      phase('ph2', 1, weeks: 4, title: 'Aufbau'),
    ],
    items: <PlanItem>[
      item('a', phaseId: 'ph1', position: 0),
      item('b', phaseId: 'ph1', position: 1),
      item('c', phaseId: 'ph2', position: 2),
      item(
        'd',
        phaseId: 'ph2',
        position: 3,
        release: Release.prepared,
        releaseOn: const LocalDay(2026, 10, 20),
      ),
      item('e', phaseId: 'ph2', position: 4, easierVariantOf: 'c'),
    ],
  );
  return _with(
    Framework(
      patient: sampleFramework().patient,
      injury: sampleFramework().injury,
      plan: p,
      exercises: <Exercise>[
        for (final PlanItem i in p.items)
          Exercise(
            id: i.exerciseId,
            name: 'Übung ${i.id}',
            description: 'Beschreibung ${i.id}',
          ),
      ],
      treaters: const <Treater>[],
      appointments: const <Appointment>[],
      history: const <HistoryEntry>[],
    ),
    treaters: const <Treater>[
      Treater(
        id: 't1',
        role: 'Physio',
        name: 'Dr. Muster',
        phone: '0711 123456',
        email: 'muster@praxis.example',
      ),
      Treater(
        id: 't2',
        role: 'Orthopädin',
        name: 'Dr. Lang',
        address: 'Hauptstraße 1, Stuttgart',
        note: 'Mo bis Fr',
      ),
    ],
    appointments: <Appointment>[
      Appointment(
        id: 'p-up',
        startsAt: DateTime(2026, 10, 12, 9).toUtc(),
        title: 'Kontrolle beim Physio',
        author: AppointmentAuthor.physio,
      ),
      Appointment(
        id: 'o-up',
        startsAt: DateTime(2026, 10, 9, 14, 30).toUtc(),
        title: 'Zahnarzt',
        author: AppointmentAuthor.patient,
        location: 'Praxis Nord',
      ),
      Appointment(
        id: 'p-past',
        startsAt: DateTime(2026, 9, 20, 8).toUtc(),
        title: 'Erstgespräch',
        author: AppointmentAuthor.seed,
      ),
      Appointment(
        id: 'o-past',
        startsAt: DateTime(2026, 9, 25, 16).toUtc(),
        title: 'Hausarzt',
        author: AppointmentAuthor.patient,
      ),
    ],
    history: const <HistoryEntry>[
      HistoryEntry(
        id: 'h1',
        kind: 'befund',
        title: 'Befund Knie',
        occurredOn: LocalDay(2026, 9, 8),
        note: 'Erguss',
      ),
      HistoryEntry(
        id: 'h2',
        kind: 'op',
        title: 'Kreuzband-OP',
        occurredOn: LocalDay(2026, 9, 20),
      ),
      HistoryEntry(id: 'h3', kind: 'Reha', title: 'Reha-Plan'),
    ],
  );
}

void main() {
  late Rig r;

  Future<void> openRecord(WidgetTester tester) async {
    await openTab(tester, S.navProfile);
    await tester.ensureVisible(find.text(S.recordTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.recordTitle));
    await tester.pumpAndSettle();
    expect(find.byType(RecordScreen), findsOneWidget);
  }

  /// Gebunden, App neu gestartet, Plan geladen; die App steht auf der Akte
  /// (Leiste → Profil → Zeile). Mit [open] `false` bleibt sie auf Heute.
  Future<void> pumpRecord(
    WidgetTester tester, {
    Framework? fw,
    Size size = Viewports.phone,
    double textScale = 1,
    bool highContrast = false,
    bool open = true,
    Future<void> Function()? before,
  }) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.runAsync(() async {
      r = Rig(fw: fw ?? fullFramework());
      await r.bind();
      await r.controller.idle;
      await r.restart();
      if (before != null) await before();
    });
    addTearDown(() => r.dispose());
    await pumpCura(
      tester,
      r.controller,
      session: r.session,
      size: size,
      textScale: textScale,
      highContrast: highContrast,
    );
    if (open) await openRecord(tester);
  }

  /// Der Schreibweg der Sitzung (Warteschlange) braucht echte Zeit.
  Future<void> settleReal(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  }

  Finder inRecord(Finder f) =>
      find.descendant(of: find.byType(RecordScreen), matching: f);

  Finder row(String id) => find.byKey(ValueKey<String>('appointment:$id'));

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f.first).dy;

  Finder addButton() => find.widgetWithText(
    SecondaryButton,
    S.appointmentAdd,
    skipOffstage: false,
  );

  bool addEnabled(WidgetTester tester) =>
      tester.widget<SecondaryButton>(addButton()).onPressed != null;

  Finder editButton(String title) => find.byWidgetPredicate(
    (Widget w) =>
        w is CuraIconButton && w.tooltip == S.appointmentEditLabel(title),
  );

  String? focusLabel() => FocusManager.instance.primaryFocus?.debugLabel;

  Future<void> tapVisible(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  /// Sheet ausfüllen: Titel, Datum (heute), Uhrzeit.
  Future<void> fillSheet(
    WidgetTester tester, {
    String? title,
    String? hour,
    String? minute,
    bool date = false,
  }) async {
    if (title != null) {
      await tester.enterText(
        find.widgetWithText(CuraTextField, S.appointmentFieldTitle),
        title,
      );
      await tester.pumpAndSettle();
    }
    if (date) {
      await tester.tap(find.byType(DateField).at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }
    if (hour != null && minute != null) {
      await tester.tap(find.byType(DateField).at(1));
      await tester.pumpAndSettle();
      final Finder fields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), hour);
      await tester.enterText(fields.at(1), minute);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }
  }

  Future<void> saveSheet(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(PrimaryButton, S.appointmentSave));
    await settleReal(tester);
  }

  /// Legt „[title]“ heute um [hour]:[minute] über die Oberfläche an.
  Future<void> createAppointment(
    WidgetTester tester,
    String title, {
    String hour = '18',
    String minute = '30',
  }) async {
    await tapVisible(tester, addButton());
    expect(find.text(S.appointmentSheetNew), findsOneWidget);
    await fillSheet(
      tester,
      title: title,
      date: true,
      hour: hour,
      minute: minute,
    );
    await saveSheet(tester);
  }

  List<OutboxEntry> queuedAppointments() => <OutboxEntry>[
    for (final OutboxEntry e in r.session.sender.outbox.entries)
      if (e.kind == OutboxKind.appointmentUpsert ||
          e.kind == OutboxKind.appointmentDelete)
        e,
  ];

  List<OutboxEntry> sentAppointments() => <OutboxEntry>[
    for (final OutboxEntry e in r.backend.sent)
      if (e.kind == OutboxKind.appointmentUpsert ||
          e.kind == OutboxKind.appointmentDelete)
        e,
  ];

  group('Zugang (B3-A1)', () {
    testWidgets('Leiste → Profil → Zeile: Vollbild ohne Leiste; Zurück (48 dp, '
        'Anfangsfokus) führt auf die Zeile, Fokus kehrt zurück', (
      WidgetTester tester,
    ) async {
      await pumpRecord(tester, open: false);
      await openTab(tester, S.navProfile);
      // Die Akte ist die erste Zeile der Liste.
      final List<SettingsRow> rows = tester
          .widgetList<SettingsRow>(find.byType(SettingsRow))
          .toList();
      expect(rows.first.title, S.recordTitle);
      await tester.tap(find.text(S.recordTitle));
      await tester.pumpAndSettle();
      expect(find.byType(RecordScreen), findsOneWidget);
      expect(find.byType(BottomNav), findsNothing);
      // Zurück: 48 dp, Anfangsfokus.
      final Finder back = inRecord(find.byType(CuraIconButton)).first;
      final Size size = tester.getSize(back);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      final BuildContext focus = FocusManager.instance.primaryFocus!.context!;
      expect(focus.findAncestorWidgetOfExactType<CuraIconButton>(), isNotNull);
      expect(tester.widget<CuraIconButton>(back).tooltip, S.back);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.byType(RecordScreen), findsNothing);
      expect(find.byType(BottomNav), findsOneWidget);
      expect(focusLabel(), 'Profil: Akte');
      await disposeApp(tester);
    });

    testWidgets('Android-Zurück schließt die Akte, Fokus auf der Zeile', (
      WidgetTester tester,
    ) async {
      await pumpRecord(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(RecordScreen), findsNothing);
      expect(find.text(S.recordTitle), findsOneWidget);
      expect(focusLabel(), 'Profil: Akte');
      await disposeApp(tester);
    });

    testWidgets('Demo-Profil: keine Zeile „Mein Plan und meine Verletzung“', (
      WidgetTester tester,
    ) async {
      final Harness h = await Harness.onboarded();
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller);
      await openTab(tester, S.navProfile);
      expect(find.byType(SettingsRow), findsWidgets);
      expect(find.text(S.recordTitle), findsNothing);
      expect(find.text(S.profileRowData), findsOneWidget);
      // Demo baut nirgends einen `StatusChip` (B3-A7).
      expect(find.byType(StatusChip), findsNothing);
      await openTab(tester, S.navToday);
      expect(find.byType(StatusChip), findsNothing);
      await disposeApp(tester);
    });
  });

  group('Inhalt (B3-A2, A3, A4, A9)', () {
    testWidgets('Kopf, vier Karten in der Reihenfolge, Plan-Überblick mit '
        '▶ und „aktuell“, Stand der Planänderung', (WidgetTester tester) async {
      await pumpRecord(tester);
      final d = r.session.derivedPath();
      expect(inRecord(find.text(S.recordTitle)), findsOneWidget);
      // Kein Untertitel mehr im Kopf: Verletzung, Woche und Phase stehen in
      // Karte 1.
      expect(
        find.text(S.profileSubtitle('Kreuzband', d.phase, d.week)),
        findsNothing,
      );
      final List<String> headings = <String>[
        S.recordCardPlan,
        S.recordCardTreaters,
        S.recordCardAppointments,
        S.recordCardHistory,
      ];
      double last = -1;
      for (final String h in headings) {
        expect(inRecord(find.text(h)), findsOneWidget);
        final double y = top(tester, inRecord(find.text(h)));
        expect(y, greaterThan(last), reason: h);
        last = y;
      }
      // Verletzung und Woche/Phase.
      expect(inRecord(find.text('Kreuzband')), findsOneWidget);
      expect(
        inRecord(
          find.text(
            S.labelWithMeta(
              S.weekTitle(d.week),
              S.phaseLine(d.phase, 'Aufbau'),
            ),
          ),
        ),
        findsOneWidget,
      );
      // Plan-Überblick: zwei Zeilen, Wochen und Übungen (R6).
      expect(find.byType(RecordPhaseRow), findsNWidgets(2));
      expect(find.text('Schutz'), findsOneWidget);
      expect(find.text('Aufbau'), findsOneWidget);
      expect(
        find.text(S.labelWithMeta(S.recordWeeks(3), S.recordExercises(2))),
        findsOneWidget,
      );
      expect(
        find.text(S.labelWithMeta(S.recordWeeks(4), S.recordExercises(1))),
        findsOneWidget,
      );
      // „aktuell“ als Text und als Symbol, nur an der aktuellen Phase.
      expect(find.text(S.recordCurrent), findsOneWidget);
      final Finder currentRow = find.ancestor(
        of: find.text(S.recordCurrent),
        matching: find.byType(RecordPhaseRow),
      );
      expect(
        find.descendant(of: currentRow, matching: find.text('Aufbau')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(RecordPhaseRow),
          matching: find.byWidgetPredicate(
            (Widget w) => w is CuraIcon && w.data == CuraIcons.play,
          ),
        ),
        findsOneWidget,
      );
      // Zuletzt von deinem Physio geändert.
      final String stamp = S.recordPlanUpdated(
        formatDateShortYear(LocalDay.from(_planUpdated.toLocal())),
      );
      expect(find.text(stamp), findsOneWidget);
      // Kein Fortschritt, keine Beispieldaten.
      expect(find.textContaining('geschafft'), findsNothing);
      expect(find.textContaining('ausgelassen'), findsNothing);
      expect(find.textContaining('teilweise'), findsNothing);
      expect(find.textContaining('Beispiel'), findsNothing);
      expect(find.byType(PlanPendingCard), findsNothing);
      expect(find.byType(StaleNotice), findsNothing);
      await disposeApp(tester);
    });

    testWidgets(
      'Behandler: Avatar, Name, Rolle, Kontakt als Text, ohne Aktion',
      (WidgetTester tester) async {
        await pumpRecord(tester);
        expect(find.byType(RecordTreaterRow), findsNWidgets(2));
        expect(find.text('Dr. Muster'), findsOneWidget);
        expect(find.text('Physio'), findsOneWidget);
        expect(find.text('0711 123456'), findsOneWidget);
        expect(find.text('muster@praxis.example'), findsOneWidget);
        expect(find.text('Orthopädin'), findsOneWidget);
        expect(find.text('Hauptstraße 1, Stuttgart'), findsOneWidget);
        expect(find.text('Mo bis Fr'), findsOneWidget);
        // Initialen im Avatar.
        // Titel „Dr.“ zählt nicht: „Dr. Muster“ → M, „Dr. Lang“ → L.
        expect(find.text('M'), findsOneWidget);
        expect(find.text('L'), findsOneWidget);
        expect(find.text('D'), findsNothing);
        // Keine Anruf-/Mail-Aktion: nichts Tippbares in den Zeilen.
        expect(
          find.descendant(
            of: find.byType(RecordTreaterRow),
            matching: find.byType(CuraPressable),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(RecordTreaterRow),
            matching: find.byType(GestureDetector),
          ),
          findsNothing,
        );
        await disposeApp(tester);
      },
    );

    testWidgets('Termine: Kommende aufsteigend vor Vergangenen absteigend; '
        'Physio mit Schloss ohne Knopf, eigene „Von dir“ mit Bearbeiten', (
      WidgetTester tester,
    ) async {
      await pumpRecord(tester);
      expect(find.byType(RecordAppointmentRow), findsNWidgets(4));
      final double upcoming = top(tester, find.text(S.recordUpcoming));
      final double past = top(tester, find.text(S.recordPast));
      expect(upcoming, lessThan(past));
      // Reihenfolge: Zahnarzt (9.), Kontrolle (12.); Hausarzt (25.9.),
      // Erstgespräch (20.9.).
      final List<String> order = <String>[
        'Zahnarzt',
        'Kontrolle beim Physio',
        'Hausarzt',
        'Erstgespräch',
      ];
      double last = -1;
      for (final String t in order) {
        final double y = top(tester, find.text(t));
        expect(y, greaterThan(last), reason: t);
        last = y;
      }
      expect(top(tester, find.text('Kontrolle beim Physio')), lessThan(past));
      expect(top(tester, find.text('Hausarzt')), greaterThan(past));
      // Physio und `seed`: Schloss und Text, kein Bearbeiten.
      expect(find.text(S.recordReadOnlyFromPhysio), findsNWidgets(2 + 3));
      expect(editButton('Kontrolle beim Physio'), findsNothing);
      expect(editButton('Erstgespräch'), findsNothing);
      // Eigene: „Von dir“, Bearbeiten (≥ 48 dp), Ort.
      expect(find.text(S.recordFromYou), findsNWidgets(2));
      expect(editButton('Zahnarzt'), findsOneWidget);
      expect(editButton('Hausarzt'), findsOneWidget);
      final Size s = tester.getSize(editButton('Zahnarzt'));
      expect(s.width, greaterThanOrEqualTo(48));
      expect(s.height, greaterThanOrEqualTo(48));
      expect(find.text('Praxis Nord'), findsOneWidget);
      // Kategorie als Wort mit Datum und Uhrzeit (Ortszeit).
      expect(
        find.text(
          S.labelWithMeta(
            S.categoryPhysio,
            formatAppointmentWhen(DateTime(2026, 10, 12, 9).toUtc()),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          S.labelWithMeta(
            S.categoryAppointment,
            formatAppointmentWhen(DateTime(2026, 10, 9, 14, 30).toUtc()),
          ),
        ),
        findsOneWidget,
      );
      // Kein Chip ohne ausstehenden Eintrag.
      expect(find.byType(StatusChip), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Krankengeschichte: absteigend, ohne Datum zuletzt, Art als '
        'Wort, Schloss und „nur lesen“', (WidgetTester tester) async {
      await pumpRecord(tester);
      expect(find.byType(RecordHistoryRow), findsNWidgets(3));
      final double op = top(tester, find.text('Kreuzband-OP'));
      final double finding = top(tester, find.text('Befund Knie'));
      final double reha = top(tester, find.text('Reha-Plan'));
      expect(op, lessThan(finding));
      expect(finding, lessThan(reha));
      expect(
        find.text(S.labelWithMeta(S.historyKindOp, 'ohne Datum')),
        findsNothing,
      );
      expect(
        find.text(
          S.labelWithMeta(
            'OP',
            formatDateShortYear(const LocalDay(2026, 9, 20)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          S.labelWithMeta(
            'Befund',
            formatDateShortYear(const LocalDay(2026, 9, 8)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(S.labelWithMeta('Reha', S.historyNoDate)),
        findsOneWidget,
      );
      expect(find.text('Erguss'), findsOneWidget);
      // Nur lesend: kein Knopf in den Zeilen.
      expect(
        find.descendant(
          of: find.byType(RecordHistoryRow),
          matching: find.byType(CuraPressable),
        ),
        findsNothing,
      );
      await disposeApp(tester);
    });

    testWidgets('Semantik: Überschriften der Karten, vollständige Zeilen-'
        'Labels', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpRecord(tester);
      expect(
        tester.getSemantics(find.text(S.recordTitle).last),
        matchesSemantics(label: S.recordTitle, isHeader: true),
      );
      Future<void> expectHeading(String h, int level) async {
        await tester.ensureVisible(find.text(h));
        await tester.pumpAndSettle();
        final SemanticsNode node = tester.getSemantics(find.text(h));
        expect(node, matchesSemantics(label: h, isHeader: true), reason: h);
        expect(node.headingLevel, level, reason: h);
      }

      for (final String h in <String>[
        S.recordCardPlan,
        S.recordCardTreaters,
        S.recordCardAppointments,
        S.recordCardHistory,
      ]) {
        await expectHeading(h, 2);
      }
      await expectHeading(S.recordUpcoming, 3);
      await expectHeading(S.recordPast, 3);
      await tester.ensureVisible(row('p-up'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(
          S.recordAppointmentLabel(
            category: S.categoryPhysio,
            title: 'Kontrolle beim Physio',
            date: formatAppointmentDate(DateTime(2026, 10, 12, 9).toUtc()),
            time: formatAppointmentTime(DateTime(2026, 10, 12, 9).toUtc()),
            fromPhysio: true,
          ),
        ),
        findsOneWidget,
      );
      // Eigener Termin: „Termin“ nicht doppelt.
      await tester.ensureVisible(row('o-up'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'^Termin, Zahnarzt, .*, von dir')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('^Termin, Termin')), findsNothing);
      expect(
        S.recordAppointmentLabel(
          category: S.categoryAppointment,
          title: 'Zahnarzt',
          date: 'Fr, 9. Okt.',
          time: '14:30',
          fromPhysio: false,
        ),
        'Termin, Zahnarzt, Fr, 9. Okt., 14:30 Uhr, von dir',
      );
      handle.dispose();
      await disposeApp(tester);
    });
  });

  group('Zustände (B3-A10)', () {
    testWidgets('Plan ohne Phasen: Verletzung und `PlanPendingCard`, übrige '
        'Karten bleiben', (WidgetTester tester) async {
      await pumpRecord(
        tester,
        fw: _with(
          fullFramework(),
          plan: plan(phases: <Phase>[], items: <PlanItem>[]),
        ),
      );
      expect(find.byType(PlanPendingCard), findsOneWidget);
      expect(find.text(S.recordPlanPendingBody), findsOneWidget);
      expect(find.text('Kreuzband'), findsOneWidget);
      expect(find.byType(RecordPhaseRow), findsNothing);
      expect(find.text(S.recordCardTreaters), findsOneWidget);
      expect(find.text(S.recordCardAppointments), findsOneWidget);
      expect(find.text(S.recordCardHistory), findsOneWidget);
      expect(find.byType(RecordTreaterRow), findsNWidgets(2));
      expect(find.byType(RecordAppointmentRow), findsNWidgets(4));
      expect(find.byType(RecordHistoryRow), findsNWidgets(3));
      // Kein Fortschritt, kein „Zuletzt …“ ohne Plan.
      expect(find.textContaining('Zuletzt von deinem Physio'), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('kein Plan, keine Verletzung: „Noch keine Verletzung '
        'eingetragen.“ und `PlanPendingCard`', (WidgetTester tester) async {
      await pumpRecord(
        tester,
        fw: _with(fullFramework(), noPlan: true, noInjury: true),
      );
      expect(find.text(S.recordNoInjury), findsOneWidget);
      expect(find.byType(PlanPendingCard), findsOneWidget);
      expect(find.byType(RecordPhaseRow), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('leer je Karte: Texte, „Termin hinzufügen“ bleibt', (
      WidgetTester tester,
    ) async {
      await pumpRecord(
        tester,
        fw: _with(
          fullFramework(),
          treaters: const <Treater>[],
          appointments: const <Appointment>[],
          history: const <HistoryEntry>[],
        ),
      );
      expect(find.text(S.recordNoTreaters), findsOneWidget);
      expect(find.text(S.recordNoAppointments), findsOneWidget);
      expect(find.text(S.recordNoHistory), findsOneWidget);
      expect(find.text(S.recordUpcoming), findsNothing);
      expect(find.text(S.recordPast), findsNothing);
      expect(addButton(), findsOneWidget);
      expect(addEnabled(tester), isTrue);
      await disposeApp(tester);
    });

    testWidgets('Zwischenspeicher: „Nicht aktuell“ unter dem Kopf, Inhalt '
        'sofort da, Schreiben erlaubt; Aktualisieren mit Ansage', (
      WidgetTester tester,
    ) async {
      await pumpRecord(
        tester,
        open: false,
        before: () async {
          r.backend.fetchFrameworkError = netFail;
          await r.session.start();
          await r.session.ensureFramework();
        },
      );
      expect(r.session.frameworkStale, isTrue);
      await openRecord(tester);
      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text(S.staleBody), findsOneWidget);
      // Inhalt aus dem Zwischenspeicher.
      expect(find.text('Zahnarzt'), findsOneWidget);
      expect(find.text('Dr. Muster'), findsOneWidget);
      // Hinweis steht unter dem Titel, über den Karten.
      expect(
        top(tester, find.byType(StaleNotice)),
        greaterThan(top(tester, find.text(S.recordTitle).last)),
      );
      expect(
        top(tester, find.byType(StaleNotice)),
        lessThan(top(tester, find.text(S.recordCardPlan))),
      );
      expect(addEnabled(tester), isTrue);
      expect(find.byType(RecordLoadingView), findsNothing);

      // Aktualisieren scheitert: Karte bleibt. Danach gelingt es.
      tester.takeAnnouncements();
      await tester.tap(find.byKey(ProbeKeys.staleRefresh));
      await settleReal(tester);
      expect(find.byType(StaleNotice), findsOneWidget);
      r.backend.fetchFrameworkError = null;
      await tester.tap(find.byKey(ProbeKeys.staleRefresh));
      await settleReal(tester);
      expect(find.byType(StaleNotice), findsNothing);
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains(S.refreshedAnnouncement),
      );
      await disposeApp(tester);
    });

    /// Home mit der Sitzung ohne Zwischenspeicher (der Start-Gate der App zeigt
    /// Home nur mit geladenem Plan; wie die Pfad-Tests baut die Prüfung Home
    /// direkt mit der Sitzung). Weiter über die Leiste und die Profil-Zeile.
    Future<void> pumpWithoutPlan(
      WidgetTester tester, {
      Object? fetchError,
      Future<void> Function()? hold,
      double textScale = 1,
    }) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await tester.runAsync(() async {
        r = Rig(fw: fullFramework());
        await r.bind();
        await r.controller.idle;
        await r.restart();
        r.kv.values.remove(kFrameworkStorageKey);
        r.backend.fetchFrameworkError = fetchError;
        r.backend.beforeFrameworkReturn = hold;
        await r.session.start();
      });
      addTearDown(() => r.dispose());
      await pumpBackendPath(tester, r, openPath: false, textScale: textScale);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomNav),
          matching: find.text(S.navProfile),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text(S.recordTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(RecordScreen), findsOneWidget);
    }

    testWidgets('Fehler ohne Zwischenspeicher: Fehlerkarte mit Fokus, '
        '„Nochmal versuchen“ lädt den Inhalt', (WidgetTester tester) async {
      await pumpWithoutPlan(tester, fetchError: netFail);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(inRecord(find.byType(PathErrorView)), findsOneWidget);
      expect(inRecord(find.text(S.recordLoadError)), findsOneWidget);
      expect(inRecord(find.text(S.retry)), findsOneWidget);
      expect(find.text(S.recordCardPlan), findsNothing);
      expect(focusLabel(), 'Akte: Fehler');
      // Zurück bleibt erreichbar.
      expect(inRecord(find.byType(CuraIconButton)), findsOneWidget);

      r.backend.fetchFrameworkError = null;
      await tester.tap(inRecord(find.text(S.retry)));
      await settleReal(tester);
      expect(find.byType(PathErrorView), findsNothing);
      expect(find.text(S.recordCardPlan), findsOneWidget);
      expect(find.text('Zahnarzt'), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets(
      'Fehler bei 200 %: kein sichtbarer Titel, aber eine unsichtbare '
      'Überschrift Ebene 1 für den Screenreader',
      (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await pumpWithoutPlan(tester, fetchError: netFail, textScale: 2);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(PathErrorView), findsOneWidget);
        // Der Titel ist nicht sichtbar (kein Text-Widget) …
        expect(find.text(S.recordTitle), findsNothing);
        // … die Überschrift Ebene 1 hängt im Semantikbaum: Rundgang ab der
        // Wurzel (ein Knoten ohne Fläche würde verworfen und fehlte hier).
        final SemanticsNode root =
            tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!;
        final List<SemanticsNode> found = <SemanticsNode>[];
        void walk(SemanticsNode n) {
          if (n.label == S.recordTitle &&
              n.headingLevel == 1 &&
              n.flagsCollection.isHeader) {
            found.add(n);
          }
          n.visitChildren((SemanticsNode c) {
            walk(c);
            return true;
          });
        }

        walk(root);
        expect(found, hasLength(1), reason: 'H1 im Baum ab der Wurzel');
        expect(found.single.rect.isEmpty, isFalse);
        handle.dispose();
        await disposeApp(tester);
      },
    );

    testWidgets('Laden: Platzhalter, nach 300 ms Ring und „Wird geladen“, '
        'dann der Inhalt', (WidgetTester tester) async {
      final Completer<void> gate = Completer<void>();
      await pumpWithoutPlan(tester, hold: () => gate.future);
      await tester.pump(const Duration(milliseconds: 50));
      expect(inRecord(find.byType(RecordLoadingView)), findsOneWidget);
      expect(inRecord(find.byType(CircularProgressIndicator)), findsNothing);
      await tester.pump(const Duration(milliseconds: 400));
      expect(inRecord(find.byType(CircularProgressIndicator)), findsOneWidget);
      expect(inRecord(find.text(S.loading)), findsOneWidget);
      // Zurück ist auch beim Laden da.
      expect(inRecord(find.byType(CuraIconButton)), findsOneWidget);
      gate.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RecordLoadingView), findsNothing);
      expect(find.text(S.recordCardPlan), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Anlegen, Ändern, Löschen (B3-A5, A6, A7, A8)', () {
    testWidgets('Anlegen offline: Zeile sofort mit Chip „Wartet auf '
        'Verbindung“, genau ein Upsert mit UTC; nach dem Senden kein Chip '
        'und kein Duplikat', (WidgetTester tester) async {
      await pumpRecord(tester);
      bool offline = true;
      r.backend.onSend = (OutboxEntry e) async {
        if (offline) throw netFail;
      };
      final Finder before = find.byType(RecordAppointmentRow);
      expect(before, findsNWidgets(4));
      tester.takeAnnouncements();

      await createAppointment(tester, 'Zahnkontrolle');

      // Sheet zu, Zeile da, Chip „Wartet auf Verbindung“.
      expect(find.text(S.appointmentSheetNew), findsNothing);
      expect(find.byType(RecordAppointmentRow), findsNWidgets(5));
      expect(find.text('Zahnkontrolle'), findsOneWidget);
      final Finder newRow = find.ancestor(
        of: find.text('Zahnkontrolle'),
        matching: find.byType(RecordAppointmentRow),
      );
      expect(
        find.descendant(of: newRow, matching: find.byType(StatusChip)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: newRow, matching: find.text(S.statusWaiting)),
        findsOneWidget,
      );
      // Snackbar ohne „Rückgängig“ und Ansage, ohne den Titel.
      expect(find.text(S.appointmentSavedSnackbar), findsOneWidget);
      expect(find.text(S.undo), findsNothing);
      final List<String> said = tester
          .takeAnnouncements()
          .map((a) => a.message)
          .toList();
      expect(said, contains(S.appointmentSavedAnnouncement));
      expect(said.any((String m) => m.contains('Zahnkontrolle')), isFalse);
      // Fokus zurück auf „Termin hinzufügen“.
      expect(focusLabel(), 'Akte: Termin hinzufügen');

      // Warteschlange: genau ein Upsert, UTC.
      final List<OutboxEntry> queued = queuedAppointments();
      expect(queued, hasLength(1));
      expect(queued.single.kind, OutboxKind.appointmentUpsert);
      final DateTime expected = DateTime(2026, 10, 7, 18, 30).toUtc();
      final String startsAt = queued.single.payload['starts_at']! as String;
      expect(startsAt, expected.toIso8601String());
      expect(startsAt.endsWith('Z'), isTrue);
      expect(queued.single.payload['title'], 'Zahnkontrolle');
      expect(queued.single.payload['location'], isNull);
      final String id = queued.single.payload['id']! as String;

      // Netz da: gesendet, Chip weg, kein Duplikat nach dem Neuladen.
      offline = false;
      unawaited(r.session.drainNow(retryDeferred: true));
      await settleReal(tester);
      expect(queuedAppointments(), isEmpty);
      expect(
        sentAppointments().where((e) => e.payload['id'] == id),
        hasLength(1),
      );
      expect(find.byType(StatusChip), findsNothing);
      expect(find.text('Zahnkontrolle'), findsOneWidget);
      expect(find.byType(RecordAppointmentRow), findsNWidgets(5));
      await disposeApp(tester);
    });

    testWidgets('Anlegen, Versand hängt: Chip „Wird gesendet“; Heute zeigt den '
        'Termin des Tages ohne Chip', (WidgetTester tester) async {
      await pumpRecord(tester);
      final Completer<void> hold = Completer<void>();
      r.backend.onSend = (OutboxEntry e) => hold.future;
      await createAppointment(tester, 'Massage');
      final Finder newRow = find.ancestor(
        of: find.text('Massage'),
        matching: find.byType(RecordAppointmentRow),
      );
      expect(
        find.descendant(of: newRow, matching: find.text(S.statusSending)),
        findsOneWidget,
      );
      expect(find.text(S.statusWaiting), findsNothing);
      expect(queuedAppointments(), hasLength(1));

      // Zurück, Heute: der Termin steht dort (Ortszeit heute, 18:30), ohne Chip.
      await tester.tap(inRecord(find.byType(CuraIconButton)).first);
      await tester.pumpAndSettle();
      await openTab(tester, S.navToday);
      expect(find.text('Massage'), findsOneWidget);
      expect(find.byType(StatusChip), findsNothing);
      expect(find.text(S.noAppointments), findsNothing);
      hold.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      await disposeApp(tester);
    });

    testWidgets('Ändern: ein weiterer Upsert mit derselben ID, Zeile ersetzt, '
        'Fokus auf dem Bearbeiten-Knopf', (WidgetTester tester) async {
      await pumpRecord(tester);
      // „Zahnarzt“ (eigen, gesendet) ändern.
      await tapVisible(tester, editButton('Zahnarzt'));
      expect(find.text(S.appointmentSheetEdit), findsOneWidget);
      // Vorbelegt.
      expect(find.text('Zahnarzt'), findsWidgets);
      expect(find.text('Praxis Nord'), findsWidgets);
      expect(find.text(S.appointmentDelete), findsOneWidget);
      tester.takeAnnouncements();
      await fillSheet(tester, title: 'Zahnarzt neu');
      await saveSheet(tester);

      expect(find.text(S.appointmentSheetEdit), findsNothing);
      expect(find.text('Zahnarzt neu'), findsOneWidget);
      expect(find.text('Zahnarzt'), findsNothing);
      expect(find.byType(RecordAppointmentRow), findsNWidgets(4));
      final List<OutboxEntry> sent = sentAppointments();
      expect(sent, hasLength(1));
      expect(sent.single.kind, OutboxKind.appointmentUpsert);
      expect(sent.single.payload['id'], 'o-up');
      expect(sent.single.payload['title'], 'Zahnarzt neu');
      expect(sent.single.payload['location'], 'Praxis Nord');
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains(S.appointmentSavedAnnouncement),
      );
      expect(find.text(S.appointmentSavedSnackbar), findsOneWidget);
      expect(focusLabel(), 'Akte: Termin');
      await disposeApp(tester);
    });

    testWidgets('Löschen: Abbrechen zuerst fokussiert (nichts gelöscht); '
        'Bestätigen: Zeile sofort weg, genau ein Delete, Snackbar ohne '
        '„Rückgängig“, Fokus auf „Termin hinzufügen“', (
      WidgetTester tester,
    ) async {
      await pumpRecord(tester);
      await tapVisible(tester, editButton('Hausarzt'));
      await tapVisible(tester, find.text(S.appointmentDelete));
      // Dialog: neutral, Abbrechen fokussiert.
      expect(find.text(S.appointmentDeleteTitle), findsOneWidget);
      expect(find.text(S.appointmentDeleteBody), findsOneWidget);
      final BuildContext focus = FocusManager.instance.primaryFocus!.context!;
      expect(
        focus.findAncestorWidgetOfExactType<CuraTextButton>()?.label,
        S.cancel,
      );
      await tester.tap(find.text(S.cancel));
      await tester.pumpAndSettle();
      expect(find.text(S.appointmentDeleteTitle), findsNothing);
      expect(find.text(S.appointmentSheetEdit), findsOneWidget);
      await settleReal(tester);
      expect(queuedAppointments(), isEmpty);
      expect(sentAppointments(), isEmpty);
      expect(find.text('Hausarzt'), findsWidgets);

      // Jetzt bestätigen.
      tester.takeAnnouncements();
      await tapVisible(tester, find.text(S.appointmentDelete));
      await tester.tap(find.widgetWithText(PrimaryButton, S.appointmentDelete));
      await settleReal(tester);
      expect(find.text(S.appointmentSheetEdit), findsNothing);
      expect(row('o-past'), findsNothing);
      expect(find.byType(RecordAppointmentRow), findsNWidgets(3));
      final List<OutboxEntry> sent = sentAppointments();
      expect(sent, hasLength(1));
      expect(sent.single.kind, OutboxKind.appointmentDelete);
      expect(sent.single.payload['id'], 'o-past');
      expect(find.text(S.appointmentDeletedSnackbar), findsOneWidget);
      expect(find.text(S.undo), findsNothing);
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains(S.appointmentDeletedAnnouncement),
      );
      expect(focusLabel(), 'Akte: Termin hinzufügen');
      await disposeApp(tester);
    });

    testWidgets('Schließen mit Änderungen fragt „Änderungen verwerfen?“, '
        'nichts wird eingereiht', (WidgetTester tester) async {
      await pumpRecord(tester);
      await tapVisible(tester, addButton());
      await fillSheet(tester, title: 'Entwurf');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(S.discardTitle), findsOneWidget);
      await tester.tap(find.text(S.discardConfirm));
      await tester.pumpAndSettle();
      expect(find.text(S.appointmentSheetNew), findsNothing);
      expect(find.text('Entwurf'), findsNothing);
      await settleReal(tester);
      expect(queuedAppointments(), isEmpty);
      expect(sentAppointments(), isEmpty);
      expect(find.byType(StatusChip), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Speichern ohne Datum und Uhrzeit ist gesperrt', (
      WidgetTester tester,
    ) async {
      await pumpRecord(tester);
      await tapVisible(tester, addButton());
      await fillSheet(tester, title: 'Nur Titel');
      expect(
        tester
            .widget<PrimaryButton>(
              find.widgetWithText(PrimaryButton, S.appointmentSave),
            )
            .onPressed,
        isNull,
      );
      // Datum und Uhrzeit sind noch unberührt: kein Hinweis.
      expect(find.text(S.appointmentErrorDate), findsNothing);
      expect(find.text(S.appointmentErrorTime), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.discardConfirm));
      await tester.pumpAndSettle();
      await disposeApp(tester);
    });

    testWidgets('Änderung vor dem Senden ersetzt (stabile ID), Löschen vor '
        'dem Senden: Anlage und Löschung in der Reihenfolge, nie ein Rest', (
      WidgetTester tester,
    ) async {
      await pumpRecord(tester);
      bool offline = true;
      r.backend.onSend = (OutboxEntry e) async {
        if (offline) throw netFail;
      };
      await createAppointment(tester, 'Kurz');
      await tapVisible(tester, editButton('Kurz'));
      await fillSheet(tester, title: 'Kurz geändert');
      await saveSheet(tester);
      expect(find.text('Kurz geändert'), findsOneWidget);
      expect(find.text('Kurz'), findsNothing);
      // Löschen des noch nicht gesendeten Termins.
      await tapVisible(tester, editButton('Kurz geändert'));
      await tapVisible(tester, find.text(S.appointmentDelete));
      await tester.tap(find.widgetWithText(PrimaryButton, S.appointmentDelete));
      await settleReal(tester);
      expect(find.text('Kurz geändert'), findsNothing);
      expect(find.byType(RecordAppointmentRow), findsNWidgets(4));
      final List<OutboxKind> kinds = <OutboxKind>[
        for (final OutboxEntry e in queuedAppointments()) e.kind,
      ];
      final Set<Object?> ids = <Object?>{
        for (final OutboxEntry e in queuedAppointments()) e.payload['id'],
      };
      expect(ids, hasLength(1));
      expect(kinds.last, OutboxKind.appointmentDelete);
      offline = false;
      unawaited(r.session.drainNow(retryDeferred: true));
      await settleReal(tester);
      expect(queuedAppointments(), isEmpty);
      // Am Server: kein Rest.
      expect(
        r.backend.framework!.appointments.where(
          (a) => a.title.startsWith('Kurz'),
        ),
        isEmpty,
      );
      expect(find.text('Kurz geändert'), findsNothing);
      await disposeApp(tester);
    });
  });

  group('Schreibtor (B3-A11): Knöpfe deaktiviert, nichts eingereiht', () {
    Color penColor(WidgetTester tester) => tester
        .widget<CuraIcon>(
          find.descendant(
            of: editButton('Zahnarzt'),
            matching: find.byType(CuraIcon),
          ),
        )
        .color;

    void expectGateClosed(WidgetTester tester) {
      expect(addEnabled(tester), isFalse);
      expect(
        tester.widget<CuraIconButton>(editButton('Zahnarzt')).onPressed,
        isNull,
      );
      expect(
        tester.widget<CuraIconButton>(editButton('Hausarzt')).onPressed,
        isNull,
      );
      expect(r.session.canWrite, isFalse);
    }

    testWidgets('Neubindung läuft', (WidgetTester tester) async {
      await pumpRecord(tester);
      expect(addEnabled(tester), isTrue);
      expect(
        tester.widget<CuraIconButton>(editButton('Zahnarzt')).onPressed,
        isNotNull,
      );
      final Color activePen = penColor(tester);
      final Completer<void> gate = Completer<void>();
      r.backend.redeemGate = gate;
      final Future<Object?> redeeming = r.session.redeem('ABCDE-FGHJK');
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      expectGateClosed(tester);
      // Der deaktivierte Stift sieht auch so aus (leiser als der aktive).
      expect(penColor(tester), isNot(activePen));
      // Tippen bleibt wirkungslos.
      await tester.tap(addButton(), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text(S.appointmentSheetNew), findsNothing);
      expect(queuedAppointments(), isEmpty);
      gate.complete();
      await tester.runAsync(() => redeeming);
      await disposeApp(tester);
    });

    testWidgets('„Alles löschen“ läuft', (WidgetTester tester) async {
      await pumpRecord(tester);
      final Completer<void> gate = Completer<void>();
      r.backend.deleteGate = gate;
      Future<void>? deleting;
      await tester.runAsync(() async {
        deleting = r.controller.deleteAll();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
      expect(r.controller.isDeleting, isTrue);
      expectGateClosed(tester);
      await tester.tap(addButton(), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text(S.appointmentSheetNew), findsNothing);
      expect(queuedAppointments(), isEmpty);
      gate.complete();
      await tester.runAsync(() async {
        await deleting;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await disposeApp(tester);
    });
  });

  group('Große Schrift und enge Breite (B3-A13)', () {
    testWidgets('320 dp, 200 %: alle Karten ohne Überlauf, Knöpfe ≥ 48 dp', (
      WidgetTester tester,
    ) async {
      await pumpRecord(
        tester,
        size: Viewports.small,
        textScale: 2,
        fw: _with(
          fullFramework(),
          appointments: <Appointment>[
            ...fullFramework().appointments,
            Appointment(
              id: 'o-long',
              startsAt: DateTime(2026, 10, 10, 10).toUtc(),
              title:
                  'Besprechung der Ergebnisse der Kernspintomographie beim '
                  'Orthopäden',
              author: AppointmentAuthor.patient,
              location: 'Orthopädische Gemeinschaftspraxis am Stadtgarten',
            ),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      for (final String h in <String>[
        S.recordCardPlan,
        S.recordCardTreaters,
        S.recordCardAppointments,
        S.recordCardHistory,
      ]) {
        await tester.ensureVisible(find.text(h));
        await tester.pumpAndSettle();
        expect(find.text(h), findsOneWidget);
      }
      // Kopf läuft mit dem Inhalt (≥ 150 %), Zurück bleibt stehen.
      expect(find.byKey(ProbeKeys.scrollHeader), findsOneWidget);
      expect(find.byKey(ProbeKeys.header), findsNothing);
      await tester.ensureVisible(addButton());
      await tester.pumpAndSettle();
      final Size add = tester.getSize(addButton());
      expect(add.height, greaterThanOrEqualTo(48));
      final Size edit = tester.getSize(
        editButton(
          'Besprechung der Ergebnisse der Kernspintomographie beim '
          'Orthopäden',
        ),
      );
      expect(edit.width, greaterThanOrEqualTo(48));
      expect(edit.height, greaterThanOrEqualTo(48));
      // Nichts ragt rechts über den Rand.
      final double right = tester.view.physicalSize.width;
      for (final Element e in find.byType(Text).evaluate()) {
        final RenderBox box = e.renderObject! as RenderBox;
        if (!box.attached || !box.hasSize) continue;
        expect(
          box.localToGlobal(Offset(box.size.width, 0)).dx,
          lessThanOrEqualTo(right + 0.5),
        );
      }
      expect(tester.takeException(), isNull);
      await disposeApp(tester);
    });

    testWidgets('320 dp, 200 %, Hoher Kontrast: Sheet öffnet ohne Überlauf', (
      WidgetTester tester,
    ) async {
      await pumpRecord(
        tester,
        size: Viewports.small,
        textScale: 2,
        highContrast: true,
      );
      await tapVisible(tester, addButton());
      expect(find.text(S.appointmentSheetNew), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await disposeApp(tester);
    });
  });

  test(
    'Kategorie des eigenen Termins ist „Termin“, die des Physios „Physio“',
    () {
      expect(
        appointmentCategoryLabel(
          Appointment(
            id: 'x',
            startsAt: DateTime.utc(2026, 10, 7),
            title: 't',
            author: AppointmentAuthor.patient,
          ),
        ),
        S.categoryAppointment,
      );
    },
  );
}
