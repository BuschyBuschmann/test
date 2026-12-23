# Plan F2-9: Lieferung L8 Übungs-Baukasten mit Bildern (Ziel „Übungen“, Baukasten, „Damit anfangen“, Zuweisung, Bilder beim Patienten)

**Status: FREIGEGEBEN am 2026-12-22** mit allen Empfehlungen aus Plan und Brief E-V3-12, mit den Änderungen unter „Freigabe-Entscheidungen“ (Abschnitt 12). Ursprünglich: Paket F2-9-PLAN, Stand nach L7, Commit `9f8176d`, 2026-12-22. Es ist kein Produktivcode, keine Migration und kein Test geändert, nichts committet, nichts gegen echte Dienste ausgeführt. Aussagen zum Bestand stammen aus dem gelesenen Code. Ausgeführt wurde nur ein Wegwerf-Prototyp der Storage-Policies außerhalb des Repositorys (1.6).

Grundlage: `flutter-plan-ausschnitt-2.md` v2.3 (Zeile L8, F2-9a bis F2-9c, F2-L8R; 6.1 Nr. 7, 6.2, 6.3, 6.7, 6.11, 6.13, 6.14; 11; 12.1, 12.2; 13 PB-F, PB-6, T-6, TR-1.2/1.3, RF-1; 14 O-24, O-35, O-38b; X2-8, X2-12), `f2-7-plan.md`, `f2-8-plan.md`, `flutter-plan-redesign-v3.md` (L8, UI-V3-78), `docs/produkt/curaone-physio-bereich.md` (PB-6, PB-F), `curaone-ablaeufe-training-checkup.md` (T-6), Design-Brief v3 (4, 7, 13) mit Ergänzungen 6 und 7, `KONVENTIONEN.md`, Migrationen 01 bis 11, DB-Tests samt `README.md`, `app/lib`.

**Vorgabe für alle UI-Pakete:** Brief-Ergänzung 8 (`docs/design/design-brief-v3-ergaenzung-8.md`, E-V3-12). Sie entsteht parallel und **lag beim Planen nicht vor**. Dieser Plan legt Daten, Zustände und Regeln fest, nicht Anordnung, Bausteine oder Wortlaute. `[Brief 8]` heißt: entscheidet der Brief. Weicht er von den Daten hier ab, wird vor dem betroffenen Paket abgeglichen, nicht im Code improvisiert.

## Ziel
Ein Physio legt eine eigene Übung mit Name und Beschreibung an, ergänzt optional Umfang, Pause, Material, Ort und Bilder und weist sie beim Speichern einem oder mehreren Patienten in einer Phase zu, sofort aktiv oder vorbereitet. Die Übung steht der ganzen Praxis zur Verfügung. Der Patient sieht das Bild in Liste, Detail und Session; ohne Bild erscheint die neutrale Illustration. Bilder sind nur für Physios der Praxis und für Patienten lesbar, in deren aktuellem Plan die Übung steht.

## Was L8 laut Plan kann
| Bereich | Inhalt | Quelle |
|---|---|---|
| Datenbank | Migration 12: `exercise_images`, Bucket `exercise-images` mit Policies, `assign_exercise` | 6.2, 6.11 |
| Ziel „Übungen“ | Katalog (gekennzeichnete Beispiele, nur lesen) und Übungen der Praxis | 9, PB-F AK 3 |
| Baukasten | alle Felder aus PB-F, Pflicht Name und Beschreibung mit Feldnennung | 6.11, PB-F AK 1 |
| Zuweisung | ein oder mehrere Patienten mit Phase, „Damit anfangen“ ja/nein | PB-F AK 2, PB-6 |
| Bilder | Auswahl, Upload, Entfernen, Ersetzen; Anzeige beim Patienten mit Rückfall | T-6, RF-1 |

## Stand am Code (geprüft vom Planer)
**Vorhanden und wiederverwendbar**
- `public.exercises` hat seit Migration 02 alle Baukasten-Felder. Physios der Praxis dürfen anlegen, ändern (Spaltenliste) und löschen (nur ungenutzt, `plan_items.exercise_id` ist `RESTRICT`). `app.patient_can_see_exercise(uuid)` ist da und für `authenticated` ausführbar. `plan_items.release*` und die Regeln in `save_plan` sind da.
- `config.toml` schaltet Storage ein (5 MiB). `supabase_flutter` 2.18.3 bringt `storage_client` 2.8.1 mit: `uploadBinary`, `download` (Bytes mit Sitzung), `remove`, `list`.
- Physio-App: Route `/exercises` und Ziel „Übungen“ als Platzhalter (`placeholder_pages.dart`); `ExerciseOption`, `ExerciseDefaults`, `plan_catalog.dart`, `showFormPanel`, `PhysioUnsavedGuard`, `PhysioSession.run`, `SessionBound.discard`, `newUuid`, `trimUnicode`, `ValidationSummary`, `ReleaseMode`-Auswahl im Plan-Editor.
- Patienten-App: `exercise_view.dart` hat die Bildfläche schon (112/88/64 dp, Hantel-Symbol).

**Lücken und Fallstricke**
1. **Beispiel-Kennzeichen fälschbar:** `GRANT INSERT ON exercises` gilt für alle Spalten. Ein Physio kann über die API `is_example = true` oder ein beliebiges `created_at` setzen (1.2).
2. **Ändern ohne Konfliktschutz:** `exercises.updated_at` setzt niemand serverseitig; zwei Physios überschreiben sich still (1.2).
3. **Leerraum:** Die `CHECK`s auf Name und Beschreibung nutzen `btrim`; NBSP gilt dort als Inhalt.
4. **Die Pflicht-Beschreibung erreicht den Patienten kaum:** Das Übungsdetail zeigt weder Beschreibung noch Material, Ort oder Belastungshinweis (`load_note`). Die Session zeigt nur Kurzanleitung oder erste Zeile der Beschreibung. TR-1.3 (Hauptplan, L3) verlangt Bilder, Beschreibung, Grenzen, Material und Ort; F2-4b2 hat das Detail minimal gebaut (F4).
5. **Vorschau am Rechner (UI-V3-78) scheitert heute an der statischen Regel:** `ExerciseCard` importiert `manny.dart`, das `lib/state/app_scope.dart` importiert; `lib/state` ist für `lib/physio` auch transitiv gesperrt (`kPatientAppOnly`). `ExerciseRow` ist frei nutzbar (3.1).
6. **`ExerciseRow` hat kein Bildfeld**, nur eine Nummer; der Token `imageTile = 48` existiert.
7. **Kein Bildpfad im Framework:** `Exercise` und der Zwischenspeicher `curaone.framework.v1` kennen keine Bilder.
8. **`max_rows = 1000`:** Mehr Übungen (Katalog plus Praxis) schnitte PostgREST still ab. Heute unkritisch, die Liste prüft es trotzdem (2).
9. **Test-Nachbildung ohne Schema `storage`:** Migration 12 liefe in `run_local_pg.sh` ohne Erweiterung nicht (1.6).
10. **Supabase-CLI fehlt**, der Docker-Client ist vorhanden, der Daemon läuft nicht. Stack-Tests brauchen X2-8.

## 1. Datenbank F2-9a (nur als Dateien, keine Ausführung gegen echte Dienste)
Eine Migration `supabase/migrations/20261016001200_12_baukasten_storage.sql`, idempotent; 01 bis 11 bleiben unverändert. Regeln wie Migration 10 und 11: Definer mit `SET search_path = ''`, Aufruferprüfung zuerst, `REVOKE EXECUTE … FROM PUBLIC, anon`, Fehlertext = Code, fremde und unbekannte IDs liefern dieselbe Antwort, RLS `ENABLE` ohne `FORCE`.

### 1.1 Tabelle `exercise_images`
| Spalte | Regel |
|---|---|
| `id uuid PRIMARY KEY` | Client-ID, zugleich Dateiname |
| `exercise_id` | → `exercises` `ON DELETE CASCADE` |
| `kind text` | `start` · `end` · `other`, Vorgabe `other` (der Brief zeigt keine Art; sie bleibt für die Anzeige „Start/Ende“) |
| `position integer` | ≥ 0, Reihenfolge |
| `alt_text text` | optional, **höchstens 200 Zeichen**, nicht nur Leerraum (`app.is_blank_text`), sonst `NULL` (Freigabe-Entscheidung, Brief 5.3) |
| `storage_path text UNIQUE` | **setzt der Server** aus Praxis, Übung, ID und fester Endung |
| `created_by`, `created_by_role` | vorhandener Trigger `app.set_created_by()` |
| `created_at` | Server |

