// Semantische Farb-Tokens als `ThemeExtension` (Design-Brief v3 3.1 „Moos“).
// Komponenten lesen Farben ausschließlich über `CuraColors.of(context)`.
//
// Vier Varianten: [light], [dark] und je eine Variante „Hoher Kontrast“
// ([lightHighContrast], [darkHighContrast], Brief 3.6). „Hoher Kontrast“ gilt
// nur noch bei der Systemoption (`MediaQuery.highContrast`); den App-Schalter
// „Transparenz reduzieren“ gibt es nicht mehr.
//
// Die Rollen des Briefs sind die gespeicherten Felder (`page`, `card`,
// `raised`, `hair`, `text1` … `scrim`). Darunter stehen **Übergangs-Aliase**
// mit den Namen der v2-Tokens (`bg`, `accent`, `statusError`, `gold` …), damit
// die v2-Komponenten bis V3-8 weiterlaufen; sie zeigen auf v3-Werte und
// entfallen mit V3-8 (neue Komponenten nutzen sie nicht).
import 'package:flutter/material.dart';

import 'tokens.dart';

@immutable
class CuraColors extends ThemeExtension<CuraColors> {
  const CuraColors({
    required this.brightness,
    required this.highContrast,
    required this.page,
    required this.card,
    required this.raised,
    required this.hair,
    required this.text1,
    required this.text2,
    required this.text3,
    required this.control,
    required this.lead,
    required this.leadStrong,
    required this.onLead,
    required this.onLead2,
    required this.leadText,
    required this.board,
    required this.boardNum,
    required this.boardText2,
    required this.ink,
    required this.onInk,
    required this.reward,
    required this.rewardText,
    required this.error,
    required this.catPhysio,
    required this.catArzt,
    required this.scrim,
    required this.cardBorder,
  });

  /// Helles oder dunkles Thema.
  final Brightness brightness;

  /// Variante „Hoher Kontrast“ (Systemoption).
  final bool highContrast;

  /// Seitengrund.
  final Color page;

  /// Karten, Leiste, Sheets, Dialoge: immer opak.
  final Color card;

  /// Segmente, Eingaben, gewählte Zeile, Belohnungsfeld im Dunkel.
  final Color raised;

  /// Haarlinien, Kartenrand (`text1` 10 % bzw. 9 %).
  final Color hair;

  final Color text1;
  final Color text2;

  /// Nur Meta und Bildunterschriften.
  final Color text3;

  /// Leere Felder und Bedienränder (≥ 3:1). Hoher Kontrast: `text1` 70 %.
  final Color control;

  /// Leitfarbe als Fläche (Tafel hell, Übungskarte, Abschlusskarte).
  final Color lead;

  /// Leere Saisonfelder auf der Tafel (hell). Im Dunkel nennt der Brief
  /// keinen Wert (Annahme: `raised`, „card + raised“).
  final Color leadStrong;
  final Color onLead;
  final Color onLead2;

  /// Leitfarbe als Text, Symbol, Segment, Haken-Kreis, Route.
  final Color leadText;

  /// Fläche der Anzeigetafel (hell `lead`, dunkel `card`).
  final Color board;
  final Color boardNum;
  final Color boardText2;

  /// Dunkle Füllung: erledigte Kästchen, Primärknopf, gewählte Zeit.
  final Color ink;
  final Color onInk;

  /// Kupfer: Stern, Pokal, Flamme, **nur** auf `ink` (hell) bzw. `raised` oder
  /// `card` (dunkel).
  final Color reward;

  /// Kupfer als Text auf hellen Flächen, falls nötig.
  final Color rewardText;
  final Color error;
  final Color catPhysio;
  final Color catArzt;
  final Color scrim;

  /// Kartenrand: Haarlinie, im Hohen Kontrast `text1` 40 % (1,5 dp).
  final Color cardBorder;

  bool get isDark => brightness == Brightness.dark;

  /// Termin Übung = Leitfarbe als Text.
  Color get catUebung => leadText;

  /// Termin Frist = `error`.
  Color get catFrist => error;

  /// Fokusring: 3 dp `text1`, 2 dp Außenrand `card`.
  Color get focus => text1;
  Color get focusOuter => card;

  static Color _a(Color base, double alpha) => base.withValues(alpha: alpha);

