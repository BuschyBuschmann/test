// „Frage an meinen Physio“ (F2-6c2; Ergänzung 5, Abschnitt 7; UI-L5-29 bis
// UI-L5-38): die echte `CuraApp` mit Sitzung und `FakePatientBackend`. Ziele
// erreichen die Tests über die Leiste und die Profil-Zeile (KONVENTIONEN 11).
import 'dart:async';

import 'package:curaone/data/state_store.dart'
    show kFrameworkStorageKey, kQuestionDraftStorageKey;
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/date_format.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_icon_button.dart';
import 'package:curaone/ui/components/cura_text_field.dart';
import 'package:curaone/ui/components/notice_card.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/components/settings_row.dart';
import 'package:curaone/ui/components/stale_notice.dart';
import 'package:curaone/ui/components/status_chip.dart';
import 'package:curaone/ui/questions/question_row.dart';
import 'package:curaone/ui/questions/question_screen.dart';
import 'package:curaone/ui/questions/questions_loading_view.dart';
import 'package:flutter/material.dart';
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

String _short(int month, int day) =>
    formatDateShort(LocalDay(2026, month, day), currentYear: 2026);

void main() {
  late Rig r;
  bool offline = false;

  Future<void> openQuestions(WidgetTester tester) async {
    await openTab(tester, S.navProfile);
    await tester.ensureVisible(find.text(S.askTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.askTitle));
    await tester.pumpAndSettle();
    expect(find.byType(QuestionScreen), findsOneWidget);
  }

  Future<void> pumpQuestions(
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
    offline = false;
    await tester.runAsync(() async {
      r = Rig(fw: fw ?? sampleFramework());
      await r.bind();
      await r.controller.idle;
      await r.restart();
      r.backend.onSend = (OutboxEntry e) async {
        if (offline) throw netFail;
      };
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
    if (open) await openQuestions(tester);
  }

  /// Der Schreibweg der Sitzung (Warteschlange) braucht echte Zeit.
  Future<void> settleReal(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  }

  Finder inScreen(Finder f) =>
      find.descendant(of: find.byType(QuestionScreen), matching: f);

  Finder field() => find.descendant(
    of: find.widgetWithText(CuraTextField, S.askLabel),
    matching: find.byType(TextField),
  );

  Finder sendButton() =>
      find.widgetWithText(PrimaryButton, S.askSend, skipOffstage: false);

  bool sendEnabled(WidgetTester tester) =>
      tester.widget<PrimaryButton>(sendButton()).onPressed != null;

  Finder refreshButton() =>
      find.widgetWithText(SecondaryButton, S.askRefresh, skipOffstage: false);

  Future<void> type(WidgetTester tester, String text) async {
    await tester.ensureVisible(field());
    await tester.enterText(field(), text);
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester) async {
    await tester.ensureVisible(sendButton());
    await tester.pumpAndSettle();
    await tester.tap(sendButton());
    await settleReal(tester);
  }

  List<OutboxEntry> queued() => r.session.sender.outbox.entries
      .where((OutboxEntry e) => e.kind == OutboxKind.questionSubmit)
      .toList();

  List<OutboxEntry> sentQuestions() => r.backend.sent
      .where((OutboxEntry e) => e.kind == OutboxKind.questionSubmit)
      .toList();

  String? focusLabel() => FocusManager.instance.primaryFocus?.debugLabel;

  FakeQuestion server(
    String id,
    String text,
    DateTime created, {
    DateTime? discussed,
  }) {
    final FakeQuestion q = FakeQuestion(
      id: id,
      patientId: kPatientId,
      text: text,
      createdAt: created.toUtc(),
    );
    if (discussed != null) {
      q.status = QuestionStatus.discussed;
      q.discussedAt = discussed.toUtc();
    }
    return q;
  }

  Future<void> seedServer() async {
    r.backend.questions['q1'] = server(
      'q1',
      'Darf ich wieder joggen?',
      DateTime(2026, 10, 2, 9),
    );
    r.backend.questions['q2'] = server(
      'q2',
      'Wann ist der nächste Termin für die Kontrolle?',
      DateTime(2026, 9, 28, 9),
      discussed: DateTime(2026, 10, 5, 10),
    );
  }

  group('Profil-Zeile (UI-L5-29)', () {
    testWidgets('Demo-Profil: keine Zeile', (WidgetTester tester) async {
      final Harness h = await Harness.onboarded();
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller);
      await openTab(tester, S.navProfile);
      expect(find.text(S.askTitle), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Backend: nach der Akte, Wert als Text, ohne Badge; Seite ist '
        'Vollbild ohne Leiste, Zurück 48 dp, Fokus kehrt zurück', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpQuestions(tester, open: false);
      await openTab(tester, S.navProfile);
      final List<SettingsRow> rows = tester
          .widgetList<SettingsRow>(find.byType(SettingsRow))
          .toList();
      expect(rows[0].title, S.recordTitle);
      expect(rows[1].title, S.askTitle);
      expect(rows[1].value, S.askNoneOpen);
      expect(
        tester.getSize(find.widgetWithText(SettingsRow, S.askTitle)).height,
        greaterThanOrEqualTo(56),
      );
      expect(
        find.bySemanticsLabel(S.labelWithValue(S.askTitle, S.askNoneOpen)),
        findsOneWidget,
      );
      await tester.tap(find.text(S.askTitle));
      await tester.pumpAndSettle();
      expect(find.byType(BottomNav), findsNothing);
      final Finder back = inScreen(find.byType(CuraIconButton)).first;
      final Size size = tester.getSize(back);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(
        FocusManager.instance.primaryFocus!.context!
            .findAncestorWidgetOfExactType<CuraIconButton>(),
        isNotNull,
      );
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.byType(QuestionScreen), findsNothing);
      expect(find.byType(BottomNav), findsOneWidget);
      expect(focusLabel(), 'Profil: Frage an meinen Physio');
      handle.dispose();
      await disposeApp(tester);
    });

    testWidgets('Zahl: offene und nicht gesendete zählen, besprochene nicht', (
      WidgetTester tester,
    ) async {
      await pumpQuestions(
        tester,
        open: false,
        before: () async {
          seedServer();
          await r.session.refreshFramework();
        },
      );
      await openTab(tester, S.navProfile);
      expect(
        tester
            .widget<SettingsRow>(find.widgetWithText(SettingsRow, S.askTitle))
            .value,
        S.askOpenCount(1),
      );
      offline = true;
      await tester.runAsync(() => r.session.askPhysio('Noch eine Frage'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SettingsRow>(find.widgetWithText(SettingsRow, S.askTitle))
            .value,
        S.askOpenCount(2),
      );
      await disposeApp(tester);
    });
  });

  group('Seite und Eingabe (UI-L5-30, UI-L5-31)', () {
    testWidgets('Titel, Untertitel, Eingabekarte, leere Liste; kein Chat, '
        'keine Notfall-Zeile', (WidgetTester tester) async {
      await pumpQuestions(tester);
      expect(inScreen(find.text(S.askTitle)), findsOneWidget);
      expect(find.text(S.askSubtitle), findsOneWidget);
      expect(find.text(S.askLabel), findsOneWidget);
      expect(find.text(S.askCannotEdit), findsOneWidget);
      expect(find.text(S.askCounter(0, 500)), findsOneWidget);
      expect(find.text(S.askListTitle), findsOneWidget);
      expect(find.text(S.askEmergency), findsNothing);
      // Feld ≥ 92 dp.
      expect(
        tester.getSize(find.byType(TextField)).height,
        greaterThanOrEqualTo(92 - 4),
      );
      expect(
        tester
            .getSize(
              find
                  .descendant(
                    of: find.byType(CuraTextField),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .height,
        greaterThanOrEqualTo(92),
      );
      // Leere Liste: Hinweis, keine Zeile.
      final Finder empty = find.byWidgetPredicate(
        (Widget w) =>
            w is NoticeCard &&
            w.kind == NoticeKind.info &&
            w.message == S.askEmpty,
      );
      expect(empty, findsOneWidget);
      expect(find.byType(QuestionRow), findsNothing);
      // Senden deaktiviert, aber fokussierbar mit Hinweis.
      expect(sendEnabled(tester), isFalse);
      expect(
        tester.widget<PrimaryButton>(sendButton()).semanticHint,
        S.askNeedText,
      );
      expect(tester.getSize(sendButton()).height, greaterThanOrEqualTo(56));
      await disposeApp(tester);
    });

    testWidgets('leer und nur Leerraum: Senden deaktiviert; Text aktiviert', (
      WidgetTester tester,
    ) async {
      await pumpQuestions(tester);
      await type(tester, '   \n  ');
      expect(sendEnabled(tester), isFalse);
      await type(tester, 'Hallo');
      expect(sendEnabled(tester), isTrue);
      expect(find.text(S.askCounter(5, 500)), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Zähler: ab 90 % „noch N Zeichen“, 500 geht, 501 ist zu lang '
        'mit Symbol und gesperrtem Senden', (WidgetTester tester) async {
      await pumpQuestions(tester);
      await type(tester, 'x' * 449);
      expect(find.textContaining('noch'), findsNothing);
      await type(tester, 'x' * 460);
      expect(find.text(S.askLeft(40)), findsOneWidget);
      expect(sendEnabled(tester), isTrue);
      await type(tester, 'x' * 500);
      expect(find.text(S.askLeft(0)), findsOneWidget);
      expect(sendEnabled(tester), isTrue);
      await type(tester, 'x' * 512);
      expect(find.text(S.askTooLong(12)), findsOneWidget);
      expect(find.text(S.askCounter(512, 500)), findsOneWidget);
      expect(sendEnabled(tester), isFalse);
      expect(
        tester.widget<PrimaryButton>(sendButton()).semanticHint,
        S.askTooLong(12),
      );
      // Symbol neben dem Text (nicht nur Farbe).
      expect(
        find.ancestor(
          of: find.text(S.askTooLong(12)),
          matching: find.byType(Row),
        ),
        findsWidgets,
      );
      await disposeApp(tester);
    });
  });

  group('Senden (UI-L5-32)', () {
    testWidgets('Frage getrimmt, sofort oben mit Chip, Feld leer, Fokus im '
        'Feld, Ansage; danach „offen“ mit „Gesendet am“', (
      WidgetTester tester,
    ) async {
      await pumpQuestions(tester);
      offline = true;
      tester.takeAnnouncements();
      await type(tester, '  Darf ich wieder joggen?  ');
      await send(tester);
      // Genau ein Eintrag, getrimmt.
      expect(queued(), hasLength(1));
      expect(queued().single.payload['text'], 'Darf ich wieder joggen?');
      // Feld leer, Fokus im Feld, Ansage.
      expect(tester.widget<TextField>(field()).controller!.text, '');
      expect(focusLabel(), 'Frage: Feld');
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains(S.askSending),
      );
      // Zeile: offline wartend, mit Zeile „Wird gesendet, sobald …“.
      expect(find.byType(QuestionRow), findsOneWidget);
      expect(find.text('Darf ich wieder joggen?'), findsOneWidget);
      expect(find.text(S.statusWaiting), findsOneWidget);
      expect(find.text(S.dcOfflineLine), findsOneWidget);
      expect(find.byType(NoticeCard), findsNothing);
      // Netz da: „offen“ mit Datum.
      offline = false;
      unawaited(r.session.drainNow(retryDeferred: true));
      await settleReal(tester);
      await tester.tap(refreshButton());
      await settleReal(tester);
      expect(find.text(S.statusOpen), findsOneWidget);
      expect(find.textContaining('Gesendet am'), findsOneWidget);
      expect(sentQuestions(), hasLength(1));
      await disposeApp(tester);
    });

    testWidgets('Versand hängt: Chip „Wird gesendet“ ohne Datum', (
      WidgetTester tester,
    ) async {
      await pumpQuestions(tester);
      final Completer<void> hold = Completer<void>();
      r.backend.onSend = (OutboxEntry e) => hold.future;
      await type(tester, 'Frage');
      await send(tester);
      expect(find.text(S.statusSending), findsOneWidget);
      expect(find.textContaining('Gesendet am'), findsNothing);
      hold.complete();
      await settleReal(tester);
      await disposeApp(tester);
    });

    testWidgets('Doppeltipp: genau ein question_submit', (
      WidgetTester tester,
    ) async {
      await pumpQuestions(tester);
      offline = true;
      await type(tester, 'Nur einmal');
      await tester.ensureVisible(sendButton());
      await tester.pumpAndSettle();
      final Offset at = tester.getCenter(sendButton());
      await tester.tapAt(at);
      await tester.tapAt(at);
      await settleReal(tester);
      expect(queued(), hasLength(1));
      await disposeApp(tester);
    });

    testWidgets('Neubindung läuft: Senden gesperrt, nichts eingereiht, Text '
        'bleibt im Feld', (WidgetTester tester) async {
      await pumpQuestions(tester);
      await type(tester, 'Meine Frage');
      expect(sendEnabled(tester), isTrue);
      final Completer<void> gate = Completer<void>();
      r.backend.redeemGate = gate;
      final Future<Object?> redeeming = r.session.redeem('ABCDE-FGHJK');
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      expect(sendEnabled(tester), isFalse);
      await tester.tap(sendButton(), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(queued(), isEmpty);
      expect(tester.widget<TextField>(field()).controller!.text, 'Meine Frage');
      gate.complete();
      await tester.runAsync(() => redeeming);
      await disposeApp(tester);
    });
  });

  group('Liste (UI-L5-33, UI-L5-34)', () {
    testWidgets('neueste zuerst, Text vollständig, Chip und Datumszeile, '
        'keine Karte je Eintrag', (WidgetTester tester) async {
      await pumpQuestions(
        tester,
        before: () async {
          seedServer();
          offline = true;
        },
      );
      await tester.tap(refreshButton());
      await settleReal(tester);
      offline = true;
      await type(tester, 'Dritte Frage');
      await send(tester);
      final List<QuestionRow> rows = tester
          .widgetList<QuestionRow>(find.byType(QuestionRow))
          .toList();
      expect(rows.map((QuestionRow w) => w.entry.id).toList(), <String>[
        queued().single.payload['id']! as String,
        'q1',
        'q2',
      ]);
      expect(find.text('Darf ich wieder joggen?'), findsOneWidget);
      expect(
        find.text('Wann ist der nächste Termin für die Kontrolle?'),
        findsOneWidget,
      );
      expect(find.text(S.askSentOn(_short(10, 2))), findsOneWidget);
      expect(find.text(S.askDiscussedOn(_short(10, 5))), findsOneWidget);
      expect(find.text(S.statusOpen), findsOneWidget);
      expect(find.text(S.statusDiscussed), findsOneWidget);
      expect(find.text(S.statusWaiting), findsOneWidget);
      // Genau eine Karte um die Liste (plus Eingabekarte).
      expect(
        find.descendant(
          of: find.byType(QuestionRow),
          matching: find.byType(StatusChip),
        ),
        findsNWidgets(3),
      );
      for (final Element e in find.byType(QuestionRow).evaluate()) {
        expect(
          (e.renderObject! as RenderBox).size.height,
          greaterThanOrEqualTo(64),
        );
      }
      await disposeApp(tester);
    });

    testWidgets('Semantik: „Text, Status, Datum“ mit ausgeschriebenem Monat', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpQuestions(tester, before: seedServer);
      await tester.tap(refreshButton());
      await settleReal(tester);
      expect(
        find.bySemanticsLabel(
          'Wann ist der nächste Termin für die Kontrolle?, besprochen, '
          'besprochen am 5. Oktober',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Darf ich wieder joggen?, offen, Gesendet am 2. Oktober',
        ),
        findsOneWidget,
      );
      handle.dispose();
      await disposeApp(tester);
    });

    testWidgets('Physio setzt „besprochen“: nach „Aktualisieren“ Chip, Zahl, '
        'Ansage; Rücknahme springt auf „offen“ ohne Ansage', (
      WidgetTester tester,
    ) async {
      await pumpQuestions(tester, before: seedServer);
      expect(find.text(S.statusOpen), findsOneWidget);
      tester.takeAnnouncements();
      r.backend.markQuestionDiscussed('q1', at: DateTime(2026, 10, 6, 8));
      await tester.tap(refreshButton());
      await settleReal(tester);
      expect(find.text(S.statusDiscussed), findsNWidgets(2));
      expect(find.text(S.statusOpen), findsNothing);
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains(S.askDiscussedAnn),
      );
      expect(r.session.openQuestionCount, 0);
      // Rücknahme.
      r.backend.markQuestionDiscussed('q1', discussed: false);
      await tester.tap(refreshButton());
      await settleReal(tester);
      expect(find.text(S.statusOpen), findsOneWidget);
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        isNot(contains(S.askDiscussedAnn)),
      );
      expect(find.text(S.askSentOn(_short(10, 2))), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('dauerhaft abgelehnt: bleibt mit „Nicht gesendet“ stehen, '
        'ohne Verbindungszusage (gehalten bis „Alles löschen“)', (
      WidgetTester tester,
    ) async {
      await pumpQuestions(tester);
      r.backend.scriptedFailures.add(
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '42501',
          message: 'not_allowed',
        ),
      );
      await type(tester, 'Abgelehnt');
      await send(tester);
      await tester.runAsync(() => r.session.drainNow());
      await tester.pumpAndSettle();
      expect(find.text('Abgelehnt'), findsOneWidget);
      expect(find.text(S.statusNotSent), findsOneWidget);
      expect(find.text(S.askNotSentLine), findsOneWidget);
      expect(find.text(S.statusWaiting), findsNothing);
      expect(find.text(S.dcOfflineLine), findsNothing);
      expect(r.session.openQuestionCount, 1);
      await disposeApp(tester);
    });
  });

  group('Zustände (UI-L5-35)', () {
    testWidgets('Zwischenspeicher: „Nicht aktuell“, Liste da, Senden geht '
        'weiter', (WidgetTester tester) async {
      await pumpQuestions(
        tester,
        open: false,
        before: () async {
          seedServer();
          r.backend.fetchFrameworkError = netFail;
          await r.session.start();
          await r.session.ensureFramework();
        },
      );
      expect(r.session.frameworkStale, isTrue);
      await openQuestions(tester);
      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text(S.staleBody), findsOneWidget);
      // Die Fragen stehen im Zwischenspeicher nicht (nur vor der Sperre
      // geladene); die Eingabe bleibt nutzbar.
      offline = true;
      await type(tester, 'Offline gestellt');
      await send(tester);
      expect(find.text('Offline gestellt'), findsOneWidget);
      expect(find.text(S.statusWaiting), findsOneWidget);
      await disposeApp(tester);
    });

    Future<void> pumpWithoutCache(
      WidgetTester tester, {
      Object? fetchError,
      Future<void> Function()? hold,
      double textScale = 1,
    }) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await tester.runAsync(() async {
        r = Rig(fw: sampleFramework());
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
      await tester.tap(find.text(S.askTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(QuestionScreen), findsOneWidget);
    }

    testWidgets('Fehler ohne Zwischenspeicher: Fehlerkarte mit „Nochmal '
        'versuchen“, Eingabe bleibt nutzbar', (WidgetTester tester) async {
      await pumpWithoutCache(tester, fetchError: netFail);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is NoticeCard &&
              w.kind == NoticeKind.error &&
              w.message == S.askLoadError,
        ),
        findsOneWidget,
      );
      expect(find.text(S.askRetry), findsOneWidget);
      expect(find.byType(QuestionsLoadingView), findsNothing);
      await type(tester, 'Trotzdem schreiben');
      expect(sendEnabled(tester), isTrue);
      r.backend.fetchFrameworkError = null;
      await tester.tap(find.text(S.askRetry));
      await settleReal(tester);
      expect(find.text(S.askLoadError), findsNothing);
      expect(find.text(S.askEmpty), findsOneWidget);
      // Eingabe blieb erhalten.
      expect(
        tester.widget<TextField>(field()).controller!.text,
        'Trotzdem schreiben',
      );
      await disposeApp(tester);
    });

    testWidgets('Laden: Platzhalter, nach 300 ms Ring und Text, Eingabe '
        'sofort nutzbar, dann die Liste', (WidgetTester tester) async {
      final Completer<void> gate = Completer<void>();
      await pumpWithoutCache(tester, hold: () => gate.future);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(QuestionsLoadingView), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.enterText(field(), 'Schon tippen');
      await tester.pump();
      expect(sendEnabled(tester), isTrue);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(S.askLoading), findsOneWidget);
      gate.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(QuestionsLoadingView), findsNothing);
      expect(find.text(S.askEmpty), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Entwurf (UI-L5-36)', () {
    testWidgets('bleibt beim Verlassen, nach Neustart; nach dem Senden und '
        'nach „Alles löschen“ weg', (WidgetTester tester) async {
      await pumpQuestions(tester);
      await type(tester, 'Ungesendeter Gedanke');
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isTrue);
      // Verlassen und zurück.
      await tester.tap(inScreen(find.byType(CuraIconButton)).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.askTitle));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(field()).controller!.text,
        'Ungesendeter Gedanke',
      );
      await disposeApp(tester);

      // Neustart der App über dieselben Speicher.
      await tester.runAsync(() async {
        await r.restart();
        await r.session.start();
        await r.session.ensureFramework();
      });
      await pumpCura(tester, r.controller, session: r.session);
      await openQuestions(tester);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(field()).controller!.text,
        'Ungesendeter Gedanke',
      );

      // Senden entfernt den Entwurf.
      offline = true;
      await send(tester);
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isFalse);
      await tester.tap(inScreen(find.byType(CuraIconButton)).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.askTitle));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field()).controller!.text, '');
      await disposeApp(tester);
    });

    testWidgets('„Alles löschen“ entfernt den Entwurf', (
      WidgetTester tester,
    ) async {
      await pumpQuestions(tester);
      await type(tester, 'Weg damit');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isTrue);
      await tester.runAsync(() => r.controller.deleteAll());
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Grenzfälle (UI-L5-37, UI-L5-38)', () {
    testWidgets('320 dp, 200 %, Tastatur offen: alles bedienbar, Knöpfe '
        '≥ 48 dp, kein Überlauf', (WidgetTester tester) async {
      await pumpQuestions(
        tester,
        size: Viewports.small,
        textScale: 2,
        before: () async {
          seedServer();
          r.backend.questions['q3'] = server(
            'q3',
            'Eine sehr lange Frage ${'mit vielen Wörtern ' * 12}',
            DateTime(2026, 10, 4, 9),
          );
        },
      );
      expect(tester.takeException(), isNull);
      // Kopf läuft mit dem Inhalt (≥ 150 %), Zurück bleibt.
      expect(find.byKey(ProbeKeys.scrollHeader), findsOneWidget);
      expect(find.byKey(ProbeKeys.header), findsNothing);
      await type(tester, 'x' * 470);
      await tester.ensureVisible(sendButton());
      await tester.pumpAndSettle();
      expect(tester.getSize(sendButton()).height, greaterThanOrEqualTo(56));
      await tester.ensureVisible(refreshButton());
      await tester.pumpAndSettle();
      expect(tester.getSize(refreshButton()).height, greaterThanOrEqualTo(48));
      // Aktualisieren steht bei großer Schrift unter der Überschrift, voll
      // breit.
      expect(
        tester.getTopLeft(refreshButton()).dy,
        greaterThan(tester.getTopLeft(find.text(S.askListTitle)).dy),
      );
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

    testWidgets('Hoher Kontrast, 320 dp: ohne Überlauf', (
      WidgetTester tester,
    ) async {
      await pumpQuestions(
        tester,
        size: Viewports.small,
        highContrast: true,
        before: seedServer,
      );
      await type(tester, 'x' * 505);
      expect(tester.takeException(), isNull);
      expect(find.text(S.askTooLong(5)), findsOneWidget);
      await disposeApp(tester);
    });
  });
}
