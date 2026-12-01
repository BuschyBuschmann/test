// Token-Dump „Moos“ (Design-Brief v3 3.1, 3.6): Die Farbrollen von
// `CuraColors` entsprechen den Werten des Briefs für Hell, Dunkel und Hohen
// Kontrast; dazu die Übergangs-Aliase der v2-Namen (V3-1, bis V3-8).
import 'dart:ui';

import 'package:curaone/theme/cura_colors.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hex ohne Alpha, deckend.
int _opaque(int rgb) => 0xFF000000 | rgb;

void expectRgb(String name, Color color, int rgb) {
  expect(color.toARGB32(), _opaque(rgb), reason: name);
}

void alphaOf(String name, Color color, double alpha, int rgb) {
  expect(color.a, closeTo(alpha, 1e-9), reason: '$name alpha');
  expect(
    color.withValues(alpha: 1).toARGB32(),
    _opaque(rgb),
    reason: '$name rgb',
  );
}

void main() {
  final CuraColors light = CuraColors.light;
  final CuraColors dark = CuraColors.dark;

  test('Brief 3.1: Rollen in Moos hell', () {
    expectRgb('page', light.page, 0xFAFAF7);
    expectRgb('card', light.card, 0xFFFFFF);
    expectRgb('raised', light.raised, 0xEFEEE9);
    alphaOf('hair', light.hair, 0.10, 0x161614);
    expectRgb('text1', light.text1, 0x161614);
    expectRgb('text2', light.text2, 0x4B4A45);
    expectRgb('text3', light.text3, 0x6A6862);
    expectRgb('control', light.control, 0x8A877F);
    expectRgb('lead', light.lead, 0x4B5A1C);
    expectRgb('leadStrong', light.leadStrong, 0x3B4716);
    expectRgb('onLead', light.onLead, 0xFFFFFF);
    expectRgb('onLead2', light.onLead2, 0xE4EBC9);
    expectRgb('leadText', light.leadText, 0x4B5A1C);
    expect(light.board, light.lead, reason: 'board = lead');
    expectRgb('boardNum', light.boardNum, 0xFFFFFF);
    expectRgb('boardText2', light.boardText2, 0xE4EBC9);
    expectRgb('ink', light.ink, 0x161614);
    expectRgb('onInk', light.onInk, 0xFFFFFF);
    expectRgb('reward', light.reward, 0xE8955A);
    expectRgb('rewardText', light.rewardText, 0xA4521C);
    expectRgb('error', light.error, 0xB3261E);
    expectRgb('catPhysio', light.catPhysio, 0x2D5B87);
    expectRgb('catArzt', light.catArzt, 0x6B4A7A);
    expect(light.catUebung, light.leadText);
    expect(light.catFrist, light.error);
    alphaOf('scrim', light.scrim, 0.45, 0x161614);
  });

  test('Brief 3.1: Rollen in Moos dunkel', () {
    expectRgb('page', dark.page, 0x12120F);
    expectRgb('card', dark.card, 0x1D1C19);
    expectRgb('raised', dark.raised, 0x282724);
    alphaOf('hair', dark.hair, 0.09, 0xF2F0EA);
    expectRgb('text1', dark.text1, 0xF2F0EA);
    expectRgb('text2', dark.text2, 0xB4B1A8);
    expectRgb('text3', dark.text3, 0x8B887F);
    expectRgb('control', dark.control, 0x787469);
    expectRgb('lead', dark.lead, 0x4B5A1C);
    expectRgb('onLead', dark.onLead, 0xFFFFFF);
    expectRgb('onLead2', dark.onLead2, 0xE4EBC9);
    expectRgb('leadText', dark.leadText, 0x9DB25A);
    expectRgb('board', dark.board, 0x1D1C19);
    expectRgb('boardNum', dark.boardNum, 0x9DB25A);
    expectRgb('boardText2', dark.boardText2, 0xB4B1A8);
    expectRgb('ink', dark.ink, 0xF2F0EA);
    expectRgb('onInk', dark.onInk, 0x12120F);
    expectRgb('reward', dark.reward, 0xE8955A);
    expectRgb('rewardText', dark.rewardText, 0xE8955A);
    expectRgb('error', dark.error, 0xFF8A80);
    expectRgb('catPhysio', dark.catPhysio, 0x8FB4DA);
    expectRgb('catArzt', dark.catArzt, 0xCFA8DD);
    alphaOf('scrim', dark.scrim, 0.60, 0x000000);
    // Der Brief nennt `leadStrong` nur für hell; dunkel: Annahme `raised`.
    expect(dark.leadStrong, dark.raised);
  });

  test(
    'alle Flächen sind opak (keine Transparenz in Karten, Leiste, Sheets)',
    () {
      for (final CuraColors c in <CuraColors>[
        light,
        dark,
        CuraColors.lightHighContrast,
        CuraColors.darkHighContrast,
      ]) {
        for (final Color fill in <Color>[
          c.page,
          c.card,
          c.raised,
          c.lead,
          c.leadStrong,
          c.board,
          c.ink,
        ]) {
          expect(fill.a, 1.0);
        }
      }
    },
  );

  test('Brief 3.6: Hoher Kontrast hell und dunkel', () {
    for (final (CuraColors n, CuraColors hc) in <(CuraColors, CuraColors)>[
      (light, CuraColors.lightHighContrast),
      (dark, CuraColors.darkHighContrast),
    ]) {
      expect(hc.highContrast, isTrue);
      expect(n.highContrast, isFalse);
      expect(hc.text2, n.text1, reason: 'text2 wird text1');
      expect(hc.text3, n.text1, reason: 'text3 wird text1');
      alphaOf('control', hc.control, 0.70, n.text1.toARGB32() & 0xFFFFFF);
      alphaOf('cardBorder', hc.cardBorder, 0.40, n.text1.toARGB32() & 0xFFFFFF);
      // Alles andere bleibt gleich.
      expect(hc.page, n.page);
      expect(hc.card, n.card);
      expect(hc.lead, n.lead);
      expect(hc.leadText, n.leadText);
      expect(hc.reward, n.reward);
      expect(hc.error, n.error);
      expect(hc.brightness, n.brightness);
      // Normalfall: Haarlinie als Kartenrand.
      expect(n.cardBorder, n.hair);
    }
  });

  test('Fokusring: 3 dp text1, 2 dp Außenrand card', () {
    expect(light.focus, light.text1);
    expect(light.focusOuter, light.card);
    expect(dark.focus, dark.text1);
    expect(dark.focusOuter, dark.card);
  });

  test('Übergangs-Aliase der v2-Namen zeigen auf v3-Werte', () {
    for (final CuraColors c in <CuraColors>[light, dark]) {
      expect(c.bg, c.page);
      expect(c.surfaceOpaque, c.card);
      expect(c.cardFillTop, c.card);
      expect(c.borderHair, c.hair);
      expect(c.controlBorder, c.control);
      expect(c.statusError, c.error);
      expect(c.accent, c.lead);
      expect(c.onAccent, c.onLead);
      expect(c.accentText, c.leadText);
      expect(c.gold, c.reward);
      expect(c.streakFreeze, c.catPhysio);
      expect(c.focusRing, c.focus);
      expect(c.focusRingOuter, c.focusOuter);
      // Kein Verlauf mehr: beide Enden gleich.
      expect(c.accentFill.colors.first, c.accentFill.colors.last);
      expect(c.cardFill.colors.first, c.cardFill.colors.last);
    }
  });

  test('Übergangs-Schalter der v2-Komponenten: im Hohen Kontrast aus', () {
    expect(light.blurEnabled && light.worldDecorEnabled, isTrue);
    expect(light.shadowsEnabled, isTrue);
    final CuraColors hc = CuraColors.darkHighContrast;
    expect(hc.blurEnabled, isFalse);
    expect(hc.worldDecorEnabled, isFalse);
    expect(hc.shadowsEnabled, isFalse);
  });

  test('ThemeExtension: copyWith, lerp, variant', () {
    final CuraColors changed = light.copyWith(lead: const Color(0xFF123456));
    expect(changed.lead.toARGB32(), _opaque(0x123456));
    expect(changed.page, light.page);
    expect(light.lerp(null, 0.5), same(light));
    expect(light.lerp(CuraColors.darkHighContrast, 0.2), same(light));
    expect(
      light.lerp(CuraColors.darkHighContrast, 0.8),
      CuraColors.darkHighContrast,
    );
    expect(CuraColors.variant(Brightness.light), same(light));
    expect(CuraColors.variant(Brightness.dark), same(dark));
    expect(
      CuraColors.variant(Brightness.dark, highContrast: true),
      same(CuraColors.darkHighContrast),
    );
    expect(
      CuraColors.variant(Brightness.light, highContrast: true),
      same(CuraColors.lightHighContrast),
    );
  });
}
