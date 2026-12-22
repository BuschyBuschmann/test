<!-- Entwurf F2-D6, Stand 2026-12-21. Status: BRIEF ZUR FREIGABE. Nach Nutzerfreigabe als Abschnitt E-V3-10 an docs/design/design-brief-v3.md anhängen oder als eigene Datei beibehalten. Kein neues Grunddesign, keine Mockups (Optik = Brief v3 Moos/Barlow, Ergänzungen 4 und 5); Skizzen und Maße stehen im Text. -->

**Ergänzung E-V3-10 (2026-12-21): Lieferung L6 Physio-Grundgerüst** (Paket F2-D6; Grundlage: Plan `flutter-plan-ausschnitt-2.md` Zeile L6, 3.7 Teil C, 4, 6.4 bis 6.7, 9; Produkt `curaone-physio-bereich.md` PB-A, PB-C bis PB-F, P-3, P-4; Brief v3 0.2 Nr. 10, 3 bis 5, 8, 9, 13, 14; Brief v2 7.8 bis 7.11; Ergänzung 5 (E-V3-9) 1 und 8 für Warnzeichen, `StatusChip`, Formular- und Sheet-Muster; Ergänzung 4 (E-V3-8) 1.2; v2-E2 A7 (Akte, Felder); Bestand `lib/ui/components/*`, `lib/theme/cura_icons.dart`, `supabase/migrations/…_02_grundschema.sql`, `lib/logic/plan_today.dart`, `KONVENTIONEN.md` 1 bis 13)

Diese Ergänzung gestaltet das **Physio-Grundgerüst**: Shell, Anmeldung, Konto, die Platzhalter Chats und Übungen, Patientenliste mit Suche und Warnmarker, „Neuer Patient“, eine schlanke Patientenseite als Ziel der Liste, Plan-Editor, Akte-Pflege, Hauptphysio und Code neu erzeugen. Sie ersetzt die **Optik** von Brief v2 7.8, 7.11 und v2-E2 A7 durch die von Brief v3 13 und übernimmt deren **Verhalten**, wo unten nichts anderes steht. **Nicht Teil:** die Physio-Sicht der Stimmungs-Nachricht und alles, was zu Teil D bzw. L7 gehört (Kachel 2 bis 8, Notiz, Fragen „besprochen“, Historie, neue Verletzung, `mark_warnings_seen`); der Übungs-Baukasten (L8).

**Neu gegenüber den Ergänzungen 4 und 5:** Es gibt neue Bausteine und neue Icons (Abschnitt 1). Farben, Schriftgrößen, Radien und Bewegung kommen unverändert aus Brief v3 3.

## 0. Unslop: Audit und Direction (nur für die neuen Flächen)

**Audit der Lücken (was ohne Vorgabe entstehen würde, `signs.md`):**
- Verwaltungs-Dashboard: Kennzahlen-Kacheln über der Liste, Zebra-Tabelle mit Verlaufskopf, bunte Avatar-Kreise je Patient, Ampelpunkt (rot, gelb, grün) als Warnzeichen, rundes „+“-Schwebeknopf für „Neuer Patient“ (Verläufe, Statusfarbe als Wertung, Pille mit Schatten).
- Anmeldung als Karte mit Logo-Blob, „Willkommen zurück!“ und Illustration (Begrüßung, Ausrufezeichen, Zierobjekt).
- QR-Code mit Verlaufsrahmen, Logo in der Mitte und Konfetti nach „Anlegen“; „Erfolgreich angelegt 🎉“ (Glow, Emoji, Hype).
- Plan-Editor als Kanban-Tafel mit farbigen Spalten, Ziehgriff nur bei Hover, Zeile „wackelt“ beim Ziehen (Gesten-Pflicht, Hover-only, Bewegung).
- Leere Zustände mit großem Manny und „Noch nichts da!“.
- Bestand: Die Physio-Flächen gibt es noch nicht (kein Slop im Bestand). Befund im Bestand: keiner.

**Direction (aus Brief v3 2 und 13, nicht neu):** werkzeughaft, ruhig, dicht. Welt: die **Karteikarte der Praxis**, also Papiergrund (`page`), weiße Karten mit Haarlinie, Tinte (`ink`) für die eine Hauptaktion. Der Physio-Bereich ist **Chrome ohne Moment**; der einzige Moment ist die **Zugangsanzeige** nach „Anlegen“: weiße Kachel mit QR-Code und dem Code in Barlow Condensed groß wie eine Anzeige. **Signatur dieser Lieferung:** Barlow-Condensed-Zahlen an den Stellen, wo gezählt wird (Phasennummer im Plan, Code, Patientenzahl im Untertitel der Liste), sonst nichts. Moos (`leadText`) steht nur im Marker „aktuelle Phase“ und im Haken „Verbunden“; Kupfer, Manny, Himmel, Tafel, Segmentleiste (außer wo unten genannt) und Pokal gibt es hier nicht (Brief 13).
**Template-Check:** Ein generisches Praxis-Dashboard hätte Kennzahlen-Kacheln, bunte Avatare und einen Ampelpunkt. Hier steht eine Textliste mit Fahne und Wort, ein Plan als Folge von Abschnitten und eine weiße Anzeige mit dem Code. Das passt zu CuraOne, weil es dieselben Bausteine, dieselbe Schrift und dieselbe Zähl-Sprache wie die Patienten-App nutzt, nur ohne Spiel.
**Durchgänge (Werte):** Abstände aus der Skala 4, 8, 12, 16, 24, 32; Farbe nur Rollen aus 3.1, Zustand nie nur über Farbe, **kein Rot und kein Grün für Warnzeichen** (Rot nur `error` für Fehlertext und -rand); Icons 20 dp in Zeilen und Knöpfen, 24 dp in der Navigation, 16 dp inline; Texte Satzschreibung, kein „!“, kein Punkt hinter Titeln, Labels, Knöpfen und Kurzmeldungen (Sätze mit Punkt), keine Begrüßung; Gewichte 400 bis 600; Radien 20 (Sheet), 12 (Karte, Dialog, Seitenpanel links oben und unten), 10 (Knopf, Eingabe, Zeile), 6 (Chip, Marker); Bewegung eine Kurve, 120/200/320 ms, keine Schleife außer dem Ladering, kein Ziehen-Wackeln.

## 1. Gemeinsames und Wiederverwendung

### 1.1 Bausteine

| Fläche | Baustein | Neu? |
|---|---|---|
| Navigation | `BottomNav` (Brief v3 4, 80 dp, 4 Ziele) und `SideNav` (Brief v3 4, **im Bestand noch nicht gebaut**) | `SideNav` neu |
| Seitenrahmen | `PageHeader` (Titel `titleXL`, Untertitel `secondary`), `ContentFrame` (max. 1200 dp, mittig ab 840 dp) | vorhanden |
| Formular | `CuraTextField`, `PrimaryButton`, `SecondaryButton`, `TextButton`, `SettingsRow`, `Segmented`, `StepScale`, `NoticeCard`, `StatusChip`, `InfoChip`, `CuraSheetRoute`, `SheetTitleBar`, `CuraDialog`, `DiscardDialog`, `CuraSnackbar`, `showCuraDatePicker`, `Avatar` | vorhanden |
| Passwortfeld | `CuraTextField` mit Umschalter „Passwort anzeigen“ (48 dp) | Variante, **neues Icon** |
| Patientenzeile | `PatientRow` (Handy: Zeile 64 dp und höher; Rechner: Tabellenzeile 64 dp) | neu |
| Warnmarker | `WarnMarker`: Rand 2 dp `text1`, Radius 6, Höhe 28, Symbol `flag` 16 dp, Text `meta` 600 `text1`; nie Farbe als Träger | neu |
| Formular-Fläche | `FormPanel`: am Handy `CuraSheetRoute` (Radius 20), ab 840 dp Seitenpanel (Abschnitt 1.3) | neu (Zusammensetzung) |
| Zugangsanzeige | `AccessTile`: weiße Kachel mit QR (`qr_flutter`), Code in Condensed | neu |
| Plan | `PlanPhaseSection`, `PlanItemRow`, `ValidationSummary` | neu (Zusammensetzung) |
| Auswahl aus Liste | Sheet mit Radiogruppe (`ChoiceRow`: Zeile 56 dp, links Radio-Feld 24 dp, Name, `secondary`) | neu (Zusammensetzung aus `SettingsRow`) |

Alle neuen Bausteine liegen in `lib/ui/components/` (nicht in `lib/physio/`), weil `lib/physio/**` nur von dort importieren darf (Plan 4).

### 1.2 Neue Icons (Zeichnung im Stil von `CuraIcons`: Linie 1,75 dp, Raster 24, abgerundete Enden; **zur Freigabe**)
`users` (Patienten, Nav), `search`, `eye`, `eyeOff` (Passwort), `share`, `copy` (Link kopieren), `grip` (Ziehgriff, sechs Punkte), `arrowDown` (Gegenstück zu `arrowUp`), `logOut` (Abmelden). Vorhanden und genutzt: `user` (Konto), `dumbbell` (Übungen), `chat` (Chats), `flag` (Warnmarker), `play` (aktuelle Phase), `lock`, `edit`, `trash`, `calendar`, `clock`, `stethoscope`, `info`, `alertTriangle`, `wifiOff`, `sync`, `check`, `checkCircle`, `plus`, `close`, `arrowLeft`, `arrowUp`, `chevronRight`, `chevronDown`.

### 1.3 `FormPanel` (ein Muster für alle Eingaben außerhalb von Seiten)
- **Handy (unter 840 dp):** `CuraSheetRoute`, Radius 20 oben, opak, Höhe nach Inhalt, höchstens 90 %, `SheetTitleBar` mit Titel und Schließen (X, 48). Fußbereich: Hauptaktion (`PrimaryButton`, 56) fest, darunter optional `SecondaryButton` „… löschen“; ab 130 % Schrift oder unter 640 dp Höhe am Ende des Scrollinhalts.
- **Rechner (ab 840 dp):** **Seitenpanel** von rechts, 400 dp breit (unter 1200 dp Fensterbreite 360 dp), Radius 12 links, opak `card` mit Haarlinie, Scrim `scrim` über dem Rest, Titelzeile wie im Sheet, Fußbereich unten fest. Öffnen 200 ms von rechts, bei reduzierter Bewegung sofort. **Esc schließt**, der Fokus bleibt im Panel (gefangen) und kehrt zum Auslöser zurück.
- **Schließen mit Änderungen:** `DiscardDialog` „Änderungen verwerfen?“ (Wortlaut Abschnitt 11).
- **Plan-Editor ab 1024 dp:** Das Panel steht dort **fest in der rechten Spalte** (kein Scrim, kein Fangen); siehe 8.6.

### 1.4 Layout-Regeln für alle Seiten
- **Seitenrand:** 16 dp (Handy), 24 dp (ab 840 dp). Inhalt höchstens 1200 dp breit, mittig. Zwischen 600 und 839 dp bleibt es **eine Spalte, höchstens 640 dp breit, mittig** (Annahme).
- **Mehrspaltig** (Tabelle, zwei Spalten) nur bei **Breite ≥ 1024 dp und Schrift < 130 %**; sonst Handy-Form. Die Seitenleiste gilt ab 840 dp unabhängig von der Schrift.
- **Prüf-Viewports:** 390 × 844, 320 × 568 (Handy), 1024 × 768, 1280 × 800 (Rechner), je 200 % Schrift; Grenzfälle 839/840 und 1023/1024 dp.

### 1.5 Querschnitt für alle Flächen dieser Ergänzung
- **320 dp:** kein horizontales Scrollen, alles erreichbar; Knopfreihen untereinander; Tabellen als Zeilen.
- **200 %:** nichts abgeschnitten, Umbruch statt Ellipsis (auch in Navigationslabels der Seitenleiste; die Leistenlabels am Handy gelten bis 130 %, Brief v3 3.2).
- **Dunkel:** nur Tokens; Kacheln und Eingaben Rand `control`; Karten Haarlinie. Die Kachel des QR-Codes bleibt weiß (Schwarz auf Weiß).
- **Hoher Kontrast:** Karten 1,5 dp Rand `text1` 40 %, Eingabe- und Kachelränder `text1` 70 %, Warnmarker bleibt 2 dp `text1`, `text2`/`text3` werden `text1`.
- **Bewegung reduzieren:** Panels und Sheets erscheinen sofort, Zeilen verschieben sich ohne Animation, Ladering bleibt (einzige Dauerschleife, Brief v3 8).
- **Screenreader:** Zustandswechsel als höfliche Live-Region, je Ereignis einmal; Statuswörter im Label der Zeile.
- **Ziele:** alle Treffer ≥ 48 × 48 dp, Abstand ≥ 8 dp; keine Funktion verlangt Ziehen, Wischen oder Langdruck; nichts ist nur per Hover erreichbar.
- **Tastatur (Rechner):** alle Funktionen per Tab, Enter, Leertaste, Pfeiltasten und Esc; Fokusring 3 dp sichtbar (Brief v3 9); Fokusreihenfolge = visuelle Reihenfolge; Enter sendet Formulare mit einer Hauptaktion; Dialoge und Panels fangen den Fokus.
- **Physio-Konnektivität (Annahme, offene Entscheidung 4):** Es gibt keinen Zwischenspeicher für Listen. Ohne Verbindung scheitert das Laden bzw. Speichern mit einer Fehlerkarte im Kontext („Keine Verbindung“, „Nochmal versuchen“); **Eingaben bleiben erhalten**. Es gibt keine Warteschlange und keinen `StatusChip` „Wartet auf Verbindung“ im Physio-Bereich.

## 2. Shell und Navigation (`main_physio.dart`)

