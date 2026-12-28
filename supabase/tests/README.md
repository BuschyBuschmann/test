# DB-Tests (lokales Postgres 16, Lieferung L2)

```
supabase/tests/run_local_pg.sh            # alles: Cluster, Migrationen, Idempotenz, Tests, Abbau
supabase/tests/run_local_pg.sh T13        # nur Tests, deren Dateiname "T13" enthält
PG_WORKDIR=/tmp/curaone-pg KEEP=1 ...     # Arbeitsverzeichnis festlegen, Cluster stehen lassen
```

- Läuft nur lokal gegen ein Wegwerf-Postgres (`/usr/lib/postgresql/16`); als root startet der
  Server als Benutzer `postgres`, `PG_WORKDIR` muss für ihn erreichbar sein.
- `shim/supabase_roles.sql` bildet die Supabase-Rollen, Standard-Grants und `auth.*` nach (Plan 12.1);
  seit L8 (Migration 12) auch ein Schema `storage` mit `buckets` und `objects` (RLS an, wie im Stack; ohne
  Storage-Dienst, Groessen-/Typpruefung und URLs); `shim/test_pepper.sql` setzt einen offensichtlichen Test-Pepper (nie ein echter Wert).
- `db/_helpers.sql` (Schema `t`, nur in der Test-Vorlage): Prüfungen `t.ok/t.is/t.throws/t.lives`,
  Sitzungswechsel `t.as_*`, Uhr `t.set_clock`, Basis-Fixture `t.seed_base()` (nur Testdaten).
- Jede Testdatei läuft in einer frischen Datenbank aus der Vorlage; `db/race/*.sh` nutzen zwei
  bzw. drei Verbindungen.
- `db/race/TSR_*` erzwingen die Verschränkung deterministisch mit einer zusätzlichen
  Torwächter-Verbindung, die eine Zeile kurz sperrt; geprüft wird das Zusammenspiel der beiden
  Aufrufe.
- Seit F2-5a (Migration 08) gilt: `t.seed_base()` legt je gebundenem Patienten (`pat_a1`, `pat_a3`,
  `pat_b1`) einen Check-up samt Position über `submit_session_checkup` an. Die Katalogtests T01, T04,
  T05, T06, T08, T37, T60, T70 und T71 kennen `session_checkups` und `session_checkup_items`; ergänzt
  wurden außerdem T21, T29, T43, T45, T61 und `race/T31` (RPC gegen `delete_my_data`).
- Seit F2-6a (Migration 09) gilt: `t.seed_base()` legt je gebundenem Patienten zusätzlich einen
  Tages-Check-up für heute (Schmerz 7, Schwellung 3, also zwei Warnzeichen über den Trigger) und eine
  Frage an. Helfer für Check-up-Tests: `t.d(n)` (Tag n = heute − 40 + n), `t.prep_checkups(patient)`
  (löscht Check-ups und Warnzeichen des Patienten, setzt die Bindung 60 Tage zurück, damit
  vergangene Tage die Tagesgrenze 6.7 Nr. 3 erfüllen), `t.cu(name, tag, schmerz, stimmung, schwellung)`
  (Check-up über die RPC, ID = `t.id(name)`) und `t.signs(patient)` (Warnzeichen als Text
  `reason@Tag`). Vorsicht: `t.today()` folgt `t.set_clock`; den Ausgangstag vorher mit `\gset` festhalten.
  Die Katalogtests T01, T04, T05, T06, T08, T36, T37, T70 und T71 kennen `daily_checkups`,
  `warning_signs`, `warning_rules` (kein Recht für API-Rollen) und `patient_questions`; ergänzt
  wurden außerdem T29, T43, T45, T61 (MINOR-G) und `race/T31` (zusätzlich `submit_daily_checkup`
  und `ask_physio` gegen `delete_my_data`).
- Nicht mit `run_local_pg.sh` prüfbar, sondern nur am Stack (nächster Abschnitt): DB-T40 (Seed über die Auth-Admin-API), DB-T68
  (Storage-API), DB-T100 mit GoTrue, echtes Supabase-Auth/GoTrue, PostgREST-Exposition der Schemas (DB-T81 prüft nur `config.toml`).


## Mini-Stack per Docker (L9, X2-8)

```
supabase/tests/stack/up_docker.sh                 # Postgres 17, GoTrue, PostgREST, Storage-API, Gateway; alle Migrationen
supabase/tests/stack/run_stack.sh                 # DB-T01 T11 T12 T33 T37 T45 T80 T81 gegen das echte Supabase-Postgres
supabase/tests/stack/run_stack.sh all             # alle db/T<Zahl>*.sql
STACK_ENV=/tmp/curaone-stack/env supabase/tests/stack/T68_storage_exercise_images.sh
STACK_ENV=/tmp/curaone-stack/env supabase/tests/stack/T100_auth_signup_hook.sh   # keine Selbstregistrierung (Migration 13)
supabase/tests/stack/down_docker.sh               # Abbau (nur Objekte mit dem Label curaone.stack=1)
```

- Ersatz für `supabase start` in Umgebungen ohne IPv6 im Kernel (die CLI startet immer Realtime, `eafnosupport`). Voraussetzung:
  laufender Docker-Daemon und Zugriff auf `ghcr.io`. Nicht enthalten: Realtime, Kong (ersetzt durch `gateway.js`), Studio, Mail.
- Adressen und Wegwerfschlüssel stehen nur in `/tmp/curaone-stack/env` (0600, bei jedem Aufbau neu), nie im Repository.
- DB-T40 (Seed): `dart run tool/seed/seed.dart --target local` in `app/` mit `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` (aus der
  env-Datei) und `CURAONE_SEED_PASSWORD`; zweimal ausführen, `seed/snapshot.sql` über `ADMIN_DB_URL` vergleichen.
- Die Auth-Einstellungen einschließlich des Hooks kommen aus `config.toml`.
- `run_stack.sh` bricht ab, wenn eine Auswahl keinen Test trifft, ein Verwaltungsbefehl scheitert oder `supabase/migrations` nicht
  mehr dem Stand des letzten `up_docker.sh` entspricht (Prüfsummen in `migrations.sha256`); dann `up_docker.sh` neu ausführen.
- `STACK_STATE` darf ein vorhandener Ordner sein: Seine Rechte bleiben, der Abbau löscht nur `env`, `migrations.sha256` und
  `curaone-stack-*.log`. Eine fremde Datei `env` darin führt beim Aufbau zum Abbruch.
- Am Stack sind alle `db/T<Zahl>*.sql` grün. Nicht am Stack laufen: `db/race/*.sh` und `db/TSR_*.sql` (verbinden sich ohne Passwort
  bzw. wechseln die Rolle per `\c`) und MIG-IDEM (Schema-Abzug nur lokal). Unterschiede, die die Tests selbst berücksichtigen:
  **T01** nimmt die Standardrechte für `anon`/`authenticated` im Supabase-eigenen Schema `storage` aus (PUBLIC wird geprüft);
  **T02**: `postgres` hat am Stack BYPASSRLS, die Gegenprobe mit FORCE ist nur lokal aussagekräftig. Die Umgebung nennt der Runner
  (`psql -v stack=0|1`); lokal verlangt der Test NOBYPASSRLS; **T68b**: bei Pfaden mit leerem Teil lehnt der Prefix-Trigger des
  Storage-Dienstes vor der Policy ab (22004/23502 statt 42501).

## Keine Selbstregistrierung: Auth-Hook (Migration 13)

`app.before_user_created` lässt ohne Admin-API nur anonyme Konten zu; E-Mail-, OTP- und Anbieter-Registrierung enden mit 403
„Registrierung nicht erlaubt“. `[auth] enable_signup` und `[auth.email] enable_signup` müssen dafür an sein (Begründung in `config.toml`).

