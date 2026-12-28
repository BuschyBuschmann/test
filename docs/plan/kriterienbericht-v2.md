# Kriterienbericht v2: CuraOne, Ausschnitt 2 (Lieferungen L1 bis L8, Nachtrag L9; Paket F2-10)

Stand: HEAD `c570aa5` (Arbeitsbaum zu Beginn dieses Pakets sauber), 2026-12-28 · Autor: `flutter-developer` · Bezug: `docs/plan/flutter-plan-ausschnitt-2.md` (v2.3, Abschnitte 2, 13), `docs/plan/flutter-plan-redesign-v3.md` (Abschnitte 3.2, 4), die Pläne `f2-4b1` bis `f2-9`, die Design-Briefe v3 mit Ergänzungen 4 bis 8 und die Spezifikationen unter `docs/produkt/`. Vorgänger: `docs/plan/kriterienbericht-v1.md` (Ausschnitt 1, UI-1 bis UI-99; gilt für den Stand U4 und wird hier nicht neu bewertet, seine Tests laufen aber in der Gesamtsuite mit).

**Wie dieser Bericht entstand.** Beim Schreiben wurden **keine** Tests, Skripte, Stack- oder Docker-Läufe gestartet. Alle Zahlen stammen aus dem Auftrag des Orchestrators (Spalte „durch wen“ = O), aus `docs/UEBERGABE.md` und den Skriptköpfen (A) oder sind als nicht geprüft markiert. Geprüft wurde hier nur, dass die genannten Testdateien und Skripte im Repository **existieren**. Er ersetzt weder das Gesamtreview noch die Gesamt-Design-Abnahme (F2-R, stehen aus).

## 1. Bedeutung der Status

| Status | Bedeutung |
|---|---|
| **erfüllt** | Das Kriterium ist durch Prüfungen belegt, die der **Orchestrator selbst nachgelaufen** hat (O: Standardtests, Goldens, Matrizen, lokale Datenbank, Seed, format, analyze) und die grün waren. Urteilskriterien (z. B. UI-V3-83) zählen mit, wenn die Design-Abnahme sie freigegeben hat; das steht dann in der Bemerkung. Nachweis nennt Testdatei, Szenario oder Skript. |
| **teilweise** | Ein Teil ist durch O belegt. Der Rest ist **[D-offen]** (Gerät, Screenreader, Systemsignal), beruht **nur auf Agentenläufen** (A: Browser-Skripte, Mini-Stack), wurde nicht ausgeführt (z. B. Ende-zu-Ende der App gegen den Stack) oder hat eine bekannte, unbehobene Abweichung. Die Bemerkung nennt den offenen Teil. |
| **[D-offen]** | Hier nicht prüfbar, nur auf dem Gerät oder im echten Projekt. Prüfpunkt steht in Abschnitt 6 oder 7. |
| **nicht erfüllt** | Bewusst offen oder nicht gebaut. Bemerkung nennt den Grund und wer entschieden hat. |

Beleg-Kürzel: **U** Unit · **W** Widget · **C** statische Regel (`test/static/code_rules_test.dart`, `backend_rules_test.dart`) · **G** Golden · **M** Matrix (`test/matrix/`) · **DB** lokaler Datenbanktest (`supabase/tests/db`, Postgres 16 mit Nachbildung) · **ST** Stack-Test (`supabase/tests/stack`, Mini-Stack) · **N/S** Browser-Skript (`app/tool/screens/*.mjs`) · **R** Review bzw. Design-Abnahme · **D** Gerät. Spalte „Anz.“ = Zahl der Einzelkriterien, die die Zeile zusammenfasst.

## 2. Was in dieser Umgebung ausgeführt wurde

Alle Befehle im Verzeichnis `/home/user/test/app` mit `export PATH=/opt/flutter/bin:$PATH`, soweit nicht anders genannt.

| Lauf | Ergebnis | Durch wen | Anmerkung |
|---|---|---|---|
| `dart format --output=none --set-exit-if-changed lib test` | 0 Änderungen | **O** | |
| `flutter analyze` | sauber | **O** | Die befristete Ausnahme `deprecated_member_use: ignore` besteht weiter (Abschnitt 5). |
| `flutter test --exclude-tags golden,matrix` | 4049 Tests grün | **O** | `UEBERGABE.md` nennt noch 4041 (L8) bzw. 4044+ (L9); die Zahl 4049 stammt aus dem Auftrag. |
| `flutter test --tags golden` | 1304 Goldens grün | **O** | 234 + 42 + 10 nach Review/Abnahme neu aufgenommen (Auftrag des Nutzers „Neu aufnehmen, dann prüfen“), Stichprobenabnahme durch `ui-designer` ohne BLOCKER/MAJOR; eine Einzelfreigabe jedes Bildes durch den Nutzer ist nicht dokumentiert. |
| `flutter test --tags matrix`, Physio (`matrix_physio_test.dart`) | M-Layout 1688 + M-Modus 432 + M-Kontrast 1688 grün | **O** | Nach K5 (Regression von 267 roten M-Layout-Fällen behoben). |
| `flutter test --tags matrix`, Patienten-App (`matrix_test.dart`) | 3951 grün | **O** | Stand nach L8; seitdem nicht erneut gelaufen. |
| Lokale Datenbank `supabase/tests/run_local_pg.sh` (Postgres 16, Nachbildung) | 112 Dateien, 2642 Prüfungen grün, inkl. MIG-IDEM, Migration 13, `db/race/*`, `TSR_*` | **O** | Nachbildung ohne Storage-Dienst, GoTrue und PostgREST. |
| Seed (`tool/seed/`, lokal) | läuft | **O** | Der Teil über die Auth-Admin-API (DB-T40) ist nur am Stack gelaufen (A). |
| `tool/screens/main_smoke.mjs` | 22 Punkte ok | A | Browser, eigener Build von `lib/main.dart`. |
| `tool/screens/web_checks.mjs` | ohne Fehler (L7: 22/22; L8: Check (d) auf den Mehrzahl-Text angepasst, danach ohne Fehler) | A | Zahl nach der L8-Anpassung nicht ausdrücklich genannt. |
| `tool/screens/physio_checks.mjs` | 94 Punkte ok | A | Fake-Backend, Ablaufprüfung „Neuer Patient“. |
| `tool/screens/physio_image_checks.mjs` | ok | A | Dateidialog `file_selector_web`, acht EXIF-Ausrichtungen. Die 12-Megapixel-Messung (`--photo=`) ist optional; ob sie lief, ist nicht belegt. |
| `tool/screens/nav_checks.mjs` | 45 Punkte, keine Fehler | A | Die Erwartung im Skript (48) stammt aus einer älteren Fassung. |
| Mini-Stack (Postgres 17, GoTrue v2.180.0, PostgREST v13.0.7, Storage v1.28.2, `gateway.js` statt Kong, ohne Realtime) `up_docker.sh` + `run_stack.sh all` | 95 Dateien, 2460 Prüfungen grün | A | `supabase start` startet hier nicht (Realtime braucht IPv6). |
| `stack/T68_storage_exercise_images.sh` | 49/49; Bucket privat, 5 MiB, nur JPEG, `cache-control: max-age=0` | A | Nicht gegen Kong, nicht gegen `supabase start`. |
| `stack/T100_auth_signup_hook.sh` | 25/25 | A | Hook, Selbstregistrierung, `PUT /auth/v1/user`. |
| Review und Design-Abnahme je Lieferung (Opus bzw. Sonnet, eigene Läufe) | L3 bis L8 ohne offenen BLOCKER/MAJOR | R | Läufe der Reviewer sind nicht die des Orchestrators. |
| `shoot.mjs` (vollständiger Lauf mit Graustufen, Farbsehschwäche, Kontrastmessung) | **kein Lauf für den aktuellen Stand dokumentiert** | – | Zuletzt vor V3-K als „nicht gelaufen“ vermerkt. |
| App-Client gegen den Stack (Ende-zu-Ende) | **nicht ausgeführt** | – | Belegt sind Datenbank-, Auth- und Storage-Ebene per Skript, nicht die App darüber. |
| Gerät, TalkBack/VoiceOver, Cloud-Projekt, `cacheControl` im echten Browser, `supabase start`, Supabase-Cloud | **nicht geprüft** | – | Abschnitte 5 bis 7. |

## 3. Kriterien je Lieferung

### 3.1 L1 Redesign v3 (Design-Brief v3 mit Erratum E-V3-1 bis E-V3-7: UI-V3-1 bis UI-V3-100)

Die Kriterien V2-1 bis V2-75 (Brief v2) sind durch Brief v3 ersetzt (Redesign-Plan 3.2, 4); Manny-Look und Look-Schritt (V2-65 bis V2-75) leben in v3 weiter und stehen in der letzten Zeile dieses Abschnitts. L2 (Backend-Kern) steht in 3.2.

