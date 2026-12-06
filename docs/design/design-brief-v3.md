# Design-Brief v3: CuraOne in Moos, Anzeigetafel, Kartenstapel, Spielplan und Eisberg

Status: **FREIGEGEBEN (2026-11-30)** · Stand 2026-11-30 · Paket K-V4-1, Stufe 2 · Grundlage: freigegebenes Grunddesign v4 (Runden 1 bis 5, Nutzer: „Find ich gut so“) mit den Nutzerentscheidungen vom 2026-11-30 (Abschnitt 0.2), die Produktdokumente unter `docs/produkt/` und die Wortlaute in `app/lib/l10n/strings_de.dart`. Gestaltung nach unslop von Damir Sokolovsky (@heydamir), CC BY 4.0.

**Orientierung (Skizzen mit Beispieldaten; maßgeblich ist dieser Text):**
- Heute und Pfad, Struktur: `mockups/v4b-anzeigetafel-heute.png`, `v4b-kartenstapel-heute.png`, `v4b-anzeigetafel-pfad.png`, `v4b-eisberg-pfad.png`
- Farbe: `mockups/v4c-moos-hell.png`, `v4c-dunkelgruen-moos.png`, `v4c-vergleich-moos.png`
- Ergänzend zu diesem Brief: `mockups/v4d-profil-darstellung.png`, `v4d-abschluss.png`, `v4d-physio-uebersicht.png`, `v4d-eisberg-bildvorgabe.png`
- Quellen: `mockups/v4-src/` (`b2-*`, `b3-*`, `d4-*`)

Die Mockups für Heute D und den Eisberg sind in Bricolage, Fredoka und Nunito gesetzt. Für die App gilt Barlow (3.2).

---

## 0. Geltung

### 0.1 Was dieser Brief ablöst
Dieser Brief **löst `design-brief-v2.md` mit Errata und den Ergänzungen 1 und 2 als Gestaltungsvorgabe ab**: Welt, Glas, Kugeln, Mandarine, Bricolage/DM Sans, Manny-Knopf und Blur-Budget entfallen. **Verhalten, Inhalte, Abläufe, Zustände und Texte** aus v2 und den Ergänzungen bleiben gültig, soweit dieser Brief sie nicht ausdrücklich ändert. Das betrifft insbesondere:
- Code-Start, Einwilligung, Neuanmeldung, Akte, „Nicht aktuell“ und Löschen (v2-E2, Teil A)
- Tages-Check-up mit sechs Fragen, feste Hinweise und „Frage an meinen Physio“ (v2-E2, Teil B)
- Manny-Look-Wahl (v2-E1)
- Session und Check-up nach der Einheit (v2, 7.3/7.4)

Wo v2 eine Optik beschreibt (Glas, Kugel, Mandarine, Welt), gilt die Entsprechung aus Abschnitt 4 dieses Briefs.

### 0.2 Nutzerentscheidungen (2026-11-30, verbindlich)
1. Zwei Themes, **Moos hell** und **Moos dunkel**. Standard: Systemeinstellung, ohne Vorgabe hell. Umschalter im Profil.
2. Heute: **Anzeigetafel (A)** und **Kartenstapel (D)**, wählbar. Voreingestellt ist die Anzeigetafel.
3. Pfad: **Spielplan (A)** und **Eisberg (B)**, wählbar. Voreingestellt ist der Eisberg.
4. Eisberg: Eine **gemalte Illustration** wird ausprobiert; der Orchestrator organisiert die Generierung. Knoten, Route, Fahnen und Labels liegen im Code über einem austauschbaren Hintergrund. Der Code-Eisberg bleibt Rückfallebene.
5. Tageszeit lebt **nur im Himmel über dem Eisberg** weiter, flach, ohne Leuchten und ohne Sterne. Die Welt im Rest der App entfällt.
6. Ein Tag zählt fürs Wochenziel **erst nach abgeschlossenem Training** (Abschluss der Session oder „Fertig für heute“). Für den Streak bleibt T-5 (ab einer erledigten Übung). *Präzisiert durch E-V3-2 (7.1a): Das Wochenziel umfasst vier Trainings (drei Trainingstage und das Ziel-Training).*
7. Schrift: **Barlow und Barlow Condensed** (SIL OFL 1.1) für die ganze App. DM Sans und Bricolage Grotesque entfallen.
8. Textregeln von unslop: „Heute“ plus Datum statt „Heute, Jakob“, keine Ausrufezeichen, kein Punkt hinter kurzen Meldungen. Liste in Abschnitt 12.
9. Der schwebende Manny-Knopf entfällt. Manny steht auf Heute (Sprechblase), im Pfad, groß beim Abschluss und angeheftet in Chats. Ein Tipp auf Manny öffnet den Chat. Die Manny-Grafiken bleiben unverändert.
10. Physio: gleiches System, sachlicher (Moos hell/dunkel, Barlow, gleiche Bausteine, Spielelemente nur als Status). Handy zuerst, Rechner abgeleitet.

---

## 1. Nutzerziel und wichtigste Aktionen
- **Patient, täglich.** Er soll sofort sehen, was heute ansteht und wo er steht, also Streak, Wochenziel und Weg bis Return to Sport. Er trainiert geführt oder hakt ab, sagt kurz, wie es ging, und schreibt mit Manny und dem Physio. Die App fühlt sich wie ein Spiel an (Saison, Aufstieg, Belohnung), bleibt aber ruhig, klar und gut lesbar.
- **Physio, zwischen zwei Patienten am Handy, Pläne am Rechner.** Er erfasst einen Patienten in wenigen Minuten, findet Patienten, baut Übungen und legt einen neuen Patienten in 30 Sekunden an.

---

## 2. Visuelle Richtung (Kurzfassung)
- **Charakter:** sportlich, zählbar, gelassen. Die Welt ist die Anzeigetafel im Stadion und der Aufstieg auf den Eisberg, Mannys Zuhause.
- **Chrome bleibt ruhig.** Neutrale Flächen, Haarlinien und eine Leitfarbe (Moos). Farbe und Detail sitzen in wenigen Momenten: Anzeigetafel, Übungskarte, Eisberg und Abschluss.
- **Belohnung in Kupfer:** Stern fürs Wochenziel, Pokal beim Phasen-Abschluss, Flamme beim Streak. Kupfer steht nur auf dunklen Feldern oder im dunklen Thema.
- **Signaturen:**
  - Zahlen in Barlow Condensed als „Anzeige“ (Streak, Woche, Wochenziel, Zeiten)
  - die **Segmentleiste** für Fortschritt in kleinen Schritten (Übungen des Tages, Wochenziel, Phasen)
- **Bewusst vermieden:** Verläufe von Ton zu Ton, Glas und Blur, Glow, Kugeln mit Glanz, Pillen für alles, Versalien mit Sperrung, Ausrufezeichen, Begrüßungs-Überschriften, Endlosanimationen.

---

## 3. Tokens

### 3.1 Farbe: Moos hell und Moos dunkel
Alle Werte gelten als `CuraColors`-Varianten `light` und `dark`, dazu je eine Variante „Hoher Kontrast“ (3.6). Die Kontraste sind nach WCAG gerechnet.

| Rolle (Token) | Moos hell | Moos dunkel | Einsatz |
|---|---|---|---|
| `page` | `#FAFAF7` | `#12120F` | Seitengrund |
| `card` | `#FFFFFF` | `#1D1C19` | Karten, Leiste, Sheets, Dialoge (immer opak) |
| `raised` | `#EFEEE9` | `#282724` | Segmente, Eingaben, gewählte Zeile, Belohnungsfeld im Dunkel |
| `hair` | `text1` 10 % | `text1` 9 % | Haarlinien, Kartenrand |
| `text1` | `#161614` (Karte 18,1:1) | `#F2F0EA` (Karte 15,0:1) | Text, Symbole |
| `text2` | `#4B4A45` (8,9:1) | `#B4B1A8` (7,9:1) | Untertitel, Meta |
| `text3` | `#6A6862` (5,3:1 Seite, 4,8:1 Erhöht) | `#8B887F` (4,8:1) | nur Meta und Bildunterschriften |
| `control` (leere Felder, Bedienränder) | `#8A877F` (3,6:1) | `#787469` (3,7:1) | leere Kästchen, Ränder von Eingaben und Wahlkarten |
| `lead` (Fläche) | `#4B5A1C` | `#5C6E22` (E-V3-6, Korrekturrunde 3) | Anzeigetafel (hell), Übungskarte, Abschlusskarte Return to Sport, Primärfläche Eisberg-Knopf |
| `leadStrong` | `#3B4716` | – | leere Saisonfelder auf der Tafel (hell) |
| `onLead` | `#FFFFFF` (7,6:1) | `#FFFFFF` (5,7:1 auf dunklem `lead`) | Text und Symbole auf `lead` |
| `onLead2` | `#E4EBC9` (6,1:1) | `#E4EBC9` (4,6:1 auf dunklem `lead`) | Nebentext auf `lead` |
| `leadText` | `#4B5A1C` (7,6:1 Karte) | `#9DB25A` (7,3:1 Karte, 8,0:1 Seite) | Leitfarbe als Text, Symbol, Segment, Haken-Kreis, Route |
| `board` | = `lead` | `#1D1C19` | Fläche der Anzeigetafel |
| `boardNum` | `#FFFFFF` | `#9DB25A` | große Zahlen auf der Tafel |
| `boardText2` | `#E4EBC9` | `#B4B1A8` | Beschriftung auf der Tafel |
| `ink` (dunkle Füllung) | `#161614` | `#F2F0EA` | erledigte Kästchen, Primärknopf, gewählte Zeit |
| `onInk` | `#FFFFFF` | `#12120F` | Haken und Text auf `ink` |
| `reward` | `#E8955A` | `#E8955A` | Stern, Pokal, Flamme, **nur** auf `ink`-Feld (hell, 7,7:1) bzw. `raised` (dunkel, 6,3:1) oder `card` (dunkel, 7,2:1) |
| `rewardText` | `#A4521C` (5,5:1) | `#E8955A` | Kupfer auf hellen Flächen, falls nötig |
| `error` | `#B3261E` (6,5:1) | `#FF8A80` (7,5:1) | Fehlertext, Fehlerrand |
| `catPhysio` | `#2D5B87` (7,1:1) | `#8FB4DA` (7,9:1) | Termin Physio (immer mit Symbol und Label) |
| `catArzt` | `#6B4A7A` (7,3:1) | `#CFA8DD` (8,4:1) | Termin Arzt |
| `catUebung` | = `leadText` | = `leadText` | Übungsbezug |
| `catFrist` | = `error` | = `error` | Frist |
| `focus` | 3 dp `text1`, 2 dp Außenrand `card` | gleich | Fokusring |
| `scrim` | `#161614` 45 % | `#000000` 60 % | hinter Dialogen und Sheets |

**Regeln:**
- Die Leitfarbe deckt nur wenige Prozent eines Screens ab. Ausnahmen sind die Momente: Tafel im hellen Thema, Übungskarte in D, Return-to-Sport-Karte.
- Kupfer steht nie auf Weiß (2,4:1). Auf hellem Grund steht es nur auf einem `ink`-Feld. Die Streak-Flamme auf hellen Chips nutzt `leadText` (7,6:1). Das behebt den Befund aus Runde 4.
- Fortschritt und Zustände tragen immer zusätzlich Text oder Symbol, nie nur Farbe.
- Keine Verläufe auf Flächen. Einzige Ausnahme sind die Himmel des Eisbergs (3.7): Tonverläufe innerhalb eines Farbtons.

### 3.2 Typografie
- **Familien:** Barlow (400, 500, 600) und Barlow Condensed (500, 600), SIL OFL 1.1, gebündelt als statische TTF mit `OFL-Barlow.txt`.
- **Gewichte:** nur 400 bis 600, nichts über 600, keine Kursive, keine Versalien mit Sperrung, kein negativer Buchstabenabstand unter 20 sp.
- **Zahlen:** tabellarisch (`FontFeature.tabularFigures`).

| Token | Familie | Größe/Zeile (sp) | Gewicht | Einsatz |
|---|---|---|---|---|
| `boardNumber` | Condensed | 56/56 | 600 | Zahlen der Anzeigetafel, Abschluss 44/48 |
| `counter` | Condensed | 96/96 | 600 | Wiederholungszähler in der Session |
| `titleXL` | Condensed | 36/40 | 600 | Screentitel („Heute“, „Woche 5“) |
| `cardTitle` | Condensed | 40/44 | 600 | Übungsname auf der Karte (D), zwei Zeilen, dann Umbruch |
| `title` | Condensed | 24/28 | 600 | Kartentitel, Return-to-Sport-Karte, Sheet-Titel |
| `rowLabel` | Condensed | 20/24 | 600 | „Woche 4“ im Spielplan, Nummern der Übungsliste 28/28 |
| `heading` | Barlow | 17/22 | 600 | Zwischenüberschriften in Karten |
| `body` | Barlow | 16/22 | 400 | Fließtext, Sprechblase, Zeilen |
| `bodyStrong` | Barlow | 16/22 | 500 | Namen in Listen, Übungsname in Zeilen |
| `button` | Barlow | 17/22 | 600 | Knöpfe |
| `secondary` | Barlow | 14/20 | 400 | Untertitel, Meta von Zeilen |
| `meta` | Barlow | 13/16 | 400–500 | Spaltenköpfe, Leistenlabels, Chips |

**Skalierung:**
- Nichts liegt unter 13 sp. Bei Systemschrift bis 200 % wächst alles mit und bricht um, statt abzuschneiden.
- Begrenzt sind nur `boardNumber`, `counter` und `cardTitle` (bis 130 %) sowie die Leistenlabels (130 %).

### 3.3 Raster, Abstände, Radien, Größen
- **Raster:** 4 dp. Skala 4, 8, 12, 16, 20, 24, 32, 40, 48, 64. Seitenrand 16 dp.
- **Abstände:** in Gruppen 8 bis 12, zwischen Gruppen 16 bis 24, zwischen Abschnitten 24 bis 32.
- **Radien:**

| Element | Radius |
|---|---|
| Kästchen, Tag, Chip | 6 |
| Segment innen | 7 (Segmentrahmen 10, Innenabstand 4, verschachtelt) |
| Knopf, Eingabe, Zeile | 10 |
| Karte | 12 |
| Sheet oben | 20 |
| Übungskarte (D) | 28 |

  Pillenform nur für die Segmentleiste (3 dp hoch).
- **Zielgrößen:** ≥ 48 × 48 dp, Abstand ≥ 8 dp. Die Hit-Area darf größer sein als die Optik, etwa Kästchen 32 dp sichtbar, 48 dp tippbar.
- **Höhen:** Primärknopf 56 dp, Sekundärknopf 48 dp, Listenzeile 64 dp (Übung) bzw. 56 dp (Einstellungen), Spielplan-Zeile 48 dp (aktuelle Woche 72 dp, gesperrt 44 dp), Leiste 80 dp inklusive Safe Area unten.

### 3.4 Tiefe
- **Hell:** Karten mit Haarlinie, keine Schatten. Nur schwebende Elemente (Sheet, Dialog, Eisberg-Karte, Labels über dem Bild) haben `0 1px 2px #161614 8 %` bzw. `0 8px 24px #161614 10 %`.
- **Dunkel:** keine Schatten. Tiefe entsteht durch Flächenstufen (`page` → `card` → `raised`) und Haarlinien.
- **Kein `BackdropFilter`** in der ganzen App. `CuraBlur` entfällt (Konvention 2, siehe 10.4).

### 3.5 Bewegung
- **Eine Kurve** für alles: `Cubic(0.22, 1, 0.36, 1)`.
- **Dauern:** 120 ms (Druck, Umschalter), 200 ms (Menüs, Sheets erscheinen), 320 ms (Eintritt, Fortschritt füllt sich), Feier höchstens 1200 ms gesamt.
- **Druck:** Skalierung 0,98. Hover und Fokus (Web, Rechner) als Flächenwechsel (`card` → `raised`).
- **Momente:**
  - *Abhaken:* Kästchen füllt sich, Häkchen erscheint (120 ms).
  - *Segment füllt sich* (320 ms).
  - *Zahl ändert sich:* Zahl der Tafel zählt hoch, höchstens 600 ms.
  - *Abschluss:* Manny `freudig` erscheint mit Ein- und Aufblenden (8 dp, 320 ms); der Stern füllt sich einmal.
- **Keine** Federn, Hüpfer, Dauerschleifen, Parallaxe oder Blinken; der Himmel wechselt ohne Überblendung.
- **Bewegung reduzieren:** alle Momente sind Sofortwechsel (≤ 120 ms Überblendung), Zahlen springen auf den Endwert, die Feier ist statisch.

### 3.6 Hoher Kontrast
Gilt bei Systemoption Hoher Kontrast. Der App-Schalter „Transparenz reduzieren“ entfällt, weil es keine Transparenz mehr gibt.
- `text2` und `text3` werden `text1`, `control` wird `text1` 70 % (≥ 4,5:1).
- Karten bekommen 1,5 dp Rand `text1` 40 %.
- Eisberg:
  - Labels und Knoten bekommen 2 dp Rand `#161614`.
  - Es gilt **immer der Code-Eisberg** (7.6), auch wenn das Bild vorliegt (Nutzerentscheidung 2026-11-30).
  - Die Himmel sind einfarbig (obere Farbe der Phase).

### 3.7 Himmel über dem Eisberg (Tageszeit)
Die Zeitregel ist die bisherige (`world_time.dart`), feste Gerätezeit: Morgen 5–10, Mittag 10–17, Abend 17–21, Nacht 21–5 Uhr. Der Wechsel geschieht **ohne Überblendung** beim Öffnen des Pfads und an der Grenzzeit per Minuten-Timer, nie während einer Eingabe.

| Phase | Himmel oben → unten | Bildtönung (über der Illustration) | Titel / Untertitel über dem Himmel | Kontrast Titel / Untertitel (Worst Case unten) |
|---|---|---|---|---|
| Morgen | `#F7EFE6` → `#EADBC9` | `#F6D2B0`, 12 % | `#161614` / `#4B4A45` | 13,4 / 6,5 |
| Mittag | `#EEF5FA` → `#D3E5F0` | keine | `#161614` / `#4B4A45` | 14,0 / 6,9 |
| Abend | `#F1E4E0` → `#D9C3C0` | `#E8B4A8`, 14 % | `#161614` / `#4B4A45` | 10,8 / 5,3 |
| Nacht | `#0E1726` → `#263B53` | Abdunkeln um 28 % (E-V3-1) | `#F2F0EA` / `#B4BCC8` | 10,1 / 6,0 |

- Der Himmel hängt **nicht** vom Thema ab. Er ist der Moment des Pfads; Leiste und Karten folgen dem Thema.
- Ein Label über dem Himmel steht immer auf einer weißen Plakette (`card` hell, Text `text1` hell), unabhängig von Thema und Phase.
- Keine Sonne, kein Mond, keine Sterne, kein Leuchten.
- Einstellung „Himmel“ (Profil → Darstellung, nur sichtbar bei Pfad-Ansicht Eisberg): Automatisch (Standard), Morgen, Mittag, Abend, Nacht. Ein fester Himmel bleibt nach Neustart.

---

## 4. Komponenten