- **Physio-Konten** nur über die Admin-API `POST /admin/users` (Seed) oder die Konsole mit Anlegen eines Nutzers samt Passwort. Einladung per
  E-Mail und `generate_link` für neue Konten laufen durch den Hook und werden abgelehnt.
- **`physios`-Zeilen (X2-13) nur für Konten, die man gerade selbst über die Admin-API angelegt hat**, mit der `id` aus deren Antwort. Nie für
  ein vorgefundenes Konto mit passender E-Mail: Es kann jemand anderem gehören (siehe Grenze). Meldet die Admin-API „E-Mail bereits
  registriert“, das vorhandene Konto erst klären, nicht verwenden.
- **Dokumentierte Grenze (Nutzerentscheidung: kein Trigger auf `auth.users`):** Eine anonyme Sitzung kann sich über `PUT /auth/v1/user`
  selbst E-Mail und Passwort geben. Es entsteht kein neues Konto, der Hook läuft nicht. Am Stack geprüft (`stack/T100_*.sh`):
  - *Ungebundenes Konto*: sieht keine Zeile einer Praxis oder Person und löst mit der neuen Anmeldung keine Einladung ein (`not_allowed`).
  - *Gebundener Patient*: sieht genau dieselben Zeilen wie vorher, keine Zusatzrechte, keine zweite Einladung. Aber sein Zugang wird
    dauerhaft und auf mehreren Geräten nutzbar (Anmeldung mit Passwort statt nur der einen Sitzung), und die E-Mail-Adresse liegt dann in
    `auth.users`, ist also ein zusätzliches personenbezogenes Datum.
  - Ohne E-Mail-Bestätigung ließe sich so eine fremde Physio-Adresse vorab besetzen; daher Schritt 3 und die Regel zu `physios`-Zeilen.
- **X2-HOOK (externer Schritt, einzeln freizugeben):** `config.toml` gilt nur lokal, `supabase db push` überträgt nur die Funktion. Im echten
  Projekt vor der Freigabe des Zugangs, in dieser Reihenfolge:
  1. `supabase db push` mit den Migrationen 08–13 (X2-3). **Nie `supabase config push`**: Es würde den Hook, `site_url` 127.0.0.1 und
     `enable_confirmations = false` aus der lokalen `config.toml` ins echte Projekt übertragen.
  2. Konsole → Authentication → Hooks → „Before User Created“ hinzufügen, Typ Postgres, Schema `app`, Funktion
     `before_user_created`, einschalten.
  3. **Pflicht: „Confirm email“ (E-Mail-Bestätigung) einschalten**, damit niemand fremde Physio-Adressen vorab besetzen kann. Konten der
     Admin-API entstehen mit `email_confirm: true` und können sich sofort anmelden.
  4. Unter den Anmelde-Einstellungen eingeschaltet lassen: neue Registrierungen erlauben, anonyme Anmeldung, Anbieter E-Mail.
  5. Prüfen: `POST /auth/v1/signup` mit E-Mail und Passwort → 403, mit `{}` → 200. Danach mit der anonymen Sitzung
     `PUT /auth/v1/user` mit einer eigenen, noch unbenutzten Testadresse: `email` darf in der Antwort nicht gesetzt sein, solange sie nicht
     bestätigt ist. Die Prüfung legt ein anonymes Konto an.

  Risiko: Ohne den Schritt ist die Registrierung per E-Mail offen (Konten ohne Zugriff auf Daten). Ist der Hook an, aber die Funktion
  fehlt, schlagen auch anonyme Anmeldungen fehl; daher erst Migration, dann Hook. Das Verhalten mit eingeschalteter Bestätigung ist
  lokal nicht geprüft (der Mini-Stack hat keinen Mailversand).

## Rückverfolgung DB-Test → Plan Ausschnitt 2 (v2.2)