| ID | Anz. | Status | Nachweis | Bemerkung |
|---|---|---|---|---|
| UI-V3-1 | 1 | erfüllt | C Regeln 1, 2 | |
| UI-V3-2, 7 | 2 | erfüllt | U `theme/contrast_moss_test`, `contrast_schedule_test`, `tokens_test`, `roles_test` | Alle Paare Text 4,5:1, Ränder 3:1, hell und dunkel. |
| UI-V3-3, 14, 15, 16 | 4 | erfüllt | U `logic/display_settings_test`, `state/display_controller_test`; W `screens/tabs_profile_test` | Neustart über Store-Attrappe; Systemthema auf Gerät nicht geprüft. |
| UI-V3-4, 5 | 2 | erfüllt | C Regeln 3, 20; W Baum ohne `BackdropFilter` | |
| UI-V3-6 | 1 | erfüllt | W `theme/lead_text_test`; G | |
| UI-V3-8 | 1 | erfüllt | U `theme/fonts_test`; C Regel 22 | `OFL-Barlow.txt` liegt in `assets/fonts`. |
| UI-V3-9 | 1 | erfüllt | C Regel 22; U `theme/typography_test` | |
| UI-V3-10 | 1 | erfüllt | U `theme/typography_test`, `l10n/exercise_amount_text_test` | |
| UI-V3-11, 12, 13 | 3 | erfüllt | W `screens/home_shell_test`, `tabs_profile_test`; C Regel 19; N/S `nav_checks.mjs` (A) | |
| UI-V3-17 bis 24 (Heute A) | 8 | erfüllt | W `screens/today_screen_test`, `today/today_backend_test`, `today/today_contrast_test`; G `scenario_today_*` | Check-up (21), Kästchen (22), Training starten (23) wurden erst mit L3 bis L5 vollständig; siehe dort. |
| UI-V3-25 bis 29 (Heute D) | 5 | erfüllt | W `screens/today_screen_test`, `today/today_resolve_test`; G | |
| UI-V3-30, 31 | 2 | erfüllt | U `logic/path_view_model_test`, `logic/plan_training_test`, `today/today_finish_test` | Wochenziel „N von 4“ nie über 4. |
| UI-V3-32 bis 38 (Pfad A) | 7 | erfüllt | W `screens/path_screen_test`; U `logic/path_view_model_test`; G `scenario_path_*` | |
| UI-V3-39 bis 41 (Himmel) | 3 | erfüllt | U `path/iceberg_sky_test`, `theme/sky_tokens_test`, `logic/world_time_test`; `path/iceberg_contrast_test` | Testzeiten 04:59 bis 21:00 geprüft. |
| UI-V3-42 | 1 | erfüllt | W `path/iceberg_view_test`; G `scenario_iceberg_*` | `assets/eisberg/eisberg_szene.webp` liegt vor; Rückfall Code-Eisberg getestet. |
| UI-V3-43 bis 50 (Eisberg) | 8 | erfüllt | U `logic/iceberg_layout_test`; W `path/iceberg_view_test`, `phase_tabs_stages_test`, `overlay_placement_test`, `iceberg_notice_scroll_test`; C Regel 23 | |
| UI-V3-51 bis 56 | 6 | erfüllt | siehe 3.4 (L4) und 3.5 (L5): `session/session_screen_test`, `checkup/*`, `components/rating_scale_test` | |
| UI-V3-57 bis 60 | 4 | erfüllt | W `screens/code_start_test`, `v3_chats_start_test`, `onboarding_test`, `tabs_profile_test`, `record/*` | |
| UI-V3-61 | 1 | erfüllt | W `components/v3_components_test`; C Regel 4 | Sichtteil durch `ui-designer`. |
| UI-V3-62, 63 | 2 | erfüllt | W `components/stale_notice_test`, `cura_snackbar_test`; M | |
| UI-V3-64, 65 | 2 | erfüllt | U `l10n/texts_v3_test` | Kein „!“, kein Name im Titel. |
| UI-V3-66 | 1 | teilweise | M (Tap-Ziele ≥ 48 dp, Abstand ≥ 8 dp, alle Szenarien) | [D-offen] Layout-Inspektor auf dem Gerät (Abschnitt 6, G-6). |
| UI-V3-67, 68 | 2 | erfüllt | M-Layout 200 % und 320 × 568; G `_scale2`, `_320` | Systemschrift 200 % auf Android 14 (nichtlinear) nicht geprüft, Abschnitt 6, G-10. |
| UI-V3-69 | 1 | teilweise | W Semantik-Baum (`semantics`-Tests in den Screen-Tests); M-Kontrast `labeledTapTargetGuideline` | **[D-offen]** TalkBack/VoiceOver, Fokusring auf Moos auf dem Gerät (G-1). |
| UI-V3-70 | 1 | teilweise | U `theme/motion_test`; W/M-Modus „Bewegung reduzieren“; `web_checks.mjs` Teil (b) (A) | [D-offen] Systemschalter auf dem Gerät (G-2). |
| UI-V3-71 | 1 | teilweise | G (Graustufen-fähige Zustände); `shoot.mjs` mit CDP-Simulation | Der Lauf stammt aus V3-8; **für den aktuellen Stand nicht wiederholt**. |
| UI-V3-72 | 1 | teilweise | U Kontrast Hoher Kontrast; G `_hc`; M-Modus HC; `web_checks.mjs` (A) | [D-offen] Systemsignal auf iOS 13+/Android 14+ (G-3). |
| UI-V3-73 bis 79 (Physio) | 7 | erfüllt | siehe 3.6 bis 3.8: `physio/*`, `matrix/matrix_physio_test` | UI-V3-78 siehe UI-L8. |
| UI-V3-80, 81, 82 | 3 | erfüllt | C Regeln 20, 21, 22; U `theme/metrics_test` (Radien) | |
| UI-V3-83, 84 | 2 | erfüllt | R Design-Abnahme (`ui-designer`) | Urteilskriterien, nicht automatisch prüfbar. |
| UI-V3-85 bis 90 (ausgelassene Phase: Reiter, Knoten, Routen) | 6 | erfüllt | U `logic/path_view_model_test`, `path/skipped_path_test`; W `path/phase_tabs_stages_test`; G `scenario_path_plan_golden` | B1-A1 bis A5 (siehe 3.3). |
| UI-V3-91 bis 94 (Fahne, Karte, Ziel-Reiter) | 4 | erfüllt | W `path/skipped_path_test`, `iceberg_view_test`; G | Property-Test Phasen 1 bis 6, gespiegelt. |
| UI-V3-95 bis 97 (Spielplan) | 3 | erfüllt | W `screens/path_screen_test`; U `logic/path_view_model_test` | |
| UI-V3-98, 99 | 2 | erfüllt | W; M-Modus HC, 200 %; G `_hc`, `_scale2` | |
| UI-V3-100 | 1 | erfüllt | W `today/today_finish_test` | B2-A5. |
| V2-65 bis 68, 70 bis 75 (Manny-Look, Look-Schritt, Posen) | 10 | erfüllt | U `logic/migration_v2_test`, `migration_v3_test`, `manny_occasions_test`; W `components/manny_test`, `manny_bubble_test`, `screens/onboarding_test`; C Regel 18 | Halo und Scheibe (V2-69) entfielen mit Brief v3. |

### 3.2 L2 Backend-Kern und Spezifikation (Plan 13.1, 13.5; Akzeptanzkriterien der Spezifikationen unter `docs/produkt/`)

Die Akzeptanzkriterien der Spezifikationen stehen dort als P-1 bis P-5, A-1 bis A-4, T-1 und werden in Plan 13.1 den Prüfungen zugeordnet. Datenbank-Nachweise: `supabase/tests/db/` (112 Dateien, 2642 Prüfungen, O); am Stack zusätzlich alle `db/T<Zahl>*.sql` (A).