| Komponente | Zweck und Aufbau | Neu / ersetzt |
|---|---|---|
| `Scoreboard` | Anzeigetafel: Fläche `board`, Titelzeile (`titleXL`, Datum `secondary`), rechts Chips; darunter 3 `StatCell` mit Haarlinien `onLead` 14 % dazwischen. Untere Kante gerade, darüber ragt Manny (Heute A) | ersetzt `HeaderCard` |
| `StatCell` | Label (`meta`, `boardText2`), Zahl (`boardNumber`, `boardNum`), Einheit (Condensed 18/20, 500, `boardText2`), optional `SegmentBar` darunter. Screenreader als ein Satz: „Streak, 12 Tage“ | neu |
| `SegmentBar` (Signatur) | n Segmente, Höhe 4 bis 6 dp, Abstand 4 dp, Radius halbe Höhe. Erledigt gefüllt (`leadText`, `boardNum` auf der Tafel bzw. `onLead` auf `lead`), offen als Fläche `raised` bzw. `onLead` 30 %, „heute offen“ als Rahmen 1,5 dp. Wert immer zusätzlich als Text | ersetzt `step_progress` |
| `SeasonStrip` | 12 Wochenfelder (32 dp hoch, Radius 4) in 3 Phasen mit 12 dp Abstand, Phasenlabel darunter, am Ende ein Finalfeld mit Fahne (Rahmen 2 dp). Erledigt gefüllt, aktuell mit Rahmen 2 dp und Teilfüllung (Anteil der Woche), offen leer (`leadStrong` hell bzw. `card`+`raised` dunkel). Die Woche ist auch als Text da („Woche 5“) | neu |
| `WeekTable` (Spielplan) | Spaltenköpfe „Woche · Tag 1 · Tag 2 · Tag 3 · Ziel“ (`meta`) über den Spalten ausgerichtet; Zeilen siehe 7.5 | neu |
| `DayBox` | Kästchen 32 dp (Hit 48): *erledigt* `ink` mit Haken `onInk`; *heute* `lead` mit Start-Dreieck `onLead`, Ring 2 dp `text1` mit 2 dp Abstand; *offen* Rand 2 dp `control`; *ausgelassen* Rand 2 dp gestrichelt `control` mit Symbol ↷ `text2`; *Ziel* Stern-Symbol (`control`), erreicht `ink`-Feld mit Kupferstern (hell) bzw. `raised` mit Kupferstern (dunkel) | ersetzt `orb_node` im Spielplan |
| `MilestoneRow` | Phasen-Abschluss in der Tabelle: Pokalfeld 32 dp (erreicht wie Ziel erreicht, offen Rand `control`), Text, rechts Status | neu |
| `FinaleCard` | Return to Sport: Fläche `lead`, Symbolfeld 40 dp (`onLead` mit Fahne in `lead`), Titel `title` `onLead`, Untertitel „Dein Ziel: zurück in deinen Sport.“ `onLead2`, rechts Zahl `boardNumber` 28 mit „Woche“ | neu |
| `OutlookRow` | gesperrter Ausblick: 48 dp, Rand 1,5 dp gestrichelt `control`, Schloss, „Prävention & Gesundheitssport“; Tipp öffnet den Hinweis aus Ergänzung 3 | ersetzt `path_outlook` |
| `IcebergScene` | Eisberg-Pfad: `SkyLayer` (3.7) · `IcebergArt` (Bild oder Code-Rückfall) · `RouteLayer` (Route, Knoten, Fahnen) · `MapLabel` · Manny. Koordinaten normiert (7.6) | ersetzt `world_background`, `path_view`-Optik |
| `RouteNode` | Kreis 24 dp (Hit 48) mit Wochennummer (`meta` 13/16, 600). Erledigt `leadText` gefüllt mit weißer Zahl und Rand 2 dp weiß; aktuell 28 dp `lead` mit `onLead`, Rand 2 dp `#161614`; offen weiß mit Rand 2 dp `#6F8FA8` (3,4:1 auf Eis) und Zahl `#40566A` (7,6:1) | neu |
| `CampFlag` | Fahne an Phasen-Abschlüssen und Gipfel: Mast 2 dp, Tuch 20 × 12 dp. Erreicht `lead`, offen weiß mit Rand `#5A6E81`, Gipfel weiß mit Rand `#17222C` | neu |
| `MapLabel` | Plakette `card` hell (auch im dunklen Thema weiß), Radius 10, Innenabstand 6/10, Titel `heading` 15/20, Zeile 2 `secondary` 13/16; **Leitlinie** 1 dp `text2` zur Fahne. Abstand Label → Fahne ≤ 24 dp | ersetzt `world_label_chip` |
| `PrimaryButton` | 56 dp, Radius 10, Fläche `ink`, Text `onInk` (`button`). Variante „Start“ (Heute A): links ein Feld 40 dp in `lead` mit Start-Dreieck `onLead`, rechts optional Meta („2 Übungen offen“, `secondary`). Gedrückt 0,98. Deaktiviert: Fläche `raised`, Text `text3` und Rand `control` | ersetzt `primary_pill` |
| `SecondaryButton` | 48 dp, Radius 10, Fläche `raised`, Text `text1` | ersetzt `glass_pill`, `pill_button` |
| `TextButton` | 48 dp, ohne Fläche, Text `text2` („Heute nicht“, „Später“) | neu |
| `Segmented` | Rahmen `raised` Radius 10, Innenabstand 4; Segmente 40 dp sichtbar (Hit 48), gewählt `card` mit `0 1px 2px` (hell) bzw. `ink`/`onInk` (dunkel); Rolle Radio-Gruppe | ersetzt `time_segment` |
| `ChoiceCard` | Wahlkarte (Ansichten, Manny-Look): Rand 2 dp `control`, gewählt 3 dp `text1` plus Haken-Feld 24 dp `ink` oben rechts plus Zeile „Ausgewählt“ | ersetzt `choice_card`, `category_card` |
| `ExerciseRow` | 64 dp: Nummer (`rowLabel` 28) **oder** Bildkachel 48 dp, Name `bodyStrong`, Meta `secondary` („3 × 12 Wdh. · 6 Min · Stuhl“), rechts `DayBox` als Abhakfeld. Erledigt: Meta endet mit „erledigt“, Name `text2` | ersetzt `list_row`-Einsatz auf Heute |
| `ExerciseCard` (D) | Karte `lead`, Radius 28, Innenabstand 20; oben `SegmentBar` (Übungen des Tages, `onLead`); Zeile „Übung 2 von 3“ links, „ca. 20 Min“ rechts (`secondary`, `onLead2`); Name `cardTitle` `onLead`; Meta `body` `onLead2`; unten links `PrimaryButton` (`ink`/`onInk`); Manny rechts unten über der Kartenkante. Zwei Kartenkanten dahinter (je 6 dp versetzt, `raised`) zeigen den Stapel | neu |
| `CheckupEntry` | Karte 68 dp: „Wie geht's dir heute?“ (`heading`), „6 kurze Fragen“ (`secondary`), rechts `TextButton` „Heute nicht“ und `PrimaryButton` klein (48 dp) „Los“. Erledigt: eine Zeile „Check-up erledigt“ mit Haken | ersetzt `DailyCheckupCard`-Kopf |
| `AppointmentRow` | 56 dp: Symbol in Kategoriefarbe, Kategorie als Wort („Physio“), Titel, Uhrzeit rechts (`bodyStrong`), „Beispiel“ als Meta, solange Beispieldaten | ersetzt `date_card` |
| `MannyBubble` | Karte `card` mit Haarlinie, Radius 12, Spitze 12 dp zu Manny, `body`, höchstens 2 Sätze, Schließen-X 48 dp (wo wiederkehrend) | vorhanden, neu |
| `NoticeCard` | wie v2-E2 1.1 (Varianten `info`, `stale`, `error`, `sync`, `fixed-hint`); jetzt Radius 12, Symbolfeld 32 dp, ohne Glas; Warnkontext neutral | vorhanden, neu |
| `StepScale`, `RatingScale`, `PainSlider`, `CodeField`, `StatusChip` | Verhalten aus v2/v2-E2; Optik: Kacheln Radius 12, Rand `control`, gewählt Rand 3 dp `text1` plus Haken-Feld plus „Ausgewählt: …“; Schmerz-Regler mit ± Knöpfen 48 dp; `CodeField` Condensed 28 | vorhanden, neu |
| `BottomNav` | 80 dp, `card`, Haarlinie oben; Ziele Symbol (24) plus Label (`meta`); aktiv: Label 600 `text1`, Symbol `text1`, Balken 32 × 3 dp oben; inaktiv `text3`; Chats-Zähler als Zahl im Feld `error` mit weißer Zahl | ersetzt `floating_nav` |
| `SideNav` (Physio, ≥ 840 dp) | 240 dp, `card`, Zeilen 40 dp, aktiv `raised` mit Balken 3 dp links | neu |
| `Sheet` / `Dialog` / `Snackbar` | opak `card`, Sheet Radius 20 oben, Dialog 12, Snackbar 10 mit Aktion „Rückgängig“; Verhalten wie v2 | vorhanden, neu |
| `Avatar` | Kreis 40/48 dp `raised` mit Initialen (`bodyStrong`); Manny mit `kopf.png` | ersetzt `avatar_orb`, `chat_avatar` |

**Icons:** ein Set (Lucide-Stil, Linie 1,75 dp, 20 dp in Zeilen und Chips, 24 dp in der Leiste), Farbe der Textrolle. Keine Emojis in der Oberfläche, auch nicht in der Bewertungsskala.

**Gesichter der `RatingScale` (ersetzen die Emoji, Nutzerentscheidung 2026-11-30):** fünf gezeichnete Linien-Gesichter im Stil des Icon-Sets, als Vektor (eigene Pfade, kein Font):
- **Form:** Kreis mit Strich 1,75 dp (bei 32 dp Größe; skaliert proportional), zwei Punkt-Augen (Durchmesser 2,5 dp), Mund als eine Linie; keine Füllung, keine Farbe je Stufe.
- **Stufen:** 1 „sehr schlecht“ (Mund stark nach unten gebogen) · 2 „schlecht“ (leicht nach unten) · 3 „okay“ (gerade) · 4 „gut“ (leicht nach oben) · 5 „sehr gut“ (stark nach oben, Augen als kleine Bögen). Unterscheidung nur über die Form, nie über Farbe.
- **Größe:** Gesicht 32 dp in einer Kachel (Hit-Area ≥ 48 × 56 dp), darunter das Wort der Stufe (`meta`, `text2`), immer sichtbar; fünf Kacheln in einer Reihe mit 8 dp Abstand, unter 360 dp Breite oder über 130 % Schrift untereinander als Zeilen (Gesicht links, Wort rechts).
- **Zustände:** ungewählt Strich `text2`, Rand der Kachel 2 dp `control`; gewählt Strich `text1`, Rand 3 dp `text1`, Haken-Feld 20 dp (`ink`) oben rechts und Zeile „Ausgewählt: gut“; Fokus mit Fokusring 3 dp; gedrückt 0,98.
- **Screenreader:** Radio-Gruppe mit dem Fragetext als Gruppenlabel; je Kachel „gut, 4 von 5, nicht ausgewählt“ bzw. „ausgewählt“; Pfeiltasten wechseln, Leertaste wählt.
- **Hoher Kontrast:** Strich 2,25 dp `text1` in allen Stufen.

---

## 5. Navigation und Einstellungen

### 5.1 Patient
- **Leiste:** Pfad · Heute · Chats · Profil. Feed folgt später als fünftes Ziel.
- **Startziel:** Heute (Nutzerentscheidung 2026-11-30; bisher war es der Pfad).
- **Leiste nicht sichtbar** in Session, Abschluss, Chat-Vollbild, Onboarding und Code-Start sowie unter Sheets und Dialogen.
- **Manny-Zugänge:** Tipp auf Manny auf Heute (A und D), im Pfad (beide Ansichten) und beim Abschluss öffnet den Manny-Chat. In Chats ist Manny angeheftet. Es gibt keinen schwebenden Knopf.

### 5.2 Profil → Darstellung (`v4d-profil-darstellung.png`)
In dieser Reihenfolge:
1. **Thema:** `Segmented` System · Hell · Dunkel (Standard System).
2. **Heute-Ansicht:** zwei `ChoiceCard`, Anzeigetafel (Standard) und Kartenstapel, je mit Mini-Vorschau.
3. **Pfad-Ansicht:** zwei `ChoiceCard`, Eisberg (Standard) und Spielplan.
4. **Himmel im Eisberg:** Zeile „Himmel“ mit Wert (Automatisch, Morgen, Mittag, Abend, Nacht) und Auswahl-Sheet. Darunter der Hinweis „Automatisch folgt der Tageszeit. Du kannst auch einen festen Himmel wählen.“ Nur sichtbar bei Pfad-Ansicht Eisberg.
5. **Ton und Vibration:** zwei Schalter.

**Entfällt:** die Einstellung „Welt“ für die ganze App (wird zu „Himmel“, gilt nur im Eisberg) und „Transparenz reduzieren“.

**Speicherung:** im Darstellungsdokument (`display_settings.dart`) neue Felder `todayView` (`board` | `cards`, Standard `board`) und `pathView` (`iceberg` | `schedule`, Standard `iceberg`). `world` bleibt als Schlüssel für den Himmel (gleiche Werte); `reduceTransparency` wird beim Lesen ignoriert. Das Lesen bleibt tolerant (unbekannte Werte ergeben den Standard).

### 5.3 Physio
- **Leiste am Handy:** Patienten · Übungen · Chats · Konto.
- **Am Rechner (≥ 840 dp):** `SideNav` links mit denselben Zielen, Inhalt bis 1200 dp mittig.

---

## 6. Manny
- **Grafiken:** unverändert aus `app/assets/manny/{brille,ohne}/` (normal, freudig, traurig, kopf), Look aus dem Profil. Keine Tönung, kein Schatten, kein Rahmen um Manny.
- **Einsatz:**

| Ort | Pose | Größe (Breite) | Platz |
|---|---|---|---|
| Heute A | normal | 84 dp | links, ragt 48 dp über die Unterkante der Tafel, Sprechblase rechts daneben |
| Heute D | normal | 124 dp | rechts unten auf der Übungskarte, ragt 12 dp über die Kartenkante |
| Pfad Spielplan | normal | 52 dp | rechts in der Zeile der aktuellen Woche |
| Pfad Eisberg | normal | 54 dp | steht neben dem aktuellen Knoten, Füße auf der Kante bzw. dem Sims (7.6) |
| Abschluss | freudig | 176 dp | zentriert oben |
| Schmerz melden, schlechter Moment | traurig | 96 dp | im Sheet |
| Chats | kopf | 48 dp | Avatar, angeheftet |
| Onboarding, Code-Start | normal | 112 dp | über der Karte |
| Leerzustände | normal | 120 dp | in der `NoticeCard` |

- **Sprechblase:** höchstens 2 Sätze, pro Anlass höchstens einmal am Tag; wiederkehrende Blasen haben ein X (48 dp). Manny ist nie modal und reagiert nicht auf Stimmungswerte (C-3).
- **Screenreader:** „Manny, dein Begleiter. Öffnet den Chat.“ Die Blase wird als Text gelesen, nicht doppelt.
- **Lesbarkeit im dunklen Thema:** Bauch, Gesicht und Füße tragen die Silhouette. Manny steht dort nicht auf `lead`-Flächen, sondern auf `page`/`card` oder auf der hellen Eisberg-Szene. Ausnahme: Heute D, wo Manny auf der Moos-Karte steht (Bauch und Füße 6,6:1 bzw. deutlich unterscheidbar). Kein Glow und kein Hof als Ersatz.

---

## 7. Screens (Patient)

Für alle Screens gilt:
- **Kopfbereich:** Titel (`titleXL`) plus Untertitel; Seitenrand 16 dp.
- **Leiste:** Der letzte Inhalt ist über Leiste plus fest stehendem Knopf vollständig erreichbar (Reserve = Höhe von beiden plus 16 dp).
- **Zustände:** Laden, leer, Fehler und offline sind gestaltet (Abschnitt 8).

### 7.1 Onboarding und Code-Start
Abläufe, Schritte und Texte wie v2-E1 (Look-Wahl) und v2-E2 (Code-Start, Einwilligung, Neuanmeldung).
- **Kopf:** `SegmentBar` mit einem Segment je Schritt (erledigt `leadText`, aktuell Rahmen) plus Text „Schritt N von M“ (`meta`), Titel `titleXL`, Zurück 48 dp.
- **Look-Wahl:** zwei `ChoiceCard` nebeneinander (mit Brille, ohne Brille), Manny `normal` 120 dp je Karte; unter 360 dp oder über 130 % Schrift untereinander.
- **Code:** `CodeField` mit Label „Dein Code“ darüber, Fehlerblock `NoticeCard error`, `PrimaryButton` „Weiter“ fest unten (bis 130 % Schrift).
- **Einwilligung:** Fließtext in einer Karte, eine Handlung „Ich bin einverstanden“ (`PrimaryButton`).
- Keine Leiste.

### 7.1a Erratum E-V3-2 (2026-11-30): Wochenziel, Phasen-Abschluss und Return to Sport sind eigene Trainings
**Nutzerentscheidung:** Ziel-Training, Phasen-Abschluss und Return to Sport sind eigene Pfad-Einheiten mit eigenem Training (wie im Code: `UnitKind.weekGoal`, `phaseEnd`, `boss`).
- Eine Woche hat **vier Trainings:** Trainingstag 1, 2, 3 und das **Ziel-Training**.
- **Das Wochenziel ist geschafft, wenn alle vier erledigt sind.**
- Phasen-Abschluss (Woche 4, 8, 12) und Return to Sport (Woche 12) sind **zusätzliche Trainings** nach dem Ziel-Training. Sie zählen nicht zum Wochenziel, sondern haben eine eigene Belohnung.
- Der Text sagt immer, welches Training heute dran ist und was danach kommt. Es gibt nie eine Zählung „von 3 Trainingstagen“.
- Dieses Erratum ersetzt die abweichenden Stellen in 7.2 bis 7.8, 9, 12.3 und 15; dort ist nur der Wortlaut angepasst.

**Name der heutigen Einheit** (überall gleich): „Trainingstag N“ · „Ziel-Training“ · „Phasen-Abschluss“ · „Return to Sport“.

| Ort | Darstellung |
|---|---|
| Heute A, Untertitel der Tafel | „Mittwoch, 7. Oktober · Woche 5 · Trainingstag 3“ bzw. „… · Ziel-Training“, „… · Phasen-Abschluss“, „… · Return to Sport“ |
| Heute A, Zelle Wochenziel | Label „Wochenziel“, Zahl 2, Einheit „von 4“. `SegmentBar` mit **4 Segmenten**; das vierte trägt darunter einen Stern 12 dp (`boardText2`) als Zeichen fürs Ziel-Training, das heutige ist ein Rahmen. Nach 4 von 4 steht dort „geschafft“ mit Kupferstern auf einem `ink`-Feld (hell) bzw. `raised` (dunkel). In Wochen mit Phasen-Abschluss bleibt die Zelle bei 4 Segmenten; der Phasen-Abschluss steht im Untertitel, sobald er dran ist. |
| Heute D, Wochenziel-Zeile | „Wochenziel · 2 von 4 Trainings“ mit 4 Segmenten (viertes mit Stern). Der Übungskarte steht die Einheit als Zeile voran: „Trainingstag 3 · Übung 2 von 3“ bzw. „Ziel-Training · Übung 1 von 3“; bei Ziel-Training, Phasen-Abschluss und Return to Sport steht links davon das Symbol (Stern, Pokal, Fahne) in `onLead`. |
| Pfad A, Spielplan | Spalte „Ziel“ ist das Ziel-Training, ein normales Kästchen mit allen Zuständen: offen (Stern-Symbol, Rand `control`), heute (`lead` mit Start-Dreieck und kleinem Stern), erledigt (`ink`- bzw. `raised`-Feld mit Kupferstern). Phasen-Abschluss-Zeilen und die Karte Return to Sport haben dieselben drei Zustände (Pokal bzw. Fahne), bei „heute“ mit Start-Dreieck und dem Wort „heute“. Hinweistext beim Tipp auf „Ziel“: „Das Ziel-Training ist das vierte Training der Woche. Danach ist das Wochenziel geschafft.“ |
| Eisberg | Ein Knoten = eine Woche, erledigt nach dem Ziel-Training der Woche. **Ersetzt durch E-V3-4:** Gipfel jedes Eisbergs = Phasen-Abschluss-Training dieser Phase; Return to Sport hat einen eigenen Reiter „Ziel“. Zustände der Gipfelfahne: offen (weiß), heute (`#4B5A1C` mit 2 dp `#161614` und weißem Außenrand, Label mit „heute“), erledigt (`#4B5A1C`). Karte unten siehe E-V3-4. |
| Abschluss (7.8) | nach Trainingstag 1 bis 3: Karte „Wochenziel · 3 von 4 Trainings“, Zeile „Als Nächstes: Ziel-Training“ (bzw. „Trainingstag N“), **ohne Stern** · nach dem Ziel-Training: „Wochenziel geschafft“ mit Kupferstern, `SegmentBar` 4/4; folgt in dieser Woche ein Phasen-Abschluss, steht darunter „Als Nächstes: Phasen-Abschluss“ · nach dem Phasen-Abschluss: „Phase N geschafft“ mit Kupferpokal · nach Return to Sport: „Return to Sport geschafft“ mit Kupferpokal und Manny `freudig`. Untertitel jeweils mit dem Namen der Einheit („Ziel-Training · Woche 5“). |
| Screenreader | Tafel: „Wochenziel, 2 von 4 Trainings. Heute Trainingstag 3, danach das Ziel-Training.“ Knoten: „Woche 5, aktuell, 2 von 4 Trainings“. Lager: „Phasen-Abschluss, Training, kommt in Woche 8“ bzw. „heute“ bzw. „geschafft“. |

