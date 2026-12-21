# Übergabe an die nächste Sitzung

Stand: 2026-12-13 · Branch: `claude/festive-gates-14nhzf` · Letzter verifizierter Commit: siehe `git log` (F2-4b3, Akte, Korrekturen K und K2; vorher `7e3691a`, F2-4b2 B2-7). Redesign-Stand `df31504` (V3-K3).

## Wo wir stehen

Projekt: Reha-Begleiter-App **CuraOne** (Physio, erster Typ Kreuzband/ACL), Flutter-App unter `app/`, Supabase-Backend unter `supabase/`.

**Das Redesign (Design-Brief v3, Moos hell/dunkel, Barlow) ist vollständig gebaut:** Pakete V3-0 bis V3-8, danach Korrekturrunden V3-K, V3-K2, V3-K3. Heute A (Anzeigetafel) und D (Kartenstapel), Pfad als Spielplan und Eisberg, Profil, Chat, Onboarding, Datenblatt, Himmel, Hochkontrast. Alte Komponenten, Blur und Welt sind entfernt.

### Verifizierter Stand (selbst geprüft)

- `dart format` 0 Änderungen, `flutter analyze` sauber, `flutter test --exclude-tags golden,matrix`: 1590 grün (Stand V3-K3).
- Vom Re-Review (opus) selbst ausgeführt: komplette Suite inkl. Matrix und Goldens 3290 grün.
- Bericht des Umsetzers, nicht von mir nachgelaufen: Matrix 1561 Fälle, 0 rot; `nav_checks.mjs` 48/48; `web_checks.mjs` 12/12 (Stand V3-K).
- **Nicht gelaufen:** vollständiges `shoot.mjs` (ca. 40 min), `main_smoke.mjs`.
- Review und Design-Abnahme: Freigabe mit Auflagen. Die drei Korrekturrunden sind durch (ein Maximum von zwei wurde mit Zustimmung des Nutzers überschritten).

### Dokumente

| Dokument | Status |
|---|---|
| `docs/design/design-brief-v3.md` inkl. Errata E-V3-1 bis E-V3-6 und Korrekturrunden-Anhänge | freigegeben |
| `docs/plan/flutter-plan-redesign-v3.md` | freigegeben |
| `docs/plan/flutter-plan-ausschnitt-2.md` v2.2, `docs/plan/ki-plan-v2.md` v2.5 | freigegeben (Ausschnitt 2 braucht noch v2.3, siehe unten) |
| `KONVENTIONEN.md` Nr. 1–13 | verbindlich (9–13 am 2026-12-06 vom Nutzer bestätigt) |
| `docs/pitch/hell/`, `docs/pitch/dunkel/` | 11 Screenshots der Web-Vorschau (390×844) |

## Entscheidungen dieser Sitzung

- Spielplan-Geometrie 56 dp (Erratum E-V3-5). Sprechblase auf Heute nachgerüstet. Vorige/Nächste bleiben sichtbar (E-V3-6). Eingabefelder Regular 400 und einheitlich. Dunkles `text3` `#918E85`. Darstellung bleibt ein Sheet.
- Dunkles `lead` auf `#5C6E22` aufgehellt, damit der Schalter „an“ 3:1 gegen die Karte erreicht (global, 20 Dunkel-Goldens geändert). Messausnahme „Rand = eigene Füllung“ gestrichen.
- Pitch-Format: Screenshots, kein Live-Prototyp.

## L3-Stand (Plan Ausschnitt 2 v2.3, Erratum E-V3-7)