| ID | Anz. | Status | Nachweis | Bemerkung |
|---|---|---|---|---|
| P-1 AK 1 (Physio sieht nur die Praxis) | 1 | erfüllt | DB T06, T07; ST `run_stack.sh all` (A) | |
| P-1 AK 2 (Anmeldung, keine Selbstregistrierung) | 1 | teilweise | DB T100 (Migration 13); W `physio/physio_session_test`, `main_physio_test`; ST T100 25/25 (A) | Ende-zu-Ende und echte Konten (X2-13) offen; „Confirm email“ lokal nicht prüfbar (Abschnitt 4). |
| P-2 AK 1, 2 (Neuer Patient, Code einmalig) | 2 | erfüllt | DB T13, T33, T34, T35, T63, T64, T64b; W `physio/new_patient_page_test`, `new_patient_controller_test` | |
| P-3 AK 1, 2 (Plan speichern, Validierung) | 2 | erfüllt | DB T18 bis T24, T46; U `logic/plan_validation_test`; W `physio/plan_editor_page_test` | |
| P-3 AK 3 (Patient sieht den Plan) | 1 | teilweise | W `screens/bound_home_test`; Test L7-A14 | Ende-zu-Ende gegen den Stack nicht ausgeführt. |
| P-4 AK (Akte) | 1 | erfüllt | DB T15, T17, T44; W `physio/record_page_test` | |
| P-5 AK 1, 2 (Kacheln, Warnzeichen) | 2 | teilweise | DB T25, T57, T77, T79, T82, T90; W `physio/patient_overview_test` | Ende-zu-Ende nicht ausgeführt; Sichten mit echten Datenmengen unter RLS nicht geprüft. |
| P-5 AK 3 (kein Chat) | 1 | erfüllt | C Regel 25; DB T72 | |
| A-1 AK 1 bis 3 (Start mit Code, Einwilligung, Neubindung) | 3 | teilweise | DB T11, T12, T13, T33; W `screens/code_start_test`, `start_backend_test` | Formen und Fehlercodes am Mini-Stack (A); App-Client nicht gegen den Stack gelaufen. |
| A-2 AK 1, 2 (Heute aus dem Plan) | 2 | erfüllt | U `logic/plan_today_test`; W `today/*`; M | |
| A-3 AK (Tages-Check-up) | 1 | erfüllt | DB T27, T41, T56; siehe 3.5 | |
| A-4 AK 1 (Akte lesen) | 1 | erfüllt | W `record/*`; DB T15, T17 | A-4 AK 2 ist laut Plan zurückgestellt (O-5). |
| T-1 AK (Seed) | 1 | erfüllt | DB T45; Seed lokal (O); `tool/seed_test` | Admin-API-Teil (DB-T40) nur am Stack (A). |
| Entscheidungen N-14 bis N-18 (Plan 13.5: O-17, O-18, O-19, O-2, O-2a/b, E-28, N-15, O-41 bis O-43, N-18 u. a.) | 21 | erfüllt | U `logic/exercise_duration_test`, `fallback_today_test`, `path_from_phases_test`, `outbox_test`; DB T56, T57, T75, T77, T82, T85 | Je Entscheidung eine Zeile in Plan 13.5; alle Prüfwege laufen in O. |

### 3.3 L3 Patienten-App am Backend (L3-Z1 bis Z4, F2-4a, F2-4b1 bis b3)

| ID | Anz. | Status | Nachweis | Bemerkung |
|---|---|---|---|---|
| L3-Z1, Z2, Z3, Z4 | 4 | erfüllt | U `logic/path_view_model_test`, `path_from_phases_test`; W `path/skipped_path_test`; Demo-Tests und Demo-Goldens unverändert | |
| F2-4a A1 bis A11 (Code-Start, Einwilligung, Neubindung, Look-Schritt, Löschen mit Backend) | 11 | erfüllt | W `screens/code_start_test`, `start_backend_test`; U `data/account_deleter_test`, `account_repository_test`; G `scenario_code_start_golden` (86 `cs-*`) | Einwilligungsversion `physio_sharing-2` und `rejected`→„unerwartet“ mit dem Mini-Stack nicht ausdrücklich abgeglichen. Neubindung beider Geräte nur mit Fake. |
| B1-A1 bis A9 (Pfad aus Phasen, „ausgelassen“) | 9 | erfüllt | U `logic/path_view_model_test`; W `path/skipped_path_test`, `phase_tabs_stages_test`; G (46 `sk-*`) | |
| B1-A10 (Demo-Goldens byte-gleich) | 1 | erfüllt | G | Zum Zeitpunkt der Lieferung; spätere Lieferungen haben Goldens absichtlich geändert (Nutzerfreigaben je Lieferung). |
| B1-A11, A12 (Plan fehlt, Bound Home) | 2 | erfüllt | W `screens/path_backend_test`, `bound_home_test` | |
| B2-A1 bis A4 (Liste, Haken, Wochenziel, Streak) | 4 | erfüllt | U `logic/plan_today_view_test`, `plan_training_test`; W `today/today_backend_test`; `state/plan_training_session_test` | Ob der Server Ergebnisse für eine nach dem ersten Haken eingetauschte Position annimmt, ist auch am Mini-Stack nicht ausdrücklich geprüft. |
| B2-A5 bis A8 (Fertig für heute, RTS, ausgelassen) | 4 | erfüllt | W `today/today_finish_test`; U `logic/plan_today_test` | |
| B2-A9 bis A11 (Nicht aktuell, Laden, A10 „Nochmal senden“) | 3 | erfüllt | W `components/stale_notice_test`, `today/today_resolve_test`; U `backend/outbox_sender_test` | |
| B2-A12 (Schreibtor) | 1 | erfüllt | W/U `state/plan_training_session_test`; C Regel 15 | |
| B2-A13 (Demo unverändert) | 1 | erfüllt | G; W | |
| B2-A14, A15 (Feier, Tageswechsel) | 2 | erfüllt | W `screens/today_screen_test`; U `logic/day_rollover_test` | |
| B2-A16 (Semantik, 200 %, Kontraste) | 1 | erfüllt | M; W | Screenreader auf dem Gerät: G-1. |
| B2-A17 (Detail, Tauschen, Entfernen) | 1 | erfüllt | W `today/today_detail_backend_test` | |
| B3-A1 bis A4 (Zugang, Plan, Behandler, Termine lesen) | 4 | erfüllt | W `record/record_backend_test`, `record_appointment_row_test` | |
| B3-A5 (Anlegen/Ändern, UTC aus Ortszeit) | 1 | teilweise | W `record/appointment_sheet_test`; U Fixtures | Die Doppelstunden-Tests (Sommerzeitende) trennen nur unter `TZ=Europe/Berlin`; ob ein Lauf mit dieser Zeitzone stattfand, ist nicht belegt. |
| B3-A6 bis A12 (Löschen, `StatusChip`, Senden, Krankengeschichte, Zustände, Tor, Heute) | 7 | erfüllt | W `record/*`; U `state/appointment_session_test` | Abgelehnte Termin-Einträge fallen im Sender still weg (R9), ein gesendeter Termin fehlt nach Offline-Neustart bis zum ersten frischen Laden. |
| B3-A13 bis A16 (Zugänglichkeit, Texte, Demo, Datenschutz) | 4 | erfüllt | M; C; `record/record_contrast_test` | |

### 3.4 L4 Training (L4-A1 bis A24, UI-L4-1 bis UI-L4-50)

| ID | Anz. | Status | Nachweis | Bemerkung |
|---|---|---|---|---|
| L4-A1 bis A3 (Einstieg, Packliste) | 3 | erfüllt | W `session/session_screen_test`, `today/today_backend_test`; U `logic/packing_list_test` | |
| L4-A4, A5, A7 bis A10 (Übungsbildschirm, Zähler, Pause, Überspringen) | 6 | erfüllt | U `logic/session_machine_test`; W `session/session_screen_test`, `state/guided_session_test` | |
| L4-A6 (Zeitübung, Ton und Vibration) | 1 | teilweise | U `logic/session_cues_test` (feste Uhr, Fake-Cues) | [D-offen] Ton und Vibration auf dem Gerät (X2-9, G-9). |
| L4-A11, A12 (Beenden, Schmerz melden) | 2 | erfüllt | W `session/session_screen_test`; U `state/guided_session_test` | |
| L4-A13 (Hintergrund, Sperre, Neustart) | 1 | teilweise | W mit Lebenszyklus-Fake; `data/session_store_test` | [D-offen] echte Sperre und Hintergrund auf dem Gerät. |
| L4-A14, A15, A16 (Mitternacht, Offline, Streak) | 3 | erfüllt | U `logic/local_day_fixtures_test`, `outbox_test`; `state/guided_session_test` | Fixture `f_session_over_midnight.json`. |
| L4-A17, A18 (Abschluss, Check-up nach der Einheit) | 2 | erfüllt | W `checkup/checkup_ui_test`; U `logic/session_checkup_draft_test`, `abschluss_view_test`; `state/session_checkup_test` | |
| L4-A19, A20 (Schreibtor, Datenschutz) | 2 | erfüllt | C Regel 15 (`kMutatingControllerMethods`); W `state/session_checkup_test` | |
| L4-A21 (Zugänglichkeit) | 1 | erfüllt | M; G `scenario_session_*` (`_scale2`, `_320`) | Screenreader-Ansagen nur im Test. |
| L4-A22 (Datenbank, Migration 08) | 1 | erfüllt | DB T60, T70, T71, T73 und Katalogtests | |
| L4-A23, A24 (Regeln, Bestand) | 2 | erfüllt | C; G | |
| UI-L4-1 bis 7 (Gerüst) | 7 | erfüllt | W `session/session_screen_test`; M; C Regel 22 | |
| UI-L4-8 bis 16 (Zählen, Zeit, Satzpause, Übung geschafft) | 9 | erfüllt | W `session/session_screen_test`; U `logic/session_machine_test` | |
| UI-L4-17 bis 19 (Pausiert, Wiederaufnahme) | 3 | teilweise | W; U `data/session_store_test` | [D-offen] Sperre und Hintergrund auf dem Gerät. |
| UI-L4-20 bis 26 (Beenden, Schmerz melden) | 7 | erfüllt | W `session/session_screen_test`, `components/cura_dialog_test` | |
| UI-L4-27 bis 32 (Packliste) | 6 | erfüllt | W; U `logic/packing_list_test` | |
| UI-L4-33 bis 39 (Check-up nach der Einheit) | 7 | erfüllt | W `checkup/checkup_ui_test`, `components/rating_scale_test` | |
| UI-L4-40, 41 (Heute-Eintrag „Später“) | 2 | erfüllt | W `checkup/checkup_ui_test`, `today/today_backend_test` | |
| UI-L4-42 bis 44 (Abschluss) | 3 | erfüllt | W; U `logic/abschluss_view_test` | |
| UI-L4-45 bis 47 (Timer, Zähler im Detail) | 3 | erfüllt | W `today/detail_timer_test`; G `scenario_detail_timer_golden` | |
| UI-L4-48 (leere Segmente, Kontur) | 1 | erfüllt | U `theme/segment_open_edge_test`; M-Kontrast | |
| UI-L4-49 (Ton und Vibration folgen den Einstellungen) | 1 | teilweise | U/W mit Fake-Cues | [D-offen] Gerät (G-9). |
| UI-L4-50 (Texte) | 1 | erfüllt | U `l10n/texts_v3_test`; C Regel 8, 10 | |

