// Rohwerte der Design-Tokens. Seit Design-Brief v3 gilt [Moss] (Abschnitt 3.1,
// Hell/Dunkel/Hoher Kontrast), [TypeScale] (3.2, Barlow) und [MotionTokens]
// (3.5); der Himmel über dem Eisberg steht in `sky_tokens.dart`. [Palette] und
// [BlurTokens] sind **Übergangswerte** der v2-Komponenten (Orb, Kopf-Karte,
// Glas-Pille, Welt) und entfallen mit V3-8. Abstände, Radien und Größen
// liegen in `cura_metrics.dart`. Außerhalb von `lib/theme/` gilt KONVENTIONEN
// Regel 1.
import 'package:flutter/animation.dart';

/// Farbwerte der Inhaltsflächen (Brief 3.2) in Hell und Dunkel. Alphas sind
/// als Anteil 0..1 angegeben und werden in `cura_colors.dart` zu
/// `Color`-Werten.
abstract final class Palette {
  // --- Karte (E1, Pseudo-Glas ohne Blur): Weiß bzw. #241D18, 92 % ----------
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF241D18);
  static const double cardAlpha = 0.92;

  // Grund unter der Welt (`world-floor` bei Tag bzw. Nacht), Scaffold-Farbe.
  static const Color bgLight = Color(0xFFF7F2EB);
  static const Color bgDark = Color(0xFF1C1620);

  // --- Text: ink-1/ink-2 (Hell), text-1/text-2 (Dunkel) --------------------
  static const Color text1Light = Color(0xFF211B16);
  static const Color text2Light = Color(0xFF5A5048);
  static const Color text1Dark = Color(0xFFF5EFE8);
  static const Color text2Dark = Color(0xFFCFC5BB);

  // --- Akzent Mandarine ------------------------------------------------------
  static const Color accent = Color(0xFFFF7A2E);
  // Obere Farbe des Akzentverlaufs (`#FFA063` → `#FF7A2E`).
  static const Color accentTop = Color(0xFFFFA063);
  static const Color onAccent = Color(0xFF211B16);
  // Gedrückte Akzentfüllung (Annahme: etwas dunkler als Mandarine; Kontrast
  // mit `on-accent` per Test ≥ 4,5).
  static const Color accentPressed = Color(0xFFF06E22);
  static const double accentSoftAlpha = 0.16;

  // Orange als Text: nur der dunkle Ton (E-2, V2-32).
  static const Color accentTextLight = Color(0xFFA83F0B);
  static const Color accentTextDark = Color(0xFFFF9A62);

  // --- Status- und Kategorietöne ---------------------------------------------
  static const Color successTextLight = Color(0xFF1B6E47);
  static const Color successTextDark = Color(0xFF5FD39A);
  static const Color errorLight = Color(0xFFB3261E);
  static const Color errorDark = Color(0xFFFF8A80);

  static const Color catPhysioLight = Color(0xFF2A62B0);
  static const Color catPhysioDark = Color(0xFF8DB8FF);
  static const Color catArztLight = Color(0xFF6B49C9);
  static const Color catArztDark = Color(0xFFB9A4FF);
  static const Color catUebungLight = successTextLight;
  static const Color catUebungDark = successTextDark;
  static const Color catFristLight = errorLight;
  static const Color catFristDark = errorDark;

  // Triage-Töne (v1, nur Triage/Fristen; Brief 2: Orange nie Statusfarbe).
  // Dunkel wie v1; Hell sind abgedunkelte Annahmen mit ≥ 4,5:1 auf der Karte.
  static const Color triGruenDark = Color(0xFF3DDC97);
  static const Color triGelbDark = Color(0xFFF7E04A);
  static const Color triOrangeDark = Color(0xFFFFA62B);
  static const Color triRotDark = errorDark;
  static const Color triGruenLight = successTextLight;
  static const Color triGelbLight = Color(0xFF6B5200);
  static const Color triOrangeLight = Color(0xFF8F4300);
  static const Color triRotLight = errorLight;

  // Freeze-Symbol (Streak-Freeze): Hell wie `cat-physio`, Dunkel v1-Wert.
  static const Color streakFreezeLight = catPhysioLight;
  static const Color streakFreezeDark = Color(0xFF8FBBFF);

  // --- Chips (Brief 3.2) ------------------------------------------------------
  static const double chipNeutralLightAlpha = 0.07; // ink-1 7 % auf Karte
  static const double chipNeutralDarkAlpha = 0.10; // Weiß 10 % auf Karte
  static const Color chipSuccessFillLight = Color(0xFFDDF3E6);
  static const Color chipSuccessTextLight = Color(0xFF14532D);
  static const Color chipWarnFillLight = Color(0xFFFFE3DD);
  static const Color chipWarnTextLight = Color(0xFF7A1A12);
  // Dunkel: „getönte dunkle Chips, Text ≥ 4,5:1 (Test)“. Die Werte nennt der
  // Brief nicht; Annahme, per Test geprüft.
  static const Color chipSuccessFillDark = Color(0xFF1E3A2C);
  static const Color chipSuccessTextDark = Color(0xFF9BE8C4);
  static const Color chipWarnFillDark = Color(0xFF4A211C);
  static const Color chipWarnTextDark = Color(0xFFFFB4AB);

  // --- Ränder und Fokus --------------------------------------------------------
  // `border-control`: ink-1 55 % (Hell), text-1 45 % (Dunkel).
  static const double borderControlLightAlpha = 0.55;
  static const double borderControlDarkAlpha = 0.45;
  // Hoher Kontrast / Transparenz reduzieren: Rand ≥ 4,3:1 auf der opaken
  // Karte (Brief 3.5); hier ink-1/text-1 mit 75 % (Annahme, per Test).
  static const double borderControlHcAlpha = 0.75;
  // Haarlinie um Karten.
  static const double borderHairLightAlpha = 0.10;
  static const double borderHairDarkAlpha = 0.14;

  // `focus-ring`: 3 dp `ink-1`/`text-1` mit 2 dp Außenrand in der Gegenfarbe.
  static const Color focusRingOuterLight = Color(0xFFFFFFFF);
  static const Color focusRingOuterDark = Color(0xFF241D18);

  // --- Gold (Fortschritt, Ziel) ---------------------------------------------------
  static const Color gold = Color(0xFFFFC23D);
  static const Color onGold = Color(0xFF8A3A0C);

  // --- Scrim ---------------------------------------------------------------------
  // Dialog-Scrim `ink-1` 45 % (Brief 4). Hoher Kontrast: 72 % wie v1
  // (Annahme, Brief nennt keinen eigenen Wert).
  static const Color scrimBase = Color(0xFF211B16);
  static const double scrimAlpha = 0.45;
  static const double scrimAlphaHighContrast = 0.72;

  // --- Karte als Fläche schwebender Elemente ----------------------------------------
  // Übergang: schwebende Flächen mit `card` 82 % (nur noch Sheet-Kompakt,
  // Knoten-Hinweis); Leiste, Kopf-Karte und Manny-Knopf nutzen die Welt-Tokens.
  static const double floatAlpha = 0.82;

  // --- Karte E1 (Brief 3.5): Schatten 0/18/30, negativer Spread, warm getönt
  // (Annahme der Zahlen: Spread -12, Deckkraft 16 % Hell / 45 % Dunkel).
  static const Color cardShadowTint = Color(0xFF2A211C);
  static const double cardShadowLightAlpha = 0.16;
  static const double cardShadowDarkAlpha = 0.45;

  // --- Buttons (Brief 4) ---------------------------------------------------------------
  // GlassPill: Weiß 90 % ohne Blur; Primär deaktiviert: Weiß 50 %.
  static const double glassPillAlpha = 0.90;
  static const double primaryDisabledAlpha = 0.50;
  // Schein und Lichtkante des Primärbuttons.
  static const double primaryEdgeAlpha = 0.55;

  // --- Kopf-Karte (Brief 3.1): Text immer `#FFFFFF`; Chips darin Weiß 18 %.
  static const Color headerInk = Color(0xFFFFFFFF);
  static const double headerChipFillAlpha = 0.18;
  // Chips in der Kopf-Karte: dunkle Tönung (Schwarz 22 %) statt Weiß 18 %. Weißer
  // Text auf Weiß 18 % über dem Glas erreicht in der Welt Mittag nur etwa
  // 3,9:1 (gemessen); auf der dunkleren Tönung über 8:1.
  static const Color headerChipShade = Color(0xFF000000);
  static const double headerChipShadeAlpha = 0.22;
  static const double headerTrackAlpha = 0.30;

  // --- Leiste (Brief 4.1) ----------------------------------------------------------------
  // Badge „Chats“: `#B3261E` mit weißem Text und Rand.
  static const Color navBadge = Color(0xFFB3261E);
  static const Color navBadgeInk = Color(0xFFFFFFFF);

  // --- Pfad-Kugeln `OrbNode` (Brief 4, Glas-Objekte) ------------------------------------
  // Radialverlauf (Glanz oben links -> Körper -> Rand), je Zustand.
  static const Color orbPearlHigh = Color(0xFFFFFFFF);
  static const Color orbPearlBody = Color(0xFFF1EAF5);
  static const Color orbPearlEdge = Color(0xFFC9BDD3);
  // Aktuell: Moos statt Mandarine (V3-1); Glanz und Rand sind hellere und
  // dunklere Töne der Leitfarbe `lead`.
  static const Color orbMandarinHigh = Color(0xFF8CA03F);
  static const Color orbMandarinEdge = Color(0xFF3B4716);
  static const Color orbGoldHigh = Color(0xFFFFE08A);
  static const Color orbGoldEdge = Color(0xFFF2BC3A);
  static const Color orbGlassLightHigh = Color(0xFFF1EEF3);
  static const Color orbGlassLightBody = Color(0xFFD7D2DC);
  static const Color orbGlassLightEdge = Color(0xFFB1A9BA);
  static const Color orbGlassDarkHigh = Color(0xFF5A5360);
  static const Color orbGlassDarkBody = Color(0xFF433D49);
  static const Color orbGlassDarkEdge = Color(0xFF2E2933);
  // Stern auf Gold, Flagge/Haken siehe `onGold` / `onAccent`.
  static const Color orbStar = Color(0xFFB8470F);
  static const Color orbCheck = onGold;
  static const double orbGlossAlpha = 0.55;
  static const double orbEdgeAlpha = 0.70;
  static const double orbInnerShadowAlpha = 0.22;
  static const double orbGroundShadowAlpha = 0.28;
  static const double orbHaloAlpha = 0.45;

  // --- Sheet (Brief 4): Griff ---------------------------------------------------------------
  static const double sheetHandleAlpha = 0.28;

  // --- Manny (Brief-Ergänzung 1, 6.4) -------------------------------------------------
  // Helle Scheibe unter dem Kopf (Avatar, Chat-Kopf) in Hell und Dunkel gleich;
  // Halo hinter der Figur auf der Welt Nacht: Weiß 28 %.
  static const Color mannyDisc = Color(0xFFFBF3E4);
  static const double mannyHaloAlpha = 0.28;

  // Gewählte Look-Karte: Fläche `#FFF1E4` (Hell); im Thema Dunkel eine dunkle,
  // warm getönte Fläche (Annahme: Brief nennt nur den Hell-Wert).
  static const Color mannyChoiceSelectedLight = Color(0xFFFFF1E4);
  static const Color mannyChoiceSelectedDark = Color(0xFF3A2A1F);

  // Manny-Knopf: Glas Weiß 78 %, wie die Leiste im Zustand Aktiv (auch Nacht).
  static const double mannyButtonGlassAlpha = 0.78;

  // Weitere Deckkraftwerte aus dem Brief (Ablage, keine neuen Design-Tokens).
  static const double lightEdgeLightAlpha = 0.60; // Lichtkante oben, Hell
  static const double lightEdgeDarkAlpha = 0.10; // Lichtkante oben, Dunkel
  static const double pressedOverlayAlpha = 0.10; // Pressed: ink/text 10 %
  static const double disabledContentAlpha = 0.38;
  static const double disabledFillAlpha = 0.10;
  static const double lockedBorderAlpha = 0.20;
  static const double lockedIconAlpha = 0.50;
  static const double futureLineAlpha = 0.22;
  // Spur von Balken und Reglern: ink-1 14 % (Brief 3.2).
  static const double progressOffAlpha = 0.14;
  static const double avatarRingNeutralAlpha = 0.30;
  static const double accentRingAlpha = 0.40;
  static const double accentUnitGlowAlpha = 0.50;
  static const double bossBorderAlpha = 0.55;
  static const double navActiveBorderAlpha = 0.60;
  // Schein unter dem Primärbutton: Mandarine 70 % (Brief 4, `PrimaryPill`).
  static const double primaryGlowAlpha = 0.70;
  static const double navShadowAlpha = 0.45;
  static const double actionButtonShadowAlpha = 0.40;
}

