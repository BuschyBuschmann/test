# Flutter-Plan Redesign v3: Umsetzung von Design-Brief v3 in CuraOne

Status: **PLAN ZUR FREIGABE (Runde 2)** · Stand 2026-11-30 · Paket P-V3-1 (Planung, `flutter-developer`)

**Änderungen Runde 2 (Nutzerentscheidungen 2026-11-30):**
- RF-B1: Variante A, umgesetzt in V3-0.
- RF-B2: **Variante a**. Wochenziel, Phasen-Abschluss und Return to Sport bleiben eigene Units mit je einem zusätzlichen Training. Die Darstellung passt der `ui-designer` per **Erratum E-V3-2** an; die betroffenen Stellen sind mit **⏳ E-V3-2** markiert.
- RF-B3: Variante a.
- Reihenfolge: Das Redesign kommt vollständig zuerst. Danach folgt die Fortschreibung von Plan Ausschnitt 2 (v2.3) als eigenes Folgepaket, dann L3.
- RF-N1 bis RF-N10 bleiben Annahmen.
Grundlage: `docs/design/design-brief-v3.md` (FREIGEGEBEN 2026-11-30, inkl. Erratum E-V3-1, UI-V3-1 bis UI-V3-84), `KONVENTIONEN.md` (verbindlich), `docs/plan/flutter-plan-ausschnitt-2.md` v2.2 (freigegeben), `docs/UEBERGABE.md`, Code unter `app/` (Stand Commit `cd12338`).

Kennzeichnung: **V3-n** = Paket dieses Plans, **RF-Bn** = blockierende Rückfrage, **RF-Nn** = nicht blockierende Rückfrage mit Annahme, **AN-n** = Annahme.

---

## 0. Kurzfassung

| Thema | Vorschlag |
|---|---|
| Reihenfolge (entschieden) | **Redesign zuerst** für alles, was gebaut ist (V3-0 bis V3-8, dann Review und Design-Abnahme). Danach das Folgepaket „Plan Ausschnitt 2 v2.3“, dann L3 fortsetzen (F2-4a, F2-4b), direkt in v3. Session, Abschluss, Check-ups und Physio entstehen in L3 bis L8 gleich im v3-Look (Abschnitt 3) |
| Pakete | 9 Umsetzungspakete plus Review/Abnahme und Korrektur, Größe S bis XL (Abschnitt 2) |
| Parallelität | Standard nacheinander. Optional V3-6 (Eisberg) ∥ V3-7 (Heute), wenn V3-2 die Szenario- und Golden-Dateien nach Bereichen aufteilt (2.3) |
| Neue Pakete (pub.dev) | **keine** (Brief 10.2). Neu sind nur Assets: Barlow-TTFs, `OFL-Barlow.txt`, Eintrag `assets/eisberg/eisberg_szene.webp` |
| Goldens | alle 63 bestehenden entfallen; rund 110 neue, je Paket als Kandidaten, Nutzerfreigabe gesammelt nach der Design-Abnahme (Abschnitt 5) |
| Entschieden | RF-B1 A (V3-0), RF-B2 a (Units bleiben), RF-B3 a (Heute im vollen Layout) |
| Wartet auf | **Erratum E-V3-2** (`ui-designer`): Darstellung der Units Wochenziel, Phasen-Abschluss und Return to Sport. Betroffen sind V3-L (Anzeigeteil), V3-5, V3-6 und V3-7 (⏳-Stellen); V3-0 bis V3-4 laufen ohne Wartezeit |

---

## 1. Bestandsaufnahme (P1)

### 1.1 Prüfstand vor dem Redesign (tatsächlich ausgeführt, 2026-11-30, `app/`)

| Befehl | Ergebnis |
|---|---|
| `flutter --version` | Flutter **3.50.1** stable unter `/opt/flutter/bin` |
| `flutter pub get` | ok, ändert aber `pubspec.lock` (SDK-gebundene Pakete `meta`, `test_api`, `vector_math`, neu `listen`). Die Änderung wurde zurückgesetzt, weil dieses Paket keine Dateien ändern darf |
| `dart format --output=none --set-exit-if-changed lib test` | ok |
| `flutter analyze` | **Exit 1: 138 issues, alle `info • deprecated_member_use`** („`package:flutter/material.dart` is deprecated … use `package:material_ui/material_ui.dart`“, seit 3.47). Keine Fehler, keine Warnungen. Die Standard-Prüfung ist damit **schon vor dem Redesign rot** → RF-B1 |
| `flutter test --exclude-tags golden,matrix` | **1643 Tests grün** |
| `flutter test --tags golden` | **63 Goldens grün** |
| Matrix (`--tags matrix`), `shoot.mjs`, `nav_checks.mjs`, Web-Build | nicht ausgeführt (lange Laufzeit, für die Planung nicht nötig) |

### 1.2 Was es gibt und was nicht
- **Gebaut (Brief v2, L1):** Shell mit 4 Zielen, Pfad (Kugeln auf der Welt), Heute (Ausschnitt-1-Verhalten „Training eintragen“ mit Modus-Sheet, Übungskarten mit Tauschen/Entfernen, eigene Übung, Beispieltermine), Chats mit Manny angeheftet, Manny-Chat und Beispielchats (nur ansehen), Profil mit Darstellung und Manny-Look, Onboarding mit 5 Schritten, Deine Daten, Löschen.
- **Gebaut, ohne Oberfläche (L2, L3-Datenschicht F2-3):** Backend-Migrationen, Repositories, Zwischenspeicher, Warteschlange, `plan_today`, `path_from_phases`, Schema 3.
- **Nicht gebaut:** Code-Start und Einwilligung (F2-4a), Heute aus dem Plan mit Abhaken, Übungsdetail, Akte (F2-4b), Session, Abschluss, Check-ups, Frage an den Physio (L4, L5), der ganze Physio-Bereich (`lib/physio/` existiert nicht, L6 bis L8).

Folge: Das Redesign ändert nur Gebautes. Brief 7.7 bis 7.9 und 13 sowie die Teile von 7.2/7.3, die Funktionen aus L3 bis L5 brauchen, werden **in den jeweiligen Lieferungen gleich in v3 gebaut** (Brief 11, letzte Zeile „neu bzw. noch nicht gebaut“).

### 1.3 Migrationsliste Brief 11, am Code geprüft

Legende: **E** entfällt · **E→** ersetzt durch · **A** angepasst (Optik v3, Verhalten bleibt) · **N** neu. Zahl in Klammern = Dateien in `lib/` und `test/`, die die Datei importieren.

**Theme (`lib/theme/`)**

| Datei | Wirkung | Paket |
|---|---|---|
| `cura_colors.dart` | A: Varianten `light`, `dark`, `lightHighContrast`, `darkHighContrast` mit den Rollen aus 3.1. Welt-, Glas- und Glow-Felder, `accentTop`, `blurEnabled`, `worldDecorEnabled`, `streakFreeze` und weitere Altrollen entfallen; `floatFill`, `cardFillTop/Bottom` → `card` | V3-1 (Übergangs-Aliase bis V3-8) |
| `cura_roles.dart`, `tokens.dart`, `cura_metrics.dart` | A: Raster, Radien, Höhen, Schatten aus 3.3/3.4 | V3-1 |
| `cura_typography.dart` | A: Tokens aus 3.2, Familien `Barlow`, `BarlowCondensed`, tabellarische Ziffern, Grenzen der Skalierung | V3-1 |
| `cura_motion.dart` | A: eine Kurve, 120/200/320 ms, Feier ≤ 1200 ms, reduzierte Bewegung | V3-1 |
| `contrast.dart` | A: Paare aus 3.1, 3.7 und E-V3-1 | V3-1 |
| `cura_theme.dart` | A: `ThemeMode` aus der Einstellung, Hoher Kontrast nur aus `MediaQuery.highContrast` | V3-1 |
| `font_licenses.dart` | A: nur noch `OFL-Barlow.txt` | V3-1 |
| `world_tokens.dart` (471 Z.) | E→ `sky_tokens.dart` (4 Phasen, Himmel, Tönung, Meer, Titelfarben; keine Mischung) | V3-1 neu, Altdatei weg in V3-8 |
| `world_painter.dart` | E→ `iceberg_painter.dart` (Code-Rückfall) und `iceberg_route.dart` (`routeCode`, `routeImage`, Anker, Label-Seiten) | V3-6, Altdatei weg in V3-8 |

**Logik und Zustand**

