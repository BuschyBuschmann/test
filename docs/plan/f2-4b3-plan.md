# Plan F2-4b3: Akte „Mein Plan und meine Verletzung“, eigene Termine, erste Aufrufstelle `StatusChip`

**Status: Entwurf zur Freigabe** (Planungspaket F2-4b3-P, Stand nach F2-4b2, Commit `bdb50f7`). Es ist kein Code geändert und nichts committet.

Grundlage: `flutter-plan-ausschnitt-2.md` v2.3 (2.4.3, 8.2, 8.9, 8.11, 9 „Akte (P-4)“, Tabellen `appointments`, `treaters`, `history_entries`, DB-T15/T17), Brief-Ergänzung v2-E2 Teil A (A7, A8, A9, V2-96 bis V2-100, Offene Frage 8), Design-Brief v3 (4 `AppointmentRow`, `StatusChip`; 5.1; 7.11, 7.12; 8; UI-V3-60) samt Errata, `docs/plan/f2-4b1-plan.md`, `docs/plan/f2-4b2-plan.md`, `KONVENTIONEN.md`.

## Ziel
Die Akte im Backend-Modus: aus dem Profil erreichbare Vollbild-Seite mit Verletzung und Plan-Überblick, Behandlern, Terminen und Krankengeschichte, alles aus dem Framework der Sitzung (Zwischenspeicher inklusive). Eigene Termine lassen sich anlegen, ändern und löschen (Warteschlange, offline-fähig, `StatusChip`). Einträge des Physios sind nur lesbar. Sie erbt Schreibtor (`canWrite`/`writable`), `StaleNotice`, `PlanPendingCard` und `PathErrorView` aus b1/b2. Der Demo-Modus bleibt unverändert.

## Was die Akte laut Plan kann
| Bereich | Backend-Modus | Quelle |
|---|---|---|
| Verletzung und Plan (Name, „Woche N“, Phase, Plan-Überblick mit ▶/„aktuell“, „Zuletzt von deinem Physio geändert“) | **lesend** | A7 Karte 1, 8.9 |
| Behandler (Initialen, Name, Rolle, Kontakt als Text, ohne Anruf-/Mail-Aktion) | **lesend** | A7 Karte 2, Frage 8 |
| Termine des Physios | **lesend**, Schloss und „Von deinem Physio, nur lesen“ | A7 Karte 3, V2-97, DB-T15 |
| **Eigene Termine** | **anlegen, ändern, löschen** (Sheet „Termin“, Dialog „Termin löschen?“), über die Warteschlange, sofort sichtbar, `⏸ Wartet auf Verbindung` | A7, 8.9, 8.11, V2-97/98 |
| Krankengeschichte | **lesend**, absteigend nach Datum, Schloss und „Von deinem Physio, nur lesen“ | A7 Karte 4, DB-T15 |

Bewusst nicht Teil: Dokumente (O-5), Anruf-/Mail-Aktionen, Termin-Erinnerungen/Push, Frage an meinen Physio (L5), Training-Historie (PB-G), Chats (zeigen weiter Beispielkontakte), Planbearbeitung (Physio, L6), Wartezeit/Dauer/Notiz an Terminen (Schema hat sie nicht).

**„Befunde“ und „Verlauf“** aus dem Auftrag sind die `history_entries` (Seed: `befund`, `op`, `unfall`), in der App „Krankengeschichte“.

