<!-- Entwurf F2-D5, Stand 2026-12-19. Status: BRIEF ZUR FREIGABE. Nach Nutzerfreigabe als Abschnitt E-V3-9 an docs/design/design-brief-v3.md anhängen oder als eigene Datei beibehalten. Kein neues Grunddesign, keine Mockups (Optik = Brief v3 Moos/Barlow, Ergänzung 4); Skizzen und Maße stehen im Text. -->

**Ergänzung E-V3-9 (2026-12-19): Lieferung L5 Check-ups und Frage an den Physio** (Paket F2-D5; Grundlage: Plan `flutter-plan-ausschnitt-2.md` Zeile L5, 3.7 Teil B mit Brief-Folgen N-14, 8.6 bis 8.8; Brief v2-Ergänzung 2 Teil B (B1 bis B7, Wortlaute dort am 2026-10-14 freigegeben, soweit unten als „freigegeben“ markiert); Brief v3 4, 7.2, 7.3, 7.9, 7.11, 7.12, 7.13, 8, UI-V3-21, -55, -60; Ergänzung 4 (E-V3-8) 6, 7, 12; Bestand `lib/ui/checkup/*`, `rating_scale.dart`, `status_chip.dart`, `notice_card.dart`, `settings_row.dart`)

Diese Ergänzung ersetzt die **Optik** von v2-E2 B3 bis B7 durch die von Brief v3 und übernimmt dessen **Verhalten**, wo unten nichts anderes steht. Es gibt **keine neue Farbe, keine neue Schriftgröße, kein neues Icon**. Neue Komponenten: nur der `PainSlider` (Brief v3 4 nennt ihn, im Bestand fehlt er) und die Zusammensetzung „Frage-Sheet“ aus vorhandenen Bausteinen (`CuraSheetRoute`, `SheetTitleBar`, `SegmentBar`, `RatingScale`, `StepScale`, `PrimaryButton`, `TextButton`, `SecondaryButton`, `NoticeCard`, `StatusChip`, `InfoChip`, `SettingsRow`, `CuraTextField`, `CheckupEntryCard`). Icons aus `CuraIcons`: `check`, `checkCircle`, `clock`, `pause`, `sync`, `chevronDown`, `chevronRight`, `minus`, `plus`, `info`, `alertTriangle`, `help`, `wifiOff`, `arrowLeft`, `close`.

**Wichtig vorab zur Stimmungs-Nachricht (Spec C-3, O-21):** Sie geht **nur an den Physio**. Die Patienten-App zeigt sie nie. Für L5 entsteht dafür **keine Patienten-Oberfläche**; die Darstellung beim Physio gehört zu Teil D bzw. L7 (Kachel 2). Hier stehen nur die Kriterien, die das Nicht-Erscheinen prüfbar machen (Abschnitt 5).

## 0. Unslop: Audit und Direction (nur für die neuen Flächen)

**Audit der Lücken (was ohne Vorgabe entstehen würde, `signs.md`):**
- Smileys in Rot bis Grün, Schmerz-Skala als Farbverlauf grün zu rot, Schmerz-Regler mit Verlaufsspur und Schein (Verläufe, Glow, Statusfarbe als Wertung).
- „Super, danke!“, „Gut gemacht!“, Konfetti nach dem Check-up, Manny `freudig` oder `traurig` je nach Antwort (Ausrufezeichen, Reaktion auf Stimmung; C-3).
- Warnhinweis als rote Karte mit Ausrufezeichen-Symbol, Sirenenton, blinkend; „Dein Schmerz ist zu hoch!“ (Alarmismus, Grund und Zahl, die der Patient nie sehen soll).
- Fragen an den Physio als Chat mit Blasen, „schreibt …“, Antwort-Pille, grünem Punkt „besprochen“ (Chat-Look, Farbstatus).
- Bestand: Die Flächen sind neu, `CheckupEntryCard` (Variante Einheit) und `NoticeCard fixedHint` sind neutral. Befund im Bestand: keiner.

**Direction (aus Brief v3 2, nicht neu):** sportlich, zählbar, gelassen; die Anzeigetafel. Der Tages-Check-up ist **Chrome, kein Moment**: ruhige Flächen `card`/`raised`, Haarlinien, ein Knopf `ink`. **Signatur dieser Lieferung:** die `SegmentBar` „Frage N von 6“ als Zählleiste und die Condensed-Zahl beim Schmerz (`cardTitle`), sonst nichts. Moos (`lead`) erscheint **nirgends** in den Check-up-Sheets und im Warnkontext (Brief 7.13); Kupfer nirgends. Der feste Hinweis und „Heute etwas kürzer“ sind nüchtern: Symbol, Titel, zwei Sätze.
**Template-Check:** Eine generische Gesundheits-App hätte Smileys in Ampelfarben, einen Schieberegler mit Farbverlauf, eine rote Warnkarte und eine Chat-Blase für die Physio-Frage. Hier stehen Linien-Gesichter mit Wort, eine neutrale Zahl mit Spur, eine Hinweiskarte mit Rand und eine Textliste mit Statuswort. Das passt nur zu CuraOne.
**Durchgänge (Werte):** Abstände 8, 12, 16, 24 (4-dp-Skala); Farbe nur Rollen aus 3.1, Zustand nie nur über Farbe (Wort, Symbol oder Rand dazu), **kein Rot und kein Grün für Werte**; Icons 20 dp in Zeilen und Knöpfen, 16 dp inline; Texte Satzschreibung, kein „!“, kein Punkt hinter Titeln, Labels und Knöpfen (Sätze mit Punkt); Gewichte 400 bis 600; Radien 20 (Sheet), 12 (Karte, Kachel), 10 (Knopf, Zeile, Feld), 6 (Chip); Bewegung eine Kurve, Dauern 120/200/320 ms, keine Schleife, keine Animation der Skalen außer Haken-Feld und Segment.

## 1. Gemeinsames und Wiederverwendung

| Fläche | Baustein | Neu? |
|---|---|---|
| Karte „Wie geht’s dir heute?“ auf Heute | `CheckupEntryCard`, Variante **Tag** (Brief v3 4 `CheckupEntry`; die Variante Einheit aus E-V3-8 7 existiert) | Variante, kein neuer Baustein |
| Frage-Sheet | `CuraSheetRoute` (Radius 20, opak), `SheetTitleBar`, `SegmentBar` (6 Segmente), `RatingScale`, `StepScale`, `PainSlider`, Fußbereich wie L4 (6.1) | `PainSlider` neu; sonst Zusammensetzung |
| Fester Hinweis | `NoticeCard fixedHint` | vorhanden |
| „Heute etwas kürzer“ | `NoticeCard info`, `InfoChip` („gekürzt“) | vorhanden |
| Profil-Zeile | `SettingsRow` | vorhanden |
| Frage-Seite | Vollbild-Seite (wie Chat, Brief v3 7.10), `CuraTextField`, `PrimaryButton`, `StatusChip`, `NoticeCard`, `card` mit Haarlinien | vorhanden; Mehrzeiligkeit von `CuraTextField` prüft der Umsetzer |

Querschnitt für **alle** Flächen dieser Ergänzung (gilt zusätzlich zu E-V3-8 1.2):
- **320 dp:** Seitenrand 16, kein horizontales Scrollen; Skalen als Zeilen (`scaleAsRows`: unter 360 dp oder ab 130 % Schrift); Knopfreihen untereinander.
- **200 %:** nichts abgeschnitten, Umbruch statt Ellipsis; Fußbereiche am Ende des Scrollinhalts.
- **Dunkel:** nur Tokens; Kacheln Rand `control`; Karten mit Haarlinie.
- **Hoher Kontrast:** Ränder 1,5 dp `text1` 40 %, Gesichter Strich 2,25 dp (wie L4); `text2`/`text3` werden `text1`.
- **Bewegung reduzieren:** Fragewechsel ohne Überblendung (Inhalt tauscht sofort), Segment füllt sich sofort, Haken setzt sofort.
- **Screenreader:** jede Skala eine Radiogruppe mit dem Fragetext als Label; Statuswechsel als Text, höflich, einmal.
- **Ziele:** alle Treffer ≥ 48 dp.

