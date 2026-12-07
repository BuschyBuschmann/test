// Echter Kontrast jeder Text-/Grund-Paarung des Eisbergs aus den Tokens (V3-6;
// Brief 3.1, 3.6, 3.7, 4, 7.6, E-V3-1; UI-V3-41, 44, 47a, 50). Text liegt über
// Himmel, Bild und Meer: jede Himmelsphase (oben und unten, im Hohen Kontrast
// einfarbig) × Thema hell und dunkel × Hoher Kontrast. Text ≥ 4,5:1,
// Symbole, Ränder und Leitlinien ≥ 3:1.
import 'dart:ui' show Color;

import 'package:curaone/logic/world_time.dart';
import 'package:curaone/theme/contrast.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_component_metrics.dart';
import 'package:curaone/theme/iceberg_painter.dart';
import 'package:curaone/theme/sky_tokens.dart';
import 'package:curaone/ui/path/schedule/day_box.dart' show rewardFieldOf;
import 'package:flutter_test/flutter_test.dart';

const double _text = 4.5;
const double _ui = 3;

final Map<String, CuraColors> _themes = <String, CuraColors>{
  'hell': CuraColors.light,
  'dunkel': CuraColors.dark,
  'HC hell': CuraColors.lightHighContrast,
  'HC dunkel': CuraColors.darkHighContrast,
};

/// Himmelsfarben einer Phase; im Hohen Kontrast nur die obere (einfarbig).
List<Color> _sky(WorldPhase p, {required bool hc}) {
  final SkyPhaseTokens t = SkyTokens.of(p);
  return hc ? <Color>[t.top] : <Color>[t.top, t.bottom];
}

void _atLeast(double ratio, double min, String what) {
  expect(
    ratio,
    greaterThanOrEqualTo(min),
    reason: '$what: ${ratio.toStringAsFixed(2)} < $min',
  );
}

