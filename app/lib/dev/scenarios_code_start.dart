// Szenarien der Code-Start-Seiten (F2-4a2; Ergänzung 2, Teil A; Brief v3 7.1).
// Die Seiten bestehen aus reiner Darstellung (`CodeStartFrame` plus Inhalte),
// daher bauen die Szenarien dieselben Widgets mit festen Werten, ohne Sitzung
// und Backend. Der Look-Schritt ist als `LookChoiceBody` ebenfalls rein.
import 'package:flutter/material.dart';

import '../l10n/strings_de.dart';
import '../logic/manny_look.dart';
import '../ui/components/cura_buttons.dart';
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
  const _CodeHost({required this.text, required this.build});

  final String text;
  final Widget Function(TextEditingController controller) build;

  @override
  State<_CodeHost> createState() => _CodeHostState();
}

class _CodeHostState extends State<_CodeHost> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.build(_controller);
}

Widget _access(
  String text, {
  CodeError? error,
  bool checking = false,
  bool filled = true,
}) {
  return _CodeHost(
    text: text,
    build: (TextEditingController c) => CodeStartFrame(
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
  body: ConsentBody(onOpenPrivacy: _noop, error: error, onRetry: _noop),
);

Widget _rebound({String? lookLine}) => CodeStartFrame(
  title: S.csReboundTitle,
  primaryLabel: S.csUnderstood,
  onPrimary: _noop,
  body: ReboundBody(lookLine: lookLine),
);

Widget _lost({required bool ended}) => CodeStartFrame(
  title: ended ? S.csLostEndedTitle : S.csLostOtherTitle,
  primaryLabel: S.csNext,
  onPrimary: _noop,
  body: LostBody(ended: ended),
);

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
  _page('cs-rebound', (BuildContext c, ScenarioEnv e) => _rebound()),
  _page(
    'cs-rebound-look',
    (BuildContext c, ScenarioEnv e) =>
        _rebound(lookLine: S.csReboundLook(S.mannyLookWithout)),
  ),
  _page(
    'cs-lost-other',
    (BuildContext c, ScenarioEnv e) => _lost(ended: false),
  ),
  _page('cs-lost-ended', (BuildContext c, ScenarioEnv e) => _lost(ended: true)),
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
];