| Datei | Wirkung | Paket |
|---|---|---|
| `lib/logic/display_settings.dart` | A: siehe 1.4 | V3-1 |
| `lib/logic/world_time.dart` | A: nur noch reine Phase je Uhrzeit, ohne Überblendfenster (`kWorldBlendWindow`, `WorldMix` entfallen). `WorldChoice` bleibt als Wert für „Himmel“ (gleiche JSON-Namen) | V3-1 |
| `lib/logic/path_layout.dart` | E (Zickzack-Lage der Kugeln, ohne Verwendung in v3) | V3-8 |
| neu `lib/logic/iceberg_layout.dart` | N: Verteilung nach Bogenlänge, Anker der Lager, Label-Platzierung (8-dp-Schritte, Seitenwechsel > 24 dp), Scroll-Ziel 40–60 %. Reine Dart-Geometrie (Konvention 3) | V3-6 |
| `lib/logic/path_generator.dart`, `path_from_phases.dart`, `training.dart`, `streak.dart`, `profile_summary.dart` | **bleiben im Unit-Modell (RF-B2 a)**: je Woche 3 Trainingstage plus 1 Wochenziel-Unit, je Phase 1 Abschluss-Unit, am Ende die Return-to-Sport-Unit (`boss`), jede durch ein eigenes Training erledigt. Keine Änderung der Erledigt-Regeln, keine Datenmigration | – |
| neu `lib/logic/path_view_model.dart` | N (V3-L): reine Sicht auf den Pfad für v3. Sie liefert je Woche den Status der 3 Tage und der Ziel-Unit, die Phasen-Abschlüsse, Return to Sport, die aktuelle Unit samt Art und Woche, den Stand „Wochenziel N von 3“ sowie die Wochenknoten für Saisonstreifen und Eisberg. Die Wochenziel-Zählung gilt erst nach Abschluss (Brief 0.2 Nr. 6). ⏳ E-V3-2: was „N von 3“ zählt und wie eine aktuelle Ziel-, Abschluss- oder RTS-Unit benannt wird | V3-L |
| `lib/state/world_scope.dart` | E→ `sky_scope.dart` (nur im Pfad, Minuten-Timer, nie während einer Eingabe) | V3-6 (Altdatei weg in V3-8) |
| `lib/state/display_controller.dart`, `display_scope.dart` | A: neue Felder, kein `reduceTransparency` | V3-1 |
| `lib/app.dart` | A: `CuraThemeSelector` ohne „Transparenz reduzieren“, ohne `BlurBudgetScope`, ohne `WorldHost` | V3-1 (Thema), V3-8 (Rest) |

**Komponenten (`lib/ui/components/`)**

| Bestand | Wirkung | Paket |
|---|---|---|
| `world_background.dart` (11), `cura_blur.dart` (11), `glass_card.dart` (37), `glass_pill.dart` (4), `opaque_surface.dart` (6) | E→ `Surface`/`CuraCard` (opak, Haarlinie, HC-Rand); Hintergrund = `page` | neu V3-2, Aufrufer V3-3 bis V3-7, löschen V3-8 |
| `header_card.dart` (18) | E→ `PageHeader` und `Scoreboard`/`StatCell` | V3-2 |
| `floating_nav.dart` (22) | E→ `BottomNav` (opak, 80 dp); `SideNav` erst in L6 (F2-7b), weil es vorher keinen Physio-Bereich gibt | V3-2 |
| `manny_chat_button.dart` (19) | E (Brief 0.2 Nr. 9); Manny-Zugang per Tipp auf Manny | V3-3 |
| `orb_node.dart` (9), `node_hint.dart` (7), `path_outlook.dart` (5), `world_label_chip.dart` (8) | E→ `DayBox`, `MilestoneRow`, `FinaleCard`, `OutlookRow` (V3-5), `RouteNode`, `CampFlag`, `MapLabel` (V3-6); der Inhalt von `node_hint` geht in `MannyBubble`-Form über (Brief 7.5 Nr. 4) | V3-5, V3-6 |
| `primary_pill.dart` (5), `pill_button.dart` (25) | E→ `PrimaryButton` (inkl. Variante „Start“), `SecondaryButton`, `CuraTextButton` (Name wegen Kollision mit Material `TextButton`) | V3-2 |
| `time_segment.dart`, `option_chips.dart` | E→ `Segmented` | V3-2 |
| `choice_card.dart` (11), `category_card.dart` (5), `manny_look_picker.dart` (10) | E→ `ChoiceCard`; Look-Auswahl als zwei `ChoiceCard` | V3-2 |
| `step_progress.dart` (5) | E→ `SegmentBar` | V3-2 |
| `avatar_orb.dart`, `chat_avatar.dart` | E→ `Avatar` | V3-2 |
| `info_note.dart`, `example_notice.dart` | E→ `NoticeCard` (`info`, `stale`, `error`, `sync`, `fixed-hint`) | V3-2 |
| `date_card.dart` (10) | E→ `AppointmentRow` | V3-2 |
| `list_row.dart` | E→ `ExerciseRow` auf Heute; Einstellungszeilen als `SettingsRow` (56 dp) | V3-2 |
| `cura_chip.dart`, `status_chip.dart`, `cura_dialog.dart`, `cura_snackbar.dart`, `cura_text_field.dart`, `switch_row.dart`, `sheet_title_bar.dart`, `dashed_action.dart`, `focus_ring.dart`, `cura_label.dart`, `cura_pressable.dart`, `header_icon_button.dart`, `mic_button.dart`, `chat_*` (5), `manny.dart`, `manny_bubble.dart` | A: Optik nach Brief 4, Verhalten bleibt. `manny.dart`: Halo und Scheibe entfallen (Brief 6: kein Schatten, kein Rahmen) | V3-2 |
| `content_frame.dart`, `screen_frame.dart`, `tab_page.dart`, `size_reporter.dart`, `probe_keys.dart` | **nicht in Brief 11**: Infrastruktur, bleibt; Reserve-Regel 7 (Leiste plus Knopf plus 16 dp) in `tab_page` | V3-3 |
| neu | `Icon`-Satz `CuraIcons` (RF-N1), `RatingFace` erst in L4, `StepScale`/`PainSlider` erst in L5, `CodeField` erst in F2-4a | V3-2 bzw. L-Pakete |

**Screens**

| Bestand | Wirkung | Paket |
|---|---|---|
| `lib/ui/home/home_shell.dart`, `today_route_registry.dart`, `lib/ui/routes/*` | A: Startziel Heute, `BottomNav`, Sichtbarkeit je Route, kein Manny-Knopf, Android-Zurück (RF-N10) | V3-3 |
| `lib/ui/profile/*` | A: Profil 7.11, Darstellung 5.2, Look-Sheet mit `ChoiceCard` | V3-3 |
| `lib/ui/messages/*`, `lib/ui/chat/*` | A: 7.10 | V3-4 |
| `lib/ui/onboarding/*` (Demo-Modus, B-20), `lib/ui/start/*`, `lib/ui/data_sheet/*` | A: 7.1, 7.12 | V3-4 |
| `lib/ui/path/*` (`path_screen.dart` 1141 Z., `path_view.dart`, `overlay_placement.dart`, `path_error_view.dart`, `path_source.dart`) | A: zwei Ansichten über eine Quelle; `overlay_placement.dart` → Eisberg-Labels und Manny (7.6) | V3-5, V3-6 |
| `lib/ui/today/*` (`today_screen.dart`, `primary_action_row.dart`, `training_mode_sheet.dart`, `custom_exercise_dialog.dart`, `today_loading_view.dart`, `today_source.dart`) | A: Heute A und D über eine Quelle; Übergang bis F2-4b nach RF-B3 | V3-7 |

**Nicht in Brief 11 genannt, aber betroffen** (Ergänzung der Liste):
- `lib/main_preview.dart`, `lib/dev/preview_app.dart`, `preview_script.dart`, `preview_stores.dart`, `text_probe.dart` (nutzt `reduceTransparency`), `scenarios.dart` (1832 Z.): Welt-Overrides werden zu Thema-, Himmel-, Heute- und Pfad-Ansicht-Overrides; neue Szenarien.
- `tool/screens/shoot.mjs`, `nav_checks.mjs`, `scenarios.json`, `main_smoke.mjs`: Aufnahmen je Thema und Himmel statt „4 Welten“; neue Tab-Wege (Start Heute).
- `test/support/world_app.dart`, `backdrops.dart`, `test_fonts.dart`, `showcase.dart`, `test/matrix/*`: Welt-Hilfen → Thema/Himmel, Barlow laden, neue Matrix-Prüfungen.
- Tests: `test/theme/*` (11 Dateien), `test/static/*` (`world_rules_test.dart` entfällt), `test/components/*` (u. a. `blur_budget_test.dart`, `world_background_test.dart`, `orb_node_test.dart`, `v2_component_rules_test.dart` entfallen bzw. werden ersetzt), `test/screens/*` (`v2_text_ground_test.dart` entfällt), `test/logic/world_time_test.dart`, `display_settings_test.dart`, `path_layout_test.dart`.