**Zählregel (ersetzt 0.2 Nr. 6 im Wortlaut, nicht im Sinn):** Ein Training zählt fürs Wochenziel bzw. für seine Einheit erst nach dem Abschluss (Session beendet oder „Fertig für heute“). Abgehakte Übungen ohne Abschluss ändern Zahl und Segment nicht. Für den Streak bleibt T-5.

### 7.2 Heute A · Anzeigetafel (Standard, `v4b-anzeigetafel-heute.png`, Farbe `v4c-moos-hell.png`)
Von oben:
1. **`Scoreboard`:** Titel „Heute“, Untertitel „Mittwoch, 7. Oktober · Woche 5“, rechts Chip Freeze (Würfel plus Zahl). Drei `StatCell`:
   - „Streak“ 12 „Tage“; im Zustand eingefroren zusätzlich das Wort „eingefroren“ unter der Zahl.
   - „Wochenziel“ 2 „von 4“ mit `SegmentBar` (4 Segmente, das vierte mit Stern fürs Ziel-Training; 2 gefüllt, heute als Rahmen; E-V3-2).
   - „Return to Sport“ 7 „Wochen“ (abgeleitet: Ziel-Woche minus aktuelle Woche). In Woche 12: „diese Woche“. Danach entfällt die Zelle und „Woche“ N „von 12“ steht an ihrer Stelle.
2. **Manny und Blase** über der Kante der Tafel (Abschnitt 6).
3. **Hinweise (falls vorhanden):** fester Hinweis, „Heute etwas kürzer“, „Nicht aktuell“, Sync (`NoticeCard`, Reihenfolge wie v2-E2).
4. **`CheckupEntry`** (einmal am Tag, bis ausgefüllt oder „Heute nicht“). Der Check-up selbst öffnet als Sheet mit „Frage N von 6“ (v2-E2 B3).
5. **Übungen:**
   - Kopfzeile „Übungen · ca. 20 Min“ (`bodyStrong`) mit „1 von 3“ rechts.
   - Zeitwahl `Segmented` 10 · 20 · 30 Min.
   - Liste `ExerciseRow` mit Nummer. Tipp auf die Zeile öffnet das Übungsdetail (Tauschen, Entfernen, Rückgängig wie v1/v2); Tipp auf das Kästchen hakt ab.
6. **Termine:** Abschnitt „Termine“ mit `AppointmentRow`; ohne Termine die Zeile „Heute keine Termine“ (`secondary`).
7. **Fest unten über der Leiste:** `PrimaryButton` Variante „Start“ mit „Training starten“, rechts „N Übungen offen“. Nach der letzten Übung: „Fertig für heute“; nach dem Abschluss: Zeile „Heute erledigt“ mit Haken statt Knopf.

**Wochenziel:** Die Zahl steigt erst nach dem Abschluss des Tages (0.2 Nr. 6). Bis dahin ist das heutige Segment ein Rahmen, auch wenn Übungen abgehakt sind.

**Leer:**
- Plan vorhanden, heute nichts: „Heute noch nichts geplant“, darunter `SecondaryButton` „Eigene Übung“; der Startknopf ist deaktiviert.
- Kein Plan: `NoticeCard` „Dein Physio stellt deinen Plan noch zusammen“ (v2-E2 A5) statt Übungen und Knopf.

### 7.3 Heute D · Kartenstapel (`v4b-kartenstapel-heute.png`)
Von oben:
1. Titel „Heute“, Datum, rechts Chips Streak (Flamme `leadText` auf hellem Chip, `reward` im dunklen Thema) und Freeze.
2. **Wochenziel-Zeile:** „Wochenziel · 2 von 4 Trainings“ plus `SegmentBar` (4 Segmente, das vierte mit Stern) rechts (E-V3-2).
3. **`CheckupEntry`.**
4. Hinweise (`NoticeCard`), falls vorhanden.
5. **`ExerciseCard`** mit der **nächsten offenen** Übung („Übung 2 von 3“). Die Segmentleiste zeigt Erledigtes. Der Knopf „Training starten“ startet die Session ab der nächsten offenen Übung. Tipp auf die Karte (außer Knopf und Manny) öffnet das Übungsdetail.
6. Zeitwahl als drei Felder 48 dp (gewählt `ink`/`onInk`).
7. **„Alle Übungen“** mit „1 von 3“: kompakte Liste (56 dp je Zeile) mit `DayBox` (Abhaken), Name und Dauer bzw. „erledigt“. Die aktuelle Übung ist mit einem Rahmen-Kästchen `leadText` markiert und hat den Zusatz „als Nächstes“ für den Screenreader.
8. **Termine** wie 7.2.

**Alles erledigt:** Die Karte zeigt „Heute erledigt“, Manny `freudig` und die Zeile „Wochenziel · N von 4 Trainings“ (E-V3-2); der Knopf entfällt. Leerzustände wie 7.2.

**Wischen:** Ein Wischen auf der Karte zur nächsten bzw. vorigen Übung ist erlaubt, aber **nie der einzige Weg**. Die Liste und die Schaltflächen „Vorige“ und „Nächste“ (48 dp, unter der Karte nur für Screenreader und Tastatur sichtbar) reichen aus.

### 7.4 Pfad: Kopf (beide Ansichten)
- Titel „Woche 5“, Untertitel „Phase 2 · Kreuzband“, Tag „Beispielpfad“, solange Beispiel.
- Chips Streak und Freeze; eingefroren mit Wort.
- Hinweis „ausgelassen“ und „Nicht aktuell“ wie v2-E2.

### 7.5 Pfad A · Spielplan (`v4b-anzeigetafel-pfad.png`)
1. **Tafel** (`board`) mit Kopf, `SeasonStrip` und Zeile „Return to Sport kommt in Woche 12“ (Fahne `boardNum`).
2. **`WeekTable`:** Zeilen von der vorigen Woche bis zum nächsten Phasen-Abschluss, danach Scrollen bis Woche 12.
   - Erledigte Wochen gedämpft (Wochenlabel `text2`), Status „erledigt“.
   - Aktuelle Woche: Fläche `raised`, Balken 4 dp `text1` links, Zusatz „Tag 3 heute“, Manny rechts.
   - Gesperrte Wochen: Schloss plus „gesperrt“.
   - Phasen-Abschluss als `MilestoneRow`, erreicht mit „Phase 1 geschafft · erledigt“, offen mit „Phasen-Abschluss · Kommt in Woche 8“.
3. **`FinaleCard`** Return to Sport, darunter `OutlookRow` „Prävention & Gesundheitssport“.
4. **Tipps:**
   - Kästchen der aktuellen Woche → Heute.
   - Erledigte und gesperrte Kästchen → Hinweis (`MannyBubble`-Form mit X, Texte aus v2).
   - `FinaleCard` → Hinweis Boss.
   - `OutlookRow` → Ausblick-Hinweis.
5. **Beim Öffnen** steht die aktuelle Woche im oberen Drittel der Liste.

### 7.6 Pfad B · Eisberg (Standard; `v4b-eisberg-pfad.png`, Bildvorgabe `v4d-eisberg-bildvorgabe.png`)
**Aufbau, Ebenen von hinten nach vorn:**
1. `SkyLayer`: Himmel der Tageszeit (3.7), voll flächig hinter dem Kopf.
2. `IcebergArt`, eine von zwei Formen:
   - **Bild (Standard, geliefert):** `assets/eisberg/eisberg_szene.webp`, mit Tönung der Phase (3.7). Platzierung, Meer und Route nach **Erratum E-V3-1** (unten in diesem Abschnitt).
   - **Code-Rückfall:** der Eisberg aus `v4-src/b2-eisberg-pfad.html` (Facetten in Tonstufen eines Blaus, Schnee, Wasserlinie, Unterwasserteil) als `CustomPainter`. Er gilt, wenn das Bild fehlt oder nicht lädt, und **immer bei Hoher Kontrast** (3.6).
3. `RouteLayer`:
   - erledigte Route durchgezogen 4 dp `leadText`, kommende Route gestrichelt 2,5 dp (2/7) `#3F6E93`; über dem Bild gelten die Werte aus E-V3-1
   - `RouteNode` je Woche, `CampFlag` an den Phasen-Abschlüssen, Gipfelfahne
4. `MapLabel` mit Leitlinien: „Return to Sport · Woche 12“ am Gipfel, „Phase 1 · geschafft“ und „Phasen-Abschluss · Woche 8“ an den Lagern. Der Ausblick „Prävention & Gesundheitssport“ steht als gedämpfte Plakette mit Schloss oben links im Himmel.
5. Manny an der aktuellen Woche.
6. **Karte unten** über dem Wasser: Name der Einheit („Trainingstag 3 · Woche 5“, `title`), „Wochenziel · 2 von 4 Trainings“ (E-V3-2), rechts `PrimaryButton` klein „Starten“ (Fläche `lead`, Text `onLead`). Tipp → Heute bzw. Session.

**Koordinaten:** Route und Knoten werden als **normierte Polylinie** (x, y in 0…1 der Szene) je Hintergrund hinterlegt: `routeImage` (nach Lieferung des Bildes auf dem Bild gemessen) und `routeCode` (aus dem Code-Rückfall). Dazu kommen je Lager und Gipfel ein Ankerpunkt und eine bevorzugte Label-Seite.
- **Knoten:** ~~Verteilung nach Bogenlänge~~ ersetzt durch Stationen, Abstand ≥ 32 dp und Grenze 12 Wochen (E-V3-3). Phasen-Abschlüsse liegen am Knoten der letzten Woche ihrer Phase (E-V3-3).
- **Labels:** Ein Label steht auf der freien Seite. Überlappt es einen Knoten, rückt es in 8-dp-Schritten nach oben. Liegt die Leitlinie über 24 dp, wechselt es die Seite.
- **Beim Öffnen** wird die Szene so verschoben, dass der aktuelle Knoten zwischen 40 und 60 % der Szenenhöhe steht. Die Szene scrollt nur vertikal, wenn sie höher ist als der verfügbare Raum.

**Bildvorgaben für die Generierung (Orchestrator):**
- **Ein Bild für alle Tageszeiten**, Himmel **transparent**. Die Tageszeit entsteht im Code durch Himmel und Tönung. So bleibt die Route auf allen Tageszeiten deckungsgleich. Vier Einzelbilder würden die Form des Eisbergs jeweils verändern.
- **Format:** Hochformat 2:3, **1024 × 1536 px**, PNG mit Alpha. Export für die App als WebP mit Alpha, Qualität 85, Datei `app/assets/eisberg/eisberg_szene.webp`; dazu die Quelle `docs/design/eisberg/eisberg_szene_quelle.png` und der verwendete Prompt als `docs/design/eisberg/prompt.txt`.
- **Freizuhalten:**
  - oben 22 % (Kopf, Chips, Ausblick)
  - rechts oberhalb der Mitte etwa 30 % der Breite (Labels)
  - unten 22 % ruhiges Wasser ohne Objekte (Karte und Leiste)
  - Gipfel bei etwa x 52 %, y 28 %; Wasserlinie bei etwa y 71 %; Lichtseite links mit zwei bis drei Simsen für die Route
- **Prompt (OpenAI-Bilder, Hintergrund transparent):**

> A single tall iceberg rising from a calm polar sea, seen from the side. Painted illustration in a soft, matte, slightly stylized style, like the background art of a modern animated film, gentle daylight from the left. Crisp faceted ice: a sunlit white left face and a cool light-blue shadow face on the right, a few clean facet edges, snow resting on two or three ledges of the left face that form natural steps up to one clear pointed summit. The large underwater part of the iceberg is visible below the waterline as a pale turquoise mass that fades into deep blue water; a thin line of white foam and small calm waves at the waterline, a faint reflection. Composition, portrait 2:3: the summit sits at about 52 % from the left and 28 % from the top; the waterline at about 71 % from the top; at the waterline the iceberg spans roughly 10 % to 90 % of the width. Keep the top 22 % and the area right of the summit empty, and keep the bottom 22 % calm open water without objects. Only the iceberg and the sea are painted; the sky is fully transparent. No text, no letters, no logos, no people, no animals, no penguins, no boats, no flags, no sun, no moon, no stars, no glow, no lens flare, no grain texture, no watermark.

- **Abnahme des Bildes:** Gipfel, Simse und Wasserlinie liegen innerhalb ±5 % der Vorgabe. Der Himmel ist wirklich transparent (Alpha 0). Keine Schrift, keine Tiere. Danach misst der `ui-designer` die Route (`routeImage`) auf dem gelieferten Bild ein. Das ist ein eigenes kleines Paket.

**Erratum E-V3-1 (2026-11-30): gelieferter Eisberg statt Bildvorgabe** (`mockups/v4e-eisberg-bild-hell.png` Mittag, `v4e-eisberg-bild-dunkel.png` Nacht; Quelle `mockups/v4-src/e5-eisberg-bild-*.html`)

Der Nutzer hat das Bild selbst erzeugt: `docs/design/eisberg/eisberg_szene_quelle.png`, 1024 × 1536, Himmel transparent. Es weicht von den Bildvorgaben oben ab und wird trotzdem verwendet (Nutzerwunsch). Das Layout folgt dem Bild. Die Bildvorgaben oben gelten nur noch als Herkunft.

- **Messwerte des Bildes** (Pixel und Prozent der Bildbreite/-höhe):
  - Gipfel (500, 353) = x 48,8 %, y 23,0 %
  - Wasserlinie y 845 = **55,0 %**, Breite dort x 70–955
  - Unterwasserteil als nach unten spitzes Volumen bis y 1506 (98 %)
  - kein offenes Meer neben dem Eisberg, nur das Band an der Wasserlinie
  - drei Schneesimse auf der Lichtseite bei etwa y 490, 600 und 715
- **Export:**
  - Rauschen im Himmel (Alpha ≤ 8, etwa 290 Pixel mit Alpha 1) auf 0 gesetzt
  - WebP mit Alpha, Qualität 85, `app/assets/eisberg/eisberg_szene.webp` (62 KB)
  - der Eintrag in `pubspec.yaml` folgt mit der Umsetzung
- **Platzierung** (Referenz 390 dp Breite, skaliert linear mit der Szenenbreite B):
  - Bildbreite = 1,628 × B (Faktor 0,62 je Bildpixel bei 390 dp)
  - linke Kante bei −0,256 × B; der Eisberg steht damit etwas rechts der Mitte, Gipfel bei Szene x 53,8 %
  - vertikal: Wasserlinie bei 516 dp × B/390 vom oberen Rand. Ist die Szene kürzer als 844 dp, rückt das Bild nach oben, bis der Gipfel 200 dp unter dem oberen Rand steht; danach scrollt die Szene.
  - Das Bild läuft seitlich und unten aus dem Bildschirm (beschnitten). Das Band der Wasserlinie geht dadurch über die volle Breite.
- **Meer im Code:** Fläche von der Wasserlinie (−4 dp) bis zum unteren Rand hinter dem Bild, Tonverlauf in einem Farbton `#0B4F8A` → `#062C52` (Token `sky_tokens.sea`). Der Unterwasserteil des Bildes liegt darüber und ist Teil der Szene. Die Karte „Trainingstag“ und die Leiste liegen über dem Unterwasserteil.
- **Tönung je Phase:** Morgen und Abend wie 3.7, Mittag keine. **Nacht: Abdunkeln um 28 %** (Multiplikation, `ColorFilter.mode(#B8B8BC, BlendMode.modulate)`); 45 % war zu dunkel für die Route. Das Meer wird nachts gleich abgedunkelt.
- **Route über dem Bild** (unabhängig vom Thema, weil das Eis hell bleibt):
  - erledigt: 4 dp `#4B5A1C` auf 8 dp weißer Unterlage
  - kommend: gestrichelt 2,5 dp `#40566A` (2/7) auf 6 dp weißer Unterlage mit 70 % Deckkraft
  - Knoten erledigt: 24 dp `#4B5A1C` mit weißer Zahl und Rand 2 dp weiß
  - aktuell: 28 dp `#4B5A1C`, Rand 2 dp `#161614` und außen 2 dp weiß
  - kommend: 24 dp weiß mit Rand 2 dp `#40566A` und Zahl `#40566A`
  - Kontraste: Moos auf beleuchtetem Eis 5,4 bis 7,6:1 (Tag) bzw. ≥ 3,1:1 (Nacht); Rand `#40566A` ≥ 3,3:1; Zahlen ≥ 7,6:1
  - Die Route bleibt auf der **Lichtseite**; auf der Schattenseite fiele Moos auf 1,6 bis 2,7:1.
- **`routeImage`** (Prozent der Bildbreite und -höhe; Bildschirm in dp bei 390 × 844):

| Woche | x % | y % | Bildschirm (dp) | Besonderheit |
|---|---|---|---|---|
| 1 | 26,4 | 53,1 | 67 / 501 | über der Wasserlinie |
| 2 | 38,1 | 52,9 | 142 / 499 | |
| 3 | 46,9 | 51,4 | 198 / 486 | |
| 4 | 41,0 | 47,4 | 160 / 447 | Lager Phase 1 (Fahne rechts), unteres Sims |
| 5 | 31,2 | 46,4 | 98 / 437 | unteres Sims; Manny links daneben auf dem Sims |
| 6 | 32,2 | 42,6 | 105 / 402 | |
| 7 | 39,1 | 40,4 | 148 / 380 | mittleres Sims |
| 8 | 48,8 | 39,8 | 210 / 375 | Lager Phasen-Abschluss (Fahne rechts), mittleres Sims |
| 9 | 37,1 | 36,1 | 136 / 340 | |
| 10 | 45,9 | 33,9 | 191 / 318 | oberes Sims |
| 11 | 49,8 | 31,6 | 216 / 297 | |
| 12 | 45,9 | 27,7 | 191 / 260 | |
| Gipfel | 48,8 | 23,0 | 210 / 215 | Fahne Return to Sport |

  Die Polylinie verbindet die Punkte in dieser Reihenfolge. Bei anderer Wochenzahl gelten die Stationen und Anker aus E-V3-3.
- **Labels** (bei 390 dp):
  - „Return to Sport · Woche 12“ rechts vom Gipfel, waagerechte Leitlinie
  - „Phasen-Abschluss · Woche 8“ über der Fahne von Lager 2, senkrechte Leitlinie, Abstand zu Woche 11 ≥ 6 dp
  - „Phase 1 · geschafft“ rechts von Lager 1, waagerechte Leitlinie über der Schattenseite
  - Ausblick oben links unter dem Kopf