## Stand am Code (geprüft vom Planer)
- **Es gibt keine Akte, auch nicht im Demo-Modus.** Kein Akte-Screen, keine Akte-Zeile im Profil (`profile_screen.dart` zeigt Deine Daten, Manny-Look, Darstellung, Hilfe), keine Szenarien oder Goldens mit Akte (`grep` über `lib`, `test`, `tool`). Die „vorhandene Demo-Akte“ aus dem Auftrag existiert nicht; Demo-Profil und -Goldens bleiben schon dadurch unberührt, wenn die Zeile nur im Backend-Modus erscheint. Im Backend-Modus endet kein vorhandenes Szenario auf der Profil-Liste (`sh-*`/`sk-*` gehen über „Darstellung“ zurück nach Heute/Pfad); das belegt `git status` nach dem Goldenlauf.
- **Daten sind da:** `Framework.appointments/treaters/history/injury/plan` samt JSON-Zwischenspeicher; `appointmentFromRow` (`id, treater_id, starts_at, title, location, created_by_role`); `AppointmentAuthor {physio, patient, seed}`, `Appointment.isOwn`. Keine Spalte für Art, Dauer, Notiz.
- **Schreibweg ist da, ohne Aufrufer:** `RecordRepository.saveAppointment({appointmentId?, startsAt, title, treaterId?, location?})` (neu oder ändern, stabile ID) und `deleteAppointment(id)`, beide mit `writable()`-Tor (`null`/`false`, wenn zu); Outbox-Arten `appointment_upsert`/`appointment_delete`; `SupabasePatientBackend` fügt ein (Duplikat ignoriert) und aktualisiert `treater_id, starts_at, title, location`; Policies/Grants erlauben dem Patienten nur `created_by_role = 'patient'`.
- **Sitzung:** `BackendSession` (`ChangeNotifier`, benachrichtigt bei jeder Änderung der Warteschlange), `records`, `canWrite`, `framework`, `frameworkStale`, `frameworkLoadedAt`, `refreshFramework()`, `retryFramework()`, `SessionScope`, `SessionPathSource`. `refreshPlan(session)` (`plan_refresh.dart`) für `StaleNotice`.
- **Komponenten:** `StatusChip` (`sending/waiting/sent/open/discussed`, Texte und Test vorhanden, **keine** Aufrufstelle), `AppointmentRow` (nur Uhrzeit, Kategorie Physio/Arzt/Übung/Frist, `exampleLabel`), `StaleNotice`, `PlanPendingCard`, `PathErrorView(message, onRetry)`, `NoticeCard`, `CuraSheetRoute`, `SheetTitleBar`, `CuraDialog`, `CuraTextField`, `showCuraDatePicker`, `DiscardDialog`, `Avatar`, `SettingsRow`, `PageHeader`. Muster einer Vollbild-Seite mit Zurück: `PrivacyPlaceholderPage`. **Es gibt keinen Uhrzeit-Wähler.**
- **Heute (b2)** liest Termine lesend aus `framework.appointments` (`today_appointments.dart`, Kategorie „Physio“ bzw. `S.categoryAppointment`), ohne Chip.
- **Lücken:** (1) `Plan` kennt `updated_at` nicht (`kPlanColumns`, Modell, JSON); die Spalte ist lesbar (`GRANT SELECT ON plans`) und wird von `save_plan` gepflegt. (2) Das Framework enthält keine eigenen, noch nicht gesendeten Termine; nach dem Senden liegt der Termin erst nach dem nächsten Laden im Framework. (3) `Treater.role` und `HistoryEntry.kind` sind Freitext (Seed: `Orthopädin`, `Hausarzt`; `op`, `befund`, `unfall`); die Arten-Liste aus A7 ist keine feste Menge. (4) `FakePatientBackend` spiegelt gesendete Termine nicht in `fetchFramework` (nur `appointmentIds`). (5) Der Sender **verwirft** dauerhaft abgelehnte Termin-Einträge ohne Meldung (A10 zählt nur zurückgestellte und gehaltene).

## Konflikte Plan gegen Code/Brief (Auflösung als Rückfragen unten)
1. A7 „Art (Physio · Arzt · Sonstiges)“, Kategorie-Streifen und `GlassPill` gegen Schema (keine Art-Spalte) und Brief v3 (Symbol statt Streifen, keine Glas-Bausteine). Rückfrage R1; Streifen/Glas: v3 gilt (Annahme A3).
2. A7 „Vollbild-Route **mit Leiste** (Tab Profil aktiv)“ gegen Brief v3 5.1 (Leiste nur auf der Home-Route; Datenschutz-Seite und alle Vollbild-Seiten ohne Leiste). Rückfrage R2.
3. A7 „Zuletzt von deinem Physio geändert“ gegen Modell ohne `updated_at`. Rückfrage R3.

## Entwurf

### Zugang und Seite
- **Profil:** Zeile „Mein Plan und meine Verletzung“ als erste der Liste (Brief 7.11-Reihenfolge), **nur wenn `SessionScope.maybeOf(context) != null`**; Demo-Liste byte-gleich. Route `AppRoutes.record(context)` (Vollbild über Home, wie `privacy`), Fokus kehrt auf die Zeile zurück (`pushReturningFocus`). Seite: Zurück 48 dp (Anfangsfokus), `PageHeader` Titel „Mein Plan und meine Verletzung“, Untertitel `S.profileSubtitle(Verletzung, Phase, Woche)` aus `session.derivedPath()` (ohne Plan: nur Verletzung bzw. kein Untertitel, wie `profile_screen`).
- **Karten in dieser Reihenfolge** (V2-96): (1) Verletzung und Plan, (2) Behandler, (3) Termine, (4) Krankengeschichte, jede als `CuraCard` mit Überschrift (Ebene 2).

### Reine Logik (`lib/logic/record_view.dart`, ohne Flutter-Import)
- `RecordOverview.from(Framework, DerivedPath)`: Verletzung, Woche/Phase, Phasenzeilen (Titel, Wochen, Zahl der Übungen nach R6, `isCurrent`), Plan-Stand.
- `AppointmentEntry {appointment, pending, attempts}` und `appointmentEntries(Framework, Outbox, patientId)`: Framework-Termine plus **Überlagerung der Warteschlange** in Einfügereihenfolge: `appointment_upsert` ersetzt/fügt ein (Autor `patient`), `appointment_delete` entfernt; nur Einträge ohne `deferred/blocked`. Chip-Zustand: ausstehender eigener Eintrag mit `attempts == 0` = `sending`, mit `attempts > 0` = `waiting` (R9).
- `AppointmentDraft` (Titel getrimmt, Datum, Uhrzeit, Ort; `canSave`; `startsAtUtc` aus Ortsdatum und -uhrzeit; Ort leer = `null`); Gruppierung kommend (aufsteigend) und vergangen (absteigend) gegen die Uhr (`Clock`, Regel 17); Krankengeschichte absteigend, ohne Datum zuletzt.

