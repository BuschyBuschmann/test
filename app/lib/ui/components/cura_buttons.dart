// `PrimaryButton`, `SecondaryButton`, `CuraTextButton` (Design-Brief v3 4).
// Alle Knöpfe teilen den Radius 10. Primär 56 dp (`ink`/`onInk`), sekundär
// 48 dp (`raised`/`text1`), Text 48 dp ohne Fläche (`text2`). Druck 0,98,
// Fokusring über `CuraPressable`. Der Text bricht um, statt abzuschneiden;
// Höhen sind Mindesthöhen.
import '../path/schedule/dashed_border.dart';

import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_card.dart';
import 'cura_pressable.dart';

/// Anteil der Breite, den die Meta (Flex 2 von 5) höchstens bekommt.
const double _metaShare = 2 / 5;

/// Primärknopf. Mit [start] die Variante „Start“ (Heute A): links ein Feld
/// 40 dp in `lead` mit Start-Dreieck, rechts optional [meta].
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.start = false,
    this.inlineStart = false,
    this.meta,
    this.semanticLabel,
    this.semanticHint,
    this.expand = true,
    this.compact = false,
    this.icon,
    this.focusNode,
    this.autofocus = false,
    this.busy = false,
    this.busyStatus = S.busyStatusDefault,
  });

  final String label;

  /// `null` = deaktiviert (Fläche `raised`, Text `text3`, Rand `control`).
  final VoidCallback? onPressed;

  /// Fokus von außen (Fokusrückgabe, V3-4) und Anfangsfokus eines Dialogs.
  final FocusNode? focusNode;
  final bool autofocus;

  /// Ein Vorgang läuft: Fortschrittskreis statt Symbol, der Knopf ist gesperrt
  /// und der Screenreader hört „[Label], [busyStatus]“ (Erratum E-3).
  final bool busy;
  final String busyStatus;
  final bool start;

  /// Mit [start]: nur das Start-Dreieck (ohne Feld) links vom Text; für den
  /// Knopf auf der Übungskarte (Heute D), wo wenig Breite bleibt.
  final bool inlineStart;
  final String? meta;
  final String? semanticLabel;

  /// Hinweis für den Screenreader (z. B. „Öffnet die Zusammenfassung“).
  final String? semanticHint;

  /// Volle Breite (Standard) oder nur so breit wie der Inhalt.
  final bool expand;

  /// 48 dp hoch (Check-up-Einstieg „Los“).
  final bool compact;

  /// Symbol vor dem Wort (Satz fertig bei erreichtem Ziel); nicht mit [start].
  final CuraIconData? icon;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    // Läuft ein Vorgang, bleibt die Fläche `ink` (kein Flackern), der Knopf
    // reagiert aber nicht mehr.
    final bool enabled = onPressed != null;
    final bool dashed = !enabled && c.highContrast;
    final Color fill = enabled ? c.ink : c.raised;
    final Color ink = enabled ? c.onInk : c.text3;
    final String shown =
        semanticLabel ??
        (meta == null ? label : S.labelWithValue(label, meta!));
    return Semantics(
      liveRegion: busy,
      child: CuraPressable(
        onPressed: busy ? null : onPressed,
        focusNode: focusNode,
        semanticHint: semanticHint,
        autofocus: autofocus,
        ringRadius: CuraRadius.control,
        semanticLabel: busy
            ? (label == busyStatus ? label : S.busyLabel(label, busyStatus))
            : shown,
        builder: (BuildContext context, bool pressed) => PressScale(
          pressed: pressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: compact
                  ? CuraSize.secondaryButton
                  : CuraSize.primaryButton,
              minWidth: expand ? double.infinity : CuraSize.touchTarget,
            ),
            child: _HcDashed(
              dashed: dashed,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(CuraRadius.control),
                  border: enabled || dashed
                      ? null
                      : Border.all(
                          color: c.control,
                          width: CuraSize.controlBorder,
                        ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: inlineStart
                        ? CuraSpace.s3
                        : (start ? CuraSpace.s2 : CuraDim.buttonPaddingH),
                    vertical: CuraSpace.s2,
                  ),
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints box) {
                      // Die Meta steht nur ganz und einzeilig, sonst entfällt
                      // sie: nie ein Bruch mitten im Wort.
                      bool showMeta = start && meta != null;
                      if (showMeta && box.maxWidth.isFinite) {
                        final TextPainter probe = TextPainter(
                          text: TextSpan(text: meta, style: t.secondary),
                          textDirection: Directionality.of(context),
                          textScaler: MediaQuery.textScalerOf(context),
                        )..layout();
                        final double lead = inlineStart
                            ? CuraDim.inlineStartIcon + CuraSpace.s2
                            : CuraDim.startBox + CuraDim.buttonGap;
                        final double room =
                            (box.maxWidth - lead - CuraDim.buttonGap) *
                            _metaShare;
                        showMeta = probe.width <= room;
                        probe.dispose();
                      }
                      return Row(
                        mainAxisSize: expand
                            ? MainAxisSize.max
                            : MainAxisSize.min,
                        mainAxisAlignment: start
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.center,
                        children: <Widget>[
                          if (busy) ...<Widget>[
                            SizedBox.square(
                              dimension: CuraDim.progressSize,
                              child: CircularProgressIndicator(
                                strokeWidth: CuraDim.progressStroke,
                                color: ink,
                              ),
                            ),
                            const SizedBox(width: CuraSpace.s2),
                          ] else if (icon != null && !start) ...<Widget>[
                            CuraIcon(icon!, color: ink),
                            const SizedBox(width: CuraSpace.s2),
                          ] else if (start && inlineStart) ...<Widget>[
                            CuraIcon(
                              CuraIcons.play,
                              color: ink,
                              size: CuraDim.inlineStartIcon,
                              filled: true,
                            ),
                            const SizedBox(width: CuraSpace.s2),
                          ] else if (start) ...<Widget>[
                            SizedBox.square(
                              dimension: CuraDim.startBox,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: c.lead,
                                  borderRadius: BorderRadius.circular(
                                    CuraRadius.tile,
                                  ),
                                ),
                                child: Center(
                                  child: CuraIcon(
                                    CuraIcons.play,
                                    color: c.onLead,
                                    filled: true,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: CuraDim.buttonGap),
                          ],
                          Flexible(
                            fit: start && !inlineStart
                                ? FlexFit.tight
                                : FlexFit.loose,
                            // Mit Meta bekommt der Name mehr Platz (3 : 2), damit
                            // „Training eintragen“ neben „4 Übungen offen“ nicht
                            // schon bei 390 dp umbricht.
                            flex: showMeta ? 3 : 1,
                            child: Text(
                              label,
                              textAlign: start && !inlineStart
                                  ? TextAlign.start
                                  : TextAlign.center,
                              style: t.button.copyWith(color: ink),
                            ),
                          ),
                          if (showMeta) ...<Widget>[
                            const SizedBox(width: CuraDim.buttonGap),
                            Flexible(
                              flex: 2,
                              child: Text(
                                meta!,
                                textAlign: TextAlign.end,
                                style: t.secondary.copyWith(color: ink),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sekundärknopf: `raised`, Text `text1`, mindestens 48 dp.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.semanticLabel,
    this.semanticHint,
    this.expand = true,
    this.outlined = false,
    this.focusNode,
    this.autofocus = false,
    this.busy = false,
    this.busyStatus = S.busyStatusDefault,
    this.quietWhenDisabled = false,
    this.onDisabledActivate,
  });

  final String label;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;
  final CuraIconData? icon;
  final String? semanticLabel;

  /// Hinweis für den Screenreader (z. B. „Öffnet die Zusammenfassung“).
  final String? semanticHint;
  final bool expand;

  /// Deaktiviert ohne Rand (leiser als der aktive Knopf, der keinen trägt).
  /// Standard `false`: der deaktivierte Knopf behält den Rand `control`. Bei
  /// Hohem Kontrast bleibt der Rand immer.
  final bool quietWhenDisabled;

  /// Gesetzt: der gesperrte Knopf (`onPressed == null`) bleibt fokussierbar
  /// (Semantik „nicht verfügbar“) und ruft beim Aktivieren dies auf.
  final VoidCallback? onDisabledActivate;

  /// Fläche `card` mit Rand `control` (Bedienrand ≥ 3:1) statt `raised`, für
  /// den Knopf auf der Seitenfläche (Erratum §6: „Fertig für heute“ am
  /// Listenende).
  final bool outlined;

  /// Ein Vorgang läuft: Fortschrittskreis statt Symbol, der Knopf ist gesperrt
  /// und der Screenreader hört „[Label], [busyStatus]“ (Erratum E-3).
  final bool busy;
  final String busyStatus;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool enabled = onPressed != null;
    final bool dashed = !enabled && c.highContrast;
    final Color ink = enabled ? c.text1 : c.text3;
    return Semantics(
      liveRegion: busy ? true : null,
      child: CuraPressable(
        onPressed: busy ? null : onPressed,
        focusNode: focusNode,
        semanticHint: semanticHint,
        autofocus: autofocus,
        ringRadius: CuraRadius.control,
        focusableWhenDisabled: onDisabledActivate != null && !busy,
        onDisabledActivate: busy ? null : onDisabledActivate,
        semanticLabel: busy
            ? S.busyLabel(label, busyStatus)
            : (semanticLabel ?? label),
        builder: (BuildContext context, bool pressed) => PressScale(
          pressed: pressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: CuraSize.secondaryButton,
              minWidth: expand ? double.infinity : CuraSize.touchTarget,
            ),
            child: _HcDashed(
              dashed: dashed,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: outlined ? c.card : c.raised,
                  borderRadius: BorderRadius.circular(CuraRadius.control),
                  border:
                      !dashed &&
                          (outlined ||
                              c.highContrast ||
                              (!enabled && !quietWhenDisabled))
                      ? Border.all(
                          color: c.control,
                          width: CuraSize.controlBorder,
                        )
                      : null,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CuraDim.buttonPaddingH,
                    vertical: CuraSpace.s2,
                  ),
                  child: Row(
                    mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (busy) ...<Widget>[
                        SizedBox.square(
                          dimension: CuraDim.progressSize,
                          child: CircularProgressIndicator(
                            strokeWidth: CuraDim.progressStroke,
                            color: ink,
                          ),
                        ),
                        const SizedBox(width: CuraSpace.s2),
                      ] else if (icon != null) ...<Widget>[
                        CuraIcon(icon!, color: ink),
                        const SizedBox(width: CuraSpace.s2),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: t.button.copyWith(color: ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Textknopf („Heute nicht“, „Später“): ohne Fläche, Text `text2`, 48 dp.
class CuraTextButton extends StatelessWidget {
  const CuraTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
    this.icon,
    this.iconAtEnd = false,
    this.flushStart = false,
  });

  final String label;

  /// Der Text steht bündig am Anfang (ohne linken Innenabstand), z. B. unter
  /// einer Zeile, deren Text am selben Rand beginnt.
  final bool flushStart;

  /// `null` = nicht verfügbar (Text `text3`, für den Screenreader deaktiviert).
  final VoidCallback? onPressed;
  final String? semanticLabel;
  final FocusNode? focusNode;
  final bool autofocus;

  /// Pfeil vor dem Text („‹ Vorige“) bzw. mit [iconAtEnd] dahinter
  /// („Nächste ›“).
  final CuraIconData? icon;
  final bool iconAtEnd;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Color ink = onPressed == null ? c.text3 : c.text2;
    final Widget text = Flexible(
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: t.bodyStrong.copyWith(color: ink),
      ),
    );
    return CuraPressable(
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      ringRadius: CuraRadius.control,
      semanticLabel: semanticLabel ?? label,
      builder: (BuildContext context, bool pressed) => PressScale(
        pressed: pressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CuraSize.touchTarget,
            minWidth: CuraSize.touchTarget,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              flushStart ? 0 : CuraSpace.s3,
              CuraSpace.s2,
              CuraSpace.s3,
              CuraSpace.s2,
            ),
            child: Center(
              widthFactor: 1,
              child: icon == null
                  ? Text(
                      label,
                      textAlign: TextAlign.center,
                      style: t.bodyStrong.copyWith(color: ink),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (!iconAtEnd) ...<Widget>[
                          CuraIcon(icon!, color: ink),
                          const SizedBox(width: CuraSpace.s1),
                        ],
                        text,
                        if (iconAtEnd) ...<Widget>[
                          const SizedBox(width: CuraSpace.s1),
                          CuraIcon(icon!, color: ink),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Deaktiviert im Hohen Kontrast: gestrichelter Rand (die Textfarbe allein
/// trägt dort keinen Unterschied, `text3` ist `text1`).
class _HcDashed extends StatelessWidget {
  const _HcDashed({required this.dashed, required this.child});

  final bool dashed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!dashed) return child;
    return DashedBorder(
      color: CuraColors.of(context).control,
      radius: CuraRadius.control,
      child: child,
    );
  }
}
