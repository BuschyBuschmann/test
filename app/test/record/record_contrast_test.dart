// Echter Kontrast der Paarungen der Akte (F2-4b3 B3-4; B3-A7, B3-A13; Design-
// Brief v3 3.1, 3.6, 4, 7.12; UI-V3-2, UI-V3-7): jede Paarung aus den Tokens in
// allen vier Varianten (hell, dunkel, Hoher Kontrast hell und dunkel). Text
// ≥ 4,5:1, Symbole und Bedienränder ≥ 3:1. Das ergänzt die Matrix (B3-5) um die
// Token-Rechnung (Vorbild `today_contrast_test.dart`).
import 'dart:ui';

import 'package:curaone/theme/contrast.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/ui/components/appointment_row.dart';
import 'package:flutter_test/flutter_test.dart';

class _Pair {
  const _Pair(this.name, this.fg, this.bg, this.min);

  final String name;
  final Color fg;
  final Color bg;
  final double min;
}

List<_Pair> _pairs(CuraColors c) => <_Pair>[
  // Karten der Akte auf `card`: Überschriften, Zeilentexte, Leerhinweise.
  _Pair('Kartenüberschrift text1/card', c.text1, c.card, 4.5),
  _Pair('Titel und Notiz text1/card', c.text1, c.card, 4.5),
  _Pair('Meta, Ort, Kontakt text2/card', c.text2, c.card, 4.5),
  _Pair('Leerhinweis text2/card', c.text2, c.card, 4.5),
  _Pair('Gruppenüberschrift text1/card', c.text1, c.card, 4.5),
  // Herkunft: Schloss (Symbol) und Text „Von deinem Physio, nur lesen“.
  _Pair('Schloss text2/card', c.text2, c.card, 3),
  _Pair('Herkunft „Von dir“ text2/card', c.text2, c.card, 4.5),
  // Plan-Überblick: ▶ und „aktuell“.
  _Pair('Symbol ▶ leadText/card', c.leadText, c.card, 3),
  _Pair('„aktuell“ text1/card', c.text1, c.card, 4.5),
  // Termin-Symbole: Physio (Kategoriefarbe) und eigener Termin.
  _Pair(
    'Symbol Physio catPhysio/card',
    AppointmentRow.colorFor(c, AppointmentKind.physio),
    c.card,
    3,
  ),
  _Pair(
    'Symbol eigener Termin leadText/card',
    AppointmentRow.colorFor(c, AppointmentKind.exercise),
    c.card,
    3,
  ),
  _Pair('Symbol Krankengeschichte text2/card', c.text2, c.card, 3),
  _Pair('Bearbeiten-Symbol text1/card', c.text1, c.card, 3),
  // `StatusChip` `waiting`: Text und Symbol `text2` auf `card`, Rand `control`.
  _Pair('Chip waiting Text text2/card', c.text2, c.card, 4.5),
  _Pair('Chip waiting Rand control/card', c.control, c.card, 3),
  // `StatusChip` `sending`: neutral, `text1` auf `raised`.
  _Pair('Chip sending Text text1/raised', c.text1, c.raised, 4.5),
  // Avatar der Behandler: Initialen `text1` auf `raised`, im Hohen Kontrast mit
  // Rand `control`.
  _Pair('Avatar-Initialen text1/raised', c.text1, c.raised, 4.5),
  if (c.highContrast) _Pair('Avatar Rand control/card', c.control, c.card, 3),
  // Hinweise: `StaleNotice`, `PlanPendingCard`, Fehlerkarte (`NoticeCard`).
  _Pair('Hinweistext text1/card', c.text1, c.card, 4.5),
  _Pair('Hinweis-Symbol text1/raised', c.text1, c.raised, 3),
  _Pair('Fehler-Symbol error/raised', c.error, c.raised, 3),
  _Pair('Fehler-Rand error/page', c.error, c.page, 3),
  // Knöpfe: „Termin hinzufügen“ (sekundär) und „Speichern“ (primär).
  _Pair('Sekundärknopf text1/raised', c.text1, c.raised, 4.5),
  _Pair('Primärknopf onInk/ink', c.onInk, c.ink, 4.5),
  // Snackbar „Termin gespeichert“.
  _Pair('Snackbar text1/card', c.text1, c.card, 4.5),
  // Bedienränder im Hohen Kontrast.
  if (c.highContrast) _Pair('Rand control/card', c.control, c.card, 3),
];

void main() {
  final Map<String, CuraColors> variants = <String, CuraColors>{
    'hell': CuraColors.light,
    'dunkel': CuraColors.dark,
    'hell, Hoher Kontrast': CuraColors.lightHighContrast,
    'dunkel, Hoher Kontrast': CuraColors.darkHighContrast,
  };

  group('Kontrast Akte (Tokens)', () {
    for (final MapEntry<String, CuraColors> v in variants.entries) {
      for (final _Pair p in _pairs(v.value)) {
        test('${v.key}: ${p.name} ≥ ${p.min}', () {
          final double r = contrastOver(p.fg, p.bg);
          expect(
            r,
            greaterThanOrEqualTo(p.min),
            reason: '${p.name} (${v.key}): $r',
          );
        });
      }
    }
  });
}
