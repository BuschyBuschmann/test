// Maße und Alphas der v3-Basiskomponenten (Design-Brief v3 4, 3.3; V3-2).
// Ablage der Brief-Werte, die `cura_metrics.dart` nicht schon nennt. Außerhalb
// von `lib/theme/` gilt KONVENTIONEN Regel 1.
import 'cura_metrics.dart' show CuraSize, CuraSpace;

abstract final class CuraDim {
  /// Hälfte (Radius einer Segmentleiste = halbe Höhe).
  static const double half = 0.5;

  // Knöpfe (Brief 4): Start-Feld 40 dp, Symbol 20 dp.
  static const double startBox = 40;
  static const double buttonPaddingH = 16;
  static const double buttonGap = 12;

  // Wert in der Einstellungszeile: höchstens die halbe Zeilenbreite.
  static const double settingsValueMaxShare = 0.5;

  // Start-Dreieck ohne Feld im Knopf der Übungskarte (Heute D).
  static const double inlineStartIcon = 20;
  // Ladeansicht (Brief 8): Platzhalter in Form der Inhalte; Zeile 64 dp,
  // Karte 160 dp.
  static const double loadingRowHeight = 64;
  static const double loadingCardHeight = 160;
  // Chat (Brief 7.10): Blasen Radius 12, Ecke zur Absenderseite 4 dp; Manny-
  // Avatar im Verlauf 40 dp; Ungelesen-Feld mindestens 20 dp.
  static const double bubbleCorner = 4;
  static const double unreadBadge = 20;
  // Onboarding (Brief 6): Manny 112 dp breit über der Karte.
  static const double mannyOnboardingWidth = 112;
  // Fortschrittskreis im Knopf (Erratum E-3, Löschen läuft).
  static const double progressSize = 20;
  static const double progressStroke = 2.5;

  // Haken-Feld der Wahlkarte (24) und der Gesichter-Kachel (20), Haken 16.
  static const double checkField = 24;
  static const double checkFieldSmall = 20;
  static const double checkGlyph = 16;

  // Rand der Wahlkarte: 2 dp, gewählt 3 dp.
  static const double choiceBorder = 2;
  static const double choiceBorderSelected = 3;
  static const double choiceInset = 8;

  // Segmented: sichtbare Segmenthöhe 40 dp (Hit 48).
  static const double segmentVisible = 40;

  // Segmented senkrecht (Radio-Zeilen) ab dieser Textskalierung oder wenn ein
  // Label nicht in sein Segment passt (nie mitten im Wort umbrechen).
  static const double segmentedVerticalFromScale = 1.3;
  static const double segmentedRowVisible = 48;

  // Leiste: Balken 32 × 3 dp, Symbol 24, Zähler-Feld mindestens 18 dp.
  static const double navBarWidth = 32;
  static const double navBarHeight = 3;
  static const double navBadge = 18;
  static const double navContentMin = 56;
  static const double navLabelMaxScale = 1.3;

  // Avatar 40/48 dp, Initialen wachsen bis 130 %.
  static const double avatarSmall = 40;
  static const double avatarLarge = 48;

  /// Profilkopf (Brief 7.11): Avatar 56 dp.
  static const double profileAvatar = 56;
  static const double avatarMaxScale = 1.3;

  // Hinweiskarte: Symbolfeld 32 dp.
  static const double noticeIconField = 32;

  // Chips: sichtbar 32 dp, Hit 48.
  static const double chipHeight = 32;

  /// Symbol des Worts „gekürzt“ in der Meta der Übungskarte.
  static const double metaTagIcon = 16;
  static const double chipPaddingH = 10;

  // Tafel: Haarlinien zwischen den Zellen `onLead` 14 %, offene Segmente
  // `onLead` 30 % (Brief 3.1, 4).
  static const double boardDividerAlpha = 0.14;
  static const double openOnLeadAlpha = 0.30;
  static const double boardPaddingTop = 16;
  static const double starUnderSegment = 12;

  // Termin- und Einstellungszeile: Symbol 20 dp.
  static const double rowIcon = 20;

  // Gesichter der Bewertungsskala (Brief 4): 32 dp, Strich 1,75 dp, Augen
  // 2,5 dp, bei Hohem Kontrast Strich 2,25 dp.
  static const double faceSize = 32;
  static const double faceStroke = 1.75;
  static const double faceStrokeHc = 2.25;

  // Zeilen: Zahl `rowLabel` 28, Bildkachel 48 (Brief 4).
  static const double imageTile = 48;