## 2. Tages-Check-up-Karte auf Heute (`CheckupEntryCard`, Variante Tag)

### 2.1 Ort und Reihenfolge auf Heute
- **Heute A:** Position 4 (Brief 7.2), nach den Hinweisen, vor den Übungen. **Heute D:** Position 3 (7.3), nach der Wochenziel-Zeile.
- **Stehen beide Einträge da** (Tag und Einheit, E-V3-8 7), steht der **Tages-Check-up oben**, der Eintrag zur Einheit darunter; Abstand 12.
- **Hinweise** (fester Hinweis, „Heute etwas kürzer“, „Nicht aktuell“, Sync) stehen in dieser Reihenfolge **über** den Einträgen (Brief 7.2 Nr. 3, 7.3 Nr. 4: dort nach dem Eintrag; siehe Abweichung (a) und offene Entscheidung 1).

### 2.2 Aufbau (Skizze 390 dp, Karte `card`, Haarlinie, Radius 12, Innenabstand 16/8)
```
┌────────────────────────────────────────────┐
│ Wie geht’s dir heute?         [Heute nicht] [ Los ] │  heading / TextButton 48 / PrimaryButton klein 48
│ 6 kurze Fragen                                │  secondary, text2
└────────────────────────────────────────────┘
```
- Titel `heading` `text1`, Zeile `secondary` `text2`; **Wortlaut aus Brief v3** (`checkupCount`, `checkupSkip`, `checkupGo`, `checkupDone`); der Titel „Wie geht’s dir heute?“ ist neu in `strings_de.dart` (Brief v3 4 nennt ihn; Schreibweise mit ’ wie im übrigen Bestand).
- **Höhe** mindestens 68, wächst mit der Schrift. Reihe aus Text links und zwei Knöpfen rechts nur, wenn Titel und beide Knöpfe in eine Zeile passen (Titel bricht dabei höchstens auf zwei Zeilen). Sonst (unter 360 dp, ab 130 % Schrift oder wenn der Titel in drei Zeilen bräche): Text oben, darunter **„Los“ voll breit (48)**, darunter **„Heute nicht“ voll breit als `TextButton` (48)**; Reihenfolge von Fokus und Anzeige: Los, dann Heute nicht.
- **Screenreader:** Karte als Gruppe „Wie geht’s dir heute? 6 kurze Fragen“; Knöpfe „Los, Check-up starten“ und „Heute nicht, Check-up überspringen“.

### 2.3 Zustände der Karte

| Zustand | Darstellung |
|---|---|
| **angeboten** | wie 2.2 |
| **begonnen, Sheet geschlossen** (Entwurf liegt im Speicher, 3.5) | Zeile `secondary` „Frage 3 von 6“ statt „6 kurze Fragen“; „Los“ heißt **„Weiter“**; „Heute nicht“ bleibt |
| **gespeichert, wird gesendet** | Zeile „Check-up erledigt“ mit `check` und `StatusChip` „Wird gesendet“ (Aufbau und Maße wie `CheckupEntryCard` im Zustand nicht öffnbar, L4) |
| **gespeichert, offline** | wie oben mit `StatusChip` „Wartet auf Verbindung“; darunter `secondary` „Wird gesendet, sobald du wieder online bist.“ (aus v2-E2, B3; Zeile nur in diesem Zustand) |
| **gesendet** | „Check-up erledigt“ mit Haken und `StatusChip` „Gesendet“; bleibt bis Tagesende stehen; nicht änderbar |
| **„Heute nicht“ gewählt** | Karte verschwindet; Snackbar „Check-up übersprungen“ mit Aktion „Rückgängig“ (6 s, Muster Brief 6.3); nach „Rückgängig“ steht die Karte wieder da; am nächsten Tag erscheint sie neu (UI-V3-21) |
| **Laden / Wiederherstellen** | Heute zeigt die Karte erst, wenn der Tageszustand bekannt ist (kein Aufblitzen von „angeboten“, das danach verschwindet); sonst Platzhalter `raised` in Kartenform, höchstens 300 ms ohne Bewegung (Brief 8) |
| **dauerhaft nicht angekommen** | keine eigene Karte; `NoticeCard sync` unter der Kopf-Karte wie v2-E2 (Abschnitt „zurückgestellte Einträge“); der Wortlaut bleibt dort |
| **Tageswechsel** | gestern erledigte oder übersprungene Karte weg, heute neu angeboten; ein noch nicht gesendeter Eintrag von gestern wird weiter gesendet (Warteschlange, kein Hinweis darauf) |

- **Fokus:** Nach „Speichern“ (Fertig) landet der Fokus auf der Zeile „Check-up erledigt“; nach „Heute nicht“ auf der nächsten Position (Hinweis oder Einheit-Eintrag bzw. Übungsliste); nach „Rückgängig“ auf „Los“.

## 3. Tages-Check-up-Sheet (Ablauf mit sechs Fragen)

### 3.1 Aufbau (Skizze 390 × 844, Sheet Radius 20, opak, Höhe nach Inhalt, höchstens 90 %)
```
 SheetTitleBar:  Wie geht’s dir heute?               [X 48]   (title)
 Frage 3 von 6                                      (secondary, text2)
 ▬▬▬▬ ▬▬▬▬ ▬▬▬▬ ▬▬▬▬ ▬▬▬▬ ▬▬▬▬     SegmentBar, 6 hoch, 6 Segmente
 Wie geschwollen ist die verletzte Stelle heute?    (title, Überschrift 2)      16
 [ keine ][ leicht ][ deutlich ][ stark ]           StepScale, 48 hoch, Abstand 8
 Ausgewählt: leicht                                 (secondary)
 Wähle zuerst eine Antwort   (nur solange Weiter deaktiviert; secondary, text2)
 [ Zurück ]                    [   Weiter   ]       TextButton 48 / PrimaryButton 56
```
- **Eine Frage zur Zeit.** Kopf (Titel, „Frage N von 6“, `SegmentBar`) bleibt beim Fragewechsel stehen, nur Fragetext und Skala tauschen. Die Höhe des Sheets springt nicht unnötig: der Skalenbereich hat die Höhe der höchsten Skala (Schmerz) als Mindesthöhe, wenn Höhe ≥ 640 dp und Schrift < 130 %; sonst darf er mit dem Inhalt wachsen (kein Layoutsprung der Fußknöpfe: Fußbereich fest, solange Höhe ≥ 640 dp und Schrift < 130 %, sonst am Ende des Scrollinhalts, wie L4 6.1).
- **`SegmentBar`:** sechs Segmente, beantwortete gefüllt (`text1`), aktuelle mit Rahmen 1,5 dp (Muster „heute offen“, E-V3-8 11), offene mit stiller Kontur (`segmentOpenEdge`). Der Wert steht **immer** zusätzlich als Text „Frage N von 6“ (V2-33); die Leiste ist für den Screenreader ausgeblendet (`ExcludeSemantics`).
- **„Weiter“** (`PrimaryButton` 56, `ink`): erst nach einer Antwort aktiv; deaktiviert bleibt der Knopf fokussierbar mit Hinweis „Wähle zuerst eine Antwort“ (Zeile sichtbar, solange er deaktiviert ist). Bei Frage 6 heißt er **„Fertig“**. **„Zurück“** (`TextButton` 48) fehlt bei Frage 1; sonst springt es eine Frage zurück, Antworten bleiben.
- **Fragewechsel:** Der Screenreader-Fokus springt auf den neuen Fragetext, Ansage „Frage 3 von 6. Wie geschwollen ist die verletzte Stelle heute?“ (v2-E2 B3). Sehende: kein Schieben, kein Überblenden außer 120 ms Einblenden des Fragetextes (entfällt bei reduzierter Bewegung).
- **Pflicht:** alle sechs Werte (Schema, Plan 8.6); kein Überspringen einzelner Fragen. Eine bereits beantwortete Frage zeigt beim Zurückkommen ihre Wahl.

### 3.2 Die sechs Fragen (Reihenfolge und Elemente aus v2-E2 B3, Optik v3)