- **Warum der Server den Pfad setzt:** Dürfte der Client ihn liefern, könnte ein Physio der Praxis A an seine Übung den Pfad eines Bildes der Praxis B hängen, und seine Patienten könnten es lesen. Spalten-`INSERT` deshalb nur auf `(id, exercise_id, kind, position, alt_text)`.
- Trigger `t10_set_image_path` (`BEFORE INSERT`, Definer): Übung muss zur Praxis des Aufrufers gehören (nicht Katalog), sonst einheitlich `42501 not_allowed`. Sperrt die Übungszeile (`FOR NO KEY UPDATE`, verträgt sich mit den Fremdschlüssel-Sperren aus `plan_items`) und zählt: höchstens **4 Bilder** (freigegeben, F8), sonst `P0001 image_limit`; Fehlt die `id`, `22023 id_required`.
- Rechte: `SELECT, DELETE`, Spalten-`INSERT` wie oben, Spalten-`UPDATE (kind, position, alt_text)` (Zuordnung und Beschreibung ändern ohne neuen Upload; Ergänzung zum Hauptplan). Trigger `t20_check_image` prüft den Alt-Text (`invalid_text`, `text_too_long`).
- Policies: `SELECT` über `EXISTS (SELECT 1 FROM exercises …)`, erbt damit genau die Sichtbarkeit von `exercises`. `INSERT/UPDATE/DELETE` nur Physio und eigene Praxis. Patient und `anon` schreiben nie.
- Kein Patientenbezug: weder Schreibsperre noch `injury_id`. T70 und T71 ordnen die Tabelle ausdrücklich als „bleibt bei der Praxis“ ein.

### 1.2 Änderungen an `exercises`
- `INSERT` auf Tabellenebene entziehen, Spalten-`INSERT` gewähren: `id, practice_id, name, description, default_sets, default_reps, default_duration_sec, default_weight_kg, pause_sec, materials, locations, short_instruction`.
- Trigger `t20_check_exercise` (`BEFORE INSERT OR UPDATE`): Name, Beschreibung oder Kurzanleitung nur aus Unicode-Leerraum (`app.is_blank_text`) → `23514 invalid_text`; Längen über den Grenzen aus F8 (**Name 100, Beschreibung 2000, Kurzanleitung 300**, in Codepunkten, nur bei geänderten Texten) → `23514 text_too_long`; Material höchstens 10 Einträge (`too_many_materials`), je höchstens 40 Zeichen und nicht leer (Brief, Entscheidung 9). Das Feld steht im DETAIL. SQLSTATE wie die vorhandenen `CHECK`s, damit T18 unverändert gilt. Privilegierte Sitzungen (Seed) sind nicht ausgenommen; der Seed-Test belegt, dass die Testdaten passen.
- Trigger `t40_touch_updated_at` (`BEFORE UPDATE`): `updated_at` = Serverzeit, aber mindestens eine Mikrosekunde über dem alten Wert (wächst auch bei stehender Uhr), Client-Wert überschrieben.
- **Konfliktschutz ohne neue Spalte:** Die App ändert mit `WHERE id = … AND updated_at = <geladener Wert>`. Der Wert wird als **Text** behalten, nicht als `DateTime` (im Web nur Millisekunden). 0 Zeilen → neu laden: Inhalt gleich der eigenen Eingabe = Erfolg nach verlorener Antwort, sonst Konflikthinweis.

### 1.3 `assign_exercise(p_exercise_id uuid, p_assignments jsonb) → void`
Je Element: `item_id` (Client-ID der neuen Position), `patient_id`, `phase_id`, `release`, `release_on`, `release_with_phase_id` und optional `sets`, `reps`, `duration_sec`, `weight_kg`, `pause_sec`. Zahlen: ganze Werte ≥ 1 bis 2147483647, `weight_kg` > 0 und ≤ 9999.99 (auf 2 Stellen gerundet).

1. Aufrufer ist Physio, sonst `42501 not_allowed`. Übung aus Katalog oder eigener Praxis, `FOR KEY SHARE` gesperrt, sonst `P0001 foreign_id`.
2. Form: Liste mit 1 bis 200 Einträgen, bekannte Schlüssel, IDs vorhanden, `item_id` und `patient_id` je eindeutig, sonst `22023 invalid_payload`.
3. Jeder Patient gehört zur Praxis, sonst `42501 not_allowed` ohne Hinweis, welcher.
4. **Sperren:** aktuelle Pläne aller Patienten in fester Reihenfolge (`ORDER BY plan_id`) `FOR UPDATE`. `save_plan` und `set_current_phase` sperren je genau einen Plan, `start_new_injury` hält Patient und dann einen Plan; `assign_exercise` sperrt keine Patientenzeile. Damit entsteht kein Kreis. Nach der Sperre wird der Zustand neu gelesen.
5. **Wiederholung (je Element):** Existiert eine `item_id` schon mit dieser Übung bei diesem Patienten (auch in einem inzwischen geschlossenen Plan), war der frühere Aufruf erfolgreich (alles oder nichts) → dieses Element ohne Wirkung (Annahme A3 der Migration; bei gemischter Liste wird nur das neue angelegt). Gehört eine `item_id` woanders hin → `foreign_id`. Die App erzeugt bei geänderten Eingaben neue IDs (wie L6/L7).
6. **Fehler je Patient (Abgleich mit dem Brief, UI-L8-26):** Alle fehlerhaften Patienten werden gesammelt, nichts wird geschrieben. Priorität je Patient: `plan_closed` (kein aktueller Plan, geschlossen oder nach der Sperre gewechselt) > `no_phase` (Plan ohne Phase, neu) > `foreign_id` > `invalid_release` > `invalid_value`. Die Meldung ist der Code des ersten fehlerhaften Patienten (SQLSTATE 22023 bei `invalid_*`, sonst P0001); das **DETAIL** ist ein JSON-Array `[{"patient_id": …, "code": …}]` über alle fehlerhaften Patienten. Ein fremder oder unbekannter Patient bleibt ein globales `42501 not_allowed` ohne Detail; der Grund „gehört nicht zu deiner Praxis“ ist je Patient daher nicht abrufbar, die App zeigt dafür einen allgemeinen Hinweis. „Datum in der Vergangenheit“ prüft der Server nicht. Im Einzelnen: `phase_id` und `release_with_phase_id` gehören zu diesem Plan, sonst `foreign_id`. Freischaltung wie `save_plan` (`active` ohne Felder, `prepared` mit genau einem), sonst `invalid_release`. Zahlen `null` oder > 0, sonst `invalid_value`.
7. Je Patient eine Position am Ende der Phase (`max(position) + 1`). Fehlt ein Wertschlüssel, gilt die Vorgabe der Übung; `null` heißt bewusst „ohne“. Je Plan `version + 1`, `updated_at`, `updated_by`.
8. Jeder Fehler bricht die Transaktion ab, nichts ist geändert (DB-T67). Jeder Patientenstatus zulässig (wie `save_plan`, T44).

**Zusammenspiel mit `save_plan`:** Kommt `assign_exercise` zuerst, scheitert ein offener Plan-Editor mit `conflict`; diesen Fall behandelt L6 schon. Kommt `save_plan` zuerst, hängt `assign_exercise` an den neuen Stand an oder meldet `foreign_id`, wenn die Phase gelöscht wurde. Es gibt bewusst keine erwartete Version als Parameter: Anhängen überschreibt nichts.

