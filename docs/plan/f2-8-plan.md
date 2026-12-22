# Plan F2-8: Lieferung L7 Physio-Patientenübersicht (Kopf-Karte, Kacheln 2 bis 8, Notiz, Fragen „besprochen“, Historie, neue Verletzung, „gesehen“)

**Status: FREIGEGEBEN, Stand 2026-12-22 nach F2-8a** (Entscheidungen F2 bis F6 vom Nutzer getroffen, siehe Abschnitt 10; Abschnitte 1.2, 1.6, 1.7 und 10 sind auf den Stand von Migration 11 nachgezogen). Ursprünglich PLAN ZUR FREIGABE (Paket F2-8-PLAN, Stand nach L6, Commit `039b1cd`, 2026-12-22). Es ist kein Code und keine Migration geändert, nichts committet, nichts gegen echte Dienste ausgeführt. Für diesen Plan liefen keine Tests; Aussagen zum Bestand stammen aus dem gelesenen Code.

Grundlage: `flutter-plan-ausschnitt-2.md` v2.3 (Zeile L7, F2-8a bis F2-8c, F2-L7R; 3.7 Teil D; 4; 6.1 bis 6.4, 6.7 Nr. 3, 6.8 bis 6.10, 6.12 bis 6.14; 9; 12.2; 13.3 PB-B bis PB-D und PB-G; 14 O-11, O-26, O-29, O-30, O-31, O-34, O-38, O-42), `docs/plan/f2-6-plan.md` (Auflagen für L7), `docs/plan/f2-7-plan.md`, `docs/UEBERGABE.md` (L6-Stand), `KONVENTIONEN.md`, `docs/produkt/curaone-physio-bereich.md`, Migrationen 01 bis 10, DB-Tests, `app/lib/physio`, `app/lib/backend`, `app/lib/logic`.

**Vorgabe für alle UI-Pakete:** Brief-Ergänzung 7 (`docs/design/design-brief-v3-ergaenzung-7.md`, E-V3-11, Paket F2-D7). Sie entsteht parallel und **lag beim Planen nicht vor**. Dieser Plan legt Daten, Zustände und Regeln fest, nicht Anordnung, Bausteine oder Wortlaute. `[Brief 7]` heißt: entscheidet der Brief. Weicht der freigegebene Brief von den hier genannten Daten ab, wird vor F2-8a bzw. dem betroffenen Paket abgeglichen, nicht im Code improvisiert.

## Ziel
Der Physio öffnet einen Patienten und erfasst ohne Umwege: Warnzeichen und Befinden, Schmerz-Trend, Training seit dem letzten Termin, Rückmeldung zu Übungen, Phase und nächstes Ziel, Fragen des Patienten, letzte Notiz. Jede Kachel öffnet ein Detail. Er schreibt Notizen, markiert Fragen als „besprochen“, sieht die Historie über alle Verletzungen und startet eine neue Verletzung mit neuem Plan. Angezeigte Warnzeichen gelten danach als gesehen.

## Was L7 laut Plan kann
| Bereich | Inhalt | Quelle |
|---|---|---|
| Datenbank | Migration 11: `practice_notes`, `mark_question_discussed`, `mark_warnings_seen`, `start_new_injury`, Kachel-Sichten (neun), L7-Auflagen aus L5; **kein** `close_injury` (F2 = nein) | 2.3, 6.2 bis 6.4, 6.12 |
| Übersicht (PB-B) | Kopf-Karte mit „Historie“, Kacheln 2 bis 8 mit Detail; Kachel 1 (KI) entfällt sichtbar, der Platz gehört Ausschnitt 3 | 9, 6.12 |
| „Gesehen“ (O-11) | `seen_at` beim Öffnen, Marker in der Liste verschwindet | 6.4, 6.9 |
| Notiz (PB-C) | anlegen, Liste mit Autor und Datum; Patient sieht nichts | 6.10 |
| Fragen (PB-D) | offene zuerst, „besprochen“ setzen und zurücknehmen; Patient sieht den Status | 6.10 |
| Historie (PB-G) | je Verletzung Zeitraum, Dauer, Trainingstreue, Schmerzverlauf, Phasen, Notizen | 6.8 |
| Neue Verletzung (PB-7) | schließt die aktive, legt neue mit leerem oder aus Vorlage gefülltem Plan an | 6.4, 6.8 |

## Stand am Code (geprüft vom Planer)
- **Datenbank:** `practice_notes`, `start_new_injury`, `close_injury`, `mark_question_discussed`, `mark_warnings_seen` und die Kachel-Sichten gibt es nicht; einzige Sicht ist `v_patient_list` (Migration 10). `app.set_injury_id()` (Migration 09) kennt `practice_notes` bereits im `ELSE`-Zweig (aktive Verletzung, sonst `42501 no_active_injury`). Wiederverwendbar: `app.copy_template_into_plan`, `app.check_local_day_immediate` (±1 Tag), `app.injury_for_patient_day` (Wechseltag = neue Verletzung), `app.patient_list_now()`. Die Vorarbeit in `save_plan` steht: ein abgeschlossener Plan liefert `plan_closed`.
- **Warnzeichen:** `app.raise_warning_signs()` läuft nur `AFTER INSERT` auf `daily_checkups` und löscht nie. Ein Umhängen per `UPDATE injury_id` bewertet also nichts neu (Auflage 1).
- **`ask_physio`:** Die Wiederholung wird erst nach `INSERT … ON CONFLICT` erkannt. Der `BEFORE`-Trigger `t20_set_injury_id` läuft vorher und wirft ohne aktive Verletzung `no_active_injury` (Auflage 2). Leer-Prüfung nur auf Leerzeichen, Tab, CR, LF; NBSP und `\v` gelten als Inhalt (Auflage 3).
- **Patienten-App:** `supabase_patient_backend.dart` lädt die aktive Verletzung und ihren Plan; nach einem Wechsel erscheint der neue Plan beim nächsten Laden ohne Codeänderung (per Test zu belegen). Fragenstatus „besprochen“ ist seit L5 in `question_view.dart` abgebildet. `isSendableQuestion` nutzt Darts `trim`, der Physio-Bereich `trimUnicode` (`text_trim.dart`, weitere unsichtbare Zeichen).
- **Checklisten-Session:** Die ID entsteht aus Patient und Tag (`record_repository.dart`, `checklistSessionId`), ohne Plan. Hakt der Patient am Wechseltag vor **und** nach dem Wechsel etwas ab, hängen die späteren Ergebnisse an der ersten Session und damit an der **alten** Verletzung (Risiko 5, Annahme A9).
- **Physio-App:** `PatientPage` (schlank, einspaltig, `CuraPhysioDim.singleColumnMax`) und `PatientPageController` tragen Kopf, Plan, Akte, Hauptphysio, Patientendaten, Zugang. Vorhanden und zu nutzen: `PhysioSession.run`, `SessionBound.discard`, Anfragezähler gegen verspätete Antworten, `PhysioUnsavedGuard`, `showFormPanel` (Panel/Sheet), `PhysioRoutes`/`physioRoute`, `WarnMarker`, `physio_warnings.dart`, `newUuid`, `trimUnicode`. `PhysioFakeBackend` kennt Warnzeilen und Verletzungen, aber keine Check-ups, Fragen, Notizen oder Sessions.
- **Prüfwerkzeug:** Registry `scenarios_physio*.dart`, `scenarios.json` (`physio`, vier Viewports), `matrix_physio_test.dart`, `physio_checks.mjs` sind da. Szenario-Uhr fest: 2026-12-21 10:00 UTC.
- **Seed:** `app/tool/seed` schreibt Sessions und Ergebnisse, aber keine Check-ups, Fragen oder Notizen. Mit heutigem Seed wären die Kacheln 2, 3, 5, 7 und 8 leer (Frage F7).