  // Mini-Vorschauen der Ansichtswahl (Brief 5.2, `v4d-profil-darstellung`):
  // 64 dp hoch; Tafel mit 40 dp Moosband, Spielplan mit drei Balken, Eisberg
  // mit Wasserband 10 dp und Dreieck zwischen 20 und 80 % der Breite.
  static const double previewHeight = 64;
  static const double previewBoardBand = 40;
  static const double previewBar = 8;
  static const double previewBarGap = 6;
  static const double previewSea = 10;
  static const double previewPeakTop = 0.12;
  static const double previewBaseLeft = 0.2;
  static const double previewBaseRight = 0.8;
  static const double previewStroke = 1;
  static const List<double> previewBarWidths = <double>[0.8, 0.6, 0.65];

  // Spielplan (Brief 4, 7.5, 9; V3-5). Kästchen 32 dp sichtbar (Hit 48), Ring
  // der heutigen Einheit 2 dp mit 2 dp Abstand, Säulen 48 dp (unter
  // [scheduleCompactBelowWidth] 36 dp, Brief 9), Manny 52 dp breit.
  static const double scheduleStroke = 2;
  static const double scheduleRingGap = 2;
  static const double scheduleBoxToday = 40;
  static const double scheduleLabelWidth = 80;

  /// Säule: Hit-Area 48 dp plus 8 dp Abstand (UI-V3-66; der Brief nennt 48 dp
  /// und für 320 dp 36 dp, das ließe die Ziele aneinanderstoßen).
  static const double scheduleColumn = 56;

  /// Breite der Tabelle (Bildschirm minus 2 x 16 dp), unter der die Zeilen
  /// zweizeilig sind: Wochenlabel über den Kästchen (Bildschirm unter 360 dp).
  static const double scheduleCompactBelowWidth = 328;
  static const double scheduleInset = 8;

  /// Zeilenhöhe der Tabelle: Hit-Area 48 dp plus 4 dp Rand oben und unten, so
  /// bleiben 8 dp zwischen den Zeilen.
  static const double scheduleRowHeight = 56;
  static const double scheduleBar = 4;
  static const double scheduleMannyWidth = 52;

  /// Ab dieser Textskalierung steht der Status unter dem Wochenlabel und die
  /// Tafel läuft mit der Liste (Brief 9).
  static const double scheduleStackFromScale = 1.5;

  /// Unter dieser Bildschirmhöhe (dp) scrollt die Tafel des Spielplans mit.
  static const double scheduleBoardAlongBelowHeight = 640;

  /// Die Spaltenköpfe wachsen höchstens bis 130 %: Ausrichtung über den
  /// Säulen (Brief 3.2, UI-V3-34).
  static const double columnHeadMaxScale = 1.3;

  /// Die aktuelle Woche steht beim Öffnen im oberen Drittel der Liste.
  static const double listAnchor = 1 / 3;
  static const double goalStarSmall = 10;
  static const double seasonField = 32;
  static const double seasonFieldRadius = 4;
  static const double seasonPhaseGap = 12;
  static const double finaleSymbol = 40;
  static const double lockIcon = 16;

  /// Zusätzlicher Platz unter der Liste, solange ein Hinweis steht: der Inhalt
  /// lässt sich dann unter dem Hinweis wegscrollen (kein Inhalt dauerhaft
  /// verdeckt).
  static const double hintReserve = 144;

  // -------------------------------------------------------------------------
  // Eisberg je Phase (Brief 7.6, E-V3-1, E-V3-4; V3-6). Geometrie der Szene in
  // `iceberg_route.dart`.
  // -------------------------------------------------------------------------

  /// Reiterreihe: Fläche `card` 90 % über dem Himmel, Reiter 40 dp sichtbar
  /// (Treffer 48 dp über den Rahmen-Innenabstand), 8 dp zwischen den Treffern.
  static const double tabFrameAlpha = 0.9;
  static const double tabGap = 8;
  static const double tabIcon = 14;
  static const double tabPaddingH = 4;

  /// Engste Stufe der Reiterbreite (nur mit `meta`, nur wenn sonst umgebrochen
  /// würde): Innenabstand links und rechts sowie Abstand Symbol zu Text. 2 dp
  /// liegen nicht auf der `CuraSpace`-Skala und sind ein eigenes Reiter-Maß.
  static const double tabPaddingHTight = 2;
  static const double tabGapTight = 2;

  /// Abstände im Kopf über dem Himmel.
  static const double icebergHeaderTop = 8;