void main() {
  group('Kopf über dem Himmel (UI-V3-41)', () {
    for (final WorldPhase p in WorldPhase.values) {
      for (final bool hc in <bool>[false, true]) {
        test('${p.name}${hc ? ' HC' : ''}: Titel, Untertitel, Tag', () {
          final SkyPhaseTokens t = SkyTokens.of(p);
          for (final Color sky in _sky(p, hc: hc)) {
            _atLeast(contrastRatio(t.title, sky), _text, 'Titel');
            _atLeast(contrastRatio(t.subtitle, sky), _text, 'Untertitel');
            _atLeast(contrastRatio(t.subtitle, sky), _ui, 'Rand Beispielpfad');
          }
        });
      }
    }
  });

  group('Reiter über dem Himmel (`card` 90 %, UI-V3-47a)', () {
    for (final MapEntry<String, CuraColors> e in _themes.entries) {
      for (final WorldPhase p in WorldPhase.values) {
        test('${e.key}, ${p.name}', () {
          final CuraColors c = e.value;
          for (final Color sky in _sky(p, hc: c.highContrast)) {
            final Color frame = c.highContrast
                ? c.card
                : compose(c.card.withValues(alpha: CuraDim.tabFrameAlpha), sky);
            _atLeast(contrastRatio(c.text2, frame), _text, 'Reiter Text');
            _atLeast(contrastRatio(c.text2, frame), _ui, 'Symbol ✓/Schloss');
            _atLeast(contrastRatio(c.onInk, c.ink), _text, 'gewählt');
            _atLeast(contrastRatio(c.ink, frame), _ui, 'gewähltes Feld');
          }
        });
      }
    }
  });

  group('Reiter ausgelassen: Rand und Symbol (E-V3-7 3.1, UI-V3-86)', () {
    // Mit ausgelassenem Reiter steht der Rahmen deckend (`phase_tabs.dart`,
    // `anySkipped`): der Himmel spielt keine Rolle.
    for (final MapEntry<String, CuraColors> e in _themes.entries) {
      test(e.key, () {
        final CuraColors c = e.value;
        final Color frame = c.card;
        // Gestrichelter Rand 1,5 dp `control`, ↷ und Wort in `text2`.
        _atLeast(contrastRatio(c.control, frame), _ui, 'Rand 1,5 dp');
        _atLeast(contrastRatio(c.text2, frame), _text, 'Wort Phase N');
        _atLeast(contrastRatio(c.text2, frame), _ui, 'Symbol ↷');
        // Hoher Kontrast: `control` ist `text1` 70 %, also Textkontrast.
        if (c.highContrast) {
          _atLeast(contrastRatio(c.control, frame), _text, 'Rand HC');
        }
        // Gewählt: Füllung `ink`, Symbol und Wort `onInk`, kein Rand.
        _atLeast(contrastRatio(c.onInk, c.ink), _text, 'gewählt ↷');
      });
    }
  });

  group(
    'Ausgelassen: Knoten, Fahne, Label (E-V3-7 3.2, 3.3; UI-V3-88, 91)',
    () {
      test('Knotenrand und ↷ auf der weißen Fläche des Knotens', () {
        // Die weiße Fläche reicht unter den Rand: Bild, Code-Eisberg und Meer
        // spielen keine Rolle (Painter `_skippedNode`).
        _atLeast(
          contrastRatio(SkyTokens.routeUpcomingImage, SkyTokens.underlay),
          7,
          'Rand und ↷ (7,6:1)',
        );
        _atLeast(
          contrastRatio(SkyTokens.routeUpcomingImage, SkyTokens.underlay),
          _ui,
          'Rand ≥ 3:1',
        );
      });
      test('Hoher Kontrast: Knotenrand auf Weiß', () {
        _atLeast(
          contrastRatio(IcebergColors.hcEdge, SkyTokens.underlay),
          15,
          'Rand HC (18:1)',
        );
        expect(IcebergColors.hcEdge, const Color(0xFF161614));
      });
      test('Knotenrand ist der Rand offener Knoten (eine Farbe)', () {
        expect(SkyTokens.routeUpcomingImage, const Color(0xFF40566A));
      });
      test('Fahne: gestricheltes Tuch weiß mit Rand `summitFlagBorder`', () {
        _atLeast(
          contrastRatio(SkyTokens.summitFlagBorder, SkyTokens.underlay),
          _ui,
          'Tuchrand auf Weiß',
        );
        _atLeast(
          contrastRatio(IcebergColors.hcEdge, SkyTokens.underlay),
          _text,
          'Tuchrand HC auf Weiß',
        );
      });
      test('Label mit ↷: Text und Symbol auf der weißen Plakette', () {
        _atLeast(
          contrastRatio(IcebergColors.plaqueText, IcebergColors.plaque),
          _text,
          'Titel „ausgelassen“',
        );
        _atLeast(
          contrastRatio(IcebergColors.plaqueText, IcebergColors.plaque),
          _ui,
          '↷ 16 dp',
        );
      });
    },
  );

  group('Plaketten über dem Himmel (Label, Chips, Ausblick; 3.7)', () {
    for (final MapEntry<String, CuraColors> e in _themes.entries) {
      test(e.key, () {
        final CuraColors light = CuraColors.variant(
          CuraColors.light.brightness,
          highContrast: e.value.highContrast,
        );
        const Color w = IcebergColors.plaque;
        _atLeast(contrastRatio(IcebergColors.plaqueText, w), _text, 'Titel');
        _atLeast(contrastRatio(IcebergColors.plaqueText2, w), _text, 'Zeile 2');
        _atLeast(contrastRatio(light.text1, w), _text, 'Chip-Zahl');
        _atLeast(contrastRatio(light.leadText, w), _ui, 'Flamme');
        _atLeast(contrastRatio(light.text2, w), _text, 'Ausblick');
        _atLeast(contrastRatio(light.control, w), _ui, 'Ausblick-Rand');
        for (final WorldPhase p in WorldPhase.values) {
          for (final Color sky in _sky(p, hc: e.value.highContrast)) {
            _atLeast(
              contrastRatio(IcebergColors.mastOn(p), sky),
              _ui,
              'Mast ${p.name}',
            );
            // Leitlinie zur Fahne liegt auf dem Himmel: Farbe des
            // Untertitels der Phase (nachts hell).
            _atLeast(
              contrastRatio(IcebergColors.leaderOn(p), sky),
              _ui,
              'Leitlinie ${p.name}',
            );
          }
        }
      });
    }
  });

  group('Route und Knoten (E-V3-1, UI-V3-44, UI-V3-50)', () {
    // Helle Eisflächen des Code-Eisbergs (das Bild hat auf der Lichtseite
    // ähnliche Werte, E-V3-1 nennt ≥ 3,3:1 für den Rand).
    const List<Color> ice = <Color>[
      IcebergColors.litTop,
      IcebergColors.litBottom,
      ...IcebergColors.litFacets,
    ];
    test('Zahlen in den Knoten', () {
      _atLeast(
        contrastRatio(SkyTokens.underlay, SkyTokens.routeDone),
        _text,
        'erledigt/aktuell',
      );
      _atLeast(
        contrastRatio(SkyTokens.routeUpcomingImage, SkyTokens.underlay),
        _text,
        'offen',
      );
    });
    test('Ränder und Route auf hellem Eis', () {
      for (final Color g in ice) {
        _atLeast(contrastRatio(SkyTokens.routeDone, g), _ui, 'erledigt');
        _atLeast(
          contrastRatio(SkyTokens.routeUpcomingImage, g),
          _ui,
          'Rand offen (Bild)',
        );
        _atLeast(contrastRatio(SkyTokens.iceEdge, g), _ui, 'Rand Code');
        _atLeast(contrastRatio(IcebergColors.hcEdge, g), _text, 'HC-Rand');
        _atLeast(
          contrastRatio(SkyTokens.summitFlagBorder, g),
          _ui,
          'Gipfelfahne',
        );
      }
    });
  });

  group('Karte unten, Ziel-Reiter, Liste, Spielplan-Hinweis (Thema)', () {
    for (final MapEntry<String, CuraColors> e in _themes.entries) {
      test(e.key, () {
        final CuraColors c = e.value;
        _atLeast(contrastRatio(c.text1, c.card), _text, 'Titel');
        _atLeast(contrastRatio(c.text2, c.card), _text, 'Zeile');
        _atLeast(contrastRatio(c.onLead, c.lead), _text, 'Starten');
        _atLeast(contrastRatio(c.onLead, c.lead), _text, 'Return to Sport');
        _atLeast(contrastRatio(c.onLead2, c.lead), _text, 'Untertitel Ziel');
        _atLeast(contrastRatio(c.reward, rewardFieldOf(c)), _ui, 'Kupferpokal');
        _atLeast(contrastRatio(c.leadText, c.card), _ui, 'Fahne Liste');
      });
    }
  });
}