### 1.4 Einstellungs-Datenmodell (`curaone.display.v1`)

| Feld (JSON) | Werte | Standard | Lesen | Schreiben |
|---|---|---|---|---|
| `theme` | `system` · `light` · `dark` | `system` | unbekannt → `system` | wie bisher |
| `todayView` **neu** | `board` · `cards` | `board` | fehlt/unbekannt → `board` | neu |
| `pathView` **neu** | `iceberg` · `schedule` | `iceberg` | fehlt/unbekannt → `iceberg` | neu |
| `world` (= „Himmel“) | `automatic` · `morning` · `midday` · `evening` · `night` | `automatic` | wie bisher; Bestandswerte bleiben gültig, ein fester Welt-Wert wird zum festen Himmel | gleicher Schlüssel |
| `reduceTransparency` | – | – | **wird ignoriert** (kein Fehler, kein Einfluss auf Hohen Kontrast) | wird nicht mehr geschrieben und verschwindet beim nächsten Speichern |
| `sound`, `vibration` | bool | `true` | wie bisher | wie bisher |

- Gleicher Schlüssel, kein Versionssprung: Das Lesen ist schon tolerant (kein JSON, falsche Struktur oder unbekannte Werte ergeben je Feld den Standard).
- Wirkung: `theme` → `ThemeMode`. Hoher Kontrast nur noch aus `MediaQuery.highContrast`; bisher löste auch `reduceTransparency` ihn aus (`app.dart`, Zeile 57).
- Tests (V3-1, UI-V3-15): ein Altdokument `{"world":"night","theme":"dark","reduceTransparency":true,"sound":false,"vibration":true}` ergibt Himmel Nacht, Thema dunkel, Ton aus, Ansichten Standard, **kein** Hoher Kontrast; ein Dokument mit `"todayView":"x"` ergibt `board`; Rundreise schreiben/lesen ohne `reduceTransparency`.
- „Alles löschen“ entfernt den Schlüssel wie bisher (B-21).
- `AppState` (Schema 3) bleibt unverändert, auch `completedUnitIds` (RF-B2 a).

---

## 2. Paketschnitt (P2)

### 2.1 Regeln
- Jedes Paket hinterlässt eine lauffähige App. Die Standard-Prüfung aus `KONVENTIONEN.md` Nr. 5 ist grün (nach RF-B1). Goldens und Matrix der vom Paket berührten Bereiche laufen als Kandidaten grün (Abschnitt 5).
- **Übergang ohne Bruch:** V3-1 legt die v3-Tokens an und lässt für Altfelder, die Altkomponenten noch lesen, kurzlebige `@Deprecated`-Aliase stehen, die auf v3-Werte zeigen. V3-2 baut die neuen Komponenten **neben** den alten. V3-3 bis V3-7 stellen die Screens um. V3-8 löscht Altkomponenten, Aliase, Welt und Blur und schaltet die Static-Regeln scharf.
- Texte: V3-1 setzt Brief 12.1 und 12.3 vollständig um. 12.2 (Entfernen) erledigt das Paket, das die letzte Verwendung entfernt. Zusätzliche Texte nur nach Rückfrage (Brief 18).
- Ein Schreiber je Datei. Gemeinsame Dateien (`strings_de.dart`, `scenarios.dart`, Golden-Testdateien, `pubspec.yaml`) schreibt immer nur ein Paket zur selben Zeit.

### 2.2 Pakete

