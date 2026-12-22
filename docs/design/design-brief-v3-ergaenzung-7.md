<!-- Entwurf F2-D2-D, Stand 2026-12-22. Status: BRIEF ZUR FREIGABE. Kein neues Grunddesign, keine Mockups (Optik = Brief v3, Ergänzungen 5 und 6 inkl. E-V3-10a). -->

**Ergänzung E-V3-11 (2026-12-22): Lieferung L7 Physio-Patientenübersicht** (Paket F2-D2-D)

**Grundlage:** Plan `flutter-plan-ausschnitt-2.md` v2.3 (L7, 3.7 Teil D, 6.4, 6.8 bis 6.10, 6.12, 9, 13.3 PB-B bis PB-D und PB-G); Produkt `curaone-physio-bereich.md`; Brief v3 Abschnitte 3, 8, 9, 13, 14; Brief v2 7.9; Ergänzung 6 (E-V3-10, E-V3-10a); L7-Auflagen aus `f2-6-plan.md` und `f2-7-plan.md`; Planentwurf `f2-8-plan.md` (parallel entstanden, noch nicht freigegeben; Abgleich in Abschnitt 13); Bestand `app/lib/physio/patients/patient_page.dart`, `app/lib/ui/components/`.

**Nutzerziel:** Der Physio erfasst vor oder zwischen zwei Terminen, wie es dem Patienten geht, was seit dem letzten Termin passiert ist und was heute anzusprechen ist. Wichtigste Aktionen in dieser Reihenfolge: Warnzeichen sehen, Kachel im Detail lesen, Frage als besprochen markieren, Notiz schreiben, Plan bearbeiten. Selten: Historie lesen, neue Verletzung anlegen.

Alles, was hier nicht steht, gilt unverändert aus Ergänzung 6 (Shell, `FormPanel`, Akte, Plan-Editor, Zugang, Hauptphysio, Patientendaten, Querschnitt 1.5). Wortlaute sind **[Vorschlag]**, sofern Abschnitt 9 sie nicht als Bestand führt.

## 0. Unslop: Audit und Direction

**Audit des Bestands** (Goldens `scenario_ph-patient*.png`, `patient_page.dart`): **no slop.** Offen ist nur die leere rechte Hälfte am Rechner; die Seite war bewusst schlank.

**Audit der Lücken** (was ohne Vorgabe entstünde): sieben gleich große Kacheln mit je einem Mini-Diagramm; Ampelfarben für Schmerz und Stimmung; Pfeile „+12 %“ ohne Bezug; bunte Balken je Bewertung; Fortschrittsring für die Phase; Notizen als Sprechblasen; Manny im Leerzustand; Symbol vor jedem Kacheltitel.

**Direction** (aus Brief v3 13 und E-V3-10, nicht neu):
- **Produkt:** Ein Physio sieht in einem Blick, was ein Reha-Patient seit dem letzten Termin gemeldet hat.
- **Charakter:** werkzeughaft, ruhig, dicht.
- **Welt:** Karteikarte der Praxis (`page`, weiße Karten mit Haarlinie, Tinte).
- **Moment:** genau einer, der **Schmerzverlauf** über 30 Tage. Er ist die einzige Grafik der Seite und am Rechner doppelt so breit.
- **Signatur:** Condensed-Zahlen, wo gezählt wird (`physioValue` 26/30).

**Template-Check:** Titel, Reihenfolge und Wörter (Schwellung, Einschränkung, Phase, „besprochen“, „seit dem letzten Termin“) gehören nur zu einer Reha-Praxis. Ein anderes Produkt würde nicht passen.

## 1. Bausteine

| Fläche | Baustein | Neu? |
|---|---|---|
| Kachel | `OverviewTile`: `CuraCard` (Radius 12) in `CuraPressable`; Titel `secondary` 500, optional Kernwert `physioValue`, Zeilen, Chevron 20 dp oben rechts | neu (Zusammensetzung) |
| Schmerzgrafik | `PainBars`: Säulen, Maße nur aus `lib/theme/` (Abschnitt 4.2) | **neu** |
| Wertzeile | `ValueLine`: Wort links `secondary` `text2`, Wert rechts `secondary` 500 `text1`; bricht um | neu (klein) |
| Detail, Notiz, neue Verletzung | `FormPanel` (Sheet am Handy, Seitenpanel 400 bzw. 360 dp am Rechner) | vorhanden |
| Meldung | `WarnMarker`, `NoticeCard`, `CuraDialog`, `CuraSnackbar`, `InfoChip`, `PatientStatusChip` | vorhanden |
| Eingabe, Zeilen | `CuraTextField` (mehrzeilig), `ChoiceRow`, `SettingsRow`, `SecondaryButton`, `PrimaryButton`, `CuraTextButton` | vorhanden |

`OverviewTile`, `PainBars` und `ValueLine` liegen in `lib/ui/components/`. **Keine neuen Icons, Farben, Schriftgrößen oder Abhängigkeiten.** Die Schmerzgrafik ist ein Zeichenbaustein ohne Paket.

## 2. Patientenübersicht (ersetzt den Aufbau aus E-V3-10 8.1)

### 2.1 Rechner ab 1024 dp Fensterbreite und Schrift unter 130 % (Skizze 1280 × 800)
```
 ← Patienten                                                                     48
 Jonas Keller                                  [↻] [ Historie ] [ Plan bearbeiten ]
 Kreuzband · Woche 6 · Phase 2 · Letzter Termin vor 6 Tagen
 (16)
 ┌ Befinden, Motivation, … ›┐ ┌ Schmerz, letzte 30 Tage                         › ┐
 │ ⚑ Warnzeichen: Schmerz … │ │ 3 von 10 heute                                    │
 │ Befinden             gut │ │ Davor 5 am 20. Dez. Höchster Wert 7 am 2. Dez.    │
 │ Motivation          okay │ │ ▆▇▆▅▆▅_▃▅█▄▄▃▃▄▃▂▃▃▂▃▂_▂▃▂▇▄▅▃                    │
 │ …                        │ │ 23. Nov.                                    heute │
 └──────────────────────────┘ └───────────────────────────────────────────────────┘
 ┌ Training seit …        › ┐ ┌ Übungen gut/schlecht  › ┐ ┌ Phase und nächstes … › ┐
 └──────────────────────────┘ └─────────────────────────┘ └────────────────────────┘
 ┌ Fragen des Patienten                            › ┐ ┌ Letzte Notiz           › ┐
 └───────────────────────────────────────────────────┘ └──────────────────────────┘
 ─ ab hier darf gescrollt werden ─
 Verwaltung                                              Zugang
 ┌ Akte · Hauptphysio · Patientendaten ┐                 ┌ Verbunden seit … [Neuen Code] ┐
```
- **Raster:** drei gleiche Spalten. Reihe 1: Kachel 2 (eine Spalte), Kachel 3 (zwei). Reihe 2: Kacheln 4, 5, 6. Reihe 3: Kachel 7 (zwei Spalten), Kachel 8 (eine). So bleibt die Reihenfolge aus PB-3 die Lesereihenfolge, und die Größen sind nicht alle gleich. Kacheln einer Reihe sind gleich hoch.
- **Maße:** ab 1200 dp Fensterbreite Abstand 16, Innenabstand 16; von 1024 bis 1199 dp Abstand 12, Innenabstand 12. Kopf bis Raster 16 bzw. 12.
- **Ohne Scrollen:** Die Kacheln 2 bis 8 enden bei 1280 × 800 **und** 1024 × 768 über der Unterkante, auch wenn alle vier Warngründe offen sind. Mit einer Maßprobe in den App-Schriften gerechnet: Ende bei etwa 692 von 800 dp und 748 von 768 dp (Kernwert mit 24/28 statt 26/30, also bis zu 6 dp mehr). Bei 1024 × 768 ist die Reserve knapp; die Grenzen aus 2.4 sind deshalb verbindlich. Reicht es in der App bei 1024 × 768 nicht, meldet der Umsetzer das zurück, statt Text zu kürzen; Pflicht aus dem Plan ist nur 1280 × 800.
- **Verwaltung und Zugang** stehen darunter in zwei Spalten.

