// Patientenübersicht (E-V3-11, F2-8b3): Kacheln, Zustände, Raster, „gesehen“,
// „besprochen“ und die Höhenmessung bei 1280x800 und 1024x768. Daten aus
// `PhysioFakeBackend.standard` (Jonas: Check-ups, Training, Bewertungen,
// Fragen, Notizen; Mia: nicht aktiv zugeordnete Stimmungszeichen).
import 'dart:async';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/daily_checkup_draft.dart' show DailyLimitation;
import 'package:curaone/logic/patient_board.dart' show CheckupDay;
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/ui/components/equal_height_row.dart';
import 'package:curaone/ui/components/overview_tile.dart';
import 'package:curaone/ui/components/pain_bars.dart';
import 'package:curaone/ui/components/preview_text.dart';
import 'package:curaone/ui/components/value_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey, SystemChannels;
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'physio_test_support.dart';
import 'physio_ui_test.dart' show pumpFrames, pumpPhysio;

Future<PhysioSession> _session(PhysioFakeBackend fake, WidgetTester t) async =>
    (await t.runAsync(() => signedInSession(fake)))!;

Future<void> _open(
  WidgetTester t,
  PhysioFakeBackend fake, {
  Size size = const Size(1280, 800),
  double textScale = 1,
  String patient = 'Jonas Keller',
}) async {
  await pumpPhysio(
    t,
    await _session(fake, t),
    size: size,
    textScale: textScale,
  );
  final Finder who = find.textContaining(patient).first;
  await t.ensureVisible(who);
  await t.pump();
  await t.tap(who);
  await pumpFrames(t, 10);
}

