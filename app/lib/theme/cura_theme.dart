// ThemeData-Aufbau aus den Tokens (Plan 8.1, Brief v3). Stellt `CuraColors` und
// `CuraTypography` als Erweiterungen bereit und stimmt die Material-
// Bausteine (Datumsauswahl) auf die Tokens ab. Die Locale `de` und die
// Material-Lokalisierung setzt die App (`app.dart`).
import 'package:flutter/material.dart';

import 'cura_colors.dart';
import 'cura_metrics.dart';
import 'cura_typography.dart';

abstract final class CuraTheme {
  /// Theme der Inhaltsflächen: [brightness] wählt Moos hell oder dunkel (Brief
  /// v3 3.1); [highContrast] den Token-Satz „Hoher Kontrast“ (3.6, nur aus
  /// `MediaQuery.highContrast`).
  static ThemeData build({
    Brightness brightness = Brightness.light,
    bool highContrast = false,
  }) {
    final CuraColors colors = CuraColors.variant(
      brightness,
      highContrast: highContrast,
    );
    final CuraTypography type = switch ((brightness, highContrast)) {
      (Brightness.dark, true) => CuraTypography.darkHighContrast,
      (Brightness.dark, false) => CuraTypography.dark,
      (Brightness.light, true) => CuraTypography.lightHighContrast,
      (Brightness.light, false) => CuraTypography.light,
    };

    final ColorScheme scheme = ColorScheme(
      brightness: brightness,
      primary: colors.lead,
      onPrimary: colors.onLead,
      secondary: colors.leadText,
      onSecondary: colors.card,
      surface: colors.card,
      onSurface: colors.text1,
      error: colors.error,
      onError: colors.card,
    );

    TextStyle withColor(TextStyle s, Color c) => s.copyWith(color: c);
    final TextTheme textTheme = TextTheme(
      displayLarge: withColor(type.titleXL, colors.text1),
      displayMedium: withColor(type.titleXL, colors.text1),
      displaySmall: withColor(type.titleXL, colors.text1),
      headlineLarge: withColor(type.title, colors.text1),
      headlineMedium: withColor(type.title, colors.text1),
      headlineSmall: withColor(type.title, colors.text1),
      titleLarge: withColor(type.title, colors.text1),
      titleMedium: withColor(type.heading, colors.text1),
      titleSmall: withColor(type.heading, colors.text1),
      bodyLarge: withColor(type.body, colors.text1),
      bodyMedium: withColor(type.body, colors.text1),
      bodySmall: withColor(type.secondary, colors.text2),
      labelLarge: withColor(type.button, colors.text1),
      labelMedium: withColor(type.secondary, colors.text2),
      labelSmall: withColor(type.meta, colors.text2),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.page,
      canvasColor: colors.page,
      textTheme: textTheme,
      splashFactory: NoSplash.splashFactory,
      extensions: <ThemeExtension<dynamic>>[colors, type],
      datePickerTheme: datePickerTheme(colors, type),
      // `primary` ist `lead` (Flächen, Ringe, Auswahl). Alles, was Material
      // daraus als **Text** färbt, wird auf `leadText` bzw. `text1`
      // umgelenkt: Textbuttons, Eingabefeld-Labels.
      textButtonTheme: TextButtonThemeData(
        style: _textButtonStyle(colors, type),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.text1,
          textStyle: type.bodyStrong,
        ),
      ),
      inputDecorationTheme: inputDecorationTheme(colors, type),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.leadText,
        selectionHandleColor: colors.leadText,
      ),
    );
  }

  static ButtonStyle _textButtonStyle(CuraColors colors, CuraTypography type) =>
      TextButton.styleFrom(
        foregroundColor: colors.leadText,
        textStyle: type.bodyStrong,
        minimumSize: const Size(CuraSize.touchTarget, CuraSize.touchTarget),
      );

  /// Eingabefelder (auch im Eingabe-Modus der Datumsauswahl): Label `text-2`,
  /// fokussiert bzw. schwebend `leadText`.
  static InputDecorationTheme inputDecorationTheme(
    CuraColors colors,
    CuraTypography type,
  ) {
    return InputDecorationTheme(
      labelStyle: type.secondary.copyWith(color: colors.text2),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith((
        Set<WidgetState> states,
      ) {
        return type.secondary.copyWith(
          color: states.contains(WidgetState.error)
              ? colors.error
              : (states.contains(WidgetState.focused)
                    ? colors.leadText
                    : colors.text2),
        );
      }),
      hintStyle: type.body.copyWith(color: colors.text2),
      helperStyle: type.secondary.copyWith(color: colors.text2),
    );
  }

  /// Datumsauswahl im gewählten Thema. Textbuttons in `leadText`; der gewählte
  /// Tag bleibt eine Fläche `lead` mit `onLead`.
  static DatePickerThemeData datePickerTheme(
    CuraColors colors,
    CuraTypography type,
  ) {
    final ButtonStyle textButton = _textButtonStyle(colors, type);
    return DatePickerThemeData(
      backgroundColor: colors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CuraRadius.dialog),
        side: BorderSide(color: colors.cardBorder),
      ),
      headerForegroundColor: colors.text1,
      confirmButtonStyle: textButton,
      cancelButtonStyle: textButton,
      dayForegroundColor: WidgetStateProperty.resolveWith<Color?>((
        Set<WidgetState> states,
      ) {
        return states.contains(WidgetState.selected)
            ? colors.onLead
            : colors.text1;
      }),
      dayBackgroundColor: WidgetStateProperty.resolveWith<Color?>((
        Set<WidgetState> states,
      ) {
        return states.contains(WidgetState.selected) ? colors.lead : null;
      }),
      todayForegroundColor: WidgetStateProperty.resolveWith<Color?>((
        Set<WidgetState> states,
      ) {
        return states.contains(WidgetState.selected)
            ? colors.onLead
            : colors.leadText;
      }),
      todayBorder: BorderSide(color: colors.leadText),
      inputDecorationTheme: inputDecorationTheme(colors, type),
    );
  }
}