### 2.2 Handy und 840 bis 1023 dp, ebenso ab 130 % Schrift (Skizze 390 × 844)
```
 ← Patienten                                [↻]
 Jonas Keller
 Kreuzband · Woche 6 · Phase 2
 Letzter Termin vor 6 Tagen
 (12)
 [   Historie   ] [ Plan bearbeiten ]      je 48, unter 360 dp und ab 130 % untereinander
 (16)
 Kachel 2 … Kachel 8                        eine Spalte, Abstand 12, Innenabstand 16
 (24)
 Verwaltung · Zugang
```
Eine Spalte, höchstens 640 dp, mittig. Die Leiste steht am Handy (wie E-V3-10 2.1).

### 2.3 Kopf, Verwaltung, Zugang
- **Kopf:** Zurück-Zeile, Name (`titleXL`, Ebene 1), Verletzung · Woche · Phase, letzter Termin. Aktionen: „Übersicht aktualisieren“ (`sync`, 48 dp), „Historie“ und „Plan bearbeiten“ (`SecondaryButton`, 48 dp). Keine Hauptaktion in `ink`, weil keine Aktion wichtiger ist als das Lesen.
- **Kein Warnmarker im Kopf:** Er steht nur noch in Kachel 2, direkt darunter. Zweimal dasselbe Zeichen auf einem Bildschirm wäre doppelt.
- **Status-Chip** nur, wenn er etwas zu tun gibt: „Eingeladen“, „Code abgelaufen“, „Wird gelöscht“, „Zugang gelöscht“. „Verbunden“ steht weiter in der Karte Zugang.
- **Verwaltung** (`heading`, Ebene 2): Zeilen Akte, Hauptphysio, Patientendaten. Die Zeile „Plan“ entfällt; ihr Weg ist der Knopf im Kopf und im Detail von Kachel 6, ihre Zahlen stehen dort.
- **Zugang:** unverändert. Bei „Eingeladen“ und „Code abgelaufen“ steht die Karte **vor** den Kacheln, weil der Code dann das Dringende ist.
- **Platz für Kachel 1** (KI-Kurzbriefing, Ausschnitt 3): **keine leere Fläche, kein Platzhaltertext.**

### 2.4 Regeln für alle Kacheln
- Die **ganze Kachel ist ein Ziel** und öffnet das Detail. In der Kachel gibt es keine weiteren Knöpfe; „besprochen“ und „Notiz“ liegen im Detail (zwei Tipps, keine verschachtelten Ziele).
- **Kein Symbol vor dem Titel, keine Farbe als Wertung.** `leadText` steht nur an der jüngsten Schmerzsäule. Rot nur bei Ladefehlern.
- **Vorschau-Grenzen** unter 130 % Schrift: Frage höchstens zwei Zeilen, Notiz höchstens drei, danach „…“. Ab 130 % steht der Text vollständig, dann aber nur **eine** Frage. Übungsnamen, Phasentitel und Wörter werden nie gekürzt.
- **Zustand ändert die Kachel nie in der Höhe um mehr als ihren Inhalt;** leere Kacheln bleiben an ihrem Platz und bleiben tippbar.
- Hover und Fokus: Fläche `raised` bzw. Ring 3 dp; Druck 0,98.

## 3. Inhalt der Kacheln

| Nr. | Titel | Inhalt in dieser Reihenfolge | Leer |
|---|---|---|---|
| 2 | Befinden, Motivation, Warnzeichen | `WarnMarker` mit allen neuen Gründen (Wortlaut wie Liste) **oder** Zeile „Keine neuen Warnzeichen“; fünf Wertzeilen: Befinden, Motivation, Stimmung, Schwellung, Einschränkung; „Check-up von heute“ / „von gestern“ / „vom 17. Dez.“ | „Noch kein Check-up“ |
| 3 | Schmerz, letzte 30 Tage | Kernwert „**3** von 10 heute“ (sonst „am 19. Dez.“); „Davor 5 am 20. Dez.“ und „Höchster Wert 7 am 2. Dez.“; Grafik; Datum links und rechts | „Noch kein Check-up“ bzw. „Kein Check-up in den letzten 30 Tagen“ |
| 4 | Training seit dem letzten Termin | Kernwert „**5** von 6 Tagen“; „Streak 12 Tage“; „2 übersprungen: Material fehlte, Schmerz“ | „**0** von 6 Tagen“ (das ist ein Wert, kein Leerzustand) |
| 5 | Übungen gut/schlecht | bis zu drei Übungen, je Zeile Name und häufigste **schlechteste** Bewertung („2× Schmerz“); „und 4 weitere“ | „Noch keine Bewertung“ |
| 6 | Phase und nächstes Ziel | Kernwert „Phase 2 von 3“; Titel der Phase (`body`); „Woche 6, geplant bis Woche 8“; „Nächstes Ziel: {Titel der nächsten Phase}“ | „Noch keine Phase im Plan“ |
| 7 | Fragen des Patienten | Kernwert „**2** offen“; die zwei ältesten offenen Fragen | „Keine offenen Fragen“ |
| 8 | Letzte Notiz | Text der neuesten Notiz; „Anna Meyer · 16. Dez.“ | „Noch keine Notiz“ |