## 1. Datenbank F2-8a (nur als Datei, keine Ausführung gegen echte Dienste)
Eine Migration `supabase/migrations/20261016001100_11_physio_uebersicht.sql`, idempotent wie 01 bis 10; diese bleiben als Dateien unverändert. Per `CREATE OR REPLACE` neu gefasst werden nur `app.set_injury_id()` und `public.ask_physio(uuid, text)` (Rumpf aus 09, Änderungen unten).

**Für alle Funktionen (wie Migration 10):** `SECURITY DEFINER`, `SET search_path = ''`, voll qualifizierte Namen, erste Anweisung prüft den Aufrufer, `REVOKE EXECUTE … FROM PUBLIC, anon`, `GRANT EXECUTE … TO authenticated`; interne Helfer im Schema `app` ohne `EXECUTE` für API-Rollen. Fehlertext = Code für die App. Fremde und unbekannte IDs liefern dieselbe Antwort. RLS `ENABLE`, nie `FORCE`. Sperrreihenfolge: Patient, dann Advisory-Lock `daily_checkups:<patient>`, dann Verletzung/Plan.

### 1.1 Tabelle `practice_notes`
- Spalten: `id uuid PRIMARY KEY` (Client-ID), `patient_id` → `patients`, `injury_id` → `injuries` (Trigger), `author_id` → `physios` `ON DELETE SET NULL`, `created_at timestamptz`, `text`. `CHECK`: nicht leer (`btrim` wie bei Fragen) und höchstens 2000 Zeichen **[Vorschlag, F5]**. Indizes `(patient_id, created_at)`, `(injury_id)`.
- Rechte: `SELECT, INSERT` für `authenticated`; kein `UPDATE`/`DELETE` (O-26). Policies nur mit `app.physio_can_see_patient(patient_id)`; **keine Patientenklausel**, der Patient sieht 0 Zeilen und schreibt nichts (DB-T50).
- Trigger `t10_set_note_author` (`BEFORE INSERT`, Definer, **vor** `t20_set_injury_id`): Physio der Praxis des Patienten, sonst einheitlich `42501 not_allowed`. Das muss vor `t20` stehen, sonst verriete `no_active_injury` etwas über fremde Patienten. Überschreibt `author_id` mit `app.uid()` und `created_at` mit `app.utc_now()`; prüft leeren Text mit `app.is_blank_text` (`22023 invalid_text`). Privilegierte Sitzungen (Seed) behalten gelieferte Werte für Autor und Datum.
- `t20_set_injury_id` wie vorhanden. Schreibweg ist direktes `INSERT` unter RLS wie bei der Akte (L6, A10): Wiederholung mit gleicher Client-ID liefert `23505`, die App wertet das als Erfolg.
- Löschen: bleibt bei der Praxis (6.13). `delete_my_data` wird nicht geändert; T70/T71 ordnen die Tabelle ausdrücklich ein.

### 1.2 RPCs
| Funktion | Ablauf | Fehler |
|---|---|---|
| `mark_question_discussed(p_question_id uuid, p_discussed boolean) → void` | Frage suchen und `physio_can_see_patient` ihres Patienten prüfen; Zeile sperren; `true` setzt `status`, `discussed_at = app.utc_now()`, `discussed_by = app.uid()`, `false` setzt alles zurück. Gleicher Zustand erneut = Erfolg ohne Wirkung (Zeit und Physio bleiben) | `42501 not_allowed` (auch unbekannte ID), `22023 invalid_value` (`NULL`) |
| `mark_warnings_seen(p_patient_id uuid, p_sign_ids uuid[]) → void` | setzt `seen_at` nur für die übergebenen Zeichen **dieses** Patienten mit `seen_at IS NULL`; fremde und unbekannte IDs in der Liste werden still übergangen | `42501 not_allowed`, `22023 invalid_value` (`NULL`) |
| `start_new_injury(p_patient_id uuid, p_id uuid, p_expected_injury_id uuid, p_label text, p_template_id uuid, p_local_day date, p_reference_date date DEFAULT NULL) → void` | siehe 1.3 | siehe 1.3 |

**Abweichungen von den Signaturen im Hauptplan (6.4), mit Grund:**
- `mark_warnings_seen` bekommt die **angezeigten** Zeichen-IDs. Ohne sie würde ein Warnzeichen, das zwischen Laden und Markieren eintrifft, als gesehen gelten, obwohl es niemand gesehen hat.
- `start_new_injury` bekommt die Verletzung, die der Physio beim Öffnen als aktiv sah. Ohne sie schlössen zwei Physios nacheinander (oder ein zweiter Versuch nach unklarer Antwort mit geänderten Eingaben) die eben angelegte Verletzung sofort wieder.