| Test | Datei | Plan-Stelle |
|---|---|---|
| MIG-IDEM | `run_local_pg.sh` | Auftrag F2-1 (Migrationen idempotent, Reihenfolge 01–09) |
| DB-T01 | `T01_defaults_revoked.sql` | 6.1 Nr. 2, 6.2, 6.4, 6.14 |
| DB-T02 | `T02_no_force_rls_definer_sees_rows.sql` | 6.1 Nr. 1 (M-1) |
| DB-T03 | `T03_anon_role_sees_nothing.sql` | 6.1 Nr. 2 |
| DB-T04 | `T04_unbound_anonymous_sees_nothing.sql` | 6.14, 7.2 |
| DB-T05 | `T05_unbound_anonymous_rpc_denied.sql` | 6.4 |
| DB-T06 | `T06_physio_practice_isolation.sql` | 6.14, P-1 |
| DB-T07 | `T07_physio_sees_all_practice_patients.sql` | N-4 |
| DB-T08 | `T08_patient_sees_only_self.sql` | 6.14 |
| DB-T09 | `T09_invitation_hash_not_readable.sql` | 6.2 (M-2), 6.5 |
| DB-T10 | `T10_invitation_cross_practice.sql` | 6.4 |
| DB-T11 | `T11_redeem_requires_anonymous.sql` | 6.4 (M-3) |
| DB-T12 | `T12_redeem_already_bound.sql` | 6.4 |
| DB-T13 | `T13_redeem_results.sql` | 6.4, 6.5 |
| DB-T14 | `T14_redeem_throttle.sql` | 6.5 (N-6) |
| DB-T15 | `T15_patient_cannot_modify_physio_entries.sql` | 6.2, A-4 |
| DB-T16 | `T16_created_by_server_side.sql` | 6.3 (m-3) |
| DB-T17 | `T17_own_appointments_only.sql` | 6.2 |
| DB-T18 | `T18_exercise_requires_name_description.sql` | 6.2, 6.11, P-3 |
| DB-T19 | `T19_exercise_cross_practice.sql` | 6.6 Nr. 4, 6.7 |
| DB-T20–T24 | `T20_…` bis `T24_…` | 6.7 (M-5) |
| DB-T25 (+T26) | `T25_warning_only_by_trigger.sql` | 6.2, 6.3, 12.2 (L5, F2-6a): `warning_signs` nur über den Trigger; Trigger-Funktion Definer, `search_path = ''` (T26) |
| DB-T27 | `T27_checkup_append_only.sql` | 12.2 (L5): `daily_checkups`, `session_checkups` append-only |
| DB-T29 | `T29_delete_my_data_scope.sql` | 6.13 |
| DB-T30 | `T30_delete_my_data_idempotent.sql` | 6.13 |
| DB-T31 | `race/T31_race_delete_vs_insert.sh` | 6.13 (M-4), 6.3 |
| DB-T32 | `T32_auth_user_delete_set_null.sql` | 6.2 |
| DB-T33–T35 | `T33_…`, `T34_…`, `T35_…` | 6.4, 7.2 (N-1) |
| DB-T36 | `T36_inactive_patient_blocked.sql` | 6.3 |
| DB-T37 | `T37_rpc_execute_grants.sql` | 6.4 |
| DB-T38 | `T38_definer_functions_search_path.sql` | 6.1 Nr. 4 |
| DB-T39 | `T39_set_current_phase_foreign_phase.sql` | 6.4 |
| DB-T41 | `T41_submit_daily_checkup_scope.sql` | 6.4, 6.9 (L5, F2-6a): `submit_daily_checkup`, `warning_raised`, NEU-7, kein Orakel |
| DB-T42 | `T42_active_patient_writes_and_undoes.sql` | 6.2, B-24 |
| DB-T43 | `T43_delete_my_data_with_data.sql` | 6.13 |
| DB-T44 | `T44_physio_maintains_record_invited_and_deleted.sql` | 6.3 |
| DB-T45 | `T45_seed_writes_without_binding.sql` | 6.1 Nr. 5 (MINOR-C), 6.3 |
| DB-T46 | `T46_save_plan_foreign_ids.sql` | 6.7 |
| DB-T47 | `T47_redeem_attempts_cleanup.sql` | 6.2 |
| DB-T48 | `T48_main_physio_same_practice.sql` | 6.4, N-4 (L6, F2-7a): `set_main_physio` nur innerhalb der Praxis, kein Orakel, idempotent, jeder Status |
| DB-T49 | `T49_main_physio_no_access_change.sql` | 6.4, N-4 (L6): Wechsel des Hauptphysios ändert weder Sichtbarkeit noch Schreibrechte |
| DB-T52 | `T52_question_insert_own_only.sql` | 6.4, 6.10 (L5): `ask_physio`, `patient_questions` |
| DB-T54 | `T54_question_text_limits.sql` | 6.10, O-34 (L5): Länge 1 bis 500 Zeichen |
| DB-T55 | `T55_daily_checkup_once_per_day.sql` | 6.4, 6.9 (L5): `already_submitted` |
| DB-T56 | `T56_daily_checkup_ranges.sql` | 6.2 (L5): Wertebereiche |
| DB-T57 | `T57_mood_streak_warning.sql` | 6.9, N-16, MINOR-5, MINOR-G (L5): Stimmungs-Kette, je Verletzung |
| DB-T58 (+T28) | `T58_mood_warning_not_reported_to_patient.sql` | 6.9, C-3, B-5 (L5): Stimmung nicht gemeldet, Patient liest keine Warnzeichen |
| DB-T59 | `T59_exercise_results_own.sql` | 6.2 |
| DB-T60 | `T60_session_checkup_scope.sql` | 6.2, 6.4, 12.2 (L4, F2-5a): `submit_session_checkup`, `session_checkups`, `session_checkup_items` |
| DB-T61 | `T61_injury_id_server_side.sql` | 6.3 (MINOR-4, MINOR-D), 6.14 |
| DB-T63 | `T63_create_patient_from_template.sql` | 6.6, 6.7 Nr. 3/5 (d) |
| DB-T64 | `T64_create_patient_minimal.sql` | 6.6 |
| DB-T64b | `T64b_create_patient_idempotent.sql`, `race/T64b_create_patient_concurrent.sh` | 6.6 (MINOR-1, MINOR-F) |
| DB-T65 | `T65_plan_item_release.sql` | 6.7, E-30 (N-17) |
| DB-T66 | `T66_exercise_builder_fields.sql` | 6.2, 6.11 |
| DB-T68a | `T68a_patient_can_see_exercise.sql` | 6.1 Nr. 5, 6.7 Nr. 2/5 (a, b) |
| DB-T67 | `T67_assign_exercise_all_or_nothing.sql` | F2-9 1.3, L8 (`assign_exercise`: Alles-oder-nichts, Fehler je Patient, Status, Katalog) |
| DB-T68b | `T68b_storage_policies_local.sql` | F2-9 1.4/1.6, L8 (Bucket und Storage-Policies gegen die Nachbildung und am Stack; Storage-API: `stack/T68_*.sh`) |
| DB-T69 | `T69_exercise_images_rows.sql` | F2-9 1.1, L8 (`exercise_images`: Sichtbarkeit, Pfad/Ersteller vom Server, Grenze 4, Alt-Text) |
| DB-T96 | `T96_assign_exercise_retry.sql` | F2-9 1.3 Nr. 5, L8 (Wiederholung mit denselben IDs, nach Verschieben/Phasen-/Verletzungswechsel) |
| DB-T97 | `race/T97_assign_vs_save_plan.sh` | F2-9 1.3, L8 (Zuweisung gegen `save_plan`, `start_new_injury`, gegen sich selbst, Sperrreihenfolge) |
| DB-T97b | `race/T97b_image_limit.sh` | F2-9 1.1, L8 (5. Bild bei gleichzeitigem Upload: `image_limit`) |
| DB-T99 | `T99_replace_exercise_image.sql` | F2-9 4.4 Option B, L8 (`replace_exercise_image`: Tausch auch bei 4 Bildern, Übernahme/Überschreiben, Wiederholung, Rechte, kein Orakel) |
| DB-T99b | `race/T99b_replace_vs_insert.sh` | F2-9 4.4, L8 (Tausch gegen Anlegen/Tausch/Doppeltausch/Alt-Text-Änderung/Löschen: Sperrreihenfolge, nie 5 Bilder) |
| DB-T100 | `T100_auth_signup_hook.sql`, `stack/T100_auth_signup_hook.sh` | L9 (Migration 13): Auth-Hook nur für anonyme Konten, `SECURITY INVOKER`, Rechte nur `supabase_auth_admin`, `config.toml`; am Stack mit GoTrue, samt Umwandlung per `PUT /user` (ungebunden und gebunden) |
| DB-T98 | `T98_exercise_write_rules.sql` | F2-9 1.2, L8 (Spalten-INSERT, Leerraum, Längen 100/2000/300, Material 10×40, `updated_at`-Konfliktschutz) |
| DB-T70 | `T70_lock_trigger_all_patient_tables.sql` | 6.3, 6.14 |
| DB-T71 | `T71_delete_scope_new_tables.sql` | 6.13, 6.14 |
| DB-T72 | `T72_views_security_invoker.sql` | 6.1 (L6, vorgezogen aus L7): jede Sicht `security_invoker`, keine materialisierten Sichten |
| DB-T73 | `T73_session_update_columns_only.sql` | 6.2 |
| DB-T74 | `T74_plan_closed_read_only.sql` | 6.7 |
| DB-T76 | `T76_templates_practice_scope.sql` | 6.2 |
| DB-T75 | `T75_limitations_scale.sql` | 6.2, O-19 (L5): `limitations` ein Einzelwert |
| DB-T77 | `T77_warning_rules_decided.sql` | 6.9, O-2, N-16, MINOR-G (L5): entschiedene Regeln |
| DB-T78 | `T78_one_active_injury.sql` | 6.8 |
| DB-T80 | `T80_security_not_date_dependent.sql` | 6.7 Nr. 2/3/5 (MAJOR-2) |
| DB-T81 | `T81_app_helpers_caller_checked.sql` | 6.1 Nr. 5 (MAJOR-A, MINOR-C, MINOR-9) |
| DB-T82 | `T82_checkup_warnings_order_independent.sql` | 6.9, MINOR-5 (L5): Reihenfolgeunabhängigkeit |
| DB-T83 | `T83_late_checkup_accepted.sql` | 6.7 Nr. 3, B-35, MAJOR-B (L5): verspätete Check-ups, Tagesgrenze |
| DB-T84 | `T84_mood_warnings_one_notification.sql` | 6.9, N-16 (L5 Trigger-Teil; L7 zusätzlich `v_warning_messages`: eine Meldung mit drei Tagen) |
| DB-T85 | `T85_manny_look_patient_only.sql` | 6.4, 6.13, O-41, NIT-1 (N-17) |
| DB-T86 | `T86_patient_list_view.sql` | 6.9, N-4, N-16, O-30 (L6, F2-7a): Sicht `v_patient_list` (Spalten, Isolation, letzter Termin, Einladung, Warnzählung, ohne/mit mehreren Verletzungen) |
| DB-T50 | `T50_practice_notes_rls.sql` | 6.2, O-26 (L7, F2-8a): Notizen nur Physio der Praxis, Autor/Zeit/`injury_id` serverseitig, 2000 Zeichen, unveränderbar |
| DB-T51 | `T51_notes_questions_views.sql` | 6.9 (L7): `v_practice_notes`, `v_patient_questions` (Namen, Praxistrennung) |
| DB-T53 | `T53_mark_question_discussed.sql` | 6.4, 6.10 (L7): Frage als besprochen setzen und zurücknehmen |
| DB-T62 | `T62_start_new_injury.sql` | 6.4, 6.8, O-29 (L7): neue Verletzung, Idempotenz, Konflikt, Eingaben |
| DB-T79 | `T79_ask_physio_order.sql` | 6.10 (L7, Auflagen 2 und 3 aus L5): vorhandene ID vor Text, Unicode-Leerraum, Frage in der Lücke |
| DB-T87 | `T87_new_injury_reassigns_checkups.sql` | 6.9 (L7, Auflage 1): Wechseltag-Check-ups umhängen, Warnzeichen neu bewerten |
| DB-T88 | `T88_expected_warnings_equal_trigger.sql` | 6.9 (L7): Sollmenge `app.expected_checkup_warnings` = Trigger-Ergebnis |
| DB-T89 | `T89_mark_warnings_seen.sql` | 6.4, 6.9, O-11 (L7): „gesehen“ nur für übergebene Zeichen |
| DB-T90 | `T90_overview_views.sql` | 6.9, O-30, O-31 (L7): Inhalt der Übersichts-Sichten |
| DB-T91 | `T91_warning_messages_detail.sql` | 6.9, N-16 (L7): Meldungsdetail (Schmerz, Vortag, Kette) |
| DB-T92 | `T92_blank_text_fixture.sql` | L5-Auflage 3 (L7): `app.is_blank_text` = `kBlankCodeUnits` (Fixture `fixtures/blank_text/`) |
| DB-T93 | `race/T93_new_injury_concurrency.sh` | 6.8 (L7): zwei `start_new_injury` gleichzeitig |
| DB-T94 | `T94_overview_views_first_binding.sql` | F2-8aK: Zählbeginn ab erster Bindung (Neubindung ändert ihn nicht), `planned_count >= done_count`, gelöschte Übung behält ihren Namen |
| DB-T95 | `race/T95_checkup_vs_new_injury.sh` | F2-8aK: Tages-Check-up gegen `start_new_injury`, beide Reihenfolgen (Sperrart und Ergebnis) |
| SR-MINOR-1 | `race/TSR_M1_lock_order_patient_before_invitation.sh` | Sicherheitsreview F2-1R MINOR-1 (Sperrreihenfolge Patient vor Einladung) |
| SR-MINOR-2 | `TSR_M2_privileged_session_positive_list.sql` | F2-1R MINOR-2 (`app.is_privileged_session()` als Positivliste) |
| SR-NIT-1 | `TSR_N1_no_status_oracle.sql` | F2-1R NIT-1 (kein Statusorakel über t10, create_patient fremde id) |
| SR-NIT-2 | `race/TSR_N2_manny_look_lock.sh` | F2-1R NIT-2 (`set_manny_look` FOR NO KEY UPDATE) |
| SR-NIT-3 | `race/TSR_N3_redeem_throttle_concurrent.sh` | F2-1R NIT-3 (Sitzungs-Sperre der Bremse, Index `redeem_attempts(at)`) |
| SR-NIT-4 | `TSR_N4_no_retained_auth_uuid.sql` | F2-1R NIT-4 (keine alte Auth-UUID in `redeemed_by`/`redeem_attempts`) |
| SR-NIT-5 | `TSR_N5_easier_variant_no_cycles.sql` | F2-1R NIT-5 (Variante ohne Zyklen/Ketten) |
| SR-RR-A | `race/TSR_RRA_redeem_binding_recheck.sh` | F2-1RR MINOR-A (Bindungsprüfung nach Sitzungssperre: `not_allowed` statt 23505) |
| SR-RR-N1/N3 | `TSR_RR_nit1_nit3.sql` | F2-1RR NIT-1 (kein `redeem_attempts`-Eintrag ohne `auth.users`-Zeile), NIT-3 (`access_deleted` → `regenerate_invitation` → `patient_not_invitable`) |