**Festlegungen:**
- **Wörter** für Befinden, Motivation, Stimmung (sehr schlecht bis sehr gut) sowie Schwellung und Einschränkung (keine, leicht, deutlich, stark) sind **dieselben wie im Check-up des Patienten**. Stimmung steht als Wort, nie als Zahl.
- **Kachel 2:** Mehrere `mood_low_streak` mit gleicher `trigger_checkup_id` sind eine Meldung. Ein unbekannter Grund zeigt „Warnzeichen“ ohne Zusatz, wird also nie verschwiegen.
- **Kachel 4, Zählung:** Der Termintag zählt nicht mit; „von 6 Tagen“ stimmt so mit „vor 6 Tagen“ im Kopf überein. Termin heute: „Letzter Termin war heute“ statt eines Verhältnisses. Ohne Physio-Termin heißt der Titel „Training seit der Verbindung“. Beginnt die Verletzung nach dem letzten Termin, heißt er „Training seit Beginn der Verletzung“ (Annahme).
- **Kachel 4, Streak:** Zahl vom Gerät des Patienten (O-31). Ist die letzte Einheit älter als gestern, steht der Stand dabei: „Streak 12 Tage, Stand 17. Dez.“. So wirkt ein alter Wert nicht aktuell. Ohne Wert entfällt die Zeile.
- **Kachel 5, Reihenfolge:** Anzahl Schmerz, dann Anzahl schwer (je absteigend), dann Name. Zeitraum: letzte 30 Tage der aktiven Verletzung (offene Entscheidung 3). „leicht“ und „passend“ stehen nur, wenn die Übung weder Schmerz noch schwer hat; dann steht die häufigere, bei Gleichstand „passend“.
- **Kachel 6:** „geplant bis Woche N“ ist die Summe der geplanten Wochen bis einschließlich der aktuellen Phase. Liegt die Woche darüber, bleibt der Satz sachlich gleich („Woche 10, geplant bis Woche 8“), ohne Warnsymbol. Fehlt eine geplante Wochenzahl, steht nur „Woche 6“. Letzte Phase: „Letzte Phase im Plan“ statt „Nächstes Ziel“. Phasen ohne aktuelle: Kernwert entfällt, Text „Keine aktuelle Phase“. Frühere Phasen heißen nirgends „geschafft“.
- **Kachel 7** zeigt offene Fragen **aller** Verletzungen des Patienten. Beim Verletzungswechsel geht keine Frage verloren.
- **Kachel 8** zeigt die neueste Notiz des Patienten, auch aus einer früheren Verletzung; dann steht deren Name dabei („Anna Meyer · 16. Dez. · Kreuzband“). Ebenso in der Liste.
- **Kacheln 2 bis 6** zeigen nur die **aktive** Verletzung (Zählweise je Verletzung, N-16). Ausnahme: offene Warnzeichen erscheinen immer, wie in der Patientenliste.
- **Inhalte aus dem Manny-Chat erscheinen nirgends.**

### 3.1 Patient noch nicht verbunden oder Zugang gelöscht
Statt fünf leerer Kacheln (2, 3, 4, 5, 7) steht **eine** `NoticeCard info` über die volle Breite. Kacheln 6 und 8 bleiben.
- Eingeladen, Code abgelaufen: „Noch keine Daten von {Vorname}“, „Check-ups, Trainings und Fragen erscheinen hier, sobald {Vorname} verbunden ist.“
- Zugang gelöscht, wird gelöscht: „Keine Daten vom Patienten“, „Der Patient hat seinen Zugang gelöscht. Plan, Akte und Notizen bleiben in der Praxis.“

### 3.2 Warnzeichen als gesehen (`seen_at`, O-11)
- Gesehen gilt, sobald **Kachel 2 erfolgreich geladen und angezeigt** ist. Kein Knopf, keine Rückfrage, keine Meldung.
- Für diesen Besuch bleiben Marker und Gruppe „Neu“ stehen. Beim nächsten Öffnen oder nach „Übersicht aktualisieren“ steht „Keine neuen Warnzeichen“. In der Liste verschwindet der Marker beim nächsten Laden, **für alle Physios der Praxis** (offene Entscheidung 1).
- **Nur was angezeigt wurde, gilt als gesehen.** Trifft zwischen Laden und Markieren ein neues Warnzeichen ein, bleibt es neu (technischer Hinweis 1).
- Schlägt das Markieren fehl, erscheint nichts; der Marker bleibt und der nächste Besuch versucht es erneut.

## 4. Details (alle als `FormPanel`, Titel = Kacheltitel)

Untertitel des Panels ist der Name des Patienten. Abschnitte tragen `heading` (Ebene 2), Zeilen trennt eine Haarlinie, keine Karte in der Karte. Lange Listen zeigen zuerst die genannte Zahl, dann „Alle anzeigen“ (`SecondaryButton`). Datumsform „Mo, 21. Dez.“, neueste zuerst.

### 4.1 Kachel 2
1. **„Neu“** und **„Schon gesehen“** (höchstens fünf, dann „Alle anzeigen“). Je Meldung: `flag` 16 dp, Grund `bodyStrong`, darunter `secondary`:
   - Schmerz hoch: „8 von 10 · Mo, 21. Dez.“
   - Schmerz gestiegen: „von 3 auf 7 zum Vortag · Mo, 21. Dez.“
   - Schwellung stark: „Mo, 21. Dez.“
   - Stimmung niedrig: „mindestens 5 Tage in Folge · Mo, 21. Dez.“; bei zusammengefasster Meldung alle Tage („19. Dez., 20. Dez. und 21. Dez.“). Darunter: „Der Patient sieht diese Meldung nicht.“
2. **„Verlauf“:** je Check-up-Tag eine Zeile: Datum `bodyStrong`, darunter „Befinden gut · Motivation okay · Stimmung gut“ und „Schwellung leicht · Einschränkung keine“. Zuerst 7 Tage, „Alle anzeigen“ bis 30 Tage.

Nur hier stehen Messwerte zum Warnzeichen; Marker und Liste bleiben ohne Zahl. **Kein Hilfstext, keine Empfehlung, keine Wertung.**

### 4.2 Kachel 3 und `PainBars`
- **Säulen:** 30 Plätze, ein Tag je Platz, rechts heute. Höhe proportional zu 0 bis 10, Grundlinie Haarlinie in `control`. Farbe `control`, der jüngste Eintrag `leadText`. Radius 2 oben. Lücke 4 dp, unter 300 dp Breite 2 dp; alle Säulen gleich breit. In der Kachel mindestens 48 dp hoch (Handy) bzw. 72 dp (Rechner; füllt die Reihe bis 120 dp), im Detail 160 dp.
- **Schmerz 0** ist ein 2 dp hoher Strich, **kein Check-up** ein leerer Platz. Der Unterschied steht im Detail auch als Satz.
- **Keine Schwellenlinie, keine Warnfarbe, kein Tooltip, keine Animation.** Hilfslinien bei 5 und 10 mit Zahl (`meta`, `text2`) nur im Detail.
- **Detail:** Grafik, „24 von 30 Tagen mit Check-up. Leere Plätze sind Tage ohne Check-up.“, dann „Alle Werte“ als Liste Datum links, Zahl rechts. Sie ist die Textfassung der Grafik.

### 4.3 Kachel 4
Verhältnis und Streak wie in der Kachel, dann **„Übersprungen“** (Übung `bodyStrong`; „Material fehlte · Mo, 21. Dez.“, ohne Grund „ohne Angabe“) und **„Trainingstage“** (Datum; „3 von 4 Übungen · gut“; ohne Check-up nach der Einheit nur die Übungen). Tage ohne Training stehen nicht in der Liste.