### Sitzung (`BackendSession`)
- `saveOwnAppointment(draft, {id})` und `deleteOwnAppointment(id)`: **Tor `canWrite` zuerst**, dann `records.saveAppointment/deleteAppointment` (prüfen es vor dem Einreihen noch einmal); Ergebnis wie `PlanWrite` (`applied/blocked`). Nur eigene Termine (`isOwn`); fremde ergeben `unchanged`.
- `appointmentEntries()` für die Oberfläche (Framework plus Outbox); die Sitzung benachrichtigt bereits bei jeder Änderung der Warteschlange.
- **Nach dem Senden (Lücke 2):** sobald ein Termin-Eintrag erfolgreich gesendet wurde, merkt sich die Sitzung ihn im Arbeitsspeicher (`_sentAppointments`: Upsert/Löschung) und legt ihn über das Framework, bis ein Framework-Laden mit Zeitpunkt nach dem Senden gelungen ist; gleichzeitig `refreshInBackground()`. So entsteht keine Lücke zwischen „Eintrag aus der Warteschlange“ und „Termin im Framework“. Grenze: Wird die App danach offline neu gestartet, fehlt der gesendete Termin bis zum nächsten Laden (Zwischenspeicher wird nicht umgeschrieben, `savedAt` bleibt die Stand-Zeit); dokumentiert, im Plan unverifizierbar ohne echtes Backend.
- Verwerfen/Neubindung/Löschen: `discardAll` leert die Warteschlange; `_sentAppointments` wird bei Entwertung (`_invalidateLoads`, Neubindung, Aufräumen) geleert.

### Oberfläche
- **Termin-Zeile** `RecordAppointmentRow` (neu, `lib/ui/record/`; `AppointmentRow` bleibt unverändert, nutzt aber dessen `iconFor/colorFor`): Symbol in Kategoriefarbe, Kategorie als Wort, Titel, Datum und Uhrzeit, Ort (falls vorhanden), Herkunft („Von deinem Physio, nur lesen“ mit Schloss bzw. „Von dir“), rechts bei eigenen ein Bearbeiten-Knopf 48 dp (R8) und, wenn ausstehend, der `StatusChip` (**erste Aufrufstelle**). Zusammengesetztes Screenreader-Label mit Chip-Wort.
- **Sheet „Termin“** (`CuraSheetRoute`, opak): Titel (Pflicht), Datum (`showCuraDatePicker`), Uhrzeit (neu `showCuraTimePicker`, R5), Ort (optional), „Speichern“ (aktiv bei gültigem Entwurf), Schließen mit „Änderungen verwerfen?“ (`DiscardDialog`) bei Änderungen; beim Ändern zusätzlich „Termin löschen“ (Sekundär) → `CuraDialog` „Termin löschen?“ (Abbrechen zuerst fokussiert, neutral, Primär `ink`). Fehlerhinweise je Feld in Text und Symbol.
- **Zustände:** siehe Tabelle.
- **Heute (R7):** `today_appointments.dart` liest dieselbe Sicht (Framework plus Warteschlange), damit ein eben angelegter Termin für heute dort steht; ohne Chip, Kategorie wie in der Akte. Heute-Goldens haben keine Termine und bleiben unverändert.

### Zustände der Akte
| Zustand | Darstellung | Quelle |
|---|---|---|
| Laden (Framework fehlt, lädt) | bestehende Ladeansicht der Seite (Platzhalter ≤ 300 ms, dann Ring und „Wird geladen“), Abweichung von A9 wie in b1/b2 | `SessionPathSource`-Muster, `retryFramework()` |
| Fehler ohne Zwischenspeicher | `PathErrorView(message: S.recordLoadError)` „Deine Akte konnte nicht geladen werden.“ mit „Nochmal versuchen“ | A9 |
| Veraltet (Zwischenspeicher) | `StaleNotice` unter dem Kopf (Stand, „Aktualisieren“, Ansage „Aktualisiert.“), Inhalt sofort sichtbar; Schreiben bleibt erlaubt | A8, `refreshPlan` |
| Kein Plan / Plan ohne Phasen | Karte 1 zeigt die Verletzung (falls da) und statt Plan-Überblick die `PlanPendingCard` mit Akte-Text; Karten 2 bis 4 bleiben | A5, R7-Annahme A8 |
| Keine Verletzung | Karte 1: „Noch keine Verletzung eingetragen.“ [Vorschlag] | A7 sinngemäß |
| Leer je Karte | Behandler „Noch kein Behandler eingetragen.“; Termine „Noch keine Termine.“ mit „Termin hinzufügen“; Krankengeschichte „Dein Physio hat noch nichts eingetragen.“ | A7 |
| Ausstehend (ungesendet) | eigener Termin sofort sichtbar mit `StatusChip` (`⏸ Wartet auf Verbindung`, frisch `↻ Wird gesendet`) | A7, V2-98 |
| Tor zu (Löschen, `dataGone`, Bindung gelöst, Neubindung) | „Termin hinzufügen“ und Bearbeiten deaktiviert; Schritte in Sitzung wirkungslos | B2-A12 |
| Fehler beim Speichern lokal (Warteschlange nicht speicherbar) | wie b2: lokaler Zustand bleibt, `debugPrint`, keine Meldung | `record_repository.dart` |