  /// Manny im Eisberg 54 dp breit (Brief 6), auf der Scholle 76 dp (h6).
  static const double icebergMannyWidth = 54;
  static const double floeMannyWidth = 76;

  /// Scholle: Meereslinie 56 dp über der Karte unten (h6), Platz der Scholle
  /// unter der Meereslinie.
  static const double floeSeaAboveCard = 56;
  static const double floeBelowSea = 36;

  /// Label (Plakette): Innenabstand 6/10, Rand im Hohen Kontrast 2 dp.
  static const double mapLabelPadV = 6;
  static const double mapLabelPadH = 10;
  static const double hcEdge = 2;

  /// Label mit ↷ (E-V3-7, 3.3; Mockup `v4i-ausgelassene-phase`, `.lab`):
  /// Symbol 16 dp vor dem Titel, 6 dp Abstand, Plakette höchstens 170 dp
  /// breit; der Titel bricht dann auf zwei Zeilen um.
  static const double mapLabelIcon = 16;
  static const double mapLabelIconGap = 6;
  static const double mapLabelMaxWidth = 170;

  /// Ab dieser Textskalierung ersetzt die Liste der Meilensteine die Labels
  /// (Brief 9: Labels wachsen bis 130 %).
  static const double mapLabelMaxScale = 1.3;

  /// Bleibt zwischen festem Kopf und fester Karte weniger Szene sichtbar
  /// (320 × 568), scrollen Kopf, Szene und Karte gemeinsam (Brief 9).
  static const double icebergMinVisibleScene = 240;

  /// Karte unten: Knopf „Starten“ 48 dp hoch.
  static const double icebergStartHeight = 48;

  /// Überblendung beim Reiterwechsel mit „Bewegung reduzieren“ (≤ 120 ms).
  static const double fadeFrom = 0;
}

/// Maße von Heute (Design-Brief v3 6, 7.2, 7.3, 9; V3-7).
abstract final class CuraTodayDim {
  /// Ab dieser Textskalierung entfällt der Chip „Leichtere Variante“ an der
  /// Übungszeile (die Meta-Zeile nennt die Variante schon).
  static const double lighterChipHideFromScale = 1.5;

  /// Manny auf der Tafel (Heute A): Breite und Überstand über der Unterkante.
  static const double boardMannyWidth = 84;
  static const double boardMannyOverlap = 48;

  /// Manny auf der Übungskarte (Heute D): Breite und Überstand über der
  /// Kartenkante; auf schmalen Geräten kleiner und im Fluss (ohne Überstand).
  static const double cardMannyWidth = 124;
  static const double cardMannyCompactWidth = 88;
  static const double cardMannyOverlap = 12;

  /// Zwei Kartenkanten hinter der Übungskarte: Versatz je Kante und Anzahl.
  static const double stackEdgeOffset = 6;
  static const int stackEdgeCount = 2;

  /// Innenabstand der Übungskarte (Brief 4).
  static const double cardPadding = 20;

  /// Breite der Nummernspalte der Übungszeile.
  static const double rowNumberWidth = 32;

  /// Balken am Rand der markierten Zeile („als Nächstes“).
  static const double nextBar = 4;

  /// Ab dieser Textskalierung wandert der Startknopf ans Ende des Inhalts.
  static const double buttonAlongFromScale = 1.3;

  /// Unter dieser Breite (dp) bzw. ab dieser Textskalierung steht Manny auf
  /// der Übungskarte klein und im Fluss.
  static const double cardCompactBelowWidth = 360;

  /// Platzhalter beim Laden: Höhen (statisch).
  static const double loadingBoard = 220;
  static const double loadingRow = 64;
  static const double loadingCard = 280;

  /// Breite der Segmentleiste in der Wochenziel-Zeile von Heute D.
  static const double goalBarWidth = 112;

  /// Mindestgeschwindigkeit (dp/s) eines Wischens auf der Übungskarte.
  static const double swipeMinVelocity = 300;

  /// Sternfeld in der Zelle „Wochenziel geschafft“.
  static const double goalReachedField = 32;
}

/// Maße der Session (Design-Brief v3, Ergänzung 4 [E-V3-8], 1.1, 2.1, 4.1,
/// 5.2; F2-5b2). Werte aus dem Brief, soweit `CuraSize`/`CuraDim` sie nicht
/// schon nennen.
abstract final class CuraSessionDim {
  /// Arbeitsfläche (Zähler, Zeit, Satzpause, Pausiert): Höhe mindestens 160,
  /// Radius 28, in allen Zuständen dieselben Außenmaße.
  static const double surfaceMinHeight = 160;
  static const double surfaceRadius = 28;
  static const double surfacePadding = 12;