### 4.4 Kachel 5
„Letzte 30 Tage“ (`secondary`), dann alle Übungen in der Reihenfolge der Kachel: Name `bodyStrong`, darunter nur vorhandene Werte „1× Schmerz · 2× schwer · 4× passend“, dazu „Gewicht erhöht: 2×“. Kein Balken, keine Farbe.

### 4.5 Kachel 6
Phasen in Reihenfolge: Nummer Condensed, Titel, „4 Wochen · 5 Übungen“, bei der aktuellen der Marker „aktuelle Phase“ (Bestand, `leadText`). Fuß: `SecondaryButton` „Plan bearbeiten“. Leer: „Noch keine Phase im Plan“ mit demselben Knopf.

### 4.6 Kachel 7: Fragen, „besprochen“
- Oben `secondary`: „Der Patient sieht, wenn eine Frage besprochen ist. Antworten kannst du hier nicht.“
- **„Offen“** (älteste zuerst): Text vollständig (`body`), „Gestellt am 9. Okt.“, `SecondaryButton` „Als besprochen markieren“ (48 dp).
- **„Besprochen“** (neueste zuerst, fünf, dann „Alle anzeigen“): Text, „Besprochen am 13. Okt. von Anna Meyer“, `CuraTextButton` „Wieder öffnen“ (48 dp). Das ist zugleich das Rückgängig; keine Snackbar im Panel.
- **Speichern:** Knopf „Wird gespeichert“ mit Ring, nur diese Zeile ist gesperrt. Danach wandert sie in die andere Gruppe, Ansage „Als besprochen markiert“ bzw. „Wieder offen“; Fokus auf den Knopf der nächsten offenen Frage, ohne weitere auf die Überschrift „Besprochen“. Kachel und Zahl stimmen sofort.
- **Fehler:** unter der Frage „Konnte nicht gespeichert werden“ mit `alertTriangle`; die Frage bleibt in ihrer Gruppe, der Knopf ist wieder aktiv.
- Keine Sprechblasen, kein Antwortfeld, keine Verbindung zu „Chats“.

### 4.7 Kachel 8: Notizen
```
 Notizen                                   ✕
 Jonas Keller
 Neue Notiz                                   Label
 [ mehrzeiliges Feld, ≥ 92 dp, bis 8 Zeilen ]
 Alle Physios deiner Praxis sehen die Notiz, der Patient nicht.
 Nach dem Speichern lässt sie sich nicht ändern.
 (24)
 Bisherige Notizen
 Kniebeuge sauber. Treppe abwärts noch …      body, vollständig
 Anna Meyer · 16. Dez.                        secondary
 [        Notiz speichern        ]            PrimaryButton 56, fest im Fuß
```
- Anfangsfokus: Überschrift des Panels, nicht das Feld (am Handy soll die Tastatur beim Lesen nicht aufspringen).
- „Notiz speichern“ ist deaktiviert (fokussierbar, Hinweis „Schreib zuerst eine Notiz“), solange nach dem Trimmen nichts übrig bleibt; geschützte Leerzeichen und `\v` zählen als leer. Höchstens 2000 Zeichen (offene Entscheidung 4); Zähler erst ab 1800, darüber „Zu lang: 12 Zeichen zu viel“.
- **Speichern:** „Wird gespeichert“ mit Ring, Feld schreibgeschützt, Panel nicht schließbar. Erfolg: Panel schließt, Snackbar „Notiz gespeichert“, Fokus auf Kachel 8, die die neue Notiz zeigt.
- **Fehler:** `NoticeCard error` im Panel „Notiz konnte nicht gespeichert werden“, „Deine Eingaben bleiben erhalten.“, „Nochmal versuchen“. Eine Wiederholung legt keine zweite Notiz an.
- **Schließen mit Text:** „Änderungen verwerfen?“ (Bestand). Zeilenumbrüche der Notiz bleiben sichtbar. Unbekannter Autor: „Physio der Praxis“.

## 5. Historie (PB-G)

**Eigene Seite** (Vollbild am Handy ohne Leiste wie Akte, Rechner mit Seitenleiste), eine Spalte, höchstens 640 dp. Kopf: Zurück mit Patientenname, „Historie“ (Ebene 1), Name `secondary`, `SecondaryButton` „Neue Verletzung“ (Handy unter dem Kopf volle Breite, Rechner rechts oben).

Je Verletzung eine Karte, neueste zuerst; die ganze Karte öffnet das Detail:
```
 Kreuzband                                 aktiv  ›    heading, InfoChip „aktiv“ (play)
 seit 3. Nov. · 50 Tage
 Trainingstreue        31 von 50 Tagen (62 %)
 Schmerz               zuerst 7, zuletzt 3
 Phasen                2 von 3
 Notizen               4
```
- Abgeschlossen: „3. Nov. bis 19. Dez. · 47 Tage“, ohne Chip. Beginn- und Abschlusstag zählen mit. Bei Jahreswechsel tragen beide Daten das Jahr.
- **Trainingstreue:** Tage mit mindestens einer erledigten Übung geteilt durch Kalendertage (O-30); bei der aktiven Verletzung bis heute, nie über 100 %. „von 50 Tagen“ nennt den Bezug, damit der Wert nicht als Anteil geplanter Trainings gelesen wird.
- Fehlende Daten: „keine Trainings“, „kein Check-up“, „kein Plan“, „keine“. Nach „Alles löschen“ zusätzlich im Kopf der Liste: „Trainings und Check-ups hat der Patient gelöscht.“
- **Detail** (`FormPanel`, Titel = Verletzung): Zeitraum, „Verletzung oder OP am 12. Nov.“; **„Schmerzverlauf“** als `PainBars` (bis 60 Tage je Tag; länger je Woche der höchste Wert, mit diesem Satz darunter) samt „Zuerst 7, zuletzt 3, höchster Wert 8 am 5. Nov.“; **„Phasen“** (Nummer, Titel, Wochen); **„Notizen“** (Text, Autor, Datum). Nur lesen.

## 6. Neue Verletzung

**Panel „Neue Verletzung“** aus der Historie, Muster „Neuer Patient“: Verletzung (Anfangsfokus), Plan-Vorlage, **Datum der Verletzung oder OP** (vorbelegt „Heute“, Hilfe „Ab diesem Datum zählt Woche 1.“). Pflicht: Verletzung oder Vorlage. Über dem Knopf: „Kreuzband wird heute abgeschlossen.“ Knopf `PrimaryButton` „Neue Verletzung anlegen“, deaktiviert (fokussierbar) mit „Gib eine Verletzung ein oder wähle eine Vorlage“.

**Rückfrage**, weil es nicht umkehrbar ist und beim Patienten den Plan tauscht (`CuraDialog`, Anfangsfokus „Abbrechen“):
> **Kreuzband abschließen?**
> Der bisherige Plan bleibt in der Historie und lässt sich nicht mehr ändern. Der Patient sieht ab jetzt den neuen Plan. Ein Check-up von heute zählt zur neuen Verletzung.
> „Neue Verletzung anlegen“ · „Abbrechen“