## Pakete (nacheinander, nur ein Schreiber)
1. **B3-1 Texte, Modell, reine Logik** (sonnet): `strings_de.dart` ([Vorschlag]-Wörter unten), `Plan.updatedAt` (R3: `kPlanColumns`, `planFromRows`, JSON tolerant, `toJson` nur bei Wert), `lib/logic/record_view.dart` (Übersicht, Überlagerung, Entwurf, Gruppierung, Sortierung, Kategorie-Wörter), Tests `record_view_test`, `framework_test`/`row_mapping_test` (Cache ohne `updatedAt` lesbar), `texts_v3_test` (kein Emoji, kein Ausrufezeichen, kein „Beispiel“).
2. **B3-2 Schreibweg und Sicht in der Sitzung** (opus): `saveOwnAppointment/deleteOwnAppointment`, `appointmentEntries()`, `_sentAppointments` samt Aufräumen, Hintergrund-Neuladen nach Senden; `FakePatientBackend` spiegelt Termine in `fetchFramework` (nur Testhilfe, `lib/dev`). Tests (`backend_session_test`, `record_repository_test` erweitert, Rig wie b2): Tor zu bei Löschen/`dataGone`/Bindung gelöst/Neubindung (nichts eingereiht, kein Zustandswechsel), nur eigene Termine, stabile ID beim Ändern, FIFO mit Haken-Einträgen davor, offline (Chip-Zustände), Senden gelingt (kein Flackern, kein Duplikat nach Neuladen), dauerhaft abgelehnt (Termin weg nach Neuladen), Löschen ausstehender Anlage, Neubindung an anderen Patienten (Überlagerung leer). Opus, weil Rennen und Zustand (wie B2-2).
3. **B3-3 Bausteine** (sonnet): `RecordAppointmentRow`, Phasenzeile des Plan-Überblicks, Behandler-Zeile, Krankengeschichte-Zeile, Herkunftszeile (Schloss), `showCuraTimePicker` (R5), `AppointmentSheet`, Löschdialog; Kontrasttest (Chip `waiting`, Schloss, Symbole ≥ 3:1, Text ≥ 4,5:1), Widget-Tests je Baustein (Semantik, Fokus, 48 dp, 200 % Schrift).
4. **B3-4 Akte-Seite und Verdrahtung** (sonnet): `RecordScreen` mit allen Zuständen, `AppRoutes.record`, Profil-Zeile nur im Backend-Modus, `resolveRecordData(context)` (Demo gibt es nicht; ohne Sitzung wird die Seite nie gebaut), Heute auf gemeinsame Terminsicht (R7), Fokusrückgabe; Widget-Tests `record_backend_test` (alle Ziele über Leiste und Profil-Zeile, KONVENTIONEN 11), Test „Demo-Profil ohne Zeile“.
5. **B3-5 Szenarien, Goldens, Matrix** (sonnet): `lib/dev/scenarios_record.dart` (Präfix `ak-`), Einträge in `tool/screens/scenarios.json`, `scenario_registry_test`; Goldens hell für jedes Szenario, dunkel/Hoher Kontrast/320 dp/Skala 2,0 für die tragenden; Matrix- und Kontrastfälle.
Danach F2-L3R (Review opus in frischem Aufruf, Design-Abnahme `ui-designer` sonnet gegen Brief v3; Schwerpunkte: Tor, Überlagerung der Warteschlange, Zustände, `StatusChip`).

