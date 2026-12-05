// `CuraTextField` (Design-Brief v3 3.1, 3.3, 4; E-V3-6): die eine Eingabe der App
// (Onboarding, „Deine Daten“, Dialog „Eigene Übung“; `InputField` ist ein
// dünner Aufruf davon). Fläche `card`, Rand `control` 2 dp (im Fokus 3 dp
// `text1`), Radius 10, mindestens 56 dp hoch, Label darüber (`secondary`,
// `text2`), Eingabe `body` (Regular 400), 16 dp Innenabstand oben und unten.
// Die Tastatur öffnet sich erst beim Antippen (kein Autofokus ohne
// `autofocus`).
import 'package:flutter/material.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_roles.dart';
import '../../theme/cura_typography.dart';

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
  });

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

  @override
  Widget build(BuildContext context) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography type = CuraTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: Text(
            widget.label,
            style: type.secondary.copyWith(color: colors.text2),
          ),
        ),
        const SizedBox(height: CuraComponent.fieldGap),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(CuraComponent.fieldRadius),
            border: Border.all(
              color: _focused ? colors.text1 : colors.control,
              width: _focused
                  ? CuraDim.choiceBorderSelected
                  : CuraDim.choiceBorder,
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CuraSize.textFieldHeight,
            ),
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
                style: type.body.copyWith(color: colors.text1),
                cursorColor: colors.text1,
                decoration: InputDecoration(
                  hintText: widget.hintText,
                  hintStyle: type.body.copyWith(color: colors.text2),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: CuraSpace.s4,
                    vertical: CuraSpace.s4,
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
