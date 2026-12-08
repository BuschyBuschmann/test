// Echter Kontrast der neuen Text- und Grund-Paarungen von Heute (V3-7, Brief
// 3.1, 3.6, 4, 6, 7.2, 7.3; UI-V3-2, UI-V3-6, UI-V3-7, UI-V3-26): jede Paarung
// aus den Tokens in allen vier Varianten (hell, dunkel, Hoher Kontrast hell und
// dunkel). Text ≥ 4,5:1, Symbole und Bedienränder ≥ 3:1. Das ergänzt die
// Matrix, die dünnen Text als Messartefakt behandelt (`isKnownThinTextArtifact`,
// unverändert), um die Token-Rechnung.
//
// Hinweis (V3-5-Befund): `lead` trägt im dunklen Thema keinen Text in `leadText`
// (2,0 bis 2,3:1; `lead` dunkel ist seit Korrekturrunde 3 `#5C6E22`, 3,0:1 als Fläche, als Text weiter unter 4,5:1). Auf der Übungskarte steht Text in `onLead`/`onLead2`, Kupfer
// nur auf `ink`/`raised`.
import 'dart:ui';

import 'package:curaone/theme/contrast.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/ui/path/schedule/day_box.dart' show rewardFieldOf;
import 'package:flutter_test/flutter_test.dart';

class _Pair {
  const _Pair(this.name, this.fg, this.bg, this.min);

  final String name;
  final Color fg;
  final Color bg;
  final double min;
}

List<_Pair> _pairs(CuraColors c) => <_Pair>[
  // Anzeigetafel (Heute A): Titel, Untertitel, Zellen, Wörter in der Zelle.
  _Pair('Titel/board', c.isDark ? c.text1 : c.onLead, c.board, 4.5),
  _Pair('Untertitel boardText2/board', c.boardText2, c.board, 4.5),
  _Pair('Zahl boardNum/board', c.boardNum, c.board, 4.5),
  _Pair('„geschafft“/„diese Woche“ boardNum/board', c.boardNum, c.board, 4.5),
  _Pair('Segment gefüllt boardNum/board', c.boardNum, c.board, 3),
  _Pair('Segment heute (Rahmen) boardNum/board', c.boardNum, c.board, 3),
  _Pair('Stern unter dem Segment boardText2/board', c.boardText2, c.board, 3),
  // Kupferstern der Zelle „geschafft“ auf `ink` bzw. `raised` (UI-V3-6).
  _Pair('Kupferstern/Belohnungsfeld', c.reward, rewardFieldOf(c), 3),
  // Übungskarte (Heute D): Text auf `lead` ≥ 4,5:1 (UI-V3-26).
  _Pair('Name onLead/lead', c.onLead, c.lead, 4.5),
  _Pair('Meta und Zeile onLead2/lead', c.onLead2, c.lead, 4.5),
  _Pair('Segment gefüllt onLead/lead', c.onLead, c.lead, 3),
  _Pair('Symbol (Stern, Pokal, Fahne) onLead/lead', c.onLead, c.lead, 3),
  _Pair('Startknopf onInk/ink', c.onInk, c.ink, 4.5),
  _Pair('Start-Dreieck onLead/lead', c.onLead, c.lead, 3),
  // Übungszeile, Abschnitte, Zeitwahl, Termine auf `card` bzw. `page`.
  _Pair('Name text1/card', c.text1, c.card, 4.5),
  _Pair('Name erledigt/Meta text2/card', c.text2, c.card, 4.5),
  _Pair('Chevron text2/card', c.text2, c.card, 3),
  _Pair('Balken „als Nächstes“ leadText/card', c.leadText, c.card, 3),
  _Pair('Abschnittstitel text1/page', c.text1, c.page, 4.5),
  _Pair('Zähler und „Heute keine Termine“ text2/page', c.text2, c.page, 4.5),
  _Pair('Zeitfeld gewählt onInk/ink', c.onInk, c.ink, 4.5),
  _Pair('Zeitfeld offen text1/card', c.text1, c.card, 4.5),
  _Pair('Zeitfeld gewählt ink/page (Unterscheidung)', c.ink, c.page, 3),
  // Feste Leiste und „Heute erledigt“.
  _Pair('„Heute erledigt“ text1/page', c.text1, c.page, 4.5),
  _Pair('Haken leadText/page', c.leadText, c.page, 3),
  // Streak-Chip von Heute D (Flamme: `leadText` hell, `reward` dunkel auf
  // `raised`), Zahl text1.
  _Pair('Chip-Zahl text1/raised', c.text1, c.raised, 4.5),
  _Pair('Flamme auf Chip', c.isDark ? c.reward : c.leadText, c.raised, 3),
  // Training-Sheet: gesperrte Modi und Detail-Sheet.
  _Pair('Modus Titel text1/raised', c.text1, c.raised, 4.5),
  _Pair('Modus „Folgt“ text2/raised', c.text2, c.raised, 4.5),
  _Pair('Sheet-Text text1/card', c.text1, c.card, 4.5),
  // Abhakfeld (`DayBox`, B2-4) auf `card`: Rand, gefüllte Fläche, Haken.
  _Pair('Abhakfeld Rand control/card', c.control, c.card, 3),
  _Pair('Abhakfeld gefüllt ink/card', c.ink, c.card, 3),
  _Pair('Abhakfeld Haken onInk/ink', c.onInk, c.ink, 4.5),
  // Bedienränder (UI-V3-7): Rand der Zeitfelder im Hohen Kontrast.
  if (c.highContrast) _Pair('Rand control/card', c.control, c.card, 3),
];

void main() {
  final Map<String, CuraColors> variants = <String, CuraColors>{
    'hell': CuraColors.light,
    'dunkel': CuraColors.dark,
    'hell, Hoher Kontrast': CuraColors.lightHighContrast,
    'dunkel, Hoher Kontrast': CuraColors.darkHighContrast,
  };

  group('Kontrast Heute (Tokens)', () {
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

  test('Der V3-5-Befund bleibt belegt: `lead` als Text auf dunklen Gründen '
      'liegt unter 4,5:1 (darum steht Heute dort nie so); als Fläche (Schalter '
      '„an“) trägt es seit Korrekturrunde 3 ≥ 3:1', () {
    final CuraColors d = CuraColors.dark;
    expect(contrastOver(d.lead, d.card), lessThan(4.5));
    expect(contrastOver(d.lead, d.page), lessThan(4.5));
    expect(contrastOver(d.lead, d.card), greaterThanOrEqualTo(3));
  });

  test(
    'Kupfer steht nur auf ink (hell) bzw. raised (dunkel), nie auf Weiß',
    () {
      for (final CuraColors c in variants.values) {
        expect(rewardFieldOf(c), c.isDark ? c.raised : c.ink);
      }
    },
  );
}