/// Farbwerte „Moos“ (Brief v3 3.1): hell und dunkel, dazu die Werte des Hohen
/// Kontrasts (3.6). Alphas als Anteil 0..1. Die Rollen heißen wie im Brief;
/// `CuraColors` baut daraus die Varianten.
abstract final class Moss {
  // --- Moos hell ---------------------------------------------------------------
  static const Color pageLight = Color(0xFFFAFAF7);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color raisedLight = Color(0xFFEFEEE9);
  static const Color text1Light = Color(0xFF161614);
  static const Color text2Light = Color(0xFF4B4A45);
  static const Color text3Light = Color(0xFF6A6862);
  static const Color controlLight = Color(0xFF8A877F);
  static const Color leadLight = Color(0xFF4B5A1C);
  static const Color leadStrongLight = Color(0xFF3B4716);
  static const Color leadTextLight = Color(0xFF4B5A1C);
  static const Color boardNumLight = Color(0xFFFFFFFF);
  static const Color boardText2Light = Color(0xFFE4EBC9);
  static const Color inkLight = Color(0xFF161614);
  static const Color onInkLight = Color(0xFFFFFFFF);
  static const Color rewardTextLight = Color(0xFFA4521C);
  static const Color errorLight = Color(0xFFB3261E);
  static const Color catPhysioLight = Color(0xFF2D5B87);
  static const Color catArztLight = Color(0xFF6B4A7A);
  static const Color scrimLight = Color(0xFF161614);
  static const double scrimLightAlpha = 0.45;
  static const double hairLightAlpha = 0.10;