## Akzeptanzkriterien
- **B3-A1 Zugang:** Im Backend-Modus erreicht man die Akte über Leiste → Profil → „Mein Plan und meine Verletzung“ (KONVENTIONEN 11); Zurück (48 dp) und Android-Zurück führen auf die Zeile, Fokus kehrt zurück. Im Demo-Modus gibt es die Zeile nicht (Test).
- **B3-A2 Verletzung und Plan (UI-V3-60, V2-96):** Verletzung, „Woche N“, Phase mit Titel und Wochen, Plan-Überblick als Liste (Titel, „N Wochen“, Zahl der Übungen) mit der aktuellen Phase als Symbol ▶ **und** Text „aktuell“; „Zuletzt von deinem Physio geändert: <Datum>“ (R3); keine Übungen selbst, kein Fortschritt („ausgelassen“, „teilweise“, „geschafft“ steht nie in der Akte).
- **B3-A3 Behandler:** Initialen-Avatar, Name, Rolle als Wort, Kontakt (Telefon, E-Mail, Adresse, Notiz) als Text ohne Aktion; leer: „Noch kein Behandler eingetragen.“
- **B3-A4 Termine lesen (V2-97):** Kategorie nie nur Farbe (Symbol und Wort); Physio-Termine mit Schloss und „Von deinem Physio, nur lesen“, ohne Bearbeiten/Löschen; eigene mit „Von dir“ und Bearbeiten-Knopf ≥ 48 dp; kommende aufsteigend vor vergangenen; Zeitangabe in Ortszeit.
- **B3-A5 Anlegen/Ändern:** Sheet „Termin“ mit Titel, Datum, Uhrzeit (Pflicht) und Ort (optional); „Speichern“ erst bei gültigem Entwurf; Termin steht sofort in der Liste; Warteschlange erhält genau einen `appointment_upsert` mit stabiler ID (Ändern ersetzt, legt nicht neu an); `starts_at` ist der UTC-Zeitpunkt der gewählten Ortszeit (Unit-Test mit festen Uhren, Sommerzeit-Grenzen); Schließen mit Änderungen fragt „Änderungen verwerfen?“.
- **B3-A6 Löschen (V2-97):** nur eigene Termine; Dialog „Termin löschen?“ mit Abbrechen zuerst fokussiert, neutral; danach genau ein `appointment_delete`, Zeile verschwindet sofort; Löschen eines noch nicht gesendeten Termins ergibt am Server Anlage, dann Löschung (FIFO) und nie einen Rest.
- **B3-A7 `StatusChip` (erste Aufrufstelle):** Chip nur an eigenen, ausstehenden Terminen; `waiting` mit Pausensymbol und „Wartet auf Verbindung“, frisch `sending`; nie nur Farbe; verschwindet nach dem Senden; `sent/open/discussed` bleiben ungenutzt (L5). Test, dass Heute und Demo keinen Chip bauen.
- **B3-A8 Nach dem Senden:** Der Termin bleibt ohne Lücke und ohne Duplikat sichtbar (Überlagerung, dann Framework); die Sitzung lädt still neu; ein dauerhaft abgelehnter Termin ist nach dem Neuladen weg (dokumentiert, R9).
- **B3-A9 Krankengeschichte:** nur lesend; absteigend nach Datum (ohne Datum zuletzt); Art als Wort (R4), Titel, Notiz; Schloss und „Von deinem Physio, nur lesen“; leer: „Dein Physio hat noch nichts eingetragen.“
- **B3-A10 Zustände (A7 bis A9):** Laden, Fehler ohne Zwischenspeicher mit „Nochmal versuchen“ (Fokus auf der Karte), „Nicht aktuell. Stand: …“ mit „Aktualisieren“ und Ansage, kein Plan mit `PlanPendingCard`, leer je Karte; nie Beispieldaten und nie „Beispiel“-Kennzeichen bei gebundenem Patienten.
- **B3-A11 Tor (B2-A12):** Bei Löschen, `dataGone`, gelöster Bindung und Neubindung entsteht durch Speichern oder Löschen kein Eintrag und keine Zustandsänderung (Test mit Rig); die Knöpfe sind dann deaktiviert.
- **B3-A12 Heute:** Ein eigener Termin für heute steht auf Heute (ohne Chip); b2-Tests und alle `sh-*`-Goldens bleiben grün/byte-gleich (R7).
- **B3-A13 Zugänglichkeit:** Überschriften Ebene 1 (Titel) und 2 (Karten), Listen als Listen, Zeilen mit vollständigem Label (Kategorie, Titel, Datum, Uhrzeit, Herkunft, Chip-Wort); Treffer ≥ 48 dp, Abstand ≥ 8 dp; 200 % Schrift ohne Abschneiden (Regel 11), 320 dp, Hochkontrast; Kontraste (Text ≥ 4,5:1, Symbole und Bedienränder ≥ 3:1) in der Matrix.
- **B3-A14 Texte:** alles in `strings_de.dart`; kein Emoji (KONVENTIONEN 10), keine neuen Verläufe (9), Tokens nur aus `lib/theme/` (1), kein Blur (2), `lib/logic/` ohne Flutter (3).
- **B3-A15 Demo unverändert (L3-Z2, -Z4):** **alle 322 bestehenden Goldens byte-gleich** (nur neue Dateien erlaubt, belegt mit `git status`), Demo-Tests, `tabs_profile_test`, `code_start_test`, `start_backend_test` grün; Chats und Demo-Profil unverändert.
- **B3-A16 Datenschutz:** Keine Termintitel, Orte oder Krankengeschichte in Logs, Fehlermeldungen oder Ansagen außerhalb der Liste; „Alles löschen“ leert die Warteschlange mit offenen Terminen (bestehender Test erweitert).

## [Vorschlag]-Wörter (alle neu in `strings_de.dart`, vom Nutzer zur Freigabe)
Aus dem Plan (A7/A8/A9, kein Vorschlag, nur Ablage): „Mein Plan und meine Verletzung“, „Verletzung und Plan“, „Behandler“, „Termine“, „Krankengeschichte“, „aktuell“, „Zuletzt von deinem Physio geändert: <Datum>“, „Noch kein Behandler eingetragen.“, „Noch keine Termine.“, „Termin hinzufügen“, „Von deinem Physio, nur lesen“, „Von dir“, „Termin“ (Sheet), „Termin löschen?“, „Dein Physio hat noch nichts eingetragen.“, „Deine Akte konnte nicht geladen werden.“, „Speichern“, „Nochmal versuchen“, „Aktualisieren“, `statusWaiting`, `statusSending`.

Neu vorgeschlagen:
- Sheet: „Neuer Termin“ / „Termin bearbeiten“; Feldlabel „Titel“, „Datum“, „Uhrzeit“, „Ort (freiwillig)“; Fehler „Gib einen Titel ein.“, „Wähle ein Datum.“, „Wähle eine Uhrzeit.“; Knopf „Termin löschen“.
- Löschdialog: Text „Der Termin wird aus deiner Akte entfernt. Das lässt sich nicht rückgängig machen.“; Knöpfe „Termin löschen“ und „Abbrechen“.
- Zeilen: Zeitangabe „Mi, 14. Okt., 14:30“ (vorhandene Kurzformen), „N Wochen“ / „1 Woche“, „N Übungen“ / „1 Übung“, „Bearbeiten: <Titel>“ (Knopf-Label), Semantik „Termin, Physio, <Titel>, <Datum>, <Uhrzeit> Uhr, von deinem Physio, nur lesen“, „… von dir, Wartet auf Verbindung“.
- Gruppen: „Kommende“, „Vergangene“ (Überschriften Ebene 3).
- Karte 1 ohne Verletzung: „Noch keine Verletzung eingetragen.“; Plan fehlt: Text der `PlanPendingCard` für die Akte „Sobald dein Physio den Plan fertig hat, steht er hier.“
- Snackbar „Termin gespeichert“, „Termin gelöscht“ (ohne Punkt, Brief 8), Ansagen „Termin gespeichert.“, „Termin gelöscht.“
- Krankengeschichte: Arten-Wörter nach R4 („OP“, „Befund“, „Unfall“, sonst der gespeicherte Text), „ohne Datum“.
- Kategorie eigener Termin: `S.categoryAppointment` „Termin“ (b2, freigegeben) wird wiederverwendet.