### 1.3a `replace_exercise_image(p_old_id uuid, p_new_id uuid, p_kind text DEFAULT NULL, p_position integer DEFAULT NULL, p_alt_text text DEFAULT NULL) → text` (Korrektur F2-9aK2, Option B)
**Datenvertrag für F2-9c1** (Migration 12, Abschnitt 5; Details und Fehlerliste auch in `supabase/tests/README.md`):
- **Wirkung:** löscht die Zeile `p_old_id` und trägt `p_new_id` (neue, vom Client erzeugte ID) in **einer Transaktion** in dieselbe Übung ein. Funktioniert bei 4 Bildern (Trigger `t10` zählt nach dem Löschen; die Grenze 4 gilt unverändert, ein 5. Bild bleibt unmöglich). Pfad der neuen Zeile setzt der Server: `<Praxis>/<Übung>/<neue ID>.jpg` (die App lädt die Datei vorher dorthin hoch).
- **Werte:** `p_kind`, `p_position`, `p_alt_text` = `NULL` übernimmt den Wert der alten Zeile; `p_alt_text = ''` löscht den Alt-Text; sonst gelten die Tabellenregeln (Art `start|end|other`, Position ≥ 0, Alt-Text nicht nur Leerraum, ≤ 200 Zeichen).
- **Rückgabe:** `text`, der `storage_path` der **alten** Zeile; die App löscht danach diese Datei per Storage-API.
- **Wiederholung (idempotent):** Ist die alte Zeile schon weg und existiert `p_new_id` in einer Übung der **eigenen Praxis** (und die alte ID nicht in einer anderen Übung der Praxis), endet der Aufruf mit Erfolg ohne Wirkung und gibt den alten Pfad erneut zurück (aus Praxis/Übung/alter ID berechnet). **Werte der Wiederholung (`p_kind`, `p_position`, `p_alt_text`) werden ignoriert**; die App gleicht sie danach selbst ab (4.4). Eine alte ID aus fremder Praxis oder dem Katalog zählt wie eine unbekannte: gleiche Antwort (Erfolg bei vorhandener eigener neuer Zeile, sonst `not_allowed`), kein Orakel über fremde Bild-IDs. Der Erfolgszweig belegt nur „neue Zeile in meiner Praxis da, alte Zeile nicht in derselben Übung“, nicht dass die alte je existierte oder wem sie gehörte; die eigene neue Zeile sieht der Physio ohnehin.
- **Fehler (Meldungstext = Code):** `42501 not_allowed` (Aufrufer kein Physio der Praxis; unbekannte, fremde oder Katalog-Zeile; weder alte noch neue Zeile in der eigenen Praxis; neue ID gehört einer anderen Übung oder fremden Praxis: alles gleich beantwortet, kein Orakel), `22023 invalid_payload` (NULL, gleiche IDs), `22023 invalid_value` (Art, negative Position), `23505 id_in_use` (neue ID ist ein anderes, bestehendes Bild derselben Übung), `23514 invalid_text`/`text_too_long` mit DETAIL `alt_text`. Reihenfolge: Aufrufer zuerst (Patient mit ungültigen Werten: 42501). Jeder Fehler rollt alles zurück.
- **Sperren:** Übungszeile `FOR NO KEY UPDATE` zuerst (wie Trigger `t10`), danach die alte Bildzeile; dadurch kein Deadlock mit parallelem Anlegen, Löschen oder Übungslöschen (Kaskade sperrt ebenfalls Übung vor Bild).
- **Rechte:** `SECURITY DEFINER`, `search_path = ''`, `REVOKE … FROM PUBLIC, anon`, `GRANT EXECUTE … TO authenticated`; nur Physio der Praxis der Übung (Katalog nicht, Patient und ungebundene Sitzung nicht).
- **PostgREST:** `supabase.rpc('replace_exercise_image', params: {'p_old_id': …, 'p_new_id': …, 'p_kind': …, 'p_position': …, 'p_alt_text': …})`; fehlende optionale Parameter weglassen oder `null` senden: beides übernimmt den Wert der alten Zeile. Ein geleerter Alt-Text muss als `''` (leerer String, nicht `null`) gesendet werden, sonst bleibt der alte Text.

### 1.4 Bucket und Policies auf `storage.objects`
- Bucket `exercise-images`: `public = false`, `file_size_limit` 5 MiB, `allowed_mime_types` nur `image/jpeg` bei F2 = ja (sonst JPEG, PNG, WebP). `INSERT … ON CONFLICT (id) DO UPDATE` setzt `public = false` und Limits bei jedem Lauf erneut.
- Pfad `<practice_id>/<exercise_id>/<image_id>.jpg` (kleingeschriebene UUIDs).

| Aktion | Wer | Bedingung |
|---|---|---|
| `INSERT` | Physio | Pfad passt vollständig auf das Muster, 1. Teil = eigene Praxis, Übung gehört dieser Praxis (nicht Katalog) |
| `SELECT` | Physio | 1. Teil = eigene Praxis (auch Waisen, sonst nicht löschbar) |
| `SELECT` | Patient | **Zeile in `exercise_images` mit genau diesem Pfad** und `app.patient_can_see_exercise(exercise_id)` |
| `DELETE` | Physio | 1. Teil = eigene Praxis |
| `UPDATE` | niemand | Bilder sind unveränderlich, Ersetzen = neue ID über `replace_exercise_image` (1.3a); kein Upsert |
| alles | `anon`, ungebundene Sitzung | nichts |

- **Enger als 6.11:** Der Patient braucht zusätzlich die Zeile. Ein halb gelöschtes oder nie eingetragenes Bild ist für ihn unsichtbar.
- **Weiter als 6.11:** `DELETE` verlangt nicht, dass die Übung noch existiert; sonst blieben Dateien gelöschter Übungen unlöschbar.
- Prüfung in zwei Definer-Funktionen `app.can_read_exercise_image(text)` und `app.can_write_exercise_image(text)`. Der Pfad wird erst nach dem Musterabgleich in UUIDs umgewandelt, damit ein kaputter Name „nein“ ergibt statt einer Ausnahme. Kein Datumsbezug (T80).
- Kein `ALTER TABLE storage.objects`: Die Tabelle gehört im echten Projekt nicht der Migrationsrolle; RLS ist dort schon an. Dass die Migrationsrolle dort Policies anlegen und den Bucket eintragen darf, bestätigt erst der Stack (X2-8).
- Kein Löschen von Dateien per SQL oder Trigger: Das entfernt nur die Zeile, nicht die Datei. Dateien löscht ausschließlich die Storage-API.

### 1.5 Löschen und Verbleib
- **„Alles löschen“ des Patienten:** Übungen und Bilder bleiben (Praxisdaten, 6.13). Der Zugriff endet mit der Bindung, lokal wird der Bild-Zwischenspeicher geleert (5). `delete_my_data` bleibt unverändert; der Patient lädt nie Dateien hoch, sein Auth-Konto besitzt also keine Objekte.
- **Bild entfernen** ist der Weg, wenn eine abgebildete Person widerspricht: Zeile löschen (sofort unsichtbar), dann Datei löschen.
- **Verletzungswechsel:** Übungen nur aus dem alten Plan und ihre Bilder sind für den Patienten nicht mehr lesbar (wie `exercises` heute, T68a).
- **Übung löschen:** `exercise_images` verschwindet mit; die Dateien muss die App vorher entfernen. Gilt nur, falls F3 „Löschen“ = ja.

### 1.6 DB-Tests
**Lokal mit `supabase/tests/run_local_pg.sh`:** `shim/supabase_roles.sql` bekommt eine Nachbildung von `storage` (Rolle `supabase_storage_admin`, `buckets`, `objects`, RLS, die weiten Standardrechte). Der Hauptplan hielt Storage-Policies lokal für nicht prüfbar. Ein Wegwerf-Prototyp (Kopie außerhalb des Repositorys) widerlegt das für die Policy-Logik: Migration zweimal ohne Schema-Unterschied, neun Prüfungen grün (eigene und fremde Praxis, Katalog, kaputter Pfad, Patient mit und ohne Zeile, Schreibversuch, Löschen durch fremde Praxis). **Nicht** nachgebildet sind Storage-API, Rechte der echten Migrationsrolle, Größen- und Typgrenzen, Caching.

| ID | Name | Aussage |
|---|---|---|
| DB-T67 | `assign_exercise_all_or_nothing` | gültig → Position je Patient am Phasenende, Version +1, Vorgaben gegen `null`; je ein ungültiger Eintrag (fremde Praxis, fremde Phase, geschlossener Plan, Phase aus anderem Plan, Freischaltung unvollständig, doppelter Patient, Wert 0) → nichts geändert, auch bei den gültigen |
| DB-T68b **neu** | `storage_policies_local` | Matrix aus 1.4 gegen die Nachbildung: beide Praxen, Patient (aktiv, vorbereitet, nicht im Plan, alter Plan), ungebunden, `anon`; kaputte Pfade; Objekt ohne Zeile; kein Zugriff auf andere Buckets; Bucket `public = false` mit Grenzen |
| DB-T69 | `exercise_images_rows` | Sichtbarkeit wie `exercises`; Pfad und Ersteller serverseitig, gelieferter Pfad abgelehnt; fremde und Katalog-Übung `42501`; Grenze; `UPDATE` nur `kind`/`position`; Kaskade |
| DB-T96 **neu** | `assign_exercise_retry` | gleiche IDs erneut → keine zweite Position, keine Versionserhöhung, auch nach Verschieben oder Verletzungswechsel; `item_id` anderswo → `foreign_id` |
| race/T97 **neu** | `assign_vs_save_plan` | beide Reihenfolgen gegen `save_plan` und `start_new_injury`; zwei Zuweisungen mit denselben Patienten in umgekehrter Listenreihenfolge ohne Deadlock; zwei Positionen nie mit gleicher Nummer durch Parallelität |
| DB-T99 **neu** | `replace_exercise_image` | Tausch bei < 4 und bei 4 Bildern (Grenze bleibt), Übernahme/Überschreiben von `kind`, `position`, `alt_text`, Rückgabe des alten Pfads, Wiederholung idempotent, fremde Praxis/Katalog/Patient/ungebunden/`anon`, kein Orakel, Fehlercodes, alles oder nichts |
| race/T99b **neu** | `replace_vs_insert` | Tausch gegen Anlegen eines 5. Bildes (nie 5/3/0), zwei Tausche, Doppeltausch desselben Bildes, Sperrreihenfolge |
| DB-T98 **neu** | `exercise_write_rules` | `is_example`, `created_at` nicht setzbar; Unicode-Leerraum, Längen; `updated_at` serverseitig; Änderung mit altem Wert trifft 0 Zeilen |