### 3.5 L5 Tages-Check-up, Warnzeichen, Kürzung, Frage an den Physio (L5-A1 bis A16, UI-L5-1 bis UI-L5-41)

| ID | Anz. | Status | Nachweis | Bemerkung |
|---|---|---|---|---|
| L5-A1 bis A4 (Karte, Wegklicken, Senden, verspätet) | 4 | erfüllt | W `checkup/daily_checkup_ui_test`; U `logic/daily_checkup_draft_test`; `state/daily_checkup_session_test`; DB T55, T83 | L5-A2: Karte nur über „Rückgängig“ erreichbar (Abweichung von Brief 2.3 bekannt). |
| L5-A5, A6 (Warnzeichen, MINOR-G) | 2 | erfüllt | DB T25, T57, T61, T77, T82, T84, T87, T88 | Stack: alle `T<Zahl>` grün (A). |
| L5-A7, A8 (fester Hinweis, Stimmung ohne Reaktion) | 2 | erfüllt | DB T58; W `checkup/daily_checkup_ui_test`; U `backend/fake_daily_checkup_test` | Rückgabeform `warning_raised` am Mini-Stack passend gemeldet (A, X2-L5); am echten Projekt offen. |
| L5-A9, A10 (Kürzung, Haken und Streak unberührt) | 2 | erfüllt | U `logic/fallback_today_test`, `shortening_view_test`; W `today/today_backend_test` | Randwerte 5/6 getestet. |
| L5-A11 (Frage an meinen Physio) | 1 | erfüllt | W `questions/question_screen_test`; U `logic/question_view_test`, `data/question_draft_store_test`; DB T52, T54, T79 | |
| L5-A12, A13 (Schreibtor, Datenschutz, Löschen) | 2 | teilweise | C Regel 15; U `state/question_draft_session_test`; DB T29, T43, T71 | `BackendFailure.message` kann Zeilendaten enthalten (M6 aus L6): Behebung nicht dokumentiert (Abschnitt 5). |
| L5-A14 (Zugänglichkeit und Layout) | 1 | erfüllt | M; G | |
| L5-A15, A16 (Datenbank, Bestand) | 2 | erfüllt | DB (112 Dateien); G | |
| UI-L5-1 bis 6 (Karte) | 6 | erfüllt | W `checkup/daily_checkup_ui_test`; G `scenario_checkup_golden` (`dc-*`) | |
| UI-L5-7 bis 17 (Sheet, Ablauf, PainSlider) | 11 | erfüllt | W; `components/pain_slider_test`, `rating_scale_test`; U `logic/daily_checkup_draft_test` | |
| UI-L5-18 bis 21 (fester Hinweis) | 4 | erfüllt | W; G | Live-Region nur im Test; Screenreader G-1. |
| UI-L5-22, 23 (Stimmung) | 2 | erfüllt | W über alle fünf Werte | |
| UI-L5-24 bis 28 (Kürzung) | 5 | erfüllt | W; U `logic/shortening_view_test`; G `kz-*` | |
| UI-L5-29 bis 38 (Frage an meinen Physio) | 10 | erfüllt | W `questions/question_screen_test`; G `fq-*` | `doppeltes Aktualisieren` in `fq-stale` als Restpunkt (UEBERGABE L5). |
| UI-L5-39 bis 41 (Querschnitt, Texte, Goldens) | 3 | erfüllt | M; `l10n/texts_v3_test`; G | |

### 3.6 L6 Physio-Grundgerüst (L6-A1 bis A17, UI-L6-1 bis UI-L6-74)

| ID | Anz. | Status | Nachweis | Bemerkung |
|---|---|---|---|---|
| L6-A1, A2 (Einstieg, Anmeldung) | 2 | erfüllt | W `physio/main_physio_test`, `physio_session_test`; U `backend/supabase_physio_late_sign_in_test`; N/S `main_smoke.mjs` (A) | |
| L6-A3, A4 (Shell, Konto) | 2 | erfüllt | W `physio/physio_ui_test`, `physio_shell_guard_test` | Grenzen 839/840 getestet. |
| L6-A5, A6, A7 (Liste, Warnmarker, Hauptphysio) | 3 | erfüllt | U `logic/physio_patient_list_test`, `physio_warnings_test`; W `physio/patient_list_controller_test`; DB T48, T49, T86 | |
| L6-A8 (Neuer Patient, unter 30 s) | 1 | teilweise | W `physio/new_patient_page_test`, `new_patient_controller_test`; DB T63, T64, T64b | Die 30-Sekunden-Messung stammt nur aus `physio_checks.mjs` (A, Fake-Backend); reale Bedienzeit nicht gemessen. |
| L6-A9 (Neuer Code) | 1 | erfüllt | W; DB T13 | |
| L6-A10, A11 (Plan-Editor bearbeiten, speichern) | 2 | erfüllt | W `physio/plan_editor_page_test`, `plan_edit_controller_test`; U `logic/plan_draft_test`, `plan_validation_test`; DB T20 bis T24, TSR_N5 | |
| L6-A12 (Akte-Pflege) | 1 | erfüllt | W `physio/record_page_test`, `record_controller_test`; DB T44 | |
| L6-A13 (Regeln) | 1 | erfüllt | C Regeln 24 bis 26; `static/backend_rules_test` | |
| L6-A14 (Datenschutz) | 1 | teilweise | C Regel 26; W | M6 (`BackendFailure.message` kann Zeilendaten enthalten) im Quellstand nicht als behoben dokumentiert. |
| L6-A15, A16, A17 (Layout, Datenbank, Bestand) | 3 | erfüllt | `matrix/matrix_physio_test` (390 × 844, 320 × 568, 1024 × 768, 1280 × 800); DB; G | |
| UI-L6-1 bis 7 (Shell) | 7 | erfüllt | W `physio/physio_ui_test`; M | Tastaturwege auch in `physio_checks.mjs` (A). |
| UI-L6-8 bis 13 (Anmeldung) | 6 | erfüllt | W `physio/physio_ui_test`, `physio_session_test` | |
| UI-L6-14, 15 (Konto, Platzhalter) | 2 | erfüllt | W | Platzhalter „Übungen“ ist seit L8 durch die Seite ersetzt. |
| UI-L6-16 bis 25 (Patientenliste) | 10 | erfüllt | W `physio/patient_list_controller_test`; U `logic/physio_patient_list_test`; G | |
| UI-L6-26 bis 30 (Formular „Neuer Patient“) | 5 | erfüllt | W `physio/new_patient_page_test` | |
| UI-L6-31, 32 (QR, Teilen) | 2 | teilweise | W (Größe ≥ 200 dp, Schwarz auf Weiß, Ruhezone); C Regel 24 | [D-offen] Lesbarkeit mit echter Handykamera; `share_plus` auf dem Gerät (G-11). |
| UI-L6-33, 34 | 2 | erfüllt | W; M | |
| UI-L6-35 bis 40 (Patientenseite) | 6 | erfüllt | W `physio/patient_page_controller_test`, `patient_overview_test` | |
| UI-L6-41 bis 58 (Plan-Editor) | 18 | erfüllt | W `physio/plan_editor_page_test`; M; G | Ordnen ohne Ziehen und Tastatur getestet. |
| UI-L6-59 bis 64 (Akte) | 6 | erfüllt | W `physio/record_page_test` | |
| UI-L6-65 bis 74 (Querschnitt) | 10 | erfüllt | M-Layout, M-Modus, M-Kontrast Physio; C; G (301 neu, 95 geändert, vom Nutzer am 2026-12-22 freigegeben) | |

### 3.7 L7 Physio-Patientenübersicht (L7-A1 bis A21, UI-L7-1 bis UI-L7-46)