Fertig und geprüft: F2-3 (Datenschicht, Hold-Regel), F2-3b (Logik Pfad/Wochenziel), F2-4a1 (Verdrahtung, Demo-Modus bleibt ohne Konfiguration), F2-4a2 (Code-Start-Oberfläche inkl. Einwilligung `physio_sharing-2`, Neuanmeldung, Lösch-Dialog mit `dataGone`-Startsperre). Review/Abnahme: drei Korrekturrunden (K, K2, K3), Re-Review Freigabe. 86 `scenario_cs-*`-Goldens vom Nutzer freigegeben (Stand `fbe3d5b`).
F2-4b1 (Plan `docs/plan/f2-4b1-plan.md`) fertig, geprüft (Review opus, Design-Abnahme, Korrekturen K und K2): Pfad aus dem Plan, „ausgelassen/teilweise“-UI (Reiter, Eisberg, Spielplan), Leerzustand und „Nicht aktuell“, Bound Home (Heute-Platzhalter, Profil, lesbares Datenblatt, „Alles löschen“ erreichbar), Rollover-Fix (Konto und Look bleiben). 46 `sk-*`-Goldens vom Nutzer freigegeben. Entscheidungen: gesperrte Phase gilt in Ziel-Karte, Eisberg und Spielplan-Phasenzeile als gesperrt; erledigte Einheiten bleiben sichtbar; Ladeansicht bleibt (Abweichung von A9: kein Manny, kein „Dein Plan wird geladen“); Spielplan-Fenster bleibt.
F2-4b2 (Plan `docs/plan/f2-4b2-plan.md`) fertig, geprüft und committet (B2-1 `01f8eb4`, B2-2 `6a48144`, K1 `84d1344`, B2-3 `29062eb`, B2-4 `c44f738`, B2-5 `31c41f5`, B2-6 `274dd13`, K2 `df8d760`, B2-7 `7e3691a`): Heute aus dem Plan (Abhaken mit Streak/Einheit ab dem ersten Haken, Wochenziel erst nach „Fertig für heute“, Zusammenfassung minimal, Detail/Tauschen/Entfernen, A10 „Nochmal senden“, Hinweiskarten: Veraltet oben, Sync hinter der Liste). Review (opus) ohne BLOCKER/MAJOR, Design-Abnahme und Re-Abnahme, 43 `sh-*`-Goldens und neue Wörter vom Nutzer freigegeben. Stand: 1992 Standardtests, 322 Goldens, Matrix 2271 Fälle, `web_checks` 12/12, `nav_checks` 45/45, `main_smoke` ok (Agent-Läufe, Standardtests und Goldens von mir nachgelaufen). Entscheidungen: Sync-Karte hinter der Liste; abgehakte Übungen nicht tauschbar/entfernbar (Hinweis im Sheet); Detail minimal; Tauschen schaltet durch; leere Zone neben Manny bei „Veraltet“ bleibt (Abweichung UI-V3-20).
Offen aus F2-4b2: Titel „Heute erledigt“ bei „1 von 2“ (N1) und Punkt bei „Heute noch nichts geplant.“ (N2) wie im Plan belassen; leere Wochenziel-Segmente dunkel 1,14:1 (Token-Runde der Tafel); nicht geklärt, ob der Server Ergebnisse für eine nach dem ersten Haken eingetauschte Position annimmt (ohne echtes Backend nicht prüfbar); hängendes Speichern blockiert die Haken-Kette bis zum Neustart (dokumentiert in `record_repository.dart`). Die `_cardPick`-/„next“-Punkte sind behoben (K3).
F2-4b3 (Akte, Plan `docs/plan/f2-4b3-plan.md`, Abschnitt „Abweichungen“) fertig und geprüft: Vollbild-Akte ohne Leiste (Profil-Zeile nur im Backend-Modus), eigene Termine anlegen/ändern/löschen mit `StatusChip` (sending/waiting), Phasen, Behandler, Krankengeschichte, Heute-Termine über gemeinsame Sicht. Review (opus) und Design-Abnahme, zwei Korrekturrunden (K, K2), Re-Review/Re-Abnahme ohne BLOCKER/MAJOR; K2 hat den letzten MAJOR (unsichtbare H1 im Fehlerzustand ab 200 %, Test mit Baum-Rundgang) behoben. 51 `ak-*`-Goldens und die Akte-Wörter vom Nutzer freigegeben. Stand: 2242 Standardtests, 373 Goldens (von mir nachgelaufen), Matrix zuletzt voll vor K (2487 grün), danach nur ak-Teilmengen, `web_checks` 12/12, `nav_checks` 45/45, `main_smoke` ok (Agent-Läufe). Entscheidungen: keine Art, Kategorie aus Autor; Zeit beim Ändern erhalten, wenn Datum/Uhrzeit unverändert; Herkunftszeile pro Eintrag; Chip unter dem Text; „aktuell“ neben dem Titel.
Bekannte Grenzen F2-4b3: abgelehnte Termin-Einträge fallen im Sender still weg (R9/L5); ein gesendeter Termin fehlt nach Offline-Neustart bis zum ersten frischen Laden; Überlagerung wird nur in `_clearMemory` geleert; neue enge Harness-Ausnahme (Scrim „Schließen“ über Textfeld, mit Gegenprobe); `_onDelivered`-Guard während `_redeeming/_bindingLost` ist durch Mutation nicht abgedeckt; Doppelstunden-Tests (Sommerzeitende) trennen nur unter `TZ=Europe/Berlin`, nicht im UTC-Standardlauf; Symbole bei scale2 nicht mitskaliert/mittig (MINOR-c); kein HC-/320-/scale2-Bild für „Schreibsperre“; `ak-appt-sheet-invalid_320` zeigt „Titel fehlt“ nicht im Ausschnitt; Fehlerzustand ab 200 % ohne sichtbaren Titel (Plan-Hinweis fehlt); Kopf ohne Haarlinie (Unterschwung „g“); NITPICKs (`_editFocus`-Map, HC-Dialogrand, Icon-Skalierung); Re-Review der K2-Korrekturen (H1, Disabled-Rand, `treaterInitial`) nur durch meinen Testlauf, nicht durch einen weiteren Reviewer geprüft.
Bekannte kleine Punkte F2-4a2: Spinner in `cs-consent-sending_scale2` wirkt abgeschnitten, Umbruch „Datenschutzerklär/ung“, kein Auto-Scroll des Fehlerblocks bei 320 dp, Fokus auf Überschrift nur im Test belegt (Screenreader am Gerät prüfen), Annahmen `physio_sharing`/`-2` und `rejected`→„unerwartet“ nicht mit dem Backend abgeglichen, Matrix zuletzt bei Commit `90ed905` voll gelaufen, `nav_checks`/`web_checks` nicht gelaufen.