  /// Baut eine Variante aus den Paletten (Brief 3.1, 3.6).
  static CuraColors build({
    required Brightness brightness,
    bool highContrast = false,
  }) {
    final bool dark = brightness == Brightness.dark;
    final Color text1 = dark ? Moss.text1Dark : Moss.text1Light;
    final Color card = dark ? Moss.cardDark : Moss.cardLight;
    final Color lead = dark ? Moss.leadDark : Moss.leadLight;
    final Color raised = dark ? Moss.raisedDark : Moss.raisedLight;
    return CuraColors(
      brightness: brightness,
      highContrast: highContrast,
      page: dark ? Moss.pageDark : Moss.pageLight,
      card: card,
      raised: raised,
      hair: _a(text1, dark ? Moss.hairDarkAlpha : Moss.hairLightAlpha),
      text1: text1,
      text2: highContrast ? text1 : (dark ? Moss.text2Dark : Moss.text2Light),
      text3: highContrast ? text1 : (dark ? Moss.text3Dark : Moss.text3Light),
      control: highContrast
          ? _a(text1, Moss.controlHcAlpha)
          : (dark ? Moss.controlDark : Moss.controlLight),
      lead: lead,
      leadStrong: dark ? raised : Moss.leadStrongLight,
      onLead: Moss.onLead,
      onLead2: Moss.onLead2,
      leadText: dark ? Moss.leadTextDark : Moss.leadTextLight,
      board: dark ? Moss.boardDark : lead,
      boardNum: dark ? Moss.boardNumDark : Moss.boardNumLight,
      boardText2: dark ? Moss.boardText2Dark : Moss.boardText2Light,
      ink: dark ? Moss.inkDark : Moss.inkLight,
      onInk: dark ? Moss.onInkDark : Moss.onInkLight,
      reward: Moss.reward,
      rewardText: dark ? Moss.rewardTextDark : Moss.rewardTextLight,
      error: dark ? Moss.errorDark : Moss.errorLight,
      catPhysio: dark ? Moss.catPhysioDark : Moss.catPhysioLight,
      catArzt: dark ? Moss.catArztDark : Moss.catArztLight,
      scrim: dark
          ? _a(Moss.scrimDark, Moss.scrimDarkAlpha)
          : _a(Moss.scrimLight, Moss.scrimLightAlpha),
      cardBorder: highContrast
          ? _a(text1, Moss.cardBorderHcAlpha)
          : _a(text1, dark ? Moss.hairDarkAlpha : Moss.hairLightAlpha),
    );
  }

  static final CuraColors light = build(brightness: Brightness.light);
  static final CuraColors dark = build(brightness: Brightness.dark);

  /// Hoher Kontrast (Brief 3.6): `text2`/`text3` werden `text1`, `control`
  /// wird `text1` 70 %, Karten bekommen 1,5 dp Rand `text1` 40 %.
  static final CuraColors lightHighContrast = build(
    brightness: Brightness.light,
    highContrast: true,
  );
  static final CuraColors darkHighContrast = build(
    brightness: Brightness.dark,
    highContrast: true,
  );

  /// Variante nach Thema und Kontrast.
  static CuraColors variant(
    Brightness brightness, {
    bool highContrast = false,
  }) {
    if (brightness == Brightness.dark) {
      return highContrast ? darkHighContrast : dark;
    }
    return highContrast ? lightHighContrast : light;
  }

  static CuraColors of(BuildContext context) {
    final CuraColors? colors = Theme.of(context).extension<CuraColors>();
    assert(
      colors != null,
      'CuraColors fehlt im Theme (CuraTheme.build nutzen).',
    );
    return colors!;
  }

  // ===========================================================================
  // Übergangs-Aliase der v2-Tokens (bis V3-8). Zeigen auf v3-Werte.
  // ===========================================================================

  /// v2 `bg` = `page`.
  Color get bg => page;

  /// v2 `surfaceOpaque` = `card` (immer opak).
  Color get surfaceOpaque => card;

  /// v2 `borderHair` = `hair`.
  Color get borderHair => hair;

  /// v2 `controlBorder` = `control`.
  Color get controlBorder => control;

  /// v2 `borderControl` = `control`; `borderControlHc` = `text1` 70 %
  /// (Rand im Hohen Kontrast, 3.6).
  Color get borderControl => control;
  Color get borderControlHc => text1.withValues(alpha: Moss.controlHcAlpha);

  /// v2 `cardFillTop`/`cardFillBottom` = `card`.
  Color get cardFillTop => card;
  Color get cardFillBottom => card;

  /// v2 `statusError` = `error`.
  Color get statusError => error;

  /// v2 Mandarine, nur Füllung: jetzt die Leitfarbe `lead`.
  Color get accent => lead;
  Color get accentTop => lead;
  Color get accentSoft => lead.withValues(alpha: 0.16);

