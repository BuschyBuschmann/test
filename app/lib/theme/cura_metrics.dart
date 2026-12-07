// Abstände, Radien, Größen und Schatten (Design-Brief v3 3.3/3.4). Die Werte
// stehen hier nur als Ablage der Brief-Werte (Plan 14, MINOR-6); es sind keine
// neuen Design-Tokens.
import 'package:flutter/painting.dart';

import 'tokens.dart';

/// Raster 4 dp (Brief v3 3.3): Skala 4, 8, 12, 16, 20, 24, 32, 40, 48, 64;
/// Seitenrand 16 dp. Abstände in Gruppen 8 bis 12, zwischen Gruppen 16 bis 24,
/// zwischen Abschnitten 24 bis 32.
abstract final class CuraSpace {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;
  static const double s12 = 48;
  static const double s16 = 64;

  /// Die ganze Skala des Rasters (für Tests).
  static const List<double> scale = <double>[
    4,
    8,
    12,
    16,
    20,
    24,
    32,
    40,
    48,
    64,
  ];

  /// Seitenrand.
  static const double pageMargin = 16;

  /// Abstand zwischen Nachrichten (Ergänzung 2, 2.2) und zwischen Blöcken
  /// gleichen Autors.
  static const double messageGap = 20;
  static const double blockGap = 8;

  /// Snackbar: Abstand über der Button-Gruppe (Ergänzung 2, 3.1/UI-41).
  static const double snackbarGap = 12;
}

/// Radien (Brief v3 3.3): Kästchen, Tag, Chip 6; Segment innen 7 (Rahmen 10,
/// Innenabstand 4, verschachtelt); Knopf, Eingabe, Zeile 10; Karte 12; Sheet
/// oben 20; Übungskarte (D) 28. Pillenform nur für die Segmentleiste.
abstract final class CuraRadius {
  /// Kästchen, Tag, Chip.
  static const double tile = 6;

  /// Segment innen (im Rahmen [segmentFrame], Innenabstand [segmentPadding]).
  static const double segmentInner = 7;
  static const double segmentFrame = 10;
  static const double segmentPadding = 4;

  /// Knopf, Eingabe, Zeile.
  static const double control = 10;
  static const double card = 12;

  /// Sheet oben.
  static const double sheet = 20;

  /// Übungskarte (Heute D).
  static const double exerciseCard = 28;

  /// Pillenform: nur die Segmentleiste (3 dp hoch).
  static const double pill = 999;

  // Dialog, Snackbar und Hinweise (Brief 4).
  static const double dialog = 12;
  static const double snackbar = 10;
  static const double notice = 12;

  static const double imageTile = 18;
  static const double chipInner = 12;
  static const double bubble = 20; // Sprechblase und Chat-Blasen
  static const double bubbleCorner = 6; // Ecke zur Absenderseite
  static const double composer = 28; // Eingabeleiste
}

abstract final class CuraSize {
  // Touch-Ziele (Brief v3 3.3): ≥ 48 × 48 dp, Abstand ≥ 8 dp; die Hit-Area
  // darf größer sein als die Optik (Kästchen 32 sichtbar, 48 tippbar).
  static const double touchTarget = 48;
  static const double minTargetGap = 8;

  // --- Brief v3, 3.3: Höhen --------------------------------------------------
  /// Primärknopf 56, Sekundärknopf und Textknopf 48.
  static const double primaryButton = 56;
  static const double secondaryButton = 48;

  /// Listenzeile: Übung 64, Einstellungen 56.
  static const double exerciseRow = 64;
  static const double settingsRow = 56;

  /// Spielplan-Zeile 48, aktuelle Woche 72, gesperrt 44.
  static const double scheduleRow = 48;
  static const double scheduleRowCurrent = 72;
  static const double scheduleRowLocked = 44;

  /// Leiste (`BottomNav`) 80 dp inklusive Safe Area unten.
  static const double bottomNavHeight = 80;

  /// Kästchen (`DayBox`) sichtbar 32 dp (Hit 48), Segmentleiste 4 bis 6 dp.
  static const double dayBox = 32;
  static const double segmentBarMin = 4;
  static const double segmentBarMax = 6;
  static const double segmentGapV3 = 4;

  /// Leiste: 72 dp hoch, 14 dp Seitenabstand, 24 dp unten plus Safe Area;
  /// Tab 62 × 56 dp (Physio 76 × 56); Schleier darunter 150 dp.
  static const double navBarHeight = 72;

