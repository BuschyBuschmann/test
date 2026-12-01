// Bausteinszenarien `cmp-*` (V3-2: aus `scenarios.dart` herausgelöst).
import 'package:flutter/material.dart';

import '../l10n/strings_de.dart';
import '../logic/manny_look.dart';
import '../theme/cura_colors.dart';
import '../theme/cura_metrics.dart';
import '../theme/cura_typography.dart';
import '../theme/tokens.dart' show BlurTokens;
import '../ui/components/choice_card.dart';
import '../ui/components/content_frame.dart';
import '../ui/components/cura_dialog.dart';
import '../ui/components/cura_label.dart';
import '../ui/components/cura_snackbar.dart';
import '../ui/components/cura_text_field.dart';
import '../ui/components/date_card.dart';
import '../ui/components/floating_nav.dart';
import '../ui/components/glass_card.dart';
import '../ui/components/header_icon_button.dart';
import '../ui/components/manny.dart';
import '../ui/components/manny_bubble.dart';
import '../ui/components/manny_chat_button.dart';
import '../ui/components/manny_look_picker.dart';
import '../ui/components/mic_button.dart';
import '../ui/components/pill_button.dart';
import '../ui/components/step_progress.dart';
import '../ui/components/world_background.dart';
import 'preview_texts.dart';
import 'scenario_core.dart';

/// Welt hinter dem Inhalt, Inhalt im `ContentFrame`, Overlays darüber.
Widget _screen({required Widget body, List<Widget> overlays = const []}) {
  return Stack(
    children: <Widget>[
      const Positioned.fill(child: WorldBackground()),
      Positioned.fill(child: ContentFrame(child: body)),
      ...overlays,
    ],
  );
}

Widget _gap() => const SizedBox(height: CuraSpace.s3);

/// Platz über den Inhalten der Szenarien (stammt aus der Zeit des Glow, der
/// Wert bleibt, damit die Szenario-Layouts stabil sind).
const double _topClearance = CuraSpace.s10 * 5;
Widget _scrollBody(List<Widget> children, {double bottom = CuraSpace.s6}) {
  return SingleChildScrollView(
    key: PreviewKeys.scroll,
    padding: EdgeInsets.fromLTRB(
      CuraSpace.pageMargin,
      _topClearance,
      CuraSpace.pageMargin,
      bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

void _noop() {}
String _sampleFor(String styleName) => styleName == _labelStyleName
    ? PreviewTexts.typoLabelSample.toUpperCase()
    : PreviewTexts.typoSample;
const String _labelStyleName = 'label';
String _styleCaption(MapEntry<String, TextStyle> e) =>
    '${e.key} · ${e.value.fontFamily} ${e.value.fontSize} '
    '${e.value.fontWeight?.value}';

// ---------------------------------------------------------------------------
// Szenarien
// ---------------------------------------------------------------------------
Widget _typo(BuildContext context, ScenarioEnv env) {
  final CuraColors c = CuraColors.of(context);
  final CuraTypography t = CuraTypography.of(context);
  // Die Schriftmuster stehen auf einer Karte (V2-5: kein Text direkt auf der
  // Welt).
  return _screen(
    body: SingleChildScrollView(
      key: PreviewKeys.scroll,
      padding: const EdgeInsets.all(CuraSpace.pageMargin),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final MapEntry<String, TextStyle> e
                in t.all.entries) ...<Widget>[
              Text(_styleCaption(e), style: t.caption.copyWith(color: c.text2)),
              Text(
                _sampleFor(e.key),
                style: e.value.copyWith(color: e.value.color ?? c.text1),
              ),
              const SizedBox(height: CuraSpace.s3),
            ],
          ],
        ),
      ),
    ),
  );
}

Widget _buttons(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: _scrollBody(<Widget>[
      PillButton(
        key: PreviewKeys.primary,
        label: PreviewTexts.startTraining,
        icon: Icons.play_arrow_rounded,
        onPressed: _noop,
      ),
      _gap(),
      PillButton(
        label: PreviewTexts.cancel,
        variant: PillButtonVariant.neutral,
        onPressed: _noop,
      ),
      _gap(),
      PillButton(
        label: PreviewTexts.deleteAll,
        variant: PillButtonVariant.outline,
        icon: Icons.delete_outline_rounded,
        onPressed: _noop,
      ),
      _gap(),
      const PillButton(
        label: PreviewTexts.doneToday,
        icon: Icons.check_rounded,
        onPressed: null,
      ),
    ]),
  );
}

/// Button mit Fortschrittskreis (Löschen läuft): der Kreis dreht sich
/// dauerhaft, das Szenario schwingt nie ein (`loops`).
Widget _busy(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: _scrollBody(<Widget>[
      const PillButton(
        label: PreviewTexts.deleteAll,
        variant: PillButtonVariant.outline,
        busy: true,
        onPressed: _noop,
      ),
    ]),
  );
}