Erweitert: T01 (Rechte-Inventar), T03 bis T06, T08, T16, T19 (`assign_exercise`), T36 bis T38, T66, T68a, T70, T71, T74, T80 (Policies aus `storage`, neue Hilfsfunktionen), T81, `_helpers.sql` (Praxisübung mit Bild), `README.md`, MIG-IDEM; dazu der vorhandene Seed-Test.

**Nur gegen den Stack (`supabase/tests/stack/`, nach X2-8), Skript wird in F2-9a geschrieben, aber nicht ausgeführt:** DB-T68 `storage_exercise_images` über die echte API mit echten Sitzungen: hochladen, herunterladen, auflisten, löschen je Rolle; öffentliche URL antwortet nicht; falscher Typ und Übergröße abgelehnt; signierte URL für fremde Dateien nicht erzeugbar; Datei nach `remove` wirklich weg; Migration als echte Migrationsrolle. **Bis dahin gelten Storage-Rechte als lokal belegt, aber nicht am echten System bestätigt**; der Bucket geht nicht live, bevor T68 grün ist (F7).

**Sicherheitsreview F2-9aR vor App-Code:** Pfadprüfung, Zeile als Bedingung für Patienten, Sperrreihenfolge und Wiederholung in `assign_exercise`, Fehlerantworten ohne Orakel, entzogene Rechte, Rechte-Inventar.

## 2. Logik, Backend, Zustand F2-9b1 und F2-9b2
**F2-9b1 reine Logik (`lib/logic/`, ohne Flutter; Namen als Vorschlag):**
- `exercise_form.dart`: Entwurf und Prüfung (Pflicht Name und Beschreibung, jede Meldung nennt ihr Feld; Zahlen wie `plan_validation.dart`; Material ohne Leerwerte und Dubletten), Payload, Vergleich „ungespeichert“ und „gleicher Inhalt“.
- `exercise_assignment.dart`: Auswahl Patient und Phase, „Damit anfangen“, Prüfung, Payload mit stabilen `item_id`s. Voreinstellung: ja, Phase = aktuelle Phase des Patienten.
- `exercise_list.dart`: Katalog und Praxis trennen, sortieren, suchen `[Brief 8]`.
- `exercise_image.dart`: Bildangabe, Auswahl des Hauptbildes (erstes `start`, sonst kleinste Position), Erkennung des Formats an den ersten Bytes, Größen- und Pixelgrenzen.

**Folge von „Damit anfangen“, die der Brief sichtbar machen muss:** „Ja“ heißt aktiv **in der gewählten Phase**. Liegt sie nach der aktuellen Phase des Patienten, erscheint die Übung heute trotzdem nicht (Regel `isReleased`, 6.7).

**F2-9b2 Backend, Zustand, Fake:**
- `PhysioBackend` ergänzt: `loadExercises`, `loadExercise`, `createExercise`, `updateExercise` (mit geladenem `updated_at`), `loadAssignTargets` (Patienten mit aktuellem Plan und Phasen, dazu ob die Übung schon im Plan steht), `assignExercise`, `uploadExerciseImage`, `addExerciseImage`, `updateExerciseImage`, `removeExerciseImage`, `replaceExerciseImage(oldId, newId, …) → alter Pfad` (ruft `replace_exercise_image`, 1.3a; löscht die alte Datei nicht selbst), `loadExerciseImageBytes`. `loadExercises` fragt die Gesamtzahl mit ab und lädt bei Bedarf seitenweise nach, nie still gekürzt.
- Übung anlegen ist ein direktes `INSERT` mit Client-ID; `23505` nach verlorener Antwort: nachlesen, bei gleichem Inhalt Erfolg. Bild anlegen ebenso (`23505` = Zeile mit dieser ID schon da: nachlesen, Werte abgleichen, 4.4). **Ausnahme:** `replaceExerciseImage` kennt kein „23505 = Wiederholung“: die Wiederholung antwortet dort mit Erfolg; `23505 id_in_use` heißt „neue ID gehört einem anderen Bild“ und ist ein Fehler (neue ID erzeugen, neu hochladen; die neue Datei dabei **nicht** löschen, solange die Lage nicht geklärt ist, 4.4).
- `ExerciseEditController`: Laden, Bearbeiten, Speichern in Schritten (3.2), Konflikt, verspätete Antworten, Abmelden (`discard`), Doppeltipp gesperrt, `PhysioUnsavedGuard` umfasst auch gewählte, noch nicht hochgeladene Bilder.
- `PhysioErrorKind`: `image_limit`, `23503` „wird in Plänen verwendet“ (falls F3), Storage-Fehler (zu groß, falscher Typ, nicht erlaubt, Netz). `storage_client` meldet eigene Ausnahmen; `supabase_errors.dart` bildet sie auf `BackendFailure` ab, ohne Pfad im Text.
- `PhysioFakeBackend` und `FakePatientBackend`: Übungen, Bilder als kleine erzeugte Testgrafiken (keine Fotos), einstellbare Fehler und Verzögerungen je Schritt.

## 3. Oberfläche Baukasten F2-9b3 (Vorgabe: Brief-Ergänzung 8)
### 3.1 Liste und Formular
- **Ziel „Übungen“** ersetzt den Platzhalter: Katalog und Praxis unterscheidbar, Beispiele gekennzeichnet. Zustände: Laden, Fehler mit „Nochmal versuchen“, keine Praxisübungen, kein Suchtreffer.
- **Katalogübung:** nur lesen, kein Bearbeiten, keine Bilder. Zuweisen geht wie bisher über den Plan-Editor.
- **Baukasten** als eigene Route (`/exercises/new`, `/exercises/<id>`): Name und Beschreibung zuerst, danach Sätze, Wiederholungen, Dauer je Satz, Gewicht, Pause, Material, Ort, Kurzanleitung (B-27), Bilder, Zuweisung. Am Rechner Vorschau der Patientenansicht (UI-V3-78).
- **Bearbeiten wirkt sofort für alle Patienten**, die die Übung im Plan haben (Name, Text, Bilder; nicht der Umfang im Plan). Der Hinweis dazu steht im Formular `[Brief 8]`.
- **Vorschau:** `ExerciseCard` bekommt Mannys Aussehen als Wert statt über `AppScope`, der Aufrufer in der Patienten-App reicht es durch. Kein sichtbarer Unterschied, bestehende Goldens müssen byte-gleich bleiben. Regel 24 bis 26 wird nicht gelockert.

### 3.2 Ablauf „Speichern“
1. Übung anlegen oder ändern. 2. Zuweisungen in **einem** Aufruf. 3. Bilder nacheinander: **Neu:** Datei hochladen, dann Zeile eintragen. **Ersetzen:** neue Datei hochladen, dann `replaceExerciseImage` (ein Aufruf, atomar), dann die vom Aufruf gelieferte alte Datei löschen (4.4). **Entfernen:** Zeile löschen, dann Datei.

Die Zuweisung kommt vor den Bildern, weil sie nur die Übung braucht und Bilder am ehesten scheitern. Jeder Schritt meldet sein Ergebnis einzeln:

| Lage | Verhalten |
|---|---|
| Übung scheitert | nichts gespeichert, Eingaben bleiben |
| Zuweisung scheitert | Übung ist gespeichert; Patienten und Phasen neu laden, ungültige Einträge markieren, erneut zuweisen |
| Bild scheitert | Übung und Zuweisung stehen; je Bild „Nochmal versuchen“ oder „Entfernen“ |
| „Nochmal versuchen“ | wiederholt nur Offenes, mit denselben IDs |
| Seite verlassen während des Uploads | Rückfrage; laufender Upload wird verworfen. Die Datei wird nur entfernt, wenn **eindeutig** keine Zeile entstanden sein kann (Upload selbst eindeutig fehlgeschlagen, noch kein Zeilen-Aufruf abgesetzt); sonst bleibt sie liegen (Aufräumen, 4.4) |
| Sitzung abgelaufen, Abmelden | wie L6: Entwurf bleibt bis zur Neuanmeldung desselben Kontos im Speicher, sonst verworfen |

