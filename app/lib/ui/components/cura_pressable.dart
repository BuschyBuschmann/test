// Gemeinsame Bedienbasis der antippbaren Bausteine: Tipp, Pressed-Zustand,
// Tastaturfokus mit `FocusRing`, Enter/Leertaste (`ActivateIntent`),
// Semantik als Schaltfläche. Keine Material-Überlagerungen (Pressed ist eine
// Füllung des Bausteins, Brief 5).
import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../theme/cura_metrics.dart';
import 'focus_ring.dart';

class CuraPressable extends StatefulWidget {
  const CuraPressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.semanticLabel,
    this.semanticHint,
    this.excludeChildSemantics,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
    this.ringRadius = CuraRadius.pill,
    this.enabled = true,
    this.selected,
    this.toggled,
    this.onAccessibilityFocus,
    this.role = SemanticsRole.none,
    this.customSemanticsActions,
    this.focusableWhenDisabled = false,
    this.onDisabledActivate,
  });

  /// `null` = nicht bedienbar (kein Fokus, kein Tipp).
  final VoidCallback? onPressed;

  /// Baut die sichtbare Fläche; `pressed` ist während des Tippens gesetzt.
  final Widget Function(BuildContext context, bool pressed) builder;

  /// Screenreader-Label. Ohne Angabe liefert der Inhalt (Text) das Label.
  final String? semanticLabel;

  /// Hinweis für den Screenreader („Doppeltippen zum Abhaken“); `null` = keiner.
  final String? semanticHint;

  /// Standard: Inhalt wird ausgeblendet, sobald [semanticLabel] gesetzt ist.
  final bool? excludeChildSemantics;

  /// Tooltip bei Langdruck/Hover; liest der Screenreader nicht zusätzlich vor.
  final String? tooltip;

  final FocusNode? focusNode;
  final bool autofocus;
  final double ringRadius;

  /// `false` = sichtbar, aber ohne Aktion (z. B. disabled).
  final bool enabled;

  /// Zustand „ausgewählt“ für den Screenreader (Tabs); `null` = nicht relevant.
  final bool? selected;

  /// Zustand „an/aus“ für den Screenreader (Schalter); `null` = kein Schalter.
  final bool? toggled;

  /// Der Screenreader-Fokus erreicht den Baustein (z. B. macht die Leiste
  /// sich dann aktiv, Brief 4.1).
  final VoidCallback? onAccessibilityFocus;

  /// Semantik-Rolle (Tab); sie gehört auf denselben Knoten wie Label und
  /// Zustand „ausgewählt“.
  final SemanticsRole role;

  /// Zusätzliche Aktionen für den Screenreader (z. B. „Nach oben“ an einer
  /// Zeile, die sich verschieben lässt).
  final Map<CustomSemanticsAction, VoidCallback>? customSemanticsActions;

  /// Ein gesperrter Baustein bleibt mit der Tastatur erreichbar (Fokus,
  /// Semantik „nicht verfügbar“), löst aber nichts aus außer
  /// [onDisabledActivate] (z. B. Ansage des Grundes). Standard `false`.
  final bool focusableWhenDisabled;

  /// Wird statt [onPressed] aufgerufen, wenn ein fokussierbarer, gesperrter
  /// Baustein aktiviert wird.
  final VoidCallback? onDisabledActivate;

  @override
  State<CuraPressable> createState() => _CuraPressableState();
}

class _CuraPressableState extends State<CuraPressable> {
  bool _pressed = false;
  bool _focusVisible = false;

  bool get _active => widget.enabled && widget.onPressed != null;

  bool get _focusable => _active || widget.focusableWhenDisabled;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(CuraPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusable && (_pressed || _focusVisible)) {
      _pressed = false;
      _focusVisible = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? label = widget.semanticLabel;
    // Semantik innen: Fokus und Tipp (außen) verschmelzen mit diesem Knoten.
    Widget core = FocusRing(
      focused: _focusVisible && _focusable,
      radius: widget.ringRadius,
      child: Semantics(
        role: widget.role,
        button: true,
        enabled: _active,
        focusable: widget.focusableWhenDisabled ? _focusable : null,
        selected: widget.selected,
        toggled: widget.toggled,
        onDidGainAccessibilityFocus: widget.onAccessibilityFocus,
        customSemanticsActions: widget.customSemanticsActions,
        label: label,
        hint: widget.semanticHint,
        excludeSemantics: widget.excludeChildSemantics ?? label != null,
        child: widget.builder(context, _pressed && _active),
      ),
    );
    core = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _active ? (TapDownDetails _) => _setPressed(true) : null,
      onTapUp: _active ? (TapUpDetails _) => _setPressed(false) : null,
      onTapCancel: _active ? () => _setPressed(false) : null,
      onTap: _active ? widget.onPressed : widget.onDisabledActivate,
      child: core,
    );
    core = FocusableActionDetector(
      enabled: _focusable,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor: _focusable ? SystemMouseCursors.click : MouseCursor.defer,
      onShowFocusHighlight: (bool v) {
        if (_focusVisible != v && mounted) setState(() => _focusVisible = v);
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (ActivateIntent _) {
            if (_active) {
              widget.onPressed?.call();
            } else {
              widget.onDisabledActivate?.call();
            }
            return null;
          },
        ),
      },
      child: core,
    );
    final String? tooltip = widget.tooltip;
    if (tooltip != null) {
      core = Tooltip(message: tooltip, excludeFromSemantics: true, child: core);
    }
    // Eigener Knoten: Fokus, Tipp und Schaltflächen-Semantik verschmelzen in
    // ihm und nicht in den Knoten eines Vorfahren (UI-V3-69).
    return Semantics(container: true, child: core);
  }
}