  // --- Moos dunkel ---------------------------------------------------------------
  static const Color pageDark = Color(0xFF12120F);
  static const Color cardDark = Color(0xFF1D1C19);
  static const Color raisedDark = Color(0xFF282724);
  static const Color text1Dark = Color(0xFFF2F0EA);
  static const Color text2Dark = Color(0xFFB4B1A8);
  static const Color text3Dark = Color(0xFF8B887F);
  static const Color controlDark = Color(0xFF787469);
  static const Color leadDark = Color(0xFF4B5A1C);
  static const Color leadTextDark = Color(0xFF9DB25A);
  static const Color boardDark = Color(0xFF1D1C19);
  static const Color boardNumDark = Color(0xFF9DB25A);
  static const Color boardText2Dark = Color(0xFFB4B1A8);
  static const Color inkDark = Color(0xFFF2F0EA);
  static const Color onInkDark = Color(0xFF12120F);
  static const Color rewardTextDark = Color(0xFFE8955A);
  static const Color errorDark = Color(0xFFFF8A80);
  static const Color catPhysioDark = Color(0xFF8FB4DA);
  static const Color catArztDark = Color(0xFFCFA8DD);
  static const Color scrimDark = Color(0xFF000000);
  static const double scrimDarkAlpha = 0.60;
  static const double hairDarkAlpha = 0.09;