## Nutzerentscheidungen (F2-1K, 2026-10-16)

- `public.get_my_manny_look()` ist als eigener Leseweg des Patienten für seinen Manny-Look
  bestätigt (kein Spalten-Grant auf `patients.manny_look`).
- Patienten mit Status `access_deleted` werden nicht neu eingeladen:
  `regenerate_invitation` liefert 42501 `patient_not_invitable`; der Physio legt den Patienten
  neu an (`create_patient`).
- NIT-4: Bei `delete_my_data` und bei Neubindung wird `invitations.redeemed_by` der alten
  Identität auf NULL gesetzt (die Einladung bleibt über `redeemed_at` als eingelöst erkennbar)
  und `redeem_attempts` der alten Auth-UUID werden gelöscht.

## Hinweise für L3 (App, nicht Teil dieser DB-Tests)

- **40P01 wiederholbar:** Die App bzw. ihre Warteschlange stuft SQLSTATE `40P01`
  (deadlock detected) – wie `40001` – als wiederholbar ein und wiederholt den Aufruf mit
  Backoff. Die Migrationen sperren einheitlich Patient vor Einladung (F2-1R MINOR-1), ein
  Deadlock ist damit für die bekannten Pfade ausgeschlossen, aber nicht für jede künftige
  Kombination garantiert.
- **Spalten einzeln selektieren:** `select=*` auf `patients` scheitert wegen der Spalten-Grants
  (42501). Die App nennt die benötigten Spalten einzeln; den eigenen Manny-Look liest der
  Patient über `get_my_manny_look()`.
- **Fehlercodes ohne Orakel:** Schreibversuche für fremde oder nicht gebundene Patienten
  liefern einheitlich 42501 `not_allowed`; `patient_not_active` erhält nur die an den Patienten
  gebundene Identität (nur während des Wettlaufs mit `delete_my_data`; nach dessen Commit ist die Bindung NULL und der Aufruf liefert `not_allowed`). Die App behandelt beide als
  „kein Zugriff“.
- **Altes Gerät nach einer Neubindung (F2-10e, am Mini-Stack geprüft):** Solange das alte JWT gilt, sieht es 0 Zeilen
  (`patients` = `[]`), schreibende RPCs melden `42501 not_allowed` (HTTP 403), `delete_my_data` `already_deleted`. Nach Ablauf
  antwortet GoTrue auf die Erneuerung mit 400 `refresh_token_not_found`; `gotrue` entfernt die Sitzung, und das Client-Paket
  schickt weitere Anfragen mit dem öffentlichen Schlüssel (401, `42501 permission denied`). Die App wertet „keine Sitzung“
  deshalb als gelöste Bindung, nie als Ablehnung.
- **Vorübergehende Ablehnung der Erneuerung (F2-10g):** `gotrue` verwirft die Sitzung bei jeder 4xx-Antwort auf
  `POST /auth/v1/token?grant_type=refresh_token`, auch bei 429 (Ratenbegrenzung), 403 einer Sperrseite oder 401 „Invalid API key“;
  eine anonyme Sitzung ist nicht wiederherstellbar. Der HTTP-Client `AuthRefreshGuard` (`app/lib/backend/auth_refresh_guard.dart`)
  reicht nur bewiesene Enden durch (`refresh_token_not_found`, `session_not_found`, `session_expired`, `user_not_found`), alles andere
  kommt bei `gotrue` als 503 an, die Sitzung bleibt. Am Mini-Stack mit einem echten 429 von GoTrue (`GOTRUE_RATE_LIMIT_TOKEN_REFRESH`)
  und eingespeisten 401/403/409 geprüft. Nebenwirkung: `gotrue` wiederholt bei 503 sechsmal in rund 6 s je Aufruf, mit automatischer
  Erneuerung alle 10 s erneut, also auch gegen einen bremsenden Server. `refresh_token_already_used` und `user_banned` gelten beim
  Patienten als vorübergehend. Entschieden: so lassen, dokumentiert. Bleibt ein solcher Zustand bestehen (z. B. Antwort der Erneuerung verloren und das alte Token
  später erneut gesendet), verliert das Gerät nichts, sendet aber auch nichts mehr und bietet keinen Weg zur Code-Eingabe.
