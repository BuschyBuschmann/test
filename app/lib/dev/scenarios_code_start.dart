// Szenarien der Code-Start-Seiten (F2-4a2; Ergänzung 2, Teil A; Brief v3 7.1).
// Die Seiten bestehen aus reiner Darstellung (`CodeStartFrame` plus Inhalte),
// daher bauen die Szenarien dieselben Widgets mit festen Werten, ohne Sitzung
// und Backend. Der Look-Schritt ist als `LookChoiceBody` ebenfalls rein.
import 'package:flutter/material.dart';

import '../l10n/strings_de.dart';
import '../logic/manny_look.dart';
import '../state/backend_session.dart' show BindingLostNotice;
import '../ui/components/cura_buttons.dart';
import '../ui/data_sheet/delete_dialog.dart';
import '../ui/routes/cura_dialog_route.dart';
import '../ui/onboarding/step_look.dart';
import '../ui/start/code_start_bodies.dart';
import '../ui/start/code_start_frame.dart';
import 'preview_texts.dart';
import 'scenario_core.dart';

/// Ab dieser Skalierung steht die Handlung im Scrollinhalt (Frame: > 1,3).
const double _actionsInlineFrom = 1.31;

void _noop() {}

/// Hält Controller und Fokus eines Szenarios.
class _CodeHost extends StatefulWidget {
  const _CodeHost({
    required this.text,
    required this.build,
    this.focused = false,
  });

  final String text;
  final bool focused;
  final Widget Function(TextEditingController controller, FocusNode focus)
  build;

  @override
  State<_CodeHost> createState() => _CodeHostState();
}

class _CodeHostState extends State<_CodeHost> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  );

  @override
  void initState() {
    super.initState();
    if (widget.focused) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        FocusScope.of(context).requestFocus(_focus);
      });
    }
  }

  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.build(_controller, _focus);
}

Widget _access(
  String text, {
  CodeError? error,
  bool checking = false,
  bool filled = true,
  bool focused = false,
}) {
  return _CodeHost(
    text: text,
    focused: focused,
    build: (TextEditingController c, FocusNode f) => CodeStartFrame(
      title: S.csTitleAccess,
      stepCount: 3,
      step: 1,
      onBack: _noop,
      primaryLabel: S.csNext,
      primaryBusy: checking,
      primaryBusyStatus: S.csChecking,
      primarySemanticLabel: filled ? null : S.csNeedCode,
      onPrimary: filled && !checking ? _noop : null,
      body: AccessBody(
        controller: c,
        focusNode: f,
        error: error,
        checking: checking,
        onRetry: _noop,
      ),
    ),
  );
}

Widget _look(BuildContext context, ScenarioEnv env) => CodeStartFrame(
  title: S.onboardingTitleLook,
  stepCount: 3,
  step: 0,
  primaryLabel: S.csNext,
  onPrimary: _noop,
  body: LookChoiceBody(look: MannyLook.brille, onChanged: (MannyLook _) {}),
);

Widget _consent({ConsentError? error, bool sending = false}) => CodeStartFrame(
  title: S.csTitleConsent,
  stepCount: 3,
  step: 2,
  primaryLabel: S.csConsentAgree,
  primaryBusy: sending,
  primaryBusyStatus: S.csConsentSending,
  onPrimary: sending ? null : _noop,
  secondary: SecondaryButton(
    label: S.csConsentDecline,
    onPressed: sending ? null : _noop,
  ),
  notice: error == null
      ? null
      : ConsentErrorNotice(error: error, onRetry: _noop),
  body: ConsentBody(onOpenPrivacy: _noop),
);

/// Ein Dialog über einem leeren Gerüst: dieselbe Route wie im echten Ablauf.
class _DialogHost extends StatefulWidget {
  const _DialogHost({required this.dialog});

  final WidgetBuilder dialog;

  @override
  State<_DialogHost> createState() => _DialogHostState();
}

