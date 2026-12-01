// `CuraTextField` (Brief 5.9): 56 dp hohes Eingabefeld, Rand `border-control`,
// Fokus `accent-hi` 2 dp, Label oberhalb (`secondary`, `text-2`), Eingabe
// `body`. Füllung wie Glas (Hoher Kontrast: opak, Rand `-hc`). **Eine**
// Implementierung für Onboarding und Sheet (Regel 6). Die Tastatur öffnet
// sich erst beim Antippen (kein Autofokus ohne `autofocus`).
import 'package:flutter/material.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_roles.dart';
import '../../theme/cura_typography.dart';
import 'glass_card.dart';
import 'world_label_chip.dart';

class CuraTextField extends StatefulWidget {
  const CuraTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.sentences,
    this.autofocus = false,
    this.enabled = true,
    this.autofillHints,
    this.labelOnWorld = false,
  });

  /// Das Feld steht direkt auf der Welt (Onboarding): das Label sitzt dann auf
  /// einem Label-Chip statt als freier Text (V2-5, Brief v2 3.5).
  final bool labelOnWorld;

  /// Label oberhalb des Feldes (und Screenreader-Label).
  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final bool autofocus;
  final bool enabled;
  final Iterable<String>? autofillHints;

  @override
  State<CuraTextField> createState() => _CuraTextFieldState();
}

class _CuraTextFieldState extends State<CuraTextField> {
  FocusNode? _ownNode;
  bool _focused = false;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
    _focused = _node.hasFocus;
  }

  @override
  void didUpdateWidget(CuraTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownNode)?.removeListener(_onFocus);
      _node.addListener(_onFocus);
      _focused = _node.hasFocus;
    }
  }

  @override
  void dispose() {
    _node.removeListener(_onFocus);
    _ownNode?.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (_focused != _node.hasFocus && mounted) {
      setState(() => _focused = _node.hasFocus);
    }
  }

  /// Innenabstand = größere Randbreite (gewählt 3 dp), damit die Höhe 56 dp
  /// bleibt.
  static const double _borderPad = CuraSize.selectedBorder;
  static const double _innerMinHeight =
      CuraSize.textFieldHeight - _borderPad - _borderPad;

  @override
  Widget build(BuildContext context) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography type = CuraTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: widget.labelOnWorld
              ? WorldLabelChip(widget.label)
              : Text(
                  widget.label,
                  style: type.secondary.copyWith(color: colors.text2),
                ),
        ),
        const SizedBox(height: CuraComponent.fieldGap),
        GlassCard(
          // Der Innenabstand gleicht die Randbreite aus: Das Feld (und sein
          // Semantik-Knoten) liegt innerhalb des Rands. Sonst zählt die
          // Kontrastmessung der Leitlinie den Rand als zweithäufigste Farbe
          // und meldet für den Text das Paar Fläche/Rand (V3-7).
          padding: const EdgeInsets.all(_borderPad),
          radius: CuraComponent.fieldRadius,
          lightEdge: false,
          borderColor: _focused ? colors.accentText : colors.controlBorder,
          borderWidth: _focused
              ? CuraSize.selectedBorder
              : CuraSize.controlBorder,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _innerMinHeight),
            child: Semantics(
              label: widget.label,
              textField: true,
              child: TextField(
                controller: widget.controller,
                focusNode: _node,
                autofocus: widget.autofocus,
                enabled: widget.enabled,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                textInputAction: widget.textInputAction,
                keyboardType: widget.keyboardType,
                textCapitalization: widget.textCapitalization,
                autofillHints: widget.autofillHints,
                style: type.bodyStrong.copyWith(color: colors.text1),
                cursorColor: colors.accentText,
                decoration: InputDecoration(
                  hintText: widget.hintText,
                  hintStyle: type.body.copyWith(color: colors.text2),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: CuraSize.cardPadding,
                    vertical: CuraSpace.s3,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
