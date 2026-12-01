// Textstile als `ThemeExtension` (Design-Brief v3 3.2): Barlow und Barlow
// Condensed als statische TTF, Gewichte 400 bis 600, Ziffern tabellarisch.
// Jeder Stil setzt `fontFamily`, `fontSize`, `height`, `fontWeight` und
// `FontFeature.tabularFigures`. Stile tragen keine Farbe, außer `segment` und
// `segmentSelected` (Übergang); die Farbe setzt die Komponente aus
// `CuraColors`.
//
// Die Stile der v2-Komponenten (`display`, `titleHeader`, `numeral` …) bleiben
// als Übergangs-Aliase mit v3-Schrift bis V3-8 bestehen.
import 'package:flutter/material.dart';

import 'cura_colors.dart';
import 'tokens.dart';

/// Gewicht (400 bis 600) als [FontWeight].
FontWeight fontWeightOf(int weight) =>
    FontWeight.values.firstWhere((FontWeight w) => w.value == weight);

/// Stil zu einer Beschreibung. Ziffern sind tabellarisch (Brief 3.2).
TextStyle textStyleFromSpec(TypeSpec spec, {Color? color}) {
  return TextStyle(
    fontFamily: spec.family,
    fontSize: spec.size,
    height: spec.lineHeight / spec.size,
    fontWeight: fontWeightOf(spec.weight),
    letterSpacing: spec.letterSpacingEm == 0
        ? null
        : spec.letterSpacingEm * spec.size,
    color: color,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );
}

/// Skalierung für [spec]: Stile mit Grenze (`boardNumber`, `counter`,
/// `cardTitle`) wachsen höchstens bis [TypeSpec.maxTextScale] mit, alle
/// anderen mit der Systemschrift (Brief 3.2).
TextScaler textScalerFor(TypeSpec spec, TextScaler system) {
  final double? max = spec.maxTextScale;
  if (max == null) return system;
  return system.clamp(maxScaleFactor: max);
}

@immutable
class CuraTypography extends ThemeExtension<CuraTypography> {
  const CuraTypography({
    required this.boardNumber,
    required this.boardNumberCompact,
    required this.resultNumber,
    required this.counter,
    required this.titleXL,
    required this.cardTitle,
    required this.title,
    required this.rowLabel,
    required this.rowNumber,
    required this.heading,
    required this.body,
    required this.bodyStrong,
    required this.button,
    required this.secondary,
    required this.meta,
    required this.mapLabelTitle,
    required this.mapLabelLine,
    required this.statUnit,
    required this.finaleNumber,
    required this.sessionTotal,
    required this.codeField,
    required this.physioValue,
    required this.display,
    required this.titleHeader,
    required this.counterUnit,
    required this.numeral,
    required this.numeralSmall,
    required this.numeralLarge,
    required this.label,
    required this.caption,
    required this.chip,
    required this.bubble,
    required this.segment,
    required this.segmentSelected,
  });