  /// Gedrückte Füllung: `lead` mit 12 % Schwarz.
  Color get accentPressed => Color.alphaBlend(const Color(0x1F000000), lead);
  Color get onAccent => onLead;
  Color get accentText => leadText;

  /// v2 Freeze-Symbol = `catPhysio`.
  Color get streakFreeze => catPhysio;

  /// v2 `gold`/`onGold` (Fortschritt, Ziel): jetzt Kupfer mit dunkler Tinte.
  Color get gold => reward;
  Color get onGold => Moss.onReward;

  /// v2 Chips (Übergang; V3-2 ersetzt sie durch Chips nach Brief 4).
  Color get chipNeutralFill => _a(
    isDark ? Palette.cardLight : text1,
    isDark ? Palette.chipNeutralDarkAlpha : Palette.chipNeutralLightAlpha,
  );
  Color get chipSuccessFill =>
      isDark ? Palette.chipSuccessFillDark : Palette.chipSuccessFillLight;
  Color get chipSuccessText =>
      isDark ? Palette.chipSuccessTextDark : Palette.chipSuccessTextLight;
  Color get chipWarnFill =>
      isDark ? Palette.chipWarnFillDark : Palette.chipWarnFillLight;
  Color get chipWarnText =>
      isDark ? Palette.chipWarnTextDark : Palette.chipWarnTextLight;

  /// v2 Fokusring-Namen.
  Color get focusRing => focus;
  Color get focusRingOuter => focusOuter;

  /// Blur der v2-Glasflächen (nur bis V3-8; im Hohen Kontrast aus).
  bool get blurEnabled => !highContrast;

  /// Dekor der v2-Welt (nur bis V3-8; im Hohen Kontrast aus).
  bool get worldDecorEnabled => !highContrast;

  /// Schein/Schatten der v2-Knöpfe (nur bis V3-8; im Hohen Kontrast aus).
  bool get shadowsEnabled => !highContrast;

  /// v2 Karten-Fläche als „Verlauf“ (beide Enden gleich).
  LinearGradient get cardFill => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[card, card],
  );

  /// v2 Akzentfüllung (jetzt einfarbig `lead`, kein Verlauf mehr).
  LinearGradient get accentFill => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[lead, lead],
  );

  @override
  CuraColors copyWith({
    Brightness? brightness,
    bool? highContrast,
    Color? page,
    Color? card,
    Color? raised,
    Color? hair,
    Color? text1,
    Color? text2,
    Color? text3,
    Color? control,
    Color? lead,
    Color? leadStrong,
    Color? onLead,
    Color? onLead2,
    Color? leadText,
    Color? board,
    Color? boardNum,
    Color? boardText2,
    Color? ink,
    Color? onInk,
    Color? reward,
    Color? rewardText,
    Color? error,
    Color? catPhysio,
    Color? catArzt,
    Color? scrim,
    Color? cardBorder,
  }) {
    return CuraColors(
      brightness: brightness ?? this.brightness,
      highContrast: highContrast ?? this.highContrast,
      page: page ?? this.page,
      card: card ?? this.card,
      raised: raised ?? this.raised,
      hair: hair ?? this.hair,
      text1: text1 ?? this.text1,
      text2: text2 ?? this.text2,
      text3: text3 ?? this.text3,
      control: control ?? this.control,
      lead: lead ?? this.lead,
      leadStrong: leadStrong ?? this.leadStrong,
      onLead: onLead ?? this.onLead,
      onLead2: onLead2 ?? this.onLead2,
      leadText: leadText ?? this.leadText,
      board: board ?? this.board,
      boardNum: boardNum ?? this.boardNum,
      boardText2: boardText2 ?? this.boardText2,
      ink: ink ?? this.ink,
      onInk: onInk ?? this.onInk,
      reward: reward ?? this.reward,
      rewardText: rewardText ?? this.rewardText,
      error: error ?? this.error,
      catPhysio: catPhysio ?? this.catPhysio,
      catArzt: catArzt ?? this.catArzt,
      scrim: scrim ?? this.scrim,
      cardBorder: cardBorder ?? this.cardBorder,
    );
  }

  /// Zwischenwerte werden nicht gemischt: Der Wechsel zwischen den Varianten
  /// ist ein Sofortwechsel (Mischen von Flächen und Schaltern wäre sinnlos).
  @override
  CuraColors lerp(ThemeExtension<CuraColors>? other, double t) {
    if (other is! CuraColors) return this;
    return t < 0.5 ? this : other;
  }
}