  /// Rand der Fläche im Zustand „Pausiert“ und Symbol 16 dp in der Zeile.
  static const double pausedBorder = 2;
  static const double iconInline = 16;

  /// Abhakfeld der Packliste: Trefferfläche 48 dp, Feld 32 dp (`DayBox`).
  static const double checkHit = 48;

  /// Zeilen der `secondary`-Zeile, die die Fläche immer reserviert (die
  /// Satzpause zeigt zwei), damit der Hauptknopf nie springt (UI-L4-2).
  static const int surfaceSecondaryLines = 2;

  /// „−1“ neben der Fläche: 64 dp breit, gleiche Höhe.
  static const double minusWidth = 64;

  /// Übungsbild (Illustration): 112 dp hoch, ab Fensterhöhe < 700 dp 88, ab
  /// < 600 dp oder ab 130 % Schrift 64.
  static const double imageHeight = 112;
  static const double imageHeightMid = 88;
  static const double imageHeightSmall = 64;

  /// Mindesthöhe des Bildes bei Schrift ab 190 % (ein Foto bliebe sonst ein
  /// Streifen).
  static const double imageHeightLarge = 120;
  static const double imageLargeFromScale = 1.9;
  static const double imageMidBelowHeight = 700;
  static const double imageSmallBelowHeight = 600;
  static const double imageIconSize = 40;

  /// Kopf und Knopfreihen umbrechen unter dieser Breite bzw. ab dieser
  /// Textskalierung (130 %).
  static const double compactBelowWidth = 360;
  static const double stackFromScale = 1.3;

  /// Segmentleiste der Session: 6 dp hoch (= `CuraSize.segmentBarMax`).
  static const double segmentHeight = CuraSize.segmentBarMax;

  /// Haken-Feld in „Übung geschafft“ (40 dp, `ink`).
  static const double doneField = 40;

  /// Manny: Packliste 84 dp, leere Packliste 120 dp, Schmerz melden 96 dp.
  static const double mannyPack = 84;
  static const double mannyPackEmpty = 120;
  static const double mannyPain = 96;

  /// Zeilen: Packliste mindestens 56, Tauschen-Sheet 64.
  static const double packRowMin = 56;
  static const double swapRowMin = 64;

  /// Takt der Anzeige (Gesamtzeit, Restzeit); die Zeit selbst kommt aus der
  /// Uhr, nie aus dem Takt (Plan 3).
  static const Duration tick = Duration(seconds: 1);

  /// Wartezeit in „Übung geschafft“ bis zur nächsten Übung (Brief 2.1:
  /// 1,2 s; keine Animation, auch bei „Bewegung reduzieren“).
  static const Duration doneHold = Duration(milliseconds: 1200);

  /// Gesamtzeit im Kopf: „Gesamtzeit, N Minuten“ auf volle Minuten.
  static const int secondsPerMinute = 60;
  static const int secondsPerHour = 3600;
  static const int millisPerSecond = 1000;

  /// Restzeit-Marke „noch 10 Sekunden“ (Millisekunden).
  static const int tenSecondsMs = 10000;
}

/// Timer und Zähler im Übungsdetail (Ergänzung 4, Abschnitt 10; F2-5d): die
/// Fläche ist kleiner als in der Session (Radius 12 = `CuraRadius.card`,
/// Höhe mindestens 96, Zahl in `cardTitle`), die `secondary`-Zeile bleibt
/// einzeilig reserviert.
abstract final class CuraDetailDim {
  static const double surfaceMinHeight = 96;
  static const int surfaceSecondaryLines = 1;
}

/// Maße des Check-ups nach der Einheit, des Heute-Eintrags und des Abschlusses
/// (Ergänzung 4, Abschnitte 6 bis 8; F2-5c2).
abstract final class CuraCheckupDim {
  /// Gesicht der Bewertung (Brief v3 4): 32 dp, Strich im Hohen Kontrast 2,25.
  static const double faceSize = 32;
  static const double faceStrokeHc = 2.25;

  /// Kachel der Bewertung: mindestens 65 × 80 dp; als Zeile 56 dp hoch.
  static const double tileMinWidth = 65;
  static const double tileMinHeight = 80;
  static const double rowMinHeight = 56;

  /// Kachel der Vierfachwahl und Zeile der Gründe: 48 dp hoch.
  static const double stepHeight = 48;