- **Läuft:** „Wird angelegt“ mit Ring, Panel nicht schließbar, kein zweiter Aufruf.
- **Erfolg:** Rückkehr zur Übersicht, Fokus auf den Namen, Snackbar „Neue Verletzung angelegt“. Kacheln zeigen die neue Verletzung; Kachel 2 und 3 zeigen gegebenenfalls schon den heutigen Check-up (Wechseltag). Offene Fragen bleiben.
- **Fehler oder offline:** `NoticeCard error` im Panel „Neue Verletzung konnte nicht angelegt werden“, „Deine Eingaben bleiben erhalten.“, „Nochmal versuchen“ (gleiche Anfrage).
- **Inzwischen gewechselt** (andere Person, anderes Fenster): „Die Verletzung wurde inzwischen gewechselt“, „Lade die Historie neu, bevor du eine weitere anlegst.“, „Neu laden“.
- **Wechseltag ist immer heute;** ein anderes Datum ist nicht wählbar.
- Bei „Wird gelöscht“ und „Zugang gelöscht“ fehlt „Neue Verletzung“ (Annahme).

**Ohne aktive Verletzung:** Dieser Zustand entsteht in L7 nicht, solange „Abschließen ohne neue“ nicht gebaut wird (offene Entscheidung 2). Er muss trotzdem fehlerfrei erscheinen:
- Kopf „Keine aktive Verletzung“ (Bestand); statt der Kacheln 2 bis 6 eine `NoticeCard info` „Keine aktive Verletzung“, „Frühere Verletzungen stehen in der Historie.“, Aktion „Historie öffnen“. Kacheln 7 und 8 bleiben nutzbar; eine Notiz gehört dann zur zuletzt begonnenen Verletzung. „Plan bearbeiten“ und „Patientendaten“ fehlen.
- **`ask_physio` in der Lücke:** Die Frage des Patienten wird angenommen und der zuletzt begonnenen Verletzung zugeordnet (wie Check-ups, Regel F3). Der Physio sieht sie in Kachel 7. Eine Wiederholung derselben Frage ist Erfolg. Der Patient sieht nichts Neues.

## 7. Zustände

| Zustand | Darstellung |
|---|---|
| Erstes Laden | Kopf, Verwaltung und Zugang erscheinen, sobald sie da sind; Kacheln als statische Flächen in `raised` am endgültigen Platz mit Mindesthöhe 120 dp (kein Springen des Rasters); nach 300 ms ein Ring mit „Übersicht wird geladen“ (eine Live-Region, nicht je Kachel) |
| Patient lädt nicht, nicht gefunden | wie E-V3-10 8.1 |
| Alle Kacheln laden nicht | eine `NoticeCard error` statt des Rasters: „Übersicht konnte nicht geladen werden“ bzw. „Keine Verbindung“, „Nochmal versuchen“; Verwaltung bleibt bedienbar |
| Eine Kachel lädt nicht | Titel bleibt, `alertTriangle` und „Konnte nicht geladen werden“, darunter „Nochmal versuchen“ als Text; Tipp auf die Kachel lädt sie neu statt das Detail zu öffnen |
| Aktualisieren | Ring im Knopf, Inhalt bleibt; Ansage „Übersicht aktualisiert“. Lädt auch nach Rückkehr aus Plan, Akte und Historie; kein Polling |
| **Nicht aktuell** (Aktualisieren scheitert) | Inhalt bleibt, darüber `NoticeCard stale` „Nicht aktuell. Stand: 10:42“, „Die Übersicht konnte nicht aktualisiert werden.“, „Nochmal versuchen“. In diesem Fall darf die Seite scrollen |
| Offline beim Schreiben | Fehler am Ort der Aktion, Eingaben bleiben; keine Warteschlange, kein Zwischenspeicher über das Neuladen der Seite hinaus (E-V3-10 1.5) |
| Sitzung läuft ab | Anmeldung über der Seite, Text der Notiz bleibt (E-V3-10, Entscheidung 6) |
| Historie: Laden, Fehler | „Historie wird geladen“; `NoticeCard error` „Historie konnte nicht geladen werden“ |

## 8. Responsives Verhalten und Accessibility

| Fenster | Verhalten |
|---|---|
| 320 × 568 | Kopf-Knöpfe untereinander; Kachel-Innenbreite 256; Säulenlücke 2 dp; Name und Bewertung in Kachel 5 brechen in zwei Zeilen |
| 360 und 390 × 844 | eine Spalte, Kopf-Knöpfe nebeneinander |
| 840 bis 1023 | Seitenleiste, eine Spalte bis 640 dp, Details als Seitenpanel 360 dp |
| 1024 × 768 | drei Spalten mit 12er-Maßen, ohne Scrollen bis Kachel 8 |
| 1280 × 800 | drei Spalten mit 16er-Maßen, ohne Scrollen bis Kachel 8 |
| 130 bis 200 % | immer eine Spalte, auch am Rechner; dann wird gescrollt. Fester Fußknopf im Panel wandert ans Ende des Inhalts. Wertzeilen stehen untereinander, sobald Wort und Wert nicht in eine Zeile passen |

- **Semantik:** Kacheln als Liste mit dem Namen „Übersicht“. Jede Kachel ist **ein** Knopf mit zusammengesetztem Label, Beispiel: „Schmerz, letzte 30 Tage. 3 von 10 heute. Davor 5 am 20. Dezember. Höchster Wert 7 am 2. Dezember. Details öffnen“. Monate ausgeschrieben vorgelesen. Warnzeichen stehen im Label von Kachel 2 zuerst.
- `PainBars` ist für den Screenreader ausgeblendet; die Sätze und die Liste „Alle Werte“ tragen den Inhalt.
- **Tastatur:** Zurück, Aktualisieren, Historie, Plan bearbeiten, Kacheln 2 bis 8, Verwaltung, Zugang. Enter und Leertaste öffnen, Esc schließt, der Fokus kehrt zur Kachel zurück. Kein Pfeiltasten-Raster. In langen Details ist der Inhalt mit Pfeil- und Bildtasten scrollbar.
- **Hoher Kontrast:** Säulen `text1`, jüngste zusätzlich mit 3 dp Strich unter der Grundlinie, damit sie nicht nur an der Farbe erkennbar ist (dieser Strich steht in allen Themen).
- **Bewegung reduzieren:** Details erscheinen sofort, Zeilen wechseln die Gruppe ohne Animation. Säulen wachsen nie.
- **Dokumenttitel:** „Jonas Keller · Patienten · CuraOne Physio“ (Bestand), „Historie · Jonas Keller · CuraOne Physio“.

## 9. Texte (`lib/l10n/strings_physio_de.dart`)