- **Löschzusage (F2-10g):** „Alle Daten sind gelöscht“ zeigt die App nur nach `ok`/`already_deleted` von `delete_my_data`. Ist die
  Sitzung verloren, räumt sie das Gerät auf und sagt, dass die Löschung nicht bestätigt ist. Entschieden: so lassen (Planregel 8.10), dokumentiert.
  `already_deleted` erhält auch ein altes Gerät nach einer Neubindung, solange sein JWT gilt; das zählt weiter als Erfolg.
- **Offline im Web (F2-10e, Grenze):** `fetch` meldet nur „Failed to fetch“, ohne zu verraten, ob die Anfrage den Server
  erreichte. Im Browser gilt offline deshalb als „unklar“ (Zeitüberschreitung) statt „Keine Verbindung“. Auf iOS und Android
  trennt die App einen gescheiterten Verbindungsaufbau (DNS, abgelehnt, Netz nicht erreichbar) davon.
- **Altes JWT nach `delete_my_data`:** `redeem_invitation` mit dem JWT des gelöschten Kontos
  liefert `not_allowed` ohne Protokolleintrag in `redeem_attempts` (F2-1RR NIT-1; Sitzung ohne `auth.users`-Zeile); die App
  meldet sich nach `delete_my_data` ab, bevor sie erneut einlöst.
- **Seed-Daten: Verlauf vor Bindung (F2-2R MINOR-3):** Die Test-Patienten des Seeds
  (`app/tool/seed`) sind `invited` und ungebunden, haben aber Trainingsverlauf (der Seed schreibt
  als `service_role` ohne Patienten-JWT, DB-T45) und keine Einwilligung (`consents`). Das ist
  beabsichtigt. Späterer App-Code darf „Verlauf vor Bindung/Einwilligung“ nicht als Fehler werten;
  nach dem Einlösen eines Codes sieht der Patient den vorhandenen Verlauf.

## Offene Datenschutzpunkte (vor echten Patientendaten zu lösen)

- **iOS-Backup (F2-10eR MINOR 4, offen):** `shared_preferences` speichert auf iOS in `NSUserDefaults`. Damit landen die Sitzung
  (Zugangs- und Erneuerungstoken von `supabase_flutter`) und die lokalen Gesundheitsdaten (Zustand, Plan, Warteschlange, Check-up- und
  Frage-Entwurf) im iCloud- bzw. Finder-Backup und lassen sich auf ein anderes Gerät übertragen. Android ist über das Manifest
  ausgeschlossen, iOS nicht. Vorgesehene Technik: Sitzung in den Schlüsselbund mit einer Klasse `…ThisDeviceOnly` (eigener
  `LocalStorage` für `supabase_flutter`), Daten in eine Datei mit `isExcludedFromBackup` statt in `NSUserDefaults`; dazu die Migration
  bestehender Werte und ein Test auf einem echten Gerät.

## Hinweise für L4 (App, `submit_session_checkup`, Migration 08)

- Parameter: `p_id`, `p_training_session_id`, `p_local_day`, `p_rating` (1 bis 5), `p_items`
  (Array; je Position `plan_item_id` Pflicht, optional `exercise_id`, `difficulty`
  `easy|right|hard|pain`, `weight_increased`, `skip_reason` `time|pain|material|other`; weitere
  Schlüssel werden mit `invalid_payload` abgelehnt). `skip_reason` ist nur für Positionen erlaubt,
  die in dieser Session als `skipped` gespeichert sind (sonst 22023 `skip_reason_not_allowed`).
- Fehler: 42501 `not_allowed` (kein aktiver gebundener Patient; dauerhaft), 42501
  `foreign_training_session` (Session fehlt oder gehört nicht dem Aufrufer; die App hält den Eintrag),
  22023 `local_day_mismatch` (Tag weicht vom Tag der Session ab; dauerhaft, nicht `invalid_local_day`),
  22023 `invalid_rating`/`invalid_payload`/`id_required`/`skip_reason_not_allowed`, P0001
  `idempotency_mismatch` (gleiche ID, andere Session oder anderer Patient), 23505 (zweiter Check-up
  derselben Session mit anderer ID; Erfolg in der Warteschlange).
- Strenger Schlüsselvertrag: Eine Position darf nur `plan_item_id`, `exercise_id`, `difficulty`,
  `weight_increased` und `skip_reason` enthalten; jeder andere Schlüssel (auch ein künftiger) wird mit
  22023 `invalid_payload` abgelehnt. Die App muss genau diese Schlüssel senden, ein neues Feld braucht
  zuerst eine Migration. `plan_item_id` darf je Check-up nur einmal vorkommen.
- Check-up-ID (NITPICK-1): Die App leitet `p_id` aus der Session-ID ab (`uuidFromSeed('checkup|<sessionId>')`,
  Plan A8), nicht aus erratbaren Werten wie Tag, Patient oder Zähler. Wer die ID einer fremden Zeile
  trifft, bekommt nur `idempotency_mismatch`; die Zufälligkeit der Session-ID ist die Schutzgrenze.
- Prüfreihenfolge ohne Orakel: Aufrufer, dann Besitz der Session, erst danach Tag und Werte. Eine
  fremde oder unbekannte Session liefert immer 42501 `foreign_training_session`, nie `local_day_mismatch`
  oder `invalid_rating` (T37, T60).
- Gleiche ID erneut mit derselben Session: Erfolg ohne Wirkung (Werte der Wiederholung werden nicht
  übernommen).
- `delete_my_data()` löscht zusätzlich `session_checkup_items` und `session_checkups`.

## Hinweise für L5 (App, `submit_daily_checkup`, `ask_physio`, Migration 09)

- **`submit_daily_checkup(p_id, p_local_day, p_pain, p_wellbeing, p_motivation, p_swelling,
  p_limitations, p_mood)`** liefert `boolean` (`warning_raised`): es gibt ein Warnzeichen mit
  `notify_patient = true` und `trigger_checkup_id = p_id`. Die Stimmungs-Kette zählt nie. Die
  Wiederholung derselben ID liefert dieselbe Antwort. Ein verspäteter Check-up kann für den
  Folgetag ein `pain_rise` mit seiner eigenen `trigger_checkup_id` erzeugen; dann antwortet **dieser**
  verspätete Check-up mit `true`, die Wiederholung des Folgetags bleibt unverändert.
- Fehler (Meldungstext = Code): 42501 `not_allowed` (dauerhaft), `patient_not_active` (nur im
  Wettlauf mit `delete_my_data`); 22023 `invalid_local_day` (zurückstellen, nicht verwerfen),
  `invalid_value`, `invalid_limitations`, `id_required` (dauerhaft); P0001 `already_submitted`
  (zweiter Check-up desselben Tages mit anderer ID; die App wertet das als Erfolg ohne Hinweis),
  `idempotency_mismatch` (gleiche ID, anderer Patient oder anderer Tag; dauerhaft).
- Tagesgrenze: `Bindungstag − 1 ≤ local_day ≤ UTC-Datum + 1`, kein Höchstalter (B-35).
  Prüfreihenfolge: Aufrufer, Sperre, Werte, Tag, erst danach Zugriff auf Check-ups.
- **`ask_physio(p_id, p_text)`** (`void`): Text 1 bis 500 Zeichen (Leerraum zählt nicht als Inhalt);
  22023 `invalid_text`, `text_too_long`; gleiche ID erneut = Erfolg ohne Wirkung; fremde ID P0001
  `idempotency_mismatch`.
- Der Patient liest `daily_checkups` und `patient_questions` (eigene), aber **nie** `warning_signs`.
- MINOR-G: `daily_checkups.injury_id` folgt `local_day` (Wechseltag = neue Verletzung, vor allen
  Verletzungen = früheste); `patient_questions` bleiben bei der beim Eingang aktiven Verletzung.

## Hinweise für L6 (App, `set_main_physio`, `v_patient_list`, Migration 10)