  /// Unter dieser Breite (dp) oder ab dieser Skalierung stehen die Stufen als
  /// Zeilen.
  static const double stackBelowWidth = 360;
  static const double stackFromScale = 1.3;

  /// Fußbereich fest am Sheet-Ende ab dieser Höhe (dp), sonst im Scrollinhalt.
  static const double footerFixedMinHeight = 640;

  /// Eintrag „Wie lief dein Training?“ auf Heute.
  static const double entryHeight = 68;

  /// Inhaltshöhe des Eintrags innerhalb der Kartenränder.
  static const double entryInnerHeight = entryHeight - 2 * CuraSpace.s2;

  /// Symbol „übersprungen“ neben dem Wort.
  static const double skipGlyph = 14;

  /// Manny im Abschluss.
  static const double mannyHeight = 176;

  /// Belohnungsfeld im Abschluss.
  static const double rewardField = 56;

  /// Zellen der Zahlenzeile stehen ab dieser Skalierung untereinander.
  static const double cellsStackFromScale = 1.6;

  /// `PainSlider` (Ergänzung 5, 3.3): Spur 8 dp hoch, Griff 28 dp (Treffer
  /// 48), Rand des Griffs 2 dp, 11 Marken (0 bis 10) 2 × 6 dp unter der Spur.
  static const double painTrack = 8;
  static const double painThumb = 28;
  static const double painThumbBorder = 2;
  static const double painTickWidth = 2;
  static const double painTickHeight = 6;
  static const int painMax = 10;

  /// Schrittweite von Seite hoch/runter am Griff (Pfeiltasten: 1).
  static const int painPageStep = 2;

  /// Die Zahl des Reglers wächst höchstens bis 130 % Schrift.
  static const double painNumberMaxScale = 1.3;

  /// Mindesthöhe des Skalenbereichs im Sheet (Höhe des Schmerz-Reglers bei
  /// 100 % Schrift mit Fragetext), damit die Fußknöpfe beim Fragewechsel nicht
  /// springen. Ein Test hält sie gegen die gemessene Höhe.
  static const double dailyScaleAreaMinHeight = 244;

  /// Rand des festen Hinweises (`NoticeCard fixedHint`): 2 dp `text1` zu 70 %.
  static const double fixedHintBorder = 2;
  static const double fixedHintBorderAlpha = 0.7;
}

/// Maße der Seite „Frage an meinen Physio“ (Ergänzung 5, Abschnitt 7).
abstract final class CuraQuestionDim {
  /// Mindesthöhe des Eingabefeldes; es wächst bis [fieldMaxLines] Zeilen.
  static const double fieldMinHeight = 92;
  static const int fieldMaxLines = 6;

  /// Eintrag der Liste: mindestens 64 dp hoch.
  static const double entryMinHeight = 64;

  /// Ab 90 % der Höchstlänge steht „noch N Zeichen“ (Zeichen).
  static const double hintFromShare = 0.9;

  /// Unter dieser Breite stehen Hinweis und Zähler untereinander.
  static const double stackBelowWidth = 360;
}

/// Maße des Physio-Bereichs (Brief E-V3-10, 1 bis 8). Schwellen der Breite
/// (840 dp Seitenleiste, 1200 dp Inhalt) stehen in `CuraSize`.
abstract final class CuraPhysioDim {
  /// Wartezeit, bevor die Trefferzahl der Suche angesagt wird.
  static const Duration searchAnnounceDelay = Duration(milliseconds: 400);

  /// Seitenrand ab der Seitenleiste (Handy: `CuraSpace.pageMargin`).
  static const double pageMarginWide = 24;

  /// Zwischen 600 und 839 dp bleibt es eine Spalte, höchstens so breit.
  static const double singleColumnMax = 640;

  /// Ab dieser Breite (und unter [wideMaxTextScale]) gilt die Tabelle bzw.
  /// das Zweispalten-Layout.
  static const double tableFromWidth = 1024;

  /// Mehrspaltig nur bei Schrift unter 130 %.
  static const double wideMaxTextScale = 1.3;

  // Anmeldung: Karte 400 dp, oben bündig bei 15 % der Höhe.
  static const double loginCardWidth = 400;
  static const double loginTopShare = 0.15;
  static const double signOutButtonWidth = 200;

  // Seitenleiste: Zeile 48 dp Hit (Optik 40), Balken 3 dp links.
  static const double sideNavRowVisible = 40;
  static const double sideNavBarWidth = 3;