**Bestand, unverändert nutzen:** Warngründe und „Warnzeichen: …“, „Letzter Termin …“, „Keine aktive Verletzung“, „Keine Verbindung“, „Nochmal versuchen“, „Deine Eingaben bleiben erhalten.“, „Änderungen verwerfen?“, „Wird gespeichert“, „Wird angelegt“, „Neu laden“, „Alle anzeigen“, „aktuelle Phase“, Felder aus „Neuer Patient“, „Ab diesem Datum zählt Woche 1.“ Die Skalenwörter kommen aus derselben Quelle wie im Check-up (kein zweiter Wortlaut).

**Neu, alle [Vorschlag]:** sämtliche in Anführungszeichen stehenden Wortlaute der Abschnitte 2 bis 7, die nicht oben als Bestand stehen. Zusätzlich:

| Ort | Wortlaut |
|---|---|
| Kopf | „Übersicht aktualisieren“, „Historie“, „Plan bearbeiten“, „Verwaltung“ |
| Einzahl | „1 von 1 Tag“, „Streak 1 Tag“, „und 1 weitere“, „1 offen“, „1 Tag“ |
| Kachel 4 | „{N} übersprungen: {Gründe}“; Gründe „Zeit“, „Schmerz“, „Material fehlte“, „Anderes“, „ohne Angabe“ |
| Screenreader | „Übersicht“, „Details öffnen“, „Übersicht aktualisiert“ |

Regeln: Satzschreibung, kein „!“, kein Emoji, kein Punkt hinter Titeln, Labels, Knöpfen und Werten; Sätze mit Punkt; Datum mit Abkürzungspunkt bekommt keinen zweiten Punkt.

## 10. Unslop-Vorgaben je Durchgang

1. **Abstände:** 4, 8, 12, 16, 24; Kachel innen 16 (12 von 1024 bis 1199 dp), Titel zu Inhalt 4 bis 8, zwischen Abschnitten 24.
2. **Farbe:** neutrale Rampe; `leadText` nur an der jüngsten Säule, am Marker „aktuelle Phase“ und in der Snackbar-Aktion (E-V3-10a Nr. 4); `error` nur bei Ladefehlern.
3. **Icons:** vorhandenes Set, 20 dp, inline 16 dp; kein Symbol vor Kacheltiteln.
4. **Texte:** Abschnitt 9; jeder Vergleich nennt seinen Bezug („Davor 5 am 20. Dez.“).
5. **Typografie:** `physioValue`, `heading`, `body`, `bodyStrong`, `secondary`, `meta`; Gewichte 400 bis 600; tabellarische Ziffern.
6. **Layout:** drei Reihen mit wechselnder Breite, eine Hauptgrafik.
7. **Details:** Radius Karte 12, Knopf und Feld 10, Marker 6, Säule 2; keine Karte in der Karte.
8. **Visuals:** nur `PainBars`; kein Manny, keine Illustration.
9. **Motion:** Panel 200 ms, Druck 120 ms, eine Kurve; Grafik statisch.

## 11. UI-Akzeptanzkriterien

**Aufbau**
- UI-L7-1: Ab 1024 dp Fensterbreite und unter 130 % Schrift stehen die Kacheln dreispaltig: Reihe 1 Kachel 2 und 3 (3 doppelt breit), Reihe 2 Kachel 4, 5, 6, Reihe 3 Kachel 7 (doppelt breit) und 8. Sonst eine Spalte in der Reihenfolge 2 bis 8, höchstens 640 dp.
- UI-L7-2: Bei 1280 × 800 und 1024 × 768 (Schrift 100 %) liegt die Unterkante aller Kacheln 2 bis 8 ohne Scrollen im Fenster, geprüft mit vier offenen Warngründen, drei Übungen plus „weitere“, zwei zweizeiligen Fragen und dreizeiliger Notiz.
- UI-L7-3: Der Kopf zeigt Zurück, Name (Ebene 1), Verletzung · Woche · Phase, letzten Termin, „Übersicht aktualisieren“, „Historie“ und „Plan bearbeiten“ (je ≥ 48 dp); er zeigt keinen Warnmarker und bei „Verbunden“ keinen Status-Chip.
- UI-L7-4: „Verwaltung“ enthält Akte, Hauptphysio und Patientendaten mit dem Verhalten aus L6; „Zugang“ steht darunter, bei „Eingeladen“ und „Code abgelaufen“ vor den Kacheln.
- UI-L7-5: Für Kachel 1 gibt es weder eine Fläche noch einen Text.
- UI-L7-6: Jede Kachel ist genau ein Ziel mit einem zusammengesetzten Label, öffnet bei Tipp, Enter und Leertaste ihr Detail und enthält keinen weiteren Knopf.

**Kacheln**
- UI-L7-7: Kachel 2 zeigt zuerst den Marker mit allen neuen Gründen oder „Keine neuen Warnzeichen“, dann Befinden, Motivation, Stimmung, Schwellung und Einschränkung als Wörter des Check-ups, dann den Tag des Check-ups.
- UI-L7-8: Drei `mood_low_streak` mit gleicher `trigger_checkup_id` ergeben einen Grund in der Kachel und eine Meldung mit drei Tagen im Detail; das Detail nennt „Der Patient sieht diese Meldung nicht.“
- UI-L7-9: Ein unbekannter Warngrund erscheint als „Warnzeichen“.
- UI-L7-10: Kachel 3 nennt den jüngsten Wert mit Tag, den vorherigen mit Datum und den höchsten mit Datum; die Grafik hat 30 Plätze, unterscheidet Schmerz 0 (Strich) von „kein Check-up“ (leer) und hebt nur den jüngsten Wert hervor (`leadText` **und** Strich).
- UI-L7-11: Kachel 4 zeigt „N von M Tagen“ mit M = Tage seit dem letzten Physio-Termin ohne den Termintag, Streak und übersprungene Übungen mit Gründen; geprüft sind Termin heute, kein Termin und Verletzungsbeginn nach dem Termin.
- UI-L7-12: Ist die letzte Einheit älter als gestern, trägt der Streak „Stand {Datum}“.
- UI-L7-13: Kachel 5 zeigt höchstens drei Übungen, zuerst die mit den meisten Schmerz-, dann schwer-Bewertungen, und „und N weitere“.
- UI-L7-14: Kachel 6 zeigt „Phase N von M“, Titel, Woche und den Titel der nächsten Phase; in der letzten Phase „Letzte Phase im Plan“; ohne Phasen „Noch keine Phase im Plan“; ohne aktuelle Phase „Keine aktuelle Phase“. Überschrittene Wochen tragen keine Warnfarbe und kein Warnsymbol.
- UI-L7-15: Kachel 7 zählt offene Fragen aller Verletzungen und zeigt die zwei ältesten; Kachel 8 zeigt die neueste Notiz mit Autor und Datum, bei einer früheren Verletzung mit deren Namen.
- UI-L7-16: Jede Kachel hat ihren Leertext aus Abschnitt 3 und bleibt tippbar.
- UI-L7-17: Nicht verbundene Patienten und solche mit gelöschtem Zugang sehen statt der Kacheln 2, 3, 4, 5, 7 eine Hinweiskarte nach 3.1; Kachel 6 und 8 stehen.
- UI-L7-18: Unter 130 % Schrift endet die Vorschau einer Frage nach zwei, einer Notiz nach drei Zeilen; ab 130 % ist nichts gekürzt.

