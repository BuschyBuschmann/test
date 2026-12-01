// `InputField` und `DateField` (Design-Brief v3 3.1, 3.3, 4): Eingaben auf
// `card` mit Rand 2 dp `control` (gewählt bzw. im Fokus 3 dp `text1`), Radius
// 10, mindestens 56 dp hoch, Label darüber (`secondary`, `text2`). Eine
// Implementierung für Onboarding und „Deine Daten“. Die Tastatur öffnet sich
// erst beim Antippen. `DateField` ist die Zeile, die die Datumsauswahl öffnet
// (Kalender-Symbol, Wert oder Platzhalter).
import 'package:flutter/material.dart'
    show TextField, InputDecoration, InputBorder;
import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';

class InputField extends StatefulWidget {
  const InputField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.sentences,
    this.autofillHints,
  });

  /// Label oberhalb des Feldes (und Screenreader-Label).
  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;

  @override
  State<InputField> createState() => _InputFieldState();
}

class _InputFieldState extends State<InputField> {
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
  void didUpdateWidget(InputField oldWidget) {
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
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: Text(
            widget.label,
            style: t.secondary.copyWith(color: c.text2),
          ),
        ),
        const SizedBox(height: CuraSpace.s2),
        DecoratedBox(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(CuraRadius.control),
            border: Border.all(
              color: _focused ? c.text1 : c.control,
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
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                textInputAction: widget.textInputAction,
                textCapitalization: widget.textCapitalization,
                autofillHints: widget.autofillHints,
                style: t.body.copyWith(color: c.text1),
                cursorColor: c.text1,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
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

class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.onPressed,
    this.valueText,
    this.placeholder = S.datePlaceholder,
    this.focusNode,
  });

  /// Gewähltes Datum, z. B. „3. September 2026“; `null` = noch keines.
  final String? valueText;
  final String placeholder;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String text = valueText ?? placeholder;
    return CuraPressable(
      onPressed: onPressed,
      semanticLabel: text,
      focusNode: focusNode,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: pressed ? c.raised : c.card,
            borderRadius: BorderRadius.circular(CuraRadius.control),
            border: Border.all(color: c.control, width: CuraDim.choiceBorder),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CuraSize.textFieldHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CuraSpace.s4,
                vertical: CuraSpace.s3,
              ),
              child: Row(
                children: <Widget>[
                  CuraIcon(CuraIcons.calendar, color: c.text2),
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(
                    child: Text(
                      text,
                      style: t.bodyStrong.copyWith(
                        color: valueText == null ? c.text2 : c.text1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
