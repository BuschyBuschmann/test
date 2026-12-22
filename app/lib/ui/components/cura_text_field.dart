// `CuraTextField` (Design-Brief v3 3.1, 3.3, 4; E-V3-6): die eine Eingabe der App
// (Onboarding, „Deine Daten“, Dialog „Eigene Übung“; `InputField` ist ein
// dünner Aufruf davon). Fläche `card`, Rand `control` 2 dp (im Fokus 3 dp
// `text1`), Radius 10, mindestens 56 dp hoch, Label darüber (`secondary`,
// `text2`), Eingabe `body` (Regular 400), 16 dp Innenabstand oben und unten.
// Die Tastatur öffnet sich erst beim Antippen (kein Autofokus ohne
// `autofocus`).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show TextInputFormatter;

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
    this.startLines,
    this.growLines = 1,
    this.minHeight = CuraSize.textFieldHeight,
    this.obscureText = false,
    this.readOnly = false,
    this.showLabel = true,
    this.leading,
    this.trailing,
    this.inputFormatters,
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

  /// Mehrzeilig (Frage an meinen Physio): das Feld wächst von [startLines] bis
  /// [growLines] Zeilen und scrollt danach im Feld (Eingabe, kein Abschneiden
  /// von Text). Standard einzeilig.
  final int? startLines;
  final int? growLines;

  /// Mindesthöhe des Feldes (Standard 56 dp).
  final double minHeight;

  /// Verdeckte Eingabe (Passwort); Browser-Passwortmanager bleiben über
  /// [autofillHints] möglich.
  final bool obscureText;

  /// Inhalt bleibt sichtbar und fokussierbar, ist aber nicht änderbar
  /// (Anmeldung läuft).
  final bool readOnly;

  /// `false`: kein sichtbares Label über dem Feld (Suchfeld); das Label bleibt
  /// das Screenreader-Label.
  final bool showLabel;

  /// Symbol links im Feld (Suche) und Bedienelement rechts (Umschalter
  /// „Passwort anzeigen“, „Suche leeren“); jeweils selbst mit 48 dp Treffer.
  final Widget? leading;
  final Widget? trailing;

  /// Filter für Zahlenfelder (Plan-Editor: nur Ziffern, Dezimalkomma).
  final List<TextInputFormatter>? inputFormatters;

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
    final Widget input = Semantics(
      label: widget.label,
      textField: true,
      child: TextField(
        obscureText: widget.obscureText,
        readOnly: widget.readOnly,
        controller: widget.controller,
        focusNode: _node,
        autofocus: widget.autofocus,
        enabled: widget.enabled,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        minLines: widget.startLines,
        maxLines: widget.growLines,
        textInputAction: widget.textInputAction,
        keyboardType: widget.keyboardType,
        textCapitalization: widget.textCapitalization,
        autofillHints: widget.autofillHints,
        inputFormatters: widget.inputFormatters,
        style: type.body.copyWith(color: colors.text1),
        cursorColor: colors.text1,
        decoration: InputDecoration(
          // Kein schwebendes Label (das Label steht über dem Feld): so
          // läuft beim Fokuswechsel keine 167-ms-Animation des
          // Dekorators, auch nicht bei „Bewegung reduzieren“.
          floatingLabelBehavior: FloatingLabelBehavior.never,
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
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.showLabel) ...<Widget>[
          ExcludeSemantics(
            child: Text(
              widget.label,
              style: type.secondary.copyWith(color: colors.text2),
            ),
          ),
          const SizedBox(height: CuraComponent.fieldGap),
        ],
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
            constraints: BoxConstraints(minHeight: widget.minHeight),
            child: widget.leading == null && widget.trailing == null
                ? input
                : Row(
                    children: <Widget>[
                      if (widget.leading != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: CuraSpace.s4,
                          ),
                          child: widget.leading,
                        ),
                      Expanded(child: input),
                      if (widget.trailing != null) widget.trailing!,
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
