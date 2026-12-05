// Kontraste „Moos“ (Design-Brief v3 3.1, 3.6, 3.7 und Erratum E-V3-1): Alle
// Paare werden mit WCAG-2.x gerechnet. Jedes Paar prüft die Schwelle (Text
// ≥ 4,5:1, Bedienränder und Symbole ≥ 3:1) und den Wert, den der Brief nennt
// (±0,1; die Quelle rundet).
import 'dart:ui';

import 'package:curaone/logic/world_time.dart';
import 'package:curaone/theme/contrast.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/sky_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Paar: Name, Vordergrund, Grund, Mindestkontrast und der Wert aus dem
/// Brief (falls genannt).
class _Pair {
  const _Pair(this.name, this.fg, this.bg, this.min, [this.brief]);

  final String name;
  final Color fg;
  final Color bg;
  final double min;
  final double? brief;

  double get ratio => contrastOver(fg, bg);
}

void _check(List<_Pair> pairs) {
  for (final _Pair p in pairs) {
    expect(
      p.ratio,
      greaterThanOrEqualTo(p.min),
      reason: '${p.name}: ${p.ratio.toStringAsFixed(2)} < ${p.min}',
    );
    if (p.brief != null) {
      expect(
        p.ratio,
        closeTo(p.brief!, 0.1),
        reason:
            '${p.name}: ${p.ratio.toStringAsFixed(2)} statt ${p.brief} im '
            'Brief',
      );
    }
  }
}