| ID | Anz. | Status | Nachweis | Bemerkung |
|---|---|---|---|---|
| L7-A1 bis A3 (Aufbau, Kopf, Zustände) | 3 | erfüllt | W `physio/patient_overview_test`; M-Layout Physio | Messwerte „ohne Scrollen“: 742/800 dp bei 1280 × 800, 756/768 dp bei 1024 × 768 (Agent). |
| L7-A4 bis A8 (Kacheln, Trend, Training, Übungen, Phase) | 5 | erfüllt | U `logic/patient_board_test`, `pain_series_test`, `phase_summary_test`; DB T79, T90, T91 | |
| L7-A9, A10 (gesehen, Fragen) | 2 | erfüllt | DB T53, T89; W `physio/patient_board_controller_test` | |
| L7-A11 (Notiz) | 1 | erfüllt | DB T50, T51, T92; W `physio/note_controller_test`, `notes_history_test` | Notizen bleiben nach „Alles löschen“ (O-9, Text offen). |
| L7-A12, A13, A14 (Historie, neue Verletzung, Patient nach Wechsel) | 3 | erfüllt | U `logic/injury_history_test`, `new_injury_form_test`; DB T62, T78; W `physio/new_injury_controller_test`; `state/new_injury_patient_test` | Das Entfernen der Advisory-Lock-Sperre in `start_new_injury` wird von den Tests nicht erkannt. |
| L7-A15, A16 (L5-Auflagen, Datenbank) | 2 | erfüllt | DB T87, T88, T91, T92; DB 112 Dateien | Sichten unter RLS mit echten Datenmengen nicht geprüft. |
| L7-A17 (Rennen, Sitzung) | 1 | erfüllt | DB `race/*`; W Controller-Tests | |
| L7-A18 (Datenschutz) | 1 | teilweise | C Regeln 24 bis 26 | M6 wie bei L6-A14. |
| L7-A19, A20, A21 (Layout, Bestand, Brief) | 3 | erfüllt | M-Layout (839/840, 1023/1024, 200 %); G (108 freigegeben); R | |
| UI-L7-1 bis 6 (Aufbau) | 6 | erfüllt | W; M | Spaltenversatz zwischen den drei Kachelreihen als bekannter Restpunkt. |
| UI-L7-7 bis 18 (Kacheln) | 12 | erfüllt | W `physio/patient_overview_test`; U `logic/patient_board_test` | |
| UI-L7-19, 20 (gesehen) | 2 | erfüllt | DB T89; W | |
| UI-L7-21 bis 24 (Details) | 4 | erfüllt | W | |
| UI-L7-25 bis 30 (Fragen, Notizen) | 6 | erfüllt | W `physio/note_controller_test`; DB | |
| UI-L7-31 bis 36 (Historie, Neue Verletzung) | 6 | erfüllt | W; U | |
| UI-L7-37 bis 40 (Zustände, Layout) | 4 | erfüllt | W `physio/patient_overview_test`; M-Layout Physio | `hasFailed` zählt ausgeblendete Kacheln (nur die Ansage betroffen). |
| UI-L7-41 (Tastatur, Fokusring) | 1 | teilweise | W; `physio_checks.mjs` (A) | Fokus der Snackbar und Screenreader nur im Test, [D-offen] G-1, G-18. |
| UI-L7-42 bis 46 (PainBars, Kontrast, Unslop, Texte, Goldens) | 5 | erfüllt | W; M-Kontrast; C; G | |

### 3.8 L8 Übungs-Baukasten mit Bildern (L8-A1 bis A20, UI-L8-1 bis UI-L8-44)

| ID | Anz. | Status | Nachweis | Bemerkung |
|---|---|---|---|---|
| L8-A1 bis A3 (Liste, Pflichtfelder, Felder) | 3 | erfüllt | U `logic/exercise_list_test`, `exercise_form_test`; W `physio/exercise_pages_test`, `exercise_list_controller_test`; DB T18, T19, T66 | |
| L8-A4, A5 (Zuweisung, „Damit anfangen“) | 2 | erfüllt | U `logic/exercise_assignment_test`; DB T65, T67, T68a, T80, T96 | |
| L8-A6, A7 (Wiederholung, Konflikt) | 2 | erfüllt | DB T96, T98, T99; W `physio/exercise_edit_controller_test` | |
| L8-A8 (Bild hochladen, Formate, Fehler) | 1 | teilweise | U `logic/exercise_image_test`, `exercise_image_prepare_test`; W `physio/exercise_image_widgets_test`; N/S `physio_image_checks.mjs` (A) | [D-offen] echter Dateidialog und Aufnahme auf dem Handy, Kamera/Galerie (G-7 bis G-9). |
| L8-A9 (keine Metadaten, Ausrichtung) | 1 | erfüllt | U `logic/exercise_image_prepare_test` mit `test/fixtures/images/` (`orient_1` bis `orient_8`, `comment.jpg`) | ICC-Profil wird entfernt (angenommen). Browserlauf mit allen acht Ausrichtungen (A). |
| L8-A10 (Entfernen, Ersetzen) | 1 | erfüllt | DB T69, T99, T99b; W `physio/exercise_edit_controller_test` | |
| L8-A11 (Bild beim Patienten) | 1 | erfüllt | W `today/exercise_images_ui_test`; U `backend/supabase_patient_images_test`, `state/exercise_image_store_test`; G `scenario_exercise_images_golden` (`ex-img-*`) | Offline mit Fake; echtes Offline auf dem Gerät nicht geprüft (G-13). |
| L8-A12 (Zugriff Storage) | 1 | teilweise | DB T68a, T68b (Nachbildung ohne Storage-Dienst, O); ST T68 49/49 (A) | Echtes Verhalten (Bucket privat, 5 MiB, JPEG, Policies) nur durch den Agentenlauf am Mini-Stack belegt. |
| L8-A13 (Alles löschen, Bildspeicher) | 1 | erfüllt | U `state/exercise_image_store_test`, `data/account_deleter_test` | |
| L8-A14 (Datenbank) | 1 | erfüllt | DB 112 Dateien/2642 Prüfungen inkl. MIG-IDEM | |
| L8-A15 (Rennen, Sitzung) | 1 | erfüllt | W `physio/exercise_ui_corrections_test`, `exercise_edit_controller_test`; DB T96 | |
| L8-A16 (Datenschutz) | 1 | teilweise | C Regel 26; W | M6 wie bei L6-A14; Dateinamen kommen in Dateimeldungen der Oberfläche vor (gewollt, UI-L8-15). |
| L8-A17 (Detail) | 1 | erfüllt | W `today/today_detail_backend_test`, `exercise_images_ui_test` | |
| L8-A18 (Zugänglichkeit, Layout) | 1 | erfüllt | M-Layout 1688, M-Modus 432, M-Kontrast 1688 (Physio), 3951 (Patienten-App) | Banner-Abstand in `ph-ex-img-failed_1280` 19 dp statt 32 und Material-Feld bei 200 % (Abschnitt 5). |
| L8-A19 (Bestand) | 1 | erfüllt | G (234 + 42 + 10 neu aufgenommen); `physio_checks.mjs` (A) | |
| L8-A20 (Brief) | 1 | teilweise | R Design-Abnahme ×3; Review | Limit-Knopf nicht per Tab fokussierbar (UI-L8-16), Brief nicht nachgeführt (Vorschau ohne `ExerciseRow`, Detail-Block, Mindesthöhe Session-Bild, 24 dp Chip-Abstand), Löschen entfällt (Abweichung a). |
| UI-L8-1 bis 7 (Liste, Katalog, Kopie anlegen) | 7 | erfüllt | W `physio/exercise_pages_test`, `exercise_thumbnails_test`; U `logic/exercise_list_test` | Titelbild wird für sichtbare Zeilen geladen (Nutzerentscheidung); Datenmenge siehe Abschnitt 5. |
| UI-L8-8 bis 13 (Baukasten, Vorschau, Validierung, Material) | 6 | erfüllt | W `physio/exercise_pages_test`; U `logic/exercise_form_test` | Vorschau ohne `ExerciseRow` (Abweichung). |
| UI-L8-14, 15 (Dateiauswahl, Auswahlregeln) | 2 | teilweise | U `logic/exercise_image_test`; W; N/S `physio_image_checks.mjs` (A) | [D-offen] Dateidialog auf dem Gerät (G-8). |
| UI-L8-16 (Limit erreicht) | 1 | teilweise | W `physio/exercise_image_widgets_test` | „Deaktiviert, fokussierbar“ ist nicht erfüllt: Der Limit-Knopf ist per Tab nicht fokussierbar (`CuraPressable`), bekannter Restpunkt. |
| UI-L8-17 bis 21 (Bildzeilen, Panel, Entfernen, Speichern) | 5 | erfüllt | W `physio/exercise_image_widgets_test`, `exercise_ui_corrections_test`; G | MINOR 6 (Bild-Panel: Trennlinie über Fuß, Vorschau 180 bis 200 dp, Knopf angeschnitten) offen. |
| UI-L8-22 bis 27 (Zuweisung) | 6 | erfüllt | W `physio/exercise_pages_test`; U `logic/exercise_assignment_test`; DB T67 | |
| UI-L8-28 bis 30 (Speichern, Fehler, Teilerfolg) | 3 | erfüllt | W `physio/exercise_edit_controller_test` | MINOR 5 (Material-Feld bei 200 %, Knopf darunter ab Faktor 1,5) offen. |
| UI-L8-31 (Übung löschen) | 1 | nicht erfüllt | – | Bewusst nicht gebaut: Nutzerentscheidung F3 „Bearbeiten ja, Löschen nicht in L8“ (Plan 12, Freigabe 2026-12-22). Das Recht für ungenutzte Übungen besteht in der Datenbank. |
| UI-L8-32 (Änderung durch anderen Physio) | 1 | erfüllt | W `physio/exercise_edit_controller_test` (`ExerciseSaveState.conflict`); Text `exConflictTitle` | |
| UI-L8-33 bis 35 (Patienten-App: Liste, Detail, Session) | 3 | erfüllt | W `today/exercise_images_ui_test`, `ui/cover_sized_test`; G `ex-img-*` | Scroll-Verhalten der Titelbilder auf dem Gerät nicht geprüft (G-14). |
| UI-L8-36 bis 38 (Laden, Fehler, Offline, Alt-Text) | 3 | erfüllt | W; `physio_checks.mjs`/`web_checks.mjs` Check (d) (A) | |
| UI-L8-39 bis 43 (Querschnitt) | 5 | erfüllt | M; C; G | UI-L8-40: Tabfolge ohne Limit-Knopf (siehe UI-L8-16). |
| UI-L8-44 (Goldens) | 1 | erfüllt | G (1304 gesamt, O) | |

