<!-- Entwurf F2-D4, Stand 2026-12-12. Nach Nutzerfreigabe als Abschnitt E-V3-8 an docs/design/design-brief-v3.md anhängen (nur Anhang, keine Änderung bestehender Zeilen außer den unten in 13 genannten Kriterien) oder als eigene Datei beibehalten. Kein Grunddesign, keine Mockups; Skizzen und Maße stehen im Text. -->

**Ergänzung E-V3-8 (2026-12-12): Lieferung L4 Training** (Paket F2-D4; Grundlage: freigegebener Plan `docs/plan/f2-5-plan.md` mit Freigabe E1 bis E6, Plan `flutter-plan-ausschnitt-2.md` 8.5 und 8.6, Brief v3 4, 5.1, 6, 7.2, 7.7 bis 7.9, 9, UI-V3-51 bis -56, Erratum E-V3-7 §6, KONVENTIONEN 1 bis 13)

Diese Ergänzung füllt nur die Lücken aus Plan F2-5 Abschnitt 1. Es gibt **keine neue Farbe, keine neue Schriftgröße, kein neues Icon und keine neue Komponente** außer den benannten Zusammensetzungen aus vorhandenen Bausteinen (`SegmentBar`, `StatCell`, `RatingScale`, `StepScale`, `SwitchRow`, `PrimaryButton`, `SecondaryButton`, `TextButton`, `CuraDialog`, `CuraSheetRoute`, `NoticeCard`, `StatusChip`, `InfoChip`, `Manny`). Icons aus `CuraIcons`: `pause`, `play`, `skip`, `check`, `minus`, `close`, `chevronDown/Up`, `swap`. Alles andere aus Brief v3 und den Errata gilt unverändert.

## 0. Unslop: Audit und Direction (nur für die neuen Flächen)

**Audit der Lücken (was ohne Vorgabe entstehen würde, `signs.md`):**
- Countdown als Ring oder Orb mit Verlauf und Schein, pulsierende Sekunden, Konfetti oder Hüpfen bei „Übung geschafft“ (Verläufe, Glow, Schleifen; KONVENTIONEN 9).
- „Super gemacht!“, „Weiter so!“, Smileys im Check-up, Pillen für alle Knöpfe, farbige Statuswörter (Rot für Schmerz, Grün für leicht).
- Eine Packliste mit zehn gleich lauten Aktionsknöpfen, ein Dialog mit rotem „Beenden“.
- Bestand: Die Session-Flächen gibt es noch nicht (kein Slop im Bestand). `FinishSummarySheet` ist minimal und neutral (Befund keiner).

**Direction (aus Brief v3 2, nicht neu):** sportlich, zählbar, gelassen. Welt: die Anzeigetafel. **Moment der Session ist die Arbeitsfläche:** eine große Anzeige in Barlow Condensed (`counter`), die je nach Lage Wiederholungen, Restzeit oder Satzpause zeigt. **Signatur:** Condensed-Zahl plus `SegmentBar`. Alles andere ist ruhiges Chrome (`page`, `card`, `raised`, Haarlinien, ein Knopf `ink`). Die Leitfarbe Moos erscheint nur im Start-Feld des Knopfes „Start“ und „Fortsetzen“ (Variante Start, 40 dp `lead`). Kupfer steht in der Session nirgends, nur im Abschluss wie bisher.
**Template-Check:** Eine generische Fitness-App hätte einen Ring und Smileys. Hier steht eine Zahl auf einer Fläche, eine Segmentleiste, Manny nur beim Packen und im Schmerz-Sheet. Das passt nur zu CuraOne.
**Durchgänge (Werte):** Abstände aus der 4-dp-Skala (8, 12, 16, 24); Farbe nur Rollen aus 3.1, Zustand nie nur über Farbe (Wort, Symbol oder Rand dazu); Icons aus dem Set, 20 dp in Zeilen und Knöpfen, 16 dp inline; Texte Satzschreibung, kein „!“, kein Punkt hinter Kurztexten; Gewichte 400 bis 600; Radien 28 (Arbeitsfläche), 20 (Sheet), 12 (Karte, Dialog), 10 (Knopf, Zeile), 6 (Chip); Bewegung eine Kurve, Dauern 120/200/320 ms, keine Schleife.

## 1. Gerüst der Session und gemeinsame Regeln

### 1.1 Aufbau des Übungsbildschirms (Skizze 390 × 844 dp, 100 % Schrift; Maße in dp)

```
 Safe Area oben
 [X 48]  Übung 2 von 5 (bodyStrong)                Gesamtzeit (meta, text2)
                                                    12:40 (Condensed 20)
 ▬▬▬▬ ▬▬▬▬ ▬▬▬▬ ▬▬▬▬ ▬▬▬▬   SegmentBar, 6 hoch, 12 darunter
 ┌────────────────────────────────┐ Bild: card, Radius 12, 358 × 112
 │        Illustration            │ (< 700 hoch: 88; < 600 hoch oder ≥ 130 %: 64)
 └────────────────────────────────┘                          16
 Kniebeuge am Stuhl                  title (Condensed 24/28)  8
 Setz dich langsam hin und …         body, alle Zeilen        12
 (Satz 2 von 3) (Stuhl) (Zuhause)    InfoChip 32, Satz-Chip 600  16
 ┌──────────────────────┐┌───┐
 │ Wiederholungen (meta)││ − │ Arbeitsfläche 160 hoch, raised, Radius 28
 │       7 / 12         ││ 1 │ „−1“ 64 breit, gleiche Höhe, SecondaryButton
 │ Zeile (secondary)    ││   │
 └──────────────────────┘└───┘                              12
 [        Satz fertig        ]  Hauptknopf-Slot 56                16
 [ Pause ][ Überspringen ][ Schmerz melden ]   3 × SecondaryButton 48, Abstand 8
 Safe Area unten + 16
```
Summe der festen Teile bei 390 × 844: rund 700 dp, es bleibt Luft. Bei 320 × 568 und 100 % Schrift liegt der Hauptknopf (bei höchstens drei Zeilen Kurzanleitung) noch ohne Scrollen im Bild; sonst scrollt der Inhalt.

- **Hintergrund** `page`, kein Scrim, keine Leiste (5.1). Seitenrand 16.
- **Kopf:** Schließen 48 dp (`close`), „Übung N von M“ (`bodyStrong`), rechts das sichtbare Label „Gesamtzeit“ (`meta`, `text2`) über der Zeit (`rowLabel`, tabellarisch, `m:ss`, ab einer Stunde `h:mm:ss`). Ab 130 % Schrift oder unter 360 dp bricht der Kopf um: erste Zeile Schließen und „Übung N von M“, zweite Zeile Gesamtzeit linksbündig; die `SegmentBar` steht immer darunter.
- **Arbeitsfläche** hat in **allen** Zuständen dieselben Außenmaße (Breite voll, Höhe mindestens 160, Radius 28, `raised`), damit der Wechsel zwischen Zählen, Zeit, Satzpause, Pausiert und „Übung geschafft“ nichts darunter verschiebt. Innen von oben: `meta`-Zeile (Art), Zahl (`counter`, 96/96, `text1`, tabellarisch, bis 130 % skaliert), `secondary`-Zeile (`text2`). Ab 130 % Schrift wächst die Fläche in der Höhe mit, die Zahl bleibt bei 130 %.
- **Hauptknopf-Slot** (56 dp) hat je Zustand genau einen Knopf (Tabelle 2.1). **Untere Reihe:** drei `SecondaryButton` nebeneinander; unter 360 dp oder ab 130 % Schrift untereinander (Abstand 8) und dann am Ende des Scrollinhalts (Brief 9). „Schmerz melden“ bleibt neutral (kein `lead`, kein Kupfer).
- **Kein Manny** auf dem Übungsbildschirm (Brief v3 6 sieht ihn dort nicht vor; die v2-Sprechblase entfällt).
- **Scrollen:** Der Inhalt scrollt als Ganzes. Beim Wechsel zur nächsten Übung steht er wieder oben.
- **Fokus und Semantik:** Anfangsfokus beim Öffnen und bei jeder neuen Übung ist der Name (Überschrift Ebene 1, „Übung 2 von 5, Kniebeuge am Stuhl“ als Ansage); Reihenfolge danach: Schließen, Kurzanleitung, Arbeitsfläche, „−1“, Hauptknopf, Pause, Überspringen, Schmerz melden. Bild, Segmentleiste, Chips sind für den Screenreader nur als Text im Kopf bzw. gar nicht (Bild und Leiste `ExcludeSemantics`). Die Gesamtzeit hat ein statisches Label „Gesamtzeit, 12 Minuten“ (auf volle Minuten, **keine** Live-Region, es wird nicht sekündlich vorgelesen).

### 1.2 Querschnitt: Grenzfälle für alle Flächen dieser Ergänzung