## Szenarien, Goldens, Matrix (Schätzung, nicht gemessen)
Szenarien `ak-*` im Backend-Modus (`AppSeed.bound`, Profil → Zeile über echte Tipps): `ak-profile-row`, `ak-record` (voll: Plan, zwei Behandler, kommende und vergangene Termine von Physio und von dir, Krankengeschichte), `ak-record-empty` (alle Karten leer), `ak-record-no-plan`, `ak-record-no-injury`, `ak-record-stale`, `ak-record-loading`, `ak-record-error`, `ak-appt-waiting` (offline gespeichert, Chip), `ak-appt-sending` (Versand hängt, `holdRetry`), `ak-appt-sheet-new`, `ak-appt-sheet-invalid`, `ak-appt-sheet-edit`, `ak-appt-delete-dialog`. Für `loading/error/offline` braucht `BoundSeed` kleine Dev-Schalter (Netzfehler beim Senden, Laden hängt); nur `lib/dev`.
- **Neue Goldens:** etwa 40 bis 55 (14 Szenarien hell; dunkel, Hoher Kontrast, 320 dp, Skala 2,0 für die tragenden: `ak-record`, `ak-record-empty`, `ak-appt-waiting`, `ak-appt-sheet-new`, `ak-appt-delete-dialog`). Alle sind Kandidaten und brauchen Nutzerfreigabe; kein bestehendes PNG darf sich ändern.
- **Matrix:** rund 11 Fälle je Szenario (bisher 2271 Fälle bei 212 Szenarien) = etwa 150 neue Fälle. Erwartete Befunde: Uhrzeit-Wähler und Datumswähler sind Material-Dialoge (Treffer, Kontrast); Sheet mit Tastatur bei 320 dp und 200 % Schrift; lange Titel/Notizen (Regel 11). Zusätzlich `nav_checks.mjs` und `web_checks.mjs` und `main_smoke`, falls die Umgebung es erlaubt.
- Unit/Widget: `record_view_test`, `appointment_overlay` (in `record_view_test`), `backend_session_test` (Termine), `record_backend_test`, `appointment_sheet_test`, `record_contrast_test`, `time_picker_test`.

## Verifikation (nach jedem Paket, im Verzeichnis `app/`)
```
export PATH=/opt/flutter/bin:$PATH
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --exclude-tags golden,matrix
```
Nach B3-5 zusätzlich `flutter test --tags golden` (nur neue Dateien; `git status` belegt, dass die 322 bestehenden unverändert sind) und `flutter test --tags matrix`. Nichts wird behauptet, was nicht gelaufen ist; Backend-Verhalten ohne echtes Supabase (Policies, Spalten-Grants, `invalid`-Ablehnung) bleibt **unverifiziert**, außer durch die vorhandenen DB-Tests (DB-T15, DB-T17, T29, T70).

## Annahmen (bis zur Klärung)
- **A1** „Befunde“ und „Verlauf“ des Auftrags sind die Krankengeschichte (`history_entries`).
- **A2** Die Akte ist im Demo-Modus nicht vorhanden und kommt dort nicht hinzu (Demo hat keine Akte; B-20).
- **A3** Brief v3 gilt vor A7: Symbol in Kategoriefarbe statt Streifen, v3-Buttons statt `GlassPill`/`PrimaryPill`.
- **A4** Autor `seed` wird wie `physio` behandelt (nur lesen, „Von deinem Physio“).
- **A5** Eigene Termine sind auch in der Vergangenheit erlaubt (nachträglich eintragen); Datumsgrenzen R10.
- **A6** Zeitzone: Anzeige in der Ortszeit des Geräts; `starts_at` UTC; keine Sonderbehandlung nicht existierender Ortszeiten (Sommerzeit-Lücke).
- **A7** `StatusChip` gibt es nur für eigene, in der Warteschlange stehende Termine; Löschungen zeigen keinen Chip (R9).
- **A8** Ohne Plan zeigt Karte 1 die `PlanPendingCard` statt des Plan-Überblicks; Behandler, Termine und Krankengeschichte bleiben sichtbar.
- **A9** Während „Alles löschen“ läuft, sind Schreibknöpfe deaktiviert; die Löschroute besitzt den Navigationsstapel wie in F2-4a2-K3.
- **A10** Keine Titelgrenze außer „nicht leer nach Trimmen“ (DB-`CHECK`); Ort leer = `null`.
- **A11** Ladeansicht wie b1/b2 (Abweichung von A9 bleibt).