UI-L8-40 (Tastatur) ist in „UI-L8-39 bis 43“ als erfüllt gezählt, mit der einen Ausnahme des Limit-Knopfs aus UI-L8-16.

## 4. Nachtrag L9: Stack, Hook, Auth-Konfiguration, Fehlerabbildung (Paket F2-10)

Plan Ausschnitt 2, Abschnitt 2.2: „Ende-zu-Ende gegen lokalen Supabase-Stack, Stack-Wiederholung ausgewählter DB-Tests, Kriterienbericht v2, Gesamtreview und Design-Abnahme“.

| Punkt | Status | Nachweis | Bemerkung |
|---|---|---|---|
| Lokaler Stack (X2-8) | teilweise | `supabase/tests/stack/up_docker.sh`, `down_docker.sh`, `run_stack.sh` (A) | Postgres 17, GoTrue, PostgREST, Storage, `gateway.js` statt Kong. **Kein** Realtime, Kong, Studio, Mail. Die Supabase-CLI startet in dieser Umgebung nicht (Realtime braucht IPv6, Fehler `eafnosupport`). |
| Stack-Wiederholung der DB-Tests | teilweise | `run_stack.sh all`: 95 Dateien, 2460 Prüfungen (A) | Nicht am Stack: `db/race/*.sh`, `TSR_*.sql`, MIG-IDEM. T01, T02, T68b berücksichtigen den Stack (README). |
| T68 Storage am Stack | teilweise | `T68_storage_exercise_images.sh` 49/49 (A); `T68_stub_selftest.sh` | Bucket privat, JPEG ≤ 5 MiB, Policies, signierte URLs, Pfad-Tricks. `cache-control: max-age=0` am Stack gemessen; die Wirkung von `cacheControl` im echten Browser nicht. |
| Seed am Stack (DB-T40) | teilweise | Seed über Admin-API (A) | Lokal ohne Auth-Admin läuft der Seed in O. |
| Migration 13 (Signup-Hook `app.before_user_created`) | erfüllt (lokal) | DB `T100_auth_signup_hook.sql` (O); ST `T100_auth_signup_hook.sh` 25/25 (A) | Erlaubt ohne Admin-API nur anonyme Konten; `SECURITY INVOKER`. Hook-Wirkung am echten GoTrue nur durch den Agentenlauf. |
| `config.toml` | teilweise | Abgleich im Stack (A) | `major_version` 17 (16 war ungültig), E-Mail-Anmeldung an (Hook greift), `[inbucket]` für CLI 2.54 wiederhergestellt (Commits `3c5f414`, `8cfa988`). Gilt nur lokal; nie `supabase config push`. |
| Fehlerabbildung Storage | erfüllt | U `backend/supabase_errors_test`, `supabase_physio_exercises_test`, `supabase_patient_images_test` (O) | Fehlende oder fremde Datei → `storage_not_found`; abgelaufenes oder ungültiges JWT → Anmeldefehler (Sitzung einmal erneuern). Der Fall mit maskierten Anführungszeichen im rohen Körper ist Teil der Tests. |
| Keine Selbstregistrierung (X2-2, berichtigt) | teilweise | ST T100 (A) | Registrierung bleibt **an**, damit anonyme Patientensitzungen gehen; der Hook sperrt E-Mail, OTP, Telefon. „Confirm email“ ist im echten Projekt Pflicht (X2-HOOK) und lokal nicht prüfbar. |
| Bekannte Grenze: `PUT /auth/v1/user` | nicht erfüllt | ST T100 (A) | Nutzerentscheidung: dokumentieren, nicht schließen (kein Trigger auf `auth.users`). Ungebundenes Konto sieht nichts, gebundener Patient bekommt keine Zusatzrechte, löst keine zweite Einladung ein. Sein Zugang wird aber dauerhaft und geräteübergreifend nutzbar, die E-Mail liegt in `auth.users`. Bewusst nicht geschlossen. |
| Ende-zu-Ende der App gegen den Stack | nicht erfüllt | – | Nicht ausgeführt. Keine App-Läufe (`main.dart`, `main_physio.dart`) mit `SUPABASE_URL` gegen den Mini-Stack; Formen und Fehlercodes wurden per Skript gegen die Erwartung der App geprüft (A). |
| Gesamtreview und Gesamt-Design-Abnahme (F2-R) | nicht erfüllt | – | Noch nicht ausgeführt; folgende Pakete nach F2-10. |

## 5. Offene Punkte und Restrisiken

| Nr. | Punkt | Wirkung | Quelle |
|---|---|---|---|
| R-1 | **L8 MINOR 5:** Material-Feld bei 200 % Schrift eng, Knopf darunter ab Faktor ~1,5 | UI-L8-28 bis 30, Layout; Matrix grün | UEBERGABE L8 |
| R-2 | **L8 MINOR 6:** Bild-Panel: Trennlinie über dem Fuß, Vorschau 180 bis 200 dp, Knopf angeschnitten | UI-L8-17 bis 21 | UEBERGABE L8 |
| R-3 | **Banner-Abstand** in `ph-ex-img-failed_1280` 19 dp statt 32 | Optik | UEBERGABE L8 |
| R-4 | **Chip-Abstand 24 dp** (und weitere Punkte) nicht im Brief E-V3-12 nachgeführt: Vorschau ohne `ExerciseRow`, Detail-Block, Mindesthöhe Session-Bild, Limit-Knopf gesperrt | L8-A20 | UEBERGABE L8 |
| R-5 | **`[Vorschlag]`-Kommentare in den Strings** vor dem Zusammenführen entfernen: 35 Zeilen in `app/lib/l10n/strings_de.dart`, 43 in `strings_physio_de.dart` (`exSavedOpen` u. a.) | Wortlaut ist nicht als endgültig freigegeben gekennzeichnet | `grep` im Repository |
| R-6 | **Limit-Knopf nicht per Tab fokussierbar** (`CuraPressable`) | UI-L8-16, UI-L8-40 | UEBERGABE L8 |
| R-7 | **`T68_data.sql`: `\quit 3` endet mit Exit 0** (psql) | Ein Fehler im Datenblock lässt `T68_storage_exercise_images.sh` nicht rot werden, sofern die Auswertung nicht selbst auf fehlende Daten prüft | `supabase/tests/stack/T68_data.sql` Zeilen 47, 53; UEBERGABE L9 |
| R-8 | **Umgehung `PUT /auth/v1/user`** (anonyme Sitzung gibt sich E-Mail und Passwort) | Nutzerentscheidung: dokumentieren; Pflicht „Confirm email“; `physios`-Zeilen nur für frisch per Admin-API angelegte Konten | `supabase/tests/README.md` |
| R-9 | **Titelbild-Datenmenge**: Titelbilder werden für sichtbare Zeilen geladen, je als volles JPEG bis 1600 px | Mobilfunk und lange Listen; nicht gemessen | UEBERGABE L8 |
| R-10 | **Scroll-Verhalten der Titelbilder** auf Gerät und im Browser | nicht geprüft | UEBERGABE L8 |
| R-11 | **R2-21 (Kürzung ab Schmerz 6 greift häufiger als die Warnzeichen ab 7)**: Wirkung in der Praxis **nicht beobachtet**. Belegt sind nur die Schwellen: E-28 = 6 (`logic/fallback_today_test`), Warnzeichen 7, Anstieg 3, Schwellung 3 (DB T77, T82) | Es gab keine echten Nutzungsdaten. Der Hinweis „Heute etwas kürzer“ erklärt die Kürzung (UI-L5-24) | Plan Ausschnitt 2, R2-21 |
| R-12 | **`BackendFailure.message` kann Zeilendaten enthalten** (M6, offen seit L6); Gewicht mit mehr als zwei Nachkommastellen (M9); Konflikt nach verlorener Antwort (M5) | L5-A12/A13, L6-A14, L7-A18, L8-A16 | UEBERGABE L6 |
| R-13 | `deprecated_member_use: ignore` und `material_ui`-Migration: befristet bis nach L9 | `analyze` ist nur mit dieser Ausnahme sauber | UEBERGABE |
| R-14 | **Nicht am Stack, nur lokal:** `db/race/*.sh`, `TSR_*`, MIG-IDEM; T02 ist am Stack nur eingeschränkt aussagekräftig (`postgres` hat dort BYPASSRLS) | Rennbedingungen nicht am echten Postgres wiederholt | `supabase/tests/README.md` |
| R-15 | Doppelstunden-Tests (Sommerzeitende) trennen nur unter `TZ=Europe/Berlin`; ob ein Lauf mit dieser Zeitzone stattfand, ist nicht belegt | B3-A5 | UEBERGABE L3 |
| R-16 | Akzeptiertes Restrisiko: signierte Bild-URLs überleben Verletzungswechsel und Kontolöschung bis zum Ablauf | Datenschutz | UEBERGABE L8 |
| R-17 | Notizen bleiben nach „Alles löschen“ (O-9, Text für die Patienten-App offen); `idempotency_mismatch` verrät die Existenz einer fremden Check-up-ID | Datenschutz, gering | UEBERGABE L4, L7 |
| R-18 | Ton und Vibration, Sperre und Hintergrund, Screenreader nur mit Fakes geprüft | Abschnitt 6 | UEBERGABE L4 |
| R-19 | Vollständiger `shoot.mjs`-Lauf (Graustufen, Farbsehschwäche, Kontrast aus Bildern) für den aktuellen Stand nicht gelaufen | UI-V3-71 | UEBERGABE |
| R-20 | Die 14 Richtwert-Befunde der Matrix (Pfad/Eisberg-Hinweise) sind Richtwerte, keine Fehler; die Patienten-Matrix lief zuletzt nach L8 | M | UEBERGABE L4 |
| R-21 | Sichten unter RLS mit echten Datenmengen nicht geprüft; Realtime und Kong sind nicht Teil des Mini-Stacks | Leistung und Rechte im echten Projekt | UEBERGABE L7, L9 |
| R-22 | Ablaufprüfung „Neuer Patient unter 30 s“ nur mit Fake-Backend im Browser gemessen | L6-A8 | `physio_checks.mjs` |