| Fall | Regel |
|---|---|
| 320 dp breit | Seitenrand 16 bleibt; Knopfreihen und Wahlkacheln wechseln nach den Regeln der jeweiligen Fläche in Zeilen; **kein** horizontales Scrollen; `counter` bleibt 96 sp (Zahl „12 / 12“ hat bei 320 dp rund 150 dp Breite, passt in die Fläche von 288 dp) |
| Schrift 200 % | nichts abgeschnitten, Umbruch statt Kürzen (kein Ellipsis); begrenzt nur `counter` (130 %); Knopfreihen untereinander; feste Fußknöpfe wandern ans Ende des Scrollinhalts (Brief 9) |
| Dunkel | nur Tokens aus 3.1; `raised` auf `page` hat rund 1,25:1, die Fläche steht deshalb mit Haarlinie (`hair`) und trägt die Information über Zahl und Wort, nie über den Flächenwechsel allein |
| Hoher Kontrast | `text2`/`text3` werden `text1`, `control` wird `text1` 70 %; Karten, Arbeitsfläche, Wahlkacheln bekommen Rand 1,5 dp `text1` 40 %; gestrichelte und durchgezogene Ränder behalten ihr Muster |
| Bewegung reduzieren | Zahl springt, Segment füllt sich sofort (≤ 120 ms), „Übung geschafft“ ist statisch (der Haken steht sofort, die Wartezeit von 1,2 s bleibt, sie ist keine Animation) |
| Screenreader | jede Zustandsänderung steht als Text da und wird einmal angesagt (Tabelle 9.2); Ton und Vibration sind nie die einzige Information |
| Gesten | nichts verlangt Wischen, Ziehen oder Langdruck; der Zähler hat daneben „−1“, jeder Zustand eine Schaltfläche |

## 2. Satzende, Zeitübungen, Übungen ohne Zahl (Plan E4, E5)

### 2.1 Zustände der Arbeitsfläche und des Hauptknopfs

| Zustand | `meta`-Zeile | Zahl | `secondary`-Zeile | Hauptknopf-Slot (56 dp) | Tipp auf die Fläche |
|---|---|---|---|---|---|
| **Zählen, x = 0** | Wiederholungen | `0 / 12` | Tippe auf die Zahl, um zu zählen | „Satz fertig“ **deaktiviert** (Fläche `raised`, Text `text3`, Rand `control`) | +1 |
| **Zählen, 1 ≤ x < y** | Wiederholungen | `7 / 12` | – | „Satz fertig“ aktiv (`ink`/`onInk`) | +1 |
| **Ziel erreicht, x ≥ y** | Wiederholungen | `12 / 12` | Ziel erreicht | „Satz fertig“ mit `check`-Symbol 20 dp vor dem Wort | +1 (Zählen über y bleibt möglich) |
| **Zeit bereit** | Zeit | `0:30` (`text2`) | Bereit | „Start“ (`PrimaryButton` Variante Start: Feld 40 dp `lead` mit Start-Dreieck) | – |
| **Zeit läuft** | Zeit | `0:24` (`text1`) | Läuft | „Satz fertig“ als `SecondaryButton` (vorzeitiges Ende) | – |
| **Zeit, letzte 10 s** | Zeit | `0:09` | noch 10 Sekunden (bleibt bis zum Ablauf) | wie „läuft“ | – |
| **Satzpause** | Satzpause | `0:45` | Als Nächstes: Satz 3 von 3 | „Satzpause überspringen“ (`SecondaryButton`) | – |
| **Übung ohne Zahl** | Sätze | `2 / 3` | Wenn der Satz geschafft ist, tippe auf Satz fertig | „Satz fertig“ aktiv ab Beginn | – (kein +1, kein −1) |
| **Übung geschafft** | – | Haken-Feld 40 dp (`ink`, `check` `onInk`) statt Zahl | Übung geschafft (`title`) | „Weiter“ (`PrimaryButton`) | – |
| **Pausiert** | siehe 3 | | | siehe 3 | – |

- **Satz endet bei Zählübungen von Hand** (E4): nie automatisch; ab x ≥ 1 aktiv. Bei x ≥ y wechselt nur die Zeile und der Knopf trägt das Haken-Symbol; die Fläche selbst ändert Farbe und Rand nicht. Ansage beim Erreichen: „Ziel erreicht“ (einmal).
- **„−1“:** `SecondaryButton` 64 dp breit, gleiche Höhe wie die Fläche, Text „−1“ (Condensed 28, `rowLabel`-Familie), Label für den Screenreader „Eine Wiederholung zurück“; bei x = 0 deaktiviert. Unter 360 dp oder ab 130 % Schrift steht er **unter** der Fläche in voller Breite (48 dp) mit dem sichtbaren Text „Eine Wiederholung zurück“.
- **Zeitübung startet von Hand** (E5). Der Satz endet mit dem Ablauf der Zeit **automatisch**; der Wechsel in die Satzpause (bzw. nach dem letzten Satz in „Übung geschafft“) braucht keine Berührung. Die Satzpause zeigt beide Zeilen untereinander (`secondary`): `Satz 2 von 3 geschafft`, darunter `Als Nächstes: Satz 3 von 3` (in der Tabelle oben zur Kürze nur die zweite). So bleibt der Satzabschluss auch ohne Ton sichtbar.
- **Zeit plus Wiederholungen** (Plan A10: Zeitübung, auch wenn `reps` gesetzt ist): der Countdown gilt je Satz; zusätzlich steht in der `secondary`-Zeile bei „Bereit“ `8 Wiederholungen je Satz` (nur Anzeige, kein Zähler). Siehe offene Entscheidung 4.
- **Nach der Satzpause** beginnt der nächste Satz von selbst im Zustand „Zählen, x = 0“ bzw. „Zeit bereit“ (die Zeit startet **nicht** von selbst). Satzpause-Ende: Ansage und Cue (9.1).
- **Übung geschafft:** Segment der `SegmentBar` füllt sich (320 ms), die Fläche zeigt den Haken und „Übung geschafft“, nach **1,2 s** wechselt der Bildschirm von selbst zur nächsten Übung (nach der letzten zum Abschluss). „Weiter“ springt sofort. Kein Konfetti, kein Hüpfen, kein Verlauf.
- **Überspringen** (untere Reihe): sofort, ohne Dialog. Das Segment bleibt leer, der Bildschirm geht zur nächsten Übung, Snackbar „Übung übersprungen“ (ohne „Rückgängig“; die Übung lässt sich später auf Heute abhaken, Plan A10), Ansage. Der Screenreader liest den Knopf „Übung überspringen“.
- **Abweichungen von Brief 7.7 (zur Freigabe):** (a) Der Knopf in der Satzpause heißt „Satzpause überspringen“ und steht im Hauptknopf-Slot statt als `TextButton` in der Fläche. Grund: Das Wort „Überspringen“ steht schon in der unteren Reihe (andere Wirkung), und der Slot verhindert einen Layoutsprung. (b) „Satz fertig“ und „Start“ sind in 7.7 nicht benannt; sie stehen hier.

### 2.2 Grenzfälle
- **320 dp:** Fläche 288 breit; „−1“ wechselt unter die Fläche (siehe oben). Hauptknopf voll breit.
- **200 %:** Zeile der Fläche bricht um, die Fläche wächst; Hauptknopf und untere Reihe am Ende des Scrollinhalts erreichbar.
- **Hoher Kontrast / Dunkel:** Deaktiviert-Zustand bleibt am Rand `control` und am Wort erkennbar; „Ziel erreicht“ ist Text und Symbol.
- **Reduzierte Bewegung:** Zahl springt, kein Zählen mit Animation.
- **Screenreader:** Fläche als Schaltfläche „7 von 12 Wiederholungen, tippen zum Zählen“ (Wert ändert sich ohne Live-Ansage je Tipp; die Ansage nur bei Ziel erreicht); Zeit: Live-Ansagen nur bei Start „Zeit läuft“, „noch 10 Sekunden“, „Zeit abgelaufen“; Satzpause: „Satzpause, 60 Sekunden“, am Ende „Satzpause vorbei, Satz 3 von 3“.

## 3. Zustand „Pausiert“ und Wiederaufnahme

### 3.1 Pausiert (Pause per Knopf, Hintergrund, Sperre)
- **Auslöser:** Knopf „Pause“, App im Hintergrund, Bildschirmsperre, Wiederherstellung nach Neustart. Alle Timer und die Gesamtzeit stehen (Plan 8.5).
- **Fläche:** Rand 2 dp `control`; die `meta`-Zeile zeigt `pause`-Symbol 16 dp und das Wort **„Pausiert“** (`heading`, `text1`); die eingefrorene Zahl steht in `text2`; `secondary`-Zeile: „Das Training wartet an dieser Stelle“. Die Gesamtzeit im Kopf wechselt auf `text2`.
- **Hauptknopf-Slot:** „Fortsetzen“ (`PrimaryButton` Variante Start, 56 dp). Die untere Reihe zeigt nur „Überspringen“ und „Schmerz melden“ (der Knopf „Pause“ entfällt, „Fortsetzen“ übernimmt). Schließen bleibt.
- **Inaktiv in Pausiert:** Zählen, „−1“, „Satz fertig“, „Start“ (Fläche und Knöpfe sind nicht vorhanden bzw. nicht tippbar).
- **Fortsetzen:** Timer laufen ab dem Haltepunkt weiter, Ansage „Weiter geht’s“, Fokus auf die Arbeitsfläche.
- **Rückkehr aus Hintergrund oder Sperre:** Der Bildschirm steht in „Pausiert“, Fokus auf „Fortsetzen“, Ansage „Pausiert“. Es gibt keine zusätzliche Meldung über den Grund.