### 2.1 Handy (unter 840 dp), Skizze 390 × 844
```
┌──────────────────────────────────┐
│ Seitentitel, Inhalt scrollt       │  Seitenrand 16
│ …                                 │
├──────────────────────────────────┤
│ Patienten  Übungen  Chats  Konto  │  BottomNav 80 dp (Symbol 24 + Label meta), Haarlinie oben
└──────────────────────────────────┘
```
- Ziele **Patienten** (`users`), **Übungen** (`dumbbell`), **Chats** (`chat`), **Konto** (`user`). Aktiv: Label 600 `text1`, Symbol `text1`, Balken 32 × 3 dp oben; inaktiv `text3`. Keine Zähler. Je Ziel 80 × 80 dp bei 320 dp Breite.
- **Die Leiste fehlt** (Vollbild, wie Chat in Brief v3 5.1) auf: Neuer Patient (samt Zugangsanzeige), Plan-Editor, Akte. **Sie steht** auf Liste, Patientenseite, Übungen, Chats, Konto. Unter Sheets, Dialogen und geöffneter Tastatur steht sie nicht im Weg (Brief v3 5.1).

### 2.2 Rechner (ab 840 dp), Skizze 1280 × 800
```
┌─────────────┬──────────────────────────────────────────────┐
│ CuraOne     │  Patienten                  [ Neuer Patient ] │
│ Physio      │  12 Patienten · 2 mit Warnzeichen            │
│ Praxis Nord │                                               │
│             │  Meine Patienten | Praxis    [ Patient suchen ]│
│ ▌Patienten  │  …                                            │
│  Übungen    │                                               │
│  Chats      │          (Inhalt bis 1200 dp, mittig)        │
│  Konto      │                                               │
└─────────────┴──────────────────────────────────────────────┘
```
- `SideNav` 240 dp, `card`, Haarlinie rechts. Kopf: Wortmarke „CuraOne“ (`title`, Condensed 24/28), darunter „Physio“ (`meta`, `text2`) und der Name der Praxis (`secondary`, `text2`, bricht um). Ziele darunter: Zeile 48 dp Hit (Optik 40 dp), Symbol 20 dp links, Label `bodyStrong`; aktiv: Fläche `raised`, Balken 3 dp links `text1`, Label 600; inaktiv: Hover Fläche `raised`, Fokus Ring 3 dp.
- Die Seitenleiste **bleibt in allen Vollbild-Flächen** (auch Plan-Editor, Akte, Neuer Patient) sichtbar; ein Wechsel mit ungespeicherten Änderungen fragt per `DiscardDialog`.
- **Erster Tab-Stopp** ist der Link „Zum Inhalt springen“ (nur bei Fokus sichtbar, 48 dp, `card` mit Rand), dann die Seitenleiste, dann der Inhalt.

### 2.3 Gemeinsam
- Wechsel des Ziels: Fokus auf die Überschrift der neuen Seite (Ebene 1, einmal je Seite), Ansage des Titels. Das aktive Ziel trägt `selected` und den Zusatz „aktuell“ im Label („Patienten, aktuell“).
- **Dokumenttitel** im Browser je Seite: „Patienten · CuraOne Physio“, „Plan · Jonas Keller · CuraOne Physio“ usw. [Vorschlag]. Browser-Zurück verhält sich wie Zurück in der App; Neuladen der Seite bleibt auf derselben Seite (Annahme, Technik: eigene Routen je Seite).
- **Sitzung:** Ohne gültige Sitzung zeigt `main_physio.dart` nur die Anmeldung (Abschnitt 3), ohne Leiste und Seitenleiste.

## 3. Anmeldung

**Aufbau (Handy, Skizze 390 × 844; ohne Karte, direkt auf `page`):**
```
 Safe Area oben
 CuraOne                       Condensed 36/40 (titleXL), text1
 Physio                        meta, text2
 (24)
 Anmelden                      title (Condensed 24/28), Überschrift Ebene 1
 (16)
 [ Hinweiskarte, nur bei Zustand ]
 E-Mail                        meta/secondary, Label über dem Feld
 [____________________________] Eingabe 48, Radius 10, raised
 (12)
 Passwort
 [__________________________ 👁] Eingabe 48 + Umschalter 48 (Symbol eye/eyeOff)
 (24)
 [         Anmelden          ]   PrimaryButton 56
 (16)
 Dein Konto legt deine Praxis an. Eine Registrierung gibt es hier nicht.   secondary, text2
```
- **Rechner:** gleiche Reihenfolge in einer `card` (Haarlinie, Radius 12, Innenabstand 24), 400 dp breit, waagerecht mittig, **oben bündig bei 15 % der Höhe** (kein vertikales Zentrieren, damit die Tastatur und Fehlerkarten nichts verschieben). Keine Seitenleiste.
- **Wortmarke** nur als Text, kein Logo, keine Illustration, kein Manny, keine Begrüßung.
- **Felder:** `autofill`-Hinweise `username` (E-Mail, Tastatur E-Mail) und `current-password`, damit Passwortmanager im Browser greifen. Enter im Passwortfeld sendet. „Anmelden“ ist **immer aktiv** (Abweichung zum Muster „deaktiviert + Hinweis“, weil Browser-Autofill in Flutter-Web kein Änderungsereignis auslöst); die Prüfung läuft beim Senden.
- **Passwort anzeigen:** Umschalter im Feld (48 dp), Label „Passwort anzeigen“ bzw. „Passwort verbergen“, Zustand als Schalter angesagt; beim Absenden und nach einem Fehler wieder verborgen.

**Zustände:**

| Zustand | Darstellung |
|---|---|
| Leer (Ausgang) | wie oben, Fokus auf E-Mail |
| Eingabefehler beim Senden | je Feld Fehlertext unter dem Feld mit Symbol `alertTriangle` 16 dp (`error`), Fokus auf das erste fehlerhafte Feld; „Gib deine E-Mail-Adresse ein“, „Prüfe die E-Mail-Adresse“, „Gib dein Passwort ein“ |
| Laden | Knopf „Anmeldung läuft“ mit Ladering (statisch ≤ 300 ms, dann Ring), Felder schreibgeschützt (Inhalt bleibt), Live-Region „Anmeldung läuft“; ein zweites Senden ist wirkungslos |
| Falsche Daten | `NoticeCard error` über den Feldern: Titel „Anmeldung nicht möglich“, Text „E-Mail oder Passwort stimmen nicht. Prüfe deine Eingaben.“ (nennt nicht, was falsch ist); E-Mail bleibt, Passwort wird geleert, Fokus im Passwortfeld |
| Zu viele Versuche | `NoticeCard error`: „Zu viele Versuche“, „Warte einen Moment und versuche es dann noch einmal.“ |
| Offline | `NoticeCard error` mit `wifiOff`: „Keine Verbindung“, „Zum Anmelden brauchst du eine Internetverbindung.“, `SecondaryButton` „Nochmal versuchen“; Eingaben bleiben |
| Sitzung abgelaufen | `NoticeCard info`: „Sitzung abgelaufen“, „Melde dich bitte noch einmal an.“; E-Mail aus dem Arbeitsspeicher vorbelegt (nie dauerhaft gespeichert) |
| Kein Physio-Konto | `NoticeCard info` (kein Fehlerrot): „Kein Physio-Zugang“, „Dieses Konto hat keinen Zugang zum Physio-Bereich. Wende dich an deine Praxis.“; die Sitzung wird beendet, E-Mail bleibt, Passwort wird geleert |

- Die Karte steht unter dem Titel, über den Feldern; sie ist eine Live-Region (höflich, einmal). Kein Ton, kein Schütteln, kein rotes Feld ohne Text.
- **Abgelaufene Sitzung während einer Bearbeitung** (Plan-Editor, Akte, Formulare): siehe offene Entscheidung 6 (Empfehlung: Anmeldung als Sheet bzw. Panel **über** der Seite, damit die Eingaben bleiben).

## 4. Konto

- Seite „Konto“ (`titleXL`), eine `card` (Haarlinie, Radius 12): oben `Avatar` 56 dp (Initialen), daneben Name (`title`, Condensed 24/28) und Praxis (`secondary`, `text2`). Darunter drei Infozeilen (56 dp, nicht tippbar, kein Chevron): **Name**, **Praxis**, **E-Mail** (Label `secondary`, Wert `bodyStrong`, bricht um; Screenreader „Name, Anna Meyer“).
- Darunter `SecondaryButton` „Abmelden“ mit `logOut` (48 dp; Handy voll breit, Rechner 200 dp breit, linksbündig). **Ohne Rückfrage**; danach die Anmeldung ohne Hinweis.
- Zustände: Laden (Platzhalter in `raised` ≤ 300 ms, dann Ring und „Konto wird geladen“), Fehler (`NoticeCard error` „Konto konnte nicht geladen werden“, „Nochmal versuchen“); kein Leerzustand. Abmelden offline gelingt lokal.
- **Ein Thema-Umschalter** (`Segmented` System · Hell · Dunkel) steht **nicht** hier, bis entschieden ist (offene Entscheidung 3).

## 5. Platzhalter: Chats und Übungen

- **Chats:** Seite „Chats“, darunter `NoticeCard info` voller Breite (Symbolfeld 32 dp `chat`): Titel „Chats kommen später“, Text „Nachrichten an Patienten sind in dieser Version noch nicht möglich.“ **Ohne Manny, ohne Aktion** (Abweichung von Brief v3 8: Manny gehört in die Patienten-App; der Physio sieht ihn nirgends).
- **Übungen:** Seite „Übungen“, `NoticeCard info` (Symbol `dumbbell`): Titel „Der Übungs-Baukasten kommt später“, Text „Beim Bearbeiten eines Plans kannst du schon Übungen aus dem Katalog und aus deiner Praxis hinzufügen.“ Ohne Aktion (offene Entscheidung 1).
- Beide Seiten sind in Leiste und Seitenleiste erreichbar und tragen eine Überschrift Ebene 1.

## 6. Patientenliste

### 6.1 Aufbau Handy (Skizze 390 × 844)
```
 Patienten                         titleXL                [↻ 48] Liste aktualisieren
 12 Patienten · 2 mit Warnzeichen  secondary (Zahlen Condensed 18)
 (12)
 [ Meine Patienten | Praxis ]      Segmented, Radiogruppe, Breite voll
 (12)
 [🔍 Name eingeben            ✕ ]  Suchfeld 48, Radius 10, raised; ✕ nur mit Text, 48 dp
 (8)
 ┌────────────────────────────────┐ Zeile, mindestens 64 dp, Trennlinie Haarlinie
 │ (JK) Jonas Keller            › │ Avatar 40 dp raised, Name bodyStrong
 │      Kreuzband · Phase 2       │ secondary
 │      Letzter Termin vor 3 Tagen│ meta, text2
 │      [⚑ Warnzeichen: Schmerz hoch] │ WarnMarker (nur bei offenem Warnzeichen)
 └────────────────────────────────┘
 …
 [          Neuer Patient         ]  PrimaryButton 56, fest über der Leiste (8 dp Abstand)
 BottomNav
```
- **Reiter** (`Segmented`, Rolle Radiogruppe, Pfeiltasten wechseln): „Meine Patienten“ (Hauptphysio = ich) und „Praxis“ (alle der Praxis). Zustand bleibt beim Zurückkehren erhalten; Standard „Meine Patienten“.
- **Untertitel:** „N Patienten“ bzw. „1 Patient“ des gewählten Reiters, bei offenen Warnzeichen „· M mit Warnzeichen“; Zahlen in Condensed 18/20 (Signatur).
- **Zeile (`PatientRow`):** Avatar (Initialen aus Vor- und Nachname, nur Vorname: ein Buchstabe, **eine Farbe für alle**), Name `bodyStrong` (Vorname Nachname; Umbruch statt Kürzen), Zeile 2 „Verletzung · Phase“ (`secondary`; ohne Phase „Verletzung · ohne Phase“), Zeile 3 „Letzter Termin vor N Tagen“ / „heute“ / „gestern“ / „Noch kein Termin“ (`meta`, `text2`), im Reiter Praxis zusätzlich Zeile „Hauptphysio: Name“ (oder „du“, „Kein Hauptphysio“; `meta`, `text2`), zuletzt der `WarnMarker`. Rechts Chevron 20 dp. Die ganze Zeile ist **ein** Ziel (≥ 64 dp hoch, 48 dp Mindestbreite), öffnet die Patientenseite (Abschnitt 8).
- **Status eingeladener Patienten:** statt Phase und Termin ein `StatusChip` mit Symbol und Wort: „Eingeladen“ (`clock`) oder „Code abgelaufen“ (`alertTriangle`, neutral, kein Rot); der Chip steht in Zeile 2.
- **Sortierung** (Annahme, offene Entscheidung 5): Patienten mit offenem Warnzeichen zuerst, dann Nachname, dann Vorname (Deutsch, ohne Groß-/Kleinschreibung); Patienten ohne Nachnamen nach Vorname.
- **Warnmarker:** erscheint in **beiden** Reitern, wenn mindestens ein Warnzeichen offen ist (`seen_at` leer). Text „Warnzeichen: “ plus die **verschiedenen Gründe** durch Komma getrennt: „Schmerz hoch“, „Schmerz gestiegen“, „Schwellung stark“, „Stimmung niedrig“ (Wortlaute **[Vorschlag]**, Reihenfolge fest wie hier). Mehrere Warnzeichen mit gleichem `trigger_checkup_id` und Grund `mood_low_streak` zählen **eine** Meldung (Plan 6.9). Der Marker nennt **keine Zahl und keinen Messwert**. Er ist kein Knopf; er steht in der Zeile und wird mit ihr gelesen. Bis L7 verschwindet der Marker nicht (`mark_warnings_seen` gehört zu L7).
- **Neuer Patient:** `PrimaryButton` am Handy **fest unten** über der Leiste. Ab 130 % Schrift steht er am **Ende des Scrollinhalts**; bei geöffneter Tastatur (Suche) ist er ausgeblendet.