## 4. Bilder hochladen F2-9c1
### 4.1 Paketwahl
Stand pub.dev 2026-12-22:

| Paket | Herausgeber, Lizenz | Letzte Version | Bewertung |
|---|---|---|---|
| **`file_selector` 1.1.0 (Empfehlung)** | flutter.dev, BSD-3 | 2025-11-21 (Web-Teil 2026-06-01) | alle sechs Plattformen, genaue Typliste möglich; `cross_file` ist über `share_plus` schon im Projekt |
| `file_picker` 13.6.3 (Kandidat im Hauptplan) | Einzelpflege, MIT | 2026-12-13 | gepflegt und verbreitet, aber größerer Funktionsumfang als nötig, sechs Unterpakete und dichte Versionsfolge (13.6.0 bis 13.6.3 in fünf Tagen) |
| `image_picker` 1.2.4 | flutter.dev, BSD-3/Apache-2.0 | 2026-10-06 | besser für native Fotomediathek; im Web weniger genaue Typwahl |

Der Physio-Bereich läuft im Browser am Handy und Rechner; dort reicht die Dateiauswahl, die am Handy auch Mediathek und Kamera anbietet (auf echten Geräten zu prüfen, X2-9). Wird der Physio-Bereich später eine native iOS-App, ist `image_picker` neu zu bewerten. Zugriff nur hinter einer kleinen Schnittstelle, damit Tests ohne Paket laufen und ein Wechsel eine Datei betrifft.

### 4.2 Aufbereitung vor dem Upload (F2, Empfehlung: ja)
1. Format an den Bytes prüfen (JPEG, PNG, WebP), nicht an Endung oder gemeldetem Typ. Eingangsgrenze 20 MB und 50 Megapixel **[Vorschlag, F8]**, geprüft vor dem Dekodieren.
2. Mit `dart:ui` verkleinert dekodieren (längste Kante höchstens 1600 px), auf Weiß legen, als JPEG neu kodieren. Zusätzliches Paket `image` (MIT, reines Dart, 4.13.1), weil Flutter selbst kein JPEG schreibt.
3. Ergebnis hochladen mit `contentType: image/jpeg`, `upsert: false`.

**Gründe:** Handyfotos tragen Standort und Gerät in den EXIF-Daten und liegen oft über 5 MB. Neu kodieren entfernt die Metadaten und macht die Grenze unauffällig. O-38b stand bisher auf „nein im Prototyp“. Metadaten nur herauszuschneiden genügt nicht, weil dann die Drehung verloren ginge.
**Zu belegen in F2-9c1:** Drehung aus EXIF bleibt in Browser und VM richtig (Testdateien mit allen acht Ausrichtungen), das Ergebnis enthält keine EXIF-, GPS- oder Textblöcke, die Dauer auf einem Handy ist erträglich. Letzteres ist nicht gemessen; im Web läuft das Kodieren auf dem Hauptfaden.
**HEIC** wird abgelehnt mit klarer Meldung; ob Safari vor der Übergabe umwandelt, ist am Gerät zu prüfen.

### 4.3 Client- und Serverprüfung
| Prüfung | App | Server |
|---|---|---|
| Größe | vor und nach der Aufbereitung | Bucket-Grenze |
| Typ | erste Bytes | nur der **gemeldete** Inhaltstyp, nicht der Inhalt |
| Metadaten entfernt | ja | **nein**; ein direkter API-Aufruf eines Physios umgeht es |
| Anzahl | ja | Trigger |

Eine inhaltliche Serverprüfung bräuchte eine Edge Function und ist in Ausschnitt 2 ausgeschlossen (B-1). Das Restrisiko beschränkt sich auf angemeldete Physios der eigenen Praxis; die App öffnet Dateien nur als Bild und fällt bei Fehlern auf die Illustration zurück.

### 4.4 Waisen, Löschen, Ersetzen
- **„Eindeutig gescheitert“ (gilt für alle Schritte unten):** nur eine **Datenbankantwort mit SQLSTATE und Meldungscode aus 1.3a** (z. B. `42501 not_allowed`, `22023 invalid_value`, `23514 text_too_long`) ist eindeutig. Alles andere ist **unklar**: Zeitüberschreitung, Netzfehler, jeder 5xx (auch Gateway-Fehler 502/504, hinter denen der Aufruf gebucht sein kann), nicht lesbare Antwort. Bei „unklar“ bleibt die Datei liegen und die App wiederholt mit **denselben IDs**; gelöscht wird erst nach einer eindeutigen Antwort.
- **Hochladen:** Datei zuerst, dann Zeile. Scheitert die Zeile **eindeutig**, löscht die App die Datei; bei „unklar“ wiederholt sie das `INSERT` mit derselben ID. `23505` auf die ID = Zeile schon da (Antwort verloren): Zeile nachlesen und **Werte abgleichen**; weicht etwas ab (z. B. Alt-Text inzwischen geändert), `UPDATE` auf die Zeile. Scheitert das Löschen der Datei, bleibt eine Datei ohne Zeile: für Patienten unsichtbar, für die Praxis löschbar.
- **Entfernen:** Zeile zuerst, dann Datei. Meldet das `DELETE` 0 Zeilen (ein Kollege war schneller), lädt die App die Übung neu, statt einen Fehler zu zeigen.
- **Ersetzen (jede Bildanzahl, Entscheidung Nutzer 2026-12-23: Option B, atomarer Server-Tausch):** ① neue Datei mit neuer, vom Client erzeugter ID nach `<Praxis>/<Übung>/<neue ID>.jpg` hochladen (bis ② eine Waise; Storage kennt die Grenze nicht), ② `public.replace_exercise_image(alte ID, neue ID, …)` aufrufen (Vertrag 1.3a: alte Zeile weg, neue Zeile da, in einer Transaktion, auch bei 4 Bildern; liefert den Pfad der alten Datei), ③ die alte Datei mit diesem Pfad per Storage-API löschen. Kein „Ersetzen = Anlegen, dann Entfernen“ mehr, kein Zeitpunkt ohne Bild, kein Rückweg über Wiedereintragen nötig (Option A entfällt).
  - **Fehler bei ①:** nichts geändert, altes Bild bleibt; eine halb hochgeladene Datei gibt es nicht (Upload ist alles oder nichts), sonst Waise (Aufräumen).
  - **Fehler bei ②:** nichts geändert (alles oder nichts), das alte Bild bleibt sichtbar; die App löscht die neue Datei **bei eindeutigem Fehler** (scheitert das, bleibt sie eine Waise: für Patienten unsichtbar, für die Praxis löschbar, vom Aufräumen nach 24 Stunden erfasst). Ausgang unbekannt („unklar“ nach der Definition oben: Zeitüberschreitung, Netzfehler, 5xx einschließlich 502/504): die App wiederholt ② mit **denselben IDs**; war der Tausch schon erfolgt, antwortet die Funktion mit Erfolg ohne Wirkung und gibt den alten Pfad erneut zurück (idempotent), sonst führt sie ihn aus. Die neue Datei wird nur gelöscht, wenn ② **eindeutig** gescheitert ist (Datenbankantwort mit Fehlercode aus 1.3a). **Folgeschritt nach einer Wiederholung:** Der Server ignoriert die Werte der Wiederholung (1.3a). Hat der Nutzer sie inzwischen geändert (z. B. `p_alt_text`) oder gelten die ursprünglichen Werte nicht mehr, liest die App nach dem Erfolg die neue Zeile und gleicht kind, position und Alt-Text mit den gewollten Werten ab; bei Abweichung `UPDATE` auf die neue Zeile (wie nach `23505` beim Anlegen). Das gilt auch, wenn der erste Versuch gebucht war und die Antwort verloren ging.
  - **Fehlercodes bei ②:** `not_allowed` (Bild inzwischen entfernt, ein Kollege hat es zuerst getauscht, oder fremd: „Bild nicht mehr da“, Liste neu laden, neue Datei löschen), `image_limit` tritt hier nicht auf, `id_in_use` = SQLSTATE `23505` (neue ID gehört einem anderen Bild: **kein** „Wiederholung = Erfolg“; App erzeugt eine neue ID und lädt neu hoch, die bisherige neue Datei bleibt liegen und wird nicht gelöscht, solange nicht geklärt ist, ob die ID einem fremden Bild gehört; bei UUIDs praktisch unerreichbar), `invalid_text`/`text_too_long` (Alt-Text).
  - **Fehler bei ③:** der Tausch gilt (Patient sieht das neue Bild); die alte Datei bleibt als Waise, die App meldet Erfolg und räumt später auf (24-Stunden-Frist, 4.4 Aufräumen). Kein Fehler für den Nutzer.
  - **Gleichzeitigkeit:** Zwei Tausche derselben Übung laufen nacheinander (Sperre der Übungszeile); tauschen zwei Kollegen dasselbe Bild, gewinnt der erste, der zweite erhält `not_allowed`. Ein Kollege, der gleichzeitig ein weiteres Bild anlegt, scheitert bei 4 Bildern an `image_limit` (nie 5, nie 3 oder 0 Bilder; DB-T99b).
  - **Aufräumen bleibt konsistent:** Waisen aus ① bis ③ sind Dateien ohne Zeile; die 24-Stunden-Frist schützt laufende Uploads, auch den von ① (neue Datei ohne Zeile bis ② abgeschlossen ist).