  factory CuraTypography.from(CuraColors colors) {
    return CuraTypography(
      boardNumber: textStyleFromSpec(TypeScale.boardNumber),
      boardNumberCompact: textStyleFromSpec(TypeScale.boardNumberCompact),
      resultNumber: textStyleFromSpec(TypeScale.resultNumber),
      counter: textStyleFromSpec(TypeScale.counter),
      titleXL: textStyleFromSpec(TypeScale.titleXL),
      cardTitle: textStyleFromSpec(TypeScale.cardTitle),
      title: textStyleFromSpec(TypeScale.title),
      rowLabel: textStyleFromSpec(TypeScale.rowLabel),
      rowNumber: textStyleFromSpec(TypeScale.rowNumber),
      heading: textStyleFromSpec(TypeScale.heading),
      body: textStyleFromSpec(TypeScale.body),
      bodyStrong: textStyleFromSpec(TypeScale.bodyStrong),
      button: textStyleFromSpec(TypeScale.button),
      secondary: textStyleFromSpec(TypeScale.secondary),
      meta: textStyleFromSpec(TypeScale.meta),
      mapLabelTitle: textStyleFromSpec(TypeScale.mapLabelTitle),
      mapLabelLine: textStyleFromSpec(TypeScale.mapLabelLine),
      statUnit: textStyleFromSpec(TypeScale.statUnit),
      finaleNumber: textStyleFromSpec(TypeScale.finaleNumber),
      sessionTotal: textStyleFromSpec(TypeScale.sessionTotal),
      codeField: textStyleFromSpec(TypeScale.codeField),
      physioValue: textStyleFromSpec(TypeScale.physioValue),
      display: textStyleFromSpec(TypeScale.display),
      titleHeader: textStyleFromSpec(TypeScale.titleHeader),
      counterUnit: textStyleFromSpec(TypeScale.counterUnit),
      numeral: textStyleFromSpec(TypeScale.numeral),
      numeralSmall: textStyleFromSpec(TypeScale.numeralSmall),
      numeralLarge: textStyleFromSpec(TypeScale.numeralLarge),
      label: textStyleFromSpec(TypeScale.label),
      caption: textStyleFromSpec(TypeScale.caption),
      chip: textStyleFromSpec(TypeScale.chip),
      bubble: textStyleFromSpec(TypeScale.bubble),
      segment: textStyleFromSpec(TypeScale.segment, color: colors.text2),
      segmentSelected: textStyleFromSpec(
        TypeScale.segmentSelected,
        color: colors.text1,
      ),
    );
  }

  /// Condensed 56/56, Zahlen der Anzeigetafel (Skalierung bis 130 %).
  final TextStyle boardNumber;

  /// Condensed 44/44, Tafelzahlen bei 320 dp Breite (AN-1).
  final TextStyle boardNumberCompact;

  /// Condensed 44/48, Zahl im Abschluss.
  final TextStyle resultNumber;

  /// Condensed 96/96, Wiederholungszähler (Skalierung bis 130 %).
  final TextStyle counter;

  /// Condensed 36/40, Screentitel.
  final TextStyle titleXL;

  /// Condensed 40/44, Übungsname auf der Karte (Skalierung bis 130 %).
  final TextStyle cardTitle;

  /// Condensed 24/28, Kartentitel, Sheet-Titel.
  final TextStyle title;

  /// Condensed 20/24, „Woche 4“ im Spielplan.
  final TextStyle rowLabel;

  /// Condensed 28/28, Nummern der Übungsliste.
  final TextStyle rowNumber;

  /// Barlow 17/22, 600, Zwischenüberschriften.
  final TextStyle heading;

  /// Barlow 16/22, 400.
  final TextStyle body;

  /// Barlow 16/22, 500.
  final TextStyle bodyStrong;

  /// Barlow 17/22, 600.
  final TextStyle button;

  /// Barlow 14/20, 400.
  final TextStyle secondary;

  /// Barlow 13/16, 500: Spaltenköpfe, Leistenlabels, Chips.
  final TextStyle meta;

  /// Barlow 15/20, 600: `MapLabel`-Titel.
  final TextStyle mapLabelTitle;

  /// Barlow 13/16, 400: `MapLabel`-Zeile 2.
  final TextStyle mapLabelLine;

  /// Condensed 18/20, 500: Einheit der `StatCell`.
  final TextStyle statUnit;

  /// Condensed 28: Zahl der `FinaleCard`.
  final TextStyle finaleNumber;

  /// Condensed 20: Gesamtzeit der Session.
  final TextStyle sessionTotal;

  /// Condensed 28: `CodeField`.
  final TextStyle codeField;

  /// Condensed 26: Physio-Kernwert.
  final TextStyle physioValue;

  /// Übergang (v2): Condensed 36/38.
  final TextStyle display;

  /// Übergang (v2): Condensed 30/32.
  final TextStyle titleHeader;

  /// Übergang (v2): Condensed 30/30.
  final TextStyle counterUnit;

  /// Übergang (v2): Condensed 28/30.
  final TextStyle numeral;

  /// Übergang (v2): Condensed 18/24.
  final TextStyle numeralSmall;

  /// Übergang (v2): Condensed 24/28.
  final TextStyle numeralLarge;

  /// Übergang (v2): Barlow 13/16, ohne Sperrung.
  final TextStyle label;

  /// Übergang (v2): Barlow 13/16.
  final TextStyle caption;