- **Manny:** steht links neben dem aktuellen Knoten auf dem nächsten Sims (bei Woche 5 auf dem unteren Sims); ist links kein Platz, rechts.
- **Freizonen:** Kopf und Ausblick oben bis etwa 185 dp; die Karte unten liegt über dem Unterwasserteil, nicht über offenem Wasser.
- **Code-Rückfall** und `routeCode` bleiben unverändert (eigene Form, eigene Wasserlinie).

**Erratum E-V3-3 (2026-12-01): Knotenabstand, Wochenzahl und Anker im Eisberg** (ersetzt die Verteilung „nach Bogenlänge“ in 7.6 und in E-V3-1)

Die Verteilung nach Bogenlänge ist verworfen: Die Route faltet sich auf den Simsen, dadurch kommen sich Knoten zu nahe (bis 17 dp), und die Tabelle aus E-V3-1 wird nicht getroffen.

- **Messgröße „überlappen nicht“:** direkter Abstand Mittelpunkt zu Mittelpunkt zweier Knoten **≥ 32 dp** (bei 390 dp Szenenbreite; skaliert mit B/390). Das entspricht den sichtbaren Radien inklusive Rand (offen und erledigt 14 dp, aktuell 16 dp) plus mindestens 2 dp Luft. Der Gipfel zählt als Knoten mit Radius 14.
- **Hit-Areas dürfen sich überlappen.** Jeder Knoten hat 48 × 48 dp, ein Tipp gilt dem **nächstgelegenen Mittelpunkt**. Begründung: Um jeden Mittelpunkt bleibt ein 24-dp-Kreis frei von den anderen (Abstand ≥ 32 dp > 24 dp), damit ist WCAG 2.5.8 (Zielgröße, Abstand) erfüllt. Zusätzlich ist jeder Knoten über Screenreader und Tastatur einzeln in Wochenreihenfolge erreichbar, und die Karte unten bietet die heutige Einheit als großen Knopf.
- **Stationen statt Bogenlänge:** Die 12 Punkte der Tabelle aus E-V3-1 sind die **Stationen 1–12**.
  - Bei **N = 12 Wochen** liegt Woche k auf Station k, also genau die Tabellenpunkte.
  - Bei **N = 2 bis 11 Wochen** liegt Woche i (i = 1…N) auf Station `round((i − 1) × 11 / (N − 1)) + 1`. Die erste Woche liegt damit immer auf Station 1, die letzte auf Station 12.
  - Bei N = 1 liegt die Woche auf Station 12.
  - Nicht belegte Stationen werden nicht gezeichnet; die Route verbindet nur die belegten Stationen in Reihenfolge.
- **Nachgerechnet** (kleinster direkter Abstand aller Knotenpaare inklusive Gipfel, 390 dp):

| Wochen | belegte Stationen | kleinster Abstand |
|---|---|---|
| 6 | 1, 3, 5, 8, 10, 12 | 48,3 dp |
| 8 | 1, 3, 4, 6, 7, 9, 10, 12 | 42,2 dp |
| 10 | 1, 2, 3, 5, 6, 7, 8, 10, 11, 12 | 33,0 dp |
| 12 | 1–12 | 33,0 dp (Station 10 zu 11) |

  Alle Werte von 2 bis 12 Wochen liegen bei ≥ 33,0 dp.
- ~~Mehr als 12 Wochen → Spielplan~~ **ersetzt durch E-V3-4:** Die Stationsregel gilt **je Phase** (1 bis 12 Wochen je Eisberg). Damit sind auch Pläne mit mehr als 12 Wochen darstellbar.
- ~~Anker der Lager~~ **ersetzt durch E-V3-4:** Es gibt keine Lager mehr; der Phasen-Abschluss steht als Fahne auf dem Gipfel des Eisbergs seiner Phase.
- ~~Gipfel = Return to Sport~~ **ersetzt durch E-V3-4:** Return to Sport steht im eigenen Reiter „Ziel“.

**Erratum E-V3-4 (2026-12-01): ein Eisberg je Phase** (Nutzerentscheidung; `mockups/v4h-eisberg-je-phase.png`, links Phase 2 aktuell, rechts Reiter „Ziel“ mit Return to Sport heute; Quelle `mockups/v4-src/h6-eisberg-je-phase.html`)

- **Anordnung: Reiter je Phase plus Wischen.** Unter dem Kopf steht eine Reiterreihe „Phase 1 · Phase 2 · … · Ziel“ (`Segmented`-Optik, 48 dp, Fläche `card` 90 % mit Haarlinie über dem Himmel; aktiv `ink`/`onInk`). Erledigte Phasen tragen ✓, kommende ein Schloss, beide mit Wort für den Screenreader. Darunter liegt **ein Eisberg je Reiter**; zwischen den Eisbergen kann zusätzlich gewischt werden (`PageView`, synchron mit den Reitern).
  - **Begründung:** Am Handy ist immer genau ein Eisberg in voller Größe lesbar. Untereinander gestapelte Eisberge wären mehrere Bildschirmhöhen lang, die Szene je Phase wäre nicht mehr als Ganzes sichtbar, und das große Bild würde mehrfach gerendert.
  - **Barrierefreiheit:** Reiter sind eindeutige Fokusziele (Tab-Rolle, „Phase 2, aktuell, Reiter 2 von 4“). Pfeiltasten wechseln die Reiter. Wischen ist nie der einzige Weg. Bei „Bewegung reduzieren“ gibt es statt Schieben eine Überblendung ≤ 120 ms.
  - **Umsetzbarkeit:** `TabBar`-ähnliche Reihe plus `PageView`; jede Seite ist dieselbe `IcebergScene` mit Phasendaten; das Bild wird einmal dekodiert und für alle Seiten geteilt.
  - Bei mehr als 4 Phasen scrollt die Reiterreihe horizontal; die Seite selbst scrollt nie seitlich.
- **Bild:** Es gibt nur **ein Asset** (`eisberg_szene.webp`, E-V3-1). Phasen mit ungerader Nummer zeigen es wie geliefert, Phasen mit gerader Nummer **horizontal gespiegelt** (`Transform.flip`). Die Lichtseite liegt dann rechts, Stationen und Labels werden mit gespiegelt (x → B − x). Weitere Varianz entsteht durch den Himmel der Tageszeit; neue Bilder sind nicht nötig.
- **Wochen je Eisberg:** Die Stationsregel aus E-V3-3 gilt **je Phase** mit N = Wochen der Phase (1 bis 12). Die Knoten tragen die absolute Wochennummer, in Phase 2 also 5 bis 8.
  - Nachgerechnet, kleinster direkter Abstand inklusive Gipfel: 2 bis 4 Wochen 48,3 dp, 5 Wochen 42,2 dp, 6 Wochen 48,3 dp, 8 Wochen 42,2 dp, 12 Wochen 33,0 dp.
  - **Phase mit mehr als 12 Wochen:** Nur ihr Reiter zeigt statt des Eisbergs die Spielplan-Tabelle dieser Phase (7.5, ohne Tafel) mit dem Hinweis „Diese Phase hat W Wochen. Du siehst sie als Spielplan.“ Alle anderen Phasen bleiben Eisberge.
  - Der Vorschlag „ab 13 Wochen nur Spielplan“ aus E-V3-3 und der String `icebergWeeksLimit` entfallen.
- **Gipfel = Phasen-Abschluss:** Die Fahne auf dem Gipfel ist das Phasen-Abschluss-Training **dieser** Phase (Zustände offen, heute, erledigt nach E-V3-2). Das Label heißt „Phasen-Abschluss · nach Woche N“, nach Erledigung „Phase N geschafft“. **Lager auf dem Weg entfallen.**
- **Return to Sport: eigener Reiter „Ziel“.** Er zeigt:
  - Himmel und Meer
  - eine kleine Scholle (Code-Polygon wie der Code-Rückfall) mit Manny: `freudig`, wenn Return to Sport heute dran oder erledigt ist, sonst `normal`
  - die `FinaleCard` mit Kupferpokal („Return to Sport“, Untertitel „Heute · dein letztes Training im Plan“ bzw. „Nach Phase N“ bzw. „Geschafft“)
  - darunter die `OutlookRow` „Prävention & Gesundheitssport“
  - unten die Karte mit „Starten“, sobald Return to Sport die heutige Einheit ist (startbar, eigener Pokal im Abschluss nach 7.1a)

  Der Reiter „Ziel“ trägt ein Schloss, bis die letzte Phase geschafft ist; ansehen kann man ihn immer.
- **Manny und Öffnen:**
  - Beim Öffnen zeigt der Pfad den Reiter der aktuellen Phase, ist Return to Sport dran, den Reiter „Ziel“.
  - Manny steht nur im aktuellen Reiter, neben dem aktuellen Knoten auf der Lichtseite; ist dort kein Platz, auf der anderen Seite.
  - Vergangene Phasen zeigen alle Knoten erledigt und die Gipfelfahne erledigt; kommende zeigen alle Knoten offen.
- **Kopf und Karte unten:**
  - **Kopf:** Titel „Woche N“, Untertitel „Phase M · Verletzung“ (im Reiter „Ziel“: „Return to Sport · Verletzung“), Chips Streak und Freeze. Darunter die Reiter. Die Szene beginnt unter den Reitern und rückt dafür 30 dp tiefer als in E-V3-1 (Wasserlinie bei 546 dp bei 390 × 844).
  - **Karte unten im aktuellen Reiter:** Titel = Einheit („Trainingstag 3“), Zeile „Woche 5 · Wochenziel 2 von 4“, „Starten“.
  - **In vergangenen Reitern:** „Phase 1 geschafft · 4 Wochen“.
  - **In kommenden Reitern:** „Phase 3 · kommt in Woche 9“. Beide ohne Startknopf, dafür mit `TextButton` „Zur aktuellen Phase“.
- **Unverändert:** Abstandsregel und Tipp-Zuordnung (E-V3-3), Routen-Stil und Tönung (E-V3-1), Code-Rückfall (dann je Phase dieselbe Code-Form, gespiegelt bei geraden Phasen).

### 7.7 Session (Vollbild, ohne Leiste)
Abläufe wie v2 7.3 (Packliste, Übungsbildschirm, Satz/Pause, Schmerz melden, Beenden, Hintergrund und offline).
- **Kopf:** Schließen 48 dp, `SegmentBar` „Übung N von M“ (Text sichtbar), Gesamtzeit rechts (Condensed 20).
- **Übungsbild:** Karte Radius 12, Bild oder neutrale Illustration, nie leer.
- **Darunter:** Name (`title`), Kurzanleitung (`body`), Chips Material, Ort und „Satz 2 von 3“.
- **Zähler:** Fläche `raised` Radius 28, mindestens 200 × 160 dp, Zahl `counter` „7 / 12“, Tippen zählt +1; daneben `SecondaryButton` „−1“ (Label „Eine Wiederholung zurück“).
- **Zeitübungen:** gleiche Fläche mit Restzeit „0:24“ und Ansage „noch 10 Sekunden“.
- **Pause:** Fläche `raised`, Restzeit, `TextButton` „Überspringen“.
- **Unten** drei `SecondaryButton` nebeneinander (Pause, Überspringen, Schmerz melden); unter 360 dp untereinander. „Schmerz melden“ ist neutral (Warnkontext, kein `lead`).
- **Übung fertig:** Segment füllt sich (320 ms), Häkchen in der Liste; keine Konfetti.

### 7.8 Abschluss (`v4d-abschluss.png`)
- **Aufbau:** Manny `freudig` 176 dp, Titel „Geschafft“ (Condensed 44, ohne Ausrufezeichen), Untertitel „Trainingstag 3 · Woche 5“.
- **Zahlen:** drei Zahlen als `StatCell` auf `card`: Zeit, Übungen „3 von 3“, Streak.
- **Belohnung:**
  - **Wochenziel erreicht** (nach dem Ziel-Training, E-V3-2): Karte „Wochenziel geschafft“ mit Kupferstern im Belohnungsfeld (hell `ink`, dunkel `raised` mit Haarlinie), `SegmentBar` 4/4.
  - **Phase abgeschlossen:** Karte „Phase N geschafft“ mit Kupferpokal.
  - **Sonst:** Karte „Wochenziel · N von 4 Trainings“ mit „Als Nächstes: …“ (E-V3-2), ohne Stern. Return to Sport: „Return to Sport geschafft“ mit Kupferpokal.
- **Knöpfe:** `PrimaryButton` „Weiter zum Check-up“, `TextButton` „Später“ (Karte bleibt bis Tagesende auf Heute, wie v2). Schließen 48 dp.
- **Bewegung:** Ein- und Aufblenden, Zahlen zählen hoch, Stern füllt sich; bei reduzierter Bewegung statisch.

### 7.9 Check-up nach der Einheit und Tages-Check-up
Verhalten und Fragen wie v2 7.4 und v2-E2 B3 (sechs Fragen). Darstellung als Sheet (Radius 20):
- Kopf mit `SegmentBar` „Frage N von 6“, Fragetext `title`.
- Skalen als Kacheln (`StepScale`, `RatingScale`, `PainSlider`).
- „Weiter“ als `PrimaryButton`, „Zurück“ als `TextButton`.
- Abschluss: „Erledigt, danke“ als Zeile im `CheckupEntry`.

### 7.10 Chats und Manny-Chat
- **Titel** „Chats“. Manny angeheftet oben (Avatar `kopf.png`, „Manny“, „Angeheftet“ mit Nadel-Symbol und Text), darunter Kontakte mit Initialen-Avatar, Name, Rolle, eine Vorschauzeile, Zeit, Ungelesen-Zahl (Feld `error`, weiße Zahl). Beispieldaten sind als „Beispieldaten“ gekennzeichnet.
- **Vollbild-Chat** ohne Leiste:
  - eigene Blasen `lead` mit `onLead`, Radius 12 (Ecke unten rechts 4)
  - fremde Blasen `raised` mit `text1`
  - Eingabe 48 dp `raised` Radius 10, Senden-Knopf 48 dp `ink`
  - Manny-Chat privat (v2)

### 7.11 Profil
- **Kopf:** Avatar 56 dp, Name (`titleXL`), „Kreuzband · Phase 2 · Woche 5“.
- **Drei `StatCell` auf `card`:** Streak, Trainingstage, Freezes (Zahl `leadText`).
- **Liste (56 dp, Chevron):** Mein Plan und meine Verletzung · Frage an meinen Physio (Zahl offener) · Deine Daten · Manny-Look · Erinnerungen · Darstellung (5.2) · Hilfe und Datenschutz.

### 7.12 Akte, Frage an meinen Physio, Deine Daten, Dialoge
- Inhalte und Zustände wie v2-E2 (A7, B7, A11) und v1-E1 (Deine Daten).
- Optik: Karten `card`, `NoticeCard`, `StatusChip` mit Symbol und Text (`↻ Wird gesendet`, `✓ Gesendet`, `○ offen`, `✓ besprochen`).
- Löschdialog neutral: Primäraktion `ink`, Abbrechen `TextButton`.

### 7.13 Warnkontext
Triage, feste Hinweise und Fristen bleiben opak und neutral:
- `NoticeCard fixed-hint` mit Rand 2 dp `text1` 70 %, Symbol plus Text.
- Kein `lead`, kein Kupfer, kein Manny `freudig`, keine Szene im Hintergrund.
- Aktionen als `SecondaryButton`.

---

## 8. Zustände (alle Screens)

| Zustand | Darstellung |
|---|---|
| Laden | statische Platzhalter in `raised` (Form der Inhalte), höchstens 300 ms ohne Bewegung; danach Ring (Fortschrittskreis, einzige Dauerschleife) und Text „… wird geladen“ als Live-Region |
| Leer | `NoticeCard info` mit Manny `normal` 120 dp, Titel, ein Satz, höchstens eine Aktion |
| Fehler | `NoticeCard error` „… konnte nicht geladen werden“ mit `SecondaryButton` „Nochmal versuchen“; Eingaben bleiben erhalten |
| Offline | Inhalte aus dem Zwischenspeicher, oben `NoticeCard stale` „Nicht aktuell“ mit „Aktualisieren“; Einträge laufen über die Warteschlange mit `StatusChip ⏸ Wartet auf Verbindung` |
| Erfolg | `Snackbar` (opak, 6 s, ohne Punkt: „Eingetragen“, „Gespeichert“) mit „Rückgängig“, wo umkehrbar |
| Eisberg-Bild lädt nicht | Code-Rückfall ohne Meldung; Route aus `routeCode` |

---

## 9. Accessibility
- **Semantik:**
  - eine Überschrift Ebene 1 je Screen (Titel)
  - Tafel als Gruppe mit drei Sätzen („Streak, 12 Tage. Wochenziel, 2 von 4 Trainings. Heute Trainingstag 3, danach das Ziel-Training. Return to Sport in 7 Wochen.“, E-V3-2)
  - Listen als Listen; Segmente und Wahlkarten als Radio-Gruppe mit Zustand
  - Szene, Himmel, Wellen und Stapelkanten ausgeblendet (`ExcludeSemantics`)
- **Fokus:**
  - Reihenfolge = visuelle Reihenfolge
  - Fokusring 3 dp sichtbar auf allen Bedienelementen, auch auf der Moos-Fläche (Außenrand `card`)
  - Sheets und Dialoge fangen den Fokus und geben ihn an den Auslöser zurück
- **Labels:**
  - Knoten: „Woche 4, erledigt“, „Woche 5, aktuell, Trainingstag 3 heute“, „Woche 6, gesperrt“
  - Lager: „Phase 1 geschafft“, „Phasen-Abschluss, kommt in Woche 8“
  - Gipfel: „Return to Sport, Woche 12, gesperrt“
  - Kästchen: „Woche 5, Tag 2, erledigt“
  - Übungszeile: „Übung, Kniebeuge am Stuhl, 3 mal 12 Wiederholungen, 6 Minuten, erledigt“
  - Zähler: „7 von 12 Wiederholungen, tippen zum Zählen“
- **Große Schrift (bis 200 %):**
  - nichts abgeschnitten, Umbrüche statt Kürzen
  - `StatCell` stehen ab 160 % untereinander (Tafel wird höher)
  - der Knopf unten wandert ab 130 % ans Ende des Scrollinhalts
  - Spielplan-Zeilen brechen Wochenlabel und Status in zwei Zeilen
  - Labels im Eisberg wachsen bis 130 %, danach erscheint statt der Labels eine Liste der Meilensteine unter der Szene
- **Kleine Breite (320 × 568 dp):** jede Funktion erreichbar, kein horizontales Scrollen; Tafel mit drei Zellen bleibt (Zahlen 44 sp), Spielplan-Spalten 36 dp.
- **Bewegung reduzieren, Hoher Kontrast:** 3.5 und 3.6.
- **Farbe:** Zustände nie nur über Farbe (Haken, Rahmen, Start-Symbol, Schloss, gestrichelt, Wort). Prüfung in Graustufen.
- **Ton und Vibration:** abschaltbar, nie die einzige Information.

---

## 10. Technische Hinweise (Flutter)