## Rückfragen
**Blockierend**
- **R1 Art des Termins.** A7 nennt „Art (Physio · Arzt · Sonstiges)“, das Schema hat keine Art-Spalte (Migration „unverändert“); `treater_id` (Behandler) ist die einzige verwandte, patientenseitig schreibbare Spalte, Patienten können aber keine Behandler anlegen. *Auswirkung:* Formular, Kategorie-Anzeige, Heute. *Optionen:* (a) kein Art-Feld; Kategorie-Wort nach Autor (Physio-Termin „Physio“, eigener „Termin“, wie in b2); (b) optionales Feld „Mit wem?“ aus den vorhandenen Behandlern (nutzt `treater_id`, Kategorie aus deren Rolle). *Empfehlung:* (a); (b) später mit der Akte-Pflege des Physios (L6).
- **R2 Leiste in der Akte.** A7 verlangt „Vollbild-Route mit Leiste (Tab Profil aktiv)“, Brief v3 5.1 und das Muster der Datenschutz-Seite zeigen die Leiste nur auf der Home-Route. *Auswirkung:* Navigation, Fokus, alle Goldens/Matrix der Akte. *Empfehlung:* Vollbild-Seite **ohne** Leiste mit Zurück (v3 gilt vor v2-E2).
- **R3 „Zuletzt von deinem Physio geändert“.** Erfordert `Plan.updatedAt` (Spalte `plans.updated_at`, lesbar, von `save_plan` gepflegt) in Modell, Spaltenliste und Zwischenspeicher-JSON (tolerant, alter Cache bleibt lesbar); keine SQL-Änderung. *Auswirkung:* Datenmodell und Cache-Format. *Empfehlung:* ja, in B3-1.

**Nicht blockierend** (Annahme bis zur Klärung in Klammern)
- **R4 Arten und Rollen als Freitext.** `HistoryEntry.kind` und `Treater.role` sind Text ohne feste Menge (Seed: `op`, `befund`, `unfall`). *Empfehlung:* kleine Zuordnung für diese drei Werte („OP“, „Befund“, „Unfall“), sonst der gespeicherte Text unverändert; neutrales Symbol, keine Farbcodierung. (So.)
- **R5 Uhrzeit-Wähler.** Es gibt keinen. *Empfehlung:* Material-`TimePickerDialog` in der `CuraDialogRoute` (wie der Datumswähler), Eingabemodus Tastatur (testbar, zugänglicher); Alternative zwei `CuraTextField` HH/MM. (Empfehlung.)
- **R6 „Zahl der Übungen“ je Phase.** *Empfehlung:* freigegebene Positionen (`release == active`) ohne leichtere Varianten; vorbereitete zählen nicht. (So.)
- **R7 Heute und eigene Termine.** b2-N8 ließ Heute lesend und ohne Chip. *Empfehlung:* Heute nutzt dieselbe Terminsicht (Framework plus Warteschlange), ohne Chip und ohne Bearbeiten. Kein Golden betroffen. (So; ohne Freigabe entfällt der Teil aus B3-4.)
- **R8 Bearbeiten und Löschen.** A7: „Menü-/Bearbeiten-Schaltfläche“. *Empfehlung:* sichtbarer Bearbeiten-Knopf (48 dp) öffnet das Sheet; „Termin löschen“ im Sheet mit Dialog; kein Popup-Menü; nach dem Löschen eine Snackbar ohne „Rückgängig“ (der Dialog fragt vorher). (So.)
- **R9 Chip-Zustände und Ablehnung.** `sending` bei `attempts == 0`, `waiting` bei `attempts > 0`; `sent` nicht in b3; Löschung ohne Chip (Zeile verschwindet sofort); ein vom Server dauerhaft abgelehnter Termin-Eintrag wird verworfen und der Termin verschwindet beim nächsten Laden ohne Meldung (A10 zählt ihn nicht). *Empfehlung:* so für b3 und die stille Ablehnung als Punkt für F2-L3R/L5 festhalten. (So.)
- **R10 Eingabegrenzen.** Vergangene Termine erlaubt; Datumswähler von „heute minus 1 Jahr“ bis „heute plus 3 Jahre“ [Vorschlag, im Plan nicht festgelegt]; keine Titelgrenze. (So.)
- **R11 Gruppierung.** „Kommende“ aufsteigend, „Vergangene“ absteigend in derselben Karte; Zahl der vergangenen unbegrenzt (Plan sagt nur „Liste“). (So.)
- **R12 Verwerfen-Dialog im Sheet.** `DiscardDialog` wie „Deine Daten“. (So.)

## Risiken
1. **Überlagerung Warteschlange und Framework** (hoch): Lücke zwischen Senden und Neuladen, Duplikate, Neustart offline nach Senden (Grenze dokumentiert), Neubindung/Löschen (B3-2, opus, Rig-Tests).
2. **Schreibtor** (mittel, geerbt): jede neue Schreibstelle muss `canWrite` zuerst prüfen; Test in B3-2/B3-4.
3. **Uhrzeit-Wähler und Sheet mit Tastatur** (mittel): Material-Dialoge gegen Matrix (Treffer, Kontrast, 320 dp, 200 %); Rückfall R5-Alternative.
4. **Stille Ablehnung durch den Sender** (mittel): Nutzer sieht, dass ein Termin später fehlt; Entscheidung R9.
5. **`Plan`-Modell erweitert** (niedrig): viele Testaufbauten; Parameter optional, JSON tolerant, alter Cache lesbar.
6. **Golden-Last** (mittel): neue Dateien nur; Profil-Zeile erscheint nur im Backend-Modus; Prüfpunkt B3-A15.
7. **Freitext aus der Praxis** (niedrig): lange Namen, Notizen, Adressen; Umbruch statt Abschneiden (Regel 11, 200 %).
8. **Zeit** (niedrig): Sommerzeit-Lücke und Zeitzonenwechsel; Regel 17 (Uhr nur über `Clock`).

