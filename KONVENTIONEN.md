# Konventionen (verbindlich)

Vom Nutzer am 2026-10-07 freigegeben. Gilt für alle Agenten und Sessions. Herkunft: Vorschlag aus `docs/plan/flutter-plan-v1.md`.

## Flutter-App CuraOne (`app/`)

1. **Tokens nur aus `lib/theme/`.** Farben, Abstände, Radien, Schriftstile, Schatten und Motion kommen ausschließlich aus den Token-Definitionen. Außerhalb von `lib/theme/` kein `Color(0x…)` und keine festen Schriftgrößen.
2. **Kein `BackdropFilter` (kein Blur).** Gilt seit Design-Brief v3 (Nutzerentscheidung 2026-11-30); ersetzt die frühere Regel „nur über `CuraBlur`“.
3. **`lib/logic/` ohne Flutter-Import.** Reine Dart-Logik (Streak, Pfad, Pools, Tageswechsel usw.) bleibt unabhängig von der UI und unit-testbar.
4. **Alle sichtbaren Texte in `lib/l10n/strings_de.dart`.** Auch Screenreader-Labels, Tooltips und Hinweistexte.
5. **Standard-Prüfung** vor jeder Rückmeldung (im Verzeichnis `app/`):
   ```
   export PATH=/opt/flutter/bin:$PATH
   flutter pub get
   dart format --output=none --set-exit-if-changed lib test
   flutter analyze
   flutter test --exclude-tags golden,matrix
   ```
   Matrix, Goldens und Web-Screenshots wie in `docs/plan/flutter-plan-v1.md`, Abschnitt 12.1.
   *Befristete Ausnahme (seit 2026-11-30, vom Nutzer freigegeben):* `flutter analyze` läuft mit `deprecated_member_use: ignore` in `app/analysis_options.yaml`, weil Flutter 3.50.1 `package:flutter/material.dart` zugunsten von `material_ui` als veraltet markiert. Die Ausnahme gilt nur für diese eine Regel und endet mit dem Migrationspaket `material_ui` (Zeitpunkt entscheidet der Nutzer, spätestens nach L9). Alle anderen Analyzer-Meldungen bleiben Fehler.

## Arbeitsweise (vom Nutzer am 2026-11-30 bestätigt)

6. **Modelle:** haiku für leichte, sonnet für normale, opus für schwere Arbeitspakete. Reviews laufen möglichst mit einem anderen Modell als die Umsetzung.
7. **Commits:** nur auf Nutzerauftrag. Zwischensicherungen (Commit und Push) nach jedem verifizierten Paket sind freigegeben.

## Design

8. **Kein KI-Look:** Gestaltung folgt dem Skill `unslop` (`.claude/skills/unslop/`) und hat Vorrang vor älteren Briefs. Das bisherige Design (Design-Brief v2 mit Ergänzungen) wird vollständig neu entwickelt (Nutzerentscheidung 2026-11-30); bis zur Freigabe eines neuen Briefs bleibt die gebaute App unverändert.
9. **Verläufe nur in `sky_tokens` und `iceberg_painter`.** Sonst keine Gradients (Nutzerentscheidung 2026-12-06).
10. **Emoji nur in Kommentaren,** nie in Oberflächentexten oder Strings (Nutzerentscheidung 2026-12-06).

## Tests und Messung (vom Nutzer am 2026-12-06 bestätigt)

11. **Ziele in Tests** werden nur über die Navigationsleiste oder `AppSeed.viaPath` erreicht.
12. **Matrix-Ausnahmen** gibt es nur mit Gegenprobe, die den Mangel ohne die Ausnahme belegt.
13. **Messregel Deckkraft:** Deckkraft 0 gilt als unsichtbar; übrige Alpha- und Opacity-Werte werden über den Untergrund komponiert. Der Marker `pinned-head` gilt nur bei Scroll > 0.