### 3.2 Wiederaufnahme nach Neustart (Plan A6, E4/6)
- **Nichts öffnet sich von selbst.** Die App startet wie immer auf Heute.
- **Heute A:** Der Primärknopf in der Leiste heißt **„Training fortsetzen“** (Variante Start), rechts als Meta „Übung 2 von 5“ (statt „N Übungen offen“). Der Screenreader liest „Training fortsetzen, Übung 2 von 5, pausiert“.
- **Heute D:** Der Knopf auf der `ExerciseCard` heißt „Training fortsetzen“ (bricht ab 130 % Schrift in zwei Zeilen um, der Knopf wächst mit), dieselbe Leiste wie bei A.
- **Tipp** öffnet die Session in „Pausiert“ an derselben Stelle (Übung, Satz, Zählerstand bzw. Restzeit, Satzpause). „Fortsetzen“ ist initial fokussiert.
- **Nach „Training beenden?“ → „Beenden“** heißt der Knopf wieder „Training starten“ (E2).
- **Anderer Tag oder anderes Konto:** keine Wiederaufnahme, keine Meldung (die Session wird beendet, Plan A6).

## 4. Packliste

### 4.1 Aufbau (Skizze 390 × 844)
```
 [X 48]
 Du brauchst heute (titleXL, Überschrift 1)          Manny normal 84 dp (rechts, dekorativ)
 Hake ab, was bereitliegt (secondary, text2)
 ┌─────────────────────────────────────────┐ card, Haarlinie, Radius 12
 │ [☐ 32/48] Widerstandsband               │ Zeile ≥ 56
 │           für Kniebeuge am Stuhl, …     │ Meta (secondary, bricht um)
 │                         Übung tauschen  │ TextButton 48 (nur ungehakt, mit Kandidat)
 │ ─────────────────────────────────────── │ Haarlinie
 │ [☑]       Gymnastikball                 │ abgehakt: Name text2, kein Tauschen
 └─────────────────────────────────────────┘
 [            Los geht’s            ]  PrimaryButton 56, fest unten
```
- **Wann:** nur, wenn die offenen heutigen Übungen Material haben (Plan A3). Sonst beginnt die Session sofort mit Übung 1; es gibt keinen leeren Schritt.
- **Zeilen:** Material zusammengeführt (Plan A2), Schreibweise des ersten Vorkommens. Links das Abhakfeld (`DayBox`, 32 dp, Treffer 48; erledigt `ink` mit Haken), Name (`bodyStrong`), darunter `Meta` `für Kniebeuge am Stuhl, Ausfallschritt` (`secondary`, `text2`, bricht um, keine Auslassung). Abgehakt: Name `text2`. Zeilenhöhe mindestens 56, wächst mit der Schrift; Haarlinien zwischen den Zeilen; keine Karte je Zeile.
- **„Fehlt etwas“ → „Übung tauschen“:** nur in **nicht abgehakten** Zeilen und nur, wenn mindestens eine betroffene Übung einen Tausch-Kandidaten hat (freigegebene Position derselben Phase, nie eine Variante). `TextButton` 48 dp, rechtsbündig unter der Meta (bei 320 dp oder ab 130 % linksbündig). Abgehakte Zeilen sind ruhig, ohne Aktion. Hat keine betroffene Übung einen Kandidaten, steht statt des Knopfes die Zeile „Keine andere Übung zum Tauschen“ (`secondary`, `text2`).
- **Tausch:** Betrifft das Material **eine** Übung, tauscht der Knopf sie direkt (dieselbe Wirkung wie „Tauschen“ im Übungsdetail). Betrifft es **mehrere**, öffnet er ein Sheet „Welche Übung tauschen?“ mit den betroffenen Übungen als Zeilen (64 dp: Name, Umfang; Übungen ohne Kandidat deaktiviert mit „Keine andere Übung zum Tauschen“); Tipp auf eine Zeile tauscht und schließt das Sheet. Danach: Liste aktualisiert (neues Material erscheint, nicht mehr gebrauchtes verschwindet), Snackbar `Getauscht: Ausfallschritt statt Kniebeuge`, Ansage mit demselben Text, Fokus auf den Namen der nächsten Zeile bzw. auf „Los geht’s“. Haken und Streak bleiben unberührt. Bereits gesetzte Haken der Packliste bleiben für unverändertes Material erhalten.
- **„Los geht’s“:** immer aktiv, auch ohne Haken. Haken sind eine Gedächtnisstütze, keine Bedingung.
- **Leer nach dem Tauschen** (kein Material mehr): `NoticeCard info` mit Manny `normal` 120 dp, Titel „Kein Material nötig“, Satz „Für die Übungen von heute brauchst du nichts.“, „Los geht’s“ bleibt.
- **Manny (neue Zeile zur Tabelle in Brief 6):** Packliste, `normal`, 84 dp, rechts neben dem Titel, **dekorativ** (`ExcludeSemantics`, nicht tippbar, keine Sprechblase). Entfällt unter 360 dp Breite und ab 130 % Schrift.
- **Grenzfälle:** 320 dp: Titel `titleXL` bricht auf zwei Zeilen, Manny entfällt. 200 %: Meta und Namen brechen um, „Los geht’s“ steht am Ende des Scrollinhalts. Dunkel/Hoher Kontrast: Karte mit Haarlinie bzw. Rand 1,5 dp. Reduzierte Bewegung: Haken setzt sofort. Screenreader: Liste, Zeile als Kontrollkästchen „Widerstandsband, für Kniebeuge am Stuhl, nicht abgehakt“; „Übung tauschen“ mit Label „Übung tauschen, weil Widerstandsband fehlt“. Fokus: Anfangsfokus auf die Überschrift; Rückgabe nach dem Sheet an den auslösenden Knopf bzw. dessen Nachfolger.

## 5. Beenden und Schmerz melden

### 5.1 Dialog „Training beenden?“ (Beenden ist KEIN Abschluss, Freigabe E2)
- **Auslöser:** Schließen (X), Zurück-Taste bzw. -Geste (öffnet den Dialog, schließt nie still), Zurück im Browser.
- **Bauteil:** `CuraDialog` (Radius 12, opak). Titel „Training beenden?“ (`title`). Text `body`:
  - mit mindestens einer erledigten Übung in diesem Training: „Was du erledigt hast, bleibt gespeichert. Der Tag bleibt offen und zählt noch nicht fürs Wochenziel. Du kannst später neu starten oder „Fertig für heute“ wählen.“
  - ohne erledigte Übung: „Du hast in diesem Training noch nichts erledigt. Der Tag bleibt offen.“
- **Knöpfe** von oben nach unten (sichere Aktion zuerst, wie `CuraDialog`): „Weitermachen“ (`PrimaryButton`, **initial fokussiert**), „Beenden“ (`SecondaryButton`). Kein Rot, kein Warnsymbol; Beenden löscht nichts. Zurück/Escape = „Weitermachen“.
- **Während der Dialog offen ist,** laufen Gesamtzeit, Countdown und Satzpause nicht weiter; „Weitermachen“ setzt sie an derselben Stelle fort (kein sichtbarer Zustand „Pausiert“ dazwischen). War vorher „Pausiert“, bleibt es.
- **„Beenden“:** Die Session schließt, Heute erscheint mit Fokus auf dem Startknopf; Snackbar „Training beendet“ (ohne „Rückgängig“). **Kein Abschluss, kein Wochenziel-Schritt, kein Check-up-Eintrag, keine Zahl ändert sich.** Heute zeigt „Training starten“ und, bei mindestens einer abgehakten und einer offenen Übung, den Sekundärknopf „Fertig für heute“ (Erratum §6).
- **Grenzfälle:** 320 dp/200 %: Dialog scrollt, Knöpfe untereinander voll breit, nichts abgeschnitten. Hoher Kontrast: Rand 1,5 dp. Screenreader: Dialogrolle, Titel wird zuerst gelesen, Text, dann „Weitermachen“.

### 5.2 Sheet „Schmerz melden“
- **Bauteil:** `CuraSheetRoute` (Radius 20, opak), Warnkontext neutral (Brief 7.13): kein `lead`, kein Kupfer, kein `freudig`; Aktionen als `SecondaryButton`.
- **Aufbau von oben:** Manny `traurig` 96 dp zentriert (`ExcludeSemantics`) · Titel „Schmerz melden“ (`title`) · Text (`body`) · Knöpfe.
  - **Mit hinterlegter leichterer Variante:** Text „Du kannst mit einer leichteren Variante weitermachen oder die Übung abbrechen.“ Knöpfe: „Leichtere Variante“, „Übung abbrechen“ (je `SecondaryButton` 48, Abstand 8), dann „Zurück“ (`TextButton` 48).
  - **Ohne Variante** (kein `releasedEasierVariantOf`): Text „Du kannst die Übung abbrechen.“ Knöpfe: „Übung abbrechen“ (`SecondaryButton`), „Zurück“ (`TextButton`). Es gibt keinen deaktivierten „Leichtere Variante“-Knopf.