  /// Seitenleistenbreite wächst mit der Schrift: [CuraSize.sideNavWidth] bis
  /// Faktor [sideNavGrowFrom], [sideNavWidthMax] ab [sideNavGrowTo], dazwischen
  /// linear. Bei 200 % bleibt so Platz für „Patienten“ ohne Umbruch im Wort.
  static const double sideNavWidthMax = 280;
  static const double sideNavGrowFrom = 1.3;
  static const double sideNavGrowTo = 1.5;

  /// Symbol der Seitenleistenzeile wächst höchstens bis 32 dp mit (sonst
  /// nähme es bei 200 % 40 dp von der Zeilenbreite).
  static const double sideNavIconMaxScaled = 32;

  /// Breite der Seitenleiste bei Schriftfaktor [textScale].
  static double sideNavWidthFor(double textScale) {
    final double t =
        ((textScale - sideNavGrowFrom) / (sideNavGrowTo - sideNavGrowFrom))
            .clamp(0.0, 1.0);
    return CuraSize.sideNavWidth +
        (sideNavWidthMax - CuraSize.sideNavWidth) * t;
  }

  // Seitenpanel (FormPanel ab 840 dp): 400 dp, unter 1200 dp Breite 360 dp.
  static const double panelWidth = 400;

  /// Unter dieser Fensterbreite steht der Zusatz einer Auswahlzeile (Chip)
  /// unter dem Text.
  static const double choiceStackBelow = 360;
  static const double panelWidthNarrow = 360;
  static const double panelNarrowBelow = 1200;

  // Warnmarker: Höhe 28, Rand 2 dp, Symbol 16 dp.
  static const double warnMarkerHeight = 28;
  static const double warnMarkerBorder = 2;
  static const double warnMarkerIcon = 16;

  // Auswahlzeile (Radio): Zeile 56 dp, Feld 24 dp.
  static const double choiceRowHeight = 56;
  static const double radioField = 24;
  static const double radioDot = 12;

  // Patientenzeile und Tabelle.
  static const double patientRowMin = 64;
  static const double tableHeadHeight = 40;
  // Spalten der Tabelle (Brief 6.2 nennt 280/160/240/160 dp; neben der
  // Seitenleiste bleiben bei 1024 dp nur 736 dp, deshalb sind die festen
  // Spalten schmaler und die Tabelle gilt erst ab genug Inhaltsbreite).
  static const double colPatient = 240;
  static const double colInjuryMin = 160;
  static const double colLastAppointment = 140;
  static const double colWarning = 220;
  static const double colMainPhysio = 140;
  static const double colChevron = 48;
  static const double colGap = 12;
  static const double searchHeight = 48;

  /// Schmaler als dies stehen Filter und „Aktualisieren“ unter dem Suchfeld der
  /// Übungsliste (sonst bliebe dem Feld zu wenig Platz zum Tippen).
  static const double exSearchRowMin = 360;

  // Ladezustand: fünf statische Zeilen, Ring nach 300 ms.
  static const int loadingRows = 5;
  static const double loadingRowHeight = 64;

  // Skip-Link.
  static const double skipLinkHeight = 48;

  // Akte-Pflege (Brief 10.3): vergangene Termine zeigen höchstens so viele,
  // der Rest hinter „Alle anzeigen“.
  static const int recordPastVisible = 5;

  // Patientenseite: Spalten ab 1024 dp.
  static const double pageColumnGap = 16;

  /// Code der Zugangsanzeige: Abstand der Zeichen.
  static const double codeLetterSpacing = 2;

  /// Kachel des QR-Codes (Brief 7.3): 264 dp, darin Ruhezone von vier Modulen
  /// ringsum; der Code selbst wird nie kleiner als [qrMinSize].
  static const double qrTile = 264;
  static const int qrQuietModules = 4;
  static const double qrMinSize = 200;

  /// Breite des Formulars „Neuer Patient“ am Rechner.
  static const double newPatientFormWidth = 480;

  // Plan-Editor (Brief E-V3-10, 9): Ziehgriff 48 dp, Zeile mindestens 64 dp,
  // Variante 16 dp eingerückt, Spalten ab 1024 dp mit 24 dp Abstand.
  static const double planGrip = 48;
  static const double planRowMin = 64;
  static const double planRowIndent = 16;
  static const double planColumnGap = 24;

  /// Breite der Nummer im Phasenkopf („1“ in Condensed 28).
  static const double planPhaseNumber = 32;