Widget _forms(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: _scrollBody(<Widget>[
      const StepProgress(step: 2),
      _gap(),
      const CuraLabel(PreviewTexts.injuryLabel),
      _gap(),
      ChoiceCard(
        title: PreviewTexts.choiceAcl,
        selected: true,
        onPressed: _noop,
      ),
      _gap(),
      ChoiceCard(
        title: PreviewTexts.choiceAnkle,
        selected: false,
        onPressed: _noop,
      ),
      _gap(),
      ChoiceCard(
        title: PreviewTexts.choiceOther,
        selected: false,
        leadingIcon: Icons.edit_rounded,
        onPressed: _noop,
      ),
      _gap(),
      CuraTextField(
        label: PreviewTexts.nameLabel,
        hintText: PreviewTexts.nameHint,
        controller: TextEditingController(text: PreviewTexts.nameValue),
      ),
      _gap(),
      DateCard(valueText: PreviewTexts.dateValue, onPressed: _noop),
      _gap(),
      DateCard(onPressed: _noop),
    ]),
    // Tafel für 768 × 1024 und 2,0: durchgehend scrollbar, kein Primärbutton.
  );
}

Widget _controls(BuildContext context, ScenarioEnv env) {
  const double gap = CuraSpace.s4;
  return _screen(
    body: _scrollBody(<Widget>[
      Wrap(
        spacing: gap,
        runSpacing: gap,
        children: <Widget>[
          MicButton(onPressed: _noop),
          HeaderIconButton(
            icon: Icons.person_outline_rounded,
            tooltip: PreviewTexts.yourData,
            onPressed: _noop,
          ),
          MannyButton(onPressed: _noop),
        ],
      ),
    ]),
  );
}

Widget _surfaces(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: _scrollBody(<Widget>[
      const GlassCard(child: Text(PreviewTexts.glassCardText)),
      _gap(),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const MannyIllustration(height: CuraSize.mannyPathHeight),
          const SizedBox(width: CuraSpace.s1),
          Expanded(
            child: MannyBubble(
              text: S.bubbleGreeting(PreviewTexts.sampleName),
              onClose: _noop,
            ),
          ),
        ],
      ),
      _gap(),
      CuraSnackbar(
        text: PreviewTexts.snackbarAdded,
        actionLabel: PreviewTexts.snackbarUndo,
        onAction: _noop,
      ),
      _gap(),
      const CuraSnackbar(text: PreviewTexts.snackbarDeleted),
      _gap(),
      CuraDialog(
        icon: Icons.delete_outline_rounded,
        title: PreviewTexts.dialogTitle,
        message: PreviewTexts.dialogMessage,
        actions: <Widget>[
          PillButton(
            label: PreviewTexts.cancel,
            variant: PillButtonVariant.neutral,
            onPressed: _noop,
          ),
          PillButton(
            label: PreviewTexts.deleteAll,
            variant: PillButtonVariant.outline,
            icon: Icons.delete_outline_rounded,
            onPressed: _noop,
          ),
        ],
      ),
    ]),
  );
}

Widget _manny(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: _scrollBody(<Widget>[
      for (final MannyLook look in MannyLookPicker.order) ...<Widget>[
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: CuraSpace.s4,
          runSpacing: CuraSpace.s4,
          children: <Widget>[
            // Die drei gelieferten Posen (Ergänzung 1, 6.3): normal, freudig,
            // traurig; Kopf auf heller Scheibe in 48 und 56 dp.
            for (final MannyPose p in const <MannyPose>[
              MannyPose.neutral,
              MannyPose.feiernd,
              MannyPose.troestend,
            ])
              MannyIllustration(
                height: CuraSize.mannyPathHeight,
                pose: p,
                look: look,
              ),
            MannyAvatar(size: CuraSize.avatar, look: look),
            MannyAvatar(size: CuraSize.emblemHeader, look: look),
          ],
        ),
        _gap(),
      ],
      MannyLookPicker(value: MannyLook.brille, onChanged: (_) {}),
    ]),
  );
}

/// Leiste (vier Ziele) und Manny-Knopf über scrollenden Auswahlkarten: Reserve
/// am Listenende wie auf dem Pfad (Leiste + 16 + 56 + 16).
Widget _navManny(BuildContext context, ScenarioEnv env) {
  final double nav = FloatingNav.occupiedHeight(context);
  const double reserve =
      CuraSize.mannyButtonNavGap +
      CuraSize.mannyChatButton +
      CuraSpace.pageMargin;
  return _screen(
    body: _scrollBody(<Widget>[
      for (int i = 1; i <= 8; i++) ...<Widget>[
        ChoiceCard(
          title: '${PreviewTexts.cardPrefix} $i',
          selected: i == 2,
          onPressed: _noop,
        ),
        _gap(),
      ],
    ], bottom: nav + reserve),
    overlays: <Widget>[
      Align(
        alignment: Alignment.bottomCenter,
        child: KeyedSubtree(key: PreviewKeys.nav, child: _NavDemo()),
      ),
      Positioned(
        right: CuraSize.mannyButtonSideMargin,
        bottom: nav + CuraSize.mannyButtonNavGap,
        child: KeyedSubtree(
          key: PreviewKeys.mannyButton,
          child: MannyButton(onPressed: _noop),
        ),
      ),
    ],
  );
}