**Gesehen**
- UI-L7-19: Nach erfolgreichem Anzeigen von Kachel 2 wird `seen_at` gesetzt; der Marker bleibt für diesen Besuch, danach zeigen Übersicht und Liste ihn nicht mehr.
- UI-L7-20: Lädt Kachel 2 nicht, wird nichts als gesehen gesetzt; ein nach dem Laden eingetroffenes Warnzeichen bleibt neu; ein Fehler beim Setzen erzeugt keine Meldung.

**Details**
- UI-L7-21: Details öffnen unter 840 dp als Sheet, darüber als Seitenpanel; Esc, X und Scrim schließen; der Fokus kehrt zur Kachel zurück.
- UI-L7-22: Das Detail von Kachel 2 trennt „Neu“ und „Schon gesehen“, nennt je Meldung Grund, Wert (Schmerz) und Tag und zeigt den Verlauf je Tag (7, dann bis 30 Tage).
- UI-L7-23: Das Detail von Kachel 3 zeigt die Grafik mit Linien bei 5 und 10, den Satz zu Tagen mit Check-up und alle Werte als Liste.
- UI-L7-24: Das Detail von Kachel 4 listet übersprungene Übungen mit Grund und Tag sowie Trainingstage mit Bewertung; das von Kachel 5 alle Übungen mit Anzahl je Bewertung und „Gewicht erhöht“; das von Kachel 6 alle Phasen mit „aktuelle Phase“ und „Plan bearbeiten“.

**Fragen und Notizen**
- UI-L7-25: Offene Fragen stehen zuerst mit „Als besprochen markieren“, besprochene mit Datum, Name und „Wieder öffnen“; beides wirkt sofort auf die Zahl der Kachel.
- UI-L7-26: Während des Speicherns ist nur die betroffene Frage gesperrt; bei Fehler bleibt sie in ihrer Gruppe mit „Konnte nicht gespeichert werden“; nach Erfolg liegt der Fokus nach 4.6.
- UI-L7-27: Es gibt kein Antwortfeld, keine Sprechblase und keinen Verweis auf Chats.
- UI-L7-28: „Notiz speichern“ ist ohne Text (auch nur Leerzeichen, geschützte Leerzeichen, `\v`) deaktiviert und fokussierbar; der Hinweis nennt, wer die Notiz sieht und dass sie nicht änderbar ist.
- UI-L7-29: Nach dem Speichern schließt das Panel, „Notiz gespeichert“ erscheint, Kachel 8 zeigt die neue Notiz; bei Fehler bleibt der Text, eine Wiederholung erzeugt keine Dublette; Schließen mit Text fragt nach.
- UI-L7-30: Das Öffnen der Notizen öffnet am Handy keine Tastatur.

**Historie und neue Verletzung**
- UI-L7-31: Die Historie zeigt je Verletzung Zeitraum, Dauer in Tagen, Trainingstreue (Tage und Prozent), Schmerz zuerst und zuletzt, Phasen und Anzahl Notizen; die aktive steht zuerst mit „aktiv“ (Wort und Symbol).
- UI-L7-32: Das Detail zeigt Schmerzverlauf (über 60 Tage je Woche der höchste Wert, mit Satz), Phasen und Notizen, ohne Bearbeiten.
- UI-L7-33: „Neue Verletzung“ verlangt Verletzung oder Vorlage, belegt das Datum mit heute vor, nennt die abzuschließende Verletzung und fragt vor dem Anlegen mit dem Dialog aus Abschnitt 6 (Anfangsfokus „Abbrechen“).
- UI-L7-34: Nach Erfolg zeigt die Übersicht die neue Verletzung; ein Check-up von heute erscheint dort; offene Fragen bleiben; die alte Verletzung steht abgeschlossen in der Historie.
- UI-L7-35: Ein doppelter Tipp erzeugt einen Aufruf; bei Fehler bleiben die Eingaben; ein zwischenzeitlicher Wechsel zeigt „Die Verletzung wurde inzwischen gewechselt“ und legt nichts an.
- UI-L7-36: Ohne aktive Verletzung erscheint die Seite nach Abschnitt 6 ohne Fehler; Kachel 7 zeigt auch in der Lücke gestellte Fragen.

**Zustände und Querschnitt**
- UI-L7-37: Beim Laden stehen Platzhalter an den endgültigen Plätzen und nach 300 ms ein einziger Ring mit „Übersicht wird geladen“.
- UI-L7-38: Fällt eine Kachel aus, bleiben die anderen nutzbar und ein Tipp auf die betroffene lädt sie neu; fallen alle aus, steht eine Fehlerkarte und die Verwaltung bleibt bedienbar.
- UI-L7-39: Scheitert das Aktualisieren, bleibt der Inhalt mit „Nicht aktuell. Stand: {Uhrzeit}“ stehen.
- UI-L7-40: Bei 320, 360 und 390 dp, 130 % und 200 % Schrift gibt es kein horizontales Scrollen, nichts ist abgeschnitten und jede Aktion ist erreichbar; Grenzfälle 839/840, 1023/1024 und 1199/1200 dp sind geprüft.
- UI-L7-41: Alle Funktionen sind per Tastatur in der Reihenfolge aus Abschnitt 8 erreichbar, mit 3 dp Fokusring; nichts verlangt Hover, Ziehen oder Langdruck.
- UI-L7-42: `PainBars` ist für den Screenreader ausgeblendet; jeder gezeigte Wert steht als Text im Kachellabel oder in „Alle Werte“.
- UI-L7-43: Text erreicht ≥ 4,5:1, Säulen und Ränder ≥ 3:1 in Hell, Dunkel und Hohem Kontrast.
- UI-L7-44: Unslop: kein Verlauf, Glow, Blur, Emoji oder Ausrufezeichen, keine Gewichte über 600, keine Versalien mit Sperrung, kein Rot oder Grün als Wertung, kein Kupfer, kein Manny, keine zweite Grafik auf der Übersicht, kein Symbol vor Kacheltiteln, keine Karte in der Karte.
- UI-L7-45: Inhalte des Manny-Chats erscheinen auf keiner Fläche; alle Texte stehen in `strings_physio_de.dart`, Maße in `lib/theme/`.
- UI-L7-46: Goldens (nach Nutzerfreigabe): Übersicht gefüllt, mit allen Warngründen, leer, eingeladen, Zugang gelöscht, eine Kachel Fehler, alle Fehler, nicht aktuell, laden; sieben Details; Frage speichert und Fehler; Notiz leer, gefüllt, Fehler; Historie (eine, mehrere, Fehler) und Detail; neue Verletzung (leer, gültig, Dialog, Fehler, gewechselt); ohne aktive Verletzung. Je Handy und 1280; Übersicht zusätzlich 320, 1024, dunkel, Hoher Kontrast, 130 % und 200 %.