## 6. Geräteprüfliste für den Nutzer

Die Liste ersetzt die Prüfliste D-1 bis D-14 aus Bericht v1, Abschnitt 5, soweit sie sich geändert hat (Blur und Welt gibt es nicht mehr; D-4 entfällt in der alten Form). Für Android: Emulator oder Gerät mit `flutter run --profile`; für iOS: Xcode. Physio-Bereich zusätzlich im Browser am Handy und am Rechner.

| Nr. | Prüfpunkt | Kriterien | Vorgehen und Erwartung |
|---|---|---|---|
| G-1 | **TalkBack und VoiceOver** (UI-V3-69) | UI-V3-69, UI-L4-5, UI-L5-11/18 bis 21, UI-L7-41, UI-L8-38 | Alle Screens beider Apps durchgehen. Labels aus Brief Abschnitt 9; Szene, Himmel und Stapelkanten werden nicht gelesen; Fokusring 3 dp auf allen Flächen sichtbar, auch auf Moos. Ansagen: Zähler, Timer („noch 10 Sekunden“), „Pausiert“, Check-up-Fragen, fester Hinweis, Upload-Status. |
| G-2 | Bewegung reduzieren (Systemoption) | UI-V3-70 | Keine Animation über 120 ms; Zahlen springen; Fortschrittsring darf drehen. |
| G-3 | Hoher Kontrast (iOS 13+, Android 14+) | UI-V3-72 | Karten mit Rand, `text2`/`text3` = `text1`, Code-Eisberg statt Bild, Strichmuster bleiben. |
| G-4 | **Leistung der Eisberg-Szene** auf einem Mittelklassegerät | UI-V3-42 bis 50 | `flutter run --profile`, Pfad scrollen und Reiter wechseln; Performance-Overlay, keine dauerhaften Frames über 16 ms. Messung dokumentieren. |
| G-5 | Tastatur und Fokus | UI-V3-67/68, UI-L5-12/37 | 320 × 568 mit echter Tastatur: Check-up, Frage an den Physio, „Deine Daten“; „Speichern“ bleibt erreichbar. |
| G-6 | Tap-Ziele | UI-V3-66 | Semantik-Debugging bzw. Layout-Inspektor: alle Ziele ≥ 48 × 48 dp, Abstand ≥ 8 dp. |
| G-7 | **Bild-Upload und Aufbereitung auf einem echten Handy** | L8-A8/A9, UI-L8-14/15 | Foto aus der Kamera (12 MP) und Galerie wählen: Drehung stimmt, kein EXIF/GPS in der hochgeladenen Datei, Dauer von „Speichern“ bis „Übung gespeichert“ (`physio_image_checks.mjs --photo=`). |
| G-8 | **Dateidialog** (Browser am Handy, Rechner; `file_selector`) | UI-L8-14/15 | Mehrfachauswahl, Abbruch ohne Meldung, falsches Format, über 20 MB, unlesbare Datei: jeweils eigene Meldung mit Dateiname. |
| G-9 | **Kamera/Galerie**: Was der Systemdialog anbietet | UI-L8-14 | Prüfen, ob auf Android und iOS Kamera und Galerie zur Auswahl stehen. Ob `file_selector` das so tut, ist nicht belegt; der Plan nahm Dateiauswahl an. |
| G-10 | Systemschrift 200 % (Android 14, nichtlinear) | UI-V3-67, UI-L8-39 | Sheets, Dialoge, Baukasten (Material-Feld, MINOR 5), Check-up: nichts abgeschnitten, Primärknopf erreichbar. |
| G-11 | **QR und Teilen** | UI-L6-31/32 | QR mit einer echten Handykamera scannen; „Teilen“ (`share_plus`) bzw. „Link kopieren“. |
| G-12 | Ton und Vibration der Session (X2-9) | L4-A6, UI-L4-49 | Timer-Ende, Satzpause; Schalter in Profil → Darstellung wirkt; Sperre und Hintergrund pausieren die Session, Wiederaufnahme nach Neustart. |
| G-13 | **Offline** | L8-A11, UI-L8-37, B2-A11 | Flugmodus: Heute abhaken, Check-up, Frage, Termin (Warteschlange mit `StatusChip`), Bilder zeigen die Illustration; nach Rückkehr wird gesendet. |
| G-14 | **Scroll-Verhalten der Titelbilder** und Datenmenge | UI-L8-1/33, R-9 | Physio-Liste und Plan-Katalog mit vielen Bildern auf Mobilfunk: Ruckeln, Datenverbrauch. |
| G-15 | Gerätedatum und Zeitzone, Sommerzeit | UI-42 (v1), B3-A5 | Datum auf den Folgetag stellen; Termin um die Zeitumstellung anlegen. |
| G-16 | Android-Zurück, Predictive Back | UI-L4-20, UI-L6-53 | Session: Dialog „Training beenden?“; Plan-Editor: „Änderungen verwerfen?“. |
| G-17 | Löschen auf echtem Speicher | UI-51 (v1), L8-A13 | Alles löschen, App beenden, neu starten: Onboarding bzw. Code-Start, Bildspeicher leer. |
| G-18 | Physio am Rechner (Chrome, Safari, Firefox) | UI-L6-4, UI-L7-41 | Tab-Reihenfolge, Escape, Fokusrückgabe nach Panel; 1280 × 800 ohne Scrollen bei Schrift 100 %. |

## 7. Externe Schritte (nur benannt; jeder einzeln zur Freigabe, Reihenfolge)

