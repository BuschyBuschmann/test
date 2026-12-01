// Himmel über dem Eisberg (Design-Brief v3 3.7, E-V3-1): vier Phasen mit den
// Werten des Briefs, keine Mischung, einfarbig im Hohen Kontrast, Meer und
// Abdunkeln bei Nacht, Bildtönung je Phase.

import 'package:curaone/logic/world_time.dart';
import 'package:curaone/theme/sky_tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

int _rgb(Color c) => c.toARGB32() & 0xFFFFFF;

void main() {
  test('Tabelle 3.7: Himmel oben → unten, Titel und Untertitel je Phase', () {
    final Map<WorldPhase, (int, int, int, int)> table =
        <WorldPhase, (int, int, int, int)>{
          WorldPhase.morning: (0xF7EFE6, 0xEADBC9, 0x161614, 0x4B4A45),
          WorldPhase.midday: (0xEEF5FA, 0xD3E5F0, 0x161614, 0x4B4A45),
          WorldPhase.evening: (0xF1E4E0, 0xD9C3C0, 0x161614, 0x4B4A45),
          WorldPhase.night: (0x0E1726, 0x263B53, 0xF2F0EA, 0xB4BCC8),
        };
    for (final WorldPhase phase in WorldPhase.values) {
      final SkyPhaseTokens t = SkyTokens.of(phase);
      final (int top, int bottom, int title, int subtitle) = table[phase]!;
      expect(_rgb(t.top), top, reason: '${phase.name} oben');
      expect(_rgb(t.bottom), bottom, reason: '${phase.name} unten');
      expect(_rgb(t.title), title, reason: '${phase.name} Titel');
      expect(_rgb(t.subtitle), subtitle, reason: '${phase.name} Untertitel');
      expect(t.top.a, 1.0);
      expect(t.bottom.a, 1.0);
    }
    expect(SkyTokens.all.length, 4);
  });

  test(
    'Bildtönung: Morgen 12 %, Mittag keine, Abend 14 %, Nacht abdunkeln',
    () {
      expect(_rgb(SkyTokens.morning.tint!), 0xF6D2B0);
      expect(SkyTokens.morning.tintAlpha, 0.12);
      expect(SkyTokens.midday.tint, isNull);
      expect(SkyTokens.midday.tintAlpha, 0);
      expect(_rgb(SkyTokens.evening.tint!), 0xE8B4A8);
      expect(SkyTokens.evening.tintAlpha, 0.14);
      expect(SkyTokens.night.tint, isNull);
      expect(SkyTokens.night.darken, isTrue);
      for (final SkyPhaseTokens t in <SkyPhaseTokens>[
        SkyTokens.morning,
        SkyTokens.midday,
        SkyTokens.evening,
      ]) {
        expect(t.darken, isFalse);
      }
      // E-V3-1: ColorFilter.mode(#B8B8BC, BlendMode.modulate), 28 % dunkler.
      expect(_rgb(SkyTokens.nightModulate), 0xB8B8BC);
      expect(0xB8 / 255, closeTo(1 - 0.28, 0.005));
    },
  );

  test('Verlauf nur innerhalb eines Himmels; im Hohen Kontrast einfarbig', () {
    for (final SkyPhaseTokens t in SkyTokens.all) {
      final LinearGradient g = t.gradient();
      expect(g.colors, <Color>[t.top, t.bottom]);
      expect(g.begin, Alignment.topCenter);
      expect(g.end, Alignment.bottomCenter);
      final LinearGradient hc = t.gradient(highContrast: true);
      expect(hc.colors, <Color>[t.top, t.top], reason: 'obere Farbe der Phase');
    }
  });

  test('Meer im Code: #0B4F8A → #062C52, nachts gleich abgedunkelt', () {
    expect(_rgb(SkyTokens.seaTop), 0x0B4F8A);
    expect(_rgb(SkyTokens.seaBottom), 0x062C52);
    for (final WorldPhase p in <WorldPhase>[
      WorldPhase.morning,
      WorldPhase.midday,
      WorldPhase.evening,
    ]) {
      expect(SkyTokens.seaTopFor(p), SkyTokens.seaTop);
      expect(SkyTokens.seaBottomFor(p), SkyTokens.seaBottom);
    }
    final Color night = SkyTokens.seaTopFor(WorldPhase.night);
    expect(night.r, closeTo(SkyTokens.seaTop.r * 0xB8 / 255, 0.003));
    expect(night.g, closeTo(SkyTokens.seaTop.g * 0xB8 / 255, 0.003));
    expect(night.b, closeTo(SkyTokens.seaTop.b * 0xBC / 255, 0.003));
    expect(SkyTokens.seaGradient(WorldPhase.midday).colors, <Color>[
      SkyTokens.seaTop,
      SkyTokens.seaBottom,
    ]);
    final LinearGradient hc = SkyTokens.seaGradient(
      WorldPhase.midday,
      highContrast: true,
    );
    expect(hc.colors.first, hc.colors.last);
  });

  test('Himmel hängt nicht vom Thema ab: nur Phase als Eingabe', () {
    // Der Zugriff kennt kein Thema; zwei Aufrufe liefern dieselben Werte.
    expect(SkyTokens.of(WorldPhase.night), same(SkyTokens.night));
    expect(SkyTokens.of(WorldPhase.midday), same(SkyTokens.midday));
  });

  test('Farben über dem Bild (E-V3-1): Route, Knoten, Fahnen', () {
    expect(_rgb(SkyTokens.routeDone), 0x4B5A1C);
    expect(_rgb(SkyTokens.routeUpcomingImage), 0x40566A);
    expect(_rgb(SkyTokens.routeUpcomingCode), 0x3F6E93);
    expect(_rgb(SkyTokens.iceEdge), 0x6F8FA8);
    expect(_rgb(SkyTokens.campFlagOpenBorder), 0x5A6E81);
    expect(_rgb(SkyTokens.summitFlagBorder), 0x17222C);
    expect(_rgb(SkyTokens.nodeCurrentBorder), 0x161614);
    expect(_rgb(SkyTokens.underlay), 0xFFFFFF);
    expect(SkyTokens.routeUpcomingUnderlayAlpha, 0.70);
    // Label: immer weiße Plakette, unabhängig von Thema und Phase.
    expect(_rgb(SkyTokens.labelPlaque), 0xFFFFFF);
    expect(_rgb(SkyTokens.labelText), 0x161614);
  });
}