| Paket | Ergebnis | Wichtigste Dateien | Abhängigkeit | Prüfung | Größe | Modell (Vorschlag) |
|---|---|---|---|---|---|---|
| **V3-0** Werkzeugstand | Standard-Prüfung auf SDK 3.50.1 wieder grün (RF-B1 A): in `analysis_options.yaml` unter `analyzer: errors:` die Regel `deprecated_member_use: ignore`, mit Kommentar (Grund SDK 3.50.1, befristet bis zum Migrationspaket `material_ui` nach L9 bzw. nach Nutzerentscheidung); `pubspec.lock` einmal bewusst auf das SDK aktualisieren | `app/analysis_options.yaml`, `app/pubspec.lock` | – | Standard-Prüfung grün, Goldens unverändert grün; Kontrolle, dass außer `deprecated_member_use` keine Meldung unterdrückt ist | S | haiku |
| **V3-1** Tokens, Themes, Schriften, Einstellungen, Texte | Moos hell/dunkel plus HC-Varianten, Barlow, Raster, Motion, `sky_tokens`, Phasenfunktion ohne Überblendung, Einstellungsmodell 1.4, Thema wirkt sofort, Texte 12.1/12.3, Eisberg-Asset in `pubspec.yaml` | `lib/theme/*`, `lib/logic/display_settings.dart`, `world_time.dart`, `lib/state/display_*`, `lib/app.dart`, `pubspec.yaml`, `assets/fonts/*`, `lib/l10n/strings_de.dart`, `test/theme/*`, `test/logic/{display_settings,world_time}_test.dart`, `test/support/test_fonts.dart` | V3-0 | Unit: Kontrastpaare 3.1/3.7/E-V3-1, Phasen an 04:59 bis 21:00, Einstellungen tolerant; Typo-Test (Gewichte, Mindestgröße, Ziffern, Skalierungsgrenzen); Fonts-/Lizenz-Test; Textregel-Test über die Konstanten | L | sonnet |
| **V3-2** Basiskomponenten und Icons | Komponenten aus Brief 4 (ohne Pfad- und Heute-spezifische Bausteine), `CuraIcons`, Komponenten-Goldens; optional Aufteilung der Szenario- und Golden-Dateien nach Bereichen (2.3) | `lib/ui/components/*` (neu), `lib/theme/cura_icons.dart`, `test/components/*`, `test/golden/components_golden_test.dart`, ggf. `lib/dev/scenarios*.dart` | V3-1 | Widget: Zustände, Semantik (Radio-Gruppe, „Anzeigetafel, ausgewählt, 1 von 2“), Hit-Area ≥ 48, Radien verschachtelt, reduzierte Bewegung, HC; Komponenten-Goldens hell/dunkel/HC | L | sonnet |
| **V3-L** Pfad-Sicht für v3 | `path_view_model.dart` (1.3) über Beispielpfad **und** `path_from_phases` (gleiche Schnittstelle); Units bleiben eigene Trainings; Streak bleibt T-5. Zwei Schritte: **L-a** Wochen- und Knotenstatus, Phasen, RTS, aktuelle Unit (sofort); **L-b** Zählweise „N von 3“ und Benennung der aktuellen Unit (⏳ E-V3-2) | `lib/logic/path_view_model.dart`, `test/logic/path_view_model_test.dart` | V3-0; L-b nach E-V3-2 (unabhängig von V3-1/V3-2, nur `lib/logic` und `test/logic`) | Unit mit fester Uhr: Wochenstatus je Unit-Folge (aktuell = Tag, Ziel, Abschluss, RTS), 8/12/16 Wochen, „Rahmen bis Abschluss“ (UI-V3-30, Logikteil), Streak ab erster Übung (UI-V3-31) | S–M | sonnet |
| **V3-3** Shell, Navigation, Profil, Darstellung | Startziel Heute, `BottomNav`, Leiste je Route verborgen, kein Manny-Knopf, Profil 7.11, Darstellung 5.2 (Himmel nur bei Eisberg), Look-Sheet | `lib/ui/home/*`, `lib/ui/routes/*`, `lib/ui/profile/*`, `lib/ui/components/tab_page.dart`, Tests `test/screens/{home_shell,tabs_profile,cura_app}_test.dart`, `test/state/*` | V3-2 | Widget: Start auf Heute, Leiste nicht in Vollbild/Onboarding/Sheets, Einstellung wirkt sofort und nach Neustart; Goldens Profil, Darstellung | M | sonnet |
| **V3-4** Chats, Onboarding (Demo), Deine Daten, Dialoge, Start | 7.10, 7.1 (Optik des Onboardings im Demo-Modus), 7.12 (Deine Daten, Löschdialog), Lade- und Fehleransichten nach 8 | `lib/ui/messages/*`, `lib/ui/chat/*`, `lib/ui/onboarding/*`, `lib/ui/data_sheet/*`, `lib/ui/start/*` | V3-2 (nach V3-3, gemeinsame Szenario-Dateien) | Widget, Goldens, Semantik „Chats, N ungelesen“ | M | sonnet |
| **V3-5** Pfad: Kopf, Spielplan (A), Ansichtswahl | Pfad-Kopf 7.4, Pfad A 7.5 (`SeasonStrip`, `WeekTable`, `DayBox`, `MilestoneRow`, `FinaleCard`, `OutlookRow`), Umschalter der Ansicht, Hinweise in `MannyBubble`-Form. ⏳ E-V3-2: Zustand „aktuell“ der Ziel-Spalte, der `MilestoneRow` und der `FinaleCard` (Unit als nächstes Training) sowie die Zeile „Tag N heute“, wenn die aktuelle Unit kein Trainingstag ist. Bis dahin baut V3-5 alles andere; diese Zustände kommen als Nachtrag | `lib/ui/path/*`, neue Komponenten unter `lib/ui/path/components/` | V3-2, V3-L, V3-4 | Widget: Spaltenköpfe ≤ 2 dp, aktuelle Woche im oberen Drittel, Tipp-Ziele, Semantik der Kästchen; Goldens hell/dunkel/HC/200 %/320 | L | sonnet |
| **V3-6** Pfad: Eisberg (B) | 7.6 mit E-V3-1: `SkyLayer`, `IcebergArt` (Bild mit Tönung, Meer im Code, Code-Rückfall als `CustomPainter` aus `v4-src/b2-eisberg-pfad.html`), `RouteLayer`, `MapLabel`, Manny, Karte unten, Liste der Meilensteine ab 130 %, HC immer Code-Eisberg, `SkyScope` mit Minuten-Timer. ⏳ E-V3-2: Lage von Manny und Text der Karte unten („Trainingstag N“), wenn die aktuelle Unit Wochenziel, Lager oder Gipfel ist (Knoten sind je Woche, nicht je Unit) | `lib/theme/{iceberg_painter,iceberg_route}.dart`, `lib/logic/iceberg_layout.dart`, `lib/ui/path/iceberg/*`, `lib/state/sky_scope.dart` | V3-5 (Pfad-Screen und Kopf) | Unit: Bogenlänge 8/12/16, Abweichung zu `routeImage` ≤ 4 dp bei 390, Label-Kollision, Scroll-Ziel 40–60 %; Widget: Bild da/fehlt/Ladefehler, HC, Himmelswechsel ohne Überblendung, Labels → Liste ab 130 %; Goldens je Himmel × Thema, HC, 8/16 Wochen | XL | **opus** (Geometrie, Bildplatzierung, Kollisionsregeln) |
| **V3-7** Heute A und D | 7.2 und 7.3 im vollen Layout (RF-B3 a): Fehlendes fehlt sichtbar (kein Kästchen, kein Check-up-Einstieg), der Knopf unten heißt bis L3 „Training eintragen“ (Variante „Start“, öffnet das Bestätigungs-Sheet in v3-Optik), Tauschen/Entfernen im Übungsdetail-Sheet. Dazu Ansichtswahl, `Scoreboard`, `ExerciseCard`, Wochenziel aus V3-L, Termine, Leerzustände. ⏳ E-V3-2: Zelle „Wochenziel“, Titel und Untertitel bzw. Übungskarte (D), wenn das heutige Training die Ziel-, Abschluss- oder RTS-Unit ist | `lib/ui/today/*`, neue Komponenten unter `lib/ui/today/components/` | V3-2, V3-L, V3-3 | Widget: Titel ohne Namen, Tafel-Semantik als drei Sätze, RTS-Zelle (Woche < 12, = 12, > 12), eingefroren, Zellen ab 160 % untereinander, Knopf ab 130 % im Scrollinhalt, „Vorige/Nächste“ ohne Wischen; Goldens A/D × hell/dunkel/HC/200 %/320 und Zustände | L | sonnet |
| **V3-8** Bereinigung und Querschnitt | Altkomponenten, Welt, Blur, Aliase, `path_layout`, `world_scope` entfernt; Static-Regeln v3; Goldens vollständig; Matrix; `shoot.mjs`/`nav_checks.mjs`; Web-Build; Selbstprüfung UI-V3 | `lib/**` (Löschungen), `test/static/*`, `test/matrix/*`, `test/golden/*`, `tool/screens/*`, `lib/dev/*` | V3-3 bis V3-7 | Standard-Prüfung, Goldens, Matrix, `shoot.mjs` (inkl. Graustufen und CDP-Farbsehschwäche), `nav_checks.mjs`, Web-Build | M–L | sonnet |
| **V3-R** Review ∥ Design-Abnahme | Befundliste gegen Brief v3 und diesen Plan | read-only | V3-8 | – | – | reviewer: anderes Modell als die Umsetzung; ui-designer |
| **V3-K** Korrektur | Befunde beheben, Re-Review | je nach Befund | V3-R | wie oben | S–M | wie Umsetzung |

**Grobe Gesamtgröße:** 2 × S/M, 5 × L, 1 × XL. Das ist mehr als L1 (F2-R1 bis F2-R4), weil Heute und Pfad je zwei Ansichten bekommen und der Eisberg mit Bildplatzierung neu ist.

### 2.3 Parallelität (Vorschlag)
- **V3-L ∥ V3-1/V3-2:** möglich. V3-L schreibt nur die neue Datei `lib/logic/path_view_model.dart` und ihren Test, V3-1 nur `display_settings.dart` und `world_time.dart`. Die Dateien sind getrennt.
- **Warten auf E-V3-2:** V3-5, V3-6 und V3-7 können vor E-V3-2 beginnen und die ⏳-Zustände zuletzt nachziehen. Liegt E-V3-2 bis zum Ende von V3-7 nicht vor, bleiben diese Zustände offen. V3-8 und die Golden-Freigabe warten dann darauf. `dart format` läuft über alles, ändert aber nur formatierte Dateien.
- **V3-6 ∥ V3-7:** möglich, wenn
  1. V3-2 `lib/dev/scenarios.dart` und `test/golden/scenario_golden_test.dart` nach Bereichen aufteilt (`scenarios_today.dart`, `scenarios_path.dart` …, je eine Golden-Testdatei),
  2. V3-1 alle Texte aus 12.3 angelegt hat und `pubspec.yaml` fertig ist,
  3. V3-5 den Pfad-Screen so geschnitten hat, dass V3-6 nur unter `lib/ui/path/iceberg/` und in den Eisberg-Dateien schreibt.

  `tool/screens/scenarios.json` schreibt in dieser Zeit niemand (erst V3-8).
- **Sonst nacheinander:** V3-0 → V3-1 → V3-2 → V3-3 → V3-4 → V3-5 → (V3-6 ∥ V3-7) → V3-8 → V3-R → V3-K. V3-L läuft parallel, spätestens fertig vor V3-5.
- **Nicht parallel:** V3-3 und V3-4 (gemeinsam `home_shell.dart`-Wege, Szenarien, Profil → Daten-Sheet).

---

## 3. Einordnung gegenüber Plan Ausschnitt 2 (P3)

### 3.1 Reihenfolge (vom Nutzer entschieden, 2026-11-30)
V3-0 bis V3-K kommen vollständig vor F2-4a. Danach folgt ein eigenes Folgepaket **„Plan Ausschnitt 2 v2.3“**: Es schreibt die Tabelle 3.2 in den Plan ein, ersetzt 13.4 durch die UI-V3-Zuordnung und übernimmt E-V3-2. Erst dann geht L3 weiter. Die Begründung bleibt hier zur Nachvollziehbarkeit stehen.

**Begründung:**
1. F2-4a und F2-4b bauen die ersten Backend-Screens (Code-Start, Einwilligung, Akte, Heute aus dem Plan). In v2 gebaut, müssten sie sofort wieder umgebaut werden.
2. L3 hat bisher nur die Datenschicht (F2-3). Es gibt also keine halbfertige L3-Oberfläche, die mitgezogen werden müsste.
3. Die Datenschicht ist UI-unabhängig (`lib/data`, `lib/backend`, `lib/logic`). Das Redesign berührt sie nicht. V3-L ergänzt nur eine Sicht (`path_view_model.dart`), die auch über `path_from_phases` funktioniert.
4. Goldens, Matrix und `nav_checks` werden einmal auf v3 umgestellt statt zweimal.

**Alternative:** F2-4a/F2-4b zuerst in v2, Redesign danach. Nicht empfohlen: doppelte Arbeit an Code-Start, Akte und Heute; Goldens zweimal freigeben.