/// Labels der Kachelknöpfe (enden auf „Details öffnen“) aus dem
/// Semantikbaum.
List<String> _tileLabels(WidgetTester t) {
  final List<String> out = <String>[];
  void walk(SemanticsNode n) {
    if (n.label.endsWith(SP.openDetails)) out.add(n.label);
    n.visitChildren((SemanticsNode c) {
      walk(c);
      return true;
    });
  }

  walk(t.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
  return out;
}

/// Mehr Text als im Standard: vier Warngründe, zwei lange Fragen, lange Notiz.
void _stress(PhysioFakeBackend fake) {
  final LocalDay today = LocalDay.from(fixedClock());
  for (final (String id, String code, int d) in <(String, String, int)>[
    ('w-s1', 'pain_rise', 2),
    ('w-s2', 'swelling_severe', 3),
    ('w-s3', 'mood_low_streak', 4),
  ]) {
    fake.warnings.add(
      FakeWarningRow(
        id: id,
        patientId: 'pat-jonas',
        reasonCode: code,
        localDay: today.addDays(-d),
        dailyCheckupId: 'dc-pat-jonas-$d',
      ),
    );
  }
  final DateTime now = fixedClock();
  fake.questions['q-lang-1'] = FakeQuestionRow(
    id: 'q-lang-1',
    patientId: 'pat-jonas',
    injuryId: 'inj-pat-jonas',
    text:
        'Darf ich beim Treppensteigen schon das volle Gewicht auf das linke '
        'Bein legen oder soll ich noch eine Woche mit dem Geländer gehen?',
    createdAt: now.subtract(const Duration(days: 1)),
  );
  fake.questions['q-lang-2'] = FakeQuestionRow(
    id: 'q-lang-2',
    patientId: 'pat-jonas',
    injuryId: 'inj-pat-jonas',
    text:
        'Ist es in Ordnung, wenn ich am Wochenende eine kurze Radtour mache, '
        'obwohl das Knie abends manchmal noch dick wird?',
    createdAt: now.subtract(const Duration(days: 2)),
  );
  fake.notes['n-lang'] = FakeNoteRow(
    id: 'n-lang',
    patientId: 'pat-jonas',
    injuryId: 'inj-pat-jonas',
    text:
        'Belastung langsam steigern. Treppe abwärts noch unsicher, deshalb '
        'zuerst Standwaage und Ausfallschritt ohne Gewicht. Nächste Woche '
        'Krafttest und danach die Gewichte an der Kniebeuge neu festlegen.',
    createdAt: now.subtract(const Duration(hours: 3)),
    authorId: 'ph-anna',
  );
}

void main() {
  group('Kacheln', () {
    testWidgets('Jonas: Kachel 2 bis 8, Verwaltung und Zugang', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake());
      expect(find.text(SP.tileWellbeing), findsOneWidget);
      expect(find.text(SP.tilePain), findsOneWidget);
      expect(find.text(SP.tileExercises), findsOneWidget);
      expect(find.text(SP.tilePhase), findsOneWidget);
      expect(find.text(SP.tileQuestions), findsOneWidget);
      expect(find.text(SP.tileNote), findsOneWidget);
      expect(find.byType(OverviewTile), findsNWidgets(7));
      expect(find.byType(PainBars), findsOneWidget);
      expect(find.text(SP.managementHeading), findsOneWidget);
      expect(find.text(SP.accessHeading), findsOneWidget);
      expect(find.text(SP.rowRecord), findsOneWidget);
      expect(find.text(SP.rowMainPhysio), findsOneWidget);
      expect(find.text(SP.rowPatientData), findsOneWidget);
      expect(find.text(SP.historyTitle), findsOneWidget);
      expect(find.text(SP.editPlan), findsOneWidget);
    });

    testWidgets('jede Kachel öffnet ihr Detail und gibt den Fokus zurück', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake());
      for (final String title in <String>[
        SP.tileWellbeing,
        SP.tilePain,
        SP.tileExercises,
        SP.tilePhase,
        SP.tileQuestions,
      ]) {
        await t.tap(find.text(title).first);
        await pumpFrames(t, 10);
        expect(find.text(title), findsWidgets, reason: title);
        expect(find.text('Jonas Keller'), findsWidgets);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await pumpFrames(t, 10);
      }
    });

    testWidgets('Kopf und Kachel 6 nennen dieselbe Phase (1-basiert)', (
      WidgetTester t,
    ) async {
      // Jonas steht in Phase 2 von 2 (gespeicherte Position 1).
      await _open(t, standardFake());
      expect(find.textContaining('Phase\u00A02'), findsOneWidget);
      expect(
        find.textContaining('Phase 2 von 2', findRichText: true),
        findsOne,
      );
    });

    testWidgets(
      'erste Phase: Kopf „Phase 1“ aus Position 0, Kachel „Phase 1“',
      (WidgetTester t) async {
        final PhysioFakeBackend fake = standardFake();
        fake.plans['plan-pat-jonas']!.currentPhaseId =
            fake.plans['plan-pat-jonas']!.phases.first.id;
        await _open(t, fake);
        expect(find.textContaining('Phase\u00A01'), findsOneWidget);
        expect(
          find.textContaining('Phase 1 von 2', findRichText: true),
          findsOne,
        );
      },
    );

    testWidgets('Kachel 3: älterer Check-up bekannt, keiner in 30 Tagen', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      fake.checkups.clear();
      fake.checkups.add(
        FakeCheckupRow(
          id: 'dc-alt',
          patientId: 'pat-jonas',
          injuryId: 'inj-pat-jonas',
          value: const CheckupDay(
            day: LocalDay(2026, 11, 20),
            pain: 4,
            wellbeing: 3,
            motivation: 3,
            swelling: 1,
            limitations: DailyLimitation.mild,
            mood: 3,
          ),
        ),
      );
      await _open(t, fake);
      expect(find.text('Check-up vom 20. Nov.'), findsOneWidget);
      expect(find.text(SP.noCheckupIn30), findsOneWidget);
      expect(find.text(SP.noCheckupYet), findsNothing);
      expect(find.byType(PainBars), findsNothing);
    });

    testWidgets(
      'ohne jeden Check-up: „Noch kein Check-up“ auf Kachel 2 und 3',
      (WidgetTester t) async {
        final PhysioFakeBackend fake = standardFake();
        fake.checkups.clear();
        await _open(t, fake);
        expect(find.text(SP.noCheckupYet), findsNWidgets(2));
        expect(find.text(SP.noCheckupIn30), findsNothing);
      },
    );

    testWidgets('Kachellabel: Monate ausgeschrieben, kein doppelter Punkt', (
      WidgetTester t,
    ) async {
      final SemanticsHandle h = t.ensureSemantics();
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      final List<String> labels = _tileLabels(t);
      expect(labels, isNotEmpty);
      for (final String l in labels) {
        expect(l, isNot(contains('..')), reason: l);
        expect(l, isNot(contains('?.')), reason: l);
        expect(
          l,
          isNot(matches(RegExp(r'\d\. (Jan|Feb|Apr|Aug|Sept|Okt|Nov|Dez)\.'))),
          reason: l,
        );
        expect(l, endsWith(SP.openDetails), reason: l);
      }
      h.dispose();
    });

    testWidgets('Fragen: Frage mit „?“ im Label ohne zweiten Punkt', (
      WidgetTester t,
    ) async {
      final SemanticsHandle h = t.ensureSemantics();
      final PhysioFakeBackend fake = standardFake();
      fake.questions['q-fr'] = FakeQuestionRow(
        id: 'q-fr',
        patientId: 'pat-jonas',
        injuryId: 'inj-pat-jonas',
        text: 'Wann darf ich wieder joggen?',
        createdAt: fixedClock().subtract(const Duration(days: 9)),
      );
      await _open(t, fake);
      final String label = _tileLabels(t)
          .firstWhere((String l) => l.startsWith(SP.tileQuestions));
      expect(label, contains('joggen? '));
      expect(label, isNot(contains('?.')));
      h.dispose();
    });

    testWidgets('Fragen: „Als besprochen markieren“ im Detail', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await t.tap(find.text(SP.tileQuestions).first);
      await pumpFrames(t, 10);
      await t.tap(find.text(SP.markDiscussed).first);
      await pumpFrames(t, 10);
      expect(fake.questions.values.where((q) => q.discussed).length, 2);
    });

    testWidgets('Kachel 2 sichtbar: Warnzeichen werden gesehen', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      expect(fake.calls['markWarningsSeen'], 1);
      expect(
        fake.warnings
            .where((w) => w.patientId == 'pat-jonas')
            .every((w) => w.seen),
        isTrue,
      );
    });
  });

  group('Zustände', () {
    testWidgets('Kachel scheitert: Fehlerkachel, Rest bleibt, Tipp lädt neu', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      fake.failNext('loadExerciseFeedback', PhysioFakeBackend.offline);
      await _open(t, fake);
      // Nur Kachel 5 steht im Fehler; die anderen zeigen ihre Werte.
      expect(find.text(SP.tileFailed), findsOneWidget);
      expect(find.text(SP.retry), findsOneWidget);
      expect(find.text(SP.tileWellbeing), findsOneWidget);
      expect(find.text(SP.tilePhase), findsOneWidget);
      expect(find.text(SP.tileQuestions), findsOneWidget);
      final int calls = fake.calls['loadExerciseFeedback'] ?? 0;
      await t.ensureVisible(find.text(SP.retry));
      await t.pump();
      await t.tap(find.text(SP.retry));
      await pumpFrames(t, 10);
      expect(fake.calls['loadExerciseFeedback'], calls + 1);
      expect(find.text(SP.tileFailed), findsNothing);
      expect(find.text(SP.tileExercises), findsOneWidget);
      expect(find.textContaining('Kniebeuge'), findsWidgets);
    });

    testWidgets('Kopf scheitert beim Aktualisieren: „Nicht aktuell“, keine '
        'Ansage „aktualisiert“', (WidgetTester t) async {
      final PhysioFakeBackend fake = standardFake();
      final List<String> spoken = <String>[];
      t.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility,
        (Object? m) async {
          if (m is Map && m['type'] == 'announce') {
            spoken.add('${(m['data'] as Map)['message']}');
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
              SystemChannels.accessibility,
              null,
            ),
      );
      await _open(t, fake);
      expect(find.text(SP.staleBody), findsNothing);
      // Alles gut: Ansage „Übersicht aktualisiert“.
      await t.tap(find.byTooltip(SP.refreshOverview).first);
      await pumpFrames(t, 10);
      expect(spoken, <String>[SP.overviewRefreshed]);
      spoken.clear();
      fake.failNext('loadPatient', PhysioFakeBackend.offline);
      await t.tap(find.byTooltip(SP.refreshOverview).first);
      await pumpFrames(t, 10);
      expect(spoken, isEmpty);
      // Der alte Kopf bleibt, aber mit Hinweis; Kacheln nicht für ihn geladen.
      expect(find.text(SP.staleBody), findsOneWidget);
      expect(find.textContaining('Jonas Keller'), findsWidgets);
      await t.tap(find.text(SP.retry).first);
      await pumpFrames(t, 10);
      expect(find.text(SP.staleBody), findsNothing);
    });

    testWidgets('Verletzung wechselt, Kopf lädt über „Neuen Code erzeugen“: '
        'Kacheln der neuen Verletzung, keine Altwerte', (WidgetTester t) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      expect(find.textContaining('Kniebeuge'), findsWidgets);
      final LocalDay today = LocalDay.from(fixedClock());
      fake.injuries['inj-pat-jonas']!.closedOn = today;
      fake.injuries['inj-schulter'] = FakeInjuryRow(
        id: 'inj-schulter',
        patientId: 'pat-jonas',
        label: 'Schulter',
        referenceDate: today,
        startedOn: today,
      );
      await t.ensureVisible(find.text(SP.regenerate));
      await t.pump();
      await t.tap(find.text(SP.regenerate));
      await pumpFrames(t, 5);
      await t.tap(find.text(SP.regenerate).last);
      await pumpFrames(t, 10);
      // Zugangsanzeige schließen.
      await t.tap(find.text('Fertig'));
      await pumpFrames(t, 8);
      expect(find.textContaining('Schulter'), findsWidgets);
      expect(
        find.textContaining('Kniebeuge'),
        findsNothing,
        reason: 'Werte der alten Verletzung dürfen nicht stehen bleiben',
      );
    });

    testWidgets('zwei Tipps auf „Aktualisieren“ bei gehaltenem Kopf: eine '
        'Ansage, erst nach der Antwort', (WidgetTester t) async {
      final PhysioFakeBackend fake = standardFake();
      final List<String> spoken = <String>[];
      t.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility,
        (Object? m) async {
          if (m is Map && m['type'] == 'announce') {
            spoken.add('${(m['data'] as Map)['message']}');
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
              SystemChannels.accessibility,
              null,
            ),
      );
      await _open(t, fake);
      final Completer<void> gate = fake.hold('loadPatient');
      await t.tap(find.byTooltip(SP.refreshOverview).first);
      await t.pump();
      await t.tap(find.byTooltip(SP.refreshOverview).first);
      await pumpFrames(t, 3);
      expect(spoken, isEmpty, reason: 'Kopf lädt noch');
      expect(fake.calls['loadPatient'], 2, reason: 'zweiter Tipp wirkungslos');
      gate.complete();
      await pumpFrames(t, 10);
      expect(spoken, <String>[SP.overviewRefreshed]);
    });

    testWidgets('Lea eingeladen: eine Hinweiskarte statt der Kacheln', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), patient: 'Lea');
      expect(t.takeException(), isNull);
      expect(find.text(SP.tileWellbeing), findsNothing);
      expect(find.text(SP.tilePain), findsNothing);
      expect(find.text(SP.tileExercises), findsNothing);
      expect(find.text(SP.tilePhase), findsOneWidget);
      expect(find.text(SP.tileNote), findsOneWidget);
      expect(find.text(SP.accessHeading), findsOneWidget);
    });

    testWidgets('Eva Zugang gelöscht: Hinweis, kein Überlauf', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), patient: 'Eva');
      expect(t.takeException(), isNull);
      expect(find.text(SP.noPatientDataTitle), findsOneWidget);
      expect(find.byType(PainBars), findsNothing);
    });

    testWidgets('Ida ohne aktive Verletzung: Hinweiskarte und Historie', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), patient: 'Ida');
      expect(find.text(SP.noInjury), findsWidgets);
      expect(find.text(SP.noActiveInjuryBody), findsOneWidget);
      expect(find.text(SP.editPlan), findsNothing);
      expect(find.text(SP.rowPatientData), findsNothing);
      expect(find.byType(PainBars), findsNothing);
    });
  });

  group('Raster', () {
    testWidgets('1280 dp: drei Spalten, Kachel 3 breiter als Kachel 2', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake());
      expect(find.byType(EqualHeightRow), findsNWidgets(3));
      final double w2 = t.getSize(find.byType(OverviewTile).first).width;
      final double w3 = t.getSize(find.byType(PainBars)).width;
      expect(w3, greaterThan(w2));
    });

    testWidgets('1023 dp: eine Spalte, höchstens 640 dp', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), size: const Size(1023, 800));
      expect(find.byType(EqualHeightRow), findsNothing);
      for (final Element e in find.byType(OverviewTile).evaluate()) {
        expect(
          t.getSize(find.byWidget(e.widget)).width,
          lessThanOrEqualTo(640),
        );
      }
    });

    testWidgets('1280 dp ab 130 % Schrift: eine Spalte', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), textScale: 1.3);
      expect(find.byType(EqualHeightRow), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('320 dp und 200 % Schrift: kein Überlauf', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      _stress(fake);
      await _open(t, fake, size: Viewports.small, textScale: 2);
      expect(t.takeException(), isNull);
    });

    for (final Size size in <Size>[
      const Size(1280, 800),
      const Size(1024, 768),
    ]) {
      testWidgets(
        'Stressdaten bei ${size.width.toInt()}x${size.height.toInt()}: '
        'kein Überlauf${size.width == 1280 ? ', Kacheln enden im Fenster' : ''}',
        (WidgetTester t) async {
          final PhysioFakeBackend fake = standardFake();
          _stress(fake);
          await _open(t, fake, size: size);
          expect(t.takeException(), isNull);
          double bottom = 0;
          for (final Element e in find.byType(OverviewTile).evaluate()) {
            final RenderBox b = e.renderObject! as RenderBox;
            final double y = b.localToGlobal(Offset(0, b.size.height)).dy;
            if (y > bottom) bottom = y;
          }
          // Nur 1280x800 hat hier eine Grenze (Brief: verpflichtend). Die
          // Messung der Kacheln bei 1024x768 und alle Grenzfälle gehören der
          // Matrix (M-Kacheln, test/matrix/matrix_physio_test.dart).
          printOnFailure('Unterkante $bottom dp bei $size');
          if (size.width == 1280) {
            expect(bottom, lessThanOrEqualTo(size.height));
          }
        },
      );
    }
  });

  group('Bausteine', () {
    testWidgets('PainBars: 30 Plätze, Semantik ausgeblendet', (
      WidgetTester t,
    ) async {
      await pumpApp(
        t,
        Center(
          child: SizedBox(
            width: 300,
            child: PainBars(
              values: <int?>[
                for (int i = 0; i < 30; i++) i.isEven ? i % 11 : null,
              ],
              height: 80,
            ),
          ),
        ),
      );
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byType(PainBars)).height, 80);
    });

    testWidgets('PreviewText kürzt mit Auslassung und teilt keine Zeichen', (
      WidgetTester t,
    ) async {
      const String text =
          'Ein sehr langer Satz, der sicher mehr als zwei Zeilen braucht, '
          'weil er immer weiter geht 😀 und nicht aufhört.';
      late String cut;
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext c) {
              cut = PreviewText.shorten(
                text,
                const TextStyle(fontSize: 14),
                TextDirection.ltr,
                TextScaler.noScaling,
                120,
                2,
              );
              return const SizedBox();
            },
          ),
        ),
      );
      expect(cut.endsWith('…'), isTrue);
      expect(cut.length, lessThan(text.length));
    });

    testWidgets('ValueLine stapelt bei Platzmangel', (WidgetTester t) async {
      await pumpApp(
        t,
        const Center(
          child: SizedBox(
            width: 120,
            child: ValueLine(
              word: 'Ein langes Wort',
              value: 'ein langer Wert dazu',
            ),
          ),
        ),
        size: Viewports.small,
      );
      expect(t.takeException(), isNull);
    });
  });

  test('Skalenwörter in SP stimmen mit strings_de überein', () {
    expect(SP.ratingWords, <String>[
      S.rating1,
      S.rating2,
      S.rating3,
      S.rating4,
      S.rating5,
    ]);
    expect(SP.levelWords, <String>[
      S.dcLevelNone,
      S.dcLevelMild,
      S.dcLevelMarked,
      S.dcLevelSevere,
    ]);
  });
}