  /// Übergang (v2): Barlow 13/16.
  final TextStyle chip;

  /// Übergang (v2): Barlow 14,5/20.
  final TextStyle bubble;

  /// Übergang (v2): Barlow 16/22, 400.
  final TextStyle segment;

  /// Übergang (v2): Barlow 16/22, 600.
  final TextStyle segmentSelected;

  /// Alle Stile mit Namen (für Typo-Tafel und Tests).
  Map<String, TextStyle> get all => <String, TextStyle>{
    'boardNumber': boardNumber,
    'boardNumberCompact': boardNumberCompact,
    'resultNumber': resultNumber,
    'counter': counter,
    'titleXL': titleXL,
    'cardTitle': cardTitle,
    'title': title,
    'rowLabel': rowLabel,
    'rowNumber': rowNumber,
    'heading': heading,
    'body': body,
    'bodyStrong': bodyStrong,
    'button': button,
    'secondary': secondary,
    'meta': meta,
    'mapLabelTitle': mapLabelTitle,
    'mapLabelLine': mapLabelLine,
    'statUnit': statUnit,
    'finaleNumber': finaleNumber,
    'sessionTotal': sessionTotal,
    'codeField': codeField,
    'physioValue': physioValue,
    'display': display,
    'titleHeader': titleHeader,
    'counterUnit': counterUnit,
    'numeral': numeral,
    'numeralSmall': numeralSmall,
    'numeralLarge': numeralLarge,
    'label': label,
    'caption': caption,
    'chip': chip,
    'bubble': bubble,
    'segment': segment,
    'segmentSelected': segmentSelected,
  };

  static final CuraTypography light = CuraTypography.from(CuraColors.light);
  static final CuraTypography dark = CuraTypography.from(CuraColors.dark);
  static final CuraTypography lightHighContrast = CuraTypography.from(
    CuraColors.lightHighContrast,
  );
  static final CuraTypography darkHighContrast = CuraTypography.from(
    CuraColors.darkHighContrast,
  );

  static CuraTypography of(BuildContext context) {
    final CuraTypography? t = Theme.of(context).extension<CuraTypography>();
    assert(
      t != null,
      'CuraTypography fehlt im Theme (CuraTheme.build nutzen).',
    );
    return t!;
  }

  @override
  CuraTypography copyWith({
    TextStyle? boardNumber,
    TextStyle? boardNumberCompact,
    TextStyle? resultNumber,
    TextStyle? counter,
    TextStyle? titleXL,
    TextStyle? cardTitle,
    TextStyle? title,
    TextStyle? rowLabel,
    TextStyle? rowNumber,
    TextStyle? heading,
    TextStyle? body,
    TextStyle? bodyStrong,
    TextStyle? button,
    TextStyle? secondary,
    TextStyle? meta,
    TextStyle? mapLabelTitle,
    TextStyle? mapLabelLine,
    TextStyle? statUnit,
    TextStyle? finaleNumber,
    TextStyle? sessionTotal,
    TextStyle? codeField,
    TextStyle? physioValue,
    TextStyle? display,
    TextStyle? titleHeader,
    TextStyle? counterUnit,
    TextStyle? numeral,
    TextStyle? numeralSmall,
    TextStyle? numeralLarge,
    TextStyle? label,
    TextStyle? caption,
    TextStyle? chip,
    TextStyle? bubble,
    TextStyle? segment,
    TextStyle? segmentSelected,
  }) {
    return CuraTypography(
      boardNumber: boardNumber ?? this.boardNumber,
      boardNumberCompact: boardNumberCompact ?? this.boardNumberCompact,
      resultNumber: resultNumber ?? this.resultNumber,
      counter: counter ?? this.counter,
      titleXL: titleXL ?? this.titleXL,
      cardTitle: cardTitle ?? this.cardTitle,
      title: title ?? this.title,
      rowLabel: rowLabel ?? this.rowLabel,
      rowNumber: rowNumber ?? this.rowNumber,
      heading: heading ?? this.heading,
      body: body ?? this.body,
      bodyStrong: bodyStrong ?? this.bodyStrong,
      button: button ?? this.button,
      secondary: secondary ?? this.secondary,
      meta: meta ?? this.meta,
      mapLabelTitle: mapLabelTitle ?? this.mapLabelTitle,
      mapLabelLine: mapLabelLine ?? this.mapLabelLine,
      statUnit: statUnit ?? this.statUnit,
      finaleNumber: finaleNumber ?? this.finaleNumber,
      sessionTotal: sessionTotal ?? this.sessionTotal,
      codeField: codeField ?? this.codeField,
      physioValue: physioValue ?? this.physioValue,
      display: display ?? this.display,
      titleHeader: titleHeader ?? this.titleHeader,
      counterUnit: counterUnit ?? this.counterUnit,
      numeral: numeral ?? this.numeral,
      numeralSmall: numeralSmall ?? this.numeralSmall,
      numeralLarge: numeralLarge ?? this.numeralLarge,
      label: label ?? this.label,
      caption: caption ?? this.caption,
      chip: chip ?? this.chip,
      bubble: bubble ?? this.bubble,
      segment: segment ?? this.segment,
      segmentSelected: segmentSelected ?? this.segmentSelected,
    );
  }