**Mischform:** Nach V3-2 (Tokens und Komponenten) mit F2-4a weitermachen und die Screens danach umstellen. Das spart Wartezeit für den Backend-Strang, verlängert aber die Phase, in der zwei Optiken nebeneinander laufen. Nicht empfohlen, weil die App dann als Ganzes nicht abnahmefähig ist.

### 3.2 Was sich an L3 bis L9 ändert (Bezüge auf Brief v2)

| Lieferung/Paket | Bisher (v2-Bezug) | Neu (v3) |
|---|---|---|
| Regeln 2.1, 2.3 | Goldens „4 Welten × 2 Themen“; Design-Abnahme gegen Brief v2 | Goldens nach Abschnitt 5; Design-Abnahme gegen Brief v3; `shoot.mjs` je Thema und Himmel |
| **L1** (3.1–3.7) | Brief v2 | **abgeschlossen und überholt**: 3.4 „Darstellung“ wird durch Brief 5.2 ersetzt (V3-3); 3.5 Manny: Halo und Scheibe entfallen (Brief 6), Look-Wahl und Speicherung bleiben |
| **F2-D2 Teil A/B** (`design-brief-v2-ergaenzung-2.md`) | v2-Optik (Glas, `PrimaryPill`, Kopf-Karte) | Verhalten und Texte gelten weiter (Brief 0.1); Optik nach Brief 4/7. `NoticeCard`, `StepScale`, `CodeField`, `StatusChip` haben v3-Optik; für `LevelGlyph` nennt Brief v3 keine Optik (RF-N5) |
| **F2-D2 Teil C/D** | noch nicht erstellt (vor L6/L7, v2-Basis) | auf v3-Basis neu nötig, aber kleiner: Brief 13 deckt Liste, Übersicht, Neuer Patient, Plan-Editor und Baukasten. Offen bleiben Anmeldung, Konto, Chats-Platzhalter Physio, Akte-Pflege, Code neu erzeugen, Vorlagenauswahl, Historie, Notiz, neue Verletzung, Kachel-Details und Kachel 6 (RF-N7) |
| **F2-4a** | Code-Start nach Ergänzung 2 in v2-Optik, Look-Schritt mit `ChoiceCard` v2 | Code-Start nach Brief 7.1 (Segmentleiste „Schritt N von M“, `CodeField` Condensed 28, Manny 112 dp, `PrimaryButton` „Weiter“ fest unten bis 130 %), Einwilligung als Karte; UI-V3-57, UI-V3-60 (Löschen mit Backend), UI-V3-62 (offline „Nicht aktuell“) |
| **F2-4b** | Pfad aus Phasen als `OrbNode` mit „ausgelassen“; Heute mit Abhak-Kreis (V2-42); Zusammenfassung nach letzter Übung | Pfad aus Phasen in **beiden** Ansichten mit variabler Wochen- und Phasenzahl (`SeasonStrip`, `WeekTable`, Eisberg nach Bogenlänge); Zustand „ausgelassen“ als `DayBox` (Brief 4), für `RouteNode` nicht gestaltet (RF-N4); Heute: `ExerciseRow` mit `DayBox` (eckig, Brief 16), Übungsdetail als v3-Sheet, „Fertig für heute“, Wochenziel nach Abschluss (UI-V3-22, 23, 27, 29, 30, 31); die Zusammenfassung ist der **Abschluss 7.8** ohne „Weiter zum Check-up“ bis L4 |
| **L4** (F2-5b, F2-5c) | Session v2 7.3, `RepCounter`, `RatingScale` mit 5 Emoji-Smileys (Plan 8.6) | Session 7.7 (Zähler Condensed 96, drei `SecondaryButton`, Schmerz neutral mit Manny `traurig`), Abschluss 7.8 komplett, Check-up nach der Einheit als Sheet 7.9; **`RatingScale` mit gezeichneten Linien-Gesichtern statt Emoji** (Brief 4); „Training starten“ auf Heute A/D und „Starten“ im Eisberg führen zur Session; UI-V3-13 (Abschluss), 51–54, 56 |
| **L5** (F2-6b, F2-6c) | `DailyCheckupCard` v2, fester Hinweis in v2-Optik | `CheckupEntry` (UI-V3-21), Tages-Check-up als Sheet mit `SegmentBar` „Frage N von 6“ (UI-V3-55), `StepScale`/`PainSlider` v3, Warnkontext 7.13 (UI-V3-61), „Frage an meinen Physio“ mit `StatusChip` Symbol und Wort |
| **L6** (F2-7b–d) | Physio-Shell nach Brief v2, Leiste/Seitenleiste | `BottomNav` und `SideNav` 240 dp (5.3), Patientenliste mit `Segmented` und Warnmarker, Neuer Patient mit QR ≥ 200 dp, Plan-Editor mit „Nach oben/Nach unten“; UI-V3-73, 74, 76, 77, 79 |
| **L7** (F2-8b–c) | Übersicht nach Brief v2 7.9 | Kacheln 2–8 als Karten, am Rechner 3 Spalten ohne Scrollen bei 1280 × 800, Detail als Sheet bzw. **Seitenpanel 400 dp**, Schmerz-Trend als Säulen mit Werten; UI-V3-75 |
| **L8** (F2-9b–c) | Baukasten nach v2 7.10 | Baukasten mit Vorschau aus `ExerciseRow`/`ExerciseCard` am Rechner (UI-V3-78); Bildkachel 48 dp in `ExerciseRow`, Übungsbild der Session |
| **L9** (F2-10, F2-R) | Kriterienbericht gegen V2 | Kriterienbericht gegen UI-V3 plus Spezifikation; Geräteprüfliste neu (UI-V3-69, TalkBack/VoiceOver; Leistung der Szene auf Mittelklassegerät) |
| Plan 13.4 | Rückverfolgung V2-Kriterien | ersetzt durch Abschnitt 4 dieses Plans |
| Plan 8.12 Demo-Modus | „Onboarding und Beispielpfad im neuen Look“ (v2) | gleiches Verhalten im v3-Look |

Ergänzung zu F2-4b (RF-B2 a): Die Trainingstag-Unit wird wie bisher (Plan 8.3) mit der ersten erledigten Übung erledigt (T-5). Das Wochenziel „N von 3“ zählt den Tag dagegen erst nach Abschluss (Brief 0.2 Nr. 6). Die Ziel-, Abschluss- und RTS-Units brauchen je ein eigenes Training. Wie Heute aus dem Plan an einem solchen Tag aussieht (Übungsliste, Titel), regelt E-V3-2. Der Plan v2.3 übernimmt das.

Die Folgeänderungen am Plan Ausschnitt 2 selbst (Version 2.3) sind ein eigenes Folgepaket nach dem Redesign (3.1). Hier sind sie nur benannt.

---

## 4. Zuordnung der UI-Kriterien (P4)

Prüfwege: **U** Unit · **W** Widget · **G** Golden · **M** Matrix · **S** statische Code-Regel (Test) · **B** Web-Screenshot (`shoot.mjs`, inkl. Graustufen/CDP) · **D** Design-Abnahme (Sichtung) · **Gerät** manuell auf Gerät (Geräteprüfliste).