### 6.2 Aufbau Rechner (Skizze 1280 × 800, Tabellenform ab 1024 dp und Schrift < 130 %)
```
 Patienten                                              [ Neuer Patient ]  (PrimaryButton 56, oben rechts)
 12 Patienten · 2 mit Warnzeichen
 [ Meine Patienten | Praxis ]  [🔍 Name eingeben ✕]  [↻ Liste aktualisieren]
 ──────────────────────────────────────────────────────────────────────
 Patient            Verletzung · Phase   Letzter Termin   Warnzeichen            Hauptphysio    (meta, text2, 40 dp)
 (JK) Jonas Keller  Kreuzband · Phase 2  vor 3 Tagen      [⚑ Schmerz hoch]       Anna Meyer     ›   64 dp
```
- Spalten: Patient 280 (Avatar 40 + Name), Verletzung · Phase (flex), Letzter Termin 160, Warnzeichen 240 (Marker mit Kurztext **ohne** Präfix „Warnzeichen: “ im Marker, der Spaltenkopf trägt das Wort; der Screenreader liest „Warnzeichen: …“), Hauptphysio 160 (nur Reiter Praxis), Chevron 48. Zahlen und Datumsangaben linksbündig (keine Spalte mit Zahlen).
- **Zwischen 840 und 1023 dp** (und ab 130 % Schrift) gilt die Handy-Zeile ohne Tabellenkopf, in der Spalte mit höchstens 640 dp; „Neuer Patient“ steht oben rechts neben dem Titel.
- **Hover:** Zeile `raised`; **Fokus:** Ring 3 dp um die Zeile; **Enter/Leertaste** öffnet. Die Tabelle trägt Listen-Semantik; jede Zeile hat **ein** zusammengesetztes Label „Jonas Keller, Kreuzband, Phase 2, letzter Termin vor 3 Tagen, Warnzeichen: Schmerz hoch, Hauptphysio Anna Meyer“.

### 6.3 Suche
- Findet im **geladenen Bestand des gewählten Reiters** nach Vor- und Nachname, ohne Groß-/Kleinschreibung, Teilwörter, während des Tippens (kein Senden). Label „Patient suchen“ (Platzhalter „Name eingeben“ als Zusatz, nie als einziges Label).
- Ansage der Trefferzahl höflich, 400 ms nach der letzten Eingabe: „3 Treffer“, „Keine Treffer“.
- **Hinweis auf den anderen Reiter [Vorschlag]:** Findet die Suche im gewählten Reiter nichts, im anderen aber Treffer, steht in der Leerkarte der Satz „Im anderen Reiter gibt es N Treffer.“ mit `SecondaryButton` „In Praxis suchen“ bzw. „In Meine Patienten suchen“.
- Esc leert das Feld (Rechner); Fokus bleibt im Feld.

### 6.4 Zustände

| Zustand | Darstellung |
|---|---|
| Laden | fünf statische Platzhalterzeilen in `raised` (Form der Zeile) ≤ 300 ms, danach Ring und Text „Patienten werden geladen“ (Live-Region) |
| Leer, Reiter „Meine Patienten“ | `NoticeCard info` (Symbol `users`): „Noch keine eigenen Patienten“, „Hier stehen die Patienten, bei denen du Hauptphysio bist.“; hat die Praxis Patienten: `SecondaryButton` „Praxis ansehen“ |
| Leer, Reiter „Praxis“ | `NoticeCard info`: „Noch keine Patienten“, „Lege den ersten Patienten an.“ (ohne Aktion, der Knopf „Neuer Patient“ steht daneben) |
| Keine Treffer | `NoticeCard info`: „Keine Treffer“, „Zu „{Suche}“ gibt es hier keinen Patienten.“ plus Satz und Knopf nach 6.3 |
| Fehler | `NoticeCard error`: „Patienten konnten nicht geladen werden“, `SecondaryButton` „Nochmal versuchen“ (Suchtext bleibt) |
| Offline | `NoticeCard error` mit `wifiOff`: „Keine Verbindung“, „Prüfe deine Internetverbindung.“, „Nochmal versuchen“ |
| Mit Warnzeichen | Zeilen mit `WarnMarker`; Untertitel mit Zahl |
| Aktualisieren | Knopf `sync` (48 dp, Label „Liste aktualisieren“); beim Laden dreht der Ring im Knopf; die Liste bleibt sichtbar; beim Rückkehren auf die Seite lädt sie neu (Annahme) |

## 7. Neuer Patient in 30 Sekunden (PB-E, Plan 6.6)

### 7.1 Formular (Vollbild am Handy ohne Leiste; am Rechner Seite mit Seitenleiste, Formular in `card` 480 dp, links oben)
```
 [←] Neuer Patient                    SheetTitleBar-artig: Zurück 48, Titel title (Condensed 24/28), Ebene 1
 (16)
 Vorname                              Label meta, Pflichtmarke im Label: „Vorname“ (Pflicht per Hinweiszeile, kein Stern allein)
 [____________________________]       Eingabe 48, Fokus beim Öffnen
 (12)
 Verletzung
 [____________________________]       Hinweis (Platzhalter) „z. B. Kreuzband“
 Aus der Vorlage übernommen           secondary, nur wenn automatisch gefüllt
 (12)
 Plan-Vorlage              Keine  ›   SettingsRow 56 dp, Wert rechts
 (16)
 Gib einen Vornamen und eine Verletzung ein oder wähle eine Vorlage.   secondary, text2 (nur solange ungültig)
 [            Anlegen             ]    PrimaryButton 56, fest unten (Handy) bzw. unter dem Formular (Rechner)
```
- **Pflicht:** Vorname **und** (Verletzung **oder** Vorlage). Nachname, Bezugsdatum und alles Weitere stehen **nicht** im Formular (PB-8; offene Entscheidung 9).
- **Zielgröße 30 s:** Pflichtangaben = 2 Felder, **ein Tipp bis zum QR-Code** (nur „Anlegen“; auf dem Rechner alternativ Enter im letzten Feld). Mit Vorlage kommen zwei Tipps dazu (Zeile, Auswahl).
- **„Anlegen“** ist deaktiviert (fokussierbar, Deaktiviert-Stil), solange ungültig; die Hinweiszeile darüber ist sichtbar und gehört zum Knopf (`describedBy`). Ein Leerzeichen allein zählt nicht als Eingabe.
- **Vorlage wählen** (`FormPanel`, Abschnitt 1.3, Titel „Plan-Vorlage“): Radiogruppe (`ChoiceRow`), erste Zeile „Ohne Vorlage“ mit Zusatz „Leerer Plan“, dann Gruppe „Beispiele von CuraOne“, dann „Deine Praxis“. Je Zeile Name (`bodyStrong`), Zeile 2 `secondary` „Kreuzband · 3 Phasen · 14 Übungen“, Beispiele mit `InfoChip` „Beispiel“. Leere Gruppe wird nicht gezeigt. Tipp wählt **und schließt** (kein Extra-Bestätigen). Wahl füllt „Verletzung“ mit dem `injury_label` der Vorlage, **nur wenn das Feld leer ist oder noch den Vorlagenwert trägt**; eigene Eingaben werden nie überschrieben. Die Zeile „Plan-Vorlage“ zeigt danach den Namen.
- **Zustände Vorlagen:** Laden (Platzhalter im Panel), leer (nur „Ohne Vorlage“, keine Karte), Fehler (`NoticeCard error` im Panel „Vorlagen konnten nicht geladen werden“ + „Nochmal versuchen“; „Anlegen“ ohne Vorlage bleibt möglich).

### 7.2 Speichern
| Zustand | Darstellung |
|---|---|
| Speichern läuft | Knopf „Wird angelegt“ mit Ring; Felder schreibgeschützt; **kein zweiter Aufruf**; Live-Region „Patient wird angelegt“ |
| Fehler (Server) / offline | `NoticeCard error` über dem Formular: „Patient konnte nicht angelegt werden“ bzw. „Keine Verbindung“, „Deine Eingaben bleiben erhalten.“, `SecondaryButton` „Nochmal versuchen“ (gleiche Anfrage, Plan 6.6); Fokus auf die Karte. Ändert der Physio eine Eingabe, gilt der nächste Versuch als neue Anfrage (Technik) |
| Erfolg | Seite wechselt auf die **Zugangsanzeige** (7.3); Fokus auf deren Überschrift, Ansage „Zugang für Jonas. Code …“ nicht vorlesen (Code nur auf Nachfrage per Fokus) |

### 7.3 Zugangsanzeige (`AccessTile`; Moment dieser Lieferung)
Gilt auch für „Neuen Code erzeugen“ (Abschnitt 8.3); Titel dort „Neuer Code für Jonas“.
```
 Zugang für Jonas                      titleXL, Ebene 1 (Handy ohne Leiste, Zurück 48 oben)
 Jonas scannt den QR-Code mit der CuraOne-App oder öffnet den Link.      body, text2
 (16)
 ┌──────────────────────────┐          weiße Kachel 264 × 264 dp (#FFFFFF in jedem Thema), Radius 12, Haarlinie
 │     QR-Code ≥ 212 dp     │          Ruhezone ≥ 4 Module (≥ 26 dp) innerhalb der Kachel, Schwarz auf Weiß
 └──────────────────────────┘
 Code                                  meta, text2
 K7M2Q-9XH4T                           Condensed 28/32 (Signatur), text1, wählbar/kopierbar, Buchstaben mit Abstand 2 dp
 Gültig bis 4. Jan. 2027, einmal einlösbar.            secondary, text2
 Link                                  meta
 https://…/?einladung=K7M2Q-9XH4T      secondary, wählbar, bricht um
 (16)
 [          Teilen           ]         PrimaryButton 56 (nur wenn das System teilen kann)
 [   Link kopieren   ]                 SecondaryButton 48 (Symbol copy); Snackbar „Link kopiert“
 [        Fertig        ]              TextButton 48
 Der Code wird nur jetzt angezeigt. Später kannst du einen neuen Code erzeugen.   secondary, text2
```
- **Kachel:** immer weiß, kein Rahmen-Verlauf, **kein Logo im Code**, kein Rahmen aus Moos. Auf 320 dp passt sie (288 dp verfügbar). **200 % Schrift:** Kachel bleibt 264 dp; Text darunter bricht um.
- **Teilen:** System-Teilen (SMS, Mail, Messenger), im Browser Web-Share; **fehlt** beides, entfällt „Teilen“ und „Link kopieren“ wird `PrimaryButton`. Der Freitext des Teilens ist der Link allein (Wortlaut Abschnitt 11 **[Vorschlag]**).
- **Code und Link** sind per Tastatur fokussierbar (Auswahl, Strg+C) und werden vom Screenreader gelesen („Code, K 7 M 2 Q Strich 9 X H 4 T“ als Buchstabenfolge).
- **Fertig** und Zurück führen auf die Patientenliste (Reiter „Meine Patienten“), ohne Rückfrage; nichts geht verloren, weil später ein neuer Code erzeugt werden kann (offene Entscheidung 8).
- **Eingelöst, abgelaufen:** nicht auf dieser Seite, sondern als Status auf der Patientenseite (8.2) und in der Liste (6.1).

## 8. Patientenseite (Grundgerüst L6)

Ziel eines Tipps auf eine Zeile der Liste. L7 baut darauf die Übersicht mit Kacheln; **in L6 ist die Seite bewusst schlank**: Kopf-Karte und vier Zeilen. Die Kopf-Karte entspricht der aus Brief v3 13 **ohne** den Link „Historie“; der Platz für die Kacheln bleibt **leer, ohne Platzhalter**.

### 8.1 Aufbau (Handy, Skizze 390 × 844, mit Leiste)
```
 [←] Patienten                          Zurück-Zeile 48 (Label = Name der Vorseite), Fokus-Anfang
 Jonas Keller                           titleXL, Ebene 1
 Kreuzband · Woche 5 · Phase 2          secondary
 Letzter Termin vor 3 Tagen             secondary, text2
 [✓ Verbunden] [⚑ Warnzeichen: Schmerz hoch]     StatusChip / WarnMarker
 (16)
 ┌ card ───────────────────────────────┐
 │ Plan                                  ›│  Zeile 56+ (heading, secondary „3 Phasen · 14 Übungen“)
 │ Akte                                  ›│  „2 Behandler · 3 Termine · 4 Einträge“
 │ Hauptphysio                           ›│  Wert „Anna Meyer (du)“
 └─────────────────────────────────────┘
 ┌ card ───────────────────────────────┐
 │ Zugang                                 │  heading
 │ Verbunden seit 12. Dez.                │  secondary (oder Eingeladen/abgelaufen)
 │ [  Neuen Code erzeugen  ]              │  SecondaryButton 48
 └─────────────────────────────────────┘
```
- **Rechner (ab 1024 dp, < 130 %):** Kopf-Karte volle Breite; darunter zwei Spalten (links Karte „Plan, Akte, Hauptphysio“, rechts Karte „Zugang“); darunter bleibt Platz für L7. Zwischen 840 und 1023 dp eine Spalte.
- **„Woche N“:** aus dem Bezugsdatum der aktiven Verletzung; **Phase:** aktuelle Phase des Plans; fehlt sie „ohne Phase“. Namen und Verletzung bleiben ohne Kürzen (Umbruch).
- **Plan-Zeile:** Wert `secondary` „N Phasen · M Übungen“, bei leerem Plan „Noch keine Übungen“; Tipp öffnet den Plan-Editor (Abschnitt 9). **Akte-Zeile:** „N Behandler · N Termine · N Einträge“, leer „Noch nichts eingetragen“; öffnet die Akte (Abschnitt 10).
- **Warnmarker:** gleicher `WarnMarker` wie in der Liste, **kein** Detail, kein Knopf (Details sind L7).
- **Status-Chip** (Symbol + Wort): „Verbunden“ (`checkCircle` in `leadText`), „Eingeladen“ (`clock`), „Code abgelaufen“ (`alertTriangle`), „Zugang gelöscht“ (`lock`).
- **Zustände:** Laden (Platzhalter ≤ 300 ms, dann Ring „Patient wird geladen“), Fehler (`NoticeCard error` „Patient konnte nicht geladen werden“ + „Nochmal versuchen“), nicht gefunden bzw. kein Zugriff (`NoticeCard info` „Patient nicht gefunden“, „Der Patient gehört nicht zu deiner Praxis oder wurde entfernt.“, Aktion „Zur Liste“).