- **Anfangsfokus:** der Titel; die Aktion „Zurück“ ist die sichere Rückkehr; Rückgabe des Fokus an „Schmerz melden“.
- **Timer halten** wie beim Dialog (5.1), bis das Sheet schließt; „Zurück“ setzt an derselben Stelle fort.
- **„Leichtere Variante“:** Sheet schließt; der Rest dieser Übung läuft als Variante: Name und Bild der Variante, `InfoChip` „Leichtere Variante“ vor den anderen Chips, Sätze und Ziel der Variante; der laufende Satz beginnt neu (Zählerstand 0 bzw. Zeit bereit). Ansage „Leichtere Variante: <Name>“.
- **„Übung abbrechen“:** Sheet schließt; Ergebnis „übersprungen“ mit Schmerz-Merker; Segment bleibt leer; weiter zur nächsten Übung (bzw. Abschluss); Snackbar „Übung abgebrochen“; Ansage. Im Check-up ist die Übung mit Grund „Schmerz“ vorbelegt (Abschnitt 6.3).
- **Nicht enthalten:** kein Schmerzregler, keine Zahl, keine Warnlogik (L5), kein Sicherheitssatz (offene Entscheidung 5).
- **Grenzfälle:** 320 dp/200 %: Sheet scrollt (Höhe bis 90 %), Manny bleibt oben, nichts abgeschnitten. Dunkel/Hoher Kontrast: wie jedes Sheet.

## 6. Check-up nach der Einheit (Layout)

### 6.1 Sheet (Radius 20, öffnet über dem Abschluss, 390 × 844, eingeklappt rund 460 dp hoch)
```
 SheetTitleBar:  Wie lief’s?                       [X 48]   (title)
 Trainingstag 3 · Woche 5                                   (secondary, text2)
 ┌───┐ ┌───┐ ┌───┐ ┌───┐ ┌───┐   RatingScale: 5 Kacheln, je ≥ 65 × 80,
 │ ◔ │ │ ◔ │ │ ◔ │ │ ◔ │ │ ◔ │   Gesicht 32, Wort darunter (meta, bricht um)
 └───┘ └───┘ └───┘ └───┘ └───┘   Abstand 8
 Ausgewählt: gut                                            (secondary)
 ┌─────────────────────────────────────────┐ Zeile 56 (card, Haarlinie, Radius 12)
 │ Details je Übung?   Freiwillig       ⌄  │
 └─────────────────────────────────────────┘
 Wähle zuerst, wie es lief  (nur solange deaktiviert)
 [            Speichern            ]  56
 [              Später             ]  TextButton 48
```
- **Pflicht** ist nur „Wie lief’s?“ (`RatingScale`, Optik und Regeln wie Brief 4: fünf Linien-Gesichter, Wort darunter, Rand 3 dp plus Haken-Feld plus „Ausgewählt: gut“). Unter 360 dp oder ab 130 % Schrift stehen die fünf Stufen als Zeilen (Gesicht links, Wort rechts).
- **Fußbereich** (Speichern, Später und die Hinweiszeile) ist fest am Sheet-Ende, solange Höhe ≥ 640 dp und Schrift < 130 % (sonst am Ende des Scrollinhalts). **Speichern** (56, `ink`) ist deaktiviert bis zur Pflichtantwort (Deaktiviert-Stil, Screenreader-Hinweis „Wähle zuerst, wie es lief“); die Hinweiszeile (`secondary`, `text2`) steht sichtbar, solange er deaktiviert ist. **Später** (`TextButton`).
- **„Details je Übung?“** (Zeile 56, `bodyStrong`, rechts `secondary` „Freiwillig“ und `chevronDown`/`chevronUp`): klappt auf, ist standardmäßig zu; Screenreader „Details je Übung, zugeklappt, Schaltfläche“; Enter und Leertaste schalten. Die Zeile fehlt, wenn es keine erledigte und keine übersprungene Übung gibt.
- **Aufgeklappt:** die Zeile bleibt, darunter je Übung ein Block (Reihenfolge wie in der Session), Blöcke durch Haarlinien getrennt, Abstand innen 12, zwischen Blöcken 16.
  - **Erledigte Übung:** Name (`bodyStrong`), Umfang (`secondary`, z. B. „3 × 12 Wdh.“), darunter die **Vierfachwahl** `leicht · passend · schwer · Schmerz` (`StepScale`, vier Kacheln in einer Reihe, 48 dp hoch, Rand 2 dp `control`, gewählt Rand 3 dp `text1` plus `check` 16 dp vor dem Wort; kein Rot, kein Grün, auch „Schmerz“ neutral). Passt Wort plus Haken nicht in ein Viertel der Breite (unter 360 dp, ab 130 % Schrift), stehen die vier als Zeilen untereinander. Keine Wahl bedeutet „keine Angabe“; erneutes Tippen auf die gewählte Kachel hebt die Wahl auf. Gruppenlabel für den Screenreader: „Wie war Kniebeuge am Stuhl?“ (Radiogruppe, „leicht, 1 von 4, nicht ausgewählt“).
  - **Gewicht erhöht:** `SwitchRow` (56 dp) „Gewicht erhöht“ **nur** bei Positionen mit Gewicht im Plan (Plan A11). Wie ein ausgeschalteter Schalter gespeichert wird (nein oder nicht angegeben), entscheidet F2-5c1; die Oberfläche unterscheidet nicht.
  - **Übersprungene Übung** (nur geführte Session; beim Weg „Fertig für heute“ gibt es keine): Name, darunter `skip`-Symbol 14 dp und „übersprungen“ (`secondary`), dann die Frage „Warum übersprungen?“ (`body`) und vier **Zeilen** (`StepScale` als Zeilen, 48 dp): Zeit · Schmerz · Material fehlte · Anderes. Keine Schwierigkeit, kein Gewicht.
  - **Vorbelegung durch „Schmerz melden“:** Die Details **klappen dann von selbst auf**, die vorbelegte Wahl ist sichtbar gewählt (Variante gewählt → Übung erledigt, „Schmerz“ in der Vierfachwahl; Übung abgebrochen → Grund „Schmerz“) und änderbar. Nichts wird unsichtbar mitgeschickt.
- **Speichern:** Sheet und Abschluss schließen, Heute erscheint (Fokus auf den Eintrag „Check-up erledigt“), Snackbar „Gespeichert“. Offline und beim Senden zeigt der Eintrag den `StatusChip` (Abschnitt 7).
- **Später:** wie „Später“ im Abschluss (Abschnitt 8). **Schließen (X) oder Wegziehen des Sheets** kehrt zum Abschluss zurück, der Entwurf bleibt dort im Speicher erhalten, bis der Abschluss schließt.
- **Grenzfälle:**
  - 320 dp: Gesichter als Zeilen (5 × 56 + 4 × 8 = 312 dp), Vierfachwahl als Zeilen, Sheet scrollt (Höhe bis 90 %), Fußbereich am Ende des Inhalts, wenn die Höhe unter 640 dp liegt.
  - 200 %: dasselbe, Wörter brechen um, nichts abgeschnitten, keine Auslassungspunkte.
  - Dunkel/Hoher Kontrast: Kacheln Rand `control` (≥ 3:1) bzw. `text1` 70 %, Gesichter Strich 2,25 dp (Brief 4).
  - Bewegung reduzieren: Aufklappen ohne Animation (≤ 120 ms).
  - Keine Texteingabe, also keine Tastatur im Sheet.
  - Screenreader/Fokus: Anfangsfokus Titel; Fragen als Radiogruppen mit Fragetext als Label; nach dem Aufklappen bleibt der Fokus auf der Zeile; Rückgabe an „Weiter zum Check-up“.

## 7. Heute-Eintrag bei „Später“

- **Bauteil:** Variante des `CheckupEntry` (Karte 68 dp, `card`, Haarlinie, Radius 12), **nicht** des Tages-Check-ups (L5). Titel „Wie lief dein Training?“ (`heading`), Zeile „Eine Frage zur Einheit“ (`secondary`, `text2`), rechts `PrimaryButton` klein 48 dp „Los“. Es gibt kein „Heute nicht“ (der Eintrag verschwindet am Tagesende von selbst, Plan A12).
- **Ort:** an der Stelle des Tages-Check-up-Eintrags (A: Position 4 in 7.2, D: Position 3 in 7.3), also nach den Hinweisen und vor den Übungen. Stehen beide Einträge da (ab L5), steht der Tages-Check-up oben, der Eintrag zur Einheit darunter.
- **Zustände:**

| Zustand | Darstellung |
|---|---|
| angeboten („Später“ gewählt) | Karte wie oben mit „Los“ |
| gespeichert, wird gesendet | Zeile „Check-up erledigt“ mit `check` und `StatusChip` „Wird gesendet“ |
| gespeichert, offline | wie oben mit `StatusChip` „Wartet auf Verbindung“ |
| gesendet | Zeile „Check-up erledigt“ mit Haken, `StatusChip` „Gesendet“ bis Tagesende |
| nach Tagesende | Eintrag weg |

