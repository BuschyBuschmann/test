// `RecordAppointmentRow` (F2-4b3 B3-3; B3-A4, B3-A7, B3-A13): Herkunft,
// Schloss, Bearbeiten-Knopf, `StatusChip` nur an eigenen ausstehenden
// Terminen, Semantik, 48-dp-Ziele, 320 dp und 200 % Schrift.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/record_view.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/ui/components/cura_icon_button.dart';
import 'package:curaone/ui/components/status_chip.dart';
import 'package:curaone/ui/record/record_appointment_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

// 14:30 Ortszeit des Testrechners; die Anzeige rechnet zurück.
final DateTime _at = DateTime(2026, 10, 14, 14, 30).toUtc();

Appointment _appt({
  AppointmentAuthor author = AppointmentAuthor.patient,
  String title = 'Kontrolle',
  String? location,
}) => Appointment(
  id: 'a1',
  startsAt: _at,
  title: title,
  author: author,
  location: location,
);

AppointmentEntry _entry(
  Appointment a, {
  AppointmentSync sync = AppointmentSync.none,
}) => AppointmentEntry(
  appointment: a,
  sync: sync,
  attempts: sync == AppointmentSync.waiting ? 1 : 0,
);

Future<void> _pump(
  WidgetTester tester,
  AppointmentEntry e, {
  VoidCallback? onEdit,
  Size size = Viewports.phone,
  double scale = 1,
  bool hc = false,
}) => pumpApp(
  tester,
  SingleChildScrollView(
    child: RecordAppointmentRow(entry: e, onEdit: onEdit),
  ),
  size: size,
  textScale: scale,
  highContrast: hc,
);

Finder get _chips => find.byType(StatusChip);
Finder get _editButton => find.byType(CuraIconButton);