### 8.2 Zugang (Karte)
| Status | Text (`secondary`) | Aktion |
|---|---|---|
| Eingeladen | „Eingeladen. Der Code gilt bis {Datum}.“ | „Neuen Code erzeugen“ |
| Code abgelaufen | „Der Code ist am {Datum} abgelaufen.“ | „Neuen Code erzeugen“ |
| Verbunden | „Verbunden seit {Datum}.“ | „Neuen Code erzeugen“ |
| Zugang gelöscht (Patient hat „Alles löschen“ genutzt) | „Der Patient hat seinen Zugang gelöscht.“ | keine (Annahme, siehe 13) |

### 8.3 „Neuen Code erzeugen“
- Öffnet `CuraDialog` (Radius 12, opak, Abbrechen zuerst fokussiert, Hauptaktion `ink`):
  - Titel „Neuen Code erzeugen?“
  - Text bei **Eingeladen/abgelaufen:** „Der bisherige Code wird ungültig. Du bekommst einen neuen Code zum Weitergeben.“
  - Text bei **Verbunden:** „Der bisherige Code wird ungültig und das bisherige Gerät verliert den Zugang. Der Patient meldet sich mit dem neuen Code neu an.“
  - Aktionen: `PrimaryButton` „Neuen Code erzeugen“, `TextButton` „Abbrechen“.
- Danach die **Zugangsanzeige** (7.3) mit Titel „Neuer Code für Jonas“. Läuft die Anfrage: Knopf „Wird erzeugt“ mit Ring im Dialog; Fehler: `NoticeCard error` im Dialog, „Nochmal versuchen“, Dialog bleibt. **Der alte Code wird nie angezeigt** (nur ein Hash liegt vor).

### 8.4 Hauptphysio ändern
- Zeile „Hauptphysio“ → `FormPanel` „Hauptphysio ändern“: Satz „Alle Physios deiner Praxis sehen den Patienten weiter.“ (`secondary`), Radiogruppe der Physios der Praxis (`ChoiceRow`: Name, bei dir „du“; aktuell Gewählter mit „Aktuell“), `PrimaryButton` „Speichern“ (aktiv bei geänderter Wahl).
- Erfolg: Panel schließt, Zeile zeigt den neuen Namen, `CuraSnackbar` „Hauptphysio geändert“ mit **„Rückgängig“**; Fokus auf die Zeile. Verschwindet der Patient dadurch aus „Meine Patienten“, ist das in der Liste beim nächsten Anzeigen so (kein Hinweis nötig).
- Fehler: `NoticeCard error` im Panel „Hauptphysio konnte nicht geändert werden“ + „Nochmal versuchen“. Keine Physios geladen: Ladezustand im Panel; Fehler wie oben.

## 9. Plan-Editor (P-3, PB-6, E-30)

### 9.1 Ort und Rahmen
- Route aus der Patientenseite. **Vollbild-Seite** (Handy ohne Leiste; Rechner mit Seitenleiste). Kopf: Zurück 48, Titel „Plan“ (`titleXL`, Ebene 1), Untertitel „Jonas Keller · Kreuzband“ (`secondary`), rechts Marker „Nicht gespeichert“ (`InfoChip` mit `edit` und Wort) solange es Änderungen gibt.
- **Speichern:** am Handy `PrimaryButton` „Speichern“ **fest unten** (56; ab 130 % Schrift am Ende des Inhalts); am Rechner **oben rechts im Kopf** (und `Strg`/`Cmd` + `S` **[Vorschlag]**, nie einziger Weg). Der Knopf ist deaktiviert (fokussierbar), solange nichts geändert ist.
- **Zusammenfassung** unter dem Kopf (eine Zeile `secondary`): „3 Phasen · 14 Übungen“ (Zahlen Condensed 18/20).
- **Zurück/Wegnavigieren mit Änderungen:** `DiscardDialog` „Änderungen verwerfen?“, Text „Der Plan hat Änderungen, die noch nicht gespeichert sind.“, `PrimaryButton` „Verwerfen“, `TextButton` „Weiter bearbeiten“ (Anfangsfokus). Gilt für Zurück, Seitenleiste, Browser-Zurück; beim Schließen des Browser-Tabs der Standarddialog des Browsers **[Vorschlag]**.

### 9.2 Phasen und Positionen (Handy, Skizze 390 × 844)
```
 [←] Plan                                   Nicht gespeichert
 Jonas Keller · Kreuzband
 3 Phasen · 14 Übungen
 ┌ PlanPhaseSection (card, Radius 12) ───────────────┐
 │ 1  Aufbau            [▶ aktuelle Phase]   [✎ 48] │  Nummer Condensed 28 (rowLabel), Titel title, Chip in leadText
 │    6 Wochen · 5 Übungen                           │  secondary
 │ ─────────────────────────────────────────────── │
 │ ⠿  Kniebeuge am Stuhl                          › │  PlanItemRow, min. 64: Griff 48 | Text | Chevron 48
 │    3 × 12 Wdh. · Pause 60 s · ca. 6 Min           │  secondary
 │    [Ab 12. Jan.]                                  │  InfoChip (nur bei „vorbereitet“)
 │ ⠿  Wadenheben (leichtere Variante)             › │
 │ …                                                 │
 │ [ + Übung hinzufügen ]                            │  SecondaryButton 48
 └───────────────────────────────────────────────────┘
 [ + Phase hinzufügen ]                              SecondaryButton 48
 [            Speichern            ]                 fest unten
```
- **Phasen-Kopf:** Nummer (Condensed 28, Signatur), Titel `title`, darunter „N Wochen · M Übungen“; rechts der Marker „aktuelle Phase“ (`play` 16 dp und Wort, `leadText`, **nur** bei der aktuellen Phase, nie nur Farbe) und der Knopf „Phase bearbeiten“ (`edit`, 48). Der Kopf ist `bodyStrong`-Überschrift Ebene 2 (Screenreader „Phase 1, Aufbau, 6 Wochen, aktuelle Phase“).
- **`PlanItemRow` (Zeile, ≥ 64 dp):** Ziehgriff `grip` 48 × 48 links; Text: Name `bodyStrong`, Zeile 2 `secondary` mit den gesetzten Werten, **nur gesetzte** („3 × 12 Wdh.“, „3 × 30 s“, „7,5 kg“, „Pause 60 s“, „ca. 6 Min“); Zeile 3 Chips: Freischaltung „Ab 12. Jan.“ bzw. „Mit Phase 3“ (nur bei vorbereitet), „Leichtere Variante von {Name}“ (bei Varianten) bzw. „Leichtere Variante: {Name}“ (bei der Basisübung); rechts Chevron 20 dp als Ende der Zeile (Hit 48). Tipp auf Text oder Chevron öffnet die **Position** (9.3). Leichtere Varianten stehen eingerückt (16 dp) direkt unter ihrer Basisübung, wenn sie in der Phase benachbart sind; sonst an ihrer Stelle mit Chip.
- **„ca. N Min“:** immer aus der vorhandenen Schätzfunktion (`estimateMinutes`, Plan 8.4), keine zweite Rechnung.
- **Fehlerzeile:** Rand 2 dp `error`, Symbol `alertTriangle` und kurzer Fehlertext in Zeile 3 (z. B. „Sätze: Zahl größer als 0“); nie nur Farbe.
- **Reihenfolge ohne Geste:** Der **Ziehgriff** ermöglicht Ziehen (Touch und Maus) **und** Tastatur: Fokus auf dem Griff, Leertaste greift, Pfeil hoch/runter verschiebt, Leertaste setzt ab, Esc bricht ab; zusätzlich **Alt + Pfeil hoch/runter** auf der Zeile **[Vorschlag]**. Außerdem stehen „Nach oben“ und „Nach unten“ als `SecondaryButton` mit `arrowUp`/`arrowDown` **in der Position** (9.3) und **ab 1024 dp in der Zeile** (zwei Knöpfe 48 neben dem Griff); der Screenreader bietet beide als Aktionen der Zeile. Jede Verschiebung wird angesagt („Kniebeuge, Position 2 von 5 in Phase 1“). Verschieben **in eine andere Phase** geschieht über das Feld „Phase“ in der Position.
- **Phase bearbeiten** (`FormPanel` „Phase“): Titel (Pflicht), „Geplante Wochen“ (Zahl, 1 bis 52), Zeile „Aktuelle Phase“ als Schalter-Zeile (genau eine Phase ist aktuell; Schalten an setzt die andere zurück; der Schalter der aktuellen Phase ist nicht abschaltbar, Hinweis „Wähle eine andere Phase als aktuell“), „Nach oben“ und „Nach unten“ (Reihenfolge der Phasen), „Phase löschen“ (`SecondaryButton`, neutral).
- **Phase löschen:** `CuraDialog` „Phase löschen?“, Text „Die {N} Übungen dieser Phase werden aus dem Plan entfernt. Bisherige Ergebnisse des Patienten bleiben erhalten.“, `PrimaryButton` „Phase löschen“ (`ink`), `TextButton` „Abbrechen“ (Anfangsfokus). Ist es die aktuelle Phase, danach Zustand „aktuelle Phase fehlt“ (9.5).
- **„Phase hinzufügen“:** neue Phase am Ende, Titel leer, 4 Wochen **nicht vorbelegt**; das Panel „Phase“ öffnet sich sofort mit Fokus im Titel. Ist es die erste Phase des Plans, ist sie automatisch aktuell.
- **Leerer Plan:** `NoticeCard info` (Symbol `dumbbell`): „Der Plan hat noch keine Phase“, „Lege eine Phase an und füge Übungen hinzu.“, Aktion „Phase hinzufügen“.
- **Leere Phase:** Zeile `secondary` „Noch keine Übungen in dieser Phase“ über „Übung hinzufügen“.

### 9.3 Position (`FormPanel` „Übung im Plan“, Titel = Name der Übung)
Reihenfolge der Felder von oben nach unten:
1. **Reihenfolge:** zwei `SecondaryButton` „Nach oben“ / „Nach unten“ (am Anfang bzw. Ende der Phase deaktiviert mit Text im Label), nebeneinander, ab 130 % Schrift untereinander.
2. **Sätze**, **Wiederholungen**, **Dauer je Satz** (Sekunden), **Gewicht** (kg, Dezimalkomma), **Pause** (Sekunden): numerische Felder 48 dp mit Einheit im Label; je zwei nebeneinander ab 360 dp Breite und < 130 % Schrift, sonst untereinander. **Leer = nicht vorgegeben** (Hinweiszeile „Leer lassen, wenn nichts vorgegeben ist“); Wert muss > 0 sein (Fehler „Zahl größer als 0“). Darunter die Zeile „Dauer: ca. 6 Min“ (`secondary`, aus `estimateMinutes`, wird beim Tippen aktualisiert, nicht als Live-Region).
3. **Belastungshinweis:** mehrzeiliges Feld (3 Zeilen), optional.
4. **Phase:** `SettingsRow`-artige Zeile „Phase“ mit Wert („1 · Aufbau“) → Auswahl-Sheet (Radiogruppe der Phasen); Wechsel hängt die Position ans Ende der Zielphase an.
5. **Freischaltung** (PB-6): dreiteilige Wahl als Kacheln (`StepScale`-Optik, Rand `control`, gewählt Rand 3 dp `text1` plus Haken-Feld plus „Ausgewählt: …“): **„Ab sofort“** · **„Ab Datum“** · **„Mit Phase“**. „Ab Datum“ zeigt darunter das Feld „Datum“ (`showCuraDatePicker`, Pflicht), „Mit Phase“ das Feld „Phase“ (Auswahl der Phasen des Plans, Pflicht). Erklärtext darunter (`secondary`): „Ab sofort sieht der Patient die Übung sofort. Bei Datum oder Phase ist sie vorbereitet und erscheint später.“
6. **Rolle** (E-30): Radiogruppe „Normale Übung“ · „Leichtere Variante von …“. Die zweite zeigt ein Feld „Basisübung“ (Auswahl der **normalen** Übungen derselben Phase, Pflicht). Erklärtext: „Leichtere Varianten stehen nicht auf Heute. Der Patient sieht sie nur, wenn er in der Session Schmerz meldet.“ Bei der Basisübung steht (nur lesend) „Leichtere Variante: {Name}“.
7. **„Übung entfernen“** (`SecondaryButton`, neutral) unten → `CuraDialog` „Übung entfernen?“, Text „Die Übung wird aus dem Plan genommen. Bisherige Ergebnisse des Patienten bleiben erhalten.“; hat sie eine leichtere Variante: Zusatz „Die leichtere Variante „{Name}“ wird zu einer normalen Übung und erscheint dann auf Heute.“ (offene Entscheidung 10); Aktionen „Übung entfernen“ / „Abbrechen“ (Anfangsfokus).
- Änderungen im Panel gelten **sofort im Entwurf** des Plans (kein eigener Speichern-Knopf im Panel); „Fertig“ (`PrimaryButton`, am Handy fest im Sheet, am Rechner im Panel) schließt. **Speichern** des Plans geschieht ausdrücklich über den Seitenknopf. Schließen des Panels braucht daher keinen Verwerfen-Dialog.
- Beschreibung und Bilder der Übung stehen **nicht** in der Position (L8); die Titelzeile trägt nur den Namen.