- „Los“ öffnet dasselbe Sheet wie „Weiter zum Check-up“ (Abschnitt 6); nach „Speichern“ wechselt die Karte in „gespeichert“.
- **Grenzfälle:** unter 360 dp oder ab 130 % Schrift bricht die Karte um: Text, darunter „Los“ voll breit (48 dp), die Karte wird höher als 68. Hoher Kontrast: Rand 1,5 dp. Screenreader: „Wie lief dein Training? Eine Frage zur Einheit. Los, Schaltfläche“; die Zustandszeile als Text. Der Eintrag bleibt nach Tageswechsel nicht stehen (Tagesende = lokaler Tag, an dem „Später“ gewählt wurde, Annahme).

## 8. Abschluss: Weg ohne Zeit, Titel bei vorzeitigem Abschluss

- **Beide Wege** (Ende der Session, „Fertig für heute“) öffnen denselben Abschluss (Brief 7.8, Vollbild ohne Leiste). Er ersetzt `FinishSummarySheet`.
- **Zahlenzeile:**

| Weg | Zellen (`StatCell` auf `card`, Zahl `leadText`) |
|---|---|
| geführte Session | drei: **Zeit** (`19` `Min`, auf volle Minuten gerundet, mindestens 1), **Übungen** (`3` `von 3`), **Streak** (`13` `Tage`) |
| „Fertig für heute“ | **zwei, gleich breit:** Übungen, Streak. **Die Zelle Zeit entfällt** (kein „0“, kein Strich, kein Platzhalter); die Zeile bleibt eine Karte mit Haarlinie dazwischen |

- Bei 320 dp passen zwei Zellen nebeneinander (je 144 dp, „1 von 3“ ist rund 70 dp breit); ab 160 % Schrift stehen die Zellen untereinander (Brief 9). Screenreader je Zelle als ein Satz („Zeit, 19 Minuten“; „Übungen, 1 von 3“).
- **Titel bei vorzeitigem Abschluss:** Der Titel bleibt **„Geschafft“** auch bei „1 von 3“. Begründung: Der Abschluss ist eine Handlung des Nutzers und zählt fürs Wochenziel (Brief 7.1a, Zählregel); die Zahl „1 von 3“ steht ehrlich daneben, der Titel wertet nicht. Kein „nur“, kein „leider“, kein zweiter Titel. Manny bleibt `freudig` (er reagiert auf die Handlung, nicht auf Stimmung oder Menge, C-3). Alternative „Abgeschlossen“ in den offenen Entscheidungen (Breite: bei 320 dp und 130 % Titelgröße zu breit).
- **Schließen (X, 48 dp, oben rechts)** hat dieselbe Wirkung wie „Später“: Es führt zu Heute, der Eintrag aus Abschnitt 7 erscheint.
- **Belohnungskarte** und „Als Nächstes“: unverändert (Brief 7.8, E-V3-2). Die Zahl „N von 4“ steigt erst mit dem Abschluss und nie über 4.
- **Grenzfälle:** 200 %: Zellen untereinander, Manny 176 dp bleibt, Titel bis 130 %; Knöpfe „Weiter zum Check-up“ und „Später“ am Ende des Scrollinhalts. Reduzierte Bewegung: statisch (Brief 3.5). Hoher Kontrast/Dunkel: wie Brief 3.6 (Rand 1,5 dp der Karten). Fokus: Anfangsfokus der Titel; Ansage „Geschafft, Trainingstag 3, Woche 5“.

## 9. Ton, Vibration und Ansagen

### 9.1 Cues (`SessionCues`; abschaltbar in Profil → Darstellung, Standard an, nie einzige Information)

| Moment | Sichtbar und als Text (immer) | Ansage (Screenreader) | Ton und Vibration (nach Einstellung) |
|---|---|---|---|
| 10 Sekunden vor Ablauf einer Zeitübung | Zeile „noch 10 Sekunden“ | „Noch 10 Sekunden“ | `tenSecondsLeft` |
| Zeit abgelaufen | Wechsel in Satzpause bzw. „Übung geschafft“, Zeile „Satz 2 von 3 geschafft“ | „Zeit abgelaufen“ | `timerEnd` |
| Satzpause vorbei | nächster Satz steht bereit | „Satzpause vorbei, Satz 3 von 3“ | `timerEnd` |
| Übung geschafft | Haken, „Übung geschafft“, Segment gefüllt | „Übung geschafft“ | `exerciseDone` |

Aus = kein Aufruf (Fake-Test). Auf Geräten, auf denen Ton oder Haptik nichts bewirken, bleibt alles lesbar und ansagbar (Plan A13, R6 nicht in L4).

### 9.2 Ansagen (Live-Region, höflich, je Ereignis einmal)
„Übung N von M, Name“ (neue Übung) · „Ziel erreicht“ · „Pausiert“ · „Weiter geht’s“ · „Zeit läuft“ · „Noch 10 Sekunden“ · „Zeit abgelaufen“ · „Satzpause, 60 Sekunden“ · „Satzpause vorbei, Satz N von M“ · „Übung geschafft“ · „Übung übersprungen“ · „Übung abgebrochen“ · „Leichtere Variante: Name“. Der Zählerstand wird bei jedem Tipp **nicht** angesagt (Fokus bleibt auf der Fläche, deren Label den Wert trägt).

## 10. Timer und Zähler im Übungsdetail (TR-3.1, Paket F2-5d)

- **Ort:** im `ExerciseDetailSheet` (Heute A und D, Backend und Demo-Zeilen wie bisher) zwischen Kopf (`SheetTitleBar` mit Name und Umfang) und den Aktionen „Tauschen“/„Entfernen“. Abschnitt mit Überschrift `heading`: bei Zeitübung „Timer“, bei Zählübung „Mitzählen“. **Übungen ohne Zahl und ohne Dauer haben keinen Abschnitt.**
- **Fläche:** `raised`, Radius 12, Höhe mindestens 96, Zahl in `cardTitle` (Condensed 40/44, bis 130 %): `0:30` bzw. `0 / 12`. Kein Hauptmoment, deshalb kleiner als in der Session. Darunter eine Zeile mit Knöpfen (48 dp):

| Zustand | Zeile |
|---|---|
| Timer bereit | „Start“ (`PrimaryButton` 48 mit `play`) |
| Timer läuft | „Pause“ (`SecondaryButton`), „Zurücksetzen“ (`TextButton`); Zeile „noch 10 Sekunden“ in den letzten 10 s |
| Timer pausiert (auch Hintergrund) | „Fortsetzen“ (`PrimaryButton`), „Zurücksetzen“; Fläche mit `pause`-Symbol und „Pausiert“, Rand 2 dp `control` |
| Timer abgelaufen | Zahl `0:00`, Zeile „Zeit abgelaufen“, „Nochmal“ (`PrimaryButton`) |
| Zähler | Fläche tippbar (+1), „−1“ (`SecondaryButton`, bei 0 deaktiviert), „Zurücksetzen“ (`TextButton`); bei x ≥ y Zeile „Ziel erreicht“ |

- **Nichts wird gespeichert.** Darunter steht einmal die Zeile „Nur zum Mitzählen. Gespeichert wird erst, wenn du die Übung abhakst.“ (`secondary`, `text2`). Der Abschnitt ändert weder Haken noch Streak noch Wochenziel.
- **Lebensdauer:** Timer und Zähler gelten nur, solange das Sheet offen ist; Schließen verwirft den Stand ohne Rückfrage. Hintergrund und Sperre halten den Timer an (wie 3.1), Rückkehr zeigt „Pausiert“.
- **Cues:** wie 9.1 (`tenSecondsLeft`, `timerEnd`), gleiche Einstellung.
- **Abgehakte Übung:** Timer und Zähler bleiben nutzbar (nur lesend, es wird nichts geschrieben); der bestehende Hinweis zu Tauschen und Entfernen bleibt.
- **Grenzfälle:** 320 dp: Knöpfe untereinander voll breit. 200 %: Sheet scrollt, Fläche wächst. Hoher Kontrast/Dunkel: wie 1.2. Reduzierte Bewegung: Zahl springt. Screenreader: dieselben Ansagen wie 9.2 (Zeit läuft, noch 10 Sekunden, Zeit abgelaufen, Pausiert).

## 11. Leere Segmente im Dunkeln: Token-Vorschlag

**Befund:** Ton `board` im dunklen Thema: leeres Segment `raised` (`#282724`) auf Tafel `#1D1C19` hat 1,14:1; auf `page` und in Ton `card` hell sind es 1,11 bis 1,16:1 (Ton `card` dunkel löst der Code bereits mit einer Haarlinie in `control`). Auf `lead` sind es hell 2,11:1 und dunkel 1,87:1. Der Wert steht immer zusätzlich als Text, aber das Objekt selbst soll erkennbar sein (WCAG 1.4.11, Matrix 3:1).

**Vorschlag:** **eine** Regel statt vier Sonderfälle: Ein **leeres Segment bekommt immer eine Kontur von 1 dp** in der Rolle `segmentOpenEdge`; die Füllung bleibt wie heute. Die Rolle ist ein Alias, keine neue Farbe:

