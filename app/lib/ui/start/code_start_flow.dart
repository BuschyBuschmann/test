// `CodeStartFlow` (F2-4a2; Ergänzung 2, Teil A; Brief v3 7.1): der Einstieg im
// Backend-Modus, ersetzt das Onboarding. Schritte: Look (nur wenn noch nicht
// gewählt, O-43), Zugang mit Code (A2), Neuanmeldungs-Hinweis (A4, zählt nicht
// als Schritt), Einwilligung `physio_sharing-2` (A3), danach Laden des Plans.
// Dazu der Hinweis auf dem alten Gerät nach gelöster Bindung (A4).
//
// - Es gibt keinen Weg an der Code-Eingabe vorbei. Zurück: Code → Look (falls
//   vorhanden), sonst verlässt die App (`SystemNavigator.pop`); in der
//   Einwilligung und in den Hinweisen gibt es kein Zurück.
// - Ein Neustart nach dem Einlösen setzt bei der Einwilligung fort (Konto ohne
//   lokal vermerkte Einwilligung; `StartGate`).
// - „Look gewählt“ merkt sich `onboarding.step` (1 nach dem Look-Schritt): im
//   Backend-Modus läuft das Demo-Onboarding nie, das Feld ist dort frei.
// - Nach „Alles löschen“ ruft der Flow nach dem ersten Frame
//   `controller.completeDeletion()` (Vertrag des Controllers) und zeigt die
//   Snackbar „Alle Daten sind gelöscht“; ohne Bestätigung des Servers
//   stattdessen die Hinweisseite „Löschen nicht bestätigt“ (F2-10g).
// - Der Fokus der Hinweisseiten (A4) beginnt nicht programmatisch auf der
//   Überschrift; die Überschrift ist als Überschrift ausgezeichnet.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/strings_de.dart';
import '../../data/account_repository.dart' show BindOutcome;
import '../../logic/account.dart';
import '../../logic/backend_failure.dart';
import '../../logic/invite_code.dart';
import '../../logic/manny_look.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/tokens.dart';
import '../components/cura_buttons.dart';
import '../components/cura_snackbar.dart';
import '../data_sheet/delete_dialog.dart';
import '../onboarding/step_look.dart';
import '../routes/app_routes.dart';
import '../routes/cura_dialog_route.dart';
import 'code_start_bodies.dart';
import 'code_start_frame.dart';

enum CodeStartStep { look, code, rebound, consent, lost }

class CodeStartFlow extends StatefulWidget {
  const CodeStartFlow({super.key});

  @override
  State<CodeStartFlow> createState() => _CodeStartFlowState();
}

class _CodeStartFlowState extends State<CodeStartFlow> {
  final TextEditingController _code = TextEditingController();
  final FocusNode _codeFocus = FocusNode(debugLabel: 'Code');
  final FocusNode _titleFocus = FocusNode(debugLabel: 'Überschrift');
  final SnackbarController _snackbar = SnackbarController();

  CodeStartStep _step = CodeStartStep.code;
  bool _showLook = false;
  CodeError? _error;
  bool _checking = false;
  ConsentError? _consentError;
  bool _sending = false;
  String? _lookLine;
  BindingLostNotice _lost = BindingLostNotice.none;
  double _bottomHeight = 0;

  @override
  void initState() {
    super.initState();
    final AppController? c = context
        .getInheritedWidgetOfExactType<AppScope>()
        ?.notifier;
    final BackendSession? session = SessionScope.read(context);
    final bool bound = c?.state.account != null;
    _showLook =
        !bound &&
        c != null &&
        !c.state.onboarding.completed &&
        c.state.onboarding.step == 0;
    if (session != null && session.lostNotice != BindingLostNotice.none) {
      _lost = session.lostNotice;
      _step = CodeStartStep.lost;
    } else if (bound) {
      _step = CodeStartStep.consent;
    } else {
      _step = _showLook ? CodeStartStep.look : CodeStartStep.code;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _afterFirstFrame());
    _focusNoticeTitle();
  }

  /// Auf den Hinweisseiten (Neuanmeldung, Zugang beendet) beginnt der Fokus
  /// auf der Überschrift (A4, V2-84).
  void _focusNoticeTitle() {
    if (_step != CodeStartStep.rebound && _step != CodeStartStep.lost) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _titleFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _code.dispose();
    _codeFocus.dispose();
    _titleFocus.dispose();
    _snackbar.dispose();
    super.dispose();
  }

  void _afterFirstFrame() {
    if (!mounted) return;
    final AppController? c = context
        .getInheritedWidgetOfExactType<AppScope>()
        ?.notifier;
    // Konto gelöscht, Aufräumen offen: hier ginge nichts mehr in den Speicher.
    if (c != null && c.isDataGone) {
      AppRoutes.restartToStartGate(Navigator.of(context));
      return;
    }
    // Vertrag nach „Alles löschen“: Schreibsperre aufheben, vor jeder Eingabe.
    c?.completeDeletion();
    if (c != null && c.startNotice == StartNotice.deleted) {
      _snackbar.show(
        CuraSnackbarMessage(
          text: S.dataDeleted,
          duration: SnackbarTokens.short,
        ),
      );
      c.clearStartNotice();
    } else if (c != null && c.startNotice == StartNotice.deviceDetached) {
      // Den Hinweis zeigt die Seite `lost`.
      c.clearStartNotice();
    }
  }