### 9.4 Übung hinzufügen (Katalog)
- **Handy:** `FormPanel` „Übung hinzufügen“ (Sheet): Suchfeld (Label „Übung suchen“), darunter die Liste **Katalog und Praxis**: Zeile 64 dp, Name `bodyStrong`, Zeile 2 `secondary` „Material · Ort“ (soweit vorhanden), Beispiele mit `InfoChip` „Beispiel“. Tipp **fügt hinzu** (am Ende der Ziel-Phase, Werte aus den Übungs-Vorgaben vorbelegt, Annahme), schließt das Sheet und zeigt `CuraSnackbar` „{Name} hinzugefügt“ mit **„Rückgängig“**; der Fokus geht auf die neue Zeile (Ansage „Kniebeuge zu Phase 1 hinzugefügt, Position 4“).
- **Rechner ab 1024 dp:** der Katalog steht **dauernd in der rechten Spalte** (8.6); oben „Hinzufügen zu“ mit Auswahl der Ziel-Phase (Standard: aktuelle Phase bzw. zuletzt benutzte), jede Zeile hat einen Knopf „Hinzufügen“ (`SecondaryButton` mit `plus`, 48).
- **Zustände:** Laden (Platzhalter, dann Ring „Übungen werden geladen“), leer („Noch keine Übungen“, `NoticeCard info`), keine Treffer („Keine Treffer“), Fehler (`NoticeCard error` „Übungen konnten nicht geladen werden“ + „Nochmal versuchen“).

### 9.5 Zustände des Editors

| Zustand | Darstellung |
|---|---|
| Laden | Platzhalter (Abschnittsform) ≤ 300 ms, dann Ring und „Plan wird geladen“ |
| Fehler beim Laden / offline | `NoticeCard error` „Plan konnte nicht geladen werden“ bzw. „Keine Verbindung“ + „Nochmal versuchen“ |
| Leer | siehe 9.2 (Plan ohne Phase) |
| Ungespeichert | Marker „Nicht gespeichert“; Speichern aktiv |
| Validierungsfehler | nach „Speichern“ **`ValidationSummary`** (`NoticeCard error`, Titel „Der Plan lässt sich noch nicht speichern“, darunter je Fehler eine Zeile als `TextButton` mit Ort und Feld: „Phase 2, Titel: fehlt“, „Kniebeuge in Phase 1, Sätze: Zahl größer als 0“, „Wadenheben in Phase 1, Freischaltung: Datum fehlt“); Tipp springt zum Feld und öffnet bei Bedarf das Panel; Fokus beim Erscheinen auf den Titel der Karte; dieselben Fehler stehen **inline** am Feld (Text + `alertTriangle`) |
| Aktuelle Phase fehlt | `ValidationSummary`-Zeile „Wähle eine aktuelle Phase“; im Phasenkopf fehlt der Marker bei allen; Ziel: Phase-Panel |
| Speichern läuft | Knopf „Wird gespeichert“ mit Ring; Eingaben gesperrt (lesbar); Live-Region „Plan wird gespeichert“ |
| Gespeichert | `CuraSnackbar` „Gespeichert“ (ohne Rückgängig), Marker „Nicht gespeichert“ weg, Speichern wieder deaktiviert; Fokus bleibt am Knopf |
| Konflikt (Version) | `NoticeCard error`: „Der Plan wurde inzwischen geändert“, „Ein anderer Physio oder ein anderes Fenster hat den Plan gespeichert. Lade ihn neu, um weiterzuarbeiten. Deine Änderungen gehen dabei verloren.“, `SecondaryButton` „Neu laden“ → `DiscardDialog` „Änderungen verwerfen?“ (offene Entscheidung 7) |
| Abgeschlossen (nur lesen) | `NoticeCard info`: „Dieser Plan ist abgeschlossen“, „Die Verletzung ist abgeschlossen. Du kannst den Plan nur ansehen.“; Griffe, Hinzufügen, Löschen, Speichern entfallen; Zeilen öffnen die Position **schreibgeschützt** |
| Fehler beim Speichern / offline | `NoticeCard error` über dem Plan: „Plan konnte nicht gespeichert werden“ bzw. „Keine Verbindung“, „Deine Änderungen bleiben erhalten.“, „Nochmal versuchen“ |

### 9.6 Rechner ab 1024 dp (Skizze 1280 × 800, Inhalt 1040 dp neben der Seitenleiste)
```
 Plan                                   Nicht gespeichert   [ Speichern ]
 Jonas Keller · Kreuzband · 3 Phasen · 14 Übungen
 ┌ Plan (flex, ca. 616 dp) ──────────────┐  ┌ Übungen (400 dp) ─────────────┐
 │ 1 Aufbau  ▶ aktuelle Phase        ✎   │  │ Hinzufügen zu  [Phase 1 ▾]    │
 │ ⠿ ↑ ↓  Kniebeuge am Stuhl          ›  │  │ [🔍 Übung suchen            ] │
 │ …                                     │  │ Kniebeuge am Stuhl  [Hinzufügen]│
 │ [+ Phase hinzufügen]                  │  │ …                             │
 └───────────────────────────────────────┘  └───────────────────────────────┘
```
- Linke Spalte flex (Plan, scrollt), rechte Spalte **400 dp** (360 dp bei Fenstern unter 1200 dp), **eigenes Scrollen**; Spaltenabstand 24 dp.
- Die rechte Spalte zeigt **entweder** den Katalog (Standard) **oder** die Position der gewählten Zeile (Titel mit „Zurück zu Übungen“, `TextButton`, 48). Ein Tipp (Enter) auf eine Zeile wählt sie (Fläche `raised`, Balken 3 dp links `text1`) und tauscht die Spalte; Esc in der Spalte kehrt zum Katalog zurück, der Fokus geht auf die Zeile.
- Unter 1024 dp (und ab 130 % Schrift) gilt die Handy-Form mit Sheets bzw. Seitenpanel (840 bis 1023 dp).

## 10. Akte-Pflege (P-4)

### 10.1 Aufbau
- Route aus der Patientenseite. **Vollbild-Seite** (Handy ohne Leiste, Rechner mit Seitenleiste). Kopf: Zurück 48, Titel „Akte“ (`titleXL`, Ebene 1), Untertitel Patientenname. Drei Karten in dieser Reihenfolge, jede `card` mit Überschrift Ebene 2: **Behandler**, **Termine**, **Krankengeschichte**.
- **Rechner ab 1024 dp:** zwei Spalten, links Termine und Behandler übereinander, rechts Krankengeschichte (je flex, Abstand 24); sonst eine Spalte.
- Alle Eingaben über `FormPanel` (Abschnitt 1.3). Jede Karte hat unten „… hinzufügen“ (`SecondaryButton`, `plus`, 48): „Behandler hinzufügen“, „Termin hinzufügen“, „Eintrag hinzufügen“.

### 10.2 Behandler (Felder aus `treaters`: Rolle, Name, Telefon, E-Mail, Adresse, Notiz)
- **Zeile:** Avatar 40 (Initialen), Name `bodyStrong`, Rolle `secondary`, Kontakt als Text (`meta`: Telefon, E-Mail; **keine** Anruf- oder Mail-Aktion), rechts Knopf „Bearbeiten“ (`edit`, 48).
- **Panel „Behandler“:** Rolle (Pflicht, Freitext, Vorschläge als Chips: „Physio“, „Arzt“, „Orthopäde“ **[Vorschlag]**), Name (Pflicht), Telefon, E-Mail, Adresse (mehrzeilig), Notiz (mehrzeilig); „Speichern“; beim Bearbeiten zusätzlich „Behandler löschen“.
- **Löschen:** `CuraDialog` „Behandler löschen?“, „Termine mit diesem Behandler bleiben erhalten, ohne Behandler.“
- Leer: `NoticeCard info` „Noch kein Behandler eingetragen“ (Text wie im Bestand `recordNoTreaters`).

### 10.3 Termine (Felder aus `appointments`: Titel, Datum und Uhrzeit, Ort, Behandler)
- **Zeile:** Symbol `calendar` 20 dp, Titel `bodyStrong`, Zeile 2 `secondary` „Do, 7. Jan. · 10:30“ (Ortszeit des Geräts), Zeile 3 `meta` Ort und Behandler, Herkunft: **Physio-Einträge** tragen „Von deiner Praxis“ und einen Bearbeiten-Knopf (48); **Einträge des Patienten** „Vom Patienten, nur lesen“ mit `lock` ohne Knopf; **Beispiel-Einträge** `InfoChip` „Beispiel“ ohne Knopf. Gruppierung „Kommend“ (aufsteigend) und „Vergangen“ (absteigend, eingeklappt ab 5 Einträgen mit „Alle anzeigen“ **[Vorschlag]**).
- **Panel „Termin“:** Titel (Pflicht), Datum (Pflicht, `showCuraDatePicker`), Uhrzeit (Pflicht), Behandler (Auswahl, optional, „Keiner“), Ort (optional); „Speichern“; beim Bearbeiten „Termin löschen“ → `CuraDialog` „Termin löschen?“, „Der Termin ist danach auch beim Patienten nicht mehr zu sehen.“
- Leer: „Noch keine Termine“.

### 10.4 Krankengeschichte (Felder aus `history_entries`: Art, Titel, Datum, Notiz)
- **Zeile:** Art als `InfoChip` (Wort, z. B. „Befund“, „OP“, „Unfall“), Titel `bodyStrong`, Datum `secondary` (oder „ohne Datum“), Notiz `body` bis zu drei Zeilen (Umbruch bei großer Schrift, keine Ellipsis ab 130 %), Bearbeiten-Knopf 48. Absteigend nach Datum, ohne Datum zuletzt.
- **Panel „Eintrag“:** Art (Pflicht, Freitext mit Vorschlags-Chips „Befund“, „OP“, „Unfall“), Titel (Pflicht), Datum (optional), Notiz (mehrzeilig, optional); beim Bearbeiten „Eintrag löschen“ → Dialog „Eintrag löschen?“, „Der Eintrag ist danach auch beim Patienten nicht mehr zu sehen.“
- Leer: „Noch nichts eingetragen“.

### 10.5 Zustände (alle drei Karten)
| Zustand | Darstellung |
|---|---|
| Laden | Platzhalter je Karte ≤ 300 ms, dann Ring „Akte wird geladen“ |
| Fehler / offline | eine `NoticeCard error` statt der Karten: „Akte konnte nicht geladen werden“ bzw. „Keine Verbindung“ + „Nochmal versuchen“ |
| Speichern | Knopf im Panel „Wird gespeichert“ mit Ring; bei Erfolg schließt das Panel, `CuraSnackbar` „Gespeichert“, Fokus auf die geänderte Zeile |
| Speichern fehlgeschlagen | `NoticeCard error` im Panel, Eingaben bleiben, „Nochmal versuchen“ |
| Löschen | Dialog, danach `CuraSnackbar` „Gelöscht“ (ohne Rückgängig), Fokus auf die Karte |
| Pflichtfeld leer | Fehlertext unter dem Feld („Gib eine Rolle ein“, „Gib einen Namen ein“, „Gib einen Titel ein“, „Wähle ein Datum“) mit Symbol; Speichern aktiv, Prüfung beim Senden |

## 11. Texte (neu in `lib/l10n/strings_physio_de.dart`; ohne „!“, ohne Emoji, Satzschreibung, ohne Punkt hinter Titeln, Labels und Knöpfen; **alle als [Vorschlag] gekennzeichnet, bis freigegeben**)