| N | Fragetext (aus v2-E2 B3, Textform `[Vorschlag]`, soweit dort so markiert) | Element | Wert |
|---|---|---|---|
| 1 | Wie fühlst du dich heute insgesamt? | `RatingScale` (5 Linien-Gesichter, Wort darunter, Rand 3 dp plus Haken-Feld plus „Ausgewählt: …“) | `wellbeing` 1–5 |
| 2 | Wie stark ist dein Schmerz heute? | `PainSlider` 0–10 (3.3) | `pain` 0–10 |
| 3 | Wie geschwollen ist die verletzte Stelle heute? | `StepScale` keine · leicht · deutlich · stark (vier Kacheln in einer Reihe, 48 hoch; 2×2 bzw. Zeilen, wenn Wort plus Haken nicht passt) | `swelling` 0–3 |
| 4 | Wie motiviert bist du heute? | `RatingScale` | `motivation` 1–5 |
| 5 | Wie sehr schränkt dich die Verletzung heute im Alltag ein? | `StepScale` keine · leicht · deutlich · stark | `limitations` |
| 6 | Wie ist deine Stimmung heute? | `RatingScale` | `mood` 1–5 |

- **Wörter der `RatingScale`:** die fünf Wörter des Bestands (L4) in allen drei Fragen gleich (Annahme; kein frageabhängiger Wortlaut, nichts zu lernen). **Wörter von `StepScale`:** in Frage 3 und 5 **dieselben vier** (keine · leicht · deutlich · stark), Screenreader „keine, 1 von 4, nicht ausgewählt“ bis „stark, 4 von 4“ (O-18/O-19).
- **Neutralität:** kein Rot, kein Grün, auch „stark“ und das unterste Gesicht bleiben neutral (Rand und Haken-Feld wie überall).
- **Änderung der Wahl:** erneutes Tippen auf die gewählte Kachel hebt sie hier **nicht** auf (Pflichtfrage; anders als die freiwillige Vierfachwahl in L4); sie lässt sich nur durch eine andere Wahl ersetzen.

### 3.3 `PainSlider` (Schmerz 0 bis 10)
```
  Schmerz: 3 von 10                          (cardTitle, Condensed 40/44, text1; vor Wahl „noch nicht gewählt“ in text2)
  [ − 48 ]  ──●──────────────  [ + 48 ]      Spur 8 hoch, Griff 28 (Treffer 48), 11 Marken 0 bis 10
  0 kein Schmerz              10 stärkster Schmerz   (meta, text2; [Vorschlag])
```
- **Fläche** `raised`, Radius 12, Innenabstand 16; Zahl oben, darunter die Zeile mit Knöpfen und Spur; Endbeschriftung darunter. Spur `control`, Füllung links vom Griff `text1`, Griff `ink` mit Rand 2 dp `page`; **ein Ton, kein Verlauf, kein Farbwechsel nach Wert.** Der Wert steht als **Zahl und Text** („Schmerz: 3 von 10“), nie nur als Position.
- **Start ohne Wert:** Zahl zeigt „Schmerz: noch nicht gewählt“ (`text2`), Griff an 0 gedämpft (Rand `control`). `+` setzt auf 1, `−` auf 0, Tippen auf die Spur setzt den Wert, Ziehen am Griff ändert ihn (Annahme aus v2-E2, dort offene Frage 9). Ab der ersten Wahl ist „Weiter“ aktiv. **Ziehen ist nie der einzige Weg:** `−` und `+` (je 48 × 48, `SecondaryButton`-Optik) ändern um 1; Pfeiltasten und Seite hoch/runter am Griff ändern um 1 bzw. 2.
- **Semantik:** Slider-Rolle, Label „Schmerz, 3 von 10“, Schrittweite 1, Wert nur auf Wunsch angesagt (keine Ansage pro Tipp, Fokus bleibt). Die Endbeschriftungen sind lesbar, nicht fokussierbar.
- **320 dp:** Spur schrumpft (Knöpfe bleiben 48), Endbeschriftungen stehen untereinander; **200 %:** Zahl wächst bis 130 %, Knöpfe unter der Spur in einer Reihe, Beschriftung bricht um.
- **Abweichung (b):** Kein Zählen der Zahl hoch bei Wertänderung (Zahlen „zählen hoch“, Brief 7.2 Bewegung, gilt hier nicht): Die Zahl springt.

### 3.4 Abschluss und Senden
- **„Fertig“** speichert lokal und reiht `submit_daily_checkup` ein (immer erfolgreich auf dem Gerät, kein Fehler im Sheet). Sheet schließt, Heute erscheint, Karte nach 2.3, Snackbar „Gespeichert“ (wie L4, `cuSaved`); Fokus nach 2.3.
- **Kein Dankesbildschirm, kein Manny, keine Zusatzkarte, keine Auswertung.** Nach dem Speichern sind die Werte für den Patienten **nirgends** mehr sichtbar (O-20, v2-E2 B4).
- **Kein Ändern** nach dem Speichern. Zweiter Versuch am selben Tag: ist nicht möglich (Karte ist „erledigt“); `already_submitted` des Servers zählt als Erfolg und zeigt nichts.

### 3.5 Schließen und Entwurf (Abweichung von v2-E2)
- **X und Wegziehen** schließen nur das Sheet. Die Antworten bleiben **im Speicher** (nicht auf dem Gerät gespeichert), die Karte bleibt als „begonnen“ stehen (2.3). Grund: Das ist dasselbe Muster wie in L4 (E-V3-8 6.1); v2-E2 verwarf die Antworten und blendete die Karte aus. „Heute nicht“ bleibt der einzige Weg, den Check-up für den Tag abzulehnen (UI-V3-21). Der Entwurf bleibt bis App-Ende bzw. Tagesende; nach einem Neustart beginnt die Karte wieder bei Frage 1.
- **Zurück-Taste/-Geste** schließt das Sheet wie X (kein Dialog, nichts geht verloren).
- **Grenzfall:** Wechselt der Tag, während das Sheet offen ist, bleibt es für diesen Durchgang offen und speichert unter dem **Tag, an dem es geöffnet wurde** (`local_day`), Entscheidung beim Umsetzer mit der Warteschlange (`invalid_local_day` ist zurückgestellt, nicht verloren).

### 3.6 Grenzfälle
- **320 dp:** `RatingScale` als Zeilen (5 × 56 + 4 × 8 = 312), `StepScale` als Zeilen (4 × 48 + 3 × 8 = 216); Sheet scrollt, Fußbereich am Ende des Inhalts, wenn Höhe < 640. Titel „Wie geht’s dir heute?“ bricht auf zwei Zeilen.
- **200 %:** nichts abgeschnitten; Fragetext bis fünf Zeilen; „Zurück“ und „Weiter“ untereinander voll breit; oben „Weiter“, unten „Zurück“, Fokusreihenfolge wie sichtbar.
- **Dunkel/Hoher Kontrast:** wie 1.
- **Tastatur (Web):** Pfeiltasten wechseln in Radiogruppen die Wahl (Skalen), Tab zum nächsten Element, Enter auf „Weiter“; Escape schließt das Sheet (wie X).
- **Keine Tastatur** im Sheet (keine Texteingabe).

## 4. Fester Hinweis bei Schmerz- und Schwellungs-Warnzeichen

- **Auslöser:** Antwort von `submit_daily_checkup` mit `warning_raised = true` (Schmerz ≥ 7, Anstieg ≥ 3 oder Schwellung stark; Schwellen nur serverseitig). Der Hinweis ist **identisch** für alle Gründe (O-12, O-2), nennt **keinen** Grund, **keine** Zahl und **keinen** Schwellenwert. Die Stimmung löst **nie** einen Hinweis aus.
- **Bauteil:** `NoticeCard fixedHint` (opak, Rand 2 dp `text1` 70 %, Symbol 32-dp-Feld mit `info` (nicht `alertTriangle`: keine Alarmwirkung), Titel `heading`, Text `body`); Warnkontext neutral nach Brief 7.13: kein `lead`, kein Kupfer, kein Manny, keine Szene, **kein Knopf**. Nicht wegklickbar (v2-E2 B4), kein X.
- **Wortlaut (freigegeben 2026-10-14, v2-E2 B4/Entscheidung 4):**
  - Titel: „Hinweis zu deinen Werten“
  - Text: „Deine Angaben zu Schmerz oder Schwellung sind heute auffällig. Dein Physio sieht sie in deinem Verlauf. Bist du unsicher oder wird es schlimmer, sprich ihn an oder such ärztliche Hilfe.“
  - Der Text verspricht keine Reaktion und keinen Zeitpunkt.
