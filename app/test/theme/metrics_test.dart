import 'package:curaone/theme/cura_component_metrics.dart';
// Maßkonstanten (Plan 14, U1a, MINOR-6): Ablage der Brief-Werte aus
// Design-Brief 3.4 und Ergänzung 2; keine neuen Design-Tokens.
import 'package:curaone/theme/cura_metrics.dart';
import 'package:curaone/theme/tokens.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Raster 4 dp (Brief v3 3.3): Skala 4 bis 64, Seitenrand 16', () {
    expect(
      <double>[
        CuraSpace.s1,
        CuraSpace.s2,
        CuraSpace.s3,
        CuraSpace.s4,
        CuraSpace.s5,
        CuraSpace.s6,
        CuraSpace.s8,
        CuraSpace.s10,
        CuraSpace.s12,
        CuraSpace.s16,
      ],
      <double>[4, 8, 12, 16, 20, 24, 32, 40, 48, 64],
    );
    expect(CuraSpace.scale, <double>[4, 8, 12, 16, 20, 24, 32, 40, 48, 64]);
    for (final double v in CuraSpace.scale) {
      expect(v % 4, 0, reason: '$v liegt im 4-dp-Raster');
    }
    expect(CuraSpace.pageMargin, 16);
  });

  test(
    'Radien (Brief v3 3.3): Kästchen 6, Segment 7/10, Knopf 10, Karte 12',
    () {
      expect(CuraRadius.tile, 6);
      expect(CuraRadius.segmentInner, 7);
      expect(CuraRadius.segmentFrame, 10);
      expect(CuraRadius.segmentPadding, 4);
      // Verschachtelt (Brief 3.3): innen 7 im Rahmen 10 mit Innenabstand 4;
      // der Rahmenradius liegt über dem Innenradius und unter innen + Abstand.
      expect(CuraRadius.segmentFrame, lessThan(CuraRadius.segmentInner + 4));
      expect(CuraRadius.segmentFrame, greaterThan(CuraRadius.segmentInner));
      expect(CuraRadius.control, 10);
      expect(CuraRadius.card, 12);
      expect(CuraRadius.sheet, 20);
      expect(CuraRadius.exerciseCard, 28);
      expect(CuraRadius.pill, 999);
      expect(CuraRadius.dialog, 12);
      expect(CuraRadius.snackbar, 10);
      expect(CuraRadius.notice, 12);
    },
  );

  test('Höhen (Brief v3 3.3)', () {
    expect(CuraSize.touchTarget, 48);
    expect(CuraSize.minTargetGap, 8);
    expect(CuraSize.primaryButton, 56);
    expect(CuraSize.secondaryButton, 48);
    expect(CuraSize.exerciseRow, 64);
    expect(CuraSize.settingsRow, 56);
    expect(CuraSize.scheduleRow, 48);
    expect(CuraSize.scheduleRowCurrent, 72);
    expect(CuraSize.scheduleRowLocked, 44);
    expect(CuraSize.bottomNavHeight, 80);
    expect(CuraSize.dayBox, 32);
  });

  test('Abstände, Ränder, Blasen (Brief v3 3.3, 6)', () {
    expect(CuraSpace.snackbarGap, 12);
    expect(CuraSpace.pageMargin, 16); // Rand
    expect(CuraSize.bubblePaddingVertical, 12);
    expect(CuraSize.bubblePaddingHorizontal, 16);
  });

  test('Avatare, Längen, Zeilen (Chats)', () {
    expect(CuraSize.avatar, 48);
    expect(CuraSize.lineLengthMax, 560);
    expect(CuraSize.contactRowMin, 72);
    expect(CuraSpace.messageGap, 20);
    expect(CuraSpace.blockGap, 8);
  });

  test('Schwellen, Manny-Hit-Rand, Routen-Schiebung', () {
    expect(CuraSize.bubbleWidthFactor, 0.80);
    expect(CuraSize.textScaleScrollAlong, 1.5);
    expect(CuraSize.mannyHitMargin, 8);
    expect(CuraSize.routeSlide, 24);
    expect(MotionTokens.routeSlide, 24);
  });

  test('Touch-Ziele, Leiste, Chip, Zeilen (Brief v3 3.3, 4)', () {
    expect(CuraSize.touchTarget, 48);
    expect(CuraSize.minTargetGap, 8);
    expect(CuraSize.chipHeight, 48);
    expect(CuraSize.unitBoss, 92);
    expect(CuraSize.listRowMinHeight, 56);
  });

  test('Physio: Seitenleiste ab 840 dp, 240 dp breit, Inhalt bis 1200 dp', () {
    expect(CuraSize.sideNavBreakpoint, 840);
    expect(CuraSize.sideNavWidth, 240);
    expect(CuraPhysioDim.sideNavWidthFor(1), 240);
    expect(CuraPhysioDim.sideNavWidthFor(1.3), 240);
    expect(CuraPhysioDim.sideNavWidthFor(1.4), 260);
    expect(CuraPhysioDim.sideNavWidthFor(2), 280);
    expect(CuraSize.physioContentMaxWidth, 1200);
    expect(CuraSize.counterOrb, 150);
  });

  test('Schatten v3 (3.4): hell nur schwebend, dunkel keine', () {
    final BoxShadow small = CuraShadow.floatingSmall(dark: false).single;
    expect(small.offset, const Offset(0, 1));
    expect(small.blurRadius, 2);
    expect(small.color.a, closeTo(0.08, 1e-9));
    expect(small.color.withValues(alpha: 1).toARGB32(), 0xFF161614);
    final BoxShadow large = CuraShadow.floatingLarge(dark: false).single;
    expect(large.offset, const Offset(0, 8));
    expect(large.blurRadius, 24);
    expect(large.color.a, closeTo(0.10, 1e-9));
    expect(CuraShadow.floatingSmall(dark: true), isEmpty);
    expect(CuraShadow.floatingLarge(dark: true), isEmpty);
  });

  test('Motion (Brief v3 3.5)', () {
    expect(MotionTokens.fast, const Duration(milliseconds: 120));
    expect(MotionTokens.base, const Duration(milliseconds: 200));
    expect(MotionTokens.slow, const Duration(milliseconds: 320));
    expect(MotionTokens.celebrate, const Duration(milliseconds: 1200));
    expect(MotionTokens.countUp, const Duration(milliseconds: 600));
    expect(MotionTokens.pressedScale, 0.98);
    expect(MotionTokens.curve, const Cubic(0.22, 1, 0.36, 1));
    expect(SnackbarTokens.short, const Duration(seconds: 4));
    expect(SnackbarTokens.medium, const Duration(seconds: 5));
    expect(SnackbarTokens.long, const Duration(seconds: 8));
  });
}