| Ort | Wortlaut |
|---|---|
| Navigation | „Patienten“, „Übungen“, „Chats“, „Konto“; Gruppenlabel „Hauptnavigation“; „Zum Inhalt springen“; Zusatz „aktuell“ |
| Anmeldung | „Anmelden“, „E-Mail“, „Passwort“, „Passwort anzeigen“, „Passwort verbergen“, „Anmeldung läuft“, „Dein Konto legt deine Praxis an. Eine Registrierung gibt es hier nicht.“, „Gib deine E-Mail-Adresse ein“, „Prüfe die E-Mail-Adresse“, „Gib dein Passwort ein“, „Anmeldung nicht möglich“, „E-Mail oder Passwort stimmen nicht. Prüfe deine Eingaben.“, „Zu viele Versuche“, „Warte einen Moment und versuche es dann noch einmal.“, „Keine Verbindung“, „Zum Anmelden brauchst du eine Internetverbindung.“, „Sitzung abgelaufen“, „Melde dich bitte noch einmal an.“, „Kein Physio-Zugang“, „Dieses Konto hat keinen Zugang zum Physio-Bereich. Wende dich an deine Praxis.“ |
| Konto | „Konto“, „Name“, „Praxis“, „E-Mail“, „Abmelden“, „Konto konnte nicht geladen werden“ |
| Platzhalter | „Chats kommen später“, „Nachrichten an Patienten sind in dieser Version noch nicht möglich.“, „Der Übungs-Baukasten kommt später“, „Beim Bearbeiten eines Plans kannst du schon Übungen aus dem Katalog und aus deiner Praxis hinzufügen.“ |
| Liste | „Patienten“, „N Patienten“ / „1 Patient“, „· M mit Warnzeichen“, „Meine Patienten“, „Praxis“, „Patient suchen“, „Name eingeben“, „Suche leeren“, „Liste aktualisieren“, „Neuer Patient“, „Letzter Termin vor N Tagen“ / „heute“ / „gestern“, „Noch kein Termin“, „Hauptphysio: {Name}“ / „du“ / „Kein Hauptphysio“, „Kreuzband · Phase 2“, „{Verletzung} · ohne Phase“, „Eingeladen“, „Code abgelaufen“, „Warnzeichen: “, Gründe „Schmerz hoch“, „Schmerz gestiegen“, „Schwellung stark“, „Stimmung niedrig“ |
| Liste, Zustände | „Patienten werden geladen“, „Noch keine eigenen Patienten“, „Hier stehen die Patienten, bei denen du Hauptphysio bist.“, „Praxis ansehen“, „Noch keine Patienten“, „Lege den ersten Patienten an.“, „Keine Treffer“, „Zu „{Suche}“ gibt es hier keinen Patienten.“, „Im anderen Reiter gibt es N Treffer.“, „In Praxis suchen“, „In Meine Patienten suchen“, „Patienten konnten nicht geladen werden“, „Keine Verbindung“, „Prüfe deine Internetverbindung.“, „Nochmal versuchen“, „N Treffer“ |
| Neuer Patient | „Neuer Patient“, „Vorname“, „Verletzung“, „z. B. Kreuzband“, „Plan-Vorlage“, „Keine“, „Ohne Vorlage“, „Leerer Plan“, „Beispiele von CuraOne“, „Deine Praxis“, „Beispiel“, „N Phasen · M Übungen“, „Aus der Vorlage übernommen“, „Gib einen Vornamen und eine Verletzung ein oder wähle eine Vorlage.“, „Anlegen“, „Wird angelegt“, „Patient konnte nicht angelegt werden“, „Deine Eingaben bleiben erhalten.“, „Vorlagen konnten nicht geladen werden“ |
| Zugangsanzeige | „Zugang für {Vorname}“, „Neuer Code für {Vorname}“, „{Vorname} scannt den QR-Code mit der CuraOne-App oder öffnet den Link.“, „Code“, „Link“, „Gültig bis {Datum}, einmal einlösbar.“, „Teilen“, „Link kopieren“, „Link kopiert“, „Fertig“, „Der Code wird nur jetzt angezeigt. Später kannst du einen neuen Code erzeugen.“, Freitext beim Teilen „Dein Zugang zu CuraOne: {Link}“ |
| Patientenseite | „Plan“, „Akte“, „Hauptphysio“, „Zugang“, „Verbunden“, „Eingeladen“, „Code abgelaufen“, „Zugang gelöscht“, „N Phasen · M Übungen“, „Noch keine Übungen“, „N Behandler · N Termine · N Einträge“, „Noch nichts eingetragen“, „Eingeladen. Der Code gilt bis {Datum}.“, „Der Code ist am {Datum} abgelaufen.“, „Verbunden seit {Datum}.“, „Der Patient hat seinen Zugang gelöscht.“, „Neuen Code erzeugen“, „Neuen Code erzeugen?“, „Der bisherige Code wird ungültig. Du bekommst einen neuen Code zum Weitergeben.“, „Der bisherige Code wird ungültig und das bisherige Gerät verliert den Zugang. Der Patient meldet sich mit dem neuen Code neu an.“, „Wird erzeugt“, „Hauptphysio ändern“, „Alle Physios deiner Praxis sehen den Patienten weiter.“, „Aktuell“, „Hauptphysio geändert“, „Hauptphysio konnte nicht geändert werden“, „Patient wird geladen“, „Patient konnte nicht geladen werden“, „Patient nicht gefunden“, „Der Patient gehört nicht zu deiner Praxis oder wurde entfernt.“, „Zur Liste“ |
| Plan-Editor | „Plan“, „Nicht gespeichert“, „Speichern“, „Wird gespeichert“, „Gespeichert“, „Phase“, „Phase hinzufügen“, „Phase bearbeiten“, „Phase löschen“, „Phase löschen?“, „Die N Übungen dieser Phase werden aus dem Plan entfernt. Bisherige Ergebnisse des Patienten bleiben erhalten.“, „Titel“, „Geplante Wochen“, „Aktuelle Phase“, „aktuelle Phase“, „Wähle eine andere Phase als aktuell“, „Nach oben“, „Nach unten“, „Übung hinzufügen“, „Übung suchen“, „Hinzufügen zu“, „Hinzufügen“, „{Name} hinzugefügt“, „Übung im Plan“, „Fertig“, „Sätze“, „Wiederholungen“, „Dauer je Satz (Sekunden)“, „Gewicht (kg)“, „Pause (Sekunden)“, „Leer lassen, wenn nichts vorgegeben ist“, „Dauer: ca. N Min“, „Belastungshinweis“, „Freischaltung“, „Ab sofort“, „Ab Datum“, „Mit Phase“, „Datum“, „Ab sofort sieht der Patient die Übung sofort. Bei Datum oder Phase ist sie vorbereitet und erscheint später.“, „Normale Übung“, „Leichtere Variante von …“, „Basisübung“, „Leichtere Varianten stehen nicht auf Heute. Der Patient sieht sie nur, wenn er in der Session Schmerz meldet.“, „Leichtere Variante: {Name}“, „Übung entfernen“, „Übung entfernen?“, „Die Übung wird aus dem Plan genommen. Bisherige Ergebnisse des Patienten bleiben erhalten.“, „Die leichtere Variante „{Name}“ wird zu einer normalen Übung und erscheint dann auf Heute.“, „Änderungen verwerfen?“, „Der Plan hat Änderungen, die noch nicht gespeichert sind.“, „Verwerfen“, „Weiter bearbeiten“, „Der Plan hat noch keine Phase“, „Lege eine Phase an und füge Übungen hinzu.“, „Noch keine Übungen in dieser Phase“ |
| Plan, Zustände | „Plan wird geladen“, „Plan konnte nicht geladen werden“, „Der Plan lässt sich noch nicht speichern“, „Wähle eine aktuelle Phase“, „Phase 2, Titel: fehlt“, „{Übung} in Phase 1, Sätze: Zahl größer als 0“, „… Freischaltung: Datum fehlt“, „… Freischaltung: Phase fehlt“, „… Rolle: Basisübung fehlt“, „Der Plan wurde inzwischen geändert“, „Ein anderer Physio oder ein anderes Fenster hat den Plan gespeichert. Lade ihn neu, um weiterzuarbeiten. Deine Änderungen gehen dabei verloren.“, „Neu laden“, „Dieser Plan ist abgeschlossen“, „Die Verletzung ist abgeschlossen. Du kannst den Plan nur ansehen.“, „Plan konnte nicht gespeichert werden“, „Deine Änderungen bleiben erhalten.“, „Übungen werden geladen“, „Übungen konnten nicht geladen werden“ |
| Akte | „Akte“, „Behandler“, „Termine“, „Krankengeschichte“, „Behandler hinzufügen“, „Termin hinzufügen“, „Eintrag hinzufügen“, „Rolle“, „Name“, „Telefon“, „E-Mail“, „Adresse“, „Notiz“, „Behandler“ (Panel), „Termin“, „Eintrag“, „Titel“, „Datum“, „Uhrzeit“, „Ort“, „Art“, „Keiner“, „Kommend“, „Vergangen“, „Alle anzeigen“, „Von deiner Praxis“, „Vom Patienten, nur lesen“, „Beispiel“, „ohne Datum“, „Behandler löschen?“, „Termine mit diesem Behandler bleiben erhalten, ohne Behandler.“, „Termin löschen“, „Termin löschen?“, „Der Termin ist danach auch beim Patienten nicht mehr zu sehen.“, „Eintrag löschen“, „Eintrag löschen?“, „Der Eintrag ist danach auch beim Patienten nicht mehr zu sehen.“, „Gelöscht“, „Noch kein Behandler eingetragen“, „Noch keine Termine“, „Noch nichts eingetragen“, „Akte wird geladen“, „Akte konnte nicht geladen werden“, „Gib eine Rolle ein“, „Gib einen Namen ein“, „Gib einen Titel ein“, „Wähle ein Datum“ |

Datumsform: „12. Jan.“ im laufenden Jahr, „12. Jan. 2027“ sonst; Wochentag nur bei Terminen („Do, 7. Jan.“). Uhrzeit 24-Stunden „10:30“. Dezimalzahlen mit Komma („7,5 kg“).

## 12. UI-Akzeptanzkriterien (UI-L6-1 ff.)

**Shell und Navigation**
- UI-L6-1: Unter 840 dp Breite zeigt `main_physio.dart` die Leiste (80 dp) mit den vier Zielen Patienten, Übungen, Chats, Konto (Symbol und Label), das aktive Ziel mit Balken und `selected`; es gibt keine Seitenleiste.
- UI-L6-2: Ab 840 dp (Test bei 839 und 840) steht links die Seitenleiste 240 dp mit denselben Zielen; die Leiste unten fehlt; der Inhalt ist höchstens 1200 dp breit und mittig.
- UI-L6-3: Neuer Patient, Zugangsanzeige, Plan-Editor und Akte zeigen am Handy keine Leiste; Liste, Patientenseite, Übungen, Chats und Konto zeigen sie; am Rechner bleibt die Seitenleiste überall.
- UI-L6-4: Am Rechner ist der erste Tab-Stopp „Zum Inhalt springen“ (sichtbar bei Fokus), dann die Seitenleiste, dann der Inhalt; alle Ziele sind mit Tab und Enter bzw. Leertaste erreichbar und bedienbar; keine Funktion hängt allein am Hover.
- UI-L6-5: Nach einem Zielwechsel liegt der Fokus auf der Überschrift (Ebene 1, genau eine je Seite); der Dokumenttitel nennt die Seite.
- UI-L6-6: Bei 320 × 568 dp stehen die vier Ziele mit je 80 dp nebeneinander, Labels nicht abgeschnitten (bis 130 % Schrift); in der Seitenleiste brechen Labels bei 200 % um.
- UI-L6-7: Die Seitenleiste ist als Navigation benannt („Hauptnavigation“); das aktive Ziel trägt den Zusatz „aktuell“.

**Anmeldung**
- UI-L6-8: Die Anmeldung zeigt Wortmarke „CuraOne“, Titel „Anmelden“, Felder E-Mail und Passwort (je 48 dp), Umschalter „Passwort anzeigen/verbergen“ (≥ 48 dp, Zustand angesagt), „Anmelden“ (56 dp) und den Satz zur Registrierung; ohne Begrüßung, Illustration, Manny, Ausrufezeichen.
- UI-L6-9: „Anmelden“ ist immer aktiv; leere oder ungültige Felder erzeugen beim Senden Fehlertext mit Symbol unter dem Feld, der Fokus geht auf das erste fehlerhafte Feld; Enter im Passwortfeld sendet; Passwortmanager-Hinweise (`username`, `current-password`) sind gesetzt.
- UI-L6-10: Während der Anmeldung steht „Anmeldung läuft“ mit Ring, die Felder sind schreibgeschützt, ein zweites Senden ist wirkungslos.
- UI-L6-11: Falsche Daten zeigen `NoticeCard error` mit dem freigegebenen Text, der nicht nennt, welches Feld falsch ist; die E-Mail bleibt, das Passwort wird geleert, der Fokus liegt im Passwortfeld.
- UI-L6-12: Offline zeigt „Keine Verbindung“ mit „Nochmal versuchen“ und erhaltenen Eingaben; „Sitzung abgelaufen“ und „Kein Physio-Zugang“ erscheinen als `NoticeCard info` mit den Texten aus 11; bei „Kein Physio-Zugang“ ist die Sitzung beendet.
- UI-L6-13: Die Hinweiskarten der Anmeldung sind Live-Regionen (höflich, einmal); Fehlerzustände tragen immer Wort und Symbol, nie nur Rot.

**Konto, Platzhalter**
- UI-L6-14: Das Konto zeigt Avatar, Name, Praxis und E-Mail als lesbare Zeilen und „Abmelden“ (48 dp); Abmelden führt ohne Rückfrage zur Anmeldung.
- UI-L6-15: Chats und Übungen zeigen je eine `NoticeCard info` mit den Texten aus 11, ohne Manny und ohne Aktion, mit Überschrift Ebene 1.

**Patientenliste**
- UI-L6-16: Die Liste zeigt Titel „Patienten“, Untertitel mit Zahl (Condensed), das `Segmented` „Meine Patienten · Praxis“ (Radiogruppe, Pfeiltasten wechseln, Standard „Meine Patienten“), Suchfeld (48 dp) und „Neuer Patient“.
- UI-L6-17: Am Handy steht „Neuer Patient“ fest über der Leiste (56 dp); ab 130 % Schrift am Ende des Scrollinhalts; bei geöffneter Tastatur ist er ausgeblendet; am Rechner steht er oben rechts.
- UI-L6-18: Jede Zeile zeigt Avatar (Initialen, eine Farbe für alle), Name, „Verletzung · Phase“, „Letzter Termin …“ und bei offenen Warnzeichen den Marker; die Zeile ist ein einziges Ziel (≥ 64 dp hoch) und öffnet die Patientenseite; im Reiter „Praxis“ steht zusätzlich der Hauptphysio.
- UI-L6-19: Der Warnmarker steht in beiden Reitern, zeigt Fahne und Wort „Warnzeichen: …“ mit den Gründen aus 6.1, hat 2 dp Rand `text1`, kein Rot, Grün oder Kupfer und nennt keine Zahl und keinen Messwert; mehrere Stimmungs-Warnzeichen eines Eingangs erscheinen als **ein** Grund.
- UI-L6-20: Eingeladene und abgelaufene Patienten zeigen statt Phase und Termin einen `StatusChip` mit Symbol und Wort („Eingeladen“, „Code abgelaufen“).
- UI-L6-21: Die Suche filtert im gewählten Reiter nach Vor- und Nachname ohne Beachtung der Groß-/Kleinschreibung beim Tippen; die Trefferzahl wird höflich angesagt; Esc leert das Feld; „Keine Treffer“ nennt den Suchtext und bietet bei Treffern im anderen Reiter den Knopf zum Wechsel.
- UI-L6-22: Die Reihenfolge ist: offene Warnzeichen zuerst, dann Nachname, dann Vorname (Test mit Umlauten und fehlendem Nachnamen).
- UI-L6-23: Ab 1024 dp und unter 130 % Schrift erscheint eine Tabelle mit Spaltenköpfen (Patient, Verletzung · Phase, Letzter Termin, Warnzeichen, im Reiter Praxis Hauptphysio); darunter bzw. bei größerer Schrift die Handy-Zeile; Hover färbt die Zeile `raised`, der Fokus hat 3 dp Ring.
- UI-L6-24: Die Zustände Laden (Platzhalter, danach „Patienten werden geladen“), leer „Meine Patienten“ (mit „Praxis ansehen“, falls die Praxis Patienten hat), leer „Praxis“, Fehler, Offline („Nochmal versuchen“) und „Mit Warnzeichen“ sind vorhanden; der Suchtext bleibt bei Fehler und Wiederholung.
- UI-L6-25: „Liste aktualisieren“ (48 dp) lädt neu, ohne die Liste auszublenden.