  /// Seitenleiste Physio am Rechner ab 840 dp Breite, 240 dp breit; Inhalt
  /// bis 1200 dp.
  static const double sideNavBreakpoint = 840;
  static const double sideNavWidth = 240;
  static const double physioContentMaxWidth = 1200;

  /// Zähler-Orb 150 dp, Bildkachel der Übungszeile 56 dp, Profil-Zeile ≥ 56.
  static const double counterOrb = 150;
  static const double listRowMinHeight = 56;

  /// Schalter-Spur und -Knopf (Darstellung): Spur 52 × 32, Knopf 24.
  static const double switchTrackWidth = 52;
  static const double switchTrackHeight = 32;
  static const double switchKnob = 24;
  static const double switchTrackPadding = 4;

  static const double chipHeight = 48; // Chip/Segment
  static const double textFieldHeight = 56;

  /// `CodeField` (Ergänzung 2, 1.3): Höhe 68 dp; die Schrift skaliert nur bis
  /// 130 % (wie die Zähler-Zahl).
  static const double codeFieldHeight = 68;
  static const double codeFieldMaxTextScale = 1.3;
  static const double codeFieldLetterSpacing = 2;

  /// Bis zu dieser Schriftskalierung steht der Primärknopf des Code-Starts fest
  /// unten, darüber am Ende des Scrollinhalts (Brief v3 7.1, V2-87).
  static const double fixedActionsMaxTextScale = 1.3;

  static const double unitBoss = 92;

  static const double outlookDash = 6;
  static const double outlookDashGap = 4;

  /// Luft auf gemessene Textbreiten (Gleitkomma-Rundung): sonst bricht der Text
  /// im Widget in eine weitere Zeile um.
  static const double measureSlack = 1;

  /// Ab dieser Textskalierung steht die Blase über Manny statt rechts daneben
  /// (rechts bliebe kaum Breite für den Text).
  static const double bubbleAboveTextScale = 1.5;

  // Manny (Brief-Ergänzung 1, 6.2): Leinwand des Körpers 158 x 193 dp (1x),
  // Kopf 110 x 110 dp; unten 8 dp Rand, die Figur steht auf der Fußlinie.
  // Kein Bild wird größer als seine Leinwand dargestellt.
  static const double mannyBodyWidth = 158;
  static const double mannyBodyHeight = 193;
  static const double mannyHeadCanvas = 110;
  static const double mannyBottomMargin = 8;

  /// Darstellungsgrößen (Leinwandhöhe): Pfad 88 (Figur ca. 80), Onboarding
  /// Name-Schritt 120, Auswahlkarten höchstens 190.
  static const double mannyPathHeight = 88;

  /// Kein Manny-Kopf kleiner als 40 dp (6.5); die Scheibe misst `Kopf / 0,86`.
  static const double mannyHeadMin = 40;

  static const double mannyChoiceStackedImage = 120;

  /// Manny im Leerzustand „Plan noch nicht da“ (Ergänzung 2, A5).
  static const double mannyEmptyState = 120;
  static const double mannyChoiceStackBelowWidth = 360;
  static const double mannyChoiceStackAboveTextScale = 1.3;

  static const double mannyHitMargin = 8;

  static const double bubblePaddingVertical = 12;
  static const double bubblePaddingHorizontal = 16;

  static const double avatar = 48;

  /// Der große Titel im Kopf (`title`, „Nachrichten“) skaliert bis 150 % mit:
  /// bei 200 % auf 320 dp bräche er mitten im Wort (A-U3, B3). Umbrüche nur an
  /// Wortgrenzen, nichts wird abgeschnitten.
  static const double headerTitleMaxTextScale = 1.5;

  // Zeilen und Längen.
  static const double lineLengthMax = 560; // Zeilenlänge und ContentFrame
  static const double contactRowMin = 72;

  // Schwellen.
  static const double bubbleWidthFactor = 0.80;
  static const double textScaleScrollAlong = 1.5;

  /// K6: unter dieser verfügbaren Höhe (Route ohne Systemleisten und ohne
  /// Tastatur) scrollen Hinweiskarte, Hinweiszeile und Disclaimer mit.
  static const double chatScrollAlongMaxHeight = 400;