- **Aufräumen:** Beim Öffnen einer Übung vergleicht die App den Ordner dieser Übung mit den Zeilen und entfernt Dateien ohne Zeile, die älter als 24 Stunden sind. Die Frist schützt laufende Uploads von Kollegen. Dateien gelöschter Übungen findet nur die dokumentierte Prüfabfrage (README), kein Automatismus.
- **Kein Schreiben** über Upsert: gleicher Pfad zweimal → „schon vorhanden“, die App behandelt das bei gleicher ID als Wiederholung und trägt die Zeile ein.

## 5. Anzeige beim Patienten F2-9c2
- **Daten:** `Exercise.images` als optionales Feld, geladen aus `exercise_images` zusammen mit den Übungen. Ein alter Zwischenspeicher ohne Feld bleibt lesbar (keine Bilder). Lehnt der Server nur die Bildabfrage ab (App vor Migration ausgerollt), lädt der Plan ohne Bilder statt insgesamt zu scheitern.
- **Abruf:** `download` mit der Sitzung, keine signierten oder öffentlichen URLs. Eine signierte URL gälte bis zum Ablauf für jeden, der sie kennt, auch nach Entzug des Zugangs. Beim Upload `cacheControl: '0'`, damit der Browser private Bilder nicht ohne erneute Prüfung ausliefert; Wirkung am Stack prüfen.
- **Zwischenspeicher:** nur im Arbeitsspeicher, nach Bild-ID, begrenzt (Vorschlag 24 Bilder), dekodiert in Anzeigegröße. Als `DataEraser` registriert und bei Bindungswechsel und Abmelden geleert. Kein Speichern auf dem Gerät (O-35); in Kauf genommen: Offline nach Neustart gibt es keine Bilder, sondern die Illustration.
- **Session:** Beim Start werden die Hauptbilder der heutigen Übungen im Hintergrund vorgeladen, damit ein Verbindungsabbruch im Training nicht stört. Der Start wartet nie darauf.
- **Orte:** Liste (Kachel 48 dp in `ExerciseRow`), Detail (alle Bilder, Start und Ende benannt), Session (vorhandene Fläche mit ihren drei Höhen).
- **Zustände:** kein Bild, lädt, Fehler, offline, kaputte Datei → immer neutrale Illustration, nie leere Fläche, keine Fehlermeldung, kein Layoutsprung. Nach Rückkehr der Verbindung neuer Versuch beim nächsten Öffnen.
- **Screenreader:** Bilder im Detail tragen „Startposition/Endposition von <Übung>“; in Liste und Session bleiben sie dekorativ.
- **Detail vervollständigen (F4):** Beschreibung, Material, Ort und Belastungshinweis im Übungsdetail des Backend-Modus.
- **Demo-Modus** bleibt unverändert, ohne Bilder und ohne neue Kachel.

## 6. Akzeptanzkriterien
- **L8-A1 Liste:** Katalog und Praxisübungen erscheinen getrennt erkennbar, Beispiele gekennzeichnet; Katalog hat keine Bearbeitung; eine neue Übung sieht jeder Physio der Praxis nach dem nächsten Laden, eine fremde Praxis nie.
- **L8-A2 Pflichtfelder:** Ohne Name oder Beschreibung (auch nur Unicode-Leerraum) wird nichts gesendet; die Meldung nennt jedes fehlende Feld, der Fokus springt zum ersten.
- **L8-A3 Felder:** Sätze, Wiederholungen, Dauer, Gewicht, Pause, Material, Ort, Kurzanleitung werden gespeichert und wieder angezeigt; ungültige Zahlen nennen das Feld.
- **L8-A4 Zuweisung:** Ein Speichern weist mehreren Patienten zu; bei jedem steht die Übung am Ende der gewählten Phase, Plan-Version +1; ein ungültiger Eintrag ändert bei keinem Patienten etwas.
- **L8-A5 „Damit anfangen“:** ja → `active`, beim Patienten in der aktuellen Phase nach dem nächsten Laden in Heute; nein verlangt Datum oder Phase und bleibt bis dahin außerhalb von Heute.
- **L8-A6 Wiederholung:** „Nochmal versuchen“ nach Zeitüberschreitung in jedem Schritt erzeugt keine zweite Übung, Position oder Bildzeile.
- **L8-A7 Konflikt:** Offener Plan-Editor meldet nach einer Zuweisung den Konflikt und überschreibt sie nicht; gleichzeitiges Bearbeiten einer Übung überschreibt nichts still.
- **L8-A8 Bild hochladen:** JPEG, PNG und WebP werden angenommen; falsches Format, zu große und unlesbare Dateien haben eigene Meldungen vor dem Upload; Fortschritt, Fehler und Wiederholung je Bild; Speichern gelingt auch, wenn ein Bild scheitert.
- **L8-A9 Metadaten (bei F2 = ja):** Die hochgeladene Datei enthält keine EXIF-, GPS- oder Textblöcke, die Ausrichtung stimmt.
- **L8-A10 Entfernen und Ersetzen:** Das Bild ist nach dem Entfernen für Patienten nicht mehr abrufbar (der Patient sieht bis zum nächsten Laden der Übung die Illustration, nicht ein Fehlerbild); beim Ersetzen (auch bei 4 Bildern) gibt es keinen Zeitpunkt ohne Bild und nie mehr als 4; eine Wiederholung nach Zeitüberschreitung erzeugt kein zweites Bild; scheitert der Tausch, bleibt das alte Bild unverändert (Server alles oder nichts, DB-T99/T99b).
- **L8-A11 Bild beim Patienten:** Ein hochgeladenes Bild erscheint in Liste, Detail und Session; ohne Bild, offline und bei Fehlern erscheint die Illustration, nie eine leere Fläche.
- **L8-A12 Zugriff:** Patient liest nur Bilder von Übungen seines aktuellen Plans; fremde Praxis, `anon` und ungebundene Sitzung nichts; niemand außer Physios der Praxis schreibt (lokal T68b, am Stack T68).
- **L8-A13 „Alles löschen“:** Der Bildspeicher der App ist leer, Bilder und Übungen der Praxis bestehen weiter.
- **L8-A14 Datenbank:** alle Tests aus 1.6 lokal grün, Rechte-Inventar und Idempotenz eingeschlossen.
- **L8-A15 Rennen und Sitzung:** verspätete Antworten, Doppeltipp, Abmelden und Sitzungsablauf beim Speichern oder Hochladen erzeugen keine falsche Anzeige, keinen Doppeleintrag und keinen stillen Verlust.
- **L8-A16 Datenschutz:** keine Dateinamen, Pfade, Bilddaten oder Patientennamen in Logs, Fehlertexten, `toString` oder Browserspeicher.
- **L8-A17 Detail (bei F4 = ja):** Beschreibung, Material, Ort und Belastungshinweis stehen im Übungsdetail; fehlende Angaben erzeugen keine leeren Zeilen.
- **L8-A18 Zugänglichkeit und Layout:** Matrix grün bei 390×844, 320×568, 1024×768, 1280×800, Schrift 200 %, Hoher Kontrast, Dunkel; Upload-Status wird angesagt; alles ohne Ziehen und ohne Hover bedienbar.
- **L8-A19 Bestand:** Plan-Editor, Session und Demo-Modus arbeiten unverändert; geänderte Goldens werden einzeln benannt und vom Nutzer freigegeben.
- **L8-A20 Brief:** UI-V3-78 und alle UI-Kriterien aus E-V3-12 erfüllt oder als Abweichung freigegeben.