- **`set_main_physio(p_patient_id, p_physio_id)`** (`void`): setzt `patients.main_physio_id` auf einen
  Physio der Praxis des Aufrufers; gleicher Wert erneut = Erfolg; jeder Patientenstatus. Fehler
  (Meldungstext = Code): 42501 `not_allowed` (Aufrufer kein Physio der Praxis des Patienten, unbekannte
  oder fremde Patienten-ID, Ziel-Physio unbekannt oder in fremder Praxis: jeweils dieselbe Antwort),
  22023 `invalid_value` (`p_physio_id` NULL; ein Hauptphysio wird nur gewechselt, nie entfernt).
  Prüfreihenfolge: Aufrufer, Wert, Ziel, erst dann Sperre und Schreiben (T48, T49).
- **Sicht `v_patient_list`** (`security_invoker`, nur `SELECT` für `authenticated`): eine Zeile je
  Patient der Praxis des Aufrufers; Patient, anonyme Sitzung und ungebundene Sitzung sehen 0 Zeilen,
  `anon` ist verweigert. Spalten: `patient_id, practice_id, first_name, last_name, status,
  main_physio_id, bound_at, created_at, injury_id, injury_label, injury_started_on, phase_title,
  phase_position, phase_count, last_appointment_at, invitation_expires_at, unseen_warning_count,
  unseen_warning_reasons`.
  - Ohne aktive Verletzung sind `injury_*`, `phase_*` NULL; ohne Plan der aktiven Verletzung ebenso.
    `phase_position` ist die gespeicherte, 0-basierte `phases.position`; `phase_count` zählt alle
    Phasen des Plans (0 bei Plan ohne Phasen, NULL ohne Plan).
  - `last_appointment_at`: letzter vergangener Termin mit `created_by_role = 'physio'`, gemessen an der
    Uhr `app.utc_now()` über den Helfer `app.patient_list_now()` (als `security_invoker`-Sicht läuft
    jeder Funktionsaufruf mit den Rechten des Aufrufers, `app.utc_now()` ist für `authenticated`
    nicht ausführbar). Der Helfer liefert nur die Uhrzeit.
  - `invitation_expires_at`: `expires_at` der offenen Einladung (nicht eingelöst, nicht widerrufen), sonst
    NULL; „abgelaufen“ bewertet die App mit ihrer Uhr.
  - `unseen_warning_count`: Warnzeichen mit `seen_at IS NULL` über alle Verletzungen des Patienten;
    Stimmungs-Zeichen desselben `trigger_checkup_id` zählen einmal (6.9, N-16); `unseen_warning_reasons`:
    verschiedene `reason_code`-Werte, sortiert, nie NULL (leer ohne Meldung). Keine Texte, keine Messwerte.
  - Katalogtests, die die Sicht kennen: T01 (Rechte-Inventar), T03/T04 (Katalogschleifen), T05 (RPC-Liste),
    T06, T08 (Tabellenliste), T09 (Sichten über `invitations` nur `security_invoker`, nie über
    `code_hmac`/`redeemed_by`), T37, T72, T81.

## Hinweise für L7 (App, Migration 11: Übersicht, Notizen, neue Verletzung)

Nutzerentscheidungen: keine Verletzung wird ohne neue abgeschlossen (kein `close_injury`); ein Warnzeichen
gilt als gesehen, wenn die Übersicht es anzeigt (App ruft `mark_warnings_seen`); Notizen höchstens 2000
Zeichen, nicht änderbar und nicht löschbar; Kachel „Übungen gut/schlecht“ = letzte 30 Tage.
Fehlercodes sind der Meldungstext (`RAISE EXCEPTION '<code>'`).

### RPCs (alle `authenticated`, kein `anon`; Aufrufer wird zuerst geprüft)
- **`mark_question_discussed(p_question_id uuid, p_discussed boolean) → void`**: nur Physio der Praxis des
  Patienten der Frage. `true` setzt `status='discussed'`, `discussed_at` (Serverzeit), `discussed_by` (Aufrufer);
  `false` setzt auf `open` zurück (`discussed_*` NULL). Gleicher Zustand erneut = Erfolg ohne Änderung.
  Fehler: 42501 `not_allowed` (unbekannte, fremde und NULL-ID gleich; Frage inzwischen gelöscht), 22023 `invalid_value` (`NULL`-Wert).
- **`mark_warnings_seen(p_patient_id uuid, p_sign_ids uuid[]) → void`**: setzt `seen_at` nur für die übergebenen Zeichen
  dieses Patienten mit `seen_at IS NULL` (praxisweit). Fremde/unbekannte IDs werden still übergangen, leere Liste = Erfolg.
  Die App übergibt die **angezeigten** `sign_ids` (aus `v_warning_messages`). Fehler: 42501 `not_allowed`, 22023 `invalid_value` (Liste `NULL`).
- **`start_new_injury(p_patient_id uuid, p_id uuid, p_expected_injury_id uuid, p_label text, p_template_id uuid, p_local_day date, p_reference_date date DEFAULT NULL) → void`**:
  `p_id` = ID der **neuen** Verletzung (Client-ID). `p_expected_injury_id` = die beim Öffnen als aktiv gesehene Verletzung (NULL: keine).
  Schließt die aktive Verletzung (`closed_on = p_local_day`) und ihren Plan (`closed = true`), legt Verletzung
  (`started_on = p_local_day`, `reference_date = coalesce(p_reference_date, p_local_day)`) und neuen Plan an, kopiert bei
  `p_template_id` die Vorlage (Katalog oder eigene Praxis); `p_label` leer/NULL → Name der Vorlage; weder Name noch Vorlage → Fehler.
  Danach werden Tages-Check-ups ab dem Wechseltag der neuen Verletzung zugeordnet und `pain_rise`/`mood_low_streak` neu bewertet
  (`pain_high`/`swelling_severe` und `seen_at` bleiben). Jeder Patientenstatus. Eine Transaktion.
  Prüfreihenfolge: Aufrufer (42501 `not_allowed`), `id_required` (22023), Sperren, **vorhandene `p_id`** (gleicher Patient = Erfolg ohne Wirkung,
  anderer Patient P0001 `idempotency_mismatch`; bewusst vor den Eingabeprüfungen, damit die Wiederholung nach verlorener Antwort auch bei
  inzwischen abgelaufenem Tag gelingt), `injury_or_template_required` (22023), `invalid_local_day` (22023; ±1 Tag um das UTC-Datum, nicht vor `started_on`/`closed_on` einer Verletzung),
  `foreign_template` (42501; fremde und unbekannte Vorlage gleich), `conflict` (P0001, aktive Verletzung ≠ erwartete).
- **`ask_physio`** (ersetzt): vorhandene `p_id` vor Text/Länge geprüft; Unicode-Leerraum nach `kBlankCodeUnits` ist leer (`invalid_text`);
  `no_active_injury` nur noch bei Patient ohne jede Verletzung (sonst zuletzt gestartete, auch für Notizen).
- **`practice_notes`** (Tabelle, direktes `INSERT`/`SELECT` für Physios der Praxis): Client liefert `id`, `patient_id`, `text` (1 bis 2000 Zeichen,
  Fehler 22023 `invalid_text`/`text_too_long`, 42501 `not_allowed` bei fremdem Patienten); `author_id`, `created_at`, `injury_id` setzt der Server.
  Kein UPDATE/DELETE. Gleiche `id` erneut = 23505 (die App behandelt das als Wiederholung).

### Sichten (`security_invoker`, nur `SELECT` für `authenticated`; Patient, anonym, ungebunden und fremde Praxis: 0 Zeilen, `anon` verweigert)
- **`v_wellbeing_overview`** (je Patient der Praxis): `patient_id, injury_id, last_local_day, pain, wellbeing, motivation, swelling, limitations, mood, unseen_warning_count`
  (Werte des jüngsten Check-ups der aktiven Verletzung, sonst NULL; Zählung wie `v_patient_list`).