| Ton der `SegmentBar` | `segmentOpenEdge` | Kontrast auf dem Untergrund |
|---|---|---|
| `card` hell und dunkel (Session-Kopf, Abschluss, Profil) | `control` | 3,6:1 (hell auf `card`), 3,65:1 (dunkel auf `card`), 4,0:1 (dunkel auf `page`), 3,4:1 (hell auf `page`) |
| `board` dunkel (Tafel) | `control` | 3,65:1 auf `board` |
| `board` hell und `lead` (Moos-Fläche) | `onLead2` | 6,1:1 auf `lead` hell, 4,6:1 auf `lead` dunkel |
| Hoher Kontrast | `control` ist `text1` 70 % (≥ 4,5:1), `onLead2` unverändert | 6,7 bis 7,9:1 |

- Das Segment „heute offen“ behält seinen Rahmen 1,5 dp in der Füllfarbe (`leadText`, `boardNum`, `onLead`) und bleibt damit von der stillen Kontur (1 dp, grau bzw. hell) durch Farbe, Stärke und das Wort „heute“ unterscheidbar; in Graustufen trägt der Helligkeitsunterschied (Füllfarbe ≥ 7:1 gegen Untergrund, Kontur rund 3,6:1).
- Geltungsbereich: alle `SegmentBar`-Einsätze (Tafel, Session, Abschluss, Onboarding, Profil). Betroffen sind in L4 Session-Kopf und Abschluss (Ton `card`) und die bereits gebaute Tafel (Ton `board`). Die bestehende Sonderbehandlung „nur Ton `card` dunkel“ in `segment_bar.dart` geht in die Regel über. Das ändert Goldens (Tafel dunkel, Segmente hell), die Liste belegt F2-5b3 nach dem ersten Lauf; Freigabe nach E3.
- Kostenpunkt: bei 4 dp Höhe bleiben innen 2 dp Fläche, bei 6 dp 4 dp; die Segmente wirken minimal kräftiger. Alternative (schwächer): nur `board` dunkel ändern; hell bleiben 1,1 bis 2,1:1 und der Befund bleibt dort offen.

## 12. Texte (neu in `strings_de.dart`; alle `[Vorschlag]`, ohne Ausrufezeichen und Emoji)

Übernommen aus Plan und Brief (keine neuen Wörter): „Training starten“, „N Übungen offen“, „Du brauchst heute“, „Los geht’s“, „Übung N von M“, „Satz N von M“, „Pause“, „Überspringen“, „Schmerz melden“, „Eine Wiederholung zurück“, „Geschafft“, „Weiter zum Check-up“, „Später“, „Wie lief’s?“, „Details je Übung?“, „leicht“, „passend“, „schwer“, „Schmerz“, „Gewicht erhöht“, „Warum übersprungen?“, „Zeit“, „Material fehlte“, „Anderes“, „Speichern“, „Check-up erledigt“, „Los“, Statuswörter und Gesichts-Wörter.

| Schlüssel (Vorschlag) | Wortlaut | Ort |
|---|---|---|
| `resumeTraining` | Training fortsetzen | Heute A und D (3.2) |
| `sessionTotalTime` | Gesamtzeit | Kopf |
| `setOfN(n, m)` | Satz $n von $m | Chip |
| `counterKind` / `timeKind` / `setsKind` | Wiederholungen / Zeit / Sätze | `meta`-Zeile der Fläche |
| `counterFirstHint` | Tippe auf die Zahl, um zu zählen | Fläche, x = 0 |
| `counterGoal` | Ziel erreicht | Fläche, Ansage |
| `setDone` / `setDoneNeedsRep` | Satz fertig / Zähle zuerst mindestens eine Wiederholung (Screenreader-Hinweis) | Hauptknopf |
| `timerStart` / `timerReady` / `timerRunning` | Start / Bereit / Läuft | Zeitübung |
| `timerTenLeft` | noch 10 Sekunden | Zeile, Ansage |
| `timerEnded` | Zeit abgelaufen | Zeile, Ansage, Detail |
| `holdRepsPerSet(n)` | $n Wiederholungen je Satz | Zeile bei Zeit plus Wiederholungen |
| `setsOnlyHint` | Wenn der Satz geschafft ist, tippe auf Satz fertig | Fläche ohne Zahl |
| `restTitle` / `restSetDone(n, m)` / `restNext(n, m)` / `restSkip` | Satzpause / Satz $n von $m geschafft / Als Nächstes: Satz $n von $m / Satzpause überspringen | Satzpause |
| `exerciseDoneTitle` / `continueNext` | Übung geschafft / Weiter | Übung fertig |
| `pausedTitle` / `resume` / `pausedLine` | Pausiert / Fortsetzen / Das Training wartet an dieser Stelle | Pausiert |
| `skipExerciseLabel` | Übung überspringen | Screenreader des Knopfes „Überspringen“ |
| `skippedSnack` / `abortedSnack` / `endedSnack` | Übung übersprungen / Übung abgebrochen / Training beendet | Snackbars |
| `variantChip` | Leichtere Variante | Chip |
| `packHint` | Hake ab, was bereitliegt | Packliste |
| `packFor(names)` | für $names | Meta der Zeile |
| `packSwap` / `packSwapLabel(m)` | Übung tauschen / Übung tauschen, weil $m fehlt | Zeile |
| `packNoSwap` | Keine andere Übung zum Tauschen | Zeile, Sheet |
| `packSwapWhich` | Welche Übung tauschen? | Sheet |
| `packSwapped(neu, alt)` | Getauscht: $neu statt $alt | Snackbar, Ansage |
| `packEmptyTitle` / `packEmptyLine` | Kein Material nötig / Für die Übungen von heute brauchst du nichts. | leere Packliste |
| `endTitle` | Training beenden? | Dialog |
| `endBodyDone` | Was du erledigt hast, bleibt gespeichert. Der Tag bleibt offen und zählt noch nicht fürs Wochenziel. Du kannst später neu starten oder „Fertig für heute“ wählen. | Dialog |
| `endBodyNone` | Du hast in diesem Training noch nichts erledigt. Der Tag bleibt offen. | Dialog |
| `endConfirm` / `endContinue` | Beenden / Weitermachen | Dialog |
| `painBodyVariant` | Du kannst mit einer leichteren Variante weitermachen oder die Übung abbrechen. | Sheet |
| `painBodyNone` | Du kannst die Übung abbrechen. | Sheet |
| `painVariant` / `painAbort` / `painBack` | Leichtere Variante / Übung abbrechen / Zurück | Sheet |
| `cuSubtitle(unit, week)` | $unit · Woche $week | Sheet |
| `cuDetailsOptional` | Freiwillig | Zeile Details |
| `cuNeedRating` | Wähle zuerst, wie es lief | Fußbereich |
| `cuDifficultyGroup(name)` | Wie war $name? | Screenreader |
| `cuSkipped` | übersprungen | Block |
| `cuSaved` | Gespeichert | Snackbar |
| `cuEntryTitle` / `cuEntryLine` | Wie lief dein Training? / Eine Frage zur Einheit | Heute-Eintrag |
| `statTime` / `unitMin` / `statExercises` | Zeit / Min / Übungen | Abschluss |
| `detailTimer` / `detailCount` | Timer / Mitzählen | Übungsdetail |
| `detailReset` / `detailAgain` | Zurücksetzen / Nochmal | Übungsdetail |
| `detailNotSaved` | Nur zum Mitzählen. Gespeichert wird erst, wenn du die Übung abhakst. | Übungsdetail |
| `annResumed` / `annRestEnd(n, m)` / `annNextExercise(i, n, name)` / `annVariant(name)` | Weiter geht’s / Satzpause vorbei, Satz $n von $m / Übung $i von $n, $name / Leichtere Variante: $name | Ansagen |
| `displaySoundHint` (ersetzt „Wirkt, sobald es Töne gibt“) | Gilt für Timer und Pausen im Training. Alles steht auch auf dem Bildschirm. | Profil → Darstellung |

## 13. UI-Akzeptanzkriterien (UI-L4-1 ff.)

**Gerüst der Session**
- UI-L4-1: Die Session steht ohne Leiste auf `page`; der Kopf zeigt Schließen (≥ 48 dp), „Übung N von M“ als Text, eine `SegmentBar` (6 dp, Text im Kopf) und die Gesamtzeit mit sichtbarem Label „Gesamtzeit“ (`m:ss`); ab 130 % Schrift oder unter 360 dp steht die Gesamtzeit in einer zweiten Kopfzeile.
- UI-L4-2: Die Arbeitsfläche hat in allen Zuständen (Zählen, Zeit, Satzpause, ohne Zahl, Übung geschafft, Pausiert) Radius 28 und dieselbe Höhe; die y-Position des Hauptknopfs ändert sich beim Zustandswechsel nicht (Golden- oder Widget-Test bei 390 und 320 dp).
- UI-L4-3: Der Hauptknopf-Slot (56 dp) zeigt je Zustand genau den Knopf der Tabelle 2.1 bzw. Abschnitt 3.1.
- UI-L4-4: Bei 320 × 568 dp, 100 % Schrift und höchstens drei Zeilen Kurzanleitung ist der Hauptknopf ohne Scrollen sichtbar; bei 200 % ist jede Funktion per Scrollen erreichbar, nichts ist abgeschnitten.
- UI-L4-5: Anfangsfokus ist der Name der Übung (Überschrift Ebene 1); die Reihenfolge ist Schließen, Kurzanleitung, Arbeitsfläche, „−1“, Hauptknopf, untere Reihe.
- UI-L4-6: In der Session gibt es keinen Verlauf, kein Glühen, keinen Ring oder Orb, kein Konfetti, keine Dauerschleife, kein Gewicht über 600, kein Emoji und kein Ausrufezeichen; Moos (`lead`) erscheint nur im Start-Feld der Knöpfe „Start“ und „Fortsetzen“ (unslop-Prüfung).
- UI-L4-7: Text auf allen Flächen der Session erreicht ≥ 4,5:1 (`text1`/`text2` auf `raised` und `page`, hell und dunkel; Matrix), Ränder und Symbole ≥ 3:1; Hoher Kontrast nach 1.2.