### 1.3 `start_new_injury`
1. `app.physio_can_see_patient`, sonst `42501 not_allowed`. Danach nur Eingaben: `id_required`, `injury_or_template_required`, `app.check_local_day_immediate` (`invalid_local_day`). Vorlage aus Beispielen oder eigener Praxis, sonst `42501 foreign_template`. Name aus Eingabe, sonst aus der Vorlage (wie `create_patient`).
2. Patientenzeile `FOR UPDATE`, dann Advisory-Lock der Check-ups. Gilt für jeden Patientenstatus (wie `save_plan`, DB-T44).
3. `p_id` existiert schon: gleicher Patient → Erfolg ohne Wirkung (Antwort ging verloren); anderer Patient → `P0001 idempotency_mismatch`. Die App erzeugt bei geänderten Eingaben eine neue ID (wie „Neuer Patient“).
4. Aktive Verletzung `IS DISTINCT FROM p_expected_injury_id` → `P0001 conflict`, nichts geändert.
5. `p_local_day` darf nicht vor `started_on` oder `closed_on` einer vorhandenen Verletzung liegen, sonst `22023 invalid_local_day` (nur bei Zeitzonen-Rand oder falscher Uhr möglich).
6. Alte Verletzung `closed_on = p_local_day`, ihr Plan `closed = true` (mit `updated_at`, `updated_by`); neue Verletzung (`started_on = p_local_day`, `reference_date = coalesce(p_reference_date, p_local_day)`); neuer Plan, optional `app.copy_template_into_plan`.
7. `app.reassign_checkups_after_injury_change(p_patient_id)` (1.4). Alles in einer Transaktion.

Sessions, Ergebnisse und Check-ups nach der Einheit bleiben bei ihrer Verletzung (Herleitung aus dem Plan, MINOR-4); Fragen und Notizen bei der beim Eingang aktiven (B-32). Spät eintreffende Einträge ordnen die Trigger schon heute richtig zu.

**Umsetzung F2-8a (Abweichung von der Reihenfolge oben, bewusst):** Die vorhandene `p_id` wird direkt nach den Sperren und **vor** den Eingabeprüfungen geprüft (gleicher Patient = Erfolg ohne Wirkung, anderer Patient `idempotency_mismatch`). So gelingt die Wiederholung nach verlorener Antwort auch, wenn `p_local_day` inzwischen außerhalb von ±1 Tag liegt. Der Name zählt als leer nach `app.is_blank_text`; ein leerer Name ohne Vorlage ergibt `injury_or_template_required`.

### 1.4 Auflage 1: Wechseltag-Check-ups umhängen und Warnzeichen neu bewerten
Intern `app.reassign_checkups_after_injury_change(p uuid)`:
- Setzt `daily_checkups.injury_id = app.injury_for_patient_day(p, local_day)`, wo es abweicht. Dieselbe Funktion wie beim Eingang, damit es keine zweite Regel gibt. Betroffen sind wegen der ±1-Tag-Grenze höchstens drei Kalendertage.
- Löscht Warnzeichen mit `source = 'checkup'`, deren Regel für ihren Tag nicht mehr gilt. Das kann nur `pain_rise` (Vortag gehört jetzt zur anderen Verletzung) und `mood_low_streak` (Kette durchtrennt) treffen. `pain_high` und `swelling_severe` hängen nur am eigenen Tag und bleiben samt `seen_at`.
- Neue Zeichen können dabei nicht entstehen: Umhängen kürzt nur Ketten der alten Verletzung, und die neue hat höchstens drei Tage. Der Test belegt das.
- Die Sollmenge liefert `app.expected_checkup_warnings(p uuid)` (`reason_code, daily_checkup_id, local_day`) aus den aktiven `warning_rules`. `app.raise_warning_signs()` bleibt unverändert; ein Test vergleicht beide Wege für alle Folgen aus T57/T77/T82, damit sie nicht auseinanderlaufen.

Damit gilt „vorhandene Warnzeichen werden nie gelöscht“ (6.9) künftig mit dieser einen Ausnahme. Sie folgt aus der verbindlichen Auflage MINOR 1.

### 1.5 Auflagen 2 und 3: `ask_physio`, Leerraum
- `ask_physio`: nach Aufrufer, Sperre und `id_required` zuerst die vorhandene ID prüfen (gleicher Patient → Erfolg, sonst `idempotency_mismatch`), **dann** Text und Einfügen. Eine Wiederholung gelingt so unabhängig von Verletzung und verschärfter Textprüfung.
- `app.set_injury_id()`, Zweig Fragen und Notizen: aktive Verletzung, sonst die zuletzt gestartete; `no_active_injury` nur noch ohne jede Verletzung. Eine Frage in der Lücke geht damit nicht verloren. Die Regel entspricht F3 aus Migration 09.
- `app.is_blank_text(text)` (`IMMUTABLE`, intern): leer, wenn nach Entfernen der Zeichen aus `kBlankCodeUnits` (`text_trim.dart`) nichts bleibt. Verwendet in `ask_physio`, `start_new_injury` und dem Notiz-Trigger. Nicht als `CHECK`, weil `authenticated` beim direkten `INSERT` sonst `EXECUTE` bräuchte. Bestehende RPCs (`create_patient`, `save_plan`) bleiben unverändert; dort trimmt die App.

### 1.6 Sichten
Alle `security_invoker = true`, nur `SELECT` für `authenticated`, mit `JOIN patients` auf `practice_id = app.current_physio_practice()`: Patienten, anonyme und fremde Sitzungen sehen 0 Zeilen. Kein Datum des Servers in Verhältnissen: „heute“ setzt die App über `Clock` ein (R2-23).

