// `InputField` und `DateField` (Design-Brief v3 3.1, 3.3, 4): `InputField` ist
// der Aufruf von `CuraTextField` für Onboarding und „Deine Daten“ (eine
// Optik, E-V3-6). `DateField` ist die Zeile, die die Datumsauswahl öffnet
// (Kalender-Symbol, Wert oder Platzhalter).
import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';
import 'cura_text_field.dart';

class InputField extends StatelessWidget {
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
  Widget build(BuildContext context) => CuraTextField(
    label: label,
    controller: controller,
    focusNode: focusNode,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    textInputAction: textInputAction,
    textCapitalization: textCapitalization,
    autofillHints: autofillHints,
  );
}

class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.onPressed,
    this.valueText,
    this.placeholder = S.datePlaceholder,
    this.focusNode,
    this.icon,
    this.semanticLabel,
  });

  /// Gewähltes Datum, z. B. „3. September 2026“; `null` = noch keines.
  final String? valueText;
  final String placeholder;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;

  /// Symbol vorn; `null` = Kalender (Uhrzeit-Feld: Uhr).
  final CuraIconData? icon;

  /// Label für den Screenreader; `null` = der angezeigte Text. Felder mit
  /// eigener Beschriftung (Termin: „Datum, Mi, 14. Okt.“) setzen es.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String text = valueText ?? placeholder;
    return CuraPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel ?? text,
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
                  CuraIcon(icon ?? CuraIcons.calendar, color: c.text2),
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