## 7. Pakete (nacheinander, nur ein Schreiber je Bereich)
| Paket | Ergebnis | Abhängigkeit | Agent, Modell | Verifikation |
|---|---|---|---|---|
| **F2-D8** | Brief-Ergänzung 8 (E-V3-12) | – (läuft) | `ui-designer` | Nutzerfreigabe |
| **F2-9a** | Migration 12, Storage-Nachbildung, DB-Tests, Stack-Skript (Abschnitt 1) | Planfreigabe, F2 | `flutter-developer`, **sonnet**; opus bei Scheitern von race/T97 | `run_local_pg.sh` vollständig |
| **F2-9aR** | Sicherheitsreview, Befunde als F2-9aK | F2-9a | `reviewer`, **opus** | keine offenen BLOCKER/MAJOR |
| **F2-9b1** | reine Logik | Planfreigabe; ∥ F2-9a | `flutter-developer`, **sonnet** | Standard-Prüfung |
| **F2-9b2** | Backend, Controller, Fake (Übung, Zuweisung) | F2-9aR, F2-9b1 | `flutter-developer`, **sonnet** | Standard-Prüfung, verzögerte Antworten |
| **F2-9b3** | Liste, Baukasten, Zuweisung, Vorschau (ohne Bilder) | F2-9b2, F2-D8 freigegeben | `flutter-developer`, **sonnet** | Widget-Tests, Standard-Prüfung |
| **F2-9c1** | Bildauswahl, Aufbereitung, Upload, Entfernen, Ersetzen | F2-9b3, F2, F6 | `flutter-developer`, **sonnet**; opus, falls die Drehung im Browser scheitert | Unit-Tests mit Testdateien, Web-Build |
| **F2-9c2** | Bilder beim Patienten, Detail (F4) | F2-9c1, F2-D8 | `flutter-developer`, **sonnet** | Widget-Tests, Standard-Prüfung |
| **F2-9d** | Szenarien, Goldens, Matrix, Browser-Skripte | F2-9c2 | `flutter-developer`, **sonnet** | Goldens, Matrix beider Bereiche, `physio_checks`, `nav_checks`, `web_checks`, `main_smoke` |
| **F2-L8R** | Review ∥ Design-Abnahme | F2-9d | `reviewer` **opus** ∥ `ui-designer` **sonnet** | Befundliste |

Gegenüber dem Hauptplan sind F2-9b und F2-9c geteilt, F2-9d kommt für die Prüfläufe hinzu (Schnitt wie L7). Parallel laufen nur F2-D8, F2-9a (`supabase/`) und F2-9b1 (`app/`).
Schwerpunkte F2-L8R: Zugriff auf Bilder, Teilfehler beim Speichern, Wiederholungen, Metadaten, Rückfall auf die Illustration, Konflikt mit dem Plan-Editor, byte-gleiche Bestandsbilder.

## 8. Betroffene Dateien
**Neu:** Migration 12; DB-Tests aus 1.6; `supabase/tests/stack/`; `lib/logic/` (Abschnitt 2); `lib/physio/exercises/`; Controller unter `lib/physio/state/`; `lib/backend/supabase_image_repository.dart`; Bild-Zwischenspeicher unter `lib/data/`; ein Bildbaustein unter `lib/ui/components/`; `lib/dev/scenarios_physio_exercises.dart`; Tests.
**Geändert:** `shim/supabase_roles.sql`, vorhandene DB-Tests, `README.md`; `pubspec.yaml`, `pubspec.lock`; `framework.dart`, `patient_backend.dart`, `supabase_patient_backend.dart`, `row_mapping.dart`, `physio_backend.dart`, `supabase_physio_backend.dart`, `physio_row_mapping.dart`, `supabase_errors.dart`, `physio_error_kind.dart`; `placeholder_pages.dart`, `physio_routes.dart`, `physio_shell.dart`; `exercise_row.dart`, `exercise_card.dart`, `exercise_detail_sheet.dart`, `exercise_view.dart`, `today_data.dart`, `main.dart`; beide Textdateien; beide Fakes; `scenarios.json`, Browser-Skripte; `code_rules.dart` nur additiv (Storage nur in `lib/backend`).
**Goldens:** `ph-*`-Bilder des Übungen-Platzhalters entfallen oder ändern sich. Ob Heute-Bilder der Patienten-App sich ändern, hängt an F5. Umfang nicht gemessen, belegt nach F2-9d.

## 9. Verifikation
Im Verzeichnis `app/` nach jedem App-Paket:
```
export PATH=/opt/flutter/bin:$PATH
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --exclude-tags golden,matrix
```
Nach F2-9a und Korrekturen `supabase/tests/run_local_pg.sh` vollständig und der Seed-Lauf `supabase/tests/seed/run_seed_local_pg.sh`. Nach F2-9c1 beide Web-Builds und ein Browserlauf der Bildaufbereitung. Nach F2-9d zusätzlich `flutter test --tags golden`, `flutter test --tags matrix` und die Browser-Skripte.

**Ohne echtes Backend unverifiziert:** Storage-API (Rechte, Größe, Typ, Löschen, Caching, Fehlerform), Migration 12 als echte Migrationsrolle, Rückgabe der neuen RPC. **Ohne Gerät unverifiziert:** Dateiauswahl, HEIC und Kodierdauer auf iPhone und Android, Screenreader.

## 10. Externe Schritte (nur benannt, einzeln zur Freigabe)
| Nr. | Schritt | Zweck | Risiko | wann |
|---|---|---|---|---|
| X2-8 | Supabase-CLI installieren, Docker-Daemon starten, `supabase start` (lokal) | DB-T68, echte Migrationsrolle | Installation in der Umgebung | empfohlen vor F2-L8R, spätestens L9 |
| X2-3 (L8) | `supabase link --project-ref <ref>`, `supabase db push` mit Migration 12 (und den offenen 08 bis 11) | Schema und Bucket live | Rechtefehler auf `storage`; entzieht `INSERT` auf Tabellenebene | nach F2-9aR und T68 |
| X2-12 | in der Konsole prüfen: Bucket `exercise-images` nicht öffentlich, Grenzen gesetzt, vier Zugriffe von Hand | Übungsbilder | Fehlkonfiguration macht Bilder öffentlich | direkt nach X2-3 |
| X2-9 (erweitert) | Bildauswahl und Upload auf iPhone und Android im Browser | HEIC, Kamera, Dauer | keiner | vor Live-Betrieb L8 |

Reihenfolge: Migration vor beiden Apps; die Patienten-App verträgt auch die umgekehrte Reihenfolge (5). **Vom Nutzer einzutragende Werte:** keine neuen.

## 11. Risiken
1. **Zugriff auf Bilder (hoch):** Eine zu weite Policy oder ein öffentlicher Bucket legt Fotos offen. Gegenmaßnahme: Zeile und Pfad serverseitig, T68b lokal, T68 am Stack, X2-12, Review opus. Rest: Bis T68 läuft, ist das echte Verhalten unbestätigt.
2. **Personen und Standort auf Fotos (hoch, R2-19):** Neu kodieren entfernt Metadaten, nicht den Bildinhalt. Bis zum Datenschutz-Konzept (X2-10) nur Testbilder; Hinweis im Formular `[Brief 8]`.
3. **Teilfehler beim Speichern (mittel):** drei Schritte ohne gemeinsame Transaktion. Gegenmaßnahme: feste Reihenfolge, feste IDs, Status je Schritt, L8-A6.
4. **Bildaufbereitung im Browser (mittel):** Drehung und Dauer sind nicht belegt. Gegenmaßnahme: früher Versuch als erster Schritt von F2-9c1; Ausweg ist die Umwandlung über die Zeichenfläche des Browsers.
5. **Änderung einer Übung trifft laufende Pläne (mittel):** gewollt, aber sichtbar zu machen (3.1).
6. **Übrig bleibende Dateien (niedrig):** kosten Speicher, sind für Patienten unsichtbar; für Löschpflichten bleibt die Prüfabfrage nötig.
7. **Seed-Zurücksetzen (niedrig):** entfernt Übungen, nicht deren Dateien, und Testkonten mit eigenen Storage-Objekten lassen sich eventuell nicht löschen. Vor L9 im Seed ergänzen, erst am Stack prüfbar; der Seed legt in L8 keine Bilder an.
8. **Datenvolumen (niedrig):** ohne dauerhaften Zwischenspeicher werden Bilder nach jedem Neustart neu geladen; gemildert durch 1600 px.
9. **Brief und Datenvertrag laufen parallel (mittel):** Abgleich beim Brief-Eingang, möglichst vor Abschluss von F2-9a.