- **`v_warning_messages`** (je Meldung, über alle Verletzungen): `patient_id, reason_code, injury_id, created_at, local_days date[], sign_ids uuid[], checkup_ids uuid[], unseen, pain, previous_pain`.
  Stimmungs-Zeichen mit gleicher `trigger_checkup_id` = eine Meldung; `pain`/`previous_pain` nur bei `pain_high`/`pain_rise`/`swelling_severe` (Vortag derselben Verletzung, sonst NULL); Arrays aufsteigend nach Tag.
- **`v_pain_trend`** (je Tages-Check-up): `patient_id, injury_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood`; Fenster setzt die App.
- **`v_training_since_last_appointment`** (je Patient mit aktiver Verletzung): `patient_id, injury_id, last_appointment_at, counted_from date, counted_from_reason ('appointment'|'binding'|'injury_start'), training_days, streak_after, streak_local_day, skipped jsonb`;
  `skipped` = `[{"exercise_name","skip_reason" (null möglich),"local_day"}]`, neueste zuerst, `[]` ohne. `streak_after`: zuletzt gemeldeter Wert aller Sessions (bleibt über einen Wechsel).
  Ohne Physio-Termin zählt ab dem Tag der **ersten** Bindung (`counted_from_reason = 'binding'`), nicht der letzten: eine Neubindung (Gerätewechsel) ändert den Zählbeginn nicht.
  Grundlage ist die neue Spalte `patients.first_bound_at` (Migration 11; Trigger `t05_keep_first_bound_at`, einmal gesetzt unveränderlich, für `authenticated` lesbar wie `bound_at`;
  `delete_my_data` lässt sie stehen, Backfill: frühestes `account_events.kind='bound'`, sonst `bound_at`). Rückgabeform der Sicht unverändert.
- **`v_training_days`** (je Tag mit mindestens einem erledigten Ergebnis, je Verletzung): `patient_id, injury_id, local_day, done_count, planned_count (NULL ohne Angabe), rating (NULL ohne Check-up)`.
  Vertrag: `planned_count` ist **NULL oder ≥ `done_count`** (an einem Tag mit mehreren Sessions und geändertem Plan können mehr verschiedene Positionen erledigt sein als eine Session hatte;
  dann gilt `planned_count = done_count`). „3 von 2“ entsteht nie. Typ unverändert (`integer`).
- **`v_exercise_feedback`** (**je Tag und Übung**, nicht je Übung; die App bildet „letzte 30 Tage“): `patient_id, injury_id, exercise_key, exercise_id (NULL möglich), exercise_name, local_day, easy_count, right_count, hard_count, pain_count, weight_increased_count`.
- **`v_injury_history`** (je Verletzung): `patient_id, injury_id, label, reference_date, started_on, closed_on, plan_id, current_phase_id, phases jsonb [{id, position, title, planned_weeks, item_count}], training_days, note_count`.
  `training_days` zählt nur Tage zwischen `started_on` und `closed_on` (aktive Verletzung nach oben offen); die Ergebnisse werden über `patient_id` gelesen (Index `exercise_results_patient_day_idx`; Abfrage je Patient ≈ 6 ms bei 60 000 Ergebnissen).
- **`v_practice_notes`**: `id, patient_id, injury_id, injury_label, author_id, author_name, created_at, text` (`author_name` NULL, wenn der Physio gelöscht ist).
- **`v_patient_questions`**: Spalten von `patient_questions` plus `injury_label`, `discussed_by_name`.

### Bekannte Punkte (Review F2-8aR, NITPICK, bewusst nicht geändert)
- N1: `submit_daily_checkup`: Wiederholung derselben ID liefert `warning_raised` aus den vorhandenen Zeichen; wurde ein `pain_rise` inzwischen durch einen Wechsel gelöscht, ist die Antwort `false`.
- N2: `start_new_injury`: Namens- und Datumsgrenzen entsprechen `create_patient` (Name getrimmt, Tag ±1 um das UTC-Datum), nicht strenger.
- N3: doppelte `p_id` in `start_new_injury` (Wiederholung) wird vor den Eingabeprüfungen beantwortet (Annahme A1); eine Wiederholung mit anderen Parametern ändert nichts und wird nicht gemeldet.
- N4: `app.expected_checkup_warnings` wertet die aktuell aktive Regelversion; eine künftige Regelversion bewertet beim Wechsel auch ältere Check-ups neu.
- Wettlauf Check-up gegen Wechsel: `race/T95_checkup_vs_new_injury.sh` (beide Reihenfolgen). Der Advisory-Lock in `start_new_injury` ist gegen den RPC-Weg des Check-ups redundant zur Zeilensperre (FOR SHARE/FOR UPDATE) und deshalb nicht einzeln durch einen Test erkennbar; das Entfernen von `FOR UPDATE` oder beider Sperren schlägt fehl.

## Hinweise für L8 (App, Migration 12: Übungs-Baukasten, Bilder, `assign_exercise`)

### `exercises` (Härtung)
- INSERT nur noch spaltenweise (`id, practice_id, name, description, default_*, pause_sec, materials, locations, short_instruction`); `is_example`, `created_at`, `updated_at`, `created_by(_role)` setzt der Server oder bleiben unveränderlich (42501 bei Versuch).
- Trigger `t20_check_exercise` (nur geänderte Texte beim UPDATE; Zählung in Codepunkten): Leerraum (`app.is_blank_text`) → 23514 `invalid_text`; Name > 100, Beschreibung > 2000, Kurzanleitung > 300, Material > 40 Zeichen → 23514 `text_too_long`; > 10 Materialien → 23514 `too_many_materials`. DETAIL nennt das Feld. Fehlende Pflichtfelder bleiben 23502.
- `updated_at` setzt der Server (`t40_touch_updated_at`, wächst strikt). Konfliktschutz der App: `UPDATE … WHERE id = :id AND updated_at = :geladen`; 0 Zeilen = jemand war schneller.
- Die Trigger gelten auch für privilegierte Sitzungen (Seed): Der Seed-Lauf (`seed/run_seed_local_pg.sh`) verletzt keine Grenze.

### `exercise_images`
- Spalten: `id, exercise_id, kind (start|end|other), position, alt_text (≤ 200, nicht leer, sonst NULL), storage_path, created_by, created_by_role, created_at`. Der Client darf nur `id, exercise_id, kind, position, alt_text` schreiben (UPDATE: `kind, position, alt_text`), Pfad `<praxis>/<übung>/<bild>.jpg` (Kleinbuchstaben) setzt der Server (`t10_set_image_path`).
- Fehler beim INSERT: 42501 `not_allowed` (fremde, unbekannte oder Katalog-Übung, Patient, ungebunden), 22023 `id_required`, P0001 `image_limit` (mehr als 4 je Übung), 23505 (gleiche ID noch einmal, App wertet als Wiederholung).
- Gleiche ID noch einmal (Wiederholung des Eintragens, auch beim 4. Bild): 23505; die eigene Zeile zählt für `image_limit` nicht mit. Mit `ON CONFLICT (id) DO NOTHING` bleibt die Wiederholung wirkungslos und ohne Fehler; eine neue ID bei 4 Bildern bleibt `image_limit` (auch mit `ON CONFLICT`).
- Sichtbarkeit wie `exercises`: Physio der Praxis; Patient nur bei sichtbarer Übung; Katalog-Übungen haben keine Bilder.