- **Ort:** auf Heute ganz oben bei den Hinweisen (2.1), über der Karte „Check-up erledigt“; bleibt bis zum **Tagesende** stehen; am nächsten Tag weg, außer ein neuer Check-up löst ihn erneut aus. Beim Öffnen von Heute gilt der Hinweis aus dem gespeicherten Antwortzustand (`warning_raised` des heutigen Check-ups), er verschwindet nicht durch Neustart.
- **Erscheinen:** **erst nach erfolgreichem Senden** (offline später; Plan 8.6; Annahme v2-E2 Offene Frage 5: kein lokaler Ersatzhinweis). Kein Ton, keine Vibration, **kein Fokusraub**; Ansage als höfliche Live-Region „Hinweis zu deinen Werten. Deine Angaben …“ (Titel plus Text, einmal). Einblenden 200 ms, bei reduzierter Bewegung sofort; die Karten darunter rücken nach (kein Überlagern).
- **Zustände:** nicht offline-fähig (bewusst); Laden/Fehler gibt es nicht (reiner Anzeigezustand aus lokal gespeicherter Antwort). Hoher Kontrast: Rand 2 dp `text1`. 320 dp/200 %: Text bricht um, Karte wächst.
- **Zusammen mit Kürzung (6):** beide stehen da, der feste Hinweis zuerst.
- **Annahme zu `warning_raised`, wenn der Server nicht erreichbar bleibt:** Der Patient sieht den Hinweis nicht; das ist eine Folge von Schwellen nur auf dem Server (dokumentiert, keine Abweichung).

## 5. Stimmungs-Nachricht (5 Tage): Patienten-App

- **Keine Oberfläche.** Die Nachricht geht an den Physio (Spec C-3; Plan 6.9, DB-T58). In der Patienten-App erscheint **nichts**: keine Karte, kein Hinweis, keine Manny-Pose oder -Blase, kein Ton, keine Haptik, keine Änderung eines Wortes, keine Zusatzfrage, kein Hilfsangebot (O-21; V2-106).
- Die Einwilligung (Teil A) nennt die Nachricht bereits (v2-E2 A3, Punkt 5: „Die App zeigt dir diese Meldung nicht an.“).
- **Prüfbar:** Widget-Test über alle Werte der Stimmung 1 bis 5 und über eine Folge von fünf sehr schlechten Tagen: identischer Ablauf und identische Texte nach Frage 6 und auf Heute (UI-L5-22, UI-L5-23).
- **Physio-Seite** (Kachel 2 mit der zusammengefassten Meldung, Marker in Liste): Teil D, nicht hier. Hinweis für L7/F2-D2 D: eine Meldung je Eingang zusammenfassen, Wort „Stimmung“ statt Zahl (aus v2-E2 B6).

## 6. Kürzung bei Schmerz ≥ 6 (E-36, Plan 8.7)

Gilt, wenn der Schmerzwert des **heutigen** Check-ups ≥ 6 ist; ohne Check-up keine Kürzung; wirkt offline sofort (Schwelle E-28 liegt auf dem Gerät). Der Patient sieht **nie** die Schwelle und nie „6“.

### 6.1 Hinweis auf Heute (`NoticeCard info`)
- **Wortlaut (freigegeben 2026-10-14, v2-E2 B5):** Titel „Heute etwas kürzer“; Text „Weil dein Schmerz heute höher ist, ist dein Programm kürzer: ca. 10 statt 20 Min.“ (Zahlen aus der Berechnung; sinngemäß „ca. N statt M Min.“ ). Symbol `chevronDown` im 32-dp-Feld. **Neutral, kein Warnsymbol**, nicht wegklickbar (erklärt die geänderte Liste), kein Knopf.
- **Ort:** bei den Hinweisen (2.1) **nach** dem festen Hinweis (falls beide da sind), vor „Nicht aktuell“ und Sync. Auf Heute D über der `ExerciseCard`.
- **Zeitwahl 10/20/30 Min** bleibt bedienbar, der Hinweis nennt die gekürzte Zeit der gewählten Wahl; ohne Zeitwahl-Änderung ist „ca. M Min.“ die ungekürzte Dauer derselben Wahl.
- **Erscheinen:** sofort nach „Fertig“ im Sheet (nicht erst nach dem Senden); fällt der Schmerzwert nicht auf ≥ 6, gibt es keinen Hinweis.

### 6.2 Gekürzte Übungen
- **Heute A, `ExerciseRow`:** Chip `InfoChip` „gekürzt“ mit `chevronDown` 16 dp (Symbol plus Wort) in der Meta-Zeile; die Umfangsangabe zeigt „2 × 12 statt 3 × 12“ (bzw. „20 statt 30 Sek.“ bzw. „8 statt 12 Wdh.“). Kein farbiger Unterschied außer dem Chip.
- **Heute D, `ExerciseCard`:** Meta (`body`, `onLead2`) zeigt „2 × 12 statt 3 × 12“; das Wort „gekürzt“ mit `chevronDown` steht davor als Text (kein Chip auf der Moosfläche). Screenreader: „Übung 2 von 3, Kniebeuge am Stuhl, gekürzt, 2 mal 12 statt 3 mal 12“.
- **Leichtere Variante bevorzugt** (nur falls vom Physio hinterlegt): Name der Variante, `InfoChip` „Leichtere Variante“ (wie L4) statt „gekürzt“; Meta „Leichtere Variante statt <Name>“ [Vorschlag].
- **Übungsdetail (`ExerciseDetailSheet`):** Unter Kopf und über „Timer“/„Mitzählen“ steht eine Zeile in einem `raised`-Feld (Radius 12, Innenabstand 12, `secondary` `text1`, `chevronDown` 16 dp): „Heute gekürzt: 2 statt 3 Sätze. Dein Physio hat 3 geplant.“ (Wortlaut v2-E2 B5). Bei Dauer „… 20 statt 30 Sek. je Satz. …“, bei Wiederholungen entsprechend (Vorschlag der Formen). **Das Detail nennt die Planwerte des Physios**; Beschreibung und Grenzen der Übung bleiben unverändert. Timer und Zähler arbeiten mit den gekürzten Werten.
- **Abhaken, Abschluss, Wochenziel** ändern sich durch die Kürzung nicht (eine gekürzte Übung zählt als erledigt).
- **Session (L4):** die Arbeitsfläche zeigt die gekürzten Zahlen; auf dem Übungsbildschirm entsteht **keine** zusätzliche Meldung (kein neues Element, E-V3-8 1.1 bleibt).
- **Grenzfälle:** 320 dp: Chip bricht unter die Umfangszeile; 200 %: Zeile im Detail bricht um; Hoher Kontrast: Chip mit Rand 1,5 dp. Reduzierte Bewegung: keine Animation beim Einblenden der gekürzten Liste (Zahlen springen).
- **Mehrere Schmerz-Check-ups am Tag gibt es nicht** (einmal am Tag); die Kürzung ändert sich daher nicht im Lauf des Tages.

## 7. „Frage an meinen Physio“ (PB-D, Plan 8.8)

### 7.1 Profil-Zeile
- `SettingsRow` (≥ 56 dp, Chevron) mit Titel „Frage an meinen Physio“ und Wert als **Text** „2 offen“ bzw. „keine offen“ (kein Badge, kein Rot; v2-E2 B2). Die Zahl zählt Fragen im Status „offen“ **und** nicht gesendete (Wird gesendet, Wartet auf Verbindung). Screenreader „Frage an meinen Physio, 2 offen“. Ohne Backend-Zugang (Demo): Zeile entfällt bzw. ist nicht vorhanden (Plan 8.2).
- Position in der Liste nach Brief 7.11: nach „Mein Plan und meine Verletzung“.