  AppController get _controller => AppScope.of(context);
  BackendSession? get _session => SessionScope.read(context);

  /// Die Bindung ging verloren (anderes Gerät, Zugang beendet), solange eine
  /// Seite nach dem Einlösen stand: zurück zum Code, mit Hinweis.
  void _syncWithSession() {
    final BackendSession? session = SessionScope.maybeOf(context);
    final bool bound = _controller.state.account != null;
    if (session != null &&
        session.lostNotice != BindingLostNotice.none &&
        _step != CodeStartStep.lost) {
      _lost = session.lostNotice;
      _step = CodeStartStep.lost;
      _error = null;
      _checking = false;
      _focusNoticeTitle();
    } else if (!bound &&
        (_step == CodeStartStep.consent || _step == CodeStartStep.rebound)) {
      _step = CodeStartStep.code;
    }
  }

  // -------------------------------------------------------------------------
  // Handlungen
  // -------------------------------------------------------------------------

  bool get _codeValid => parseInviteCode(_code.text) != null;

  /// Zehn Zeichen, aber eines gibt es in Codes nicht: der Fehler steht gleich
  /// da, der Knopf bliebe sonst ohne Grund aus (R-MINOR-4).
  bool get _badChars =>
      normalizeInviteCode(_code.text).length >= kInviteCodeLength &&
      !_codeValid;