| Sicht | Zeile | Spalten (Vertrag für F2-8b2) |
|---|---|---|
| `v_wellbeing_overview` | je Patient | `patient_id`, `injury_id` (aktive, sonst `NULL`), `last_local_day`, `pain`, `wellbeing`, `motivation`, `swelling`, `limitations`, `mood` des jüngsten Tages-Check-ups der aktiven Verletzung (sonst `NULL`), `unseen_warning_count` (Formel wie `v_patient_list`) |
| `v_warning_messages` | je Meldung | `patient_id`, `reason_code`, `injury_id`, `created_at` (jüngstes Zeichen), `local_days date[]`, `sign_ids uuid[]`, `checkup_ids uuid[]`, `unseen boolean`, `pain`, `previous_pain` (Schmerz des Check-ups der Meldung und des Vortags derselben Verletzung für „8 von 10“ und „von 3 auf 7 zum Vortag“; bei Stimmungsmeldungen `NULL`). Stimmungs-Zeichen mit gleicher `trigger_checkup_id` = eine Meldung; über alle Verletzungen wie in der Liste |
| `v_pain_trend` | je Check-up | `patient_id`, `injury_id`, `local_day`, `pain`, `wellbeing`, `motivation`, `swelling`, `limitations`, `mood` (Tageswerte für „Verlauf“; Fenster 30 Tage setzt die App; auch Quelle der Historie) |
| `v_training_since_last_appointment` | je Patient mit aktiver Verletzung | `patient_id`, `injury_id`, `last_appointment_at`, `counted_from date`, `counted_from_reason` (`appointment` \| `binding` \| `injury_start`: Grund für den Startpunkt, Brief 13), `training_days`, `streak_after`, `streak_local_day`, `skipped jsonb` (`exercise_name`, `skip_reason`, `local_day`; `[]` ohne); Zählbeginn ohne Termin = Tag der **ersten** Bindung (`patients.first_bound_at`, Migration 11, Entscheidung F2-8aK), eine Neubindung ändert ihn nicht |
| `v_training_days` **(zusätzlich)** | je Trainingstag und Verletzung | `patient_id`, `injury_id`, `local_day`, `done_count`, `planned_count` (`NULL` ohne Angabe, sonst nie kleiner als `done_count`), `rating` (1 bis 5 oder `NULL`) für die Trainingstage mit „erledigt von geplant“ und Bewertung (Brief 13) |
| `v_exercise_feedback` | je Verletzung, **Tag** und Übung | `patient_id`, `injury_id`, `exercise_key` (`exercise_id`, sonst `plan_item_id`), `exercise_id`, `exercise_name`, `local_day`, `easy_count`, `right_count`, `hard_count`, `pain_count`, `weight_increased_count`. Je Tag, damit die App „letzte 30 Tage“ (F6) mit ihrer Uhr bildet (R2-23); Zeilen ohne Bewertung und ohne „Gewicht erhöht“ fehlen |
| `v_injury_history` | je Verletzung | `patient_id`, `injury_id`, `label`, `reference_date`, `started_on`, `closed_on`, `plan_id`, `current_phase_id`, `phases jsonb` (`id`, `position`, `title`, `planned_weeks`, `item_count`), `training_days`, `note_count` |
| `v_practice_notes` **(zusätzlich)** | je Notiz | `id`, `patient_id`, `injury_id`, `injury_label`, `author_id`, `author_name` (`NULL`, wenn der Physio gelöscht ist), `created_at`, `text` |
| `v_patient_questions` **(zusätzlich)** | je Frage | alle Spalten von `patient_questions` plus `injury_label` und `discussed_by_name` (Name für „besprochen von“) |

- **Grund für `v_training_days`, `v_practice_notes`, `v_patient_questions`:** Brief 13 verlangt je Trainingstag „erledigt von geplant“ und Bewertung, den Namen der Verletzung an Notizen und Fragen sowie den Namen bei „besprochen von“; die Tabellen allein liefern das nicht ohne zusätzliche Abfragen.
- **Grund für `v_warning_messages`:** Die Gruppierung (6.9, N-16) soll einmal in der Datenbank stehen, und das Detail braucht die Zeichen-IDs zum Markieren sowie bereits gesehene Meldungen. DB-T84 prüft „eine Meldung mit drei Tagen“ deshalb hier; die Zahl ungesehener Meldungen muss in beiden Übersichten und `v_patient_list` gleich sein.
- **`counted_from`:** Tag nach dem letzten vergangenen Physio-Termin; ohne Termin Bindungstag, ohne Bindung `started_on`; nie vor `started_on` der aktiven Verletzung (O-30). Anzeige „`training_days` von `heute − counted_from + 1`“, bei Termin heute eigener Zustand statt „0 von 0“. Termintag ist das UTC-Datum; Abweichung nur bei Terminen zwischen 0 und 2 Uhr.
- **Trainingstag** = Tag mit mindestens einem Ergebnis `done`. In der Historie nur Tage zwischen `started_on` und `closed_on`, damit die Treue nie über 100 % liegt.
- **Übersprungen:** `exercise_results.status = 'skipped'` ab `counted_from`; Grund aus `session_checkup_items.skip_reason` derselben Session und Position, sonst `NULL` („ohne Angabe“ `[Brief 7]`).
- **Kachel 6** hat keine Sicht (MINOR-7): Plan und Phasen wie im Hauptplan.

### 1.7 DB-Tests (lokales Postgres 16, `supabase/tests/run_local_pg.sh`)
Im Hauptplan für L7 vergebene Nummern bleiben, neue laufen ab T87 weiter.

| ID | Name | Aussage |
|---|---|---|
| DB-T50 | `practice_notes_rls` | Physios der Praxis lesen und schreiben; Patient, anonym, fremde Praxis `42501` bzw. 0 Zeilen; Autor, Zeit, `injury_id` serverseitig; Text 1 bis 2000 Zeichen (F5), Unicode-Leerraum leer; kein UPDATE/DELETE (F4); Physio gelöscht → Notiz bleibt mit leerem Autor |
| DB-T51 | `notes_questions_views` | `v_practice_notes` und `v_patient_questions`: Name der Verletzung, Autor, „besprochen von“; Praxistrennung; Patient 0 Zeilen |
| DB-T53 | `mark_question_discussed` | nur Physio der Praxis über die RPC, setzen, zurücknehmen, gleicher Zustand ohne Wirkung; unbekannte, fremde und `NULL`-ID gleich beantwortet; `NULL`-Wert `invalid_value` |
| DB-T62 | `start_new_injury` | alte Verletzung und Plan geschlossen, neuer Plan leer bzw. aus Vorlage, Wiederholung gleicher ID (vor den Eingabeprüfungen), `idempotency_mismatch`, `conflict`, `injury_or_template_required`, `invalid_local_day` (±1, vor `started_on`), `foreign_template`, nichts halb geschrieben, Aufrufer zuerst, jeder Patientenstatus |
| DB-T79 | `ask_physio_order` | vorhandene ID vor Text und Länge, `idempotency_mismatch`, Unicode-Leerraum, Frage in der Lücke → zuletzt gestartete Verletzung |
| DB-T84 (erweitert) | `mood_warnings_one_notification` | `v_warning_messages`: eine Meldung mit drei Tagen; in Reihenfolge drei Meldungen |
| **DB-T87** | `new_injury_reassigns_checkups` | Wechseltag-Check-ups umgehängt (Wechsel am Tag und am Vortag), `pain_rise` und Stimmungs-Zeichen über die Grenze weg, `pain_high`/`swelling_severe` samt `seen_at` erhalten, Ist = Soll |
| **DB-T88** | `expected_warnings_equal_trigger` | Sollmenge = Trigger-Ergebnis in drei Reihenfolgen und über einen Wechsel |
| **DB-T89** | `mark_warnings_seen` | nur übergebene Zeichen dieses Patienten (F3); später eingetroffenes bleibt ungesehen; fremde IDs wirkungslos; Zähler in Liste und Übersicht gleich; `NULL`-Liste `invalid_value`; Patient `42501` |
| **DB-T90** | `overview_views` | Inhalt von `v_wellbeing_overview`, `v_pain_trend`, `v_training_since_last_appointment`, `v_training_days`, `v_exercise_feedback`, `v_injury_history`: Termin, kein Termin, nur Patiententermin, zwei Verletzungen, ohne Check-up, ohne Grund; Praxis B 0 Zeilen |
| **DB-T91** | `warning_messages_detail` | `v_warning_messages`: Schmerz und Vortag, Stimmungskette, Gesehen über die Zeichen-IDs |
| **DB-T92** | `blank_text_fixture` | `app.is_blank_text` = `kBlankCodeUnits` (gemeinsame Fixture, gleicher Inhalt wie die Dart-Liste, in der BMP genau diese Menge) |
| **race/T93** | `new_injury_concurrency` | zwei `start_new_injury` für denselben Patienten: zweiter wartet, `conflict` bzw. bei gleicher ID beide erfolgreich, genau eine aktive Verletzung |