  @override
  CuraTypography lerp(ThemeExtension<CuraTypography>? other, double t) {
    if (other is! CuraTypography) return this;
    return CuraTypography(
      boardNumber: TextStyle.lerp(boardNumber, other.boardNumber, t)!,
      boardNumberCompact: TextStyle.lerp(
        boardNumberCompact,
        other.boardNumberCompact,
        t,
      )!,
      resultNumber: TextStyle.lerp(resultNumber, other.resultNumber, t)!,
      counter: TextStyle.lerp(counter, other.counter, t)!,
      titleXL: TextStyle.lerp(titleXL, other.titleXL, t)!,
      cardTitle: TextStyle.lerp(cardTitle, other.cardTitle, t)!,
      title: TextStyle.lerp(title, other.title, t)!,
      rowLabel: TextStyle.lerp(rowLabel, other.rowLabel, t)!,
      rowNumber: TextStyle.lerp(rowNumber, other.rowNumber, t)!,
      heading: TextStyle.lerp(heading, other.heading, t)!,
      body: TextStyle.lerp(body, other.body, t)!,
      bodyStrong: TextStyle.lerp(bodyStrong, other.bodyStrong, t)!,
      button: TextStyle.lerp(button, other.button, t)!,
      secondary: TextStyle.lerp(secondary, other.secondary, t)!,
      meta: TextStyle.lerp(meta, other.meta, t)!,
      mapLabelTitle: TextStyle.lerp(mapLabelTitle, other.mapLabelTitle, t)!,
      mapLabelLine: TextStyle.lerp(mapLabelLine, other.mapLabelLine, t)!,
      statUnit: TextStyle.lerp(statUnit, other.statUnit, t)!,
      finaleNumber: TextStyle.lerp(finaleNumber, other.finaleNumber, t)!,
      sessionTotal: TextStyle.lerp(sessionTotal, other.sessionTotal, t)!,
      codeField: TextStyle.lerp(codeField, other.codeField, t)!,
      physioValue: TextStyle.lerp(physioValue, other.physioValue, t)!,
      display: TextStyle.lerp(display, other.display, t)!,
      titleHeader: TextStyle.lerp(titleHeader, other.titleHeader, t)!,
      counterUnit: TextStyle.lerp(counterUnit, other.counterUnit, t)!,
      numeral: TextStyle.lerp(numeral, other.numeral, t)!,
      numeralSmall: TextStyle.lerp(numeralSmall, other.numeralSmall, t)!,
      numeralLarge: TextStyle.lerp(numeralLarge, other.numeralLarge, t)!,
      label: TextStyle.lerp(label, other.label, t)!,
      caption: TextStyle.lerp(caption, other.caption, t)!,
      chip: TextStyle.lerp(chip, other.chip, t)!,
      bubble: TextStyle.lerp(bubble, other.bubble, t)!,
      segment: TextStyle.lerp(segment, other.segment, t)!,
      segmentSelected: TextStyle.lerp(
        segmentSelected,
        other.segmentSelected,
        t,
      )!,
    );
  }
}