**Satzende, Zeitübungen, Übungen ohne Zahl**
- UI-L4-8: Zählübung: Die Fläche zeigt „x / y“ in `counter`; Tippen auf die Fläche zählt +1; „−1“ (64 dp breit, Label „Eine Wiederholung zurück“) zählt zurück und ist bei 0 deaktiviert; unter 360 dp oder ab 130 % steht „−1“ unter der Fläche voll breit mit sichtbarem Text.
- UI-L4-9: „Satz fertig“ ist bei x = 0 deaktiviert (Deaktiviert-Stil, Hinweis für den Screenreader), ab x ≥ 1 aktiv; bei x ≥ y zeigt die Fläche die Zeile „Ziel erreicht“ und der Knopf ein Haken-Symbol; der Satz endet nie ohne Tipp auf „Satz fertig“; Zählen über y ist möglich.
- UI-L4-10: Zeitübung: bereit zeigt die Dauer (`text2`), „Bereit“ und den Knopf „Start“; der Countdown beginnt nur nach dem Tipp; läuft er, zeigt die Zeile „Läuft“ und der Slot „Satz fertig“ (`SecondaryButton`).
- UI-L4-11: In den letzten 10 Sekunden steht die Zeile „noch 10 Sekunden“ bis zum Ablauf; Ansage einmal; Cue nur bei eingeschaltetem Ton bzw. Vibration; die Information ist nie nur Ton oder Farbe.
- UI-L4-12: Mit Ablauf der Zeit wechselt der Bildschirm ohne Tipp in die Satzpause (bzw. „Übung geschafft“); die Satzpause zeigt `Satz N von M geschafft` und `Als Nächstes: Satz N+1 von M`.
- UI-L4-13: Satzpause: Label „Satzpause“, Restzeit in `counter`, Slot „Satzpause überspringen“; nach Ablauf oder Überspringen steht der nächste Satz im Zustand „bereit“; nach dem letzten Satz einer Übung gibt es keine Satzpause.
- UI-L4-14: Übung ohne Zahl und ohne Dauer: Die Fläche zeigt „n / m“ mit Label „Sätze“ und die Hinweiszeile, ist nicht tippbar, hat kein „−1“; „Satz fertig“ ist von Anfang an aktiv.
- UI-L4-15: „Übung geschafft“ zeigt den Haken und den Titel, das Segment füllt sich (320 ms; bei reduzierter Bewegung sofort), nach 1,2 s folgt die nächste Übung bzw. der Abschluss; „Weiter“ springt sofort.
- UI-L4-16: „Überspringen“ geht ohne Dialog zur nächsten Übung, das Segment bleibt leer, Snackbar „Übung übersprungen“ ohne „Rückgängig“; der Screenreader liest „Übung überspringen“.

**Pausiert und Wiederaufnahme**
- UI-L4-17: In „Pausiert“ steht das Wort „Pausiert“ mit `pause`-Symbol (16 dp) in der Fläche, die Zahl in `text2`, Rand 2 dp `control`, die Zeile „Das Training wartet an dieser Stelle“, der Slot „Fortsetzen“; „Pause“ in der unteren Reihe entfällt; Zählen und „Satz fertig“ sind nicht möglich.
- UI-L4-18: Nach Hintergrund oder Sperre steht die Session in „Pausiert“ an derselben Stelle, Fokus auf „Fortsetzen“; „Fortsetzen“ setzt Restzeit und Zählerstand fort, Ansage „Weiter geht’s“.
- UI-L4-19: Nach Neustart am selben Tag heißt der Heute-Knopf „Training fortsetzen“ mit Meta „Übung N von M“ (A) bzw. der Kartenknopf „Training fortsetzen“ (D); die Session öffnet nicht von selbst; ein Tipp öffnet sie pausiert an derselben Stelle; nach „Beenden“ heißt der Knopf wieder „Training starten“.

**Beenden und Schmerz melden**
- UI-L4-20: Schließen, Zurück-Taste und -Geste öffnen den Dialog „Training beenden?“; es gibt kein stilles Schließen.
- UI-L4-21: Der Dialog (`CuraDialog`) nennt je nach Lage den Text `endBodyDone` oder `endBodyNone`, zeigt „Weitermachen“ (`PrimaryButton`, initial fokussiert) vor „Beenden“ (`SecondaryButton`), ohne Rot und ohne Warnsymbol; Zurück/Escape wirkt wie „Weitermachen“.
- UI-L4-22: Bei offenem Dialog bzw. Sheet laufen Gesamtzeit, Countdown und Satzpause nicht weiter und setzen nach „Weitermachen“ bzw. „Zurück“ an derselben Stelle fort.
- UI-L4-23: „Beenden“ schließt die Session, zeigt Heute mit Fokus auf dem Startknopf und die Snackbar „Training beendet“; es erscheinen kein Abschluss, kein Check-up-Eintrag, keine Änderung an Wochenziel-Zahl und -Segment (Widget-Test).
- UI-L4-24: Das Sheet „Schmerz melden“ zeigt Manny `traurig` (96 dp), Titel, Text und neutrale Knöpfe (`SecondaryButton`, „Zurück“ als `TextButton`), kein `lead`, kein Kupfer; mit Variante in der Reihenfolge Variante, Abbrechen, Zurück, ohne Variante nur Abbrechen und Zurück (kein deaktivierter Variantenknopf).
- UI-L4-25: „Leichtere Variante“ zeigt Name und Bild der Variante und den Chip „Leichtere Variante“, der laufende Satz beginnt neu; „Übung abbrechen“ lässt das Segment leer und geht zur nächsten Übung mit Snackbar „Übung abgebrochen“; es wird kein Schmerzwert abgefragt.
- UI-L4-26: Dialog und Sheet scrollen bei 320 dp und 200 % Schrift, Knöpfe stehen untereinander voll breit, nichts ist abgeschnitten.

**Packliste**
- UI-L4-27: Die Packliste erscheint nur, wenn offene Übungen Material haben; sonst beginnt die Session mit Übung 1, ohne leeren Schritt.
- UI-L4-28: Sie zeigt den Titel „Du brauchst heute“ (Überschrift Ebene 1), die Zeile „Hake ab, was bereitliegt“, die Zeilen in einer Karte, „Los geht’s“ fest unten (56 dp, immer aktiv; ab 130 % Schrift oder Höhe unter 600 dp am Ende des Scrollinhalts).
- UI-L4-29: Jede Zeile hat Abhakfeld (Treffer ≥ 48 dp), Material, Meta „für …“ (bricht um) und ist ≥ 56 dp hoch; abgehakt: Name in `text2`, Haken-Symbol; Screenreader „…, abgehakt“ bzw. „…, nicht abgehakt“.
- UI-L4-30: „Übung tauschen“ steht nur in nicht abgehakten Zeilen, deren betroffene Übung einen Kandidaten hat; sonst steht „Keine andere Übung zum Tauschen“; mehrere betroffene Übungen öffnen das Sheet „Welche Übung tauschen?“.
- UI-L4-31: Nach dem Tausch aktualisiert sich die Liste, Snackbar und Ansage „Getauscht: … statt …“, Haken und Streak ändern sich nicht; ist danach kein Material mehr nötig, zeigt die Liste die `NoticeCard` „Kein Material nötig“.
- UI-L4-32: Manny `normal` (84 dp) steht dekorativ neben dem Titel (nicht fokussierbar, ohne Sprechblase) und entfällt unter 360 dp und ab 130 % Schrift.