## L4-Stand (Training, Plan `docs/plan/f2-5-plan.md`, Brief-Ergänzung `docs/design/design-brief-v3-ergaenzung-4.md` E-V3-8)

Fertig, geprüft und committet: F2-5a (Migration 08 `session_checkups`, DB-Tests 70 Dateien/1124 Prüfungen, Sicherheitsreview opus ohne BLOCKER/MAJOR, Korrekturen), F2-5b1 (Zustandsautomat, Packliste, Session-Store, Cues, geführte Schreibwege), F2-5c1 (Abschluss-/Check-up-Logik), F2-5b2 (Session-Oberfläche, Heute-Verdrahtung, Produktionsverdrahtung in `main.dart`, Korrekturen K bis K4), F2-5b3 (25 Szenarien `se-*`, Goldens). Stand: 2441 Standardtests, 444 Goldens, volle Matrix 2799 Fälle grün (14 Richtwert-Befunde, nur Pfad/Eisberg-Hinweise), `web_checks` 12/12, `nav_checks` 45/45, `main_smoke` ok (Matrix und Web-Skripte vom Agenten ausgelöst, Läufe von mir ausgewertet; Standardtests und Goldens von mir nachgelaufen). Design-Abnahme (sonnet) ohne BLOCKER/MAJOR. Nutzerfreigaben: Gesamtplan, Brief E-V3-8, 71 neue und 100 geänderte Goldens (inkl. `segmentOpenEdge` für alle Töne und gestrichelter HC-Disabled-Rand für alle Knöpfe).
Entscheidungen: „Beenden“ ist kein Abschluss (`ended_early`, Tag offen); Wiederaufnahme nur über „Training fortsetzen“; kein Sicherheitssatz im Schmerz-Sheet; „−1“ unter 600 dp in der Fläche; Heute D trägt Meta „Übung N von M“ und zeigt die laufende Übung; Vibrationstext „Gilt für Timer und Pausen im Training.“; Duplikatprüfung der Positionen mengenbasiert (keine Obergrenze).
Erledigt: F2-5c2/c3 (Abschluss, Check-up-Sheet, Heute-Eintrag), F2-5d (Detail-Timer/Zähler, Goldens vom Nutzer freigegeben), F2-L4R Review + Re-Review mit zwei Korrekturrunden (Check-up nach Beenden über abgesicherte Checklisten-Session, „Fertig für heute“ schließt laufende Session vorzeitig, Session vom Vortag endet nur bei `onResume`, ruhiges deaktiviertes „−1“, Fokus im Detail-Timer). Letzter verifizierter Stand: format/analyze clean, 2546 Tests, 538 Goldens. Offen in L4: Abschlussbericht, ggf. kurzer Re-Review der K2-Korrekturen; DB-/Web-Skripte nach F2-5d nicht neu gelaufen. Optional: Haarstrich unter Sheet-Kopf (K1), Erratum E-V3-8 (2×2, Kachelpolster 4 dp, „Nochmal startet sofort“, langes „−1“-Label), Demo-Detail ohne Cues, `detailGoalOf` hängt am Wortlaut, `FinishSummarySheet`/`summary*` unverdrahtet. Externe Schritte: X2-3 (`supabase db push` mit Migration 08; Postgres ≥ 15, `statement_timeout` prüfen), X2-9 (Gerätetest Ton/Vibration).
Bekannte Grenzen/MINOR: `se-count-0_320`/HC-Gate-Bilder fehlen; `sh-d-finish` Karte 8 dp niedriger (Ursache nicht benannt); Ton/Vibration, Sperre/Hintergrund, Screenreader nur mit Fakes geprüft; `idempotency_mismatch` verrät Existenz einer fremden Check-up-ID (systembedingt, ID nicht erratbar ableiten); strenger Schlüsselvertrag der RPC (neue Felder verlangen Migration); Meta am Startknopf entfällt bei 320 dp; Fehlercodes `invalid_rating` u. a. sind Wahl des Umsetzers.