  // --- In beiden Themen gleich ----------------------------------------------------
  static const Color onLead = Color(0xFFFFFFFF);
  static const Color onLead2 = Color(0xFFE4EBC9);

  /// Kupfer: nur auf `ink`-Feld (hell) bzw. `raised`/`card` (dunkel).
  static const Color reward = Color(0xFFE8955A);

  /// Tinte auf einer Kupferfläche (Übergang der v2-Komponenten, 7,7:1).
  static const Color onReward = Color(0xFF161614);

  // --- Hoher Kontrast (3.6) --------------------------------------------------------
  /// `control` wird `text1` 70 % (≥ 4,5:1), Kartenrand `text1` 40 % in 1,5 dp.
  static const double controlHcAlpha = 0.70;
  static const double cardBorderHcAlpha = 0.40;
}

/// Beschreibung eines Textstils (Brief v3 3.2). Größe und Zeilenhöhe in sp.
class TypeSpec {
  const TypeSpec(
    this.family,
    this.size,
    this.lineHeight,
    this.weight, {
    this.letterSpacingEm = 0,
    this.maxTextScale,
  });

  final String family;
  final double size;
  final double lineHeight;
  final int weight;
  final double letterSpacingEm;

  /// Höchste Systemschrift-Skalierung, mit der dieser Stil mitwächst (Brief
  /// 3.2: nur `boardNumber`, `counter`, `cardTitle` bis 1,3). `null`: wächst
  /// bis 200 % und mehr mit.
  final double? maxTextScale;
}

