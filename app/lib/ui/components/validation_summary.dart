// `ValidationSummary` (Ergänzung 6, 9.5): die Fehlerkarte des Plan-Editors
// nach „Speichern“. `NoticeCard error` mit dem Titel „Der Plan lässt sich noch
// nicht speichern“ und darunter je Fehler eine Zeile als Knopf (48 dp, Pfeil
// rechts, Fokusring) mit Ort und Feld („Phase 2, Titel: fehlt“); ein Tipp
// springt zum Feld. Der Besitzer legt den Fokus beim Erscheinen auf die Karte
// ([focusNode]).
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';
import 'notice_card.dart';

class ValidationEntry {
  const ValidationEntry({required this.label, required this.onPressed});

  /// „Kniebeuge in Phase 1, Sätze: Zahl größer als 0“.
  final String label;
  final VoidCallback onPressed;
}

class ValidationSummary extends StatelessWidget {
  const ValidationSummary({
    super.key,
    required this.title,
    required this.entries,
    this.focusNode,
  });

  final String title;
  final List<ValidationEntry> entries;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: focusNode,
      child: NoticeCard(
        kind: NoticeKind.error,
        title: title,
        message: '',
        action: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < entries.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: CuraSpace.s2),
              _EntryRow(entry: entries[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});

  final ValidationEntry entry;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraPressable(
      onPressed: entry.onPressed,
      ringRadius: CuraRadius.control,
      semanticLabel: entry.label,
      builder: (BuildContext context, bool pressed) => DecoratedBox(
        // Fläche `raised`: als Knopf erkennbar, ruhiger als die Aktion.
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(CuraRadius.control),
          border: pressed || c.highContrast
              ? Border.all(color: c.control, width: CuraSize.controlBorder)
              : null,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CuraSpace.s3,
              vertical: CuraSpace.s2,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    entry.label,
                    style: t.bodyStrong.copyWith(color: c.text1),
                  ),
                ),
                const SizedBox(width: CuraSpace.s2),
                CuraIcon(CuraIcons.chevronRight, color: c.text2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