### 10.1 Tokens (`app/lib/theme/`, Konvention 1)
- `cura_colors.dart`: Varianten `light`, `dark`, `lightHighContrast`, `darkHighContrast` mit den Rollen aus 3.1. Entfernen: Welt, Glas und Glow, `accentTop` (Verlauf), `blurEnabled`, `worldDecorEnabled`. Die Felder `floatFill` und `cardFillTop/Bottom` werden zu `card`.
- `cura_typography.dart`: Tokens aus 3.2, Familien `Barlow` und `BarlowCondensed`.
- `cura_metrics.dart` und `tokens.dart`: Raster, Radien und Höhen aus 3.3.
- `cura_motion.dart`: eine Kurve, drei Dauern, Feier.
- `contrast.dart`: Tests rechnen die Paare aus 3.1 und 3.7.
- `world_tokens.dart` wird zu `sky_tokens.dart` (vier Phasen aus 3.7, keine Mischung mehr). `world_painter.dart` entfällt; neu ist `iceberg_painter.dart` (Code-Rückfall) mit `iceberg_route.dart` (`routeCode`, `routeImage`, Anker).
- `world_time.dart` bleibt (Phasenbestimmung); die Überblendungslogik entfällt.

### 10.2 Schriften und Assets
- **Neu:** `assets/fonts/Barlow-Regular.ttf`, `-Medium.ttf`, `-SemiBold.ttf`, `BarlowCondensed-Medium.ttf`, `-SemiBold.ttf`, `OFL-Barlow.txt` (Google Fonts, OFL; eine Lizenzdatei deckt beide Familien ab).
- **Entfernen:** `BricolageGrotesque[…].ttf`, `DMSans[…].ttf` und deren OFL-Dateien.
- `font_licenses.dart` und `pubspec.yaml` anpassen.
- **Eisberg-Bild:** `assets/eisberg/eisberg_szene.webp`, als Asset eintragen, sobald geliefert. Bis dahin gilt der Code-Rückfall.
- **Keine neuen Pakete.**

### 10.3 Leistung
- Szene in einer `RepaintBoundary`, Bild einmal dekodiert (`cacheWidth` auf Bildschirmbreite × Pixeldichte).
- Route und Knoten in einem eigenen Painter. Der Himmel wird nur beim Phasenwechsel neu gezeichnet.

### 10.4 `KONVENTIONEN.md` (erledigt)
Konvention 2 ist bereits ersetzt durch „Kein `BackdropFilter` (kein Blur)“ und gilt verbindlich.

---

## 11. Migration (betroffene Dateien und Komponenten)

| Bestand | Änderung |
|---|---|
| `lib/theme/cura_colors.dart`, `cura_roles.dart`, `tokens.dart`, `cura_metrics.dart`, `cura_typography.dart`, `cura_motion.dart`, `contrast.dart`, `cura_theme.dart`, `font_licenses.dart` | neue Tokens (Abschnitt 3); `ThemeMode` aus der Einstellung Thema |
| `lib/theme/world_tokens.dart`, `world_painter.dart` | ersetzt durch `sky_tokens.dart`, `iceberg_painter.dart`, `iceberg_route.dart` |
| `lib/ui/components/world_background.dart`, `cura_blur.dart`, `glass_card.dart`, `glass_pill.dart`, `opaque_surface.dart` | entfallen bzw. werden zu `Surface`/Karte ohne Blur |
| `header_card.dart` | `PageHeader` (Titel, Untertitel, Chips) und `Scoreboard` |
| `floating_nav.dart` | `BottomNav` (opak), `SideNav` neu |
| `manny_chat_button.dart` | entfällt (0.2 Nr. 9) |
| `orb_node.dart`, `node_hint.dart`, `path_outlook.dart`, `world_label_chip.dart` | `DayBox`, `MilestoneRow`, `RouteNode`, `CampFlag`, `MapLabel`, `OutlookRow` |
| `primary_pill.dart`, `pill_button.dart` | `PrimaryButton`, `SecondaryButton`, `TextButton` |
| `time_segment.dart`, `option_chips.dart`, `choice_card.dart`, `category_card.dart`, `manny_look_picker.dart` | `Segmented`, `ChoiceCard` |
| `step_progress.dart` | `SegmentBar` |
| `avatar_orb.dart`, `chat_avatar.dart` | `Avatar` |
| `info_note.dart`, `example_notice.dart` | `NoticeCard info` |
| `cura_chip.dart`, `status_chip.dart`, `cura_dialog.dart`, `cura_snackbar.dart`, `cura_text_field.dart`, `date_card.dart`, `list_row.dart`, `switch_row.dart`, `sheet_title_bar.dart`, `dashed_action.dart`, `focus_ring.dart`, `cura_label.dart`, `cura_pressable.dart`, `header_icon_button.dart`, `mic_button.dart`, `chat_*`, `manny.dart`, `manny_bubble.dart` | neue Optik nach Abschnitt 4, Verhalten bleibt |
| `lib/ui/today/*` | Heute A und D als zwei Ansichten eines Screens (gleiche Datenquelle `today_source.dart`), Auswahl aus der Einstellung; `primary_action_row.dart` → `PrimaryButton` Start |
| `lib/ui/path/*` | Pfad A und B als zwei Ansichten (gleiche Quelle `path_source.dart`); `overlay_placement.dart` für Labels und Manny nach 7.6 |
| `lib/ui/profile/display_sheet.dart` | Darstellung nach 5.2 (Thema, Heute-Ansicht, Pfad-Ansicht, Himmel, Ton, Vibration) |
| `lib/logic/display_settings.dart` | Felder `todayView`, `pathView`; `reduceTransparency` ignorieren (5.2) |
| `lib/ui/home/home_shell.dart`, `lib/ui/routes/*` | Startziel Heute, Leiste opak, Sichtbarkeit je Route |
| `lib/ui/onboarding/*`, `lib/ui/data_sheet/*`, `lib/ui/messages/*`, `lib/ui/chat/*`, `lib/ui/start/*` | Optik nach Abschnitt 4 und 7 |
| neu bzw. noch nicht gebaut | Session, Abschluss, Check-up-Sheets, Physio-Bereich nach 7.7 bis 7.9 und 13 |
| `test/golden/goldens/*` | alle neu: je Screen hell, dunkel, Hoher Kontrast, Schrift 200 %; Eisberg je Himmelsphase; Heute A und D; Pfad A und B |
| `test/theme`, `test/static`, `test/components` | Kontrast-, Token- und Static-Tests auf v3 (u. a. kein `BackdropFilter`, keine Gewichte > 600, keine Verläufe außerhalb `sky_tokens`) |

---

## 12. Texte (`app/lib/l10n/strings_de.dart`)

### 12.1 Ändern

| Schlüssel | Bisher | Neu | Grund |
|---|---|---|---|
| `todayTitle(name)` | „Heute, $name“ | „Heute“ (ohne Parameter); das Datum steht im Untertitel | keine Begrüßungs-Überschrift |
| `opensToday` | „Öffnet Heute.“ | „Öffnet heute“ | kein Punkt, Kleinschreibung im Satz |
| `dataSaved` | „Gespeichert.“ | „Gespeichert“ | kurze Meldung |
| `loggedSnackbar` | „Eingetragen.“ | „Eingetragen“ | kurze Meldung |
| `removedSnackbar` | „Entfernt.“ | „Entfernt“ | kurze Meldung |
| `dataDeleted` | „Alle Daten sind gelöscht.“ | „Alle Daten sind gelöscht“ | kurze Meldung |
| `newDaySnackbar` | „Neuer Tag, neues Programm.“ | „Neuer Tag, neues Programm“ | kurze Meldung |
| `noAppointments` | „Heute keine Termine.“ | „Heute keine Termine“ | kurze Meldung |
| `emptyExercises` | „Heute noch nichts geplant.“ | „Heute noch nichts geplant“ | kurze Meldung |
| `pathLoadError` | „Dein Pfad konnte nicht geladen werden.“ | „Dein Pfad konnte nicht geladen werden“ | kurze Meldung |
| `lookSheetHint` | „Gilt für die ganze App.“ | „Gilt für die ganze App“ | kurzer Hinweis |
| `displaySoundHint` | „Wirkt, sobald es Töne gibt.“ | „Wirkt, sobald es Töne gibt“ | kurzer Hinweis |
| `exampleMamaLine2` | „Schön, dass du dranbleibst!“ | „Schön, dass du dranbleibst“ | kein Ausrufezeichen |
| `displayWorldLabel` | „Welt“ | „Himmel“ | 0.2 Nr. 5 |
| `displayWorldHint` | „Automatisch folgt der Tageszeit. Du kannst auch eine feste Welt wählen.“ | „Automatisch folgt der Tageszeit. Du kannst auch einen festen Himmel wählen.“ | 0.2 Nr. 5 |
| Hinweis zum Thema (Z. 644) | „Die Flächen folgen dem System oder deiner Wahl, unabhängig von der Welt.“ | „Folgt deinem Gerät oder deiner Wahl“ | Welt entfällt |
| Check-up-Einstieg (Bestand „5 kurze Fragen“, v2-E2 „6 schnelle Fragen“) | – | „6 kurze Fragen“ | Anzahl laut v2-E2 |

**Bleiben** (mehrsätzig oder Screenreader- bzw. Abkürzungspunkte):
- `hintDone`, `dataSavedRecomputed`
- alle `…Label`-Texte für den Screenreader (Punkt als Pause)
- „Wdh.“ und „Sek.“
- Sprechblasen und Chatnachrichten (Fließtext, behalten Satzzeichen außer „!“)

### 12.2 Entfernen
- `displayReduceTransparency` und der zugehörige Hinweis.
- Texte des Manny-Knopfs, falls vorhanden.

### 12.3 Neu

| Schlüssel (Vorschlag) | Text |
|---|---|
| `displayThemeSection` | „Thema“ |
| `displayTodayView` / `todayViewBoard` / `todayViewCards` | „Heute-Ansicht“ / „Anzeigetafel“ / „Kartenstapel“ |
| `displayPathView` / `pathViewIceberg` / `pathViewSchedule` | „Pfad-Ansicht“ / „Eisberg“ / „Spielplan“ |
| `displaySkySection` | „Himmel im Eisberg“ |
| `displaySoundVibration` | „Ton und Vibration“ |
| `selected` | „Ausgewählt“ |
| `statStreak` / `unitDays` | „Streak“ / „Tage“ |
| `statWeekGoal` / `ofN(n)` | „Wochenziel“ / „von $n“ |
| `statRts` / `unitWeeks` / `rtsThisWeek` | „Return to Sport“ / „Wochen“ / „diese Woche“ |
| `boardLabel(streak, done, total, unit, next, weeks)` | „Streak, $streak Tage. Wochenziel, $done von $total Trainings. Heute $unit, danach $next. Return to Sport in $weeks Wochen.“ (E-V3-2) |
| `unitTrainingDay(n)` (vorhanden) / `unitGoalTraining` / `unitPhaseEnd` (vorhanden) / `unitBoss` (vorhanden) | „Trainingstag $n“ / „Ziel-Training“ / „Phasen-Abschluss“ / „Return to Sport“ (E-V3-2) |
| `weekGoalCount(done, total)` | „Wochenziel · $done von $total Trainings“ (E-V3-2) |
| `unitsWord` | „Trainings“ (Einheit in der Tafelzelle, „von 4“ darüber) |
| `nextUnit(unit)` | „Als Nächstes: $unit“ (E-V3-2) |
| `goalTrainingHint` | „Das Ziel-Training ist das vierte Training der Woche. Danach ist das Wochenziel geschafft.“ (E-V3-2) |
| `bossDone` | „Return to Sport geschafft“ (E-V3-2) |
| `icebergPhaseTab(n)` / `icebergGoalTab` | „Phase $n“ / „Ziel“ (E-V3-4) |
| `phaseTabLabel(n, status, i, total)` | „Phase $n, $status, Reiter $i von $total“; Status: „geschafft“, „aktuell“, „gesperrt“ (E-V3-4) |
| `phaseEndAfterWeek(n)` | „nach Woche $n“ (E-V3-4) |
| `toCurrentPhase` | „Zur aktuellen Phase“ (E-V3-4) |
| `phaseDoneWeeks(n, w)` | „Phase $n geschafft · $w Wochen“ (E-V3-4) |
| `phaseComesInWeek(n, w)` | „Phase $n · kommt in Woche $w“ (E-V3-4) |
| `rtsLastTraining` | „Heute · dein letztes Training im Plan“ (E-V3-4) |
| `allPhasesDone(n)` | „Alle $n Phasen geschafft“ (E-V3-4) |
| `phaseTooLongHint(w)` | „Diese Phase hat $w Wochen. Du siehst sie als Spielplan.“ (E-V3-4) |
| `nodeWeekProgress(week, done, total)` | „Woche $week, aktuell, $done von $total Trainings“ (E-V3-2) |
| `checkupCount` | „6 kurze Fragen“ |
| `checkupSkip` / `checkupGo` / `checkupDone` | „Heute nicht“ / „Los“ / „Check-up erledigt“ |
| `openExercises(n)` | „$n Übungen offen“ / „1 Übung offen“ |
| `finishedToday` | „Fertig für heute“ |
| `allExercises` | „Alle Übungen“ |
| `exerciseOfN(i, n)` | „Übung $i von $n“ |
| `nextUp` | „als Nächstes“ |
| `prevExercise` / `nextExercise` | „Vorige“ / „Nächste“ |
| `tableWeek` / `tableDay(n)` / `tableGoal` | „Woche“ / „Tag $n“ / „Ziel“ |
| `dayToday(n)` | „Tag $n heute“ |
| `phaseDone(n)` | „Phase $n geschafft“ |
| `nodeLabel(week, status)` | „Woche $week, $status“ |
| `start` | „Starten“ |
| `doneTitle` | „Geschafft“ |
| `weekGoalDone` | „Wochenziel geschafft“ |
| `weekGoalLeft(n)` | entfällt (E-V3-2), ersetzt durch `weekGoalCount` und `nextUnit` |
| `toCheckup` / `later` | „Weiter zum Check-up“ / „Später“ |
| `repUndo` | „Eine Wiederholung zurück“ |
| `rating1` … `rating5` | „sehr schlecht“ · „schlecht“ · „okay“ · „gut“ · „sehr gut“ (Wörter unter den Gesichtern und Screenreader; ersetzen Emoji, die es in `strings_de.dart` bisher nicht gibt) |
| `ratingLabel(word, i, selected)` | „$word, $i von 5, ausgewählt“ bzw. „… nicht ausgewählt“ |
| `selectedValue(word)` | „Ausgewählt: $word“ |
| `pinned` | „Angeheftet“ (vorhanden: `chatsPinned`) |

---

## 13. Physio-Bereich (`v4d-physio-uebersicht.png`)
- **Gleiches System, sachlicher:** Moos hell/dunkel, Barlow, gleiche Bausteine. Spielelemente nur als Status: Streak als Zahl mit Wort („Streak 12 Tage“), kein Stern, kein Pokal, kein Manny außer im Chat, keine Tafel und keine Szene. Titel `titleXL`, Untertitel `secondary`.
- **Patientenliste:**
  - Titel „Patienten“, `Segmented` „Meine Patienten · Praxis“, Suchfeld 48 dp.
  - Zeilen 64 dp: Avatar, Name, „Verletzung · Phase“, letzter Termin, Warnmarker (Rand 2 dp `text1`, Fahnen-Symbol, Text „Warnzeichen: …“).
  - `PrimaryButton` „Neuer Patient“ fest unten (Handy) bzw. oben rechts (Rechner).
- **Patientenübersicht:**
  - Kopf mit Zurück, Name, „Verletzung · Woche · Phase“, „Letzter Termin vor N Tagen“, Link „Historie“.
  - Kacheln 2–8 aus PB-3 als Karten (Titel `secondary` 500, Kernwert Condensed 26, Zeile `secondary`, Chevron 48 dp): am Handy eine Spalte, am Rechner drei Spalten ohne Scrollen bei 1280 × 800.
  - Warnzeichen zuerst und neutral. Schmerz-Trend als kleine Säulen (`control`, heute `lead`) mit Werten als Text.
  - Tipp öffnet Detail (Sheet am Handy, Seitenpanel 400 dp am Rechner).
- **Neuer Patient:** ein Screen mit Vorname und Verletzung bzw. Vorlage, „Anlegen“; danach QR-Code (≥ 200 dp, Schwarz auf Weiß, Ruhezone ≥ 4 Module), Link, „Teilen“, „Fertig“ (v2 7.11).
- **Plan-Editor:**
  - Phasen als Abschnitte (Titel, geplante Wochen); darin die Übungen als Zeilen mit Ziehgriff (48 dp) **und** Knöpfen „Nach oben“/„Nach unten“ (ohne Gesten bedienbar), „Übung hinzufügen“ (`SecondaryButton`), Freigabe ab Phase oder Datum (PB-6) als Zeile mit Wert.
  - Am Rechner zwei Spalten (Plan links, Übungskatalog rechts).
  - Änderungen werden ausdrücklich gespeichert (`PrimaryButton` „Speichern“); ungespeicherte Änderungen fragen beim Verlassen (Dialog).
- **Übungs-Baukasten:** Formular wie v2 7.10 (Pflicht Name und Beschreibung zuerst, Abschnitte, „Damit anfangen“ mit Erklärtext, Bilder, Zuweisung mit Phase). Am Rechner zweispaltig mit Vorschau der Patientenansicht (`ExerciseRow` und `ExerciseCard`).
- **Rechner:** `SideNav` 240 dp, Hover als Flächenwechsel, nichts nur per Hover erreichbar.

---

## 14. Unslop-Vorgaben je Durchgang
1. **Abstände:**
   - 4-dp-Raster (3.3); gleiche Dinge, gleiche Maße.
   - Zeilenhöhen 64/56/48/44, Seitenrand 16.
   - Innen 8–12, zwischen Gruppen 16–24, zwischen Abschnitten 24–32.
   - Spalten der Tabelle über den Köpfen ausgerichtet; Zahlen rechtsbündig in einer Spalte.
2. **Farbe:**
   - eine neutrale Rampe je Thema, drei Textrollen, eine Leitfarbe (Moos), eine Nebenfarbe (Kupfer) nur für Belohnung
   - Kategorien nur mit Symbol und Wort
   - keine Verläufe außer den Himmeln (Tonverlauf in einem Farbton), kein Glow, keine farbigen Schatten
3. **Icons:** ein Linien-Set, 1,75 dp, 20/24 dp, Farbe der Textrolle; keine Emojis, auch die Bewertungsskala nutzt gezeichnete Linien-Gesichter (Abschnitt 4).
4. **Texte:** Abschnitt 12; Titel benennen den Ort („Heute“, „Woche 5“), keine Begrüßung als Überschrift, kein „!“, keine Hype-Wörter; Beispieldaten gekennzeichnet.
5. **Typografie:** Barlow und Barlow Condensed, Gewichte 400–600, Hierarchie über Größe und Farbe, tabellarische Ziffern, Satzschreibung, keine Kursive.
6. **Layout:**
   - Heute A: Tafel oben, Inhalt darunter, Knopf fest unten.
   - Heute D: Karte als Mitte.
   - Pfad A: Tafel plus Tabelle.
   - Pfad B: Szene mit Karte unten.
   - Erster Bildschirm ohne leeres Band.
7. **Details:**
   - Radien verschachtelt (Segment 10 → 7 bei 4 Abstand; Karte D 28 → Knopf 10 innen bei 20 Abstand ist bewusst kleiner, nicht kleiner als 4)
   - Knöpfe teilen den Radius 10
   - Zähler und Meta als ruhiger Text
   - Fokusring sichtbar
   - Signaturen nur dort, wo vorgesehen: Condensed-Zahlen und Segmentleiste
8. **Visuals:**
   - Momente sind Anzeigetafel, Übungskarte, Eisberg (Bild oder Code) und Abschluss mit Manny
   - keine Zier-Objekte, keine Blobs
   - Bild nur im Eisberg, ohne Text, Ränder im Himmel verlaufen in Transparenz
9. **Motion:** eine Kurve, drei Dauern, keine Schleifen, kein Hüpfen; reduzierte Bewegung vollständig.

---

## 15. UI-Akzeptanzkriterien

