// `CodeField` (Ergänzung 2, 1.3, in der Optik von Brief v3 4): Eingabefeld für
// den Einladungscode `XXXXX-XXXXX`. Höhe 68 dp, Rand 3 dp `control` (Fehler:
// `error`; der Fehlertext steht in einem `NoticeCard error` unter dem Feld,
// nie nur der Rand), Text Condensed 28 mit 2 dp Buchstabenabstand, die Schrift
// skaliert nur bis 130 %. Label „Dein Code“ **über** dem Feld. Die Eingabe
// toleriert Klein- und Großschreibung, Leerzeichen und Bindestriche, setzt den
// Bindestrich nach dem fünften Zeichen selbst und kürzt auf zehn Zeichen
// (`formatInviteCodeInput`); Autokorrektur und Vorschläge sind aus.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../logic/invite_code.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_roles.dart';
import '../../theme/cura_typography.dart';

/// Formatiert jede Eingabe als Code (Einfügen eingeschlossen).
class InviteCodeFormatter extends TextInputFormatter {
  const InviteCodeFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String formatted = formatInviteCodeInput(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class CodeField extends StatefulWidget {
  const CodeField({
    super.key,
    required this.label,
    required this.controller,
    this.focusNode,
    this.hasError = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode? focusNode;

  /// Rand in `error` (der Text steht daneben im Fehlerblock).
  final bool hasError;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  FocusNode? _ownNode;
  bool _focused = false;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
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
    final Color edge = widget.hasError
        ? c.error
        : (_focused ? c.text1 : c.control);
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
        const SizedBox(height: CuraComponent.fieldGap),
        DecoratedBox(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(CuraComponent.fieldRadius),
            border: Border.all(
              color: edge,
              width: CuraDim.choiceBorderSelected,
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CuraSize.codeFieldHeight,
            ),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: CuraSize.codeFieldMaxTextScale),
              ),
              child: Semantics(
                label: widget.label,
                textField: true,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _node,
                  enabled: widget.enabled,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  inputFormatters: const <TextInputFormatter>[
                    InviteCodeFormatter(),
                  ],
                  style: t.codeField.copyWith(
                    color: c.text1,
                    letterSpacing: CuraSize.codeFieldLetterSpacing,
                  ),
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
        ),
      ],
    );
  }
}