| Kriterium | Paket | Prüfweg |
|---|---|---|
| UI-V3-1 Tokens nur aus `lib/theme/` | V3-1, scharf in V3-8 | S (bestehende Regel `code_rules`, erweitert um Dauern) |
| UI-V3-2 Kontraste 3.1 | V3-1 | U (`test/theme/contrast_*`) |
| UI-V3-3 Thema System/Hell/Dunkel, Neustart | V3-1 (Logik), V3-3 (Bedienung) | U, W (Neustart über Store-Attrappe) |
| UI-V3-4 kein `BackdropFilter`, keine Transparenzflächen | V3-8 | S, W (Baum ohne `BackdropFilter`), D |
| UI-V3-5 keine Verläufe außer `sky_tokens`/Eisberg | V3-8 | S (Suche `LinearGradient`/`RadialGradient`, Ausnahmeliste) |
| UI-V3-6 Kupfer nur auf `ink`/`raised`/dunkler `card` | V3-2, V3-5, V3-7 | W (Farbe der Flamme je Thema), G, B |
| UI-V3-7 Bedienränder ≥ 3:1 | V3-1 | U |
| UI-V3-8 Barlow, Altschriften entfernt, Lizenz | V3-1 | U (Pubspec/Assets), W (Lizenzregister) |
| UI-V3-9 Gewichte 400–600, keine Kursive, ≥ 13 sp | V3-1, scharf in V3-8 | S, U (Typo-Tokens) |
| UI-V3-10 tabellarische Ziffern, gleiches Format | V3-1 | U (Tokens, Formatierer) |
| UI-V3-11 Leiste, opak, Sichtbarkeit | V3-3 | W, G |
| UI-V3-12 Start auf Heute | V3-3 | W |
| UI-V3-13 kein Manny-Knopf, Manny öffnet Chat | V3-3 (Knopf weg, Chats), V3-5/V3-6 (Pfad), V3-7 (Heute), L4 (Abschluss) | W, S (keine `MannyChatButton`-Verwendung) |
| UI-V3-14 Darstellung 5.2 | V3-3 | W, G |
| UI-V3-15 Standards, Wirkung, Altdokument | V3-1, V3-3 | U, W |
| UI-V3-16 Wahlkarte gewählt, Semantik | V3-2 | W (Semantik), G |
| UI-V3-17 bis UI-V3-20 Heute A Tafel, RTS, eingefroren, Manny | V3-7 | W, G |
| UI-V3-21 Check-up-Einstieg | **L5** | W, G |
| UI-V3-22 Übungsliste mit Kästchen | V3-7 (Liste), **F2-4b** (Kästchen/Abhaken) | W, G |
| UI-V3-23 „Training starten“ / „Fertig für heute“ / „Heute erledigt“ | V3-7 (Übergang nach RF-B3), F2-4b („Fertig für heute“), **L4** („Training starten“) | W |
| UI-V3-24 Termine | V3-7 | W, G |
| UI-V3-25, 26 Heute D Kopf, Übungskarte | V3-7 | W, U (Kontrast auf `lead`), G |
| UI-V3-27 Alle Übungen abhakbar, „als Nächstes“ | V3-7 (Liste, Markierung), F2-4b (Abhaken) | W (Semantik) |
| UI-V3-28 ohne Wischen | V3-7 | W (Tastatur, Semantik-Aktionen) |
| UI-V3-29 alles erledigt | V3-7 | W, G |
| UI-V3-30 Wochenziel erst nach Abschluss | V3-L (Logik), F2-4b (W mit Abhaken) | U, W |
| UI-V3-31 Streak ab erster Übung | V3-L, F2-4b | U |
| UI-V3-32, 33 Pfad A Tafel, Saisonfeld | V3-5 | W, G |
| UI-V3-34 Spaltenköpfe ≤ 2 dp | V3-5 | W (Rect-Vergleich) |
| UI-V3-35 Zustände unterscheidbar | V3-5 | G, B (Graustufen) |
| UI-V3-36, 37 aktuelle Woche, Meilensteine, Finale | V3-5 | W, G |
| UI-V3-38 aktuelle Woche im oberen Drittel | V3-5 | W |
| UI-V3-39 Himmel je Tageszeit, Grenzzeiten, keine Überblendung | V3-1 (Phase), V3-6 (Anzeige) | U, W, G |
| UI-V3-40 Einstellung Himmel | V3-3, V3-6 | W |
| UI-V3-41 Titelkontrast über dem Himmel | V3-1 | U |
| UI-V3-42 Bild, Tönung, Platzierung, Rückfall | V3-6 | W (Bild vorhanden/fehlend/Fehler), U (Platzierung), G |
| UI-V3-43 Knoten auf der Route, 8/12/16 | V3-6 | U (≤ 4 dp), G je Fall |
| UI-V3-44 Knoten- und Routenzustände | V3-6 | G, U (Kontrast) |
| UI-V3-45 Fahnen, Labels, Leitlinie, keine Überdeckung | V3-6 | U (Kollision), G (alle Phasen, hell/dunkel) |
| UI-V3-46 Manny am Knoten, 40–60 % | V3-6 | U, W |
| UI-V3-47 Karte unten | V3-6 | W, G |
| UI-V3-48 Ausblick im Himmel | V3-6 | W |
| UI-V3-49 Liste statt Labels > 130 % | V3-6 | W, M |
| UI-V3-50 HC: Code-Eisberg, Ränder, einfarbiger Himmel | V3-6 | W, G |
| UI-V3-51, 52 Session | **L4** | W, G, U (Zustandsautomat) |
| UI-V3-53, 54 Abschluss | F2-4b (Grundform), **L4** | W, G |
| UI-V3-55 Tages-Check-up 6 Fragen | **L5** | W, G |
| UI-V3-56 Linien-Gesichter | **L4** | W (Semantik), G, S (kein Emoji) |
| UI-V3-57 Onboarding, Code-Start | V3-4 (Demo-Onboarding), **F2-4a** (Code-Start) | W, G |
| UI-V3-58 Chats | V3-4 | W, G |
| UI-V3-59 Profil | V3-3 | W, G |
| UI-V3-60 Akte, Frage, Daten, Löschen | V3-4 (Deine Daten, Löschen lokal), **F2-4a/F2-4b** (Akte, Löschen mit Backend), **L5** (Frage) | W, G |
| UI-V3-61 Warnkontext | V3-2 (`NoticeCard fixed-hint`), **L5** (Einsatz) | S, B, D |
| UI-V3-62 Zustände je Screen | jedes Screen-Paket; offline erst F2-4a/4b | W, M |
| UI-V3-63 Snackbars | V3-2 | W |
| UI-V3-64 Texte 12.1–12.3, kein „!“ | V3-1 (12.1, 12.3), Paket der letzten Verwendung (12.2) | U (über die Konstanten) |
| UI-V3-65 kein Name im Titel | V3-1, V3-7 | U, W |
| UI-V3-66 Hit-Area ≥ 48, Abstand ≥ 8 | alle; Gesamtprüfung V3-8 | W, M |
| UI-V3-67 200 % | Screen-Pakete; Gesamt V3-8; Session/Abschluss/Check-up L4/L5; Physio L7 | M, G (`_scale2`) |
| UI-V3-68 320 × 568 | V3-8 (Gesamt) | M, G (`_320`) |
| UI-V3-69 Screenreader, Fokusring | alle (W-Semantik); Fokusring V3-2 | W, **Gerät** (TalkBack/VoiceOver) |
| UI-V3-70 Bewegung reduzieren | V3-1 (Tokens), V3-2 (Komponenten), V3-8 (Gesamt) | W, M |
| UI-V3-71 Graustufen, Farbsehschwäche | V3-8 | B (CDP-Simulation), D |
| UI-V3-72 Hoher Kontrast 3.6 | V3-1 | U, G (`_hc`) |
| UI-V3-73 bis UI-V3-79 Physio | **L6, L7, L8** | W, G, M (Handy, 1024 × 768, 1280 × 800) |
| UI-V3-80 keine Verläufe, Glow, farbige Schatten | V3-8 | S, D |
| UI-V3-81 ein Icon-Set, keine Emojis | V3-2, V3-8 | S (Emoji-Suche in `lib/`) |
| UI-V3-82 Radius 10, verschachtelte Radien | V3-2 | U/S (Radius-Tokens), D |
| UI-V3-83 ein Moment je Screen | V3-8 | D |
| UI-V3-84 Template-Check | V3-8 | D |

**⏳ E-V3-2** kann den Wortlaut bzw. die Zustände dieser Kriterien ändern: 17, 18, 25, 26, 29, 30, 32, 36, 37, 44 bis 47 und 53. Die Zuordnung zu den Paketen bleibt; Prüffälle für „aktuelle Unit = Wochenziel, Phasen-Abschluss, RTS“ kommen dazu, sobald E-V3-2 vorliegt.

Nach V3-K sind 61 der 84 Kriterien vollständig prüfbar. Neun sind teilweise erfüllt (22, 23, 27, 30, 31, 57, 60, 61, 62); ihr Rest folgt in F2-4a/F2-4b, L4 und L5. Vierzehn kommen erst später (21, 51 bis 56, 73 bis 79). Der Kriterienbericht nach V3-8 weist das je Kriterium aus.

---

## 5. Golden-Strategie (P5)

### 5.1 Bestand
Alle **63** Goldens unter `app/test/golden/goldens/` zeigen v2-Optik (Welt, Glas, Bricolage/DM Sans) und entfallen. Schon V3-1 ändert Schriften und Farben global, deshalb kann kein alter Golden bis zum Ende grün bleiben.

**Vorgehen:**
1. V3-1 löscht die Szenario-Goldens und die alten Komponenten-Goldens (`controls*`, `surfaces*`, `typo_board`, `nav_cluster*`, `showcase_*`, `manny_poses_*`). Es erzeugt die neuen Token-Goldens (`typo_board`, `colors_{light,dark,hc}`).
2. Jedes folgende Paket erzeugt die Goldens seines Bereichs als **Kandidaten**.
3. Der `ui-designer` sichtet sie in der Design-Abnahme V3-R.
4. Der Nutzer gibt den Satz nach V3-K **einmal gesammelt** frei (RF-N8).