### 7.2 Seite (Vollbild, Skizze 390 × 844)
```
 [← 48]                                         Frage an meinen Physio  (titleXL)
 Kein Chat. Dein Physio liest sie und bespricht sie mit dir.   (secondary, text2)
 ┌──────────────────────────────────────┐ card, Haarlinie, Radius 12
 │ Deine Frage                          │ Label secondary
 │ [ mehrzeiliges Feld, ≥ 92 dp        ]│ CuraTextField, wächst bis 6 Zeilen
 │ Gesendete Fragen lassen sich nicht ändern.      88 / 500 │
 │ [         Frage senden         ]     │ PrimaryButton 56
 └──────────────────────────────────────┘
 Deine Fragen                                         (heading)        16
 ┌──────────────────────────────────────┐ card, Haarlinien zwischen Zeilen
 │ Wann ist der nächste Termin für …    │ body, text1, voll
 │ [✓ besprochen] besprochen am 13. Okt.│ StatusChip, secondary
 │ ──────────────────────────────────── │
 │ Darf ich wieder joggen?              │
 │ [○ offen]    Gesendet am 9. Okt.     │
 └──────────────────────────────────────┘
```
- **Vollbild ohne Leiste** (Brief 7.10 Muster; Zurück 48 dp oben links), weil das Feld die Tastatur öffnet. Weicht von v2-E2 B7 ab (dort mit Leiste); siehe Abweichung (c).
- **Kein Chat:** keine Blasen, kein „schreibt …“, keine Antworten, kein Manny, kein Link zu Chats. Dies ist eine **Liste von Notizen an den Physio**.
- **Eingabe:** `CuraTextField` mehrzeilig (Mindesthöhe 92, Label „Deine Frage“, wächst bis 6 Zeilen, danach Scrollen im Feld, Rand wie überall, im Fokus 3 dp `text1`). Zähler „88 / 500“ rechts unter dem Feld (Länge: Zahl **500 ist Vorschlag**, O-34 des Plans entscheidet); ab 90 % zusätzlich Text „noch 40 Zeichen“ (höflich); über dem Limit „Zu lang: 12 Zeichen zu viel“ mit Symbol `info` (nicht nur Farbe) und deaktiviertem Senden.
- **„Frage senden“** (`PrimaryButton` 56, `ink`): deaktiviert bei leerem oder nur aus Leerzeichen bestehendem Text; deaktiviert bleibt der Knopf fokussierbar mit Hinweis „Schreib zuerst deine Frage“ [Vorschlag].
- **Notfall-Zeile** am Kartenrand „Bei Notfällen oder starken Beschwerden schreib nicht hier, sondern ruf deinen Physio an oder such ärztliche Hilfe.“ (`secondary`): **Vorschlag aus v2-E2 B7, nicht freigegeben** (die Freigabe vom 2026-10-14 deckt nur B4 und B5); offene Entscheidung 2.
- **Senden:** Die Frage erscheint **sofort oben** in der Liste mit `StatusChip` „Wird gesendet“ (oder „Wartet auf Verbindung“, wenn offline), das Feld leert sich, der Fokus bleibt im Feld, Ansage „Frage wird gesendet“. Der Zähler der Profil-Zeile steigt sofort. **Keine Bearbeiten- und keine Löschen-Funktion**, kein Zurückziehen.
- **Liste „Deine Fragen“:** neueste zuerst; je Eintrag Text vollständig (Umbruch statt Abschneiden), darunter Zeile aus `StatusChip` plus Datum (`secondary`); Haarlinien, **keine Karte je Eintrag**, Eintragshöhe nach Inhalt, mindestens 64.
- **Statuswörter** (Symbol und Wort, nie nur Farbe; `StatusChip`, Bestand): „Wird gesendet“ (`sync`) · „Wartet auf Verbindung“ (`pause`, Ton `waiting`: gestrichelt/neutral wie L4) · „offen“ (`clock`; gesendet, nicht besprochen; Datumszeile „Gesendet am 9. Okt.“) · „besprochen“ (`checkCircle`; Datumszeile „besprochen am 13. Okt.“). Der Physio kann „besprochen“ zurücknehmen; die Zeile springt dann auf „offen“ (Plan 6.10), ohne Hinweis.
- **Aktualisieren:** beim Öffnen und über die Schaltfläche „Aktualisieren“ (`SecondaryButton` 48, rechts neben der Überschrift „Deine Fragen“; kein Pull-to-refresh als einziger Weg). Statuswechsel „besprochen“ nach dem Aktualisieren wird höflich angesagt („Eine Frage ist besprochen“ [Vorschlag]).
- **Entwurf:** Ein nicht gesendeter Text bleibt beim Verlassen der Seite lokal erhalten, auch nach App-Neustart (Annahme aus v2-E2); nach dem Senden gelöscht; „Alles löschen“ (Teil A) löscht ihn.
- **Reihenfolge Fokus:** Zurück, Feld, Senden, Aktualisieren, Fragen von oben nach unten. Anfangsfokus: Titel.

### 7.3 Zustände (Seite und Zeilen)

| Zustand | Darstellung |
|---|---|
| **Laden** | statische Platzhalter in Zeilenform (`raised`) ≤ 300 ms, danach Ring und „Deine Fragen werden geladen“ (Live-Region, Brief 8); die Eingabe ist sofort nutzbar |
| **Liste leer** | `NoticeCard info`: „Noch keine Fragen. Schreib auf, was du deinen Physio beim nächsten Termin fragen möchtest.“ (v2-E2, B7); ohne Manny |
| **Offline** | Liste aus dem Zwischenspeicher mit `NoticeCard stale` „Nicht aktuell“ (Bestandstext); Eingabe und Senden gehen weiter (Einreihen), neue Fragen tragen „Wartet auf Verbindung“ und die Zeile „Wird gesendet, sobald du wieder online bist.“ |
| **Wartet** | `StatusChip` „Wartet auf Verbindung“ bis zum Senden; Reihenfolge der Fragen bleibt (FIFO, Plan 8.11) |
| **Gesendet** | Chip „offen“ mit „Gesendet am …“ (das Wort „Gesendet“ steht in der Datumszeile; ein Chip „Gesendet“ ist hier nicht nötig und wird nicht angezeigt) |
| **Besprochen** | Chip „besprochen“ mit Datum; der Text der Frage bleibt unverändert `text1`, nur der Chip ändert sich |
| **Fehler ohne Zwischenspeicher** | `NoticeCard error`: „Deine Fragen konnten nicht geladen werden.“ mit `SecondaryButton` „Nochmal versuchen“; die Eingabe bleibt nutzbar |
| **Senden dauerhaft abgelehnt** | die Zeile bleibt mit „Wartet auf Verbindung“ stehen, bis sie ankommt oder verworfen wird; Verwerfen löscht die Zeile ohne Meldung (Annahme; Plan 8.11 hält Fragen nicht); ein verlorener Text sollte nicht unbemerkt bleiben, siehe offene Entscheidung 3 |
| **Zu lang / leer** | Zähler als Text (siehe oben), Senden deaktiviert |
| **Nicht verbunden (Demo-Modus)** | Seite nicht erreichbar (Zeile entfällt) |
| **Zugang gelöscht** | lokale Fragen und Entwurf werden mit „Alles löschen“ entfernt, Seite nicht mehr erreichbar |