## Offene Punkte

- **Golden-Freigabe erteilt (2026-12-06):** Der Nutzer hat die 91 seit der Design-Abnahme geänderten Goldens (Stand `df31504`) freigegeben.
- **Bekannte Lücken im Redesign:** m2 (Manny schwebt im Eisberg Woche 12, Layout-Logik), n2 (Unterwasser-Polygon Code-Eisberg), `today-snackbar-removed` und `today-snackbar-cluster` erreichen in `shoot.mjs` keinen ruhigen Zustand (Ursache unbekannt), das `path-active`-Bild meldete beim Pitch-Shooting ebenfalls „nicht zur Ruhe gekommen“.
- **Re-Review K3, MINOR (ungeklärt, vom Nutzer nicht beauftragt):** offene Segmente auf dunklem `lead` nur 1,87:1; Schalter „an“ dunkel wird in der Matrix bei 390×844 nicht auf dem Bildschirm gemessen; Flächen ohne Rand werden nicht gemessen; eine lange Kommentarzeile in `today_contrast_test.dart:9`. Alternative zur globalen `lead`-Änderung: eigener Schalter-Token.
- **Entscheidung vor F2-4b (mit RF-N4):** gilt eine übersprungene Phase als „geschafft“?
- Geräteprüfung durch den Nutzer (`docs/plan/kriterienbericht-v1.md`, Abschnitt 5, D-1 bis D-14) nach dem Redesign neu bewerten.
- KI-Entscheidungen E-7, E-15, E-27, E-31 (erst für den KI-Ausschnitt).
- Externe Schritte vor dem Betrieb (einzeln zur Freigabe): Supabase-Projekt in der EU, Supabase-CLI und Docker, Pepper für den Einladungscode.
- `material_ui`-Migration und die befristete Ausnahme `deprecated_member_use: ignore` (spätestens nach L9).
- Die in dieser Sitzung per Artifact angelegte Pitch-Präsentation (8 Folien, https://claude.ai/artifact/2DfKxw54uAQk1mzMotpnoF) war nicht gewünscht; Löschung nur auf Nutzerwunsch.

## Nächste Schritte

1. Folgepaket „Plan Ausschnitt 2 v2.3“: Zählung des Wochenziels (8.3/B-23) und RTS-Regel.
2. L3 fortsetzen (F2-4a, F2-4b), dann L4 bis L9. Vorher die Frage zur übersprungenen Phase klären.
3. Ggf. ein volles `shoot.mjs` und `main_smoke.mjs`.

## L5-Stand (Tages-Check-up, Warnzeichen, Kürzung, Frage an den Physio; Plan `docs/plan/f2-6-plan.md`, Brief `docs/design/design-brief-v3-ergaenzung-5.md` E-V3-9 inkl. Nachträge, freigegeben)
Erledigt und verifiziert (Commits `6553f1b` + L5-UI-Commit): Migration 09 + DB-Tests (84 Dateien, 1470 Prüfungen, F2-6aR-Review ohne BLOCKER/MAJOR), Logik und Schreibwege (F2-6b1/b2), Check-up-Karte/-Sheet/PainSlider, fester Warnhinweis, Kürzung, Frage an meinen Physio (Profil-Zeile, Seite, Entwurf-Speicher `curaone.questiondraft.v1`), Szenarien `dc-*`/`kz-*`/`fq-*`, 126 neue + 80 geänderte Goldens (vom Nutzer freigegeben), Matrix grün, Web 12/12, 45/45, smoke ok; letzter Stand: 2786 Tests, 664 Goldens, format/analyze clean. F2-L5R Review + Design-Abnahme ohne BLOCKER/MAJOR; Korrekturpaket F2-L5R-K umgesetzt.
Entscheide: Wechseltag gehört zur neuen Verletzung; fester Hinweis oben; Notfall-Zeile nicht angezeigt; abgelehnte Frage „Nicht gesendet“ bis „Alles löschen“; Segmentleiste Moos; Griffrand `control`; Chip „Leichtere Variante“ entfällt ab 150 %.
Offen: Re-Review der F2-L5R-K-Korrekturen (nicht durch Reviewer geprüft); R-MINOR 7 (verworfener Tages-Check-up nur im laufenden Prozess als „nicht angekommen“, keine Persistenz); `doppeltes Aktualisieren` in fq-stale; L5-A2 vs. Brief 2.3 (Karte nur über „Rückgängig“ erreichbar). L7-Auflagen siehe Plan (Wechseltag umhängen, `ask_physio` ohne aktive Verletzung). Extern: X2-3 (Migration 08+09 `supabase db push`), X2-L5 (Rückgabeform `warning_raised` am echten Stack), X2-9. Nächste Lieferung: L6 Physio-Grundgerüst (braucht F2-D2 Teil C).