**Neuer Patient**
- UI-L6-26: Das Formular zeigt „Vorname“, „Verletzung“, die Zeile „Plan-Vorlage“ und „Anlegen“ (56 dp); Fokus beim Öffnen im Vornamen; keine weiteren Pflichtfelder.
- UI-L6-27: „Anlegen“ ist deaktiviert (fokussierbar), solange Vorname fehlt oder weder Verletzung noch Vorlage gewählt ist; die Hinweiszeile ist sichtbar und mit dem Knopf verbunden; nur Leerzeichen zählen nicht.
- UI-L6-28: Die Ablaufprüfung erreicht mit Vorname und Verletzung den QR-Code mit **einem** Tipp (plus Texteingabe); auf dem Rechner genügt Enter im letzten Feld.
- UI-L6-29: Die Vorlagenauswahl zeigt „Ohne Vorlage“, „Beispiele von CuraOne“ (mit Chip „Beispiel“) und „Deine Praxis“ mit Name und „Verletzung · N Phasen · M Übungen“; ein Tipp wählt und schließt; die Verletzung wird nur übernommen, wenn das Feld leer ist oder den Vorlagenwert trägt.
- UI-L6-30: Während des Anlegens steht „Wird angelegt“ mit Ring, Felder sind schreibgeschützt, ein weiterer Aufruf entsteht nicht; bei Fehler oder ohne Verbindung steht die Karte mit „Nochmal versuchen“, die Eingaben bleiben.
- UI-L6-31: Die Zugangsanzeige zeigt eine **weiße** Kachel mit QR-Code (≥ 200 dp, Schwarz auf Weiß, Ruhezone ≥ 4 Module) in Hell, Dunkel und Hohem Kontrast, den Code in Condensed, die Gültigkeit, den Link, „Link kopieren“ und „Fertig“; ohne Verlauf, ohne Logo im Code, ohne Konfetti.
- UI-L6-32: „Teilen“ steht nur, wenn das System teilen kann; sonst ist „Link kopieren“ der Hauptknopf; Kopieren zeigt „Link kopiert“; Code und Link sind per Tastatur auswählbar und werden vom Screenreader gelesen.
- UI-L6-33: Bei 320 dp passt die Kachel ohne horizontales Scrollen; bei 200 % Schrift brechen Texte um, die Kachel bleibt 264 dp.
- UI-L6-34: „Fertig“ und Zurück führen ohne Rückfrage in die Liste „Meine Patienten“; der Satz „Der Code wird nur jetzt angezeigt …“ steht sichtbar.

**Patientenseite, Zugang, Hauptphysio**
- UI-L6-35: Die Patientenseite zeigt Zurück, Namen (Ebene 1), „Verletzung · Woche N · Phase“, „Letzter Termin …“, Status-Chip, bei offenen Warnzeichen den Marker (ohne Detail), und die Zeilen Plan, Akte, Hauptphysio sowie die Karte Zugang; kein Kachelraster und kein Platzhalter für L7.
- UI-L6-36: Die Zeilen Plan und Akte nennen Anzahlen (bzw. „Noch keine Übungen“ / „Noch nichts eingetragen“) und öffnen den Editor bzw. die Akte.
- UI-L6-37: Die Karte Zugang nennt den Status mit Datum (Eingeladen, abgelaufen, verbunden, gelöscht); „Neuen Code erzeugen“ fehlt nur bei „Zugang gelöscht“.
- UI-L6-38: „Neuen Code erzeugen“ öffnet den Dialog mit dem Text je Status (bei „Verbunden“ mit dem Satz, dass das bisherige Gerät den Zugang verliert); Anfangsfokus „Abbrechen“; danach erscheint die Zugangsanzeige „Neuer Code für …“; der alte Code wird nie gezeigt.
- UI-L6-39: „Hauptphysio ändern“ öffnet ein Panel mit dem Satz „Alle Physios deiner Praxis sehen den Patienten weiter.“ und einer Radiogruppe der Physios der Praxis (Name, „du“, „Aktuell“); nach „Speichern“ zeigt eine Snackbar „Hauptphysio geändert“ mit „Rückgängig“.
- UI-L6-40: Laden, Fehler und „Patient nicht gefunden“ der Patientenseite sind vorhanden und tragen Wort und Symbol.

**Plan-Editor**
- UI-L6-41: Der Editor zeigt Kopf mit Zurück, „Plan“, Untertitel, „Speichern“ (deaktiviert ohne Änderung) und die Zusammenfassung „N Phasen · M Übungen“; bei Änderungen erscheint „Nicht gespeichert“ (Wort und Symbol).
- UI-L6-42: Jede Phase zeigt Nummer (Condensed), Titel, „N Wochen · M Übungen“, bei der aktuellen Phase den Marker „aktuelle Phase“ (Symbol und Wort) und den Knopf „Phase bearbeiten“ (48 dp); genau eine Phase ist aktuell.
- UI-L6-43: Jede Position zeigt Ziehgriff (48 dp), Name, die gesetzten Werte, „ca. N Min“ (aus `estimateMinutes`), Chips für Freischaltung und Variante und öffnet bei Tipp die Position; leere Werte erscheinen nicht.
- UI-L6-44: Die Reihenfolge ist **ohne Ziehen** änderbar: „Nach oben“/„Nach unten“ in der Position (ab 1024 dp zusätzlich in der Zeile), Tastaturbedienung am Griff (Leertaste, Pfeile, Esc) und Aktionen für den Screenreader; jede Verschiebung wird mit Position angesagt; Phasen lassen sich im Phasen-Panel ordnen.
- UI-L6-45: Das Phasen-Panel bietet Titel, geplante Wochen (1 bis 52), Schalter „Aktuelle Phase“, Ordnen und „Phase löschen“; Löschen fragt mit der Zahl der betroffenen Übungen; eine neue Phase öffnet das Panel mit Fokus im Titel; die erste Phase ist automatisch aktuell.
- UI-L6-46: Die Position bietet in dieser Reihenfolge: Reihenfolge, Sätze, Wiederholungen, Dauer je Satz, Gewicht, Pause, Dauer-Schätzung, Belastungshinweis, Phase, Freischaltung, Rolle, „Übung entfernen“; leere Zahlenfelder gelten als nicht vorgegeben; Werte ≤ 0 zeigen „Zahl größer als 0“.
- UI-L6-47: „Freischaltung“ ist eine Wahl aus „Ab sofort“, „Ab Datum“, „Mit Phase“ (Auswahl mit Rand 3 dp, Haken-Feld und Wort); „Ab Datum“ verlangt ein Datum, „Mit Phase“ eine Phase des Plans; der Erklärtext steht sichtbar.
- UI-L6-48: „Rolle“ bietet „Normale Übung“ und „Leichtere Variante von …“ mit Pflichtfeld „Basisübung“ (nur normale Übungen derselben Phase); der Erklärtext nennt, dass Varianten nicht auf Heute stehen; die Basisübung zeigt „Leichtere Variante: Name“.
- UI-L6-49: „Übung hinzufügen“ öffnet die Katalogliste (Katalog und Praxis, Beispiele mit Chip) mit Suche; ein Tipp fügt am Ende der Phase hinzu, zeigt „{Name} hinzugefügt“ mit „Rückgängig“ und setzt den Fokus auf die neue Zeile; ab 1024 dp steht der Katalog dauernd rechts mit Auswahl „Hinzufügen zu“.
- UI-L6-50: „Übung entfernen“ und „Phase löschen“ fragen vorher; der Text nennt, dass Ergebnisse erhalten bleiben; bei einer Basisübung mit Variante nennt er deren Schicksal.
- UI-L6-51: „Speichern“ prüft den Plan; bei Fehlern erscheint die `ValidationSummary` mit je einer Zeile „Ort, Feld: Fehler“ (Tipp springt zum Feld), dieselben Fehler stehen am Feld mit Symbol; fehlt die aktuelle Phase, steht „Wähle eine aktuelle Phase“.
- UI-L6-52: Beim Speichern steht „Wird gespeichert“ mit Ring, Eingaben sind gesperrt; danach „Gespeichert“, der Marker „Nicht gespeichert“ verschwindet.
- UI-L6-53: Zurück, Seitenleiste und Browser-Zurück mit Änderungen öffnen „Änderungen verwerfen?“ (Anfangsfokus „Weiter bearbeiten“); ohne Änderungen geschieht das nicht.
- UI-L6-54: Bei Versionskonflikt erscheint die Karte „Der Plan wurde inzwischen geändert“ mit „Neu laden“ (mit Rückfrage); eigene Änderungen werden bis dahin nicht überschrieben.
- UI-L6-55: Ein abgeschlossener Plan zeigt die Karte „Dieser Plan ist abgeschlossen“; Griffe, Hinzufügen, Löschen und Speichern fehlen; Positionen sind nur lesbar.
- UI-L6-56: Laden, leerer Plan („Der Plan hat noch keine Phase“ mit „Phase hinzufügen“), leere Phase, Fehler beim Laden/Speichern und Offline („Deine Änderungen bleiben erhalten“) sind vorhanden.
- UI-L6-57: Ab 1024 dp und unter 130 % Schrift stehen Plan (flex) und rechte Spalte (400 bzw. 360 dp) nebeneinander; die rechte Spalte tauscht zwischen Katalog und Position, Esc kehrt zum Katalog zurück, der Fokus geht auf die Zeile; darunter gelten Sheet bzw. Seitenpanel.
- UI-L6-58: Kein Edit-Schritt verlangt Ziehen, Wischen oder Langdruck; alles ist per Tastatur erreichbar (Rechner).

**Akte**
- UI-L6-59: Die Akte zeigt die Karten Behandler, Termine, Krankengeschichte in dieser Reihenfolge (ab 1024 dp in zwei Spalten) mit je „… hinzufügen“ (48 dp); der Kopf zeigt Titel „Akte“ und den Patientennamen.
- UI-L6-60: Behandler erfassen Rolle und Name (Pflicht) sowie Telefon, E-Mail, Adresse, Notiz; Kontakte stehen als Text ohne Anruf- oder Mail-Aktion; Löschen fragt und nennt, dass Termine erhalten bleiben.
- UI-L6-61: Termine erfassen Titel, Datum, Uhrzeit (Pflicht), Behandler und Ort; Physio-Einträge tragen „Von deiner Praxis“ und einen Bearbeiten-Knopf, Einträge des Patienten „Vom Patienten, nur lesen“ mit Schloss und ohne Knopf, Beispiele den Chip „Beispiel“; Gruppen „Kommend“ und „Vergangen“.
- UI-L6-62: Krankengeschichte erfasst Art, Titel (Pflicht), Datum und Notiz; absteigend nach Datum, ohne Datum zuletzt; die Notiz bricht ab 130 % Schrift ohne Ellipsis um.
- UI-L6-63: Die Panels haben „Speichern“ (Handy fest im Sheet), bei Bestehendem „… löschen“ mit Dialog („… ist danach auch beim Patienten nicht mehr zu sehen.“); Schließen mit Änderungen fragt „Änderungen verwerfen?“.
- UI-L6-64: Zustände Laden, Fehler, Offline, Speichern (Ring), Speichern fehlgeschlagen (Eingaben bleiben), leere Karten mit Wortlaut aus 11 und Pflichtfeld-Fehler mit Symbol sind vorhanden.

**Querschnitt**
- UI-L6-65: Alle Treffer sind ≥ 48 × 48 dp mit ≥ 8 dp Abstand; keine Funktion verlangt Ziehen, Wischen oder Langdruck; nichts ist nur per Hover erreichbar.
- UI-L6-66: Bei 320 × 568 dp und 200 % Schrift ist jede Seite dieser Lieferung bedienbar, ohne horizontales Scrollen und ohne Abschneiden oder Ellipsis (Navigationslabels der Leiste bis 130 %).
- UI-L6-67: Hoher Kontrast und Dunkel: nur Tokens; Karten 1,5 dp Rand `text1` 40 %; alle Textpaare ≥ 4,5:1, Ränder und Symbole ≥ 3:1 (Matrix); die QR-Kachel bleibt weiß.
- UI-L6-68: Reduzierte Bewegung: Panels, Sheets und Verschiebungen ohne Animation; es gibt keine andere Dauerschleife als den Ladering.
- UI-L6-69: Unslop-Prüfung der Flächen: keine Verläufe, kein Glow, keine Schatten außer bei Sheet, Dialog und Seitenpanel, kein Blur, kein Ausrufezeichen, kein Emoji, kein Gewicht über 600, keine Versalien mit Sperrung, kein Kupfer, kein Manny, keine Welt, Moos nur im Marker „aktuelle Phase“ und im Haken „Verbunden“, kein Rot oder Grün als Warnzeichen.
- UI-L6-70: Zustände stehen nie nur in Farbe: Warnmarker, Status, aktuelle Phase, Fehler, Auswahl und „Nicht gespeichert“ tragen Wort und Symbol oder Rand.
- UI-L6-71: Jede Eingabefläche (Formular, Panel, Sheet) fängt den Fokus, schließt mit Esc (Rechner) und gibt den Fokus an den Auslöser zurück; Dialoge starten mit dem sicheren Knopf („Abbrechen“, „Weiter bearbeiten“).
- UI-L6-72: Alle neuen Texte stehen in `lib/l10n/strings_physio_de.dart` (Satzschreibung, ohne „!“, ohne Emoji, ohne Punkt hinter Titeln, Labels, Knöpfen; Test `texts_v3_test`); nicht freigegebene Wortlaute sind als Vorschlag gekennzeichnet.
- UI-L6-73: `lib/physio/**` importiert aus `lib/ui/**` nur `lib/ui/components/**`; neue Bausteine liegen dort (Plan 4).
- UI-L6-74: Goldens (nach Nutzerfreigabe): Shell Handy und Rechner; Anmeldung (leer, Fehler je Zustand); Konto; Chats und Übungen; Liste (Handy mit Marker, Tabelle, leer je Reiter, keine Treffer, Fehler, Laden); Neuer Patient (leer, gültig, Vorlagenauswahl, Fehler); Zugangsanzeige (Hell, Dunkel); Patientenseite je Status; Dialog „Neuen Code erzeugen“; Hauptphysio-Panel; Plan-Editor (leer, gefüllt, Position, Katalog, Validierung, Konflikt, abgeschlossen, Rechner zweispaltig); Akte (alle Karten, Panels); je Hell/Dunkel, 320 dp, 200 %, Hoher Kontrast nach Matrix, Viewports aus 1.4.