**Tokens, Farbe, Schrift**
- UI-V3-1: Farben, Abstände, Radien, Schriftgrößen und Dauern kommen aus `lib/theme/`; außerhalb gibt es kein `Color(0x…)` und keine feste Schriftgröße (Code-Suche).
- UI-V3-2: Die Themes Moos hell und Moos dunkel enthalten die Werte aus 3.1; ein Test rechnet alle Paare der Tabelle und schlägt unter 4,5:1 (Text) bzw. 3:1 (Bedienränder, leere Felder, Symbole) fehl.
- UI-V3-3: Ohne Einstellung folgt das Thema dem System; ohne Systemvorgabe ist es hell. Profil → Darstellung → Thema (System/Hell/Dunkel) wirkt sofort und bleibt nach Neustart.
- UI-V3-4: In der App gibt es keinen `BackdropFilter` und keine Transparenzflächen außer Scrim und den Himmeln (Code-Suche, Test).
- UI-V3-5: Es gibt keinen Farbverlauf außerhalb von `sky_tokens.dart` und der Eisberg-Illustration bzw. ihrem Code-Rückfall (Code-Suche nach `LinearGradient`/`RadialGradient`).
- UI-V3-6: Kupfer (`reward`) erscheint nur als Stern, Pokal oder Flamme auf `ink`-, `raised`- oder dunklen `card`-Feldern, nie auf Weiß; die Streak-Flamme auf hellen Chips ist `leadText` (Screenshot-Prüfung in beiden Themes).
- UI-V3-7: Leere Kästchen, Wahlkarten-Ränder und Eingaberänder erreichen ≥ 3:1 gegen ihren Grund (Test).
- UI-V3-8: Alle Texte sind in Barlow oder Barlow Condensed gesetzt; DM Sans und Bricolage sind aus `pubspec.yaml` und `assets/fonts` entfernt; `OFL-Barlow.txt` liegt bei und erscheint in den Lizenzen.
- UI-V3-9: Kein Text hat ein Gewicht über 600 oder unter 400, keine Kursive, keine Versalien mit Buchstabenabstand, kein Text unter 13 sp (Code-Suche, Test).
- UI-V3-10: Zahlen nutzen tabellarische Ziffern; derselbe Wert hat auf allen Screens dasselbe Format („12 Tage“, „3 × 12 Wdh.“).

**Navigation und Einstellungen**
- UI-V3-11: Die Leiste zeigt Pfad, Heute, Chats, Profil mit Symbol und Label, ist opak (`card`), aktiv mit Balken oben und Label 600; sie ist auf Session, Abschluss, Chat-Vollbild, Onboarding, Code-Start und unter Sheets/Dialogen nicht sichtbar bzw. nicht fokussierbar.
- UI-V3-12: Nach dem Start öffnet sich Heute.
- UI-V3-13: Es gibt keinen schwebenden Manny-Knopf; Tipp auf Manny auf Heute A, Heute D, Pfad A, Pfad B und Abschluss öffnet den Manny-Chat; in Chats ist Manny der oberste, angeheftete Eintrag.
- UI-V3-14: Profil → Darstellung zeigt Thema, Heute-Ansicht (Anzeigetafel, Kartenstapel), Pfad-Ansicht (Eisberg, Spielplan), Himmel (nur bei Eisberg), Ton und Vibration; „Welt“ als App-weite Einstellung und „Transparenz reduzieren“ gibt es nicht mehr.
- UI-V3-15: Ohne gespeicherte Wahl zeigt Heute die Anzeigetafel und der Pfad den Eisberg; eine Wahl wirkt sofort und bleibt nach Neustart; ein vorhandenes Dokument mit `reduceTransparency` wird ohne Fehler gelesen.
- UI-V3-16: Gewählte Wahlkarten sind durch Rand 3 dp, Haken-Feld und das Wort „Ausgewählt“ erkennbar; Screenreader liest „Anzeigetafel, ausgewählt, 1 von 2“.

**Heute A**
- UI-V3-17: Heute A zeigt oben die Tafel mit Titel „Heute“, Untertitel „<Wochentag>, <Datum> · Woche N · <Name der Einheit>“, Freeze-Chip und den drei Zellen Streak, Wochenziel („N von 4“, Segmentleiste mit 4 Segmenten, das vierte mit Stern; E-V3-2), Return to Sport; der Name des Patienten steht nicht im Titel.
- UI-V3-18: Die Zelle Return to Sport zeigt die Wochen bis Woche 12, in Woche 12 „diese Woche“; nach Woche 12 steht dort „Woche N von 12“.
- UI-V3-19: Im Zustand eingefroren steht unter der Streak-Zahl zusätzlich das Wort „eingefroren“.
- UI-V3-20: Manny steht über der Unterkante der Tafel mit Sprechblase (≤ 2 Sätze, X 48 dp bei wiederkehrenden Blasen).
- UI-V3-21: Der Check-up-Einstieg zeigt „Wie geht's dir heute?“, „6 kurze Fragen“, „Heute nicht“ und „Los“; nach dem Ausfüllen „Check-up erledigt“ mit Haken; nach „Heute nicht“ erscheint er erst am nächsten Tag wieder.
- UI-V3-22: Die Übungsliste zeigt Nummer, Name, Umfang, Dauer, Material und ein Kästchen (Hit 48 dp); erledigte Übungen haben ein gefülltes Kästchen mit Haken und „erledigt“ in der Meta-Zeile; „N von M“ steht über der Liste.
- UI-V3-23: Der Knopf „Training starten“ steht fest über der Leiste mit „N Übungen offen“; nach der letzten Übung heißt er „Fertig für heute“; nach Abschluss ersetzt ihn „Heute erledigt“.
- UI-V3-24: Termine stehen im Abschnitt „Termine“ unter den Übungen mit Symbol, Kategorie als Wort, Titel und Uhrzeit; ohne Termine steht „Heute keine Termine“.

**Heute D**
- UI-V3-25: Heute D zeigt „Heute“, Datum, Streak- und Freeze-Chip, die Zeile „Wochenziel · N von 4 Trainings“ mit Segmentleiste (4 Segmente, das vierte mit Stern) und den Check-up-Einstieg; der Übungskarte steht der Name der Einheit voran („Ziel-Training · Übung 1 von 3“; E-V3-2).
- UI-V3-26: Die Übungskarte (Moos, Radius 28) zeigt die nächste offene Übung mit „Übung i von n“, „ca. N Min“, Name, Umfang, Segmentleiste der erledigten Übungen, Manny und „Training starten“; Text auf der Karte erreicht ≥ 4,5:1.
- UI-V3-27: Unter der Karte stehen Zeitwahl und „Alle Übungen“ mit allen Übungen des Tages, abhakbar; die nächste Übung ist markiert und für den Screenreader als „als Nächstes“ gekennzeichnet.
- UI-V3-28: Ein Wechsel der Übung auf der Karte ist ohne Wischen möglich (Liste, „Vorige“/„Nächste“ per Tastatur und Screenreader).
- UI-V3-29: Sind alle Übungen erledigt, zeigt die Karte „Heute erledigt“ mit Manny `freudig`; der Startknopf entfällt.

**Wochenziel und Streak**
- UI-V3-30: Das Wochenziel zählt 4 Trainings (Trainingstag 1–3 und Ziel-Training) und steigt erst nach Abschluss des jeweiligen Trainings (Session beendet oder „Fertig für heute“); mit abgehakten Übungen, aber ohne Abschluss, bleibt das heutige Segment ein Rahmen und die Zahl unverändert; Phasen-Abschluss und Return to Sport zählen nicht zum Wochenziel, sondern sind eigene Trainings (Widget-Test; E-V3-2).
- UI-V3-31: Der Streak zählt den Tag ab der ersten erledigten Übung (T-5), unabhängig vom Wochenziel.

**Pfad A Spielplan**
- UI-V3-32: Die Tafel zeigt Titel „Woche N“, „Phase M · Verletzung“, „Beispielpfad“ (falls Beispiel), Streak und Freeze, die Saisonleiste mit 12 Feldern in 3 Phasen plus Finalfeld und „Return to Sport kommt in Woche 12“.
- UI-V3-33: Das aktuelle Saisonfeld hat Rahmen und Teilfüllung; die Woche ist zusätzlich als Text vorhanden.
- UI-V3-34: Die Tabelle hat die Köpfe Woche, Tag 1, Tag 2, Tag 3, Ziel, die über den Kästchen zentriert stehen (Abweichung ≤ 2 dp).
- UI-V3-35: Erledigt, heute, offen, gesperrt, ausgelassen und Ziel erreicht sind durch Füllung, Symbol, Rahmen oder Wort unterscheidbar (Graustufen-Screenshot).
- UI-V3-36: Die aktuelle Woche hat Fläche `raised`, Balken links, „Tag N heute“ bzw. „Ziel heute“ und Manny; die Spalte „Ziel“, die Phasen-Abschluss-Zeilen und die Karte Return to Sport sind Trainings mit den Zuständen offen, heute (Start-Dreieck und Wort „heute“) und erledigt (E-V3-2).
- UI-V3-37: Am Ende stehen die Karte Return to Sport (Moos, „Dein Ziel: zurück in deinen Sport.“, „12 Woche“) und die gestrichelte Zeile „Prävention & Gesundheitssport“ mit Schloss.
- UI-V3-38: Beim Öffnen steht die aktuelle Woche im oberen Drittel der sichtbaren Liste.

**Pfad B Eisberg**
- UI-V3-39: Der Himmel zeigt je Tageszeit die Werte aus 3.7 (Stichprobe oben und unten); bei Testzeiten 04:59, 05:00, 09:59, 10:00, 16:59, 17:00, 20:59, 21:00 gilt die richtige Phase; es gibt keine Überblendung.
- UI-V3-40: Die Einstellung Himmel (Automatisch, Morgen, Mittag, Abend, Nacht) wirkt sofort; ein fester Himmel bleibt nach Neustart.
- UI-V3-41: Titel und Untertitel über dem Himmel erreichen in jeder Phase ≥ 4,5:1 (Test mit den Werten aus 3.7).
- UI-V3-42: Liegt `eisberg_szene.webp` vor, zeigt die Szene das Bild mit der Tönung der Phase (Nacht: Abdunkeln um 28 %), platziert nach E-V3-1 (Bildbreite 1,628 × Szenenbreite, links −0,256 × Szenenbreite, Wasserlinie bei 516 dp × B/390), mit dem Meer im Code ab der Wasserlinie; fehlt es oder schlägt das Laden fehl, zeigt sie den Code-Eisberg ohne Fehlermeldung. *(E-V3-1)*
- UI-V3-43: Je Phase ein Eisberg (E-V3-4). Die Knoten einer Phase mit N Wochen (1 ≤ N ≤ 12) liegen auf den Stationen nach E-V3-3, bei N = 12 auf den Tabellenpunkten aus E-V3-1 (≤ 4 dp Abweichung bei 390 dp); bei gespiegelten Phasen (gerade Nummer) ist x = Szenenbreite − x. Ein Test rechnet für N = 1…12, gespiegelt und ungespiegelt, alle Mittelpunkte inklusive Gipfel und prüft jeden direkten Abstand ≥ 32 dp × B/390; ein Tipp gilt dem nächstgelegenen Mittelpunkt (Widget-Test). Eine Phase mit mehr als 12 Wochen erscheint in ihrem Reiter als Spielplan-Tabelle mit dem Hinweis `phaseTooLongHint`; über dem Bild liegen Knoten nur auf der Lichtseite.
- UI-V3-44: Erledigte Wochen sind gefüllte Knoten mit weißer Zahl auf durchgezogener Route, die aktuelle Woche ein größerer Moos-Knoten mit Rand, kommende Wochen weiße Knoten mit Rand ≥ 3:1 und Zahl ≥ 4,5:1 auf gestrichelter Route; über dem Bild haben Route und Knoten die weiße Unterlage bzw. den weißen Rand aus E-V3-1, unabhängig vom Thema. *(E-V3-1)*
- UI-V3-45: Der Gipfel jedes Eisbergs trägt die Fahne des Phasen-Abschlusses dieser Phase mit den Zuständen offen, heute und erledigt und ein Label („Phasen-Abschluss · nach Woche N“, „Phase N geschafft“) auf weißer Plakette mit Leitlinie ≤ 24 dp; es gibt keine Lager auf dem Weg; kein Label überdeckt einen Knoten, Manny oder die Reiter (Golden je Phase, hell und dunkel; E-V3-4).
- UI-V3-46: Beim Öffnen zeigt der Pfad den Reiter der aktuellen Phase (bzw. „Ziel“, wenn Return to Sport die heutige Einheit ist); Manny steht nur dort neben dem aktuellen Knoten, auf der Lichtseite; der aktuelle Knoten liegt zwischen 40 und 60 % der Szenenhöhe, soweit das Bild es zulässt (E-V3-4).
- UI-V3-47: Die Karte unten zeigt im Reiter der aktuellen Phase die Einheit als Titel („Trainingstag 3“, „Ziel-Training“, „Phasen-Abschluss“) und darunter „Woche N · Wochenziel n von 4“ mit „Starten“; in vergangenen Reitern „Phase N geschafft · W Wochen“, in kommenden „Phase N · kommt in Woche W“, beide ohne Startknopf und mit „Zur aktuellen Phase“; im Reiter „Ziel“ „Return to Sport“ mit „Alle N Phasen geschafft“ und „Starten“, sobald Return to Sport die heutige Einheit ist. Die Karte liegt über dem Unterwasserteil und verdeckt keinen Knoten (E-V3-1, E-V3-2, E-V3-4).
- UI-V3-47a: Die Reiter „Phase 1 … Phase N, Ziel“ stehen unter dem Kopf als Radio- bzw. Tab-Gruppe mit Symbol und Wort (✓ geschafft, Schloss gesperrt, aktuell ausgewählt); bei mehr als 4 Phasen ist die Reihe horizontal scrollbar, ohne dass die Seite seitlich scrollt. Jeder Reiter ist per Tastatur, Screenreader („Phase 2, aktuell, Reiter 2 von 4“) und Tipp erreichbar; Wischen zwischen den Eisbergen ist zusätzlich möglich, nie der einzige Weg. Bei „Bewegung reduzieren“ wechseln die Eisberge ohne Schiebeanimation (Überblendung ≤ 120 ms; E-V3-4).
- UI-V3-47b: Phasen mit ungerader Nummer zeigen das Bild ungespiegelt, gerade Nummern gespiegelt (horizontal); es gibt nur ein Bild-Asset (E-V3-4).
- UI-V3-48: Der Ausblick „Prävention & Gesundheitssport“ steht mit Schloss als gedämpfte Plakette oben im Himmel und öffnet den Ausblick-Hinweis.
- UI-V3-49: Bei Schrift > 130 % ersetzt eine Liste der Meilensteine unter der Szene die Labels; nichts wird abgeschnitten.
- UI-V3-50: Bei Hoher Kontrast zeigt die Szene immer den Code-Eisberg (auch wenn das Bild vorliegt), Labels und Knoten haben einen Rand 2 dp `#161614`, der Himmel ist einfarbig.

**Session, Abschluss, Check-up**
- UI-V3-51: Die Session zeigt Schließen, Segmentleiste „Übung N von M“ als Text, Gesamtzeit, Bild (nie leer), Name, Kurzanleitung, Chips und den Zähler „x / y“ in Condensed 96 sp; Tippen zählt +1, „−1“ macht es rückgängig; Screenreader „x von y Wiederholungen“.
- UI-V3-52: Pause, Überspringen und Schmerz melden sind als drei Knöpfe ≥ 48 dp erreichbar; Schmerz melden ist neutral (kein Moos, kein Kupfer) und zeigt Manny `traurig`.
- UI-V3-53: Der Abschluss zeigt Manny `freudig`, „Geschafft“ (ohne Ausrufezeichen), „<Name der Einheit> · Woche M“, die Zahlen Zeit, Übungen, Streak und je nach Einheit „Wochenziel geschafft“ (nur nach dem Ziel-Training, Kupferstern, 4/4), „Phase N geschafft“ (Kupferpokal), „Return to Sport geschafft“ (Kupferpokal) oder „Wochenziel · N von 4 Trainings“ mit „Als Nächstes: …“ ohne Stern (E-V3-2).
- UI-V3-54: „Weiter zum Check-up“ öffnet den Check-up nach der Einheit; „Später“ lässt ihn bis Tagesende auf Heute.
- UI-V3-55: Der Tages-Check-up hat sechs Fragen in der Reihenfolge aus v2-E2 B3 mit „Frage N von 6“ als Text und Segmentleiste.
- UI-V3-56: Die Bewertungsskala zeigt fünf gezeichnete Linien-Gesichter (kein Emoji) mit dem Wort der Stufe darunter („sehr schlecht“, „schlecht“, „okay“, „gut“, „sehr gut“), unterscheidbar allein über die Form; gewählte Stufen und Gesichter sind durch Rand 3 dp, Haken-Feld und Text „Ausgewählt: …“ erkennbar, nicht nur durch Farbe; der Screenreader liest „gut, 4 von 5, ausgewählt“.

**Onboarding, Chats, Profil, Daten**
- UI-V3-57: Onboarding und Code-Start zeigen eine Segmentleiste mit „Schritt N von M“, Titel in Condensed, Zurück 48 dp, keine Leiste; Look-Wahl mit zwei Wahlkarten und Manny in der jeweiligen Variante.
- UI-V3-58: Chats: eigene Blasen Moos mit weißem Text, fremde `raised`; Kontakte mit Initialen-Avatar, ohne Personenfotos; Ungelesen-Zahl im Feld mit Zahl; Screenreader „Chats, N ungelesen“.
- UI-V3-59: Profil zeigt Avatar, Name, „Verletzung · Phase · Woche“, drei Zahlen (Streak, Trainingstage, Freezes) und die Liste aus 7.11 mit Zeilen ≥ 56 dp.
- UI-V3-60: Akte, Frage an meinen Physio, Deine Daten und Löschen zeigen Inhalte und Zustände aus v2-E2 in der Optik dieses Briefs; Statuschips tragen Symbol und Wort.

**Warnkontext und Zustände**
- UI-V3-61: Feste Hinweise, Triage und Fristen sind opak, neutral, ohne Moos-Fläche, ohne Kupfer und ohne Szene; Aktionen sind Sekundärknöpfe (Code-Prüfung, Screenshot).
- UI-V3-62: Jeder Screen hat gestaltete Zustände für Laden (statisch ≤ 300 ms, dann Ring und Text), leer (`NoticeCard` mit Manny), Fehler („… konnte nicht geladen werden“ mit „Nochmal versuchen“) und offline („Nicht aktuell“, Warteschlange).
- UI-V3-63: Snackbars sind opak, ohne Punkt am Ende, 6 s, mit „Rückgängig“, wo umkehrbar.

**Texte**
- UI-V3-64: Die Texte aus 12.1 sind geändert, 12.2 entfernt und 12.3 vorhanden; in `strings_de.dart` gibt es kein „!“ und keine Ein-Satz-Meldung mit Punkt am Ende, ausgenommen Screenreader-Labels, Abkürzungen, Sprechblasen und Chatnachrichten (Test über die Konstanten).
- UI-V3-65: Kein Bildschirmtitel enthält den Namen des Patienten als Begrüßung.