## 12. Entscheidungen und offene Fragen
### Freigabe-Entscheidungen (2026-12-22)
Plan und Brief E-V3-12 sind mit den Empfehlungen aus beiden Dokumenten freigegeben: Beschreibung, Material und Ort im Patienten-Detail (F4); Katalog nur lesen, „Kopie anlegen“ als normale Neuanlage ohne `is_example`; `file_selector` (F6); Bearbeiten ja, Löschen nicht in L8 (F3); Vorschau ohne Manny. Bei Abweichungen zwischen Plan und Brief gilt der Brief: **4 Bilder, Texte 100/2000/300**. Zusätzlich: optionaler Alt-Text je Bild (Spalte `alt_text`, Migration 12); Bilder werden vor dem Upload verkleinert und als JPEG neu kodiert (Paket `image`), der Bucket erlaubt deshalb nur `image/jpeg` bei 5 MiB (F2). F1 und F2 sind damit beantwortet; F3 bis F9 gelten wie unten entschieden bzw. angenommen.

**Ersetzen: Option B, Nutzer 2026-12-23.** Bildtausch bei vollem Bildsatz (4 Bilder) läuft als atomarer Server-Tausch `replace_exercise_image` (1.3a, Migration 12 Abschnitt 5, DB-T99/T99b); Option A (Wiedereintragen durch die App) entfällt. Damit sind die Rückweg-Punkte aus Re-Review MINOR 2, die den Rückweg von Option A betrafen (Wiedereintragen der alten Zeile, Teilfehler je App-Schritt), gegenstandslos; der Wortlaut der Einzelpunkte a bis f liegt mir nicht vor, siehe Rückmeldung F2-9aK2.

**Abweichungen Plan/Brief, nicht aufgelöst (Brief unverändert):** (a) Brief 5.2 beschreibt das Löschen einer Übung, freigegeben ist „Löschen nicht in L8“; (b) der Brief nennt `file_picker`, freigegeben ist `file_selector`; (c) Reihenfolge der Speicherschritte: Brief Übung, Bilder, Zuweisung; Plan Übung, Zuweisung, Bilder (3.2); (d) Fehlergrund „gehört nicht zu deiner Praxis“ je Patient ist serverseitig nicht abrufbar (s. 1.3 Nr. 6); (e) „Datum in der Vergangenheit“ nur im Client.

### Ursprüngliche Fragen (Empfehlung zuerst)
**Blockierend**
- **F1 Brief-Ergänzung 8 freigeben.** *Auswirkung:* F2-9b3 bis F2-9d. Ohne Freigabe laufen nur F2-9a, F2-9aR, F2-9b1, F2-9b2.
- **F2 Bilder vor dem Upload verkleinern und neu kodieren (ändert O-38b)?** *Empfehlung:* ja, immer als JPEG mit höchstens 1600 px. Entfernt Standortdaten, und normale Handyfotos scheitern nicht an 5 MB. Kostet das Paket `image` und Rechenzeit. *Alternative:* Original hochladen, dann nur bis 5 MB und mit Standortdaten. *Auswirkung:* erlaubte Formate im Bucket (F2-9a), F2-9c1.

**Nicht blockierend**
- **F3 Übungen bearbeiten und löschen.** PB-F nennt nur das Anlegen. *Empfehlung:* Bearbeiten ja, Löschen in L8 nein (Fehlgriff betrifft die ganze Praxis; das Recht für ungenutzte Übungen besteht in der Datenbank schon). *Annahme bis zur Klärung:* so.
- **F4 Beschreibung, Material, Ort und Belastungshinweis im Übungsdetail des Patienten zeigen?** *Empfehlung:* ja; TR-1.3 verlangt es, und sonst bleibt die Pflicht-Beschreibung fast unsichtbar. *Auswirkung:* geänderte Detail-Goldens. *Annahme:* ja.
- **F5 Übungszeile ohne Bild.** Brief v3 erlaubt „Nummer oder Bildkachel“, T-6 verlangt bei fehlendem Bild eine Illustration. *Empfehlung:* Brief 8 entscheidet. Mit Illustration ändern sich alle Heute-Zeilen im Backend-Modus, mit Nummer nur Zeilen mit Bild. *Annahme:* Bildkachel mit Illustration nur im Backend-Modus.
- **F6 Paket `file_selector` statt `file_picker`.** *Empfehlung:* ja (4.1). *Annahme:* ja.
- **F7 Lokaler Supabase-Stack (X2-8) schon in L8?** *Empfehlung:* ja, vor F2-L8R, weil Storage-Rechte sonst nur an der Nachbildung belegt sind. *Annahme bis zur Freigabe:* L8 wird ohne Stack abgenommen, T68 bleibt offen, der Bucket geht nicht live.
- **F8 Grenzen.** *Entschieden (Brief):* Name 100, Beschreibung 2000, Kurzanleitung 300 Zeichen; 4 Bilder je Übung; Alt-Text 200; Material 10 Einträge zu je 40 Zeichen; Eingang 20 MB / 50 Megapixel (nur Client), Ablage 5 MB als JPEG (Bucket).
- **F9 Goldens.** *Annahme:* geänderte und neue Bilder nach F2-9d gesammelt vorlegen.

## 13. Annahmen
- **A1** Zuweisen gibt es nur beim Speichern im Baukasten (neu oder bearbeitet), wie PB-F es nennt; sonst bleibt der Plan-Editor der Weg.
- **A2** Steht die Übung schon im Plan eines Patienten, wird das angezeigt, aber nicht verhindert.
- **A3** Zur Auswahl stehen Patienten mit aktuellem Plan und mindestens einer Phase; „Zugang gelöscht“ ist ausgeblendet. Patienten ohne Phasen erscheinen gesperrt mit Grund `[Brief 8]`.
- **A4** Umfang bei der Zuweisung = Vorgaben der Übung; abweichende Werte je Patient ändert der Plan-Editor. Die RPC kann es trotzdem.
- **A5** Alle Physios der Praxis dürfen jede Praxisübung bearbeiten und Bilder entfernen (bestehende Policy).
- **A6** Material ist freier Text je Eintrag; Vorschläge kommen aus vorhandenen Übungen `[Brief 8]`.
- **A7** Der Patient bekommt keinen Hinweis auf eine neue Übung; sie erscheint beim nächsten Laden.
- **A8** Physio-Bereich nur online, kein Entwurf auf dem Gerät (L6, E6).

## 14. Abgrenzung
Nicht in L8: KI-Bilder und Übung per KI (Ausschnitt 3, E-40), Audio (O-37), Videos, eigene Plan-Vorlagen speichern (O-25), Katalogbilder und Katalogpflege, Katalogübung als eigene kopieren, Bilder zuschneiden oder bearbeiten, dauerhafter Bildspeicher (O-35), Uploads durch Patienten, Edge Functions, automatisches Aufräumen auf dem Server, Übung löschen in der Oberfläche (F3), Seed-Bilder, Änderungen am Demo-Modus, offene Punkte aus L6 und L7, externe Aktionen.

## Rückmeldung an den Orchestrator

**Paket:** F2-9-PLAN · **Status:** PLAN ZUR FREIGABE

**Plan:** dieses Dokument (`/home/user/test/docs/plan/f2-9-plan.md`); sonst nichts geändert.
**Wie verifiziert:** Migrationen, DB-Tests, App- und Paketcode gelesen; Paketdaten von pub.dev abgerufen; Storage-Policy-Prototyp außerhalb des Repositorys gegen lokales Postgres 16 (9 Prüfungen und Idempotenz grün). Keine App-Tests, kein Stack.
**Abweichungen vom Hauptplan zur Freigabe:** Patient braucht zusätzlich die Bildzeile (1.4); Pfad setzt der Server, `UPDATE` auf Art und Reihenfolge (1.1); `INSERT`-Recht auf `exercises` je Spalte und Konfliktschutz (1.2); `item_id` je Zuweisung (1.3); Storage-Policies auch lokal geprüft (1.6); `file_selector` statt `file_picker` (4.1); Neukodierung statt O-38b „nein“ (4.2); Paketschnitt (7).
**Rückfragen:** F1 und F2 blockierend, F3 bis F9 nicht blockierend (Abschnitt 12).
**Externe Schritte:** Abschnitt 10, nichts ausgeführt. **Vom Nutzer einzutragende Werte:** keine neuen.
**Vorschlag für KONVENTIONEN.md:** keiner.
**Nächster Schritt:** Plan und F2 entscheiden lassen, dann F2-9a und F2-9b1 starten; E-V3-12 nach Eingang gegen die Abschnitte 2, 3 und 5 abgleichen.
**Review-Empfehlung:** F2-9aR mit Schwerpunkt Storage-Policies, Pfadherkunft, Sperrreihenfolge und Wiederholung in `assign_exercise`.