Platzhalter, die der Nutzer einträgt (nie ins Repository): `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `INVITE_LINK_BASE`, Pepper für den Einladungscode, Passwort des Seeds.

| Reihenfolge | Schritt | Zweck | Risiko |
|---|---|---|---|
| 0 | Supabase-Projekt in der EU anlegen, `supabase link`, Pepper setzen | Zielprojekt (Voraussetzung für alles danach) | Konto, Region und Kosten; Schlüssel bleiben außerhalb des Repositorys |
| 1 | **X2-3** `supabase db push` mit den Migrationen 08 bis 13 | Schema für Check-ups, Warnzeichen, Physio-Liste, Übersicht, Baukasten, Storage, Hook (Postgres ≥ 15, `statement_timeout` prüfen). Ob 01 bis 07 im Zielprojekt liegen, ist im Repository nicht belegt: vorher `supabase migration list`. | Änderung am echten Schema; **nie** `supabase config push` |
| 2 | **X2-HOOK** (nach Schritt 1, vor Freigabe des Zugangs): Konsole → Authentication → Hooks → „Before User Created“ (Schema `app`, Funktion `before_user_created`) einschalten; **„Confirm email“ einschalten**; anonyme Anmeldung und Registrierung eingeschaltet lassen; prüfen: `POST /auth/v1/signup` mit E-Mail 403, mit `{}` 200, `PUT /auth/v1/user` mit unbenutzter Adresse zeigt keine bestätigte E-Mail | Keine Selbstregistrierung, Besetzen fremder Physio-Adressen verhindern | Hook an, Funktion fehlt: auch anonyme Anmeldungen scheitern. Verhalten mit „Confirm email“ lokal nicht geprüft |
| 3 | **X2-12** Bucket `exercise-images` privat, 5 MiB, nur JPEG prüfen; `cacheControl` im echten Browser beobachten | Bilderschutz, Cache-Wirkung | gering (nur lesend prüfen) |
| 4 | **X2-13** echte Physio-Konten über die Admin-API (`POST /admin/users`, `email_confirm: true`), danach `physios`-Zeile mit der `id` aus der Antwort | erste echte Anmeldung | `physios`-Zeile nie für ein vorgefundenes Konto mit passender E-Mail |
| 5 | **X2-L5, X2-L6, X2-L7** Formen und Laufzeiten gegen das echte Projekt (z. B. `warning_raised`, `create_patient`, Sichten unter RLS mit Daten) | der Mini-Stack deckt Formen ab (A), nicht Datenmengen und Cloud | Testdaten im echten Projekt |
| 6 | **X2-6** eigene Physio-Webadresse (getrennte Ursprünge) | Eine anonyme Patientensitzung wird bei gleichem Ursprung ersetzt (Review M2) | Hosting, Domain, DNS |
| 7 | **X2-7 / O-48** Domain, App-Links, Link-Handler der Patienten-App (`app_links`, `INVITE_LINK_BASE`) | Einladungslink öffnen statt Code abtippen | neues Paket, Plattformkonfiguration |
| 8 | **X2-9** Gerätetest Ton und Vibration; danach die Geräteprüfliste (Abschnitt 6) | G-1 bis G-18 | keiner nach außen |

## Rückmeldung an den Orchestrator

**Paket:** F2-10 · **Status:** ERLEDIGT (Bericht) — mit den Lücken unten; kein Lauf ausgeführt

**Datei:** `/home/user/test/docs/plan/kriterienbericht-v2.md` (einzige geänderte Datei; HEAD `c570aa5`, nichts committet).

**Anzahl Kriterien je Status** (per Skript aus den Tabellen der Spalte „Anz.“ summiert):
- Abschnitt 3 (L1 bis L8, 563 Einzelkriterien in 173 Zeilen, davon UI-V3-1 bis 100 vollständig): **erfüllt 528 · teilweise 34 · [D-offen] 0 · nicht erfüllt 1** (UI-L8-31, Löschen, Nutzerentscheidung).
- Abschnitt 4 (L9, 11 Punkte): erfüllt 2 · teilweise 6 · nicht erfüllt 3 (Ende-zu-Ende der App, `PUT /auth/v1/user` bewusst nicht geschlossen, F2-R noch nicht gelaufen).
- Geräteabhängige Kriterien stehen als „teilweise“ (Rest [D-offen]), nicht als „erfüllt“; so entfallen alle reinen [D-offen] in Abschnitt 3.

**Lücken bei der Beweislage:**
- Beim Schreiben wurden keine Tests ausgeführt; die Zahlen 4049/1304/Matrizen/112 Dateien stammen aus dem Auftrag, die Agentenläufe aus `UEBERGABE.md` und den Skriptköpfen. `UEBERGABE.md` nennt noch 4041/4044+; die Zahl 4049 ist dort nicht eingetragen.
- Kein Ende-zu-Ende der App gegen den Stack; kein aktueller `shoot.mjs`-Lauf (UI-V3-71).
- Unklar bzw. nicht belegt: ob die Zeitzonen-Tests unter `TZ=Europe/Berlin` liefen, ob M6 behoben ist, ob `physio_image_checks.mjs --photo` lief, die genaue Zahl der `web_checks`.
- Testdateinamen wurden nur auf Existenz geprüft, nicht auf den behaupteten Inhalt je Kriterium; die Zuordnung folgt den Plänen (13.x) und den Dateinamen.

**Annahmen:**
1. „erfüllt“ verlangt eine O-Prüfung; Agentenläufe allein ergeben „teilweise“ (strenger als v1, wo Skripte mitzählten).
2. Urteilskriterien (UI-V3-83/84) gelten mit Abnahme durch den `ui-designer` als erfüllt, wie in v1.
3. V2-Kriterien gelten als durch Brief v3 ersetzt; v1-Kriterien UI-1 bis UI-99 werden nicht neu bewertet.
4. F2-4a hat keine eigene Kriterienliste im Repository; „A1 bis A11“ sind aus Brief-Ergänzung 2 Teil A übernommen.
5. „Einzelkriterien“ in der Spalte „Anz.“ folgen den ID-Bereichen der Pläne und Briefe.

**Rückfragen:**
- [nicht blockierend] Soll `UEBERGABE.md` auf 4049 Tests und die Reviewbefunde zu L9 nachgeführt werden? — *Annahme bis zur Klärung:* nein, nicht Teil dieses Pakets.
- [nicht blockierend] Soll L8-A20/UI-L8-16 (Limit-Knopf per Tab) und R-5 (`[Vorschlag]`-Kommentare) vor der Gesamtabnahme behoben werden? — *Annahme:* Entscheidung beim Nutzer; hier als offen geführt.

**Review-Empfehlung:** Gegenlesen der Status „erfüllt“ gegen die tatsächlichen Testinhalte (Stichprobe je Lieferung); Schwerpunkte: Abschnitt 4 (Auth-Konfiguration, Hook), R-7 (`\quit 3`), R-12 (M6).

## 8. Nachtrag des Orchestrators (2026-12-28): Gesamtreview, Gesamt-Design-Abnahme und Korrekturen nach diesem Bericht

Dieser Bericht entstand vor dem Gesamtreview. Seitdem gilt (Zahlen von mir selbst nachgelaufen, soweit „O“):

| Thema | Stand |
|---|---|
| Gesamtreview F2-R (Opus) | Datenbank, RLS, Rechte, Storage, Hook ohne Befund. Drei MAJOR im Client: M1 verlorene Patientensitzung (Eingaben still verworfen), M2 Offline als „Zeitüberschreitung/unklar“ (Folgen beim Löschen), M3 Android-Release ohne INTERNET. Dazu N1 Android-Backup. |
| Korrekturen F2-10e bis F2-10h | M1 bis M3 und N1 behoben; Re-Review F2-10eR fand ein neues MAJOR (vorübergehende 4xx bei der Token-Erneuerung beendet die Sitzung, falsche Löschzusage), behoben in F2-10g (`auth_refresh_guard.dart`, Ergebnis `deviceDetached`); Re-Review F2-10gR: Freigabe mit Auflagen; dritte Runde F2-10h (MINOR 1 bis 3) mit Zustimmung des Nutzers. Drei Korrekturrunden (Maximum zwei, dritte vom Nutzer erlaubt). |
| M1 am Mini-Stack (A) | Echte Abfolge nachgestellt: 400 `refresh_token_not_found`, Plan laden `BindingLostException`, Warteschlange bleibt, „Alles löschen“ `done`; 429 echt von GoTrue, 403/401/409 eingespeist: Sitzung bleibt, nach Ende der Störung wird gesendet. |
| Gesamt-Design-Abnahme F2-10D (Sonnet) | Freigabe mit Auflagen, kein BLOCKER/MAJOR; 6 MINOR (M1 Material-Feld 200 %, M2 Bild-Panel angeschnitten, M3 Banner-Abstand, M4 Limit-Knopf, M5 Symbole skalieren nicht, M6 Pfeile im Einzug) und 6 NITPICK; unverändert offen (R-1 bis R-3, R-6). Kein KI-Look gefunden. |
| F2-10f | Datumswähler bekam die injizierte Uhr (`currentDate`); zwei Goldens waren tagesabhängig rot. Neun weitere Aufrufer von `showCuraDatePicker` übergeben noch kein `currentDate`. |
| Prüfstand O nach F2-10h | format 0 Änderungen (674 Dateien), analyze sauber, **4130** Tests grün; 1314 Goldens grün, lokale Datenbank 112 Dateien/2642 Prüfungen grün. |

Die Statusangaben in Abschnitt 3 und 4 bleiben als Stand vor den Korrekturen stehen. Neue offene Punkte: iOS-Backup (`NSUserDefaults`) vor echten Patientendaten, Blättern bei Listen ab 1000 Zeilen (N2), Servermeldungen in Logs und Warteschlange (N3, R-12), `Retry-After` wird vom Erneuerungs-Wächter verworfen, `already_deleted` auf altem Gerät nach Neubindung meldet „gelöscht“ (so entschieden, Planregel 8.10), `refresh_token_already_used` beim Patienten ohne Ausweg (so entschieden), Löschfrist für verwaiste anonyme Konten (E-22).