Bis dahin ist „grün“ nur der Abgleich gegen die eigenen Kandidaten.

### 5.2 Neue Goldens (Namensschema `scenario_<id>_<variante>.png`; Viewport 390 × 844, Skalierung 1,0, wenn nicht anders genannt)

| Bereich | Varianten | Anzahl ca. |
|---|---|---|
| Komponenten (V3-2) | Tafel/StatCell/SegmentBar, Knöpfe, Segmented, ChoiceCard, NoticeCard je Variante, Chips, Avatar, BottomNav, Sheet/Dialog/Snackbar, Icons; je **hell, dunkel, HC hell, HC dunkel** | 16 |
| Heute A (V3-7) | Standard: hell, dunkel, HC, `_scale2` (200 %), `_320`; Zustände: eingefroren, alles erledigt, leer mit Plan, kein Plan, Woche 12 („diese Woche“), nach Woche 12 | 11 |
| Heute D (V3-7) | Standard hell, dunkel, HC, `_scale2`, `_320`; alles erledigt; Liste mit „als Nächstes“ | 7 |
| Pfad A (V3-5) | hell, dunkel, HC, `_scale2`, `_320`; Hinweis offen; Woche 1, Woche 12 | 8 |
| Pfad B Eisberg (V3-6) | Himmel Morgen/Mittag/Abend/Nacht × Thema hell/dunkel (8); HC hell und HC dunkel (Code-Eisberg, einfarbiger Himmel, 2); Bild fehlt → Code-Rückfall (1); 8 und 16 Wochen (2); aktuelle Woche 1 und 12 (2); Schrift 140 % mit Meilenstein-Liste (1); `_320` (1) | 17 |
| Shell, Profil, Darstellung (V3-3) | Profil hell, dunkel, HC, `_scale2`; Darstellung bei Eisberg (mit Himmel) und bei Spielplan (ohne); Himmel-Sheet; Look-Sheet hell, dunkel, `_scale2` | 10 |
| Chats, Onboarding (Demo), Daten, Dialoge (V3-4) | Chats hell, dunkel, HC; Manny-Chat; Beispielchat; Onboarding je Schritt hell (5) plus Look-Schritt dunkel, HC, `_scale2`, `_320`; Deine Daten, Löschdialog, Verwerfen-Dialog, Datenschutz | 18 |
| Laden, Fehler, leer (V3-4/V3-5/V3-7) | Heute und Pfad je Laden (statisch), Fehler | 4 |
| Manny-Posen (V3-2) | je Variante (mit/ohne Brille) | 2 |
| ⏳ E-V3-2 (RF-B2 a) | aktuelle Unit = Wochenziel, Phasen-Abschluss bzw. Return to Sport: je Heute A, Heute D, Pfad A, Eisberg in hell (ca. 3 × 4) | ≈ 12 |
| **Summe** | | **≈ 105** |

- Die Golden-Varianten für Himmel sind **feste Himmel** über die Einstellung, nicht über die Uhr. Die Uhrlogik prüfen Unit-Tests (UI-V3-39).
- **HC-Varianten** laufen über `MediaQuery.highContrast` in der Preview-App, nicht über eine App-Einstellung.
- Spätere Lieferungen (F2-4a bis L8) ergänzen ihre Goldens nach demselben Schema (Session, Abschluss je Belohnungsfall, Check-up, Physio Handy/Rechner).

---

## 6. Assets, Pakete, Risiken, Annahmen (P6)

### 6.1 Assets
- **Neu:** `app/assets/fonts/Barlow-Regular.ttf`, `Barlow-Medium.ttf`, `Barlow-SemiBold.ttf`, `BarlowCondensed-Medium.ttf`, `BarlowCondensed-SemiBold.ttf`, `OFL-Barlow.txt`.
  - Quelle: Google Fonts (Repository `google/fonts`, Ordner `ofl/barlow` und `ofl/barlowcondensed`). Ein Abruf per HTTPS ist aus dieser Umgebung möglich (geprüft: HTTP 200 für `Barlow-Regular.ttf` und `BarlowCondensed-SemiBold.ttf`).
  - Die woff2-Dateien unter `docs/design/mockups/v4-src/fonts/` sind nicht verwendbar (Web-Subsets; Flutter erwartet TTF/OTF).
- **Entfernen:** `BricolageGrotesque[opsz,wdth,wght].ttf`, `DMSans[opsz,wght].ttf`, `OFL-BricolageGrotesque.txt`, `OFL-DMSans.txt`.
- **Eisberg:** `assets/eisberg/eisberg_szene.webp` liegt vor (1024 × 1536, RGBA, geprüft) und wird in V3-1 in `pubspec.yaml` eingetragen.
- **Manny:** unverändert.

### 6.2 Pakete (pub.dev)
**Keine neuen Pakete** (Brief 10.2):
- Icons als eigene Vektoren (RF-N1).
- Eisberg-Rückfall als `CustomPainter`.
- Linien-Gesichter als eigene Pfade (L4).
- `material_ui` kommt erst mit dem späteren Migrationspaket (RF-B1 A); das wird ein neues Paket mit eigener Begründung.

### 6.3 Risiken

| Risiko | Wirkung | Gegenmaßnahme |
|---|---|---|
| **SDK 3.50.1 deprecatet `material.dart`** | Standard-Prüfung rot vor jeder Änderung; jede neue Datei mit `material.dart` erhöht die Zahl | RF-B1, Paket V3-0 |
| E-V3-2 kommt spät oder ändert Komponenten | Nachtrag in V3-5 bis V3-7; Golden-Freigabe verzögert sich | ⏳-Zustände zuletzt bauen; kommt E-V3-2 mit neuen Komponenten, gibt es ein Korrekturpaket statt Umbau im laufenden Paket |
| Ausnahme `deprecated_member_use` verdeckt auch andere Deprecations | veraltete APIs fallen nicht mehr auf | Ausnahme befristen; V3-8 listet einmal `flutter analyze` ohne die Ausnahme als Bericht (nicht blockierend) |
| `pubspec.lock` driftet mit dem SDK | jede `pub get` ändert die Lockdatei | Lockdatei in V3-0 einmal bewusst aktualisieren und mitsichern |
| **Eisberg-Skalierung 8/12/16 Wochen** | Abstand der Knoten auf der Lichtseite ist bei 16 Wochen klein (Polylinie ≈ 13 Segmente zwischen y 53 % und 28 %); Knoten 24 dp plus Hit 48 dp können überlappen | Unit-Test „Mindestabstand Knotenmitte ≥ 28 dp bei 390 dp“ für 8/12/16. Unterschreitung → Rückfrage an den `ui-designer` (z. B. Szene verlängern oder Knotengröße); kein stilles Verkleinern |
| Lager-Anker bei anderer Phasenzahl | Das Bild hat zwei Lager-Simse plus Gipfel; Pläne vom Physio können mehr als 3 Phasen haben | RF-N3 |
| WebP-Dekodierung in `flutter test` und Web | Goldens und Widget-Tests brauchen das Bild | in V3-6 als erster Schritt prüfen; schlägt es fehl, greift der Code-Rückfall (Brief 8), Goldens mit Bild dann nur per `shoot.mjs` |
| Leistung der Szene | großes Bild (1,628 × Breite), Tönung, Route über dem Bild | `RepaintBoundary`, `cacheWidth` = Bildschirmbreite × Pixeldichte × 1,628, Himmel nur bei Phasenwechsel neu, Route in eigenem Painter (Brief 10.3); Messung auf Gerät in L9 |
| Labels über dem Bild bei Schrift bis 130 % | Kollision mit Knoten oder Manny | Platzierung als reine Funktion mit Kollisionstest; ab 130 % Liste (Brief 9) |
| Viele Aufrufer der Altkomponenten (`glass_card` 37, `pill_button` 25, `floating_nav` 22) | lange Übergangsphase mit zwei Optiken | Aliase und Altkomponenten nur bis V3-8; Static-Test „keine Altkomponente“ in V3-8 |
| Barrierefreiheit Eisberg | Szene muss für Screenreader ausgeblendet sein, Knoten aber bedienbar | Knoten als eigene Semantik-Knoten über der ausgeblendeten Szene; Reihenfolge nach Woche; Gerät in L9 |
| Hoher Kontrast war bisher auch über „Transparenz reduzieren“ erreichbar | Wer den Schalter nutzte, verliert den HC-Look | gewollt (Brief 3.6); als Hinweis im Kriterienbericht |
| Matrix-Laufzeit | mehr Varianten (zwei Ansichten je Tab) | Matrix nach Bereichen aufteilen; im Paket nur der eigene Bereich, gesamt in V3-8 |