*Entfallen:* DB-T94 (`close_injury`), weil F2 = nein.

Erweitert (umgesetzt): T01, T03 bis T06, T08, T15, T25, T29, T36 bis T38, T43 bis T45, T52, T61, T70 bis T72, T80, T81, `_helpers.sql` (Notiz in `seed_base`), `README.md` (Hinweise für L7), `MIG-IDEM`.

**Sicherheitsreview F2-8aR vor App-Code:** Trigger-Reihenfolge der Notiz, Orakel, Sperrreihenfolge, Löschen von Warnzeichen nur nach Regel, Sichten ohne Leck, Gleichheit der Zählungen, Wiederholbarkeit, Rechte-Inventar.

### 1.8 Nachträge F2-8aK (Review F2-8aR)
- M1: `v_injury_history` liest Ergebnisse und Notizen über `patient_id` (Index). M2: neue Spalte `patients.first_bound_at` mit Trigger (Zählbeginn ab erster Bindung). M3: `planned_count >= done_count`. M4/M5: Tests T90 (erweitert), T94, `race/T95`.
- Bekannte Punkte (NITPICK, nicht geändert): N1 `submit_daily_checkup`-Wiederholung nach gelöschtem `pain_rise` meldet `false`; N2 Namens-/Datumsgrenzen wie `create_patient`; N3 doppelte `p_id` wird vor den Eingabeprüfungen beantwortet; N4 eine künftige Regelversion bewertet beim Wechsel ältere Check-ups neu. Siehe `supabase/tests/README.md`.

## 2. Logik, Backend, Zustand F2-8b1 und F2-8b2
**F2-8b1 reine Logik (`lib/logic/`, ohne Flutter; Dateinamen als Vorschlag):**
- `patient_board.dart`: Modelle der Kacheln aus Zeilen; Reihenfolge der Meldungen (ungesehen zuerst, dann neueste); Trainingsverhältnis aus `counted_from` und `Clock`-Tag inklusive „Termin heute“; Reihenfolge der Übungen (Schmerz und schwer zuerst `[Brief 7]`).
- `pain_series.dart`: 30 Kalendertage bis heute, Tage ohne Check-up als Lücke, nie als 0; auch für die Historie.
- `phase_summary.dart`: aktuelle Phase, Woche, nächstes Ziel = Titel der nächsten Phase nach Position; letzte Phase, keine aktuelle Phase, leerer Plan als eigene Zustände (O-42). Die Wochenrechnung (`days ~/ 7 + 1`) wird mit der vorhandenen geteilt, nicht dupliziert.
- `injury_history.dart`: Zeitraum, Dauer in Tagen, Trainingstreue (Tage / Kalendertage, ganze Prozent, laufende Verletzung bis heute), Sortierung aktiv zuerst.
- `note_form.dart`, `new_injury_form.dart`: Prüfung mit `trimUnicode`, Längen in Codepunkten wie `char_length`.
- `question_view.dart`: Leer-Prüfung von `trim` auf `isBlankText` umstellen, damit App und Server dieselbe Frage als leer werten. Einzige geplante Änderung an der Patienten-App.
- `physio_error_kind.dart`: neue Codes (`invalid_text`, `text_too_long`, `invalid_value`) zuordnen; `conflict` und `invalid_local_day` bestehen.

**F2-8b2 Backend, Zustand, Fake:**
- `PhysioBackend` ergänzt: Laden je Kachel (`loadWellbeing`, `loadPainTrend`, `loadTrainingSince`, `loadExerciseFeedback`, `loadPlanPhases`, `loadQuestions`, `loadNotes`), `loadInjuryHistory`, `loadInjuryDetail` (Schmerzreihe und Notizen einer Verletzung), `markWarningsSeen`, `setQuestionDiscussed`, `addNote`, `startNewInjury`. Immer mit `patient_id` gefiltert, Spalten einzeln genannt. Autorennamen aus `physios`; ohne Autor eigener Zustand.
- `patient_board_controller.dart`: jede Kachel lädt für sich (Laden, Fehler, leer, Daten), eine fehlerhafte Kachel stört die anderen nicht; Aktualisieren behält alte Werte bis zur Antwort; verspätete Antworten nach neuem Laden, Patientenwechsel, Abmelden (`discard`) und `dispose` werden verworfen.
- **„Gesehen“:** Nach erfolgreichem Laden **und** Anzeige der Meldungen ruft der Controller einmal `markWarningsSeen` mit genau diesen IDs auf. Die Anzeige bleibt bis zum nächsten Öffnen im Zustand „neu“; danach stehen sie unter den gesehenen. Danach lädt die Patientenliste neu. Scheitert der Aufruf, bleibt der Marker, ohne Fehlermeldung, und der nächste Besuch versucht es erneut.
- `note_controller`, `new_injury_controller`, `injury_history_controller`: ein laufendes Speichern sperrt den zweiten Tipp; Wiederholung nutzt dieselbe ID, geänderte Eingaben eine neue; Entwürfe nur im Arbeitsspeicher und im `PhysioUnsavedGuard`. „Besprochen“ schaltet sofort um und stellt bei Fehler zurück.
- `PhysioFakeBackend`: Check-ups, Sessions, Fragen, Notizen, zweite Verletzung, einstellbare Fehler und Verzögerungen je Kachel.
- Statische Regeln 24 bis 26 gelten unverändert. Teile der Patienten-Oberfläche (`lib/ui/questions`, `lib/ui/checkup`) sind im Physio-Bereich nicht importierbar.