void main() {
  group('Termin des Physios', () {
    for (final AppointmentAuthor author in <AppointmentAuthor>[
      AppointmentAuthor.physio,
      AppointmentAuthor.seed,
    ]) {
      testWidgets('${author.name}: Schloss, nur lesen, ohne Knopf und Chip', (
        WidgetTester tester,
      ) async {
        await _pump(tester, _entry(_appt(author: author, location: 'Praxis')));
        expect(find.text('Kontrolle'), findsOneWidget);
        expect(find.text(S.recordReadOnlyFromPhysio), findsOneWidget);
        expect(find.text('Praxis'), findsOneWidget);
        expect(find.textContaining('Physio ·'), findsOneWidget);
        expect(find.text('Mi, 14. Okt., 14:30'), findsNothing);
        expect(find.textContaining('Mi, 14. Okt., 14:30'), findsOneWidget);
        expect(_editButton, findsNothing);
        expect(_chips, findsNothing);
        expect(
          find.byWidgetPredicate(_hasIcon(CuraIcons.lock)),
          findsOneWidget,
        );
      });
    }

    testWidgets('ein Chip-Zustand an einem Physio-Termin wird nicht gezeigt', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        _entry(
          _appt(author: AppointmentAuthor.physio),
          sync: AppointmentSync.waiting,
        ),
      );
      expect(_chips, findsNothing);
    });

    testWidgets('Semantik: ein Knoten mit vollständigem Label', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await _pump(tester, _entry(_appt(author: AppointmentAuthor.physio)));
      expect(
        find.bySemanticsLabel(
          'Termin, Physio, Kontrolle, Mi, 14. Okt., 14:30 Uhr, '
          'von deinem Physio, nur lesen',
        ),
        findsOneWidget,
      );
      h.dispose();
    });
  });

  group('Eigener Termin', () {
    testWidgets('„Von dir“, Bearbeiten-Knopf ab 48 dp, ohne Chip', (
      WidgetTester tester,
    ) async {
      int edits = 0;
      await _pump(tester, _entry(_appt()), onEdit: () => edits++);
      expect(find.text(S.recordFromYou), findsOneWidget);
      expect(_chips, findsNothing);
      expect(find.byWidgetPredicate(_hasIcon(CuraIcons.lock)), findsNothing);
      expect(_editButton, findsOneWidget);
      final Size size = tester.getSize(_editButton);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      await tester.tap(_editButton);
      expect(edits, 1);
    });

    testWidgets('Knopf-Label „Bearbeiten: <Titel>“ und Tooltip', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await _pump(tester, _entry(_appt()), onEdit: () {});
      expect(
        find.bySemanticsLabel(S.appointmentEditLabel('Kontrolle')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Termin, Termin, Kontrolle, Mi, 14. Okt., 14:30 Uhr, von dir',
        ),
        findsOneWidget,
      );
      h.dispose();
    });

    testWidgets('ohne onEdit (Tor zu): Knopf sichtbar, aber deaktiviert', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _entry(_appt()));
      expect(_editButton, findsOneWidget);
      expect(tester.widget<CuraIconButton>(_editButton).onPressed, isNull);
    });

    testWidgets('sending: Chip „Wird gesendet“ mit Symbol, Label mit Wort', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await _pump(
        tester,
        _entry(_appt(), sync: AppointmentSync.sending),
        onEdit: () {},
      );
      expect(_chips, findsOneWidget);
      expect(tester.widget<StatusChip>(_chips).kind, StatusKind.sending);
      expect(find.text(S.statusSending), findsOneWidget);
      expect(find.byWidgetPredicate(_hasIcon(CuraIcons.sync)), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Termin, Termin, Kontrolle, Mi, 14. Okt., 14:30 Uhr, von dir, '
          'Wird gesendet',
        ),
        findsOneWidget,
      );
      h.dispose();
    });

    testWidgets('waiting: Chip „Wartet auf Verbindung“ mit Pausensymbol', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await _pump(
        tester,
        _entry(_appt(location: 'Praxis'), sync: AppointmentSync.waiting),
        onEdit: () {},
      );
      expect(tester.widget<StatusChip>(_chips).kind, StatusKind.waiting);
      expect(find.text(S.statusWaiting), findsOneWidget);
      expect(find.byWidgetPredicate(_hasIcon(CuraIcons.pause)), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Termin, Termin, Kontrolle, Mi, 14. Okt., 14:30 Uhr, von dir, '
          'Wartet auf Verbindung, Praxis',
        ),
        findsOneWidget,
      );
      h.dispose();
    });
  });

  group('Größen', () {
    final List<(String, Size, double, bool)> cases =
        <(String, Size, double, bool)>[
          ('320 dp', Viewports.small, 1, false),
          ('320 dp, 200 %', Viewports.small, 2, false),
          ('390 dp, 200 %, Hoher Kontrast', Viewports.phone, 2, true),
        ];
    for (final (String name, Size size, double scale, bool hc) in cases) {
      testWidgets('lange Texte ohne Überlauf: $name', (
        WidgetTester tester,
      ) async {
        await _pump(
          tester,
          _entry(
            _appt(
              title: 'Nachkontrolle beim Orthopäden mit Röntgenbildern',
              location: 'Praxis am Stadtpark, Haus 3, zweiter Stock',
            ),
            sync: AppointmentSync.waiting,
          ),
          onEdit: () {},
          size: size,
          scale: scale,
          hc: hc,
        );
        expect(tester.takeException(), isNull);
        expect(find.text(S.statusWaiting), findsOneWidget);
        final Rect row = tester.getRect(find.byType(RecordAppointmentRow));
        final Rect btn = tester.getRect(_editButton);
        expect(btn.right, lessThanOrEqualTo(size.width));
        expect(btn.left, greaterThanOrEqualTo(row.left));
        expect(btn.width, greaterThanOrEqualTo(48));
      });
    }
  });

  test('statusFor: nur eigene, ausstehende Termine', () {
    expect(
      RecordAppointmentRow.statusFor(
        _entry(_appt(), sync: AppointmentSync.sending),
      ),
      StatusKind.sending,
    );
    expect(
      RecordAppointmentRow.statusFor(
        _entry(_appt(), sync: AppointmentSync.waiting),
      ),
      StatusKind.waiting,
    );
    expect(RecordAppointmentRow.statusFor(_entry(_appt())), isNull);
    expect(
      RecordAppointmentRow.statusFor(
        _entry(
          _appt(author: AppointmentAuthor.physio),
          sync: AppointmentSync.sending,
        ),
      ),
      isNull,
    );
  });
}

/// Findet ein `CuraIcon` mit genau diesen Daten.
bool Function(Widget) _hasIcon(CuraIconData data) =>
    (Widget w) => w is CuraIcon && identical(w.data, data);