## 13. Annahmen, Abweichungen, offene Entscheidungen, nicht enthalten

**Annahmen (bis zur Klärung):**
- Der Physio-Bereich hat keinen Zwischenspeicher und keine Warteschlange; Lesen und Schreiben brauchen eine Verbindung, Eingaben bleiben bei Fehlern erhalten.
- „Offenes Warnzeichen“ = `seen_at` leer; die Gründe stehen als Wort, der Marker verschwindet erst mit L7.
- Die Patientenseite zeigt die **aktive** Verletzung und deren Plan; Verletzungswechsel und Historie sind L7.
- Bei Status „Zugang gelöscht“ (Patient hat „Alles löschen“ genutzt) gibt es keinen Knopf „Neuen Code erzeugen“ (Rechte der Funktion für diesen Status sind nicht spezifiziert).
- Neue Positionen übernehmen die Vorgaben der Übung (Sätze, Wiederholungen, Dauer, Gewicht, Pause), soweit vorhanden.
- Uhrzeiten von Terminen sind Ortszeit des Geräts des Physios.
- Zwischen 600 und 839 dp bleibt es eine Spalte mit höchstens 640 dp.
- Die Liste lädt beim Rückkehren neu, sonst nur über „Liste aktualisieren“ (kein Polling, kein Push; Plan 6.9).
- Browser-Zurück und Neuladen funktionieren über eigene Routen je Seite (Technik).

**Abweichungen von Brief v3 / Plan (zur Freigabe):**
- (a) **Neue Icons** (1.2): neun Zeichnungen, weil das Set für Suche, Teilen, Kopieren, Passwort, Ziehgriff, Abmelden und Patienten nichts bietet (Ergänzungen 4 und 5 kamen ohne neue Icons aus).
- (b) **Leere Zustände ohne Manny** im Physio-Bereich (Brief v3 8 sieht Manny normal 120 dp vor; Brief v3 13 und Plan: Manny nirgends im Physio-Bereich).
- (c) **Neuer Patient, Plan-Editor und Akte ohne Leiste am Handy** (Brief v3 13 regelt das nicht; Muster wie Vollbild-Chat, wegen Tastatur und festem Knopf).
- (d) **„Nach oben/Nach unten“ nicht in jeder Zeile am Handy** (Brief v3 13 nennt sie „in der Zeile“): Auf 390 dp lässt eine Zeile mit Griff, zwei Knöpfen und Chevron keinen Platz für den Namen; sie stehen in der Position, am Rechner ab 1024 dp in der Zeile. Ohne Geste bedienbar bleibt alles.
- (e) **Prüfung des Plans beim Speichern** statt „Speichern deaktiviert“ (anders als L5): Ein langer Plan braucht die Fehlerliste mit Sprungzielen; die Anmeldung ist wegen Browser-Autofill ebenfalls immer aktiv.
- (f) **Formulare am Rechner als Seitenpanel** statt zentriertem Dialog (wie das Detail in Brief v3 13).
- (g) **Seitenleiste mit Hover und aktiver Zeile in `raised`:** Der aktive Eintrag unterscheidet sich vom Hover durch Balken und Gewicht 600, nicht durch die Fläche allein.
- (h) **Patientenseite vor der Übersicht:** L6 liefert eine schlanke Seite statt eines leeren Ziels; L7 erweitert sie.

**Offene Entscheidungen für den Nutzer (Empfehlung zuerst, mit Auswirkung):**
1. **Ziel „Übungen“ in L6:** Platzhalter „Kommt später“ (Empfehlung; der Baukasten ist L8) oder eine schreibgeschützte Liste von Katalog und Praxis. *Auswirkung:* Aufwand in L6; ohne Liste sieht der Physio die Übungen nur beim Plan.
2. **„Passwort vergessen“:** weglassen (Empfehlung; der Plan nennt keine Selbstbedienung, Konten legt die Praxis an) oder Link auf Rücksetzen per E-Mail. *Auswirkung:* Backend-Konfiguration (Mailversand) und Wortlaut.
3. **Thema-Umschalter** (System · Hell · Dunkel) im Konto: aufnehmen (Empfehlung; Brief v3 0.2 Nr. 1 meint die ganze App, ein `Segmented` genügt) oder nur Systemeinstellung. *Auswirkung:* Konto-Seite und Speicherort der Wahl.
4. **Physio offline lesen:** kein Zwischenspeicher (Empfehlung für L6) oder Liste und Plan zwischenspeichern. *Auswirkung:* mehr Technik, „Nicht aktuell“-Hinweis, Warnzeichen könnten veraltet erscheinen.
5. **Sortierung der Liste:** offene Warnzeichen zuerst, dann Name (Empfehlung) oder nur alphabetisch. *Auswirkung:* Sichtbarkeit der Warnzeichen, springende Reihenfolge nach „Aktualisieren“.
6. **Sitzung läuft während der Bearbeitung ab:** Anmeldung als Sheet bzw. Panel **über** der Seite, Eingaben bleiben (Empfehlung) oder Wechsel auf die Anmeldung, Entwurf geht verloren. *Auswirkung:* Aufwand; Datenverlust im Plan-Editor.
7. **Versionskonflikt beim Plan-Speichern:** nur „Neu laden“ mit Rückfrage (Empfehlung) oder Gegenüberstellung der Fassungen. *Auswirkung:* Aufwand; mögliche Verluste eigener Änderungen.
8. **Ziel nach „Fertig“ in der Zugangsanzeige:** Patientenliste (Empfehlung, mehrere Patienten hintereinander) oder die neue Patientenseite (Plan füllen). *Auswirkung:* Zahl der Tipps bis zum Plan.
9. **Weitere Patientendaten** (Nachname, Bezugsdatum, Verletzungsname ändern): in L6 als fünfte Zeile „Patientendaten“ mit Panel (Empfehlung; PB-8 sagt „später ergänzbar“, der Weg fehlt sonst) oder erst mit L7. *Auswirkung:* Umfang L6; Schreibrechte dafür bestehen (Spalten-Grants).
10. **Basisübung mit leichter Variante entfernen:** Variante wird normale Übung und erscheint auf Heute (Vorschlag, im Dialog genannt) oder wird mit entfernt. *Auswirkung:* was der Patient danach auf Heute sieht.
11. **Wortlaute** der Warnmarker-Gründe („Schmerz hoch“, „Schmerz gestiegen“, „Schwellung stark“, „Stimmung niedrig“) und der Anmelde-, Dialog- und Fehlertexte: alle **[Vorschlag]**; der Marker nennt bewusst keine Zahlen. *Auswirkung:* nur Wortlaut; „Stimmung niedrig“ ist die Physio-Sicht der Stimmungs-Nachricht und sollte mit Teil D (L7) abgestimmt werden.
12. **Vorschlags-Chips** für Rolle („Physio“, „Arzt“, „Orthopäde“) und Art („Befund“, „OP“, „Unfall“): so (Empfehlung; das Schema hat Freitext) oder nur Freitext. *Auswirkung:* Konsistenz der Einträge.

**Nicht enthalten:** Physio-Sicht der Stimmungs-Nachricht, Detail der Warnzeichen, Kacheln 2 bis 8, Notiz, Fragen „besprochen“, Historie, neue Verletzung, `mark_warnings_seen` (alles Teil D, L7); Übungs-Baukasten, Bilder, Zuweisung (L8); Vorlage in einen bestehenden Plan übernehmen, eigene Vorlagen speichern (O-25); Direktnachrichten; Benachrichtigungen; Passwort ändern oder zurücksetzen; Rollen und Rechte verwalten; Offline-Betrieb des Physio-Bereichs; Mockups (Optik unverändert Brief v3).

**Technische Hinweise (für den Umsetzer):**
- Dateien nach Plan 5: `lib/main_physio.dart`, `lib/physio/` (Shell, Anmeldung, Konto, Platzhalter, Liste, Neuer Patient, Patientenseite, Plan-Editor, Akte), `lib/l10n/strings_physio_de.dart`; neue Bausteine in `lib/ui/components/` (`side_nav.dart`, `warn_marker.dart`, `form_panel.dart`, `access_tile.dart`, `choice_row.dart`, `patient_row.dart`, `validation_summary.dart`, Passwort-Variante von `CuraTextField`); Maße nur in `lib/theme/` (neue Tokens in `cura_component_metrics.dart`); neue Icons in `cura_icons.dart` samt Test.
- Reihenfolge per `ReorderableListView` (Flutter-Bordmittel, kein Paket), mit eigenen Semantik-Aktionen und Tastaturkürzeln; die Schätzfunktion `estimateMinutes`, `isEasierVariant` und `releasedEasierVariantOf` kommen aus `lib/logic/` (keine zweite Rechnung).
- **Konflikt mit Plan 4:** Die statische Regel „keine Chat-Begriffe in `lib/physio/**`“ trifft den Navigationspunkt „Chats“ und den Platzhaltertext. Gemeint sind Chat-Modelle und -Logik; die Texte „Chats“ bzw. „Chats kommen später“ sind Pflichtbestand (Plan 4, 9). Der Orchestrator sollte die Regel entsprechend präzisieren (Texte in `strings_physio_de.dart` ausnehmen).
- Abhängigkeiten laut Plan: `qr_flutter`, `share_plus` (Web-Share prüfen, Rückfall „Link kopieren“); keine weiteren.
- Prüfung: Matrix auf 390 × 844, 320 × 568, 1024 × 768, 1280 × 800 mit Grenzfällen 839/840 und 1023/1024, 200 % Schrift, Hoher Kontrast, Dunkel; `nav_checks` Physio (Tab-Wege, Skip-Link, Esc), Ablaufprüfung „Neuer Patient“ (Pflichtfelder = 2, Tipps bis QR = 1, Zeit bis QR).


---
**Freigabe durch den Nutzer (2026-12-21):** Brief E-V3-10 (Ergänzung 6) freigegeben. Entscheide: Ziel „Übungen“ als Platzhalter „Kommt später“; kein „Passwort vergessen“, Themenumschalter im Konto; fünfte Zeile „Patientendaten“ mit Panel in L6; Patientenseite schlank (Anker für L7); Liste per Sicht `v_patient_list`; übrige Entscheidungen 4–12 und Abweichungen (a)–(h) wie empfohlen. Statische Regel „keine Chat-Begriffe in `lib/physio/**`“ wird präzisiert (Texte „Chats“/„Chats kommen später“ in `strings_physio_de.dart` ausgenommen).

---

## E-V3-10a – Nachtrag nach Abnahme L6 (Freigabe durch den Nutzer, 2026-12-22)

Entschieden auf Empfehlung der Design-Abnahme F2-L6D:
1. **UI-L6-65 (8 dp Abstand):** Ausgenommen sind ganzflächige Listen- und Tabellenzeilen (Haarlinie als Trenner), die Seitenleiste, der Umschalter im Feldrand (Passwort, „Suche leeren“) und Scroll-Kanten. **Plan-Zeile:** 8 dp zwischen Griff und Pfeilen sowie zwischen „Nach oben“ und „Nach unten“; am Handy 8 dp zwischen Griff und Textfläche.
2. **„Mehr Angaben“** (Nachname, Bezugsdatum) bleibt im Formular „Neuer Patient“, eingeklappt, nicht Teil der Pflicht.
3. **„Vorlage übernehmen“** im leeren Plan bleibt (Plan E8); Brief „Nicht enthalten“ gilt nur für bestehende, nicht leere Pläne.
4. **Moos** zusätzlich im An-Zustand des Schalters „Aktuelle Phase“, in der Snackbar-Aktion und im Haken „Verbunden“.
5. **Abmelden** fragt nach, wenn ungespeicherte Änderungen (Plan, Akte-Formular, Patientendaten) vorliegen; sonst ohne Rückfrage.
6. **Katalog** lädt mit dem Plan; Laden/Fehler folgen dem Plan.
7. **Pfeile „Nach oben/unten“** in der Plan-Zeile, sobald die Plan-Spalte ≥ 560 dp breit ist; darunter Griff, Tastatur und Position.
8. **Patientenseite** bleibt einspaltig (schlanke Seite, Anker für L7).
9. **Hauptphysio** wechselt erst nach „Speichern“ im Panel (Brief 8.4), Fehler im Panel, kein Sofortwechsel mit Snackbar-Rückgängig.
10. **Feldname** „Bezugsdatum“ heißt „Datum der Verletzung oder OP“ mit Hilfszeile „Ab diesem Datum zählt Woche 1.“.
11. **Code:** QR-Kachel nach `lib/ui/components/access_tile.dart` (`AccessTile`, Ausnahme in Regel 24 für `qr_flutter` nur dort); „Neuer Patient“ ab 130 % Schrift ans Ende des Scrollinhalts; Texte der Abnahmetabelle (fünf Änderungen: `notConfiguredBody`, `patientDataSaved` → „Gespeichert“, `baseChoose`, `recordWriteFailed`/`recordDeleteFailed`; `planSaveUnclearBody` auf drei kurze Sätze) übernommen, übrige [Vorschlag]-Texte freigegeben.