/// Textstile des Briefs v3, 3.2: Barlow und Barlow Condensed (SIL OFL 1.1,
/// statische TTF), Gewichte 400 bis 600, keine Kursive, Ziffern tabellarisch.
abstract final class TypeScale {
  static const String barlow = 'Barlow';
  static const String barlowCondensed = 'BarlowCondensed';

  /// Untergrenzen aus Brief 3.2: nichts unter 13 sp, Gewichte 400 bis 600.
  static const double minFontSize = 13;
  static const int minFontWeight = 400;
  static const int maxFontWeight = 600;

  /// Grenze der Skalierung für `boardNumber`, `counter`, `cardTitle` und die
  /// Leistenlabels (Brief 3.2).
  static const double limitedTextScale = 1.3;

  // --- Condensed (Zahlen, Titel) ---------------------------------------------
  static const TypeSpec boardNumber = TypeSpec(
    barlowCondensed,
    56,
    56,
    600,
    maxTextScale: limitedTextScale,
  );

  /// Tafelzahlen bei 320 dp Breite (AN-1, Brief 9: 44 sp).
  static const TypeSpec boardNumberCompact = TypeSpec(
    barlowCondensed,
    44,
    44,
    600,
    maxTextScale: limitedTextScale,
  );

  /// Zahl im Abschluss (Brief 3.2: „Abschluss 44/48“).
  static const TypeSpec resultNumber = TypeSpec(
    barlowCondensed,
    44,
    48,
    600,
    maxTextScale: limitedTextScale,
  );
  static const TypeSpec counter = TypeSpec(
    barlowCondensed,
    96,
    96,
    600,
    maxTextScale: limitedTextScale,
  );
  static const TypeSpec titleXL = TypeSpec(barlowCondensed, 36, 40, 600);
  static const TypeSpec cardTitle = TypeSpec(
    barlowCondensed,
    40,
    44,
    600,
    maxTextScale: limitedTextScale,
  );
  static const TypeSpec title = TypeSpec(barlowCondensed, 24, 28, 600);
  static const TypeSpec rowLabel = TypeSpec(barlowCondensed, 20, 24, 600);

  /// Nummern der Übungsliste (Brief 3.2: 28/28).
  static const TypeSpec rowNumber = TypeSpec(barlowCondensed, 28, 28, 600);

  // --- Barlow (Text) ----------------------------------------------------------
  static const TypeSpec heading = TypeSpec(barlow, 17, 22, 600);
  static const TypeSpec body = TypeSpec(barlow, 16, 22, 400);
  static const TypeSpec bodyStrong = TypeSpec(barlow, 16, 22, 500);
  static const TypeSpec button = TypeSpec(barlow, 17, 22, 600);
  static const TypeSpec secondary = TypeSpec(barlow, 14, 20, 400);
  static const TypeSpec meta = TypeSpec(barlow, 13, 16, 500);

  // --- Zusatz-Tokens aus den Komponenten des Briefs (Plan AN-1) -----------------
  // Zeilenhöhen, die der Brief nicht nennt, sind Annahmen (Größe + 4).

  /// `MapLabel`: Titel 15/20 (`heading`-Familie), Zeile 2 13/16.
  static const TypeSpec mapLabelTitle = TypeSpec(barlow, 15, 20, 600);
  static const TypeSpec mapLabelLine = TypeSpec(barlow, 13, 16, 400);

  /// `StatCell`-Einheit: Condensed 18/20, 500.
  static const TypeSpec statUnit = TypeSpec(barlowCondensed, 18, 20, 500);

  /// `FinaleCard`: Zahl 28 (Zeilenhöhe Annahme 32).
  static const TypeSpec finaleNumber = TypeSpec(barlowCondensed, 28, 32, 600);

  /// Session: Gesamtzeit Condensed 20 (Zeilenhöhe Annahme 24).
  static const TypeSpec sessionTotal = TypeSpec(barlowCondensed, 20, 24, 600);

  /// `CodeField`: Condensed 28 (Zeilenhöhe Annahme 32).
  static const TypeSpec codeField = TypeSpec(barlowCondensed, 28, 32, 600);

  /// Physio-Kernwert: Condensed 26 (Zeilenhöhe Annahme 30).
  static const TypeSpec physioValue = TypeSpec(barlowCondensed, 26, 30, 600);