**Barrierefreiheit**
- UI-V3-66: Alle Bedienelemente haben eine Hit-Area ≥ 48 × 48 dp mit ≥ 8 dp Abstand (u. a. Kästchen, Knoten, Chips, Segmente, X, ±).
- UI-V3-67: Bei Systemschrift 200 % sind Heute A, Heute D, Pfad A, Pfad B, Session, Abschluss, Check-up, Profil, Darstellung und Physio-Übersicht vollständig lesbar, nichts ist abgeschnitten, der Primärknopf und die letzte Zeile sind erreichbar; die Tafelzellen stehen ab 160 % untereinander.
- UI-V3-68: Bei 320 × 568 dp ist jede Funktion erreichbar, ohne horizontales Scrollen.
- UI-V3-69: Mit TalkBack/VoiceOver sind alle Screens bedienbar; die Labels aus Abschnitt 9 werden gelesen, Szene, Himmel und Stapelkanten nicht; der Fokusring (3 dp) ist auf allen Flächen sichtbar, auch auf Moos.
- UI-V3-70: Mit „Bewegung reduzieren“ gibt es keine Animation länger als 120 ms; Zahlen springen auf den Endwert, die Feier ist statisch; es gibt keine Dauerschleife außer dem Ladering.
- UI-V3-71: Zustände sind in Graustufen und bei Rot-Grün-Schwäche-Simulation unterscheidbar (Pfad A, Pfad B, Heute A, Heute D, Check-up).
- UI-V3-72: Bei Hoher Kontrast gelten die Werte aus 3.6 (Rand der Karten, `text2`/`text3` = `text1`, `control` ≥ 4,5:1).

**Physio**
- UI-V3-73: Der Physio-Bereich nutzt dieselben Themes, Schriften und Bausteine; er zeigt keine Tafel, keine Szene, keinen Stern und keinen Pokal; Streak steht als Zahl mit Wort.
- UI-V3-74: Patientenliste mit „Meine Patienten“/„Praxis“, Suche und Warnmarker (Rand, Symbol, Text) in beiden Reitern; „Neuer Patient“ als Primärknopf.
- UI-V3-75: Patientenübersicht: Kacheln 2–8 in der Reihenfolge aus PB-3, am Handy eine Spalte, am Rechner bei 1280 × 800 drei Spalten ohne Scrollen; Warnzeichen zuerst; Tipp öffnet das Detail (Sheet bzw. Seitenpanel).
- UI-V3-76: Neuer Patient verlangt nur Vorname und Verletzung bzw. Vorlage; danach QR-Code (≥ 200 dp, Schwarz auf Weiß, Ruhezone ≥ 4 Module), Link, „Teilen“, „Fertig“.
- UI-V3-77: Im Plan-Editor lassen sich Übungen ohne Ziehen umsortieren („Nach oben“/„Nach unten“); ungespeicherte Änderungen fragen beim Verlassen.
- UI-V3-78: Der Baukasten hat Pflichtfelder Name und Beschreibung zuerst und die optionalen Felder aus PB-F; am Rechner mit Vorschau der Patientenansicht.
- UI-V3-79: Am Rechner (≥ 840 dp) steht die Seitenleiste mit Patienten, Übungen, Chats, Konto; nichts ist nur per Hover erreichbar.

**unslop-Checkliste (für diese App)**
- UI-V3-80: Kein Verlauf von Farbton zu Farbton auf Flächen oder Knöpfen, kein Glow, keine farbigen Schatten, keine Glanz-Objekte.
- UI-V3-81: Ein Icon-Set mit einer Strichstärke; keine Emojis in der Oberfläche, auch nicht in der Bewertungsskala (Code-Suche nach Emoji-Zeichen in `lib/`).
- UI-V3-82: Knöpfe teilen den Radius 10; verschachtelte Radien gehen auf (innen = außen − Abstand, ≥ 4); nicht alles ist eine Pille.
- UI-V3-83: Jeder Screen hat höchstens einen Moment mit reicher Farbe (Tafel, Übungskarte, Szene oder Abschluss); die übrige Fläche ist neutral.
- UI-V3-84: Template-Check: Heute und Pfad zeigen Signaturen, die nur CuraOne hat (Anzeige-Zahlen, Segmentleiste, Spielplan bzw. Eisberg mit Manny).

---

## 16. Annahmen
- „Return to Sport in N Wochen“ wird aus Ziel-Woche minus aktueller Woche abgeleitet; ist kein Ziel bekannt, entfällt die Zelle und „Woche N von M“ erscheint.
- Der Himmel folgt der Tageszeit unabhängig vom Thema, weil er der Moment des Pfads ist.
- Ein Bild für alle Tageszeiten (transparenter Himmel) ist verlässlicher als vier Bilder, weil die Route sonst je Bild neu gemessen werden müsste.
- Die bisherigen Mockup-Schriften von D (Bricolage) und Eisberg (Fredoka, Nunito) werden durch Barlow ersetzt; Hierarchie und Maße folgen 3.2.
- Das Erledigt-Kästchen ist in beiden Heute-Ansichten eckig (Radius 6), auch wenn das D-Mockup Kreise zeigt, damit es ein Zeichen für „erledigt“ gibt.

## 17. Offene Entscheidungen
1. **Startziel:** **Entschieden (2026-11-30):** Heute.
2. **Eisberg-Bild:** Wenn die Generierung die Vorgaben nicht trifft (Form, Transparenz), bleibt der Code-Eisberg Standard. *Auswirkung:* nur die Optik der Szene.
3. **Physio, Kachel-Detail am Rechner:** **Entschieden (2026-11-30):** Seitenpanel 400 dp.
4. **Hoher Kontrast im Eisberg:** **Entschieden (2026-11-30):** immer der Code-Eisberg.
5. **Konvention 2:** **Erledigt:** in `KONVENTIONEN.md` ersetzt durch „Kein `BackdropFilter` (kein Blur)“ (10.4).

## 18. Nicht enthalten
- Feed, Community, Physio-KI und KI-Kurzbriefing (Ausschnitt 3)
- Übungsvideos
- Tablet-Layouts des Patientenbereichs
- neue Manny-Posen oder -Grafiken
- die Generierung des Eisberg-Bildes (organisiert der Orchestrator) und das Einmessen der Route auf dem Bild (eigenes Paket nach Lieferung)
- Texte über die Liste in Abschnitt 12 hinaus

---

**Erratum E-V3-5 (2026-12-01): Spielplan-Geometrie** (Nutzerentscheidung nach V3-5)
- Die Brief-Werte 48 dp (Säulen und Zeilen), 72 dp (aktuelle Woche), 44 dp (gesperrt) und „Spalten 36 dp bei 320“ in 3.3, 7.5 und 9 widersprechen UI-V3-66 (Trefferfläche ≥ 48 dp, Abstand ≥ 8 dp). UI-V3-66 hat Vorrang.
- Säule und Zeile sind je 56 dp (48 dp Trefferfläche plus 8 dp Abstand). Die Trefferfläche der `MilestoneRow` ist 48 dp mit je 4 dp Rand.
- Die aktuelle Woche ist zweizeilig: in Zeile 1 Label, Zusatz und Manny, in Zeile 2 die Kästchen.
- Ab einer Tabellenbreite unter 328 dp (Bildschirm unter 360 dp) oder ab 150 % Schrift sind alle Wochenzeilen zweizeilig.
- Spaltenköpfe wachsen nur bis 130 % Schrift mit.

**Erratum E-V3-6 (2026-12-05): Korrekturrunde 1 nach Review und Design-Abnahme** (Nutzerentscheidungen A bis F)
- **Heute A:** Die Sprechblase (UI-V3-20) ist nachgerüstet: `MannyBubble` mit Tagessatz (höchstens zwei Sätze, Schließen-Knopf 48 dp, einmal am Tag, nicht modal). Ist sie zu oder gibt es keinen Anlass, rückt die Zeile „Übungen · ca. 20 Min“ neben Manny hoch. Sie verbraucht keine Pfad-Blase.
- **Vorige/Nächste:** Die beiden Knöpfe bleiben sichtbar (Abweichung vom Brief, der sie entfernt hatte), als `CuraTextButton` mit Chevron („‹ Vorige“, „Nächste ›“), 48 dp, direkt unter der Karte. Am Rand sind sie deaktiviert (`text3`, für den Screenreader „nicht verfügbar“).
- **Eingabetext:** Eingabefelder zeigen Regular 400 mit 16 dp vertikalem Innenabstand und Fokusrand 3 dp `text1`; `CuraTextField` und `InputField` teilen eine Optik.
- **`text3` dunkel:** `#918E85` (4,56:1 auf `raised`, 5,2:1 auf `card`); in hell unverändert.
- **Darstellung** bleibt ein Sheet (D, keine Änderung).
- **Tafel-Untertitel:** Einheiten mit geschütztem Leerzeichen („7. Oktober“, „Woche 5“, „Trainingstag 3“, „Übung 1 von 4“); umbrochen wird nur an „ · “. Unter 360 dp oder ab 130 % Schrift steht die Einheit in einer eigenen Zeile.
- **Segmentleisten** (`Segmented`) wechseln ab 130 % Schrift oder wenn ein Label nicht einzeilig passt zu senkrechten Radio-Zeilen (56 dp).
- **Messung:** Die Matrix misst Symbole und Bedienränder mit 3:1 und Text mit 4,5:1 (Großschrift ab 24 sp bzw. 18,66 sp bei Gewicht 700 nur 3:1), Deckkraft und mehrfarbige Spans eingerechnet. Als Bedienrand zählt jeder gleichmäßige Rahmen (`Border.all`) eines Elements, in beliebiger Farbe und mit Alpha, komponiert über dem Untergrund außerhalb; ausgenommen sind die Zierfarben `hair` und `cardBorder` (Kartenrand, Haarlinie, Zeitfelder mit nur `cardBorder`, 1,23:1: vom Brief gedeckt, die Beschriftung identifiziert das Element; das ist eine Ausnahme des Briefs, keine Aussage, es seien keine Bedienränder) und einseitige Trennlinien (Leiste, Chat-Kopf, Aktionszeile), die keine gleichmäßigen Rahmen sind. Ein Rand in der Farbe der eigenen Füllung (Schalter „an“) ist **keine** Ausnahme mehr: die Fläche wird gegen den Außengrund gemessen (Korrekturrunde 3, M-1).
- **Korrekturrunde 3 (M-1):** Dunkles `lead` ist `#5C6E22` (vorher `#4B5A1C`): Schalter „an“ erreicht 3,0:1 gegen `card` (vorher 2,25:1), `onLead` darauf 5,7:1, `onLead2` 4,6:1 (Text ≥ 4,5:1 bleibt gewahrt). Hell unverändert.
- **Korrekturrunde 2 (Nutzerentscheidung):** Leere Segmente der `SegmentBar` (Ton Karte) tragen im Dunkel (auch Hoher Kontrast) eine Haarlinie in `control` (3,65:1 gegen `card`; `raised` allein hat 1,14:1). Das Sprachfeld „Noch etwas hinzufügen?“ im Onboarding hat Rand (`control`, `choiceBorder`), Füllung `card` und Feldradius wie die übrigen Eingabefelder. „Nächste ›“ steht bei Umbruch rechtsbündig in der zweiten Zeile. Das Gipfel-Label des Eisbergs wird samt Leitlinie ausgeblendet, sobald es beim Scrollen unter den Kopf rückt (kein Reststreifen unter den Reitern).


**Erratum E-V3-7 (2026-12-06): ausgelassene Phase** (Nutzerentscheidung N-18: Eine übersprungene Phase gilt nicht als geschafft; Paket F2-D3; Mockup `mockups/v4i-ausgelassene-phase.png`, Graustufen `mockups/v4i-ausgelassene-phase-grau.png`, Quelle `mockups/v4-src/i7-ausgelassene-phase.html`)

Dieses Erratum gilt für F2-4b1 (Pfad) und, nur für Abschnitt 7, für F2-4b2 (Heute). Es ersetzt „Reiter früherer Phasen zeigen ✓“ (E-V3-4, UI-V3-47a) und „vergangene Phasen zeigen alle Knoten erledigt und die Gipfelfahne erledigt“ (E-V3-4). Alle Werte stammen aus den Abschnitten 3 bis 7 und aus den Errata E-V3-1 bis E-V3-6; es gibt keine neue Farbe, keine neue Schriftgröße und keine neue Ikone.

## 1. Begriffe und Datenvertrag aus Sicht der Oberfläche

- **Phase geschafft:** alle Einheiten der Phase erledigt (Trainingstage, Ziel-Trainings, Phasen-Abschluss).
- **Phase ausgelassen:** liegt vor der aktiven Phase und keine ihrer Einheiten ist erledigt.
- **Phase teilweise erledigt:** liegt vor der aktiven Phase, mindestens eine, aber nicht alle Einheiten sind erledigt.
- `PathTabState` bekommt **einen** neuen Wert `skipped` für „ausgelassen“ **und** „teilweise erledigt“. Das **Aussehen** ist für beide gleich (Abschnitt 2); nur das **Wort** unterscheidet sich. Dafür braucht `PhaseView` einen Wert, der „teilweise“ von „ausgelassen“ trennt (Vorschlag: `bool partlyDone`, nur sinnvoll bei `tabState == skipped`). Das ist Logik und gehört in F2-3b/F2-4b1.
- Der Reiter „Ziel“ bekommt **keinen** Zustand `skipped` (Return to Sport hat nichts hinter sich, das man auslassen könnte); er bleibt gesperrt, aktuell oder geschafft.
- **Ton:** nie schuldzuweisend (A6). Keine Zahl verpasster Tage oder Wochen, kein Rot, kein Warnzeichen, keine Wirkung auf den Streak in der Anzeige.

## 2. Das eine Zeichen für „ausgelassen“

Ein Zeichen in der ganzen App, aus vorhandenen Mitteln: das Bogenpfeil-Symbol `CuraIcons.skip` (↷, wie im `DayBox`-Kästchen) **zusammen mit einem gestrichelten Rand** (`DashedBorder`) und, wo Platz ist, dem Wort. Es unterscheidet sich in Form, nicht nur in Farbe, von den Nachbarn:

| Zustand | Form | Symbol | Rand |
|---|---|---|---|
| geschafft / erledigt | gefüllt | Haken | – oder durchgezogen (je Element) |
| aktuell / heute | gefüllt bzw. Ring | Zahl oder Start-Dreieck | durchgezogen, doppelt |
| offen | hohl | Zahl | durchgezogen |
| gesperrt | hohl | Schloss | durchgezogen (Ausblick: gestrichelt, mit Schloss) |
| **ausgelassen** | **hohl** | **↷** | **gestrichelt** |

- Nie ein Haken, nie ein Schloss, nie Rot oder Grün; kein Emoji. Das Zeichen trägt die Farbe der übrigen Zeichen des Elements (Tabelle in 3).
- Der gestrichelte Rand allein reicht nicht (Ausblick und Spielplan-Zeilen nutzen ihn auch); **Symbol oder Wort** kommt immer dazu.
- Strichmaß wie `DashedBorder` heute (Strich 4,5 dp, Lücke 3 dp bei 2 dp Stärke; bei 1,5 dp Stärke Strich 3 dp, Lücke 2,5 dp). Kein neuer Token außer der Stärke für den Reiter (1,5 dp, wie `OutlookRow`).

## 3. Zustände je Stelle

### 3.1 Phasen-Reiter (Eisberg, `PhaseTabs`)
- **Nicht gewählt:** Symbol ↷ 14 dp (`tabIcon`) in `text2` (8,9:1 hell, 7,9:1 dunkel) vor dem Wort „Phase N“, dazu um die sichtbare Fläche (40 dp hoch, Radius 7) ein gestrichelter Rand 1,5 dp in `control` (3,6:1 hell, 3,7:1 dunkel). Treffer weiter 48 dp, 8 dp Abstand; Breite wie bei ✓ und Schloss (Symbol plus 4 dp).
- **Gewählt:** `ink`/`onInk` wie jeder gewählte Reiter, Symbol ↷ in `onInk`, **ohne** gestrichelten Rand (die Füllung zeigt die Wahl, das Symbol den Zustand).
- **Screenreader:** „Phase 1, ausgelassen, Reiter 1 von 4“ bzw. „Phase 1, teilweise erledigt, Reiter 1 von 4“ (`phaseTabLabel` mit neuem Status).
- **Hoher Kontrast:** `control` wird `text1` 70 % (3.6), also ≥ 4,5:1; das Strichmuster bleibt.
- **Schrift 200 %:** unverändert zu den übrigen Reitern (Reihe bricht um bzw. scrollt allein, 7.6/E-V3-4); das Symbol wächst nicht mit.

### 3.2 Knoten (`RouteNode`) – neuer Zustand `NodeLook.skipped`
- Maße wie „offen“: Kreis 24 dp, Hit 48 dp, Abstand ≥ 32 dp (E-V3-3 bleibt).
- Füllung weiß, Rand 2 dp **gestrichelt** `#40566A` (≥ 3,3:1 auf Eis, wie „offen“), **statt der Wochenzahl** das Symbol ↷ 14 dp in `#40566A`. Die Woche steht im Screenreader-Label und in der Hinweisblase.
  - Abwägung: Mit Zahl wäre „ausgelassen“ gegen „offen“ nur am Rand zu erkennen. Mit Symbol gibt es drei Merkmale (Rand, Füllung, Glyphe). Die Reihenfolge der Wochen bleibt über die Route lesbar.
- Welche Knoten wann „ausgelassen“ sind:
  - **Reiter ausgelassen oder teilweise:** jede Woche, deren Ziel-Training nicht erledigt ist (`WeekView.nodeState != done`), ist „ausgelassen“; erledigte Wochen bleiben „erledigt“ (gefüllt, weiße Zahl). Ein Knoten dieses Reiters ist nie „offen“.
  - **Reiter aktuell:** Wochen **vor** der heutigen Woche mit `nodeState == skipped` sind „ausgelassen“ (heute: `NodeLook.open` mit Wort „ausgelassen“ nur im Screenreader). Die aktuelle Woche und die folgenden bleiben wie bisher.
  - **Reiter geschafft:** alle erledigt. **Reiter gesperrt:** alle offen.
- **Route:** ein Abschnitt zwischen zwei Knoten ist **durchgezogen** (4 dp `#4B5A1C` auf weißer Unterlage), wenn beide Knoten erledigt sind oder der hintere der aktuelle Knoten und der vordere erledigt ist; **sonst gestrichelt** wie „kommend“. So gilt ein ausgelassenes Stück nie als begangen.
- **Tipp** auf einen ausgelassenen Knoten: Hinweisblase (Muster wie bei erledigten und gesperrten Knoten, X 48 dp) mit dem Text aus 5.
- **Hoher Kontrast:** Rand 2 dp `#161614` (Strichmuster bleibt), Symbol in `#161614`.
- Das Symbol-Maß folgt der Szene (skaliert mit B/390), die Schrift nicht.

### 3.3 Gipfelfahne und Label
- **Fahne** (`CampFlag`-Form am Gipfel, Tuch 20 × 12 dp) folgt dem **Zustand des Phasen-Abschlusses**:
  - Abschluss erledigt: wie „erledigt“ (Tuch `lead`).
  - Abschluss ausgelassen (neu, `FlagLook.skipped`): Tuch weiß mit Rand 1,5 dp **gestrichelt** (3/2,5) in `#17222C` statt durchgezogen, Mast wie „offen“.
  - Hinweis zur Grenze: In Graustufen und bei 20 × 12 dp ist „offen“ gegen „ausgelassen“ allein am Tuch nur schwach zu unterscheiden. Die Unterscheidung trägt das **Label** (nächster Punkt), nicht das Tuch.
- **Label** (`MapLabel`, Plakette weiß, unverändert in Maß, Leitlinie ≤ 24 dp) zeigt das **Ergebnis der Phase**:
  - geschafft: „Phase N geschafft“ (wie heute)
  - teilweise: „Phase N teilweise erledigt“, davor ↷ 16 dp in `text1`
  - ausgelassen: „Phase N ausgelassen“, davor ↷ 16 dp in `text1`
  - Das Label darf auf zwei Zeilen umbrechen; die Plakette wächst nach unten, die Leitlinie bleibt am Gipfel. Es überdeckt keinen Knoten, Manny oder Reiter (UI-V3-45 gilt weiter).