### Bucket `exercise-images` und Policies
- privat, 5 MiB, nur `image/jpeg` (die App skaliert und kodiert neu; Eingabegrenze 20 MB / 50 Megapixel nur im Client). Policies `exercise_images_objects_select|insert|delete` auf `storage.objects` (nur `authenticated`, kein UPDATE) rufen `app.can_read|write|delete_exercise_image(text)`.
- Lesen: Physio der Praxis im Pfad (auch Dateien ohne Zeile) oder Patient mit einer Zeile mit genau diesem Pfad, deren Übung im aktuellen Plan steht. Schreiben: Physio, Praxis im Pfad = eigene, Übung gehört der Praxis. Löschen: Physio, Praxis im Pfad. Kaputte Pfade liefern `false`, nie eine Ausnahme.
- **Prüfabfrage: Dateien ohne Bildzeile** (Waisen eines abgebrochenen Uploads und Dateien gelöschter Übungen; Plan 4.4 verweist hierher). Nur lesend, als Verwaltungsrolle (SQL-Editor/`psql` auf dem Projekt). `exercise_exists = false` heißt: die Übung wurde gelöscht, die Datei ist übrig (für Löschpflichten relevant). Dateien **nicht per SQL löschen**, sondern über die Storage-API (App oder Dashboard); DB-T68b prüft die Abfrage lokal gegen die Nachbildung:
  ```sql
  SELECT o.name,
         split_part(o.name, '/', 2) AS exercise_id,
         EXISTS (SELECT 1 FROM public.exercises e WHERE e.id::text = split_part(o.name, '/', 2)) AS exercise_exists,
         o.created_at
    FROM storage.objects o
   WHERE o.bucket_id = 'exercise-images'
     AND NOT EXISTS (SELECT 1 FROM public.exercise_images ei WHERE ei.storage_path = o.name)
   ORDER BY o.created_at, o.name;
  ```
  Frische Waisen (< 24 h) können Uploads sein, deren Zeile gerade eingetragen wird; nur ältere Dateien als Rest werten.
- Nur am Stack prüfbar (`stack/T68_storage_exercise_images.sh`): Storage-API-Rechte, Größen- und MIME-Grenze, signierte URLs, Listing, `cacheControl`, die echte Migrationsrolle für `storage.*`.

### `public.assign_exercise(p_exercise_id uuid, p_assignments jsonb) RETURNS void`
- Eintrag: `item_id, patient_id, phase_id` (UUID), optional `release` (`active|prepared`), `release_on` (ISO-Datum), `release_with_phase_id`, `sets, reps, duration_sec, pause_sec` (ganze Zahl ≥ 1), `weight_kg` (> 0, ≤ 9999.99, auf 2 Stellen gerundet). Fehlt ein Wertschlüssel: Vorgabe der Übung; `null`: ohne Wert. 1 bis 200 Einträge, je Patient einer.
- Position: Ende der gewählten Phase (höchste Position dieser Phase + 1, nicht über den ganzen Plan). Ist die höchste Position 2147483647, endet der Aufruf mit 22003 (`numeric_value_out_of_range`), alles wird zurückgerollt; praktisch unerreichbar, bewusst ohne eigenen Code (DB-T67).
- Alles oder nichts. Reihenfolge: Aufrufer (42501 `not_allowed`) → Übung (P0001 `foreign_id`; Katalog oder eigene Praxis) → Form (22023 `invalid_payload`) → Patienten der Praxis (42501 `not_allowed`, ohne Hinweis welcher) → Sperren (Übung `FOR KEY SHARE`, Pläne `FOR UPDATE` nach `plan_id` sortiert, keine Patientenzeile) → Prüfung je Patient.
- Fehler je Patient, Priorität `plan_closed` (kein aktueller Plan, geschlossen oder inzwischen gewechselt) > `no_phase` > `foreign_id` (Phase oder Mitfreischaltungsphase nicht im Plan) > `invalid_release` > `invalid_value`. Meldung = Code des ersten fehlerhaften Patienten; SQLSTATE 22023 bei `invalid_*`, sonst P0001; **DETAIL** = JSON `[{"patient_id": …, "code": …}]` für alle fehlerhaften Patienten.
- Wiederholung je Element: eine `item_id` mit gleichem Patienten und gleicher Übung wird ohne Wirkung übersprungen (auch im inzwischen geschlossenen Plan); gehört sie woandershin: `foreign_id`. Version +1 nur für Pläne mit neuer Position.
- „Datum in der Vergangenheit“ prüft der Server nicht (keine Datumsregel in der DB), das bleibt im Client.

### `public.replace_exercise_image(p_old_id uuid, p_new_id uuid, p_kind text DEFAULT NULL, p_position integer DEFAULT NULL, p_alt_text text DEFAULT NULL) RETURNS text`
- Atomarer Bildtausch (Plan F2-9 4.4, Option B): löscht die alte Zeile und trägt die neue (vom Client erzeugte ID) in einer Transaktion ein; kein Zeitpunkt ohne Bild, auch bei 4 Bildern (die Grenze 4 bleibt: der Trigger zählt nach dem Löschen; ein 5. Bild ist weiter unmöglich). Der Pfad der neuen Zeile wird wie beim Anlegen serverseitig gesetzt (`<Praxis>/<Übung>/<neue ID>.jpg`), die App lädt die Datei vorher hoch.
- `p_kind`, `p_position`, `p_alt_text`: `NULL` = Wert der alten Zeile übernehmen; `p_alt_text = ''` (genau leer) löscht den Alt-Text; sonst gelten die Tabellenregeln.
- **Rückgabe:** `storage_path` der alten Zeile; die App löscht danach diese Datei per Storage-API. Wiederholung (alte Zeile fort, neue Zeile in einer Übung der eigenen Praxis vorhanden): Erfolg ohne Wirkung, der alte Pfad wird erneut zurückgegeben (aus Praxis/Übung/alter ID berechnet; Werte der Wiederholung werden ignoriert, die App gleicht sie danach ab). Eine alte ID aus fremder Praxis oder dem Katalog zählt wie eine unbekannte (gleiche Antwort, kein Orakel); die alte Zeile bestimmt die Übung, gehört die neue Zeile einer anderen Übung, ist es `not_allowed`.
- **Fehler:** 42501 `not_allowed` (kein Physio; unbekannte, fremde oder Katalog-Übung/-Zeile, weder alte noch neue Zeile in der eigenen Praxis, neue ID gehört einer anderen Übung oder fremden Praxis: alle gleich); 22023 `invalid_payload` (NULL, gleiche IDs), 22023 `invalid_value` (Art, negative Position); 23505 `id_in_use` (neue ID ist ein anderes, bestehendes Bild derselben Übung); 23514 `invalid_text`/`text_too_long` (Alt-Text, DETAIL `alt_text`). Ein Fehler rollt alles zurück (alte Zeile bleibt).
- Sperren: Übungszeile `FOR NO KEY UPDATE` zuerst, dann die alte Bildzeile (wie Trigger `t10`); zwei Tausche derselben Übung laufen nacheinander, ein zweiter Tausch desselben alten Bildes endet mit `not_allowed`; ein Tausch gegen gleichzeitige Alt-Text-Änderung oder gleichzeitiges Löschen derselben Zeile wartet (Zeilensperre) und übernimmt den neuen Alt-Text bzw. endet mit `not_allowed` (DB-T99b).
- Rechte: `SECURITY DEFINER`, `search_path = ''`, EXECUTE nur `authenticated` (Physio der Praxis der Übung).

### Sonstiges
- `t.seed_base()` legt je Patient (auch `pat_a2`) eine Notiz an (`note_<patient>`, Text `Notiz (Test) <patient>`).
- Fixture `fixtures/blank_text/blank_code_units.json` (Codepunkte aus `kBlankCodeUnits`); DB-T92 vergleicht sie mit `app/lib/logic/text_trim.dart` und `app.is_blank_text`. Ändert sich die Dart-Liste, muss die Fixture und die Migration mitziehen.
- `app.set_injury_id()`: Zweig Fragen/Notizen nimmt bei geschlossenen Verletzungen die zuletzt gestartete.
- Interne Helfer ohne EXECUTE für API-Rollen: `app.is_blank_text`, `app.keep_first_bound_at`, `app.set_note_author`, `app.expected_checkup_warnings`, `app.reassign_checkups_after_injury_change`.
