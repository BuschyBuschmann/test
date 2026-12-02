// Bausteinszenarien `cmp-*` (V3-2: aus `scenarios.dart` herausgelöst; V3-8:
// auf die v3-Bausteine umgestellt, keine Welt, kein Glas, kein Manny-Knopf).
import 'package:flutter/material.dart';

import '../l10n/strings_de.dart';
import '../logic/manny_look.dart';
import '../theme/cura_colors.dart';
import '../theme/cura_icons.dart';
import '../theme/cura_metrics.dart';
import '../theme/cura_typography.dart';
import '../ui/components/avatar.dart';
import '../ui/components/bottom_nav.dart';
import '../ui/components/choice_card.dart';
import '../ui/components/content_frame.dart';
import '../ui/components/cura_buttons.dart';
import '../ui/components/cura_card.dart';
import '../ui/components/cura_dialog.dart';
import '../ui/components/cura_icon_button.dart';
import '../ui/components/cura_snackbar.dart';
import '../ui/components/cura_text_field.dart';
import '../ui/components/input_field.dart';
import '../ui/components/manny.dart';
import '../ui/components/manny_bubble.dart';
import '../ui/components/segment_bar.dart';
import 'preview_texts.dart';
import 'scenario_core.dart';

/// Grund `page`, Inhalt im `ContentFrame`, Overlays darüber.
Widget _screen({required Widget body, List<Widget> overlays = const []}) {
  return Builder(
    builder: (BuildContext context) => ColoredBox(
      color: CuraColors.of(context).page,
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: ContentFrame(child: body)),
          ...overlays,
        ],
      ),
    ),
  );
}

Widget _gap() => const SizedBox(height: CuraSpace.s3);

/// Platz über den Inhalten der Szenarien (Layouts der Szenarien bleiben
/// stabil).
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
  // Die Schriftmuster stehen auf einer Karte.
  return _screen(
    body: SingleChildScrollView(
      key: PreviewKeys.scroll,
      padding: const EdgeInsets.all(CuraSpace.pageMargin),
      child: CuraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final MapEntry<String, TextStyle> e
                in t.all.entries) ...<Widget>[
              Text(_styleCaption(e), style: t.meta.copyWith(color: c.text2)),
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
      const PrimaryButton(
        key: PreviewKeys.primary,
        label: PreviewTexts.startTraining,
        start: true,
        onPressed: _noop,
      ),
      _gap(),
      const SecondaryButton(label: PreviewTexts.cancel, onPressed: _noop),
      _gap(),
      SecondaryButton(
        label: PreviewTexts.deleteAll,
        icon: CuraIcons.trash,
        onPressed: _noop,
      ),
      _gap(),
      const CuraTextButton(label: PreviewTexts.cancel, onPressed: _noop),
      _gap(),
      const PrimaryButton(label: PreviewTexts.doneToday, onPressed: null),
    ]),
  );
}

/// Button mit Fortschrittskreis (Löschen läuft): der Kreis dreht sich
/// dauerhaft, das Szenario schwingt nie ein (`loops`).
Widget _busy(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: _scrollBody(<Widget>[
      const PrimaryButton(
        label: PreviewTexts.deleteAll,
        busy: true,
        onPressed: _noop,
      ),
    ]),
  );
}

Widget _forms(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: _scrollBody(<Widget>[
      const SegmentBar(count: 5, filled: 2),
      _gap(),
      Text(
        PreviewTexts.injuryLabel,
        style: CuraTypography.of(context).secondary
            .copyWith(color: CuraColors.of(context).text2),
      ),
      _gap(),
      ChoiceCard(
        title: PreviewTexts.choiceAcl,
        selected: true,
        onSelected: _noop,
        index: 1,
        total: 3,
      ),
      _gap(),
      ChoiceCard(
        title: PreviewTexts.choiceAnkle,
        selected: false,
        onSelected: _noop,
        index: 2,
        total: 3,
      ),
      _gap(),
      ChoiceCard(
        title: PreviewTexts.choiceOther,
        selected: false,
        onSelected: _noop,
        index: 3,
        total: 3,
      ),
      _gap(),
      InputField(
        label: PreviewTexts.nameLabel,
        controller: TextEditingController(text: PreviewTexts.nameValue),
      ),
      _gap(),
      CuraTextField(
        label: PreviewTexts.nameLabel,
        hintText: PreviewTexts.nameHint,
        controller: TextEditingController(text: PreviewTexts.nameValue),
      ),
      _gap(),
      const DateField(valueText: PreviewTexts.dateValue, onPressed: _noop),
      _gap(),
      const DateField(onPressed: _noop),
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
          CuraIconButton(
            icon: CuraIcons.mic,
            tooltip: S.micUnavailable,
            outlined: true,
            onPressed: _noop,
          ),
          CuraIconButton(
            icon: CuraIcons.close,
            tooltip: PreviewTexts.yourData,
            onPressed: _noop,
          ),
        ],
      ),
    ]),
  );
}