- **Tipp** auf die Fahne eines ausgelassenen oder teilweisen Abschlusses: Hinweisblase (Text aus 5). Ein ausgelassener Abschluss einer früheren Phase ist **nicht startbar** (8.3 Regel 6); es gibt keinen „Starten“-Knopf dafür.
- **Schrift > 130 %:** Die Liste der Meilensteine unter der Szene (UI-V3-49) ersetzt die Labels und führt die Phase mit ↷ und dem Wort „ausgelassen“ bzw. „teilweise erledigt“.

### 3.4 Karte unten (Eisberg)
Für den Reiter einer Phase, die `skipped` ist (auch wenn sie ausgewählt, aber nicht aktuell ist):
- Titel (`heading`, einzeilig, sonst `title`): „Phase N ausgelassen“ bzw. „Phase N teilweise erledigt“ (ohne Wochenzahl, anders als „geschafft · W Wochen“).
- Zeile (`secondary`, `text2`): „Das ist okay. Mach mit der aktuellen Einheit weiter.“ Damit ist der Titel `title` (zwei Zeilen), wie bei der Karte des aktuellen Reiters.
- Aktion: `CuraTextButton` „Zur aktuellen Phase“ (wie bei „geschafft“ und „kommend“), **kein** „Starten“.
- Aktueller Reiter, aber ohne heutige Einheit (`today == null`): Die Karte nennt das **Ergebnis** der Phase (geschafft, teilweise erledigt, ausgelassen), nicht pauschal „geschafft · W Wochen“.
- Die Karte hat kein Symbol (wie bei „geschafft“); der Zustand steht im Wort. Hoher Kontrast: wie jede Karte (Rand 1,5 dp).

### 3.5 Reiter „Ziel“ und seine Karte
- Reiter-Zustände und Symbole bleiben (✓ Return to Sport erledigt, Schloss gesperrt, aktuell ohne Symbol). Ein ✓ bedeutet hier nur: Return to Sport ist erledigt.
- **Karte und Zeile** (Return to Sport heute oder erledigt): Die Zeile „Alle N Phasen geschafft“ steht **nur**, wenn alle Phasen `done` sind. Sonst: „N von M Phasen geschafft“ (M = Zahl der Phasen, N = geschaffte Phasen). Ist N = 0, entfällt die Zeile.
- Dasselbe gilt für jede andere Stelle, die „alle Phasen geschafft“ sagt (`allPhasesDone`, Profil, Abschluss): nur bei vollständiger Erledigung, sonst entweder „N von M Phasen geschafft“ oder keine Aussage.
- **Gesperrt** (Return to Sport noch nicht startbar): wie bisher „Nach Phase N“ bzw. Schloss und `TextButton` „Zur aktuellen Phase“; sind frühere Phasen ausgelassen, ändert das den Text nicht.
- Manny auf der Scholle: wie bisher (`freudig` bei heute oder erledigt); keine Mimik für „ausgelassen“.

### 3.6 Spielplan
- **Kästchen** (`DayBox`) ausgelassen: unverändert zu 4 (Rand 2 dp gestrichelt `control`, ↷ `text2`). Neu ist nur, **wo** es erscheint: jede nicht erledigte Einheit einer Woche vor der aktuellen, **auch in früheren Phasen**.
- **Wochenzeile** (Status unter bzw. neben dem Wochenlabel, `secondary`, `text2`), Vorrang: erledigt, heute, gesperrt, dann:
  - keine Einheit der Woche erledigt, mindestens eine ausgelassen: ↷ 14 dp (wie `lockIcon`) plus „ausgelassen“
  - mindestens eine erledigt und mindestens eine ausgelassen (Wochenziel nicht erreicht): ↷ plus „teilweise“
  - sonst nichts (wie heute)
  - Das Wochenlabel bleibt `text1` (nicht gedämpft; gedämpft ist nur „erledigt“). Zeilenhöhe, Zweizeiligkeit und Hit-Areas wie E-V3-5.
- **Phasenzeile** (`MilestoneRow`): Titel nennt das **Ergebnis der Phase**, die Statuszeile den **Zustand des Abschlusses**, das Feld (32 dp, Hit 48) den Zustand des Abschlusses:

| Ergebnis der Phase | Abschluss | Feld | Titel (`bodyStrong`) | Status (`secondary`) |
|---|---|---|---|---|
| geschafft | erledigt | Pokal erledigt (wie heute) | Phase N geschafft | erledigt |
| teilweise | erledigt | Pokal erledigt | Phase N teilweise erledigt | Abschluss erledigt |
| teilweise | ausgelassen | Rand 2 dp gestrichelt `control`, ↷ `text2` | Phase N teilweise erledigt | Abschluss ausgelassen |
| ausgelassen | ausgelassen | wie vorige Zeile | Phase N ausgelassen | Abschluss ausgelassen |
| offen oder aktuell | offen/heute | wie heute | Phasen-Abschluss | Kommt in Woche W / heute |

  - Titel in `text2` bei allen Zeilen früherer Phasen (wie „geschafft“ heute); „heute“ bleibt `text1`.
  - Tipp auf eine ausgelassene Phasenzeile: Hinweisblase (Text aus 5); kein Start (8.3 Regel 6).
- **Saisonleiste auf der Tafel** (`SeasonStrip`): gefüllt werden nur erledigte Wochen (Ziel-Training erledigt). Eine ausgelassene Woche ist **leer wie eine offene**; eine Sonderdarstellung gibt es dort nicht (Platz, Haupttext steht in der Tabelle).
- **Phase mit mehr als 12 Wochen im Eisberg** (Spielplan-Tabelle im Reiter, E-V3-4): gilt dieselbe Tabellenregel.

## 4. Hoher Kontrast, Schrift, Bewegung (Zusammenfassung)
- Hoher Kontrast: `control` und `text2` werden `text1` (70 % bzw. voll), Ränder der Karten 1,5 dp; Knoten und Label-Plaketten 2 dp `#161614`; das Strichmuster ist in allen Fällen Teil der Form und bleibt.
- Schrift bis 200 %: Wörter brechen um, nichts wird abgeschnitten. Reiter, Wochenzeilen und Karte folgen den bestehenden Regeln (E-V3-4, E-V3-5, UI-V3-49); Symbole bleiben 14 bis 16 dp.
- Bewegung: keine neue. Der Wechsel zwischen Reitern bleibt wie in E-V3-4 (bei „Bewegung reduzieren“ Überblendung ≤ 120 ms).
- Alle neuen Zeichen haben Text im Screenreader; Farbe trägt keine Information.

## 5. Texte (`app/lib/l10n/strings_de.dart`, Abschnitt 12.3 erweitern)
Neu (Kurztexte ohne Schlusspunkt, Sätze mit Punkt):

| Schlüssel | Wortlaut |
|---|---|
| `statusSkipped` (vorhanden) | ausgelassen |
| `statusPartial` | teilweise |
| `phaseTabSkipped` | ausgelassen |
| `phaseTabPartial` | teilweise erledigt |
| `phaseSkipped(n)` | Phase $n ausgelassen |
| `phasePartial(n)` | Phase $n teilweise erledigt |
| `phaseEndDone` | Abschluss erledigt |
| `phaseEndSkipped` | Abschluss ausgelassen |
| `skippedCardLine` | Das ist okay. Mach mit der aktuellen Einheit weiter. |
| `hintSkippedWeek` | Diese Woche hast du ausgelassen. Das ist okay. Mach mit der aktuellen Einheit weiter. |
| `hintSkippedPhase` | Diese Phase hast du ausgelassen. Das ist okay. Mach mit der aktuellen Einheit weiter. |
| `hintPartialPhase` | Diese Phase hast du nur teilweise erledigt. Das ist okay. Mach mit der aktuellen Einheit weiter. |
| `phasesDoneOf(n, m)` | $n von $m Phasen geschafft |

- Der Text der Hinweisblase auf ein ausgelassenes Kästchen (Tag) bleibt wie in A6/V2-91 „Diesen Tag hast du ausgelassen. Das ist okay. Mach mit der aktuellen Einheit weiter.“ (`hintSkippedDay`; im Code bisher nicht vorhanden, also neu anzulegen).
- `phaseTabLabel` nimmt `phaseTabSkipped` bzw. `phaseTabPartial` als Status.
- `phaseDone`, `phaseDoneWeeks`, `allPhasesDone` und `weekGoalDone` bleiben, werden aber nur bei vollständiger Erledigung benutzt (5 und UI-V3-87).

## 6. Lage von „Fertig für heute“ (Heute A und D; gilt für F2-4b2)
Bisher (7.2, UI-V3-23): „Fertig für heute“ ersetzt den Knopf „Training starten“ erst **nach der letzten Übung**. Der Plan (8.4, E-V3-2) lässt den Abschluss aber auch mit offenen Übungen zu („nach der letzten Übung oder ‚Fertig für heute‘“), und L3 hat noch keinen Startknopf. Festlegung:

1. **Feste Leiste über der Navigationsleiste** (Primärknopf 56 dp, `ink`/`onInk`; in D und A gleich):
   - Alle Übungen abgehakt und Training noch nicht abgeschlossen: „Fertig für heute“ (L3 und L4).
   - Abgeschlossen: die Zeile „Heute erledigt“ mit Haken ersetzt den Knopf (unverändert).
   - L4, nicht alles abgehakt: „Training starten“ (unverändert, 7.2).
   - L3 (Session noch nicht gebaut), nicht alles abgehakt: **kein Knopf** in der Leiste (keine Knöpfe ohne Funktion, 8.4).
2. **Vorzeitig abschließen:** Sobald mindestens eine Übung abgehakt ist und noch eine offen ist, steht am **Ende der Übungsliste** („Übungen“ in A, „Alle Übungen“ in D) ein Sekundärknopf „Fertig für heute“ (48 dp, volle Breite, Rand `control`, Text `text1`; Fläche `card`). Ohne abgehakte Übung entfällt er (der Tag soll nicht ohne Übung zählen, T-5).
3. **Wirkung:** beide Wege öffnen dieselbe Zusammenfassung (8.4); das Training zählt fürs Wochenziel erst danach (E-V3-2).
4. **Bei Schrift ab 150 % oder Höhe unter 600 dp** bleibt die Leiste wie in 7.2 (kein neues Verhalten); der Sekundärknopf scrollt mit der Liste.
5. Heute zeigt **nie** „ausgelassen“; eine ausgelassene frühere Einheit erscheint nur im Pfad.

Begründung: ein Platz für die Hauptaktion (Leiste), der frühe Abschluss liegt bewusst an der Liste und nicht in der Leiste, damit „Training starten“ in L4 nicht mit ihm um den Platz konkurriert und die Leiste nicht höher wird (56 + 8 + 48 dp wären bei 200 % Schrift zu viel).

## 7. UI-Akzeptanzkriterien (neu, UI-V3-85 bis UI-V3-100)
- UI-V3-85: `PathTabState.skipped` existiert; ein Reiter einer Phase vor der aktiven Phase ist `skipped`, wenn nicht alle ihre Einheiten erledigt sind, sonst `done`. Der Reiter „Ziel“ ist nie `skipped`. Ein Test belegt das (ersetzt den Test „ausgelassene Tage früherer Phasen“).
- UI-V3-86: Der nicht gewählte Reiter `skipped` zeigt ↷ 14 dp (`text2` ≥ 4,5:1) und einen gestrichelten Rand 1,5 dp (`control` ≥ 3:1), Treffer ≥ 48 dp, Abstand ≥ 8 dp; gewählt zeigt er `ink` mit ↷ in `onInk` ohne gestrichelten Rand. Der Screenreader liest „Phase N, ausgelassen“ bzw. „teilweise erledigt, Reiter i von n“.
- UI-V3-87: Nirgends steht „Phase N geschafft“, „geschafft · W Wochen“, „Alle N Phasen geschafft“ oder ein ✓ für eine Phase, die nicht vollständig erledigt ist (Widget-Test mit Plan, in dem Phase 1 übersprungen wurde: Reiter, Label, Karte, Phasenzeile, Ziel-Karte). Fehlt eine Phase, steht „N von M Phasen geschafft“ (N ≥ 1) oder keine Zeile.
- UI-V3-88: Ein Knoten „ausgelassen“ ist 24 dp, hat Rand 2 dp gestrichelt (≥ 3:1), weiße Füllung und ↷ statt der Zahl; „erledigt“ (gefüllt, Zahl), „aktuell“ (Ring doppelt), „offen“ (durchgezogen, Zahl) und „ausgelassen“ sind in einem Graustufen-Golden unterscheidbar. Sein Screenreader-Label lautet „Woche N, ausgelassen“; ein Tipp öffnet die Hinweisblase mit X ≥ 48 dp.
- UI-V3-89: Ein Routenabschnitt ist nur durchgezogen, wenn beide Knoten erledigt sind (oder hinten der aktuelle und vorn ein erledigter); sonst gestrichelt (Widget-Test mit Plan 1 erledigt, 2 und 3 ausgelassen, 4 aktuell).
- UI-V3-90: In einem Reiter `skipped` ist jede nicht erledigte Woche ein Knoten „ausgelassen“, nie „offen“; in einem Reiter `locked` sind alle Knoten offen; in einem Reiter `current` sind Wochen vor der heutigen mit nicht erledigtem Ziel-Training „ausgelassen“.
- UI-V3-91: Die Gipfelfahne einer Phase mit ausgelassenem Abschluss hat ein weißes Tuch mit gestricheltem Rand; ihr Label zeigt ↷ und „Phase N ausgelassen“ bzw. „Phase N teilweise erledigt“ auf der weißen Plakette; Label-Abstand zur Fahne ≤ 24 dp, kein Label überdeckt Knoten, Manny oder Reiter (Golden hell und dunkel). Ab 130 % Schrift steht dasselbe in der Meilensteinliste.
- UI-V3-92: Die Karte unten zeigt in einem Reiter `skipped` den Titel „Phase N ausgelassen“ bzw. „Phase N teilweise erledigt“, die Zeile „Das ist okay. Mach mit der aktuellen Einheit weiter.“ und `TextButton` „Zur aktuellen Phase“, **keinen** Startknopf; Zielgrößen ≥ 48 dp.
- UI-V3-93: Der Tipp auf die Fahne eines ausgelassenen Abschlusses öffnet die Hinweisblase (`hintSkippedPhase` bzw. `hintPartialPhase`) und startet nichts.
- UI-V3-94: Die Zeile „Return to Sport“ im Reiter „Ziel“ nennt „Alle N Phasen geschafft“ nur bei vollständiger Erledigung, sonst „N von M Phasen geschafft“ oder keine Zeile; Reiter „Ziel“ und „Starten“ verhalten sich sonst unverändert.
- UI-V3-95: Eine Wochenzeile vor der aktuellen Woche zeigt „ausgelassen“ (keine Einheit erledigt) bzw. „teilweise“ (mindestens eine erledigt, Wochenziel nicht erreicht), jeweils mit ↷; Vorrang erledigt, heute, gesperrt. Das Wochenlabel ist nur bei „erledigt“ gedämpft.
- UI-V3-96: Die Phasenzeile zeigt Titel und Status nach der Tabelle in 3.6; ein ausgelassener Abschluss hat Feld gestrichelt mit ↷ und ist nicht antippbar für einen Start; „Phase N geschafft“ steht nur bei vollständig erledigter Phase.
- UI-V3-97: Die `SeasonStrip` füllt nur Wochen mit erledigtem Ziel-Training; eine ausgelassene Woche ist leer wie eine offene.
- UI-V3-98: In keinem „ausgelassen“-Element steht Rot, Grün, ein Haken, ein Schloss, ein Emoji, ein Ausrufezeichen oder eine Zahl verpasster Einheiten; kein Verlauf, kein Glühen, kein neues Gewicht über 600 (unslop-Prüfung).
- UI-V3-99: Hoher Kontrast: Rand der Knoten 2 dp `#161614`, gestrichelter Reiterrand ≥ 4,5:1, Strichmuster erhalten. Bei 200 % Schrift wird nichts abgeschnitten (Reiter, Label, Karte, Wochenzeile, Phasenzeile; Golden oder Widget-Test mit `textScaler` 2,0). Kontraste der Matrix: Text ≥ 4,5:1, Symbole und Bedienränder ≥ 3:1.
- UI-V3-100: Heute: „Fertig für heute“ steht (a) als Primärknopf in der festen Leiste, sobald alle Übungen abgehakt und das Training nicht abgeschlossen ist, und (b) als Sekundärknopf am Ende der Übungsliste, sobald mindestens eine Übung abgehakt und mindestens eine offen ist; beide öffnen dieselbe Zusammenfassung; ohne abgehakte Übung gibt es keinen von beiden; nach dem Abschluss steht „Heute erledigt“. Heute zeigt kein „ausgelassen“.

**Änderungen an bestehenden Kriterien:** UI-V3-35 gilt auch für „teilweise“; UI-V3-44 ergänzt: „ausgelassen“ wie in 3.2; UI-V3-45 ergänzt: Label und Tuch nach 3.3; UI-V3-47 ersetzt die Zeile „in vergangenen Reitern ‚Phase N geschafft · W Wochen‘“ durch „…nur bei vollständiger Erledigung, sonst nach UI-V3-92“; UI-V3-47a ersetzt „✓ geschafft, Schloss gesperrt“ durch „✓ geschafft, ↷ ausgelassen oder teilweise, Schloss gesperrt“; UI-V3-49: Meilensteinliste mit Zuständen aus 3.3; UI-V3-23: „nach der letzten Übung“ gilt für die Leiste, der frühe Abschluss steht in UI-V3-100.

## 8. Annahmen
- „Teilweise erledigt“ ist ein Wort, kein zweites Aussehen (ein `PathTabState.skipped`).
- Eine Woche zählt für den Knoten als erledigt nur mit erledigtem Ziel-Training (Stand des Codes, `WeekView.nodeState`).
- Die Hinweisblasen-Texte sind aus A6 abgeleitet; sie sind Vorschläge für die Freigabe.
- Die Kontraste sind aus den Brief-Werten übernommen (`control` 3,6:1 hell, `#40566A` ≥ 3,3:1, `text2` ≥ 7,9:1); die Matrix misst sie bei F2-4b1 nach.
- Gedrückt- und Fokuszustand der neuen Zustände wie bei den übrigen Reitern, Knoten und Kästchen (Skalierung 0,98, Fokusring 3 dp `text1`).

## 9. Offene Entscheidungen
1. **Frühes „Fertig für heute“ als Sekundärknopf am Listenende** (Abschnitt 6) oder anderswo, etwa als Eintrag im Menü der Übungsliste. *Auswirkung:* nur F2-4b2; ohne Antwort gilt Abschnitt 6.
2. **Knoten ohne Wochenzahl** („ausgelassen“ zeigt ↷ statt der Zahl, 3.2). *Auswirkung:* die Zahl fehlt an diesem Knoten; Alternative: Zahl behalten, nur Rand und Füllung ändern (schwächer in Graustufen).
3. **„Teilweise erledigt“ als eigenes Wort** (statt überall „ausgelassen“). *Auswirkung:* ein Zusatzwert in `PhaseView`; Alternative: nur „ausgelassen“, dann liest sich eine zu drei Vierteln erledigte Phase unfair.
4. **Frühen Abschluss mit Rückfrage absichern?** Ob „Fertig für heute“ mit offenen Übungen eine Bestätigung braucht, hängt an der Regel „Rückgängig am selben Tag“ (8.4), die für den Abschluss nicht ausdrücklich steht. *Annahme:* keine Rückfrage.

## 10. Nicht enthalten
- Neue Manny-Posen oder -Grafiken für „ausgelassen“.
- Eine Aussage zum Streak oder Wochenziel bei ausgelassenen Einheiten (Logik unverändert, 8.3).
- Eine Möglichkeit, eine ausgelassene Phase oder Einheit nachzuholen (8.3 Regel 6; der Plan-Editor F2-7d weist auf Auslassungen hin).
- Änderungen an Physio-Ansichten.