### 6.4 Annahmen
- AN-1: Typo-Abweichungen, die der Brief an Komponenten nennt, werden zusätzliche Tokens in `cura_typography.dart`:
  - `MapLabel` Titel 15/20 und Zeile 13/16
  - `StatCell`-Einheit Condensed 18/20
  - `FinaleCard` Zahl 28
  - Abschluss 44/48
  - Session-Gesamtzeit Condensed 20
  - `CodeField` Condensed 28
  - Physio-Kernwert Condensed 26
  - Tafelzahlen bei 320 dp 44

  Die Mindestgröße 13 sp gilt weiter.
- AN-2: Die Farben über dem Bild (`#40566A`, `#6F8FA8`, `#5A6E81`, `#17222C`, Himmel, Meer) liegen in `sky_tokens.dart` und nicht in `CuraColors`, weil sie themenunabhängig sind.
- AN-3: „Woche N“ im Kopf und in Return to Sport bleibt die Kalenderwoche seit dem Referenzdatum (Regel 10, wie bisher). Die „aktuelle Woche“ in Spielplan und Eisberg ist die Woche der aktuellen Einheit. Liegt der Patient zurück, können beide abweichen. Das war in v2 genauso (RF-N2).
- AN-4: Die Feier aus Ausschnitt 1 (Ring-Puls auf dem Pfad, `pulsePending`, `CelebrationState`) wird bis L4 auf die v3-Momente reduziert: Segment füllt sich, Zahl zählt hoch. Der Abschluss-Screen kommt mit F2-4b/L4 (RF-N9).
- AN-5: Bei „Bewegung reduzieren“ läuft der Minuten-Timer für den Himmel weiter; der Wechsel ist ohnehin ein Sofortwechsel.
- AN-6: `SideNav` wird erst mit dem Physio-Bereich gebaut (L6). Der Patientenbereich hat kein Tablet-Layout (Brief 18).

---

## 7. Rückfragen

**Entschieden (2026-11-30)**
- **RF-B1:** A. `deprecated_member_use` wird in `analysis_options.yaml` befristet abgeschaltet (V3-0).
- **RF-B2:** a. Wochenziel-, Phasen-Abschluss- und Return-to-Sport-Unit bleiben eigene Trainings und werden nicht aus Trainingstagen abgeleitet. Die Darstellung regelt Erratum E-V3-2.
- **RF-B3:** a. Heute A und D kommen im vollen Layout; was fehlt, fehlt sichtbar; der Knopf heißt bis L3 „Training eintragen“.

**Offen: Eingaben für E-V3-2 (keine neue Rückfrage, nur Liste für den Abgleich mit dem `ui-designer`)**

Diese Punkte braucht die Umsetzung aus E-V3-2. Fehlt einer davon, frage ich nach dem Erscheinen von E-V3-2 gezielt nach.
1. Was zählt „Wochenziel N von 3“? Nur Trainingstage, oder zählt die Ziel-Unit mit? Wann gilt das Wochenziel als „erreicht“: nach der Ziel-Unit oder nach Tag 3?
2. Heute A/D, wenn das heutige Training die Ziel-, Abschluss- oder RTS-Unit ist: Untertitel, Zelle bzw. Zeile Wochenziel, Text der Übungskarte („Übung i von n“ bleibt?), Wortlaut des Knopfs.
3. Spielplan: Zustand „aktuell/heute“ für das Ziel-Kästchen, die `MilestoneRow` und die `FinaleCard`; was ersetzt „Tag N heute“.
4. Eisberg: Knoten gibt es je Woche. Wo stehen Manny und der aktuelle Knoten, und was zeigt die Karte unten, wenn die Ziel-Unit einer Woche oder ein Lager bzw. der Gipfel aktuell ist?
5. Abschluss 7.8 (ab F2-4b/L4): Wann erscheinen „Wochenziel geschafft“ und „Phase N geschafft“ (nach dem Training der Ziel- bzw. Abschluss-Unit?)
6. Profil „Trainingstage“: zählen die Ziel-, Abschluss- und RTS-Trainings mit? Bisher zählt der Code alle erledigten Units (`profile_summary.dart`, zu prüfen in V3-L).
7. Screenreader-Labels (Brief 9) für die aktuelle Ziel-, Abschluss- und RTS-Unit.

**Nicht blockierend (Annahme bis zur Klärung)**
- **RF-N1 Icon-Set:** Brief 4 verlangt ein Linien-Set im Lucide-Stil (1,75 dp). Die App nutzt gemischte Material-Icons (rund 35), und ein neues Paket ist ausgeschlossen. *Annahme:* eigener Satz `CuraIcons` als Vektorpfade in `lib/theme/cura_icons.dart`, selbst gezeichnet in Lucide-Geometrie (24er-Raster, Strich 1,75, runde Enden). Werden Lucide-Pfaddaten übernommen, kommt die ISC-Lizenz ins Lizenzregister.
- **RF-N2 Wochenbegriff:** siehe AN-3. *Annahme:* Kalenderwoche im Kopf, Fortschrittswoche in Tabelle und Eisberg.
- **RF-N3 Lager bei mehr als drei Phasen bzw. ohne Sims-Anker:** Brief 7.6 nennt Anker nur für Woche 4 und 8. *Annahme:* Bei mehr Phasen liegen weitere Lager nach Bogenlänge am Phasenende ohne Sims-Anker. Bei weniger Phasen entfällt der zweite Anker.
- **RF-N4 „ausgelassen“ im Eisberg und im Saisonstreifen (betrifft F2-4b):** Brief v3 gestaltet „ausgelassen“ nur für `DayBox`. *Annahme:* Ein Wochenknoten mit ausgelassenen Tagen einer früheren Phase sieht aus wie „offen“, mit Symbol ↷ und Label „Woche N, ausgelassen“. Die Bestätigung durch den `ui-designer` steht vor F2-4b aus.
- **RF-N5 `LevelGlyph` (Ergänzung 2, Schwellung):** fehlt in Brief v3. *Annahme:* Er bleibt in v3-Optik als Linien-Symbol in `text1` (L5).
- **RF-N6 Typo-Varianten:** AN-1.
- **RF-N7 F2-D2 Teil C/D:** Sie müssen vor L6/L7 auf v3-Basis neu entstehen; der Umfang steht in 3.2. *Annahme:* Konzeptpaket an den `ui-designer` parallel zu V3-5 bis V3-8 (read-only zum Code).
- **RF-N8 Golden-Freigabe:** *Annahme:* Kandidaten je Paket, eine gesammelte Freigabe nach V3-K (5.1).
- **RF-N9 Feier bis L4:** AN-4.
- **RF-N10 Android-Zurück mit Startziel Heute:** Bisher galt „Heute → Pfad“ (Plan 3.3). *Annahme:* Zurück auf Heute verlässt die App; aus Pfad, Chats und Profil führt Zurück zu Heute.

---

## 8. Externe Schritte
Keine gegen Dienste oder Konten. Für die Schriften lädt V3-1 die Barlow-TTFs und `OFL.txt` öffentlich per HTTPS aus `google/fonts`. Das ist ohne Konto und ohne Schlüssel möglich und aus dieser Umgebung erreichbar. Kein Deploy, keine Store-Aktion, kein Backend-Zugriff.

## 9. Vorschlag für `KONVENTIONEN.md` (nur auf Nutzerwunsch, Datei unverändert)
- **Nr. 5, befristete Ausnahme (RF-B1 A), Vorschlag im Wortlaut:**
  > *Befristete Ausnahme (seit 2026-11-30):* `flutter analyze` läuft mit `deprecated_member_use: ignore` in `app/analysis_options.yaml`, weil Flutter 3.50.1 `package:flutter/material.dart` zugunsten von `material_ui` als veraltet markiert. Die Ausnahme gilt nur für diese eine Regel und endet mit dem Migrationspaket `material_ui` (Zeitpunkt entscheidet der Nutzer, spätestens nach L9). Alle anderen Analyzer-Meldungen bleiben Fehler.
- Neu (nach V3-8): „Keine Farbverläufe außer in `lib/theme/sky_tokens.dart` und `iceberg_painter.dart`; Emojis in `lib/` nur in Kommentaren.“