  /// Onboarding (A-U3 B1): ab Textskalierung 1,5 oder bei einer Resthöhe
  /// (Route ohne Systemleisten und ohne Tastatur) unter 400 dp wandert der
  /// Kopf (Zurück, Fortschritt) als erstes Element in die Scrollfläche.
  static const double onboardingHeaderScrollMaxHeight = 400;

  /// Routen-Schiebung (Vollbild-Routen, Onboarding-Seitenwechsel).
  static const double routeSlide = MotionTokens.routeSlide;

  // Karten, Dialog, Hinweise, Sheet (Brief 5, Ergänzung 1).
  static const double cardPadding = 16;

  /// Dialog: unter dieser Höhe (Bildschirm abzüglich Rand, Safe Area und
  /// Tastatur) scrollt der ganze Dialog samt Buttons statt nur sein Inhalt;
  /// sonst bliebe für Felder bei eingeblendeter Tastatur kein Platz.
  static const double dialogCompactMaxHeight = 420;

  /// Ab dieser Textskalierung (F-4) scrollt der ganze Dialog samt Buttons
  /// (`compact`), der Titel skaliert höchstens mit [headerTitleMaxTextScale],
  /// Dialog-Buttons zeigen kein Symbol mehr und der Seitenrand der
  /// Knöpfe sinkt von `s6` auf `s4`.
  static const double textScaleDialogCompact = 1.5;
  static const double dialogMaxWidth = 400;
  static const double sheetMaxHeightFraction = 0.90;

  /// Griff oben am Sheet (Brief 4).
  static const double sheetHandleWidth = 36;
  static const double sheetHandleHeight = 4;

  /// Abstand zwischen Bildschirmoberkante und Sheet-Oberkante (Mindestwert).
  /// Auf hohen Bildschirmen ohne Tastatur ist die 90-%-Grenze ohnehin knapper.
  static const double sheetTopClearance = 64;

  /// Verfügbare Höhe (Bildschirm abzüglich Tastatur) unter der das Sheet den
  /// ganzen Platz nimmt und sein Kopf mit dem Inhalt scrollt (kleines Gerät mit
  /// Tastatur, Querformat; gleiche Schwelle wie Onboarding und Chat). Der
  /// Fuß mit der Hauptaktion bleibt fest.
  static const double sheetCompactAvailHeight = 440;
  // Wischgeste des Sheets (A-36): Schließen ab 30 % der Höhe oder bei einem
  // Fling über 700 dp/s nach unten.
  static const double sheetCloseFraction = 0.30;
  static const double sheetFlingVelocity = 700;
  static const double choiceCardMinHeight = 64;

  // Linien und Ränder (dp).
  static const double hairline = 1;

  /// Bezugsgröße (1 sp), an der ein `TextScaler` den Skalierungsfaktor liefert:
  /// `scaler.scale(CuraSize.textScaleUnit)`. Bewusst nicht `hairline`: Das ist
  /// eine Linienstärke und könnte sich unabhängig davon ändern.
  static const double textScaleUnit = 1;
  static const double controlBorder = 1.5;
  static const double selectedBorder = 2;

  /// Fokusring (Brief 3.2): 3 dp Tinte mit 2 dp Außenrand in der Gegenfarbe.
  static const double focusRingWidth = 3;
  static const double focusRingOuterWidth = 2;
  static const double focusRingGap = 2;
}

/// Schatten (Brief v3 3.4). Farben aus `tokens.dart`.
abstract final class CuraShadow {
  /// Brief v3 3.4: Im hellen Thema haben nur schwebende Elemente (Sheet,
  /// Dialog, Eisberg-Karte, Labels über dem Bild) einen Schatten
  /// `0 1px 2px #161614 8 %` bzw. `0 8px 24px #161614 10 %`; im dunklen Thema
  /// gibt es keine Schatten (Flächenstufen und Haarlinien).
  static List<BoxShadow> floatingSmall({required bool dark}) => dark
      ? const <BoxShadow>[]
      : <BoxShadow>[
          BoxShadow(
            color: Moss.text1Light.withValues(alpha: 0.08),
            offset: const Offset(0, 1),
            blurRadius: 2,
          ),
        ];
  static List<BoxShadow> floatingLarge({required bool dark}) => dark
      ? const <BoxShadow>[]
      : <BoxShadow>[
          BoxShadow(
            color: Moss.text1Light.withValues(alpha: 0.10),
            offset: const Offset(0, 8),
            blurRadius: 24,
          ),
        ];
}