## 12. Abweichungen, Annahmen, offene Entscheidungen

**Abweichungen (zur Freigabe):**
- (a) **Marker und Chip „Verbunden“ nicht mehr im Kopf** (E-V3-10 8.1, UI-L6-35): stehen in Kachel 2 und Zugang.
- (b) **Zeile „Plan“ wird zum Knopf im Kopf** (E-V3-10 8.1, UI-L6-36): Unter sieben Kacheln wäre der häufigste Weg am Handy zu weit unten.
- (c) **Eine Karte statt fünf leerer Kacheln** für nicht verbundene Patienten (PB-B AK 1 verlangt die Kacheln; gemeint sind Patienten mit Daten).
- (d) **Kachel 5 mit Textzeilen statt Chips mit Symbol** (Brief v2 7.9): Das Mockup nutzte die Warnfahne für „schwer“; sie gehört allein den Warnzeichen.
- (e) **Jüngste Säule `leadText` statt `lead`** (Brief v3 13): im dunklen Thema deutlicher.
- (f) **Kachel 8 heißt „Letzte Notiz“** statt „Notiz vom letzten Termin“ (PB-3): Die neueste Notiz muss nicht vom letzten Termin stammen.
- (g) **Kachel 3 heißt „Schmerz, letzte 30 Tage“** statt „Schmerz-Trend“; sie zeigt Werte, sie bewertet keinen Trend.
- (h) **„besprochen“ und „Notiz“ nur im Detail**, damit eine Kachel genau ein Ziel bleibt.
- (i) **E-V3-10a Nr. 8 (einspaltig) endet mit L7** ab 1024 dp.

**Annahmen:** Training, Schmerz und Bewertungen gelten je aktiver Verletzung; offene Warnzeichen, Fragen und Notizen je Patient. Der Termintag zählt nicht. Trainingstreue nach Kalendertagen (O-30), Streak vom Gerät (O-31). Notizen sind nicht änderbar (O-26). Neue Verletzung nur bei „eingeladen“ und „verbunden“.

**Offene Entscheidungen (Empfehlung zuerst):**
1. **Wann gilt ein Warnzeichen als gesehen?** Beim Öffnen der Übersicht (Empfehlung; entspricht O-11) oder erst über einen Knopf „Als gesehen markieren“. *Auswirkung:* Beim Öffnen verschwindet der Marker auch für den Hauptphysio, wenn nur eine Vertretung kurz hineingesehen hat; im Detail bleibt die Meldung sichtbar. Ein Knopf verhindert das, kostet aber je Warnzeichen einen Tipp.
2. **Verletzung ohne neue abschließen (O-29)?** Nein in L7 (Empfehlung; dann entsteht keine Lücke ohne aktive Verletzung) oder ja, als Knopf „Verletzung abschließen“ in der Historie. *Auswirkung:* Umfang der Migration F2-8a (`close_injury`); mit Ja braucht auch die Patienten-App einen gestalteten Zustand. Mit Nein läuft die „Dauer“ einer geheilten Verletzung weiter.
3. **Zeitraum von „Übungen gut/schlecht“:** letzte 30 Tage (Empfehlung; gleich wie Schmerz) oder seit dem letzten Termin. *Auswirkung:* Seit dem letzten Termin ist die Kachel am Termintag oft leer. Die gesamte Verletzung (Annahme F6 im Planentwurf) braucht die einfachste Sicht, hält aber eine Schmerzmeldung aus Woche 1 bis zum Ende oben. **Vor F2-8a entscheiden**, weil die Sicht davon abhängt.
4. **Länge einer Notiz:** 2000 Zeichen (Empfehlung) oder ohne Grenze. *Auswirkung:* Constraint in F2-8a.
5. **Titel „Letzte Notiz“** (Empfehlung) oder „Notiz vom letzten Termin“ wie in PB-3.
6. **Letzte Phase:** „Letzte Phase im Plan“ (Empfehlung) oder ein festes Ziel wie „Return to Sport“. *Auswirkung:* Ein festes Ziel gilt nicht für jede Verletzung.
7. **Wortlaute** aus Abschnitt 9 und Abweichungen (a) bis (i) gesammelt freigeben.

## 13. Technische Hinweise und Abgrenzung

1. **„Gesehen“ und Verletzungswechsel:** UI-L7-20 und UI-L7-35 brauchen die im Planentwurf ergänzten Parameter (angezeigte Zeichen-IDs in `mark_warnings_seen`, erwartete Verletzung in `start_new_injury`).
2. **Bei „besprochen“ gilt der Brief:** Der Planentwurf schaltet sofort um und stellt bei Fehler zurück. Hier wandert die Frage erst nach der Antwort des Servers, damit sie bei einem Fehler nicht zwischen den Gruppen springt.
3. **L7-Auflagen:** Check-ups ab dem Wechseltag umhängen und Warnzeichen neu bewerten (`f2-6-plan.md` MINOR 1); Wiederholung und Zuordnung in `ask_physio` (MINOR 3); Unicode-Leerraum trimmt die App.
4. **Datenbedarf über die Sichten im Planentwurf (1.6) hinaus**, vor F2-8a abzugleichen:
   - Detail Kachel 2, „Verlauf“: Tages-Check-ups der letzten 30 Tage mit Befinden, Motivation, Stimmung, Schwellung, Einschränkung (`v_wellbeing_overview` liefert nur den jüngsten).
   - Detail Kachel 4, „Trainingstage“: je Tag erledigte und geplante Übungen sowie Bewertung der Einheit.
   - Kachel 4: Grund des Startpunkts (Termin, Verbindung, Beginn der Verletzung) für den Titel.
   - Kachel 5: Fenster 30 Tage (offene Entscheidung 3).
   - Notizen: Name der Verletzung; Fragen: Name von `discussed_by`.
   Schmerzwerte zu einer Meldung lassen sich aus `v_pain_trend` ableiten.
5. **`phase_summary`** (`lib/logic/`) liefert Phase, Woche, geplantes Ende und nächstes Ziel; Zählungen, Sortierung und Zeiträume ebenfalls als reine Funktionen mit fester Uhr.
6. **Route** „Historie“ in `PhysioRoutes` und `hidesNavOnPhone` aufnehmen; Notiz und neue Verletzung melden sich bei `PhysioUnsavedGuard` an.
7. **Bestehende Tests und Goldens** `ph-patient*` ändern sich durch Kopf, Raster und (a), (b); die Goldens brauchen eine neue Nutzerfreigabe.

**Nicht enthalten:** Kachel 1 und jede Physio-KI, Übungs-Baukasten, Chats und Antworten auf Fragen, Notizen ändern oder löschen, Push, Hilfsangebot bei schlechter Stimmung, Export oder Druck, Offline-Speicher, Änderungen an der Patienten-App.