  // --- Übergangs-Stile der v2-Komponenten (Größe wie bisher, Schrift v3) -------
  // Entfallen mit V3-8; neue Komponenten nutzen sie nicht.
  static const TypeSpec display = TypeSpec(barlowCondensed, 36, 38, 600);
  static const TypeSpec titleHeader = TypeSpec(barlowCondensed, 30, 32, 600);
  static const TypeSpec counterUnit = TypeSpec(barlowCondensed, 30, 30, 600);
  static const TypeSpec numeral = TypeSpec(barlowCondensed, 28, 30, 600);
  static const TypeSpec numeralSmall = TypeSpec(barlowCondensed, 18, 24, 600);
  static const TypeSpec numeralLarge = TypeSpec(barlowCondensed, 24, 28, 600);
  static const TypeSpec label = TypeSpec(barlow, 13, 16, 500);
  static const TypeSpec caption = TypeSpec(barlow, 13, 16, 500);
  static const TypeSpec chip = TypeSpec(barlow, 13, 16, 500);
  static const TypeSpec bubble = TypeSpec(barlow, 14.5, 20, 400);
  static const TypeSpec segment = TypeSpec(barlow, 16, 22, 400);
  static const TypeSpec segmentSelected = TypeSpec(barlow, 16, 22, 600);
}

/// Blur-Budget und Weichzeichnung (Brief 3.5).
abstract final class BlurTokens {
  /// Obergrenze: höchstens 3 gleichzeitig sichtbare `BackdropFilter` je
  /// Screen (Leiste, Kopf-Karte, Manny-Knopf).
  static const int maxPerScreen = 3;

  /// Übergangswert der Bestandsflächen (Blase, Sheet), bis F2-R2 sie ersetzt.
  static const double sigma = 16;

  /// Leiste (Ruhe und Aktiv): σ 30.
  static const double navSigma = 30;

  /// Kopf-Karte: σ 24.
  static const double headerSigma = 24;
}

/// Bewegung (Brief v3 3.5): **eine** Kurve, drei Dauern, Feier höchstens
/// 1200 ms; keine Federn, Hüpfer oder Dauerschleifen.
abstract final class MotionTokens {
  /// Druck, Umschalter.
  static const Duration fast = Duration(milliseconds: 120);

  /// Menüs, Sheets erscheinen.
  static const Duration base = Duration(milliseconds: 200);

  /// Eintritt, Fortschritt füllt sich.
  static const Duration slow = Duration(milliseconds: 320);

  /// Obergrenze der Feier insgesamt.
  static const Duration celebrate = Duration(milliseconds: 1200);

  /// Die Zahl der Tafel zählt höchstens so lange hoch.
  static const Duration countUp = Duration(milliseconds: 600);

  /// Die eine Kurve der App: `Cubic(0.22, 1, 0.36, 1)`.
  static const Curve curve = Cubic(0.22, 1, 0.36, 1);

  /// Druck-Skalierung (Brief 3.5).
  static const double pressedScale = 0.98;

  /// Übergang (V3-8 entfernt): Überblendung der Welt an einer Phasengrenze.
  static const Duration worldFade = Duration(minutes: 30);

  /// Die Welt bzw. der Himmel wird im Hintergrund minütlich neu berechnet
  /// (nie animiert).
  static const Duration worldTick = Duration(minutes: 1);

  /// Zeit ohne Interaktion, nach der die v2-Leiste in die Ruhe zurückkehrt
  /// (Übergang, V3-8 entfernt).
  static const Duration navRestDelay = Duration(seconds: 2);

  // Fortschrittskreis eines laufenden Vorgangs: sichtbar erst nach dieser
  // Verzögerung (Erratum E-3, Löschen-Dialog UI-52).
  static const Duration busyDelay = Duration(milliseconds: 300);

  // Reduzierte Bewegung: höchstens `fast`.
  static const Duration reducedMax = fast;
  // Schiebung Onboarding-Seitenwechsel und Vollbild-Routen (dp).
  static const double routeSlide = 24;
  // Schiebung Sprechblase, Snackbar (dp).
  static const double bubbleSlide = 8;
}

abstract final class SnackbarTokens {
  /// Brief v2, 4: „Eingetragen. Rückgängig“ bleibt 6 s stehen.
  static const Duration standard = Duration(seconds: 6);
  static const Duration short = Duration(seconds: 4);
  static const Duration medium = Duration(seconds: 5);
  static const Duration long = Duration(seconds: 8);
  // Aktion rutscht ab dieser Textskalierung unter den Text (Ergänzung 1, 4).
  static const double actionBelowTextScale = 1.3;
}