void main() {
  const Color white = Color(0xFFFFFFFF);

  group('3.1 Moos hell', () {
    final CuraColors c = CuraColors.light;
    test('Text, Leitfarbe, Kupfer, Status, Kategorien', () {
      _check(<_Pair>[
        _Pair('text1/card', c.text1, c.card, 4.5, 18.1),
        _Pair('text2/card', c.text2, c.card, 4.5, 8.9),
        _Pair('text3/page', c.text3, c.page, 4.5, 5.3),
        _Pair('text3/raised', c.text3, c.raised, 4.5, 4.8),
        _Pair('onLead/lead', c.onLead, c.lead, 4.5, 7.6),
        _Pair('onLead2/lead', c.onLead2, c.lead, 4.5, 6.1),
        _Pair('boardNum/board', c.boardNum, c.board, 4.5, 7.6),
        _Pair('boardText2/board', c.boardText2, c.board, 4.5, 6.1),
        _Pair('leadText/card', c.leadText, c.card, 4.5, 7.6),
        _Pair('onInk/ink', c.onInk, c.ink, 4.5),
        _Pair('reward/ink', c.reward, c.ink, 4.5, 7.7),
        _Pair('rewardText/card', c.rewardText, c.card, 4.5, 5.5),
        _Pair('error/card', c.error, c.card, 4.5, 6.5),
        _Pair('catPhysio/card', c.catPhysio, c.card, 4.5, 7.1),
        _Pair('catArzt/card', c.catArzt, c.card, 4.5, 7.3),
        _Pair('catUebung/card', c.catUebung, c.card, 4.5),
        _Pair('catFrist/card', c.catFrist, c.card, 4.5),
      ]);
    });

    test('Bedienrand control ≥ 3:1 (UI-V3-7)', () {
      _check(<_Pair>[
        _Pair('control/card', c.control, c.card, 3, 3.6),
        _Pair('control/page', c.control, c.page, 3),
        _Pair('control/raised', c.control, c.raised, 3),
      ]);
    });

    test('Kupfer steht nie auf Weiß (2,4:1)', () {
      expect(contrastOver(c.reward, white), closeTo(2.4, 0.1));
      expect(contrastOver(c.reward, white), lessThan(3));
    });

    test('Fokusring ≥ 3:1 gegen Karte und Seite', () {
      expect(contrastOver(c.focus, c.card), greaterThanOrEqualTo(3));
      expect(contrastOver(c.focus, c.page), greaterThanOrEqualTo(3));
    });
  });

  group('3.1 Moos dunkel', () {
    final CuraColors c = CuraColors.dark;
    test('Text, Leitfarbe, Kupfer, Status, Kategorien', () {
      _check(<_Pair>[
        _Pair('text1/card', c.text1, c.card, 4.5, 15.0),
        _Pair('text2/card', c.text2, c.card, 4.5, 7.9),
        _Pair('text3/card', c.text3, c.card, 4.5, 5.2),
        _Pair('text3/raised', c.text3, c.raised, 4.5, 4.56),
        _Pair('onLead/lead', c.onLead, c.lead, 4.5, 5.7),
        _Pair('onLead2/lead', c.onLead2, c.lead, 4.5, 4.6),
        _Pair('boardNum/board', c.boardNum, c.board, 4.5),
        _Pair('boardText2/board', c.boardText2, c.board, 4.5),
        _Pair('leadText/card', c.leadText, c.card, 4.5, 7.3),
        _Pair('leadText/page', c.leadText, c.page, 4.5, 8.0),
        _Pair('onInk/ink', c.onInk, c.ink, 4.5),
        _Pair('reward/raised', c.reward, c.raised, 4.5, 6.3),
        _Pair('reward/card', c.reward, c.card, 4.5, 7.2),
        _Pair('rewardText/card', c.rewardText, c.card, 4.5),
        _Pair('error/card', c.error, c.card, 4.5, 7.5),
        _Pair('catPhysio/card', c.catPhysio, c.card, 4.5, 7.9),
        _Pair('catArzt/card', c.catArzt, c.card, 4.5, 8.4),
      ]);
    });

    test(
      'Schalter „an“: Fläche lead ≥ 3:1 gegen card, page und Knauf ≥ 3:1',
      () {
        _check(<_Pair>[
          _Pair('lead/card', c.lead, c.card, 3),
          _Pair('lead/page', c.lead, c.page, 3),
          _Pair('onLead/lead (Knauf)', c.onLead, c.lead, 3),
        ]);
      },
    );

    test('Bedienrand control ≥ 3:1 (UI-V3-7)', () {
      _check(<_Pair>[
        _Pair('control/card', c.control, c.card, 3, 3.7),
        _Pair('control/page', c.control, c.page, 3),
        _Pair('control/raised', c.control, c.raised, 3),
      ]);
    });

    test('Fokusring ≥ 3:1 gegen Karte und Seite', () {
      expect(contrastOver(c.focus, c.card), greaterThanOrEqualTo(3));
      expect(contrastOver(c.focus, c.page), greaterThanOrEqualTo(3));
    });
  });

  for (final CuraColors c in <CuraColors>[
    CuraColors.lightHighContrast,
    CuraColors.darkHighContrast,
  ]) {
    group('3.6 Hoher Kontrast (${c.isDark ? 'dunkel' : 'hell'})', () {
      test('text2, text3 und control erreichen ≥ 4,5:1 auf allen Flächen', () {
        for (final Color fill in <Color>[c.page, c.card, c.raised]) {
          _check(<_Pair>[
            _Pair('text2', c.text2, fill, 4.5),
            _Pair('text3', c.text3, fill, 4.5),
            _Pair('control', c.control, fill, 4.5),
          ]);
        }
      });
    });
  }

  group('3.7 Himmel: Titel und Untertitel im Worst Case (unten)', () {
    final Map<WorldPhase, (double, double)> brief =
        <WorldPhase, (double, double)>{
          WorldPhase.morning: (13.4, 6.5),
          WorldPhase.midday: (14.0, 6.9),
          WorldPhase.evening: (10.8, 5.3),
          WorldPhase.night: (10.1, 6.0),
        };
    for (final WorldPhase phase in WorldPhase.values) {
      test(phase.name, () {
        final SkyPhaseTokens t = SkyTokens.of(phase);
        final (double title, double sub) = brief[phase]!;
        _check(<_Pair>[
          _Pair('Titel/unten', t.title, t.bottom, 4.5, title),
          _Pair('Untertitel/unten', t.subtitle, t.bottom, 4.5, sub),
          _Pair('Titel/oben', t.title, t.top, 4.5),
          _Pair('Untertitel/oben', t.subtitle, t.top, 4.5),
        ]);
      });
    }
  });

  group('E-V3-1 Route und Knoten über dem Eis', () {
    test('Moos auf Weiß, Zahlen und Ränder', () {
      _check(<_Pair>[
        // Knoten erledigt: weiße Zahl auf Moos; Route auf weißer Unterlage.
        _Pair('Moos/weiß', SkyTokens.routeDone, SkyTokens.underlay, 4.5, 7.6),
        _Pair('Zahl offen', SkyTokens.routeUpcomingImage, white, 4.5, 7.6),
        _Pair('Rand offen', SkyTokens.routeUpcomingImage, white, 3.3),
        _Pair('Rand offen (Brief 4)', SkyTokens.iceEdge, white, 3, 3.4),
        _Pair('Fahne offen', SkyTokens.campFlagOpenBorder, white, 3),
        _Pair('Fahne Gipfel', SkyTokens.summitFlagBorder, white, 3),
        _Pair('Rand aktuell', SkyTokens.nodeCurrentBorder, white, 3),
        _Pair('Label', SkyTokens.labelText, SkyTokens.labelPlaque, 4.5),
        _Pair('Route Code kommend', SkyTokens.routeUpcomingCode, white, 3),
      ]);
    });
  });
}
