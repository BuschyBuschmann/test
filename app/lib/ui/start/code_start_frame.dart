// Gerüst der Code-Start-Seiten (Ergänzung 2, Teil A; Brief v3 7.1): oben der
// Kopf mit Zurück (48 dp), „Schritt N von M“, `SegmentBar` und Titel
// (`titleXL`), darunter der scrollende Inhalt, unten fest die Handlung
// (Primärknopf, optional ein Sekundärknopf). Keine Leiste. Bis 130 % Schrift
// steht die Handlung fest unten, darüber am Ende des Scrollinhalts; ab
// Skalierung 1,5 oder geringer Resthöhe läuft der Kopf in der Scrollfläche mit
// (wie das Onboarding). Reine Darstellung: Zustand und Logik liegen im
// `CodeStartFlow`.
import 'package:flutter/material.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_icon_button.dart';
import '../components/page_header.dart';
import '../components/probe_keys.dart';
import '../components/screen_frame.dart';
import '../components/segment_bar.dart';
import '../components/size_reporter.dart';

class CodeStartFrame extends StatelessWidget {
  const CodeStartFrame({
    super.key,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    this.stepCount = 0,
    this.step = 0,
    this.onBack,
    this.primaryBusy = false,
    this.primaryBusyStatus = S.busyStatusDefault,
    this.primarySemanticLabel,
    this.secondary,
    this.notice,
    this.titleFocus,
    this.overlays = const <Widget>[],
    this.onBottomHeight,
  });

  final String title;
  final Widget body;
  final String primaryLabel;

  /// `null`: der Knopf ist deaktiviert (und bleibt fokussierbar).
  final VoidCallback? onPrimary;
  final String? primarySemanticLabel;
  final bool primaryBusy;
  final String primaryBusyStatus;

  /// Anzahl der Schritte (0: Hinweisseite ohne Schrittanzeige) und der
  /// aktuelle Schritt (0-basiert).
  final int stepCount;
  final int step;

  /// `null`: kein Zurück-Pfeil (erster Schritt, Einwilligung, Hinweise).
  final VoidCallback? onBack;

  /// Sekundärhandlung unter dem Primärknopf (z. B. „Nicht einverstanden“).
  final Widget? secondary;

  /// Hinweis über der Handlung (Fehler der Einwilligung): steht in der festen
  /// Leiste, damit er bei gescrolltem Inhalt sichtbar bleibt.
  final Widget? notice;

  /// Fokus der Überschrift (Hinweisseiten, A4, V2-84): der Flow fordert ihn an,
  /// wenn die Seite erscheint.
  final FocusNode? titleFocus;
  final List<Widget> overlays;
  final ValueChanged<double>? onBottomHeight;

  bool _headerScrolls(BuildContext context) {
    final MediaQueryData m = MediaQuery.of(context);
    final double rest =
        m.size.height - m.padding.vertical - m.viewInsets.bottom;
    return m.textScaler.scale(1) >= CuraSize.textScaleScrollAlong ||
        rest < CuraSize.onboardingHeaderScrollMaxHeight;
  }

  Widget _header(BuildContext context, {required bool fixed}) {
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
                if (onBack != null)
                  CuraIconButton(
                    icon: CuraIcons.arrowLeft,
                    tooltip: S.back,
                    onPressed: onBack,
                  )
                else
                  const SizedBox.square(dimension: CuraSize.touchTarget),
                const SizedBox(width: CuraSpace.s2),
                if (stepCount > 0)
                  Expanded(
                    child: Semantics(
                      container: true,
                      child: Text(
                        S.stepOf(step + 1, stepCount),
                        style: t.meta.copyWith(color: c.text2),
                      ),
                    ),
                  ),
              ],
            ),
            if (stepCount > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s2),
                child: SegmentBar(
                  count: stepCount,
                  filled: step,
                  todayIndex: step,
                ),
              ),
            const SizedBox(height: CuraSpace.s3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s2),
              child: Focus(
                focusNode: titleFocus,
                skipTraversal: true,
                child: PageHeader(title: title),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [marked]: Nur in der festen Leiste trägt der Primärknopf den Marker; im
  /// Scrollinhalt prüft die Erreichbarkeitsprüfung der Matrix ihn.
  Widget _actions(BuildContext context, {required bool marked}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (notice != null) ...<Widget>[
          notice!,
          const SizedBox(height: CuraSpace.s2),
        ],
        PrimaryButton(
          key: marked ? ProbeKeys.primary : null,
          label: primaryLabel,
          semanticLabel: primarySemanticLabel,
          busy: primaryBusy,
          busyStatus: primaryBusyStatus,
          onPressed: onPrimary,
        ),
        if (secondary != null) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          secondary!,
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool headerScrolls = _headerScrolls(context);
    final bool inline =
        MediaQuery.textScalerOf(context).scale(1) >
        CuraSize.fixedActionsMaxTextScale;
    final double safeBottom = MediaQuery.paddingOf(context).bottom;
    final Widget scroll = SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: CuraSpace.pageMargin),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (headerScrolls) _header(context, fixed: false),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CuraSpace.pageMargin,
              CuraSpace.s2,
              CuraSpace.pageMargin,
              0,
            ),
            child: body,
          ),
          if (inline)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CuraSpace.pageMargin,
                CuraSpace.s4,
                CuraSpace.pageMargin,
                0,
              ),
              child: _actions(context, marked: false),
            ),
        ],
      ),
    );
    return ScreenFrame(
      overlays: overlays,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!headerScrolls) _header(context, fixed: true),
            Expanded(
              child: KeyedSubtree(key: ProbeKeys.scroll, child: scroll),
            ),
            if (!inline)
              SizeReporter(
                onSize: (Size size) => onBottomHeight?.call(size.height),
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
                    child: _actions(context, marked: true),
                  ),
                ),
              )
            else
              SizedBox(height: safeBottom),
          ],
        ),
      ),
    );
  }
}