## 3. Oberfläche (Vorgabe: Brief-Ergänzung 7)
- **F2-8b3:** Patientenseite wird zur Übersicht: Kopf-Karte mit „Historie“, Kacheln 2 bis 8, Details als Sheet bzw. Seitenpanel (Brief v3 13). Die L6-Zeilen (Plan, Akte, Hauptphysio, Patientendaten, Zugang) und ihre Funktionen bleiben erreichbar; ihre Lage bestimmt der Brief. Die Breitenbegrenzung der L6-Seite entfällt ab der Breite, die der Brief nennt. Kein sichtbarer Platzhalter für Kachel 1.
- **F2-8c1:** Notiz anlegen und Notizenliste, Fragen-Detail mit „besprochen“.
- **F2-8c2:** Historie als eigene Route (`/patients/<id>/history`), „Neue Verletzung“ als Formular mit Folgenhinweis und Bestätigung (alter Plan wird geschlossen, Patient sieht sofort den neuen).
- Texte nur in `strings_physio_de.dart`, Maße nur in `lib/theme/`, Diagramm mit Werten auch als Text. Keine neuen Pakete.

## 4. Akzeptanzkriterien
- **L7-A1 Übersicht:** Kacheln 2 bis 8 in der Reihenfolge aus PB-3; bei 1280×800 und Schrift 100 % ohne Scrollen, am Handy eine Spalte; Kachel 1 ist nicht sichtbar.
- **L7-A2 Kopf-Karte:** Name, Verletzung, Woche, Phase, „Letzter Termin vor N Tagen“ und Weg zur Historie; ohne Termin, Phase oder aktive Verletzung ein definierter Text, nie ein leerer Platz oder Fehler.
- **L7-A3 Zustände:** Jede Kachel hat Laden, Fehler mit „Nochmal versuchen“ und leer; der Fehler einer Kachel lässt alle anderen nutzbar.
- **L7-A4 Kachel 2:** Ungesehene Warnzeichen zuerst mit Symbol und Text; drei Stimmungs-Zeichen eines Eingangs erscheinen als eine Meldung mit drei Tagen; letzter Check-up zeigt Wohlbefinden, Motivation, Stimmung, Einschränkung, Schwellung mit Datum.
- **L7-A5 Schmerz-Trend:** 30 Kalendertage der aktiven Verletzung, Tage ohne Wert als Lücke, alle Werte im Detail als Text lesbar.
- **L7-A6 Training:** „N von M Tagen“ seit dem letzten Physio-Termin nach 1.6, zuletzt gemeldeter Streak mit Datum, übersprungene Übungen mit Grund; Termin heute zeigt kein „0 von 0“.
- **L7-A7 Übungen gut/schlecht:** Anzahl je Bewertung und „Gewicht erhöht“ je Übung der aktiven Verletzung stimmen mit DB-T79 überein; gelöschte Übung behält ihren Namen.
- **L7-A8 Phase und nächstes Ziel:** nächstes Ziel = Titel der nächsten Phase; letzte Phase, keine aktuelle Phase und leerer Plan haben eigene Texte.
- **L7-A9 Gesehen:** Nach Öffnen eines Patienten mit offenem Warnzeichen ist der Marker in beiden Reitern weg, für alle Physios der Praxis; ein erst nach dem Laden eingetroffenes Zeichen bleibt offen; ein Ladefehler markiert nichts.
- **L7-A10 Fragen:** offene zuerst, auch aus früheren Verletzungen; „besprochen“ setzen und zurücknehmen; der Patient sieht den Status nach dem nächsten Laden; keine Antwortmöglichkeit.
- **L7-A11 Notiz:** Speichern zeigt sie mit Autor und Datum für alle Physios der Praxis, die Kachel zeigt die neueste; leerer oder zu langer Text nennt das Feld; Wiederholung nach Zeitüberschreitung erzeugt keine zweite; der Patient bekommt sie über keinen Weg.
- **L7-A12 Historie:** je Verletzung Zeitraum, Dauer, Trainingstreue (0 bis 100 %), Schmerzverlauf, Phasen, Notizen; aktive zuerst, als laufend erkennbar.
- **L7-A13 Neue Verletzung:** Name oder Vorlage genügt; nach Bestätigung ist die alte Verletzung geschlossen, der alte Plan nur lesbar, der neue leer oder gefüllt, die Historie vollständig; ein zweiter Physio mit altem Stand erhält einen Konflikthinweis und schließt nichts; Eingaben bleiben bei Fehlern erhalten.
- **L7-A14 Patient nach dem Wechsel:** Nach dem nächsten Laden zeigen Heute und Pfad den neuen Plan, Streak bleibt (B-26); offline erfasste Einträge kommen an und liegen bei der richtigen Verletzung.
- **L7-A15 L5-Auflagen:** Wechseltag-Check-up umgehängt und Warnzeichen neu bewertet (T87, T88); `ask_physio`-Wiederholung ohne aktive Verletzung gelingt (T91); Text nur aus NBSP, `\v` u. a. ist leer (T92).
- **L7-A16 Datenbank:** alle Tests aus 1.7 grün, Rechte-Inventar und Idempotenz eingeschlossen.
- **L7-A17 Rennen und Sitzung:** verspätete Antworten, Doppeltipp, Abmelden und Sitzungsablauf während Laden oder Speichern erzeugen keine falsche Anzeige, keinen Doppeleintrag und keinen stillen Entwurfsverlust.
- **L7-A18 Datenschutz:** keine Notiz-, Fragen- oder Gesundheitsdaten in Logs, Fehlertexten, `toString` oder Browserspeicher; kein Chat-Bezug (Regeln 24 bis 26).
- **L7-A19 Zugänglichkeit und Layout:** Matrix grün bei 390×844, 320×568, 1024×768, 1280×800, Grenzen 839/840 und 1023/1024, Schrift 200 %, Hoher Kontrast, Dunkel; Zustand nie nur über Farbe; Fokus kehrt nach Panel und Dialog zurück.
- **L7-A20 Bestand:** alle L6-Funktionen der Patientenseite arbeiten weiter; Goldens der Patienten-App bleiben byte-gleich; geänderte `ph-patient*`-Goldens werden einzeln benannt und vom Nutzer freigegeben.
- **L7-A21 Brief:** alle UI-Kriterien aus E-V3-11 erfüllt oder als Abweichung freigegeben.