## Abgrenzung
Nicht in b3: Akte-Pflege durch den Physio (L6), Behandler anlegen, Dokumente, Anruf-/Mail-Aktionen, Erinnerungen, Frage an meinen Physio, Chats (bleiben Beispielkontakte), Meldung für verworfene Einträge, Änderungen am Server/Schema, neue Verlaufs- oder Trainingsdaten. Keine externen Aktionen; alles läuft gegen das Fake-Backend.

## Zuordnung zu F2-L3R
Review (opus, frischer Aufruf) und Design-Abnahme (`ui-designer`, sonnet) der ganzen L3-Strecke inklusive Akte: Tor und Überlagerung (B3-2), Zustände, `StatusChip` (Chip-Optik/Wortlaut gegen Brief 4), Akte-Seite gegen Brief v3 7.12 und `ak-*`-Goldens. Bekannte Punkte aus F2-4a2/b1/b2 (Spinner `cs-consent-sending_scale2`, Umbruch „Datenschutzerklär/ung“, `nav_checks`/`web_checks`/`shoot.mjs`) bleiben dort.

## Modell- und Agentenvorschlag
| Paket | Agent | Modell | Begründung |
|---|---|---|---|
| B3-1 | `flutter-developer` | sonnet | Texte, Modellfeld, reine Logik mit Tests |
| B3-2 | `flutter-developer` | opus | Zustandsführung mit Rennen (Tor, Überlagerung, Neubindung); sonnet möglich, wenn die Überlagerung ohne `_sentAppointments` (nur Warteschlange, Grenze „Lücke bis Neuladen“) freigegeben wird |
| B3-3 | `flutter-developer` | sonnet | Bausteine nach Brief |
| B3-4 | `flutter-developer` | sonnet | Seite, Zustände, Verdrahtung |
| B3-5 | `flutter-developer` | sonnet | Szenarien, Goldens, Matrix |
| F2-L3R | `reviewer` ∥ `ui-designer` | opus ∥ sonnet | wie Plan 2.4.3 |
Eskalation nach opus nur bei begründetem Scheitern (Matrix-Befund des Wählers, Rennen im Rig).


## Freigabe (2026-12-08)

Der Nutzer hat den Plan freigegeben ("Ja, ausführen"). Entscheidungen zu den blockierenden Rückfragen:

- **R1:** Keine Art-Auswahl; die Kategorie ergibt sich aus dem Autor (Physio-Termin "Physio", eigener Termin "Termin"). Eine echte Art kommt später mit der Akte-Pflege (L6).
- **R2:** Akte als Vollbild-Route ohne untere Leiste, mit Zurück (Brief v3 5.1 gilt vor Ergänzung v2-E2).
- **R3:** `Plan.updatedAt` aus `plans.updated_at` wird in B3-1 ergänzt (alter Zwischenspeicher bleibt lesbar).
- **R4 bis R12:** Annahmen wie im Plan.
- Status: **freigegeben**. Commit und Push nach jedem geprüften Paket; neue Goldens nur mit Nutzerfreigabe.

## Abweichungen (Stand F2-4b3-K)

- **Chip unter dem Text** (statt rechts neben dem Bearbeiten-Knopf): bei 320 dp und 200 % Schrift bleibt so die ganze Breite für den Text (`RecordAppointmentRow`). Entscheidung des Nutzers: bleibt.
- **Überlagerung nur in `_clearMemory` abräumen**, nicht in `_invalidateLoads`: Grund ist eine abgebrochene Löschung („Alles löschen“ scheitert, der Plan und die gesendeten, noch nicht neu geladenen Termine bleiben sichtbar).
- **19 statt 14 Szenarien** (`ak-*`): 18 nach B3-5, dazu `ak-record-empty-end` (leere Karten am Seitenende) aus der Design-Abnahme.
- **Datei der Szenarien:** `lib/dev/scenarios_akte_plan.dart` (nicht in `scenarios.dart`).
- **Zeit beim Ändern:** der gespeicherte Zeitpunkt bleibt erhalten, solange Datum und Uhrzeit im Formular nicht geändert werden (Doppelstunde beim Ende der Sommerzeit; `AppointmentDraft.fromAppointment`).
- **Harness-Ausnahme** (`test/matrix/matrix_harness.dart`): nur Schließen-Ziele einer Barriere (Beschriftung „Schließen“, fast bildschirmfüllend), deren Tippunkt auf ein Textfeld fällt, sind keine Kandidaten des Tipp-Durchlaufs; jede Ausnahme steht im Protokoll (`TapSweep.skipped`, Ausgabe im Matrix-Lauf). KONVENTIONEN.md unverändert.