  /// Zwei Zahlenfelder stehen ab dieser Breite nebeneinander (Brief 9.3).
  static const double planFieldPairMinWidth = 360;

  /// Drei Freischaltungs-Kacheln stehen ab dieser Breite nebeneinander.
  static const double planTilesRowMinWidth = 480;

  /// Ab dieser Fensterbreite (und unter [wideMaxTextScale]) steht rechts neben
  /// dem Plan die Spalte mit Katalog bzw. Position; ab [planSideWideMin] ist
  /// sie [planSideWidth] breit, darunter [planSideWidthNarrow].
  static const double planTwoColumnMin = 1024;
  static const double planSideWideMin = 1200;
  static const double planSideWidth = 400;
  static const double planSideWidthNarrow = 360;

  /// Ab dieser Breite der Plan-Spalte stehen „Nach oben“ und „Nach unten“ in
  /// der Zeile (E-V3-10a Nr. 7); darunter Griff, Tastatur und „Position“.
  static const double planRowMovesMin = 560;
  static const double planSaveWidth = 200;

  // Übungen (Brief E-V3-12, F2-9b3): Zeile der Liste 72 dp (Handy) bzw. 64 dp
  // (Tabelle), Bildkachel 48 dp (`CuraDim.imageTile`) mit 12 dp Abstand zum
  // Text, Spalten der Tabelle, Bildzeile 80 dp mit Vorschau 64 dp (56 dp ab
  // sehr schmalem Fenster), Bilder im Detail höchstens 280 dp, im Bild-Panel
  // 240 dp, Ladefläche 180 dp.
  static const double exerciseRowMin = 72;
  static const double exerciseTableRowMin = 64;
  static const double exerciseTileGap = 12;
  static const double colExerciseScope = 140;
  static const double colExerciseMaterialMax = 180;
  static const double colExercisePlace = 140;
  static const double colExerciseMin = 200;
  static const double imageRowMin = 80;
  static const double imageRowPreview = 64;
  static const double imageRowPreviewSmall = 56;
  static const double imageRowCompactBelow = 340;
  static const double imageViewMaxHeight = 280;

  /// Ab diesem Textfaktor steht der Hinzufügen-Knopf des Material-Felds unter
  /// dem Feld.
  static const double tokenFieldStackFromScale = 1.5;
  static const double imagePanelMaxHeight = 200;

  /// Unter dieser Fensterbreite läuft „Fertig“ des Bild-Panels mit dem Inhalt.
  static const double imagePanelFooterAlongBelow = 360;

  /// Unter dieser Fensterhöhe (Querformat, niedrige Fenster) läuft „Fertig“ des
  /// Bild-Panels ebenfalls mit dem Inhalt: Ein fester Fuß (Knopf 48 dp plus
  /// Abstände, rund 80 dp) nähme bei weniger als 480 dp mehr als ein Sechstel
  /// der Höhe, und mit Tastatur bliebe fast nichts für den Inhalt.
  static const double imagePanelFooterAlongBelowHeight = 480;
  static const double imageLoadingHeight = 180;

  /// Bildrahmen der Session-Ansicht in der Vorschau des Baukastens.
  static const double previewSessionImageHeight = 160;
  static const double imageStateIcon = 16;

  /// Rand eines Fotos im Hohen Kontrast: `text1` mit diesem Anteil.
  static const double imageBorderHcAlpha = 0.4;

  /// Hohe Kontraste der Ort-Kacheln: Rand `text1` mit diesem Anteil.
  static const double placeTileHcAlpha = 0.7;

  /// Chips des Materials: Optik 32 dp, Trefferfläche 48 dp (`CuraSize`).
  static const double chipVisible = 32;

  // Baukasten: Formular bis 616 dp, Vorschau rechts 400 dp (360 dp unter
  // 1200 dp Fensterbreite), Spaltenabstand 24 dp.
  static const double exerciseFormMax = 616;

  /// Schmalste Breite des Formulars neben der Vorschau (Brief 8, 7: „Formular
  /// flex, bis 616 dp“): ab hier stehen beide Spalten nebeneinander, sonst
  /// bleibt es bei einer Spalte mit Panel.
  static const double exerciseFormMin = 320;
  static const double exercisePreviewWidth = 400;
  static const double exercisePreviewWidthNarrow = 360;
  static const double exerciseColumnGap = 24;

  /// Zeilen der mehrzeiligen Felder (Beschreibung 4 bis 12, Kurzanleitung 2,
  /// Bildbeschreibung 2).
  static const int descriptionStartLines = 4;
  static const int descriptionGrowLines = 12;
  static const int shortStartLines = 2;
  static const int shortGrowLines = 4;
  static const int altStartLines = 2;
  static const int altGrowLines = 4;

