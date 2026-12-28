// `OnboardingFlow` (Design-Brief v3 7.1; Plan 4.1 bis 4.5): die fünf Schritte
// in **einer** Route: 1 Look („Wie soll Manny aussehen?“), 2 Name, 3 Datenschutz,
// 4 Verletzungstyp, 5 Datum. Gemeinsames Layout: oben der Kopf mit `SegmentBar`
// (ein Segment je Schritt) und „Schritt N von 5“, Titel (`titleXL`) und dem
// Zurück-Pfeil (48 dp, ab Schritt 2); darunter der scrollende Inhalt (ab
// Schritt 2 Manny mit Sprechblase und, nach dem Inhalt, die Karte „Noch etwas
// hinzufügen?“ mit dem Mikrofon); unten fest der Primärknopf „Weiter“. Keine
// Leiste. Seitenwechsel als Schiebung 24 dp plus Einblenden in `dur-base` (bei
// Zurück in Gegenrichtung; bei reduzierter Bewegung sofort).
//
// - Jede Eingabe wird sofort über den `AppController` gespeichert (auch der
//   Look); ein Neustart setzt am gespeicherten Schritt fort (UI-16).
// - Zurück (Android, Escape ausgenommen, Browser-Zurück, Pfeil): immer
//   einen Schritt zurück, Eingaben bleiben; Mannys Blase zählt dort nicht als
//   Overlay (N-13). Auf Schritt 1 schließt die App (`SystemNavigator.pop`).
//   Escape schließt die Blase (Brief 8).
// - Vertrag (Review U1): `completeDeletion()` wird sofort nach dem ersten Frame
//   gerufen, vor jeder Eingabe.
// - Hinweise nach Löschen bzw. unlesbaren Daten erscheinen als Snackbar über der
//   Leiste (4 s, ohne Aktion).
// - Der Manny-Knopf und die Button-Gruppe gibt es hier nicht (Ergänzung 2, K6).
// - Der Code-Start (Einwilligung, Neuanmeldung) gehört zu F2-4a; hier gilt nur
//   die Optik des Demo-Modus (B-20).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/strings_de.dart';
import '../../logic/app_state.dart' show kLastOnboardingStep;
import '../../logic/manny_occasions.dart' show MannyPose;
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';
import '../../theme/cura_roles.dart';
import '../../theme/cura_typography.dart';
import '../../theme/tokens.dart';
import '../components/cura_buttons.dart';
import '../components/cura_icon_button.dart';
import '../components/cura_snackbar.dart';
import '../components/page_header.dart';
import '../components/probe_keys.dart';
import '../components/screen_frame.dart';
import '../components/segment_bar.dart';
import '../components/size_reporter.dart';
import '../routes/app_routes.dart';
import 'onboarding_manny.dart';
import 'step1_name.dart';
import 'step2_consent.dart';
import 'step3_injury.dart';
import 'step4_date.dart';
import 'step_look.dart';