  void _onCodeChanged(String _) {
    setState(() {
      // Ein neuer Versuch beginnt: der alte Fehler gilt nicht mehr.
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_checking || !_codeValid) return;
    final BackendSession? session = _session;
    if (session == null) return;
    final AppController controller = _controller;
    final MannyLook before = controller.state.mannyLook;
    setState(() {
      _checking = true;
      _error = null;
    });
    BindOutcome? outcome;
    CodeError? error;
    try {
      outcome = await session.redeem(_code.text);
    } on BackendFailure catch (e) {
      debugPrint('Einlösen fehlgeschlagen: $e');
      // Nur Verbindungs- und Serverfehler sind „Netz“ (Wiederholen hilft);
      // eine Ablehnung des Servers ist unerwartet.
      error = e.kind == FailureKind.rejected
          ? CodeError.unexpected
          : CodeError.network;
    } on Object catch (e, stack) {
      // Unerwartet (Programmfehler): sichtbar melden, nicht als Netzfehler
      // ausgeben und keine Wiederholung anbieten.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: stack,
          library: 'code_start_flow',
          context: ErrorDescription('beim Einlösen des Codes'),
        ),
      );
      error = CodeError.unexpected;
    }
    if (!mounted) return;
    if (outcome != null && !outcome.isBound) {
      error = switch (outcome.result) {
        RedeemResult.alreadyUsed => CodeError.alreadyUsed,
        RedeemResult.expired => CodeError.expired,
        RedeemResult.tooManyAttempts => CodeError.tooMany,
        RedeemResult.notAllowed => CodeError.notAllowed,
        _ => CodeError.invalid,
      };
    }
    if (error != null || outcome == null) {
      setState(() {
        _checking = false;
        _error = error;
      });
      return;
    }
    final LookSyncDecision? look = outcome.look;
    String? lookLine;
    if (outcome.result == RedeemResult.okRebound &&
        look is AdoptAccountLook &&
        look.look != before) {
      lookLine = S.csReboundLook(
        look.look == MannyLook.brille ? S.mannyLookWith : S.mannyLookWithout,
      );
    }
    setState(() {
      _checking = false;
      _lookLine = lookLine;
      _step = outcome!.result == RedeemResult.okRebound
          ? CodeStartStep.rebound
          : CodeStartStep.consent;
    });
    _focusNoticeTitle();
  }

  Future<void> _accept() async {
    if (_sending) return;
    final BackendSession? session = _session;
    if (session == null) return;
    setState(() {
      _sending = true;
      _consentError = null;
    });
    ConsentError? error;
    try {
      await session.acceptConsent();
    } on BindingLostException {
      // Die Sitzung räumt auf; `_syncWithSession` zeigt den Hinweis.
      if (mounted) setState(() => _sending = false);
      return;
    } on BackendFailure catch (e) {
      debugPrint('Einwilligung nicht gesendet: $e');
      error = e.kind == FailureKind.unreachable
          ? ConsentError.offline
          : ConsentError.failed;
    } on Object catch (e) {
      debugPrint('Einwilligung nicht gesendet: $e');
      error = ConsentError.failed;
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _sending = false;
        _consentError = error;
      });
      return;
    }
    unawaited(
      Navigator.of(context).pushAndRemoveUntil<void>(
        AppRoutes.boundStart(context),
        (Route<dynamic> route) => false,
      ),
    );
  }

  Future<void> _decline() async {
    final bool? delete = await Navigator.of(context).push<bool>(
      CuraDialogRoute<bool>(
        context: context,
        builder: (BuildContext dialog) => DeclineDialog(
          onDelete: () => Navigator.of(dialog).pop(true),
          onBack: () => Navigator.of(dialog).pop(false),
        ),
      ),
    );
    if (delete == true && mounted) {
      unawaited(Navigator.of(context).push<void>(DeleteDialog.route(context)));
    }
  }

  void _afterRebound() => setState(() => _step = CodeStartStep.consent);

  void _afterLost() {
    final BackendSession? session = _session;
    session?.clearLostNotice();
    final AppController c = _controller;
    setState(() {
      _lost = BindingLostNotice.none;
      _showLook = c.state.onboarding.step == 0 && !c.state.onboarding.completed;
      _step = _showLook ? CodeStartStep.look : CodeStartStep.code;
    });
  }

  void _afterLook() {
    // Der Look ist gewählt (Vorbelegung zählt): merken, damit ein Neustart ihn
    // nicht erneut fragt.
    _controller.setStep(1);
    setState(() => _step = CodeStartStep.code);
  }

  void _back() {
    if (_checking || _sending) return;
    switch (_step) {
      case CodeStartStep.code when _showLook:
        setState(() {
          _step = CodeStartStep.look;
          _error = null;
        });
      default:
        SystemNavigator.pop();
    }
  }

  void _openPrivacy() {
    Navigator.of(context).push<void>(AppRoutes.privacy(context));
  }

  // -------------------------------------------------------------------------
  // Aufbau
  // -------------------------------------------------------------------------

  // Immer drei Schritte (Look, Code, Einwilligung): nach einem Neustart steht
  // die Einwilligung weiter als „3 von 3“ (R-NITPICK-1).
  int get _stepCount => switch (_step) {
    CodeStartStep.rebound || CodeStartStep.lost => 0,
    _ => 3,
  };

  int get _stepIndex => switch (_step) {
    CodeStartStep.look => 0,
    CodeStartStep.code => 1,
    CodeStartStep.consent => 2,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) {
    _syncWithSession();
    final AppController controller = AppScope.of(context);
    final Widget body;
    final String title;
    final String label;
    final VoidCallback? onPrimary;
    bool busy = false;
    String busyStatus = S.busyStatusDefault;
    String? semantic;
    Widget? secondary;
    Widget? notice;
    VoidCallback? onBack;
    switch (_step) {
      case CodeStartStep.look:
        title = S.onboardingTitleLook;
        label = S.csNext;
        onPrimary = _afterLook;
        body = LookChoiceBody(
          look: controller.state.mannyLook,
          onChanged: controller.setMannyLook,
        );
      case CodeStartStep.code:
        title = S.csTitleAccess;
        label = S.csNext;
        busy = _checking;
        busyStatus = S.csChecking;
        onPrimary = _codeValid && !_checking ? _submit : null;
        semantic = _codeValid ? null : S.csNeedCode;
        onBack = _showLook && !_checking ? _back : null;
        body = AccessBody(
          controller: _code,
          focusNode: _codeFocus,
          error: _error ?? (_badChars ? CodeError.badChars : null),
          checking: _checking,
          onChanged: _onCodeChanged,
          onSubmitted: (_) => _submit(),
          onRetry: _submit,
        );
      case CodeStartStep.rebound:
        title = S.csReboundTitle;
        label = S.csUnderstood;
        onPrimary = _afterRebound;
        body = ReboundBody(lookLine: _lookLine);
      case CodeStartStep.consent:
        title = S.csTitleConsent;
        label = S.csConsentAgree;
        busy = _sending;
        busyStatus = S.csConsentSending;
        onPrimary = _sending ? null : _accept;
        secondary = SecondaryButton(
          label: S.csConsentDecline,
          onPressed: _sending ? null : _decline,
        );
        body = ConsentBody(onOpenPrivacy: _openPrivacy);
        final ConsentError? consentError = _consentError;
        if (consentError != null) {
          notice = ConsentErrorNotice(
            error: consentError,
            onRetry: _sending ? null : _accept,
          );
        }
      case CodeStartStep.lost:
        title = lostTitle(_lost);
        label = S.csNext;
        onPrimary = _afterLost;
        body = LostBody(notice: _lost);
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _back();
      },
      child: CodeStartFrame(
        title: title,
        body: body,
        primaryLabel: label,
        onPrimary: onPrimary,
        primaryBusy: busy,
        primaryBusyStatus: busyStatus,
        primarySemanticLabel: semantic,
        secondary: secondary,
        notice: notice,
        titleFocus: _titleFocus,
        stepCount: _stepCount,
        step: _stepIndex,
        onBack: onBack,
        onBottomHeight: (double h) {
          if (h != _bottomHeight && mounted) setState(() => _bottomHeight = h);
        },
        overlays: <Widget>[
          Positioned.fill(
            child: SnackbarHost(
              controller: _snackbar,
              bottomOffset: _bottomHeight + CuraSpace.snackbarGap,
            ),
          ),
        ],
      ),
    );
  }
}
