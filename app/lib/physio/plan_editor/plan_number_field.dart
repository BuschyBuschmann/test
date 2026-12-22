// Zahlenfeld des Plan-Editors (Ergänzung 6, 9.3): 48 dp hohe Eingabe mit
// Einheit im Label, nur Ziffern (Gewicht: Dezimalkomma, höchstens zwei
// Nachkommastellen), leer = nicht vorgegeben. Unter dem Feld steht ein Fehler
// mit Symbol und Wort (`FieldHint`), nie nur ein roter Rand.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';

/// Eine Zahl in einem Feld mit höchstens neun Ziffern.
const int kPlanMaxDigits = 9;

final List<TextInputFormatter> _digits = <TextInputFormatter>[
  FilteringTextInputFormatter.digitsOnly,
  LengthLimitingTextInputFormatter(kPlanMaxDigits),
];

final RegExp _weightShape = RegExp(r'^\d{0,4}([.,]\d{0,2})?$');

final List<TextInputFormatter> _weight = <TextInputFormatter>[
  TextInputFormatter.withFunction(
    (TextEditingValue old, TextEditingValue next) =>
        _weightShape.hasMatch(next.text) ? next : old,
  ),
];

/// Ganzzahl aus dem Feld; leer = `null` („nicht vorgegeben“).
int? parsePlanInt(String text) {
  final String t = text.trim();
  return t.isEmpty ? null : int.tryParse(t);
}

/// Gewicht aus dem Feld (Komma oder Punkt); leer oder nur ein Komma = `null`.
double? parsePlanWeight(String text) {
  final String t = text.trim().replaceAll(',', '.');
  return t.isEmpty ? null : double.tryParse(t);
}

class PlanNumberField extends StatelessWidget {
  const PlanNumberField({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.readOnly = false,
    this.decimal = false,
    this.issueText,
    this.textInputAction = TextInputAction.next,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final bool readOnly;

  /// Gewicht: Dezimalkomma.
  final bool decimal;
  final String? issueText;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      CuraTextField(
        label: label,
        controller: controller,
        focusNode: focusNode,
        readOnly: readOnly,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        textInputAction: textInputAction,
        inputFormatters: decimal ? _weight : _digits,
        onChanged: onChanged,
      ),
      if (issueText != null) FieldHint(text: issueText!),
    ],
  );
}