### 7.4 Grenzfälle
- **320 dp:** Zähler und Hinweiszeile untereinander (Zähler rechts bleibt rechts, Hinweis darüber); Zeile aus Chip und Datum bricht um; Überschrift „Deine Fragen“ über „Aktualisieren“ (voll breit 48).
- **200 %:** Text und Chip brechen um, „Frage senden“ am Ende des Scrollinhalts, wenn die Tastatur offen ist (Fußbereich scrollt, Brief 9); kein horizontales Scrollen.
- **Tastatur offen:** Der Eingabebereich bleibt sichtbar (Feld wird über die Tastatur gescrollt), „Frage senden“ ist erreichbar; keine festen Fußleisten.
- **Hoher Kontrast/Dunkel:** Rand 1,5 dp, Chips mit Rand; Zustand nie nur über Farbe.
- **Reduzierte Bewegung:** Einfügen der neuen Zeile ohne Animation.
- **Screenreader:** Liste als Gruppe; Eintrag „Wann ist der nächste Termin …, besprochen am 13. Oktober“; Hinweise höflich; Zähler-Live-Region nur ab 90 % und bei Überschreitung.

## 8. Texte (neu in `strings_de.dart`; ohne „!“, ohne Emoji, ohne Punkt hinter Kurztexten; Herkunft in der letzten Spalte)

| Schlüssel (Vorschlag) | Wortlaut | Herkunft |
|---|---|---|
| `dcEntryTitle` | Wie geht’s dir heute? | Brief v3 4 |
| `checkupCount` / `checkupSkip` / `checkupGo` / `checkupDone` | 6 kurze Fragen / Heute nicht / Los / Check-up erledigt | Bestand |
| `dcEntryProgress(n)` | Frage $n von 6 | Brief 7.2, v2-E2 B3 |
| `dcEntryContinue` | Weiter | wie Sheet |
| `dcSkippedSnack` | Check-up übersprungen | v2-E2 B3 (Annahme dort) |
| `dcQuestion1` bis `dcQuestion6` | siehe 3.2 | v2-E2 B3 |
| `dcNext` / `dcBack` / `dcFinish` | Weiter / Zurück / Fertig | v2-E2 B3 |
| `dcNeedAnswer` | Wähle zuerst eine Antwort | v2-E2 B3 |
| `dcQuestionAnnounce(n, text)` | Frage $n von 6. $text | v2-E2 B3 |
| `dcPainValue(n)` / `dcPainNone` | Schmerz: $n von 10 / Schmerz: noch nicht gewählt | v2-E2 B3 |
| `dcPainLow` / `dcPainHigh` | kein Schmerz / stärkster Schmerz | **Vorschlag** |
| `dcPainMinus` / `dcPainPlus` | Schmerz eins weniger / Schmerz eins mehr | **Vorschlag** (Screenreader der ±-Knöpfe) |
| `dcSwelling*`, `dcLimit*` | keine / leicht / deutlich / stark | v2-E2 B3 |
| `dcOfflineLine` | Wird gesendet, sobald du wieder online bist. | v2-E2 B3 |
| `warnTitle` / `warnBody` | Hinweis zu deinen Werten / Deine Angaben zu Schmerz oder Schwellung sind heute auffällig. Dein Physio sieht sie in deinem Verlauf. Bist du unsicher oder wird es schlimmer, sprich ihn an oder such ärztliche Hilfe. | **freigegeben** (v2-E2 B4) |
| `shortTitle` / `shortBody(n, m)` | Heute etwas kürzer / Weil dein Schmerz heute höher ist, ist dein Programm kürzer: ca. $n statt $m Min. | **freigegeben** (v2-E2 B5) |
| `shortChip` / `shortAmount(a, b)` | gekürzt / $a statt $b | v2-E2 B5 |
| `shortDetail(a, b, unit)` | Heute gekürzt: $a statt $b $unit. Dein Physio hat $b geplant. | v2-E2 B5 (Formen als Vorschlag) |
| `askTitle` / `askSubtitle` | Frage an meinen Physio / Kein Chat. Dein Physio liest sie und bespricht sie mit dir. | v2-E2 B7 |
| `askOpenCount(n)` / `askNoneOpen` | $n offen / keine offen | v2-E2 B2 |
| `askLabel` / `askCannotEdit` | Deine Frage / Gesendete Fragen lassen sich nicht ändern. | v2-E2 B7 |
| `askSend` / `askNeedText` | Frage senden / Schreib zuerst deine Frage | v2-E2 B7 / **Vorschlag** (Hinweis) |
| `askCounter(n, max)` / `askLeft(n)` / `askTooLong(n)` | $n / $max / noch $n Zeichen / Zu lang: $n Zeichen zu viel | v2-E2 B7 |
| `askListTitle` / `askRefresh` | Deine Fragen / Aktualisieren | v2-E2 B7 |
| `askSentOn(d)` / `askDiscussedOn(d)` | Gesendet am $d / besprochen am $d | v2-E2 B7 (Gesendet-Zeile **Vorschlag**) |
| `askEmpty` | Noch keine Fragen. Schreib auf, was du deinen Physio beim nächsten Termin fragen möchtest. | v2-E2 B7 |
| `askLoadError` / `askRetry` | Deine Fragen konnten nicht geladen werden. / Nochmal versuchen | v2-E2 B7 |
| `askEmergency` | Bei Notfällen oder starken Beschwerden schreib nicht hier, sondern ruf deinen Physio an oder such ärztliche Hilfe. | **Vorschlag, nicht freigegeben** |
| `askSending` / `askDiscussedAnn` | Frage wird gesendet / Eine Frage ist besprochen | v2-E2 B7 / **Vorschlag** |

Statuswörter „Wird gesendet“, „Wartet auf Verbindung“, „Gesendet“, „offen“, „besprochen“ und „Gespeichert“ stehen bereits im Bestand.

## 9. UI-Akzeptanzkriterien (UI-L5-1 ff.)

**Tages-Check-up-Karte**
- UI-L5-1: Auf Heute (A und D) steht an der in 2.1 genannten Stelle die Karte „Wie geht’s dir heute?“ mit „6 kurze Fragen“, „Heute nicht“ und „Los“; Höhe ≥ 68; sie steht über dem Eintrag zur Einheit, wenn beide da sind.
- UI-L5-2: Unter 360 dp, ab 130 % Schrift oder bei dreizeiligem Titel stehen „Los“ (voll breit, 48 dp) und darunter „Heute nicht“ (voll breit, 48 dp); Fokus- und Anzeigereihenfolge stimmen überein; nichts ist abgeschnitten.
- UI-L5-3: Nach „Heute nicht“ verschwindet die Karte, die Snackbar „Check-up übersprungen“ mit „Rückgängig“ erscheint; „Rückgängig“ bringt die Karte zurück; am nächsten Tag steht sie wieder da.
- UI-L5-4: Ist ein Entwurf offen und das Sheet geschlossen, zeigt die Karte „Frage N von 6“ und „Weiter“ statt „6 kurze Fragen“ und „Los“.
- UI-L5-5: Nach „Fertig“ zeigt die Karte „Check-up erledigt“ mit Haken und `StatusChip` „Wird gesendet“, offline „Wartet auf Verbindung“ mit der Zeile „Wird gesendet, sobald du wieder online bist.“, nach dem Senden „Gesendet“; sie ist nicht mehr änderbar und ohne „Los“ und „Heute nicht“.
- UI-L5-6: Beim Start von Heute blitzt die Karte „angeboten“ nicht auf, wenn heute schon ein Check-up gespeichert ist (Widget-Test mit Wiederherstellung).

