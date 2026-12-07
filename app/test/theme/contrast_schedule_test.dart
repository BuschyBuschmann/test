// Echter Kontrast der Text- und Grund-Paarungen des Spielplans (V3-5, Brief
// 3.1, 3.6, 4, 7.5; UI-V3-2, UI-V3-7, UI-V3-35): Jede Paarung aus den Tokens
// in allen vier Varianten (hell, dunkel, Hoher Kontrast hell/dunkel). Text
// ≥ 4,5:1, Symbole und Bedienränder ≥ 3:1. Das ergänzt die Matrix, die dünnen
// Text als Messartefakt behandelt (`isKnownThinTextArtifact`), um die
// Token-Rechnung.
import 'dart:ui';

import 'package:curaone/theme/contrast.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:flutter_test/flutter_test.dart';

class _Pair {
  const _Pair(this.name, this.fg, this.bg, this.min);

  final String name;
  final Color fg;
  final Color bg;
  final double min;
}

Color _rewardField(CuraColors c) => c.isDark ? c.raised : c.ink;

/// Chip auf der Tafel: Fläche der Tafel getönt (`InfoChipTone.board`).
Color _chipFill(CuraColors c) =>
    c.isDark ? c.raised : compose(c.onLead.withValues(alpha: 0.14), c.lead);

List<_Pair> _pairs(CuraColors c) => <_Pair>[
  // Tafel (Titel, Phasenzeile, Tag, Phasenlabel, Finale-Zeile).
  _Pair('Titel/board', c.isDark ? c.text1 : c.onLead, c.board, 4.5),
  _Pair('boardText2/board', c.boardText2, c.board, 4.5),
  _Pair('boardNum (Saisonfeld)/board', c.boardNum, c.board, 3),
  _Pair(
    'Saisonfeld leer/board (Unterscheidung)',
    c.isDark ? c.raised : c.leadStrong,
    c.board,
    1.05,
  ),
  _Pair(
    'boardNum/Saisonfeld leer',
    c.boardNum,
    c.isDark ? c.raised : c.leadStrong,
    3,
  ),
  _Pair('Chip-Text/Chip', c.isDark ? c.text1 : c.onLead, _chipFill(c), 4.5),
  _Pair('Flamme/Chip', c.isDark ? c.reward : c.onLead, _chipFill(c), 3),
  // Tabelle auf `card`, `page` und `raised` (aktuelle Woche).
  _Pair('text1/card', c.text1, c.card, 4.5),
  _Pair('text2/card (gedämpft, Status)', c.text2, c.card, 4.5),
  _Pair('text1/raised (aktuelle Woche)', c.text1, c.raised, 4.5),
  _Pair('text2/raised', c.text2, c.raised, 4.5),
  _Pair('text2/page (Spaltenköpfe, Ausblick)', c.text2, c.page, 4.5),
  _Pair('control/card (offenes Kästchen)', c.control, c.card, 3),
  _Pair(
    'control/raised (offenes Kästchen, aktuelle Woche)',
    c.control,
    c.raised,
    3,
  ),
  _Pair('control/page (Ausblick)', c.control, c.page, 3),
  // Kästchen und Pokalfelder.
  _Pair('onInk/ink (Haken)', c.onInk, c.ink, 4.5),
  _Pair('reward/Belohnungsfeld (Stern, Pokal)', c.reward, _rewardField(c), 3),
  _Pair('onLead/lead (Start-Dreieck)', c.onLead, c.lead, 4.5),
  _Pair('Ring text1/raised (heute)', c.text1, c.raised, 3),
  _Pair('Ring text1/card (heute)', c.text1, c.card, 3),
  // Das heutige Kästchen trägt seine Grenze im Ring (`text1`, oben geprüft),
  // nicht in der Füllung `lead`: `lead` gegen die dunklen Gründe hat nur
  // 2,0 bis 2,3:1 (Brief 3.1 nennt für die Fläche keinen Wert).
  _Pair('text2/card (ausgelassen ↷)', c.text2, c.card, 3),
  // Ausgelassen und teilweise (F2-4b1-7; E-V3-7 3.6, UI-V3-95, UI-V3-96):
  // gestrichelter Rand der Kästchen und der Phasenzeile, ↷, Wort und Titel.
  _Pair('control/card (Rand ausgelassen, gestrichelt)', c.control, c.card, 3),
  _Pair(
    'control/raised (Rand ausgelassen, aktuelle Woche)',
    c.control,
    c.raised,
    3,
  ),
  _Pair('text2/card (↷ im ausgelassenen Kästchen)', c.text2, c.card, 3),
  _Pair('text2/raised (↷ im ausgelassenen Kästchen)', c.text2, c.raised, 3),
  _Pair('text2/card (Wort ausgelassen/teilweise)', c.text2, c.card, 4.5),
  _Pair('text2/raised (Wort ausgelassen/teilweise)', c.text2, c.raised, 4.5),
  _Pair('text2/card (Titel früherer Phase, Abschluss)', c.text2, c.card, 4.5),
  // Finale-Karte.
  _Pair('onLead/lead (Titel)', c.onLead, c.lead, 4.5),
  _Pair('onLead2/lead (Untertitel, Woche)', c.onLead2, c.lead, 4.5),
  _Pair('lead/onLead (Fahne im Symbolfeld)', c.lead, c.onLead, 4.5),
  _Pair('reward/Belohnungsfeld auf lead', c.reward, _rewardField(c), 3),
  // Hinweis in Blasenform.
  _Pair('text1/card (Blase)', c.text1, c.card, 4.5),
  _Pair('text2/card (X der Blase)', c.text2, c.card, 3),
];

void main() {
  final Map<String, CuraColors> variants = <String, CuraColors>{
    'hell': CuraColors.light,
    'dunkel': CuraColors.dark,
    'Hoher Kontrast hell': CuraColors.lightHighContrast,
    'Hoher Kontrast dunkel': CuraColors.darkHighContrast,
  };
  for (final MapEntry<String, CuraColors> v in variants.entries) {
    test('Spielplan, ${v.key}: alle Text- und Grundpaare', () {
      final List<String> failed = <String>[];
      for (final _Pair p in _pairs(v.value)) {
        final double r = contrastOver(p.fg, p.bg);
        if (r < p.min) {
          failed.add('${p.name}: ${r.toStringAsFixed(2)} < ${p.min}');
        }
      }
      expect(failed, isEmpty);
    });
  }
}