class _DialogHostState extends State<_DialogHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push<void>(
        CuraDialogRoute<void>(context: context, builder: widget.dialog),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

Widget _deleteDialog({String? error, bool closeOnly = false}) => _DialogHost(
  dialog: (BuildContext context) => DeleteDialogView(
    backend: true,
    errorText: error,
    closeOnly: closeOnly,
    everFailed: error != null,
    onDelete: _noop,
    onCancel: _noop,
  ),
);

Widget _rebound({String? lookLine}) => CodeStartFrame(
  title: S.csReboundTitle,
  primaryLabel: S.csUnderstood,
  onPrimary: _noop,
  body: ReboundBody(lookLine: lookLine),
);

Widget _lost(BindingLostNotice notice) => CodeStartFrame(
  title: lostTitle(notice),
  primaryLabel: S.csNext,
  onPrimary: _noop,
  body: LostBody(notice: notice),
);

/// Szenario ohne Seitengerüst (Dialoge): keine Primärleiste, kein Kopf.
Scenario _dialog(String id, ScenarioBuilder builder) =>
    Scenario(id: id, builder: builder);

Scenario _page(
  String id,
  ScenarioBuilder builder, {
  bool tablet = false,
  bool loops = false,
}) => Scenario(
  id: id,
  builder: builder,
  expectsPrimary: true,
  expectsHeader: true,
  primaryBarBelowScale: _actionsInlineFrom,
  tablet: tablet,
  loops: loops,
);

final List<Scenario> kCodeStartScenarios = <Scenario>[
  _page('cs-look', _look),
  _page(
    'cs-code-empty',
    (BuildContext c, ScenarioEnv e) => _access('', filled: false),
    tablet: true,
  ),
  _page(
    'cs-code-filled',
    (BuildContext c, ScenarioEnv e) => _access(PreviewTexts.codeValue),
  ),
  _page(
    'cs-code-checking',
    (BuildContext c, ScenarioEnv e) =>
        _access(PreviewTexts.codeValue, checking: true),
    loops: true,
  ),
  _page(
    'cs-code-invalid',
    (BuildContext c, ScenarioEnv e) =>
        _access(PreviewTexts.codeValue, error: CodeError.invalid),
  ),
  _page(
    'cs-code-network',
    (BuildContext c, ScenarioEnv e) =>
        _access(PreviewTexts.codeValue, error: CodeError.network),
  ),
  _page(
    'cs-code-focus',
    (BuildContext c, ScenarioEnv e) => _access('K7M2', focused: true),
  ),
  _page(
    'cs-code-already-used',
    (BuildContext c, ScenarioEnv e) =>
        _access(PreviewTexts.codeValue, error: CodeError.alreadyUsed),
  ),
  _page(
    'cs-code-expired',
    (BuildContext c, ScenarioEnv e) =>
        _access(PreviewTexts.codeValue, error: CodeError.expired),
  ),
  _page(
    'cs-code-too-many',
    (BuildContext c, ScenarioEnv e) =>
        _access(PreviewTexts.codeValue, error: CodeError.tooMany),
  ),
  _page(
    'cs-code-not-allowed',
    (BuildContext c, ScenarioEnv e) =>
        _access(PreviewTexts.codeValue, error: CodeError.notAllowed),
  ),
  _page(
    'cs-code-bad-chars',
    (BuildContext c, ScenarioEnv e) =>
        _access(PreviewTexts.codeBadChars, error: CodeError.badChars),
  ),
  _page('cs-rebound', (BuildContext c, ScenarioEnv e) => _rebound()),
  _page(
    'cs-rebound-look',
    (BuildContext c, ScenarioEnv e) =>
        _rebound(lookLine: S.csReboundLook(S.mannyLookWithout)),
  ),
  _page(
    'cs-lost-other',
    (BuildContext c, ScenarioEnv e) => _lost(BindingLostNotice.otherDevice),
  ),
  _page(
    'cs-lost-unconfirmed',
    (BuildContext c, ScenarioEnv e) =>
        _lost(BindingLostNotice.deletionUnconfirmed),
  ),
  _page(
    'cs-lost-ended',
    (BuildContext c, ScenarioEnv e) => _lost(BindingLostNotice.accessEnded),
  ),
  _page(
    'cs-consent',
    (BuildContext c, ScenarioEnv e) => _consent(),
    tablet: true,
  ),
  _page(
    'cs-consent-error',
    (BuildContext c, ScenarioEnv e) => _consent(error: ConsentError.failed),
  ),
  _page(
    'cs-consent-offline',
    (BuildContext c, ScenarioEnv e) => _consent(error: ConsentError.offline),
  ),
  _page(
    'cs-consent-sending',
    (BuildContext c, ScenarioEnv e) => _consent(sending: true),
    loops: true,
  ),
  _dialog(
    'cs-delete-dialog',
    (BuildContext c, ScenarioEnv e) => _deleteDialog(),
  ),
  _dialog(
    'cs-delete-offline',
    (BuildContext c, ScenarioEnv e) =>
        _deleteDialog(error: S.deleteErrorOffline),
  ),
  _dialog(
    'cs-delete-unclear',
    (BuildContext c, ScenarioEnv e) =>
        _deleteDialog(error: S.deleteErrorUnclear, closeOnly: true),
  ),
  _dialog(
    'cs-delete-local',
    (BuildContext c, ScenarioEnv e) =>
        _deleteDialog(error: S.deleteErrorLocal, closeOnly: true),
  ),
  _dialog(
    'cs-delete-detached-local',
    (BuildContext c, ScenarioEnv e) =>
        _deleteDialog(error: S.deleteErrorDetachedLocal, closeOnly: true),
  ),
  _dialog(
    'cs-decline-dialog',
    (BuildContext c, ScenarioEnv e) => _DialogHost(
      dialog: (BuildContext d) =>
          const DeclineDialog(onDelete: _noop, onBack: _noop),
    ),
  ),
];