Widget _surfaces(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: _scrollBody(<Widget>[
      const CuraCard(child: Text(PreviewTexts.cardText)),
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
      // Der Dialog braucht eine begrenzte Höhe (die Route stellt sie).
      ConstrainedBox(
        constraints: const BoxConstraints(
          maxHeight: CuraSize.dialogCompactMaxHeight * 2,
        ),
        child: CuraDialog(
          title: PreviewTexts.dialogTitle,
          message: PreviewTexts.dialogMessage,
          actions: <Widget>[
            const SecondaryButton(label: PreviewTexts.cancel, onPressed: _noop),
            SecondaryButton(
              label: PreviewTexts.deleteAll,
              icon: CuraIcons.trash,
              onPressed: _noop,
            ),
          ],
        ),
      ),
    ]),
  );
}

Widget _manny(BuildContext context, ScenarioEnv env) {
  return _screen(
    body: _scrollBody(<Widget>[
      for (final MannyLook look in MannyLook.values) ...<Widget>[
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: CuraSpace.s4,
          runSpacing: CuraSpace.s4,
          children: <Widget>[
            // Die drei gelieferten Posen (Ergänzung 1, 6.3): normal, freudig,
            // traurig; dazu der Kopf als Avatar in 40 und 48 dp.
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
            const Avatar.manny(),
            const Avatar.manny(size: CuraSize.avatar),
          ],
        ),
        _gap(),
      ],
    ]),
  );
}

/// Die Leiste (vier Ziele) über scrollenden Wahlkarten: Reserve am Listenende
/// wie auf den Zielen (Leiste plus 16).
Widget _nav(BuildContext context, ScenarioEnv env) {
  final double nav = BottomNav.occupiedHeight(context);
  return _screen(
    body: _scrollBody(<Widget>[
      for (int i = 1; i <= 8; i++) ...<Widget>[
        ChoiceCard(
          title: '${PreviewTexts.cardPrefix} $i',
          selected: i == 2,
          onSelected: _noop,
          index: i,
          total: 8,
        ),
        _gap(),
      ],
    ], bottom: nav + CuraSpace.pageMargin),
    overlays: <Widget>[
      Align(
        alignment: Alignment.bottomCenter,
        child: KeyedSubtree(key: PreviewKeys.nav, child: _NavDemo()),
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
    return BottomNav(
      selectedIndex: _index,
      onSelected: (int i) => setState(() => _index = i),
      items: <BottomNavItem>[
        BottomNavItem(icon: CuraIcons.route, label: PreviewTexts.pathTab),
        BottomNavItem(icon: CuraIcons.today, label: PreviewTexts.todayTab),
        BottomNavItem(
          icon: CuraIcons.chat,
          label: PreviewTexts.chatsTab,
          badge: 2,
        ),
        BottomNavItem(icon: CuraIcons.user, label: PreviewTexts.profileTab),
      ],
    );
  }
}

/// Snackbar mit Aktion über der Leiste (Einblenden prüft „Bewegung
/// reduzieren“).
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
        bottomOffset: BottomNav.occupiedHeight(context) + CuraSpace.snackbarGap,
      ),
    );
  }
}

/// Messpunkte für die Pipette (UI-2): Grund, Primärbutton, Titel.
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
                style: t.titleXL,
              ),
              _gap(),
              const PrimaryButton(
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
// Registrierung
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
  Scenario(id: 'cmp-nav', builder: _nav, expectsNav: true, tablet: true),
  Scenario(id: 'cmp-snackbar', builder: _snackbar, expectsNav: true),
  Scenario(id: 'cmp-pipette', builder: _pipette),
];
