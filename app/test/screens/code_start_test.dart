// Code-Start im Backend-Modus (F2-4a2; Ergänzung 2, Teil A; V2-76 bis V2-88,
// V2-99, V2-100): Schritte, Code-Eingabe, Fehler, Neuanmeldung, Einwilligung,
// Hinweis auf dem alten Gerät, Löschen mit Backend.
import 'package:curaone/data/state_store.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/account.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/manny_look.dart';
import 'package:curaone/ui/components/code_field.dart';
import 'package:curaone/ui/components/notice_card.dart';
import 'package:curaone/ui/data_sheet/delete_dialog.dart';
import 'package:curaone/ui/routes/app_routes.dart';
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

  /// Echte Zeit für Speicher und Netz der Prüfumgebung, dann einschwingen.
  Future<void> work(WidgetTester tester) async {
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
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
    expect(find.text(S.stepOf(1, 2)), findsOneWidget);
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
        expect(find.text(t), findsOneWidget, reason: t);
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
      expect(find.text(S.planLoadedPlaceholder), findsOneWidget);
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
      expect(find.text(S.planLoadedPlaceholder), findsOneWidget);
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
      expect(find.text(S.planLoadedPlaceholder), findsNothing);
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
      expect(find.text(S.planLoadedPlaceholder), findsOneWidget);
      await tester.runAsync(
        () => r.session.handleBindingLost(reason: 'access_deleted'),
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
      final BuildContext ctx = tester.element(find.byType(NoticeCard).first);
      Navigator.of(ctx).push<void>(DeleteDialog.route(ctx));
      await tester.pumpAndSettle();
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
      expect(find.text(S.planLoadedPlaceholder), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('lokaler Fehler: nie normaler Betrieb, '
        'Startsperre schließt das Aufräumen ab', (WidgetTester tester) async {
      await openDelete(tester);
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await tapText(tester, S.deleteConfirm);
      // Das Konto ist gelöscht, das Aufräumen steht aus: die Seiten leiten
      // zur Startsperre, nicht in den Code-Start (er könnte nichts speichern).
      expect(find.byType(DeleteDialog), findsNothing);
      expect(r.controller.isDataGone, isTrue);
      expect(find.text(S.startDeletionPending), findsOneWidget);
      expect(find.text(S.onboardingTitleLook), findsNothing);
      expect(find.text(S.planLoadedPlaceholder), findsNothing);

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
  });
}