**Sheet und Ablauf**
- UI-L5-7: Das Sheet zeigt Titel „Wie geht’s dir heute?“, „Frage N von 6“ als Text, eine `SegmentBar` mit sechs Segmenten, den Fragetext (Überschrift) und genau die Skala dieser Frage; Reihenfolge der Fragen: Wohlbefinden, Schmerz, Schwellung, Motivation, Einschränkungen, Stimmung.
- UI-L5-8: Frage 1, 4, 6 zeigen die `RatingScale` (fünf Linien-Gesichter mit Wort, Auswahl mit Rand 3 dp, Haken-Feld und „Ausgewählt: …“); Frage 3 und 5 zeigen die `StepScale` keine · leicht · deutlich · stark mit denselben vier Wörtern.
- UI-L5-9: Frage 2 zeigt den `PainSlider`: Wert als Text „Schmerz: N von 10“, Start „noch nicht gewählt“, `+`/`−` (je ≥ 48 dp), Spur mit Marken 0 bis 10, Endbeschriftungen; die Spur hat keinen Verlauf und keine Farbskala; es gibt keinen Weg, der Ziehen verlangt.
- UI-L5-10: „Weiter“ ist ohne Antwort deaktiviert (Deaktiviert-Stil, fokussierbar, Zeile „Wähle zuerst eine Antwort“ sichtbar), mit Antwort aktiv; bei Frage 6 heißt er „Fertig“; „Zurück“ fehlt bei Frage 1 und erhält bei Frage 2 bis 6 die Antworten.
- UI-L5-11: Beim Fragewechsel springt der Screenreader-Fokus auf den Fragetext, Ansage „Frage N von 6. …“; „Fertig“ ist der einzige Weg zum Senden; vorher wird nichts gesendet.
- UI-L5-12: Die Fußknöpfe sind fest, solange Höhe ≥ 640 dp und Schrift < 130 %, sonst am Ende des Scrollinhalts; bei 320 × 568 dp und 200 % Schrift sind alle Fragen vollständig bedienbar, nichts ist abgeschnitten, keine Ellipsis.
- UI-L5-13: X, Zurück-Taste und Wegziehen schließen das Sheet ohne Dialog; die Karte steht danach als „begonnen“ da; die gegebenen Antworten sind beim erneuten Öffnen sichtbar.
- UI-L5-14: „Fertig“ schließt das Sheet, zeigt Heute mit der Snackbar „Gespeichert“, Fokus auf der Zeile „Check-up erledigt“; es erscheint kein Dankesbildschirm, kein Manny, keine Auswertung und keine Konfetti-Wirkung.
- UI-L5-15: Kein Rot, kein Grün, kein Verlauf, kein Glühen, kein Ausrufezeichen, kein Emoji, kein Gewicht über 600, kein Moos (`lead`) und kein Kupfer in Karte und Sheet (unslop-Prüfung); Zustand steht immer in Wort, Symbol oder Rand.
- UI-L5-16: Hoher Kontrast: Kacheln und Gesichter nach 1; Dunkel: Kacheln Rand `control`; alle Textpaare ≥ 4,5:1, Ränder und Symbole ≥ 3:1 (Matrix).
- UI-L5-17: Reduzierte Bewegung: Fragewechsel ohne Überblendung, Segment füllt sich sofort, Zahl des Schmerzes springt.

**Fester Hinweis**
- UI-L5-18: Meldet der Server `warning_raised = true`, steht auf Heute ganz oben bei den Hinweisen eine `NoticeCard fixedHint` mit Titel „Hinweis zu deinen Werten“ und dem freigegebenen Text; er ist für hohen Schmerz, Schmerzanstieg und starke Schwellung **identisch** (Widget-Test über alle drei Auslöser).
- UI-L5-19: Der Hinweis nennt keinen Grund, keine Zahl, keinen Schwellenwert, enthält kein `lead`, kein Kupfer, keinen Manny, keinen Knopf und kein X (nicht wegklickbar); Symbol ist `info`; Rand 2 dp `text1` 70 %.
- UI-L5-20: Er erscheint erst nach erfolgreichem Senden (offline später), ohne Ton, ohne Vibration, ohne Fokusraub, mit höflicher Live-Region (einmal); er bleibt bis Tagesende stehen (auch nach Neustart) und ist am nächsten Tag weg, außer ein neuer Check-up löst ihn aus.
- UI-L5-21: Ohne `warning_raised` erscheint er nicht; die Stimmung löst nie einen Hinweis aus.

**Stimmungs-Nachricht**
- UI-L5-22: Für jeden Wert 1 bis 5 der Frage 6 sind Texte, Karten, Manny-Pose, Ton und Haptik nach der Frage identisch (Widget-Test über alle fünf Werte).
- UI-L5-23: Nach fünf sehr schlechten Tagen in Folge erscheint in der Patienten-App nichts Neues (kein Hinweis, keine Karte, keine Blase, keine geänderte Formulierung, kein Hilfsangebot).

**Kürzung**
- UI-L5-24: Bei Schmerz ≥ 6 im heutigen Check-up steht auf Heute die `NoticeCard info` „Heute etwas kürzer“ mit dem freigegebenen Text und den gekürzten Minuten, ohne Warnsymbol und ohne X; sie wirkt auch offline sofort nach „Fertig“; bei Schmerz < 6 oder ohne Check-up erscheint sie nicht.
- UI-L5-25: Gekürzte Übungen tragen in der Liste Symbol plus Wort „gekürzt“ (Chip bzw. Metatext) und den Umfang „x statt y“; die Zeile im Übungsdetail nennt die Planwerte des Physios („Dein Physio hat 3 geplant“); das Detail ändert Beschreibung und Grenzen nicht.
- UI-L5-26: Die Kürzung verändert Abhaken, Abschluss, Wochenziel und Streak nicht; die Session zeigt die gekürzten Zahlen ohne zusätzliche Meldung auf dem Übungsbildschirm.
- UI-L5-27: Liegt zusätzlich ein fester Hinweis vor, stehen beide untereinander, der feste Hinweis zuerst; die Schwelle 6 erscheint nirgends für den Patienten.
- UI-L5-28: Bei 320 dp und 200 % brechen Chip, Meta und Hinweis um, nichts ist abgeschnitten.

**Frage an meinen Physio**
- UI-L5-29: Die Profil-Zeile „Frage an meinen Physio“ (≥ 56 dp) zeigt „N offen“ bzw. „keine offen“ als Text (kein Badge); N zählt offene und nicht gesendete Fragen; Screenreader „Frage an meinen Physio, N offen“.
- UI-L5-30: Die Seite zeigt Titel, Untertitel „Kein Chat. Dein Physio liest sie und bespricht sie mit dir.“, Eingabekarte (Label „Deine Frage“, Feld ≥ 92 dp, Hinweis „Gesendete Fragen lassen sich nicht ändern.“, Zähler „N / Max“), „Frage senden“ und die Liste „Deine Fragen“; es gibt keine Blasen, keine Antworten, keinen Manny, kein Bearbeiten und kein Löschen.
- UI-L5-31: „Frage senden“ ist bei leerem oder nur aus Leerzeichen bestehendem Text und über dem Limit deaktiviert (fokussierbar, mit Hinweis); der Zähler wird über dem Limit zum Text „Zu lang: N Zeichen zu viel“ mit Symbol.
- UI-L5-32: Nach dem Senden steht die Frage sofort oben mit `StatusChip` „Wird gesendet“ (offline „Wartet auf Verbindung“); das Feld ist leer, der Fokus bleibt im Feld, die Zahl in der Profil-Zeile steigt; Ansage „Frage wird gesendet“.
- UI-L5-33: Die Liste zeigt je Frage den vollständigen Text, den `StatusChip` (Symbol plus Wort: Wird gesendet, Wartet auf Verbindung, offen, besprochen) und die Datumszeile („Gesendet am …“ bzw. „besprochen am …“); neueste zuerst; keine Karte je Eintrag.
- UI-L5-34: Setzt der Physio „besprochen“ und aktualisiert der Patient (Öffnen oder „Aktualisieren“), wechselt der Chip auf „besprochen“ mit Datum; wird das zurückgenommen, wechselt er auf „offen“.
- UI-L5-35: Leere Liste: `NoticeCard info` „Noch keine Fragen. …“; Laden: Platzhalter, dann „Deine Fragen werden geladen“; Fehler ohne Zwischenspeicher: `NoticeCard error` mit „Nochmal versuchen“, die Eingabe bleibt nutzbar; Offline: `NoticeCard stale` „Nicht aktuell“, Senden geht weiter.
- UI-L5-36: Ein nicht gesendeter Text bleibt beim Verlassen und nach Neustart erhalten und wird nach dem Senden und nach „Alles löschen“ entfernt.
- UI-L5-37: Bei 320 dp, 200 % Schrift und geöffneter Tastatur sind Feld, „Frage senden“ und die Liste bedienbar, nichts ist abgeschnitten; Hoher Kontrast und Dunkel nach 1.
- UI-L5-38: In der Seite gibt es kein `lead`, kein Kupfer, kein Rot/Grün für Status, keinen Verlauf, kein Ausrufezeichen und kein Emoji.