class _NavDemo extends StatefulWidget {
  @override
  State<_NavDemo> createState() => _NavDemoState();
}

class _NavDemoState extends State<_NavDemo> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return FloatingNav(
      currentIndex: _index,
      onSelected: (int i) => setState(() => _index = i),
      items: const <NavItem>[
        NavItem(icon: Icons.route_rounded, label: PreviewTexts.pathTab),
        NavItem(
          icon: Icons.event_available_rounded,
          label: PreviewTexts.todayTab,
        ),
        NavItem(
          icon: Icons.chat_bubble_outline_rounded,
          label: PreviewTexts.chatsTab,
          badgeCount: 2,
        ),
        NavItem(
          icon: Icons.person_outline_rounded,
          label: PreviewTexts.profileTab,
          avatarInitials: PreviewTexts.profileInitial,
        ),
      ],
    );
  }
}

/// Snackbar mit Aktion über der Nav (Einblenden prüft „Bewegung reduzieren“).
Widget _snackbar(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: const SizedBox.expand(),
    overlays: <Widget>[
      const _SnackbarDemo(),
      Align(
        alignment: Alignment.bottomCenter,
        child: KeyedSubtree(key: PreviewKeys.nav, child: _NavDemo()),
      ),
    ],
  );
}

class _SnackbarDemo extends StatefulWidget {
  const _SnackbarDemo();

  @override
  State<_SnackbarDemo> createState() => _SnackbarDemoState();
}

class _SnackbarDemoState extends State<_SnackbarDemo> {
  final SnackbarController _controller = SnackbarController();

  @override
  void initState() {
    super.initState();
    // Nach dem ersten Frame, damit der Host schon am Controller hängt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.show(
        CuraSnackbarMessage(
          text: PreviewTexts.snackbarAdded,
          actionLabel: PreviewTexts.snackbarUndo,
          onAction: _noop,
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      // Kein Marker: der Host füllt den Bildschirm; die Matrix erkennt die
      // sichtbare Leiste (`CuraSnackbar`) selbst.
      child: SnackbarHost(
        controller: _controller,
        bottomOffset:
            FloatingNav.occupiedHeight(context) + CuraSpace.snackbarGap,
      ),
    );
  }
}

/// Messpunkte für die Pipette (UI-2): glowfreie Fläche (oben mittig, dort ist
/// der Glow-Alpha 0 bei allen Viewports ab 320 dp), Primärbutton, Titel.
Widget _pipette(BuildContext context, ScenarioEnv env) {
  final CuraTypography t = CuraTypography.of(context);
  return _screen(
    body: Stack(
      children: <Widget>[
        const Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            key: PreviewKeys.probeBackground,
            width: CuraSize.touchTarget,
            height: CuraSize.touchTarget,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CuraSpace.pageMargin,
            _topClearance,
            CuraSpace.pageMargin,
            CuraSpace.pageMargin,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                PreviewTexts.pipetteTitle,
                key: PreviewKeys.probeTitle,
                style: t.display,
              ),
              _gap(),
              PillButton(
                key: PreviewKeys.probePrimary,
                label: PreviewTexts.startTraining,
                onPressed: _noop,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// App-Szenarien (U2b): Onboarding und Home-Gerüst
// ---------------------------------------------------------------------------

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kComponentScenarios = <Scenario>[
  Scenario(id: 'cmp-typo', builder: _typo),
  Scenario(id: 'cmp-buttons', builder: _buttons, expectsPrimary: true),
  Scenario(id: 'cmp-busy', builder: _busy, loops: true),
  Scenario(id: 'cmp-forms', builder: _forms, tablet: true),
  Scenario(id: 'cmp-controls', builder: _controls),
  Scenario(id: 'cmp-surfaces', builder: _surfaces, tablet: true),
  Scenario(id: 'cmp-manny', builder: _manny),
  Scenario(
    id: 'cmp-nav-manny',
    builder: _navManny,
    maxBackdrops: BlurTokens.maxPerScreen,
    expectsNav: true,
    expectsMannyButton: true,
    tablet: true,
  ),
  Scenario(
    id: 'cmp-snackbar',
    builder: _snackbar,
    maxBackdrops: BlurTokens.maxPerScreen,
    expectsNav: true,
  ),
  Scenario(id: 'cmp-pipette', builder: _pipette),
];
