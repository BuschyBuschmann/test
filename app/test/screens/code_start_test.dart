// Code-Start im Backend-Modus (F2-4a2; Ergänzung 2, Teil A; V2-76 bis V2-88,
// V2-99, V2-100): Schritte, Code-Eingabe, Fehler, Neuanmeldung, Einwilligung,
// Hinweis auf dem alten Gerät, Löschen mit Backend.
import 'dart:async';

import 'package:curaone/data/state_store.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/account.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/manny_look.dart';
import 'package:curaone/ui/components/code_field.dart';
import 'package:curaone/ui/components/notice_card.dart';
import 'package:curaone/ui/data_sheet/delete_dialog.dart';
import 'package:curaone/ui/home/home_shell.dart';
import 'package:curaone/ui/routes/app_routes.dart';
import 'package:curaone/ui/start/code_start_flow.dart';
import 'package:curaone/ui/start/start_loading_screen.dart';
import 'package:curaone/ui/today/today_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_rig.dart';

void main() {
  late Rig r;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    r = Rig();
    addTearDown(() => r.dispose());
  });

  Future<void> pump(WidgetTester tester) =>
      pumpCura(tester, r.controller, session: r.session);

  /// Der Plan ist da und Home steht (Heute aus dem Plan, auch wenn ein anderes
  /// Ziel aktiv ist).
  void expectBoundHome() {
    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(TodayScreen, skipOffstage: false), findsOneWidget);
  }

  void expectNoBoundHome() {
    expect(find.byType(HomeShell), findsNothing);
    expect(find.byType(TodayScreen, skipOffstage: false), findsNothing);
  }

  /// Der Weg des Nutzers zum Lösch-Dialog: Profil, „Deine Daten“, „Alle Daten
  /// löschen und neu starten“.
  Future<void> openDeleteFromProfile(WidgetTester tester) async {
    await openTab(tester, S.navProfile);
    await tester.tap(find.text(S.profileRowData));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(S.dataDeleteButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.dataDeleteButton));
    await tester.pumpAndSettle();
  }

  /// Echte Zeit für Speicher und Netz der Prüfumgebung, dann einschwingen.
  Future<void> work(WidgetTester tester) async {
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      // Der Start-Ladebildschirm hinter dem Dialog zeigt nach 300 ms einen
      // Ring (Animation ohne Ende); wie lange davor noch Frames laufen,
      // hängt vom Aufbau von Heute ab. Darum begrenzt einschwingen.
      try {
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 1),
        );
      } on FlutterError {
        // Ring läuft: der Zustand steht trotzdem.
      }
    }
  }

  /// Wie [work], aber ohne `pumpAndSettle`: die Snackbar bleibt sichtbar.
  Future<void> workWithSnackbar(WidgetTester tester) async {
    for (int i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await work(tester);
  }

  Future<void> enterCode(WidgetTester tester, String code) async {
    await tester.enterText(find.byType(TextField), code);
    await tester.pumpAndSettle();
  }

  /// Vom Look-Schritt zum Code-Feld.
  Future<void> toAccess(WidgetTester tester) async {
    await pump(tester);
    await tapText(tester, S.csNext);
  }

  testWidgets('Schrittfolge Look, Zugang, Einwilligung (V2-76, V2-78)', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    expect(find.text(S.onboardingTitleLook), findsOneWidget);
    expect(find.text(S.stepOf(1, 3)), findsOneWidget);

    await tapText(tester, S.csNext);
    expect(find.text(S.csTitleAccess), findsOneWidget);
    expect(find.text(S.stepOf(2, 3)), findsOneWidget);
    expect(find.text(S.csCodeLabel), findsOneWidget);
    expect(find.text(S.csExplain), findsOneWidget);

    await enterCode(tester, 'abcde fghjk');
    await tapText(tester, S.csNext);
    expect(find.text(S.csTitleConsent), findsOneWidget);
    expect(find.text(S.stepOf(3, 3)), findsOneWidget);
    expect(r.backend.calls, contains('redeem'));
    await disposeApp(tester);
  });

  testWidgets('Zurück vom Code zum Look erhält die Wahl', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text(S.mannyLookWithout));
    await tester.pumpAndSettle();
    await tapText(tester, S.csNext);
    await tester.tap(find.byTooltip(S.back));
    await tester.pumpAndSettle();
    expect(find.text(S.onboardingTitleLook), findsOneWidget);
    expect(r.controller.state.mannyLook, MannyLook.ohne);
    await disposeApp(tester);
  });

  testWidgets('Look-Schritt entfällt nach einmal gewählter Wahl (V2-77)', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await tapText(tester, S.csNext);
    await tester.runAsync(() async {
      await r.controller.idle;
      await r.restart();
    });
    await disposeApp(tester);
    await pump(tester);
    expect(find.text(S.csTitleAccess), findsOneWidget);
    expect(find.text(S.stepOf(2, 3)), findsOneWidget);
    await disposeApp(tester);
  });

  group('Code-Feld (V2-79)', () {
    testWidgets('Format, Weiter erst bei zehn gültigen Zeichen', (
      WidgetTester tester,
    ) async {
      await toAccess(tester);
      fieldOf() => tester.widget<TextField>(find.byType(TextField));
      await enterCode(tester, 'abcde');
      expect(fieldOf().controller!.text, 'ABCDE');
      await enterCode(tester, ' abcde-fgh ');
      expect(fieldOf().controller!.text, 'ABCDE-FGH');
      // Weiter ist noch deaktiviert: Tipp löst nichts aus.
      await tester.tap(find.text(S.csNext));
      await work(tester);
      expect(r.backend.calls, isNot(contains('redeem')));
      await enterCode(tester, 'abcdefghjkxx');
      expect(fieldOf().controller!.text, 'ABCDE-FGHJK');
      expect(find.byType(CodeField), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Schrift des Feldes skaliert höchstens bis 130 %', (
      WidgetTester tester,
    ) async {
      await pumpCura(tester, r.controller, session: r.session, textScale: 2);
      await tester.pumpAndSettle();
      // Look-Schritt: „Weiter“ am Ende des Scrollinhalts.
      await tester.ensureVisible(find.text(S.csNext));
      await tester.tap(find.text(S.csNext));
      await work(tester);
      final BuildContext field = tester.element(find.byType(EditableText));
      expect(MediaQuery.textScalerOf(field).scale(1), lessThanOrEqualTo(1.3));
      await disposeApp(tester);
    });
  });

  group('Fehler (V2-81, V2-82)', () {
    Future<void> tryCode(WidgetTester tester) async {
      await toAccess(tester);
      await enterCode(tester, 'ABCDE-FGHJK');
      await tapText(tester, S.csNext);
    }

    for (final (RedeemResult res, String text) in <(RedeemResult, String)>[
      (RedeemResult.invalid, S.csErrInvalid),
      (RedeemResult.alreadyUsed, S.csErrAlreadyUsed),
      (RedeemResult.expired, S.csErrExpired),
      (RedeemResult.tooManyAttempts, S.csErrTooMany),
    ]) {
      testWidgets('${res.name}: Fehlerblock, Code bleibt, kein Weiterkommen', (
        WidgetTester tester,
      ) async {
        r.backend.redeemResult = res;
        await tryCode(tester);
        expect(find.text(text), findsOneWidget);
        expect(find.text(S.csTitleAccess), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          'ABCDE-FGHJK',
        );
        expect(find.byType(NoticeCard), findsOneWidget);
        expect(r.controller.state.account, isNull);
        await disposeApp(tester);
      });
    }

    testWidgets('not_allowed ohne Bindung: eigener Text', (
      WidgetTester tester,
    ) async {
      r.backend
        ..redeemResult = RedeemResult.notAllowed
        ..bound = false;
      await tryCode(tester);
      expect(find.text(S.csErrNotAllowed), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Netzfehler: Text mit „Nochmal versuchen“, danach weiter', (
      WidgetTester tester,
    ) async {
      r.backend.redeemError = netFail;
      await tryCode(tester);
      expect(find.text(S.csErrNetwork), findsOneWidget);
      expect(find.text(S.retry), findsOneWidget);
      r.backend.redeemError = null;
      await tapText(tester, S.retry);
      expect(find.text(S.csTitleConsent), findsOneWidget);
      expect(r.backend.calls.where((String c) => c == 'redeem').length, 2);
      await disposeApp(tester);
    });

    testWidgets('zehn Zeichen mit unzulässigem Zeichen: sichtbare Meldung '
        '(R-MINOR-4)', (WidgetTester tester) async {
      await toAccess(tester);
      await enterCode(tester, 'ABCDE-FGHJU');
      expect(find.text(S.csErrBadChars), findsOneWidget);
      expect(r.backend.calls, isNot(contains('redeem')));
      await enterCode(tester, 'ABCDE-FGHJK');
      expect(find.text(S.csErrBadChars), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('unerwarteter Fehler: keine Netzmeldung, keine Wiederholung '
        '(R-MINOR-6)', (WidgetTester tester) async {
      r.backend.redeemError = StateError('Programmfehler');
      await toAccess(tester);
      await enterCode(tester, 'ABCDE-FGHJK');
      await tester.tap(find.text(S.csNext));
      await work(tester);
      final Object? reported = tester.takeException();
      expect(reported, isA<StateError>());
      expect(find.text(S.csErrUnexpected), findsOneWidget);
      expect(find.text(S.csErrNetwork), findsNothing);
      expect(find.text(S.retry), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('abgelehnte Anfrage (rejected) ist unerwartet, nicht Netz', (
      WidgetTester tester,
    ) async {
      r.backend.redeemError = const BackendFailure(FailureKind.rejected);
      await toAccess(tester);
      await enterCode(tester, 'ABCDE-FGHJK');
      await tapText(tester, S.csNext);
      expect(find.text(S.csErrUnexpected), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('die Blase hat kein X (M-2)', (WidgetTester tester) async {
      await toAccess(tester);
      expect(find.text(S.csBubble), findsOneWidget);
      expect(find.byTooltip(S.bubbleClose), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Prüfung läuft: Ring mindestens 16 dp (M-5)', (
      WidgetTester tester,
    ) async {
      final Completer<void> gate = Completer<void>();
      r.backend.redeemGate = gate;
      await toAccess(tester);
      await enterCode(tester, 'ABCDE-FGHJK');
      await tester.tap(find.text(S.csNext));
      await tester.pump(const Duration(milliseconds: 100));
      final Finder ring = find.byType(CircularProgressIndicator);
      expect(ring, findsOneWidget);
      expect(
        tester
            .getSize(
              find.ancestor(of: ring, matching: find.byType(SizedBox)).first,
            )
            .width,
        greaterThanOrEqualTo(16),
      );
      gate.complete();
      await work(tester);
      await disposeApp(tester);
    });

    testWidgets('Tippen löscht den Fehler; Doppeltipp löst einmal aus', (
      WidgetTester tester,
    ) async {
      r.backend.redeemResult = RedeemResult.invalid;
      await tryCode(tester);
      expect(find.text(S.csErrInvalid), findsOneWidget);
      await enterCode(tester, 'ABCDE-FGHJM');
      expect(find.text(S.csErrInvalid), findsNothing);
      r.backend.redeemResult = RedeemResult.ok;
      await tester.tap(find.text(S.csNext));
      await tester.tap(find.text(S.csNext), warnIfMissed: false);
      await work(tester);
      expect(r.backend.calls.where((String c) => c == 'redeem').length, 2);
      await disposeApp(tester);
    });
  });

  group('Einwilligung (V2-86 bis V2-88)', () {
    Future<void> toConsent(WidgetTester tester) async {
      await toAccess(tester);
      await enterCode(tester, 'ABCDE-FGHJK');
      await tapText(tester, S.csNext);
    }

    testWidgets('Alle Punkte stehen sichtbar; kein Zurück', (
      WidgetTester tester,
    ) async {
      await toConsent(tester);
      for (final String t in <String>[
        S.csConsent1,
        S.csConsent2,
        S.csConsent3,
        S.csConsent4,
        S.csConsent5,
        S.csConsentNever,
        S.csConsentRight,
        S.privacyLink,
      ]) {
        expect(
          find.textContaining(t, findRichText: true),
          findsOneWidget,
          reason: t,
        );
      }
      expect(find.byTooltip(S.back), findsNothing);
      expect(find.text(S.csConsentAgree), findsOneWidget);
      expect(r.backend.consents, isEmpty);
      await disposeApp(tester);
    });

    testWidgets('Zustimmen sendet accept_consent und lädt den Plan', (
      WidgetTester tester,
    ) async {
      await toConsent(tester);
      await tapText(tester, S.csConsentAgree);
      expect(r.backend.consents, <String>['physio_sharing:physio_sharing-2']);
      expect(r.controller.state.consent, isNotNull);
      expectBoundHome();
      await disposeApp(tester);
    });

    testWidgets('Fehler und Offline mit Wiederholung', (
      WidgetTester tester,
    ) async {
      await toConsent(tester);
      r.backend.consentError = const BackendFailure(FailureKind.server);
      await tapText(tester, S.csConsentAgree);
      expect(find.text(S.csConsentError), findsOneWidget);
      expect(find.text(S.csTitleConsent), findsOneWidget);
      expect(r.controller.state.consent, isNull);

      r.backend.consentError = netFail;
      await tapText(tester, S.retry);
      expect(find.text(S.csConsentOffline), findsOneWidget);

      r.backend.consentError = null;
      await tapText(tester, S.retry);
      expectBoundHome();
      await disposeApp(tester);
    });

    testWidgets('Neustart nach dem Einlösen setzt bei der Einwilligung fort', (
      WidgetTester tester,
    ) async {
      await toConsent(tester);
      await disposeApp(tester);
      await tester.runAsync(() async {
        await r.controller.idle;
        await r.restart();
      });
      await pump(tester);
      expect(find.text(S.csTitleConsent), findsOneWidget);
      // Die Zählung bleibt auch nach dem Neustart „3 von 3“ (R-NITPICK-1).
      expect(find.text(S.stepOf(3, 3)), findsOneWidget);
      expectNoBoundHome();
      await disposeApp(tester);
    });

    testWidgets('Nicht einverstanden: Dialog, Zurück bleibt in der Seite', (
      WidgetTester tester,
    ) async {
      await toConsent(tester);
      await tapText(tester, S.csConsentDecline);
      expect(find.text(S.csDeclineTitle), findsOneWidget);
      await tapText(tester, S.csDeclineBack);
      expect(find.text(S.csDeclineTitle), findsNothing);
      expect(find.text(S.csTitleConsent), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Nicht einverstanden, Zugang löschen: Löschdialog, danach '
        'Code-Start bei Schritt 1', (WidgetTester tester) async {
      await toConsent(tester);
      await tapText(tester, S.csConsentDecline);
      await tapText(tester, S.csDeclineDelete);
      expect(find.byType(DeleteDialog), findsOneWidget);
      expect(find.text(S.deleteTextBackend), findsOneWidget);
      await tapText(tester, S.deleteConfirm);
      expect(r.backend.calls, contains('deleteMyData'));
      expect(find.text(S.onboardingTitleLook), findsOneWidget);
      expect(find.text(S.stepOf(1, 3)), findsOneWidget);
      expect(find.text(S.dataDeleted), findsOneWidget);
      expect(r.controller.state.account, isNull);
      await disposeApp(tester);
    });
  });

  group('Neuanmeldung (V2-83 bis V2-85)', () {
    testWidgets('Hinweisseiten: Fokus beginnt auf der Überschrift (V2-84)', (
      WidgetTester tester,
    ) async {
      r.backend
        ..redeemResult = RedeemResult.okRebound
        ..accountLook = MannyLook.brille;
      await toAccess(tester);
      await enterCode(tester, 'ABCDE-FGHJK');
      await tapText(tester, S.csNext);
      expect(find.text(S.csReboundTitle), findsOneWidget);
      final FocusNode? focus = FocusManager.instance.primaryFocus;
      expect(focus, isNotNull);
      expect(
        find.descendant(
          of: find.byWidgetPredicate(
            (Widget w) => w is Focus && w.focusNode == focus,
          ),
          matching: find.text(S.csReboundTitle),
        ),
        findsOneWidget,
      );
      await disposeApp(tester);
    });

    testWidgets('neues Gerät: Hinweis, Look-Satz bei Abweichung, dann '
        'Einwilligung', (WidgetTester tester) async {
      r.backend
        ..redeemResult = RedeemResult.okRebound
        ..accountLook = MannyLook.ohne;
      await toAccess(tester);
      await enterCode(tester, 'ABCDE-FGHJK');
      await tapText(tester, S.csNext);
      expect(find.text(S.csReboundTitle), findsOneWidget);
      expect(find.text(S.csReboundLine1), findsOneWidget);
      expect(find.text(S.csReboundLine2), findsOneWidget);
      expect(find.text(S.csReboundLook(S.mannyLookWithout)), findsOneWidget);
      expect(r.controller.state.mannyLook, MannyLook.ohne);
      // Kein Zurück, keine Schrittanzeige.
      expect(find.byTooltip(S.back), findsNothing);
      await tapText(tester, S.csUnderstood);
      expect(find.text(S.csTitleConsent), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('neues Gerät: ohne Abweichung kein Look-Satz', (
      WidgetTester tester,
    ) async {
      r.backend
        ..redeemResult = RedeemResult.okRebound
        ..accountLook = MannyLook.brille;
      await toAccess(tester);
      await enterCode(tester, 'ABCDE-FGHJK');
      await tapText(tester, S.csNext);
      expect(find.text(S.csReboundTitle), findsOneWidget);
      expect(find.text(S.csReboundLook(S.mannyLookWith)), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('altes Gerät: Zugang beendet', (WidgetTester tester) async {
      await tester.runAsync(() async {
        await r.bind();
        await r.controller.idle;
        await r.restart();
      });
      await pump(tester);
      expectBoundHome();
      await tester.runAsync(
        () => r.session.handleBindingLost(cause: BindingLostCause.accessEnded),
      );
      await tester.pumpAndSettle();
      expect(find.text(S.csLostEndedTitle), findsOneWidget);
      expect(find.text(S.csLostEndedText), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Löschen mit Backend (A11, V2-100)', () {
    Future<void> openDelete(WidgetTester tester) async {
      await tester.runAsync(() async {
        await r.bind();
        await r.controller.idle;
        await r.restart();
      });
      await pump(tester);
      await openDeleteFromProfile(tester);
      expect(find.byType(DeleteDialog), findsOneWidget);
    }

    testWidgets('unklar: Text, „Schließen“, Wiederholung gelingt', (
      WidgetTester tester,
    ) async {
      await openDelete(tester);
      expect(find.text(S.deleteTextBackend), findsOneWidget);
      r.backend.deleteError = const BackendFailure(FailureKind.timeout);
      await tapText(tester, S.deleteConfirm);
      expect(find.text(S.deleteErrorUnclear), findsOneWidget);
      expect(find.text(S.deleteClose), findsOneWidget);
      expect(find.text(S.retry), findsOneWidget);

      r.backend.deleteError = null;
      await tapText(tester, S.retry);
      expect(find.text(S.onboardingTitleLook), findsOneWidget);

      await disposeApp(tester);
    });

    testWidgets('offline (nichts gelöscht): Text, Abbrechen schließt', (
      WidgetTester tester,
    ) async {
      await openDelete(tester);
      r.backend.deleteError = netFail;
      await tapText(tester, S.deleteConfirm);
      expect(find.text(S.deleteErrorOffline), findsOneWidget);
      await tapText(tester, S.cancel);
      expect(find.byType(DeleteDialog), findsNothing);
      expectBoundHome();
      await disposeApp(tester);
    });

    testWidgets('lokaler Fehler: der Dialog bleibt, Wiederholung gelingt, '
        'Snackbar steht', (WidgetTester tester) async {
      await openDelete(tester);
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await tapText(tester, S.deleteConfirm);
      // Das Konto ist gelöscht, das Aufräumen steht aus: der Dialog bleibt
      // mit Text, „Nochmal versuchen“ und „Schließen“ stehen (A11); die Seite
      // dahinter ersetzt den Stapel nicht.
      expect(find.byType(DeleteDialog), findsOneWidget);
      expect(find.text(S.deleteErrorLocal), findsOneWidget);
      expect(find.text(S.retry), findsOneWidget);
      expect(find.text(S.deleteClose), findsOneWidget);
      expect(r.controller.isDataGone, isTrue);
      expect(find.text(S.startDeletionPending), findsNothing);

      // Wiederholung gelingt: Code-Start mit der Snackbar, kein Merkmal mehr.
      r.kv.failRemoveKey = null;
      await tester.tap(find.text(S.retry));
      await workWithSnackbar(tester);
      expect(find.text(S.onboardingTitleLook), findsOneWidget);
      expect(find.text(S.dataDeleted), findsOneWidget);
      expect(r.controller.isDataGone, isFalse);
      await disposeApp(tester);
    });

    testWidgets('Sitzung schon verloren: Hinweisseite „nicht bestätigt“, '
        'genau ein Code-Start, nie „gelöscht“ (F2-10g)', (
      WidgetTester tester,
    ) async {
      await openDelete(tester);
      r.backend.sessionGone = true;
      await tester.tap(find.text(S.deleteConfirm));
      for (
        int i = 0;
        i < 40 && find.byType(CodeStartFlow).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      final Element first = tester.element(find.byType(CodeStartFlow));
      await workWithSnackbar(tester);
      expect(r.backend.deleted, isFalse);
      // Derselbe Code-Start: Das Tor dahinter ersetzt den Stapel nicht noch
      // einmal.
      expect(tester.element(find.byType(CodeStartFlow)), same(first));
      expect(find.text(S.csDetachedTitle), findsOneWidget);
      expect(find.text(S.csDetachedText), findsOneWidget);
      expect(find.text(S.dataDeleted), findsNothing);
      expect(r.controller.isDeleting, isFalse);
      await tapText(tester, S.csNext);
      expect(find.text(S.csDetachedTitle), findsNothing);
      expect(find.text(S.onboardingTitleLook), findsOneWidget);
      expect(find.text(S.dataDeleted), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Sitzung verloren und lokaler Fehler: Text ohne „auf dem '
        'Server gelöscht“, auch nach einem Abbruch (F2-10g)', (
      WidgetTester tester,
    ) async {
      await openDelete(tester);
      r.backend.sessionGone = true;
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await tapText(tester, S.deleteConfirm);
      expect(find.text(S.deleteErrorDetachedLocal), findsOneWidget);
      expect(find.text(S.deleteErrorLocal), findsNothing);
      expect(find.text(S.deleteClose), findsOneWidget);
      expect(r.controller.isDataGone, isTrue);
      r.kv.failReadKey = kDeletionStorageKey;
      await tester.tap(find.text(S.retry));
      await workWithSnackbar(tester);
      expect(find.text(S.deleteErrorDetachedLocal), findsOneWidget);
      // Aufräumen gelingt über die Startsperre: weiter nur neutral.
      r.kv
        ..failReadKey = null
        ..failRemoveKey = null;
      await tapText(tester, S.deleteClose);
      expect(find.text(S.csDetachedTitle), findsOneWidget);
      expect(find.text(S.dataDeleted), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('lokaler Fehler: Schließen führt zur Startsperre, '
        'sie schließt das Aufräumen ab', (WidgetTester tester) async {
      await openDelete(tester);
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await tapText(tester, S.deleteConfirm);
      await tapText(tester, S.deleteClose);
      expect(find.byType(DeleteDialog), findsNothing);
      expect(find.text(S.startDeletionPending), findsOneWidget);
      expect(find.text(S.onboardingTitleLook), findsNothing);
      expectNoBoundHome();

      // Auch ein direkt geöffneter Code-Start führt zurück zur Startsperre.
      final BuildContext ctx = tester.element(find.byType(NoticeCard).first);
      Navigator.of(ctx).push<void>(AppRoutes.codeStart(ctx));
      await work(tester);
      expect(find.text(S.startDeletionPending), findsOneWidget);
      expect(find.text(S.onboardingTitleLook), findsNothing);

      // Aufräumen gelingt: Code-Start, Eingaben werden gespeichert.
      r.kv.failRemoveKey = null;
      await tapText(tester, S.retry);
      expect(find.text(S.startDeletionPending), findsNothing);
      expect(find.text(S.onboardingTitleLook), findsOneWidget);
      expect(r.controller.isDataGone, isFalse);
      await disposeApp(tester);
    });

    /// Meldet den Bindungsverlust und treibt Frames und echte Zeit, bis das
    /// Aufräumen fertig ist (die Schreibschlange läuft in der Frame-Zone).
    Future<void> lose(WidgetTester tester, BindingLostCause cause) async {
      bool done = false;
      unawaited(
        r.session.handleBindingLost(cause: cause).then((_) => done = true),
      );
      for (int i = 0; i < 40 && !done; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(done, isTrue);
      await tester.pumpAndSettle();
    }

    /// Tippt „Ja, alles löschen“ bei angehaltenem `deleteMyData`: zwischen
    /// Start und Ausgang entsteht ein Frame.
    Future<Completer<void>> startGatedDelete(WidgetTester tester) async {
      final Completer<void> gate = Completer<void>();
      r.backend.deleteGate = gate;
      await tester.tap(find.text(S.deleteConfirm));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(r.controller.isDeleting, isTrue);
      return gate;
    }

    testWidgets('gescheitert (offline), Abbrechen, später Bindungsverlust: '
        'Code-Start mit „Zugang beendet“ (K2-1a)', (WidgetTester tester) async {
      await openDelete(tester);
      r.backend.deleteError = netFail;
      final Completer<void> gate = await startGatedDelete(tester);
      gate.complete();
      await work(tester);
      expect(find.text(S.deleteErrorOffline), findsOneWidget);
      await tapText(tester, S.cancel);
      expect(find.byType(DeleteDialog), findsNothing);
      expectBoundHome();

      await lose(tester, BindingLostCause.accessEnded);
      await tester.pumpAndSettle();
      expect(find.text(S.csLostEndedTitle), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Bindungsverlust während der Löschung, Ausgang unklar: '
        'Code-Start nach Schließen (K2-1b)', (WidgetTester tester) async {
      await openDelete(tester);
      r.backend.deleteError = const BackendFailure(FailureKind.timeout);
      final Completer<void> gate = await startGatedDelete(tester);
      gate.complete();
      await lose(tester, BindingLostCause.accessEnded);
      await work(tester);
      if (find.byType(DeleteDialog).evaluate().isNotEmpty) {
        await tapText(tester, S.deleteClose);
      }
      expect(find.byType(DeleteDialog), findsNothing);
      expect(find.text(S.csLostEndedTitle), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Abbruch vor dem Ergebnis nach dataGone: Merkmal und Sperre '
        'bleiben (K2-2)', (WidgetTester tester) async {
      await openDelete(tester);
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await tapText(tester, S.deleteConfirm);
      expect(r.controller.isDataGone, isTrue);
      // Der Speicher lässt sich nicht lesen: kein Ergebnis, `deleteAll` wirft.
      r.kv.failRemoveKey = null;
      r.kv.failReadKey = kDeletionStorageKey;
      await tester.tap(find.text(S.retry));
      await workWithSnackbar(tester);
      expect(r.controller.isDataGone, isTrue);
      expect(find.byType(DeleteDialog), findsOneWidget);
      // Danach gelingt es.
      r.kv.failReadKey = null;
      await tapText(tester, S.retry);
      expect(find.text(S.onboardingTitleLook), findsOneWidget);
      expect(r.controller.isDataGone, isFalse);
      await disposeApp(tester);
    });

    testWidgets('dataGone, Wiederholung ohne Ergebnis, Schließen: Startsperre '
        '(K3-1)', (WidgetTester tester) async {
      await openDelete(tester);
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await tapText(tester, S.deleteConfirm);
      expect(r.controller.isDataGone, isTrue);
      r.kv.failRemoveKey = null;
      r.kv.failReadKey = kDeletionStorageKey;
      await tester.tap(find.text(S.retry));
      await workWithSnackbar(tester);
      // Kein Ergebnis: der Dialog behandelt es wie `dataGone`.
      expect(find.byType(DeleteDialog), findsOneWidget);
      expect(find.text(S.deleteErrorLocal), findsOneWidget);
      expect(find.text(S.deleteClose), findsOneWidget);
      expect(find.text(S.cancel), findsNothing);
      // Zurück ist kein einfaches pop: es führt zur Startsperre.
      await tester.binding.handlePopRoute();
      await work(tester);
      expect(find.byType(DeleteDialog), findsNothing);
      expect(find.text(S.startDeletionPending), findsOneWidget);
      expect(find.byType(StartLoadingScreen), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('dataGone, Wiederholung ohne Ergebnis, „Schließen“ tippen: '
        'Startsperre (K3-1)', (WidgetTester tester) async {
      await openDelete(tester);
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await tapText(tester, S.deleteConfirm);
      r.kv.failRemoveKey = null;
      r.kv.failReadKey = kDeletionStorageKey;
      await tester.tap(find.text(S.retry));
      await workWithSnackbar(tester);
      await tapText(tester, S.deleteClose);
      expect(find.byType(DeleteDialog), findsNothing);
      expect(find.text(S.startDeletionPending), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Bindungsverlust nach erfolgreicher Löschung: genau ein '
        'Code-Start, Snackbar bleibt (K3-2)', (WidgetTester tester) async {
      await openDelete(tester);
      await tester.tap(find.text(S.deleteConfirm));
      // Bis der neue Code-Start steht, der Platzhalter aber noch überblendet.
      for (
        int i = 0;
        i < 40 && find.byType(CodeStartFlow).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.byType(CodeStartFlow), findsOneWidget);
      unawaited(
        r.session.handleBindingLost(cause: BindingLostCause.accessEnded),
      );
      await workWithSnackbar(tester);
      expect(find.byType(CodeStartFlow), findsOneWidget);
      expect(find.text(S.dataDeleted), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Erfolg: genau ein Code-Start, die Snackbar geht nicht '
        'verloren (R-MAJOR-1)', (WidgetTester tester) async {
      await openDelete(tester);
      await tester.tap(find.text(S.deleteConfirm));
      await workWithSnackbar(tester);
      expect(find.text(S.onboardingTitleLook), findsOneWidget);
      expect(find.byType(CodeStartFlow), findsOneWidget);
      expect(find.text(S.dataDeleted), findsOneWidget);
      await disposeApp(tester);
    });
  });
}