## 5. Pakete (nacheinander, nur ein Schreiber je Bereich)
| Paket | Ergebnis | Abhängigkeit | Agent, Modell | Verifikation |
|---|---|---|---|---|
| **F2-D7** | Brief-Ergänzung 7 (E-V3-11) | – (läuft) | `ui-designer` | Nutzerfreigabe |
| **F2-8a** | Migration 11, DB-Tests (Abschnitt 1) | Planfreigabe, F2 | `flutter-developer`, **sonnet**: Regeln sind ausformuliert, Muster aus 08 bis 10; Eskalation auf opus bei Scheitern von T87, T88 oder T93 | `run_local_pg.sh` vollständig |
| **F2-8aR** | Sicherheitsreview, Befunde als F2-8aK | F2-8a | `reviewer`, **opus** | keine offenen BLOCKER/MAJOR |
| **F2-8b1** | Logik (Abschnitt 2 oben) | Planfreigabe; ∥ F2-8a | `flutter-developer`, **sonnet** | Standard-Prüfung |
| **F2-8b2** | Backend, Controller, Fake | F2-8aR, F2-8b1 | `flutter-developer`, **sonnet**; opus nur bei ungelösten Rennen | Standard-Prüfung, Controller-Tests mit verzögerten Antworten |
| **F2-8b3** | Übersicht, Kacheln, Details, „gesehen“ | F2-8b2, F2-D7 freigegeben | `flutter-developer`, **sonnet** | Widget-Tests, Standard-Prüfung |
| **F2-8c1** | Notiz, Fragen | F2-8b3 | `flutter-developer`, **sonnet** | wie oben |
| **F2-8c2** | Historie, neue Verletzung | F2-8c1 | `flutter-developer`, **sonnet** | wie oben, dazu Patienten-Test zu L7-A14 |
| **F2-8d** | Szenarien, Goldens, Matrix, Browser-Skripte | F2-8c2 | `flutter-developer`, **sonnet** | Goldens, `matrix_physio`, `physio_checks`, `web_checks`, `main_smoke` |
| **F2-L7R** | Review ∥ Design-Abnahme | F2-8d | `reviewer` **opus** ∥ `ui-designer` **sonnet** | Befundliste |

Gegenüber dem Hauptplan ist F2-8b in b1 bis b3 und F2-8c in c1/c2 geteilt, F2-8d kommt für die Prüfläufe hinzu; das entspricht dem Schnitt aus L6. Parallel laufen nur F2-D7, F2-8a (`supabase/`) und F2-8b1 (`app/`). Die gemeinsame Leerraum-Fixture liegt unter `supabase/tests/fixtures/` und wird von F2-8a geschrieben, von Dart nur gelesen; F2-8b1 bindet den Test dazu erst nach F2-8a ein. **Haiku** ist für kein Paket vorgesehen: Jedes enthält Sicherheits-, Zustands- oder Layoutarbeit; ein eigenes Kleinstpaket kostete mehr Übergabe als es spart.

Schwerpunkte F2-L7R: „gesehen“ nur für Angezeigtes, Verletzungswechsel (Konflikt, Wiederholung, Patientenseite), Notizen nirgends beim Patienten, Zahlen der Kacheln gegen DB-T79, Teilfehler, L6-Funktionen, ohne Scrollen bei 1280×800, 200 % und 320 dp.

## 6. Betroffene Dateien
Neu: Migration 11; DB-Tests aus 1.7; `lib/logic/` (Abschnitt 2), `lib/physio/state/` (Controller), `lib/physio/overview/`, `lib/physio/history/` (Ordner laut Hauptplan 5); additive Bausteine und Tokens laut Brief 7; `lib/dev/scenarios_physio_overview.dart`; Tests.
Geändert: `physio_backend.dart`, `supabase_physio_backend.dart`, `physio_row_mapping.dart`, `physio_error_kind.dart`, `question_view.dart`, `patient_page.dart` und Controller, `physio_routes.dart`, `strings_physio_de.dart`, `physio_fake_backend.dart`, `scenarios.json`, `physio_checks.mjs`, vorhandene DB-Tests.
**Goldens:** Alle `ph-patient*`-Bilder ändern sich erwartbar; dazu neue für Übersicht, Details, Notiz, Fragen, Historie, neue Verletzung. Umfang nicht gemessen, belegt nach F2-8d.

## 7. Verifikation
Im Verzeichnis `app/` nach jedem App-Paket:
```
export PATH=/opt/flutter/bin:$PATH
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --exclude-tags golden,matrix
```
Nach F2-8d zusätzlich `flutter test --tags golden`, `flutter test --tags matrix`, Web-Builds und die Browser-Skripte. Nach F2-8a und Korrekturen `supabase/tests/run_local_pg.sh`.

**Ohne echtes Backend unverifiziert:** JSON-Form von `date[]`, `uuid[]` und `jsonb` über PostgREST, Rückgabe der `void`-RPCs, Laufzeit der Sichten unter RLS mit echten Datenmengen, echtes Auth, Gerät und Screenreader.

## 8. Externe Schritte (nur benannt, einzeln zur Freigabe)
| Nr. | Schritt | Zweck | Risiko | wann |
|---|---|---|---|---|
| X2-3 (L7) | `supabase link --project-ref <ref>`, `supabase db push` mit Migration 11 (mit den offenen 08 bis 10), nach F2-8aR | Schema live | ersetzt `ask_physio` und `set_injury_id`; Rechtefehler | nach X2-1, vor Live-Betrieb |
| X2-L5, X2-L6 | Rückgabeformen aus L5/L6 am echten Stack prüfen (unverändert offen) | Backend-Schicht absichern | Anpassung im Client | E2E L9 (X2-8) |
| X2-L7 **neu** | Array- und JSON-Spalten der neuen Sichten, neue RPCs und Laufzeit am echten Stack prüfen | wie oben | Anpassung im Client, ggf. Index | E2E L9 (X2-8) |

Reihenfolge beim Einspielen: Migration vor der Physio-App, weil die Übersicht die Sichten braucht. Die Patienten-App verträgt beide Stände. **Vom Nutzer einzutragende Werte:** keine neuen.