**Querschnitt**
- UI-L5-39: Alle Treffer ≥ 48 dp; alle Skalen sind Radiogruppen mit Fragetext als Label; Wertansagen höflich, einmal; keine Funktion verlangt Wischen, Ziehen oder Langdruck.
- UI-L5-40: Alle neuen Texte stehen in `strings_de.dart` (Satzschreibung, ohne „!“, ohne Emoji, ohne Punkt hinter Kurztexten, ohne Hype-Wörter; `texts_v3_test`); freigegebene Wortlaute sind unverändert, nicht freigegebene als Vorschlag gekennzeichnet (Konstanten).
- UI-L5-41: Goldens (nach Nutzerfreigabe): Karte Tag (angeboten, begonnen, wird gesendet, wartet, gesendet), je Frage 1 bis 6 des Sheets, fester Hinweis, „Heute etwas kürzer“ mit gekürzter Zeile und Detailzeile, Frage-Seite (leer, mit Einträgen in allen vier Status, Fehler, Offline); je in Hell/Dunkel, 320 dp, 200 %, Hoher Kontrast nach Matrix.

**Änderungen an bestehenden Kriterien:** V2-38 (aus v2-E2) „Frage N von 6“ wird für die Optik von Brief v3 durch UI-L5-7 ersetzt; UI-V3-21 und -55 bleiben, UI-V3-21 ergänzt um „Rückgängig“ nach „Heute nicht“ (UI-L5-3); V2-106, V2-108 bis V2-110 gelten mit den Ortsangaben dieser Ergänzung weiter (Reihenfolge der Hinweise, Abschnitt 2.1).

## 10. Annahmen, Abweichungen, offene Entscheidungen, nicht enthalten

**Annahmen (bis zur Klärung):**
- Der Tages-Check-up bleibt ein einmaliger Durchgang je Tag; ein Entwurf überlebt das Schließen des Sheets, aber keinen App-Neustart (3.5).
- `RatingScale` nutzt in allen drei Fragen dieselben fünf Wörter des Bestands.
- „Heute nicht“ hat „Rückgängig“ (v2-E2 Annahme); „Zurück“ erhält Antworten.
- Die Seite „Frage an meinen Physio“ ist eine Vollbild-Seite ohne Leiste.
- `warning_raised` bleibt auf dem Gerät gespeichert, damit der Hinweis bis Tagesende steht; es gibt keinen lokalen Ersatzhinweis bei Offline.
- Zähler-Limit 500 Zeichen (Plan O-34 entscheidet).

**Abweichungen von v2-E2 / Brief v3 (zur Freigabe):**
- (a) **Hinweise vor dem Eintrag:** v2-E2 B4 stellt den festen Hinweis **unter** die kleine Karte „Erledigt“; Brief v3 7.2 stellt Hinweise **über** den Eintrag. Diese Ergänzung folgt Brief v3 (Hinweis zuerst, nicht zu übersehen).
- (b) **Sheet statt Karte, X behält den Entwurf:** v2-E2 verwarf die Antworten bei X; hier bleiben sie (wie L4).
- (c) **Frage-Seite ohne Leiste** (v2-E2 B7: mit Leiste), wegen der Tastatur und des Chat-Musters aus Brief v3 7.10.
- (d) Der `PainSlider` zählt die Zahl nicht animiert hoch (3.3).
- (e) `StepScale` hebt die Wahl bei erneutem Tippen **nicht** auf (Pflichtfrage), anders als die Vierfachwahl in L4.

**Offene Entscheidungen für den Nutzer (Empfehlung zuerst):**
1. **Lage des festen Hinweises:** über dem Check-up-Eintrag in den Hinweisen (Empfehlung; Brief v3 7.2) oder unter der Karte „Check-up erledigt“ (v2-E2 B4). *Auswirkung:* Sichtbarkeit nach dem Speichern; der Hinweis steht oben, sobald Heute erscheint.
2. **Notfall-Zeile im Frage-Feld** („Bei Notfällen oder starken Beschwerden … ruf deinen Physio an oder such ärztliche Hilfe.“): aufnehmen (Empfehlung; schützt vor Fehlnutzung der Seite als Notruf) oder weglassen. *Auswirkung:* medizinisch-rechtlicher Wortlaut, braucht Freigabe (E-17).
3. **Verworfene Frage:** Wird eine Frage endgültig abgelehnt (Server), verschwindet sie ohne Meldung (Annahme) oder die Zeile bleibt mit „Wartet auf Verbindung“ stehen (hält sie, bis „Alles löschen“)? Empfehlung: halten wie die Check-up-Warteschlange (Plan 8.11), damit nichts still verloren geht; die Entscheidung liegt bei der Warteschlangen-Logik des Umsetzers, die Oberfläche folgt.
4. **Entwurf des Tages-Check-ups über App-Neustart erhalten?** Nein (Empfehlung, wenige Fragen, einmal am Tag) oder lokal speichern.
5. **Wörter und Endbeschriftungen:** „kein Schmerz / stärkster Schmerz“ am Schmerz-Regler und die Wörter der Gesichter in Frage 4 und 6 (gleiche Wörter wie Frage 1, Empfehlung) oder frageabhängige Wörter.
6. **Gekürzte Leichtere Variante:** Meta „Leichtere Variante statt <Name>“ (Vorschlag) bestätigen oder anders formulieren.
7. **Datumsform** der Fragenliste („Gesendet am 9. Okt.“, Kurzform wie „besprochen am 13. Okt.“, v2-E2) bestätigen.

**Nicht enthalten:** Darstellung der Stimmungs-Nachricht und der Kachel 2 beim Physio (Teil D, L7), Auswertung oder Verlauf der Check-ups für den Patienten (nicht vorgesehen), Chat, Antworten des Physios, Benachrichtigungen (Push ausgeschlossen), Bearbeiten und Löschen von Fragen, Mehrfach-Check-ups am Tag, KI-Kürzung (Ausschnitt 3), Änderung des Wortlauts der Einwilligung, Wortlaute außerhalb von B4/B5 ohne Freigabe, Mockups (Optik unverändert Brief v3).

**Technische Hinweise (für den Umsetzer):** Neue Dateien nach Plan 5: `lib/ui/checkup/daily_checkup_sheet.dart`, `lib/ui/components/pain_slider.dart`, `lib/ui/questions/*`; `CheckupEntryCard` um eine Variante Tag erweitern (kein Duplikat); `CuraCheckupDim` um Maße des `PainSlider` ergänzen (nur `lib/theme/`); `CuraTextField` auf Mehrzeiligkeit prüfen; Texte nur in `strings_de.dart`; keine neuen Abhängigkeiten.


---
**Freigabe durch den Nutzer (2026-12-19):** Brief E-V3-9 freigegeben. Entscheide: fester Warnzeichen-Hinweis oben bei den Hinweisen (Abweichung a bestätigt); Notfall-Zeile im Frage-Feld vorerst nicht angezeigt (Konstante bleibt, Wortlaut braucht E-17-Freigabe); dauerhaft abgelehnte Frage wird gehalten bis „Alles löschen“; Abweichungen (b) bis (e) und übrige Vorschläge wie empfohlen übernommen.

**Nachträge nach Design-Abnahme F2-L5R (2026-12-21, Nutzer bestätigt):** Segmentleiste im Check-up-Sheet in `leadText` (Moos), konsistent mit Heute und Start (UI-L5-15 entsprechend gelesen). Griffrand des Schmerzreglers `control` statt `page` (Kontrast ≥ 3:1). Chip „Leichtere Variante“ entfällt ab 150 % Schrift (Meta-Zeile nennt die Variante). Dauerhaft abgelehnte Frage: Chip „Nicht gesendet“, Zeile „Diese Frage konnte nicht gesendet werden.“ (ohne Verbindungszusage). Segment-/Fokus-Annahmen: Anfangsfokus der Fragenseite ist Zurück. Schmerzregler-Ränder und Kartenabstand 8 dp zwischen „Los“ und „Heute nicht“.