**Check-up nach der Einheit**
- UI-L4-33: Das Sheet zeigt Titel „Wie lief’s?“, Untertitel „<Einheit> · Woche M“, fünf Linien-Gesichter mit Wort und „Ausgewählt: …“ (Regeln UI-V3-56), darunter die Zeile „Details je Übung?“ (zu), Speichern und Später; unter 360 dp oder ab 130 % stehen die Gesichter als Zeilen.
- UI-L4-34: „Speichern“ ist bis zur Pflichtantwort deaktiviert, die Zeile „Wähle zuerst, wie es lief“ steht sichtbar, solange er deaktiviert ist; der Fußbereich (Speichern, Später) ist bei Höhe ≥ 640 dp und Schrift < 130 % fest, sonst am Ende des Scrollinhalts; bei 320 dp und 200 % Schrift ist alles erreichbar und nichts abgeschnitten.
- UI-L4-35: „Details je Übung?“ klappt per Tipp, Enter und Leertaste auf; der Screenreader nennt den Zustand; die Zeile fehlt ohne erledigte und ohne übersprungene Übung.
- UI-L4-36: Je erledigter Übung steht Name, Umfang und die Vierfachwahl „leicht · passend · schwer · Schmerz“ (Rand 3 dp plus Haken bei Wahl, kein Rot oder Grün); keine Wahl heißt keine Angabe; erneutes Tippen hebt die Wahl auf; „Gewicht erhöht“ steht nur bei Positionen mit Gewicht.
- UI-L4-37: Je übersprungener Übung (nur geführte Session) steht Name, „übersprungen“ mit `skip`-Symbol und „Warum übersprungen?“ mit vier Zeilen (Zeit, Schmerz, Material fehlte, Anderes); beim Weg „Fertig für heute“ gibt es solche Blöcke nicht.
- UI-L4-38: Nach „Schmerz melden“ klappen die Details von selbst auf und zeigen die vorbelegte Wahl sichtbar und änderbar; es wird nichts unsichtbar vorbelegt.
- UI-L4-39: „Speichern“ schließt Sheet und Abschluss, zeigt Heute mit der Snackbar „Gespeichert“ und dem Eintrag „Check-up erledigt“ samt `StatusChip` (offline „Wartet auf Verbindung“); „Später“ führt zu Heute mit dem Eintrag aus UI-L4-40.

**Heute-Eintrag bei „Später“**
- UI-L4-40: Nach „Später“ (und nach Schließen des Abschlusses) steht auf Heute an der Stelle des Check-up-Eintrags eine Karte (68 dp, Haarlinie) „Wie lief dein Training?“ mit „Eine Frage zur Einheit“ und „Los“ (48 dp); sie hat kein „Heute nicht“; „Los“ öffnet dasselbe Sheet.
- UI-L4-41: Die Karte wechselt nach „Speichern“ in „Check-up erledigt“ mit Haken und `StatusChip` (Wird gesendet, Wartet auf Verbindung, Gesendet); nach Tagesende steht sie nicht mehr da; unter 360 dp oder ab 130 % bricht sie um (Text, dann „Los“ voll breit).

**Abschluss**
- UI-L4-42: Beim Weg „Fertig für heute“ zeigt die Zahlenzeile zwei gleich breite Zellen (Übungen, Streak) ohne Zelle Zeit und ohne Platzhalterwert; bei geführter Session drei Zellen mit Zeit in „Min“ (gerundet, mindestens 1).
- UI-L4-43: Der Titel lautet bei jedem Abschluss „Geschafft“, auch bei „1 von 3“; die Übungszelle nennt die tatsächliche Zahl; kein „nur“, kein „leider“; Manny `freudig`.
- UI-L4-44: Das Schließen (X) des Abschlusses verhält sich wie „Später“; beide Wege öffnen denselben Abschluss; `FinishSummarySheet` wird nicht mehr geöffnet.

**Timer und Zähler im Übungsdetail**
- UI-L4-45: Das Übungsdetail zeigt bei Zeitübungen den Abschnitt „Timer“, bei Zählübungen „Mitzählen“, bei Übungen ohne Zahl und ohne Dauer keinen Abschnitt; die Fläche (`raised`, Radius 12, ≥ 96 dp) zeigt die Zahl in `cardTitle`.
- UI-L4-46: Timer: Start, Pause, Fortsetzen, Zurücksetzen, Nochmal nach Tabelle in Abschnitt 10; Hintergrund oder Sperre halten ihn an („Pausiert“); Cues und Ansagen wie 9.
- UI-L4-47: Die Zeile „Nur zum Mitzählen. Gespeichert wird erst, wenn du die Übung abhakst.“ steht im Abschnitt; Timer und Zähler schreiben nichts (kein Haken, kein Streak, kein Wochenziel; Test); Schließen verwirft den Stand ohne Rückfrage.

**Segmente, Ton, Texte**
- UI-L4-48: Jedes leere Segment trägt eine 1-dp-Kontur in `segmentOpenEdge` (Abschnitt 11) mit ≥ 3:1 gegen den Untergrund in Hell, Dunkel und Hoher Kontrast (Kontrastprüfung für Ton `card`, `board`, `lead`); das Segment „heute offen“ behält seinen Rahmen 1,5 dp.
- UI-L4-49: Ton und Vibration folgen den Einstellungen (aus = keine Aufrufe, Fake-Test); jedes Signal hat eine sichtbare und eine angesagte Entsprechung nach 9.1; `displaySoundHint` lautet „Gilt für Timer und Pausen im Training. Alles steht auch auf dem Bildschirm.“
- UI-L4-50: Alle neuen Texte stehen in `strings_de.dart`, ohne Ausrufezeichen, ohne Emoji, ohne Punkt hinter Kurztexten (Sätze mit Punkt), ohne Hype-Wörter (`texts_v3_test`).

**Änderungen an bestehenden Kriterien:** UI-V3-51 ergänzt um „Satz fertig“ und „Start“ (2.1); UI-V3-52 ergänzt um Zustand „Pausiert“ (3.1) und den Dialog „Training beenden?“; UI-V3-53 ergänzt um die Zahlenzeile ohne Zeit (8); UI-V3-54 ergänzt: „Später“ und Schließen des Abschlusses setzen den Eintrag aus 7; UI-V3-23 gilt mit „Training fortsetzen“ (3.2) bei gespeicherter Session; Brief 6 Manny-Tabelle bekommt die Zeile „Packliste · normal · 84 dp · dekorativ“; Brief 4 `CheckupEntry` bekommt die Variante „Einheit“ (7).

## 14. Annahmen, Abweichungen, offene Entscheidungen, nicht enthalten

**Annahmen (bis zur Klärung):**
- Der Dialog „Training beenden?“, das Schmerz-Sheet und das Sheet „Welche Übung tauschen?“ halten die Timer an (kein sichtbares „Pausiert“ dazwischen).
- Eine angefangene, nicht beendete Übung wird beim Beenden nicht gespeichert (nur `done`- und `skipped`-Ergebnisse, Plan 3); das sollte F2-5b1 bestätigen.
- Bei „Leichtere Variante“ beginnt der laufende Satz neu.
- „Tagesende“ für den Eintrag aus 7 ist das Ende des lokalen Kalendertags, an dem „Später“ gewählt wurde.
- Antippen von Manny in der Packliste öffnet nichts (Brief 5.1 listet dort keinen Zugang).
- Der Zeitübungs-Countdown gilt je Satz; die Wiederholungen bei Zeit plus Wiederholungen sind nur Anzeige.
- Die Kurzanleitung und das Bild stammen aus Plan 8.5 (`short_instruction`, Illustration bis L8).

**Abweichungen von Brief v3 7.7 (zur Freigabe):** „Satzpause überspringen“ im Hauptknopf-Slot statt `TextButton` „Überspringen“ in der Fläche (2.1); Abstände, Bildhöhe, Zeilenaufbau der Fläche und der „−1“-Breite sind dort nicht festgelegt und hier ergänzt.

**Offene Entscheidungen für den Nutzer (nicht blockierend, Empfehlung zuerst):**
1. **Titel bei vorzeitigem Abschluss:** „Geschafft“ bleibt (Empfehlung) oder „Abgeschlossen“ (ehrlicher bei „1 von 3“, aber bei 320 dp und 130 % Titelgröße zu breit; dann `title` 24/28 oder Zeilenumbruch nötig).
2. **Wiederaufnahme nach Neustart:** kein Öffnen von selbst, Weg über „Training fortsetzen“ auf Heute (Empfehlung) oder die App öffnet direkt die pausierte Session (schneller, aber überraschend nach Stunden).
3. **„Satz fertig“ bei laufender Zeitübung** (vorzeitig beenden) bleibt erlaubt (Empfehlung) oder der Countdown muss ablaufen.
4. **Zeit plus Wiederholungen:** Countdown je Satz mit Hinweiszeile (Empfehlung) oder eigener Zähler je Wiederholung (braucht eine Logikänderung, A10).
5. **Sicherheitssatz im Schmerz-Sheet** (z. B. „Bei starken Schmerzen höre auf und sprich mit deinem Physio.“): in dieser Ergänzung **nicht** enthalten (kein Wortlaut ohne Freigabe des Nutzers und fachliche Prüfung); Aufnahme möglich.
6. **Token `segmentOpenEdge` für alle Töne** (Empfehlung) oder nur `board` dunkel (weniger Golden-Änderungen, Befund hell bleibt).

**Nicht enthalten:** Tages-Check-up, Warnzeichen, Kürzung (L5); Pflege der leichteren Variante (L6); Übungsbilder (L8, bis dahin Illustration); Audio-Paket (O-37); Bildschirm wach halten (R6, Geräteprüfung X2-9); Demo-Modus (unverändert); Bearbeiten der Session-Historie; neue Manny-Posen; Rückgängig für „Überspringen“.