## 9. Risiken
1. **Verletzungswechsel (hoch):** nicht umkehrbar, wirkt sofort beim Patienten. Gegenmaßnahme: erwartete Verletzung, eine Transaktion, Bestätigung mit Folgen, T62/T87/T90/T93. Ein „Rückgängig“ gibt es nicht; Fehlklicks behebt nur ein weiterer Wechsel.
2. **„Gesehen“ gilt praxisweit (mittel):** Öffnet eine Vertretung den Patienten, sieht der Hauptphysio keinen Marker mehr. Folgt aus O-11 und einem `seen_at` je Zeichen. Gegenmaßnahme: gesehene Meldungen bleiben in der Kachel sichtbar; Alternative in F3.
3. **Zwei Berechnungen der Warnregeln (mittel):** Trigger und Sollmenge. Gegenmaßnahme: T88.
4. **Brief und Datenvertrag laufen parallel (mittel):** Der Brief kann Werte verlangen, die keine Sicht liefert. Gegenmaßnahme: Abgleich beim Brief-Eingang, möglichst vor Abschluss von F2-8a; sonst Ergänzung vor dem ersten `db push`.
5. **Training am Wechseltag (niedrig):** Haken nach dem Wechsel zählen zur alten Verletzung, wenn am selben Tag schon abgehakt wurde. Betrifft höchstens einen Tag; ein Eingriff in IDs der Warteschlange wäre riskanter.
6. **Ohne Scrollen bei 1280×800 (mittel):** sieben Kacheln plus L6-Zeilen auf einer Seite. Gegenmaßnahme: Brief 7 legt die Lage fest, Matrix misst es.
7. **Viele Anfragen (niedrig):** sieben bis acht je Öffnen, einzeln fehlertolerant. Zusammenlegen erst bei Messwerten aus X2-L7.
8. **Trainingstreue wirkt niedrig (niedrig):** Nenner sind Kalendertage ab Verletzungsbeginn, auch Ruhetage und Zeit vor der Bindung (O-30). Der Brief sollte den Nenner nennen.

## 10. Entscheidungen und offene Fragen (Empfehlung zuerst)
**Blockierend**
- **F1 Brief-Ergänzung 7 freigeben.** *Auswirkung:* F2-8b3 bis F2-8d. Ohne Freigabe laufen nur F2-8a, F2-8aR, F2-8b1, F2-8b2.
- **F2 Verletzung abschließen, ohne eine neue anzulegen (O-29): entschieden, nein.** Eine Verletzung wird nur über „Neue Verletzung“ abgeschlossen, der Patient steht nie ohne Plan da. `close_injury` und DB-T94 entfallen.

**Nicht blockierend**
- **F3 Wann gilt ein Warnzeichen als gesehen: entschieden, beim Öffnen der Übersicht.** Die App ruft `mark_warnings_seen` mit den angezeigten Zeichen-IDs auf; der Marker verschwindet für die ganze Praxis (O-11). *Alternative:* ausdrücklich „Als gesehen markieren“, sicherer bei Vertretung, aber ein Schritt mehr. *Auswirkung:* F2-8b3, Brief; Datenbank gleich.
- **F4 Notizen ändern oder löschen (O-26): entschieden, nein.** Nur anlegen; Korrektur durch neue Notiz (kein UPDATE/DELETE-Recht).
- **F5 Höchstlänge einer Notiz: entschieden, 2000 Zeichen.**
- **F6 Zeitraum „Übungen gut/schlecht“: entschieden, letzte 30 Tage.** Die Sicht `v_exercise_feedback` liefert Tageszeilen, die App summiert das Fenster mit ihrer `Clock`.
- **F7 Seed für die Übersicht.** Hauptplan 10 verlangt Check-ups, Fragen und Notizen im Testdatensatz, der heutige Seed hat sie nicht. *Annahme:* nicht in L7, eigenes kleines Paket vor L9 bzw. vor einer Präsentation am echten Backend; Szenarien laufen über das Fake-Backend.
- **F8 Goldens.** *Annahme:* geänderte `ph-patient*` und neue Bilder nach F2-8d gesammelt vorlegen.

## 11. Annahmen
- **A1** Kacheln 2 bis 6 zeigen die aktive Verletzung; Warnzeichen, Fragen und die neueste Notiz gelten verletzungsübergreifend, damit nach einem Wechsel nichts Offenes verschwindet.
- **A2** „Letzter Termin“ = letzter vergangener Physio-Termin; Trainingstreue auf Kalendertage (O-30); Streak vom Gerät gemeldet (O-31).
- **A3** Ohne aktive Verletzung (derzeit nur durch Altdaten möglich) zeigen die Kacheln leer statt Fehler.
- **A4** `start_new_injury` gilt für jeden Patientenstatus wie `save_plan`; wer die Aktion bei „Zugang gelöscht“ sieht, entscheidet Brief 7.
- **A5** Der Patient bekommt keinen Hinweis auf eine neue Verletzung und sieht abgeschlossene nicht (O-38).
- **A6** Kein Zwischenspeicher, keine Warteschlange im Physio-Bereich (L6, E6).
- **A7** Alle Anzeigen ohne automatische Aktualisierung; neu geladen wird beim Öffnen, nach eigenen Änderungen und über „Aktualisieren“ `[Brief 7]`.
- **A8** Fehlende Berechtigung während der Anzeige (`42501`) führt wie in L6 zu „Patient nicht gefunden“.
- **A9** Risiko 5 wird hingenommen und dokumentiert.

## 12. Abgrenzung
Nicht in L7: Kachel 1 und jede Physio-KI (Ausschnitt 3), Übungs-Baukasten, Bilder, `assign_exercise` (L8), Antworten auf Fragen und Chat, Push, Notizen bearbeiten oder löschen, eigene Vorlagen speichern (O-25), Rückgängig für den Verletzungswechsel, Anzeige früherer Verletzungen beim Patienten, Seed-Erweiterung (F7), Offline-Betrieb, Export, Einladungslink (O-48), offene L6-Punkte (M2, M5, M6, M9, Knopf-Stil, Lesemodus), Änderungen am Demo-Modus, externe Aktionen.

## Rückmeldung an den Orchestrator

**Paket:** F2-8-PLAN · **Status:** PLAN ZUR FREIGABE

**Plan:** dieses Dokument (`/home/user/test/docs/plan/f2-8-plan.md`); sonst nichts geändert.
**Wie verifiziert:** Migrationen, DB-Tests, Physio- und Backend-Code gelesen; keine Tests und kein SQL-Prototyp ausgeführt.
**Abweichungen vom Hauptplan zur Freigabe:** zusätzliche Parameter in `mark_warnings_seen` und `start_new_injury` (1.2); zusätzliche Sicht `v_warning_messages` (1.6); Löschen hinfälliger Warnzeichen beim Wechsel (1.4); Paketschnitt (5).
**Rückfragen:** F1 und F2 blockierend, F3 bis F8 nicht blockierend (Abschnitt 10).
**Externe Schritte:** Abschnitt 8, nichts ausgeführt. **Vom Nutzer einzutragende Werte:** keine neuen.
**Vorschlag für KONVENTIONEN.md:** keiner.
**Nächster Schritt:** Plan und F2 entscheiden lassen, dann F2-8a und F2-8b1 starten; E-V3-11 nach Eingang gegen die Spalten in 1.6 abgleichen.
**Review-Empfehlung:** F2-8aR mit Schwerpunkt Verletzungswechsel, Neubewertung der Warnzeichen und Sichtbarkeit der Notizen.