class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({
    super.key,
    this.initialStep,
    this.notice = StartNotice.none,
  });

  /// Zustandsschritt 0 … 4 (0 = Look-Wahl); ohne Angabe der gespeicherte.
  final int? initialStep;

  /// Hinweis nach dem Neustart (Snackbar).
  final StartNotice notice;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  /// Letzter Schritt (Index): 0 Look, 1 Name, 2 Datenschutz, 3 Verletzungstyp,
  /// 4 Datum.
  static const int _lastStep = kLastOnboardingStep;

  final SnackbarController _snackbar = SnackbarController();

  /// Seitenfokus: hält die Tastenkürzel (Escape) am Leben und nimmt beim
  /// Schrittwechsel den Fokus vom Textfeld (Tastatur schließt).
  final FocusNode _pageFocus = FocusNode(
    debugLabel: 'Onboarding',
    skipTraversal: true,
  );
  int _step = 0;
  int _direction = 1;
  bool _bubbleOpen = true;
  bool _micHint = false;
  double _bottomHeight = 0;

  @override
  void initState() {
    super.initState();
    final AppController? c = context
        .getInheritedWidgetOfExactType<AppScope>()
        ?.notifier;
    _step = (widget.initialStep ?? c?.state.onboarding.step ?? 0).clamp(
      0,
      _lastStep,
    );
    _snackbar.addListener(_onSnackbar);
    WidgetsBinding.instance.addPostFrameCallback((_) => _afterFirstFrame());
  }

  @override
  void dispose() {
    _snackbar
      ..removeListener(_onSnackbar)
      ..dispose();
    _pageFocus.dispose();
    super.dispose();
  }

  /// Der Scrollbereich reserviert Platz für die Snackbar (4.5), solange sie
  /// steht.
  void _onSnackbar() {
    if (mounted) setState(() {});
  }

  /// Gemessene Höhe der sichtbaren Snackbar (0 ohne). Gemessen statt
  /// geschätzt, damit auch bei großer Schrift alles unter ihr erreichbar
  /// bleibt (Plan 4.6: Reserven aus gemessenen Höhen).
  double _snackbarHeight = 0;

  void _measureSnackbar() {
    if (!mounted) return;
    double height = 0;
    if (_snackbar.current != null) {
      void visit(Element element) {
        if (height > 0) return;
        if (element.widget is CuraSnackbar) {
          final RenderObject? box = element.renderObject;
          if (box is RenderBox && box.hasSize) height = box.size.height;
          return;
        }
        element.visitChildren(visit);
      }

      context.visitChildElements(visit);
    }
    if (height != _snackbarHeight) setState(() => _snackbarHeight = height);
  }

  double get _snackbarReserve =>
      _snackbarHeight > 0 ? _snackbarHeight + CuraSpace.snackbarGap : 0;

  void _afterFirstFrame() {
    if (!mounted) return;
    final AppController? c = context
        .getInheritedWidgetOfExactType<AppScope>()
        ?.notifier;
    // Vertrag: nach dem Neuaufbau des Onboardings, vor jeder Eingabe.
    c?.completeDeletion();
    final String? text = switch (widget.notice) {
      // `deviceDetached` gibt es nur im Backend-Modus (Code-Start).
      StartNotice.none || StartNotice.deviceDetached => null,
      StartNotice.deleted => S.dataDeleted,
      StartNotice.unreadable => S.dataUnreadable,
    };
    if (text != null) {
      _snackbar.show(
        CuraSnackbarMessage(text: text, duration: SnackbarTokens.short),
      );
      c?.clearStartNotice();
    }
  }

  AppController get _controller => AppScope.of(context);

  /// „Weiter“ ist im Look-Schritt und bei der Einwilligung immer aktiv (es gibt
  /// immer eine Wahl), sonst ab gültiger Eingabe.
  bool _canContinue(AppController c) {
    final o = c.state.onboarding;
    return switch (_step) {
      1 => o.firstName.isNotEmpty,
      3 => o.injuryType != null,
      4 => o.injuryDate != null,
      _ => true,
    };
  }

  void _goTo(int step) {
    _pageFocus.requestFocus();
    _controller.setStep(step);
    setState(() {
      _direction = step > _step ? 1 : -1;
      _step = step;
      _bubbleOpen = true;
      _micHint = false;
    });
  }

  void _next() {
    final AppController c = _controller;
    if (!_canContinue(c)) return;
    switch (_step) {
      case 0 || 1:
        _goTo(_step + 1);
      case 2:
        c.acceptConsent();
        _goTo(3);
      case 3:
        _goTo(4);
      default:
        if (c.completeOnboarding()) {
          Navigator.of(context).pushAndRemoveUntil<void>(
            AppRoutes.home(context),
            (Route<dynamic> route) => false,
          );
        }
    }
  }

  void _back() {
    if (_step == 0) {
      SystemNavigator.pop();
    } else {
      _goTo(_step - 1);
    }
  }

  void _openPrivacy() {
    Navigator.of(context).push<void>(AppRoutes.privacy(context));
  }

  void _onMic() => setState(() {
    _micHint = true;
    _bubbleOpen = true;
  });

  void _closeBubble() {
    if (_bubbleOpen) setState(() => _bubbleOpen = false);
  }

  String _bubbleText(int step, AppController c) {
    final String name = c.state.onboarding.firstName;
    return switch (step) {
      1 => S.onboardingStep1,
      2 => S.onboardingStep2(name),
      3 => S.onboardingStep3(name),
      _ => S.onboardingStep4,
    };
  }

  String _title(int step) => switch (step) {
    0 => S.onboardingTitleLook,
    1 => S.onboardingTitleName,
    2 => S.onboardingTitleConsent,
    3 => S.onboardingTitleInjury,
    _ => S.onboardingTitleDate,
  };

  Widget _stepPage(
    int step,
    bool current,
    double reserve, {
    required bool headerScrolls,
  }) {
    final AppController c = _controller;
    // Der Look-Schritt hat weder Figur noch Blase: die Karten sind Manny.
    final Widget? prompt = step == 0
        ? null
        : OnboardingManny(
            text: current && _micHint ? S.micHint : _bubbleText(step, c),
            bubbleVisible: !current || _bubbleOpen,
            onCloseBubble: _closeBubble,
            pose: step == 1 ? MannyPose.gruessend : MannyPose.neutral,
          );
    final Widget content = switch (step) {
      0 => const StepLook(),
      1 => Step1Name(prompt: prompt!, onSubmit: _next),
      2 => Step2Consent(prompt: prompt!, onOpenPrivacy: _openPrivacy),
      3 => Step3Injury(prompt: prompt!),
      _ => Step4Date(prompt: prompt!),
    };
    // Die Scroll-Reserve unten wächst mit der gemessenen Höhe der Snackbar
    // (`reserve`); die Tastatur verkleinert den Scrollbereich selbst (das
    // Gerüst weicht ihr aus), so bleibt jedes Ziel frei scrollbar.
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: CuraSpace.pageMargin + (current ? reserve : 0),
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Immer ein Element an dieser Stelle: der Inhalt darunter behält
          // seinen Zustand (Textfeld, Fokus, Tastatur), wenn der Kopf beim
          // Öffnen der Tastatur in die Scrollfläche wechselt.
          headerScrolls
              ? _header(step, fixed: false, enabled: current)
              : const SizedBox.shrink(),
          Padding(
            key: const ValueKey<String>('onboarding-step-content'),
            padding: const EdgeInsets.fromLTRB(
              CuraSpace.pageMargin,
              CuraSpace.s2,
              CuraSpace.pageMargin,
              0,
            ),
            child: content,
          ),
          // Mikrofon-Karte am Ende des Inhalts (ab Schritt 2). Immer drei
          // Kinder: der Inhalt trägt einen Schlüssel, sonst verlöre er beim
          // Wechsel des Kopfes Zustand und Fokus (Textfeld, Tastatur).
          step == 0
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CuraSpace.pageMargin,
                    CuraSpace.s3,
                    CuraSpace.pageMargin,
                    0,
                  ),
                  child: _moreToAddCard(),
                ),
        ],
      ),
    );
  }

  /// „Noch etwas hinzufügen?“ mit dem Mikrofon, auf einer Karte.
  Widget _moreToAddCard() {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    // Sprachfeld: Rand und Optik wie die übrigen Eingabefelder
    // (`CuraTextField`, `InputField`): Karte, Rand `control`, Feldradius.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(CuraComponent.fieldRadius),
        border: Border.all(color: c.control, width: CuraDim.choiceBorder),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraSize.textFieldHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CuraSpace.s4,
            CuraSpace.s1,
            CuraSpace.s2,
            CuraSpace.s1,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  container: true,
                  child: Text(
                    S.moreToAdd,
                    style: t.body.copyWith(color: c.text1),
                  ),
                ),
              ),
              const SizedBox(width: CuraSpace.s3),
              CuraIconButton(
                icon: CuraIcons.mic,
                tooltip: S.micUnavailable,
                outlined: true,
                onPressed: _onMic,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _primaryLabel => _step == 2 ? S.consentAccept : S.next;

  /// Kopf in der Scrollfläche statt fest oben (A-U3 B1, gewählte Variante):
  /// ab Textskalierung 1,5 oder bei einer Resthöhe unter 400 dp (Route ohne
  /// Systemleisten und ohne Tastatur). Nichts geht verloren (Fortschrittstext,
  /// Titel, Manny und Blase bleiben als Inhalt erreichbar), und die
  /// Scrollfläche behält mindestens die Höhe, die Tastatur und Leiste übrig
  /// lassen.
  bool _headerScrolls(BuildContext context) {
    final MediaQueryData m = MediaQuery.of(context);
    final double rest =
        m.size.height - m.padding.vertical - m.viewInsets.bottom;
    return m.textScaler.scale(1) >= CuraSize.textScaleScrollAlong ||
        rest < CuraSize.onboardingHeaderScrollMaxHeight;
  }

  /// Kopf (Brief 7.1): Zurück-Pfeil (ab Schritt 2) und „Schritt N von 5“, die
  /// `SegmentBar` mit einem Segment je Schritt (erledigt gefüllt, aktuell mit
  /// Rahmen), darunter der Titel. [enabled] `false` für den abgehenden Schritt
  /// im Seitenwechsel (kein Fokus, kein Tipp).
  Widget _header(int step, {required bool fixed, bool enabled = true}) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return KeyedSubtree(
      key: fixed ? ProbeKeys.header : ProbeKeys.scrollHeader,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          CuraSpace.s2,
          CuraSpace.s2,
          CuraSpace.pageMargin,
          CuraSpace.s2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                // Auf Schritt 1 gibt es nichts, wohin „Zurück“ führt; die Spalte
                // bleibt, damit Text und Leiste nicht springen.
                if (step > 0)
                  CuraIconButton(
                    icon: CuraIcons.arrowLeft,
                    tooltip: S.back,
                    onPressed: enabled ? _back : null,
                  )
                else
                  const SizedBox.square(dimension: CuraSize.touchTarget),
                const SizedBox(width: CuraSpace.s2),
                Expanded(
                  // Eigener Semantik-Knoten für den Fortschritt: sonst
                  // verschmilzt der Text mit anderen Texten.
                  child: Semantics(
                    container: true,
                    child: Text(
                      S.stepOf(step + 1, _lastStep + 1),
                      style: t.meta.copyWith(color: c.text2),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s2),
              child: SegmentBar(
                count: _lastStep + 1,
                filled: step,
                todayIndex: step,
              ),
            ),
            const SizedBox(height: CuraSpace.s3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s2),
              child: PageHeader(title: _title(step)),
            ),
          ],
        ),
      ),
    );
  }

  /// Fester Fuß: „Weiter“ (bzw. „Verstanden, weiter“) als Primärknopf.
  Widget _bottom(BuildContext context, AppController c) {
    final double safeBottom = MediaQuery.paddingOf(context).bottom;
    return SizeReporter(
      onSize: (Size size) {
        if (size.height != _bottomHeight && mounted) {
          setState(() => _bottomHeight = size.height);
        }
      },
      child: KeyedSubtree(
        key: ProbeKeys.primaryRow,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            CuraSpace.pageMargin,
            CuraSpace.s2,
            CuraSpace.pageMargin,
            safeBottom > CuraSpace.pageMargin
                ? safeBottom
                : CuraSpace.pageMargin,
          ),
          child: PrimaryButton(
            key: ProbeKeys.primary,
            label: _primaryLabel,
            onPressed: _canContinue(c) ? _next : null,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final bool headerScrolls = _headerScrolls(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureSnackbar());
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _back();
      },
      // Escape über `Focus.onKeyEvent` statt `CallbackShortcuts`: dessen
      // internes `Focus` hätte einen bildschirmgroßen Semantik-Knoten
      // (UI-V3-69). Ohne eigenen Semantik-Knoten verschmilzt `Focus` die
      // Texte der Seite sonst zu einem Knoten.
      child: Focus(
        focusNode: _pageFocus,
        autofocus: true,
        includeSemantics: false,
        onKeyEvent: (FocusNode _, KeyEvent event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            _closeBubble();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: ScreenFrame(
          overlays: <Widget>[
            Positioned.fill(
              child: SnackbarHost(
                controller: _snackbar,
                bottomOffset: _bottomHeight + CuraSpace.snackbarGap,
              ),
            ),
          ],
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                headerScrolls
                    ? const SizedBox.shrink()
                    : _header(_step, fixed: true),
                Expanded(
                  key: const ValueKey<String>('onboarding-scroll-area'),
                  child: KeyedSubtree(
                    key: ProbeKeys.scroll,
                    child: _StepPager(
                      step: _step,
                      direction: _direction,
                      builder: (int step, bool current) => _stepPage(
                        step,
                        current,
                        _snackbarReserve,
                        headerScrolls: headerScrolls,
                      ),
                    ),
                  ),
                ),
                Builder(builder: (BuildContext context) => _bottom(context, c)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Seitenwechsel (Brief 3.6): neuer Schritt kommt mit 24 dp Schiebung und
/// Einblenden, der alte geht in Gegenrichtung (bei Zurück umgekehrt). Bei
/// reduzierter Bewegung wechselt der Inhalt sofort.
class _StepPager extends StatefulWidget {
  const _StepPager({
    required this.step,
    required this.direction,
    required this.builder,
  });

  final int step;

  /// 1 = vorwärts (neuer Schritt von rechts), -1 = zurück.
  final int direction;
  final Widget Function(int step, bool current) builder;

  @override
  State<_StepPager> createState() => _StepPagerState();
}

class _StepPagerState extends State<_StepPager>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int? _leaving;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: CuraMotion.baseDuration,
      value: 1,
    )..addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _leaving != null && mounted) {
      setState(() => _leaving = null);
    }
  }

  @override
  void didUpdateWidget(_StepPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step == widget.step) return;
    if (CuraMotion.of(context).reduced) {
      _leaving = null;
      _controller.value = 1;
    } else {
      _leaving = oldWidget.step;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _animated({
    required int step,
    required bool entering,
    required Widget child,
  }) {
    final double slide = CuraSize.routeSlide * widget.direction;
    return AnimatedBuilder(
      key: ValueKey<int>(step),
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double t = CuraMotion.easing.transform(_controller.value);
        return Opacity(
          opacity: entering ? t : 1 - t,
          child: Transform.translate(
            offset: Offset(entering ? slide * (1 - t) : -slide * t, 0),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final int? leaving = _leaving;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (leaving != null)
          _animated(
            step: leaving,
            entering: false,
            child: ExcludeFocus(
              child: ExcludeSemantics(
                child: IgnorePointer(child: widget.builder(leaving, false)),
              ),
            ),
          ),
        _animated(
          step: widget.step,
          entering: true,
          child: widget.builder(widget.step, true),
        ),
      ],
    );
  }
}