  /// Tabelle der Übungen ab dieser Inhaltsbreite (feste Spalten plus Name).
  static const double exerciseTableMinWidth =
      colExerciseMin +
      colExerciseScope +
      colExerciseMaterialMax +
      colExercisePlace +
      colChevron +
      colGap * 4;

  /// Vorschaukarte: Innenabstand 12 dp (`CuraSpace.s3`).
  static const int previewListLines = 3;

  /// Höchstens so viele Vorschläge „Schon verwendet“.
  static const int materialSuggestionMax = 8;
}

/// Patientenübersicht (Brief E-V3-11, 1, 2, 4.2): Kacheln, Raster und die
/// Schmerzgrafik `PainBars`. Alle Maße stehen hier; Komponenten und Seiten
/// verwenden nur diese Werte.
abstract final class CuraOverviewDim {
  /// Drei Spalten ab dieser Fensterbreite (und unter 130 % Schrift).
  static const double threeColumnsFrom = 1024;

  /// Ab dieser Fensterbreite gelten die weiteren Maße (16 statt 12).
  static const double roomyFrom = 1200;

  /// Abstand zwischen Kacheln und Innenabstand der Kachel: Handy und ab
  /// [roomyFrom] 16, von 1024 bis 1199 dp 12.
  static const double gap = 16;
  static const double gapTight = 12;
  static const double tilePadding = 16;
  static const double tilePaddingTight = 12;

  /// Mindesthöhe einer Kachel beim ersten Laden (kein Springen des Rasters).
  static const double placeholderMinHeight = 120;

  /// Chevron oben rechts in der Kachel.
  static const double chevron = 20;

  /// Breite der Kernzahl (Condensed) bis zum folgenden Text.
  static const double coreGap = 4;

  // Schmerzgrafik: Höhe in der Kachel (Handy 48, Rechner 72 bis 120) und im
  // Detail (160); Lücke zwischen Säulen 4 dp, unter 300 dp Breite 2 dp.
  static const int painSlots = 30;
  static const double painMinHeightPhone = 48;
  static const double painMinHeightDesktop = 72;
  static const double painMaxHeightDesktop = 120;
  static const double painDetailHeight = 160;
  static const double painGap = 4;
  static const double painGapNarrow = 2;
  static const double painNarrowBelow = 300;
  static const double painBarRadius = 2;

  /// Ein Schmerzwert 0 ist ein Strich dieser Höhe.
  static const double painZeroHeight = 2;

  /// Strich unter der Grundlinie bei der jüngsten Säule (nicht nur Farbe).
  static const double painLeadMark = 3;

  /// Höchster Schmerzwert der Skala.
  static const int painMax = 10;

  /// Breite der Hilfslinien-Beschriftung im Detail.
  static const double painAxisLabelWidth = 24;

  /// Hilfslinien im Detail bei diesen Werten.
  static const List<int> painGuides = <int>[5, 10];

  /// Höchstbreite einer Spalte bei einspaltigem Aufbau.
  static const double singleColumnMax = 640;

  /// Zeilenzahl der Vorschau: Frage 2, Notiz 3.
  static const int questionPreviewLines = 2;
  static const int notePreviewLines = 3;
  static const double previewFlexMinWidth = 1;

  /// Fest sichtbare Zahl der Einträge in Detail-Listen vor „Alle anzeigen“.
  static const int detailWarningsVisible = 5;
  static const int detailCheckupsVisible = 7;
  static const int detailCheckupsMax = 30;
  static const int detailQuestionsDiscussedVisible = 5;
  static const int detailTrainingDaysVisible = 7;

  /// Zeilenabstand zwischen Wertzeilen.
  static const double valueLineGap = 4;

  /// Unter dieser Fensterbreite stehen „Historie“ und „Plan bearbeiten“
  /// untereinander (auch ab 130 % Schrift).
  static const double buttonsStackBelow = 360;

  /// Notizfeld (Brief 4.7): mindestens 92 dp, wächst bis 8 Zeilen.
  static const double noteFieldMinHeight = 92;
  static const int noteFieldStartLines = 3;
  static const int noteFieldMaxLines = 8;

  /// Abstand zwischen dem Seitenende und der Snackbar, solange sie steht
  /// (zusätzlich zu ihrer Höhe).
  static const double snackbarClearance = 12;
}
