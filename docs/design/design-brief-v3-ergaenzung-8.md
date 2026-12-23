<!-- Entwurf F2-D8, Stand 2026-12-22. Status: BRIEF ZUR FREIGABE. Kein neues Grunddesign, keine Mockups (Optik = Brief v3, Ergänzungen 5 bis 7; Skizzen und Maße stehen im Text). Der Plan F2-9 (`f2-9-plan.md`) entsteht parallel und lag beim Schreiben nicht vor: Daten- und Sicherheitsfragen sind hier nur als Annahmen markiert (Abschnitt 12). -->

**Ergänzung E-V3-12 (2026-12-22): Lieferung L8 Übungs-Baukasten mit Bildern** (Paket F2-D8)

**Grundlage:** Plan `flutter-plan-ausschnitt-2.md` v2.3 (L8, 6.2 `exercises`/`exercise_images`/`plan_items`, 6.7, 6.11, 8.4, 13.3 PB-F, PB-6, T-6, O-24, O-28, O-35, RF-1); `flutter-plan-redesign-v3.md` (L8, UI-V3-78); Produkt `curaone-physio-bereich.md` (PB-F, PB-6); Brief v3 Abschnitte 4, 7.7, 8, 9, 12, 13, 14 (UI-V3-51, UI-V3-78); Brief v2 7.10; Ergänzung 6 (E-V3-10, E-V3-10a: `FormPanel`, Plan-Editor 9.3 bis 9.6, Katalog, Platzhalterseite 5); Ergänzung 7 (E-V3-11: `NoticeCard`, `PreviewText`, `EqualHeightRow`); Bestand `app/lib/physio/**`, `app/lib/ui/components/*`, `app/lib/ui/today/components/exercise_row.dart`, `app/lib/ui/session/exercise_view.dart`, `app/lib/l10n/strings_physio_de.dart`, `supabase/migrations/…_02_grundschema.sql` (Spalten von `exercises`).

**Nutzerziel:** Der Physio legt eine Übung an, die in der Praxis noch fehlt, und gibt ihr bei Bedarf Bilder, damit der Patient sie zu Hause richtig ausführt. Wichtigste Aktionen in dieser Reihenfolge: Übung finden (vorhandene vor neuer), Name und Beschreibung schreiben, Bild hinzufügen, speichern, einem oder mehreren Patienten zuweisen. Selten: Übung ändern, Bilder tauschen, Übung löschen, Katalog-Übung kopieren.

Alles, was hier nicht steht, gilt unverändert aus Ergänzung 6 und 7 (Shell, `FormPanel`, Plan-Editor, Zugang, Muster für Zustände, Querschnitt 1.5). Wortlaute sind **[Vorschlag]**, sofern Abschnitt 9 sie nicht als Bestand führt.

**Was diese Ergänzung ersetzt:** die Platzhalterseite „Der Übungs-Baukasten kommt später“ (E-V3-10 5). **Berührt:** Katalogzeile im Plan-Editor (Bildkachel, 7.4), Übungsdetail, Heute-Liste und Session der Patienten-App (Abschnitt 7).

## 0. Unslop: Audit und Direction

**Audit des Bestands** (`placeholder_pages.dart`, Plan-Editor-Katalog, `exercise_view.dart`, `exercise_row.dart`): **no slop.** Die Session zeigt für „kein Bild“ eine `card` mit `dumbbell` in `text3`; das ist der Rückfall, den diese Lieferung weiterführt.

**Audit der Lücken** (was ohne Vorgabe entstünde, `signs.md`): gestrichelte Ablagefläche mit Wolken-Symbol und „Drag & drop your image“; Fortschrittsbalken oder Ring mit Prozentzahl im Verlauf; Raster aus Bildkarten mit Zoom beim Überfahren; Kategorie-Chips in vier Farben; Emoji oder bunte Symbole für Ort und Material; Zauberstab-Knopf „Mit KI erzeugen“; Stepper „Schritt 2 von 5“; Erfolgsseite „Übung angelegt 🎉“; Manny als leerer Zustand; Bildplatzhalter mit Verlauf und Glanz; „Hochladen …“ als pulsierender Punkt.

**Direction** (aus Brief v3 13, nicht neu):
- **Produkt:** Ein Physio baut eine Übung mit Text und Bildern, die seine Patienten zu Hause verstehen.
- **Charakter:** werkzeughaft, ruhig, dicht.
- **Welt:** Karteikarte der Praxis (`page`, weiße Flächen mit Haarlinie, Tinte); die Übungsbilder sind Fotos aus der Praxis, nicht Dekoration.
- **Moment:** keiner in der Oberfläche. **Die Bilder des Physios sind der Inhalt und die einzige Farbe** auf dem Bildschirm; die Oberfläche um sie bleibt neutral. Deshalb keine Tönung, kein Filter, kein Verlauf über Bildern.
- **Signatur:** Condensed-Zahlen, wo gezählt wird („38 Übungen“, „2 von 4 Bildern“, „3 Patienten“); sonst nichts.

**Template-Check:** Die Wörter Sätze, Wiederholungen, Pause, Phase, Damit anfangen, Hilfsmittel, Zuhause/Praxis/Fitnessstudio und die Zuweisung mit Phase gehören nur zu einem Reha-Plan. Ein Foto-Baukasten eines anderen Produkts hätte Ablagefläche, Kategorien und Tags.

## 1. Bausteine

| Fläche | Baustein | Neu? |
|---|---|---|
| Liste | `ExerciseListRow`: Zeile mit `ExerciseImageTile`, Name, Meta; ab 1024 dp Tabellenzeile wie `PatientRow` | neu (Zusammensetzung) |
| Bildkachel | `ExerciseImageTile`: Quadrat 48 dp (`CuraDim.imageTile`, Bestand), Radius 10, Rand Haarlinie `cardBorder`; Bild `cover`; **ohne Bild, beim Laden, bei Fehler und offline** die Fläche `card` mit `dumbbell` in `text3` (Bestand der Session) | **neu** (lebt in `lib/ui/components/`, genutzt von Physio und Patienten-App) |
| Bild im Detail und Vorschau | `ExerciseImageView`: volle Breite, Seitenverhältnis des Bildes, `contain` auf `raised`, Radius 12, höchstens 280 dp hoch | **neu** |
| Bildzeile im Baukasten | `ImageDraftRow`: Vorschau 64 dp, Titel, Status, Chevron | **neu** |
| Baukasten | Seite mit Abschnitten; Eingaben `CuraTextField`, numerische Felder wie Plan 9.3, `SwitchRow`, `Segmented`, `SettingsRow`, `ChoiceRow`, `ValidationSummary`, `NoticeCard`, `InfoChip`, `CuraDialog`, `CuraSnackbar`, `showCuraDatePicker` | vorhanden |
| Panels (Bild, Patienten, Phase, Filter, Vorschau) | `FormPanel` | vorhanden |
| Materialzeile | `TokenField`: Eingabefeld, Knopf „Hinzufügen“, darunter Chips mit Entfernen-Ziel | **neu** (klein) |
| Ort | `ChoiceRow`-Optik als Kacheln mit Mehrfachauswahl (Rand `control`, gewählt 3 dp `text1` plus Haken-Feld), Stil wie „Freischaltung“ in Plan 9.3 | vorhanden (Muster) |

**Keine neuen Icons, Farben, Schriftgrößen oder Abhängigkeiten außer der Dateiauswahl** (`file_picker` laut Plan 8, Lizenz prüft F2-9c). Genutzte Icons: `plus`, `close`, `check`, `chevronRight`, `chevronDown`, `arrowLeft`, `arrowUp`, `arrowDown`, `search`, `dumbbell`, `alertTriangle`, `info`, `wifiOff`, `sync`, `trash`, `edit`, `play`, `lock`. Kein Kamera- oder Bildsymbol: Die Dateiauswahl des Systems bietet am Handy Fotos, Kamera und Dateien selbst an.

## 2. Ziel „Übungen“ (Liste)

### 2.1 Handy und 840 bis 1023 dp, ebenso ab 130 % Schrift (Skizze 390 × 844)
```
 Übungen                                        titleXL, Ebene 1
 38 Übungen · 6 aus deiner Praxis               secondary, Zahlen Condensed
 (12)
 [          Neue Übung          ]               PrimaryButton 56
 (16)
 [ Alle | Deine Praxis | Katalog ]              Segmented 48
 [🔍 Übung suchen            ] [ Filter ]       CuraTextField 48 · SecondaryButton 48
 (16)
 Deine Praxis                                   heading, Ebene 2
 ┌──────────────────────────────────────┐
 │ ▢48 Kniebeuge am Stuhl            ›  │       Zeile 72 dp, Haarlinie als Trenner
 │     3 × 12 Wdh. · Stuhl · Zuhause    │
 ├──────────────────────────────────────┤
 │ ▢48 Wadenheben einbeinig  Beispiel › │
 └──────────────────────────────────────┘
 (24)
 Katalog von CuraOne                            heading
 …
 ──────────────────────────────────────
 [Übungen]  Patienten  Chats  Konto             BottomNav 80 dp (Leiste steht)
```
- Eine Spalte, höchstens 640 dp, mittig. Die Gruppen stehen in dieser Reihenfolge: **Deine Praxis** (alphabetisch), **Katalog von CuraOne** (alphabetisch). Gewählt „Deine Praxis“ oder „Katalog“, steht nur die Gruppe.
- **Zeile (72 dp, mindestens):** links `ExerciseImageTile` 48, dann Name (`bodyStrong`, bricht um, wird nie gekürzt), darunter `secondary` „3 × 12 Wdh. · Stuhl · Zuhause“ (nur vorhandene Werte; ohne Vorgaben „Keine Vorgaben“), rechts `InfoChip` „Beispiel“ bei `is_example` und `chevronRight`. Die ganze Zeile ist ein Ziel.
- **Gruppe „Deine Praxis“ leer:** statt der Gruppe eine Zeile `secondary` „Noch keine eigenen Übungen“ mit `CuraTextButton` „Neue Übung“ (48). Die Gruppe „Katalog“ bleibt.
- **Suche:** wie im Plan-Editor (Label „Übung suchen“, `search`, „Suche leeren“ im Feldrand). Sucht in Name und Material, ohne Beachtung von Groß- und Kleinschreibung und Akzenten; Ansage der Trefferzahl nach 400 ms (Bestand `searchAnnounceDelay`).
- **Filter:** `SecondaryButton` „Filter“, bei aktiven Filtern „Filter · 2“ (Zahl Condensed). Öffnet `FormPanel` „Filter“ mit zwei Gruppen als Radio- bzw. Haken-Zeilen: **Ort** (Zuhause, Praxis, Fitnessstudio; Mehrfachauswahl, Übung passt, wenn sie **einen** der gewählten Orte hat) und **Bild** („Alle“, „Mit Bild“, „Ohne Bild“). Unten `CuraTextButton` „Filter zurücksetzen“ und `PrimaryButton` „Fertig“. Filter wirken sofort; die Quelle (Alle, Praxis, Katalog) ist kein Filter, sondern das `Segmented` darüber.
- **Aktive Filter** stehen zusätzlich als eine Zeile `secondary` unter der Suche („Ort: Zuhause, Praxis · Ohne Bild“) mit „Filter zurücksetzen“; Filter bleiben beim Verlassen und Zurückkehren innerhalb der Sitzung erhalten (Annahme).

### 2.2 Rechner ab 1024 dp und unter 130 % Schrift (Skizze 1280 × 800, Inhalt 1040 dp)
```
 Übungen                                                     [ Neue Übung ]
 38 Übungen · 6 aus deiner Praxis
 [ Alle | Deine Praxis | Katalog ]   [🔍 Übung suchen           ] [ Filter ]
 ┌────────────────────────────────────────────────────────────────────────┐
 │ Übung                          Umfang          Material      Ort    ›  │  meta, text2
 │ ▢ Kniebeuge am Stuhl           3 × 12 Wdh.     Stuhl         Zuhause   │  Zeile 64
 │ ▢ Wadenheben  [Beispiel]       3 × 15 Wdh.     –             Praxis    │
 └────────────────────────────────────────────────────────────────────────┘
```
- Tabelle wie `PatientRow` am Rechner: Spalten Übung (flex, mit Bildkachel), Umfang (140), Material (flex, höchstens 180), Ort (140), Chevron. Spaltenköpfe `meta` `text2`, Satzschreibung. Zwei Gruppen mit denselben Überschriften wie am Handy. Reihe 64 dp, bei längerem Namen wächst sie; Zellen brechen um.
- „Neue Übung“ steht rechts oben im Kopf (`PrimaryButton`).
- Ab 130 % Schrift gilt immer die Handy-Form.

### 2.3 Zustände der Liste
| Zustand | Darstellung |
|---|---|
| Laden | Platzhalterzeilen als statische Flächen `raised` mit Mindesthöhe 72 dp; nach 300 ms ein Ring mit „Übungen werden geladen“ (Bestand) |
| Leer (weder Katalog noch Praxis) | `NoticeCard info` mit `dumbbell`: „Noch keine Übungen“, „Im Katalog und in deiner Praxis gibt es noch keine Übungen.“ (Bestand), Aktion „Neue Übung“ |
| Keine Treffer (Suche) | „Keine Treffer“, „Zu „{Suche}“ gibt es hier keine Übung.“ (Bestand) |
| Keine Treffer (Filter) | „Keine Treffer“, „Mit diesen Filtern gibt es keine Übung.“, `SecondaryButton` „Filter zurücksetzen“ |
| Fehler | `NoticeCard error` „Übungen konnten nicht geladen werden“, „Nochmal versuchen“ (Bestand) |
| Offline | `NoticeCard error` mit `wifiOff`: „Keine Verbindung“, „Nochmal versuchen“; kein Zwischenspeicher (E-V3-10 1.5) |
| Bilder laden | Die Zeilen stehen sofort, die Kachel zeigt bis zum Bild den Rückfall (`dumbbell`); kein Ring in 48 dp. Ein Bild, das nicht lädt, bleibt beim Rückfall, ohne Fehlertext |
| Rückkehr aus dem Baukasten | Liste lädt neu; Fokus auf die gespeicherte Zeile (Ansage „{Name}, gespeichert“) bzw. auf „Neue Übung“ nach Löschen |

## 3. Übung öffnen

- **Übung der Praxis** (`practice_id` gesetzt): Tipp öffnet den **Baukasten** zum Ändern (Abschnitt 4).
- **Katalog-Übung** (`practice_id` leer, `is_example` oder nicht): Tipp öffnet eine **Seite „Übung“ nur zum Lesen** (Vollbild am Handy ohne Leiste, am Rechner mit Seitenleiste): Zurück „Übungen“, Name (`titleXL`, Ebene 1) mit `InfoChip` „Beispiel“ falls zutreffend, `NoticeCard info` „Katalog-Übung“, „Diese Übung gehört CuraOne und lässt sich nicht ändern. Lege eine Kopie in deiner Praxis an, um sie anzupassen.“ mit Aktion `SecondaryButton` „Kopie anlegen“. Darunter lesend: `ExerciseImageView` bzw. Rückfall (Katalog hat keine Bilder, RF-1), Beschreibung (`body`, vollständig), Kurzanleitung, Vorgaben als `ValueLine`, Material, Ort.
- **„Kopie anlegen“** öffnet den Baukasten als **neue Übung** mit allen Textfeldern, Vorgaben, Material und Ort der Vorlage; der Name ist „{Name} (Kopie)“, Hinweiszeile `secondary` „Kopie von {Name}. Bilder werden nicht übernommen.“ Der Fokus liegt auf dem Namen (offene Entscheidung 4).

## 4. Baukasten (Seite „Neue Übung“ und „Übung ändern“)

**Route:** Vollbild-Seite (wie Plan-Editor): Handy **ohne Leiste**, Rechner mit Seitenleiste. Dokumenttitel „Neue Übung · CuraOne Physio“ bzw. „{Name} · Übungen · CuraOne Physio“. Kopf: Zurück „Übungen“ (48), Titel (`titleXL`, Ebene 1) „Neue Übung“ bzw. der Name (leer: „Übung ändern“), Untertitel `secondary` „Übung deiner Praxis“. Beim Ändern darunter eine Zeile `secondary` „Änderungen gelten für alle Pläne, in denen die Übung steht.“ Marker „Nicht gespeichert“ (Bestand) bei ungespeicherten Änderungen.

### 4.1 Aufbau
- **Handy und 840 bis 1023 dp, ebenso ab 130 % Schrift:** eine Spalte, höchstens 640 dp. **Speichern** (`PrimaryButton` 56) steht fest im Fuß; ab 130 % Schrift oder unter 640 dp Höhe am Ende des Inhalts. Darüber, falls Patienten gewählt sind, die Zeile `secondary` „3 Patienten werden beim Speichern zugewiesen.“ **Vorschau** als `SecondaryButton` „Vorschau ansehen“ unter dem Abschnitt „Übung“ (öffnet `FormPanel` „Vorschau“, 7.5).
- **Rechner ab 1024 dp und unter 130 % Schrift (Skizze 1280 × 800):**
```
 ← Übungen
 Kniebeuge am Stuhl                       Nicht gespeichert   [ Speichern ]
 Übung deiner Praxis
 ┌ Formular (flex, bis 616 dp) ───────────┐  ┌ Vorschau (400 dp) ─────────────┐
 │ Übung                                  │  │ Vorschau        [Liste|Detail|Session]│
 │ Name · Beschreibung · Kurzanleitung    │  │ So sieht der Patient die Übung. │
 │ Bilder                                 │  │ ┌ ▢48 Kniebeuge am Stuhl     ┐ │
 │ Vorgaben                               │  │ │    3 × 12 Wdh. · 6 Min      │ │
 │ Material · Ort                         │  │ └─────────────────────────────┘ │
 │ Zuweisen                               │  │  (bleibt beim Scrollen stehen)  │
 └────────────────────────────────────────┘  └─────────────────────────────────┘
```
  Linke Spalte flex (scrollt), rechte Spalte 400 dp (360 dp bei Fenstern unter 1200 dp), steht beim Scrollen fest (eigenes Scrollen, wenn höher als das Fenster); Spaltenabstand 24 dp (wie Plan 9.6). „Speichern“ steht oben rechts im Kopf, **nicht** zusätzlich im Fuß.
- **Abschnitte** in dieser Reihenfolge, je mit `heading` (Ebene 2), zwischen den Abschnitten 24 dp, getrennt durch eine Haarlinie, **keine Karte in der Karte**: Übung · Bilder · Vorgaben · Material · Ort · Zuweisen. Pflichtfelder stehen zuerst (Brief v3 UI-V3-78).

### 4.2 Abschnitt „Übung“ (Pflicht)
1. **Name** (`CuraTextField`, 48, Anfangsfokus bei „Neue Übung“; bei „Übung ändern“ die Überschrift): Label „Name“, `autofill` aus. Pflicht.
2. **Beschreibung** (mehrzeilig, mindestens 4 Zeilen sichtbar, wächst bis 12): Label „Beschreibung“, Hilfe „Ausgangsposition, Ablauf und worauf der Patient achten soll“. Pflicht.
3. **Kurzanleitung** (mehrzeilig, 2 Zeilen): Label „Kurzanleitung für die Session“, Hilfe „Erscheint in der Session unter dem Namen. Ein bis zwei kurze Sätze.“ Optional (Spalte `short_instruction`).
- **Pflicht gilt nach dem Trimmen:** Leerzeichen, geschützte Leerzeichen und Zeilenumbrüche allein zählen als leer.
- Zeichengrenzen siehe offene Entscheidung 9; Zähler erst ab 90 % der Grenze, darüber „Zu lang: 12 Zeichen zu viel“ (wie Notiz, E-V3-11 4.7).

### 4.3 Abschnitt „Bilder“

**Regeln [Vorschlag]:** höchstens **4** Bilder je Übung (offene Entscheidung 2); Formate JPEG, PNG, WebP; höchstens **5 MB** je Datei (O-24, Werte kommen aus der Bucket-Einstellung bzw. aus `lib/theme/`-nahen Konstanten, nicht aus Strings). **Bild 1 ist das Titelbild**: Es erscheint in der Liste (Bildkachel), in der Vorschau-Zeile und in der Session.

```
 Bilder                                         heading
 2 von 4 Bildern · JPEG, PNG oder WebP, höchstens 5 MB     secondary, Zahlen Condensed
 ┌──────────────────────────────────────────┐
 │ [▢64] Bild 1 · Titelbild              ›  │   Zeile 80 dp, Haarlinie
 │       Gespeichert                         │
 ├──────────────────────────────────────────┤
 │ [▢64] Bild 2                          ›  │
 │       Wird hochgeladen            (◌)    │
 └──────────────────────────────────────────┘
 [ + Bild hinzufügen ]                           SecondaryButton 48
 Das erste Bild erscheint in der Liste und in der Session.   secondary
```
- **„Bild hinzufügen“** öffnet die Dateiauswahl des Systems (Handy: Fotos, Kamera, Dateien nach System; Rechner: Dateidialog), **Mehrfachauswahl erlaubt**. Ziehen von Dateien auf die Seite gibt es nicht (nur Auswahl; nichts verlangt Ziehen). Abbruch der Auswahl: nichts geschieht, kein Hinweis, der Fokus bleibt am Knopf.
- **Prüfung sofort bei der Auswahl**, vor jedem Upload, je Datei. Gültige Dateien erscheinen **sofort** als Zeile mit lokaler Vorschau. **Ungültige werden nicht aufgenommen** und stehen als Meldungen unter dem Knopf (je Datei eine Zeile `secondary` mit `alertTriangle` 16 dp und `error`, Live-Region „assertive“, bleiben bis zur nächsten Auswahl oder bis Schließen per `close`, 48):
  - zu groß: „{Datei} ist zu groß. Erlaubt sind höchstens 5 MB.“
  - falsches Format: „{Datei} hat ein nicht unterstütztes Format. Erlaubt sind JPEG, PNG und WebP.“
  - nicht lesbar (defekt): „{Datei} lässt sich nicht lesen.“
  - Limit: „{N} Bilder wurden nicht hinzugefügt. Eine Übung hat höchstens 4 Bilder.“ (Bilder in Auswahlreihenfolge bis zum Limit aufgenommen.)
- **Limit erreicht:** „Bild hinzufügen“ ist deaktiviert (fokussierbar, Hinweis „Eine Übung hat höchstens 4 Bilder“, Zähler „4 von 4 Bildern“).
- **Bildzeile `ImageDraftRow`:** links Vorschau 64 × 64 (`cover`, Radius 10, Haarlinie); Titel `bodyStrong` „Bild 1 · Titelbild“ bzw. „Bild 2“; Zeile 2 `secondary` mit dem **Zustand als Wort** (nie nur Symbol oder Farbe); rechts `chevronRight`. Die Zeile öffnet das **Bild-Panel** (4.4).

**Zustände einer Bildzeile** (jeder mit Wort):

| Zustand | Zeile 2 | Hinweis |
|---|---|---|
| gespeichert (ist im Storage) | „Gespeichert“ | – |
| neu, noch nicht hochgeladen | „Noch nicht hochgeladen“ | wird beim Speichern der Übung hochgeladen (Annahme, offene Entscheidung 11) |
| läuft | „Wird hochgeladen“ mit Ring 20 dp (statisch bis 300 ms), dahinter `CuraTextButton` „Hochladen abbrechen“ (48) | Zeile gesperrt für Reihenfolge und Entfernen |
| fehlgeschlagen | `alertTriangle` + „Hochladen fehlgeschlagen“ (`error`), darunter `CuraTextButton` „Nochmal versuchen“ (48) | Ursache nur, wenn bekannt: „Keine Verbindung“, „Datei zu groß“ (vom Server abgelehnt) |
| abgebrochen | „Hochladen abgebrochen“, darunter „Nochmal versuchen“ | wie neu, aber der Nutzer hat gestoppt |
| wird ersetzt | „Wird beim Speichern ersetzt“ | nach „Bild ersetzen“ im Panel |

Eine **Fortschrittszahl in Prozent gibt es nicht**; ein Ring genügt. Beim Hochladen von mehreren Bildern läuft die Zeile je Bild; die Live-Region sagt einmal „Bilder werden hochgeladen“ und am Ende „Alle Bilder hochgeladen“ bzw. „{N} Bilder konnten nicht hochgeladen werden“.

### 4.4 Bild-Panel (`FormPanel`, Titel „Bild 2“, Untertitel = Name der Übung)
1. **Vorschau** (`ExerciseImageView`, Seitenverhältnis des Bildes, höchstens 240 dp hoch, `contain` auf `raised`, Radius 12).
2. **Bildbeschreibung** (`CuraTextField`, mehrzeilig 2 Zeilen, optional, höchstens 200 Zeichen): Label „Bildbeschreibung“, Hilfe „Für Screenreader. Beschreibe, was zu sehen ist, zum Beispiel die Ausgangsposition.“ Zähler ab 160 Zeichen. Ohne Eintrag liest der Screenreader „Bild 2 von 3: {Name}“ (offene Entscheidung 1).
3. **Reihenfolge:** zwei `SecondaryButton` „Nach oben“ / „Nach unten“ (am Rand deaktiviert, fokussierbar, Grund im Label), nebeneinander, ab 130 % Schrift untereinander. Keine Ziehgeste. Ansage „Bild 2 nach oben verschoben, jetzt Bild 1“.
4. **„Bild ersetzen“** (`SecondaryButton`): öffnet die Dateiauswahl (eine Datei, gleiche Prüfung wie 4.3). Das alte Bild wird beim Speichern entfernt, die Zeile zeigt „Wird beim Speichern ersetzt“.
5. **„Bild entfernen“** (`SecondaryButton`, neutral): entfernt das Bild **aus dem Entwurf** ohne Dialog; Panel schließt, `CuraSnackbar` „Bild entfernt“ mit **„Rückgängig“**; der Fokus geht auf die nächste Bildzeile bzw. auf „Bild hinzufügen“. Gelöscht wird erst beim Speichern der Übung. Das Entfernen von Bild 1 macht das bisherige Bild 2 zum Titelbild (Ansage).
6. „Fertig“ (`PrimaryButton`, am Handy fest im Sheet) schließt. Änderungen gelten **sofort im Entwurf** (wie Plan 9.3), kein eigener Speichern-Knopf und kein Verwerfen-Dialog beim Schließen des Panels.
- Bei laufendem Upload dieses Bildes sind Beschreibung, Reihenfolge, Ersetzen und Entfernen gesperrt (lesbar), „Hochladen abbrechen“ steht als `SecondaryButton` im Panel.

### 4.5 Abschnitt „Vorgaben“ (optional)
Fünf numerische Felder wie Plan 9.3 (Wortlaute Bestand): „Sätze“, „Wiederholungen“, „Dauer je Satz (Sekunden)“, „Gewicht (kg)“ (Dezimalkomma), „Pause (Sekunden)“; je zwei nebeneinander ab 360 dp Breite und unter 130 % Schrift, sonst untereinander. **Leer = nicht vorgegeben**, Wert > 0 (Fehler „Zahl größer als 0“). Darunter die Zeile „Dauer: ca. 6 Min“ (`secondary`, aus `estimateMinutes`, keine Live-Region). Hilfe: „Diese Werte übernimmt der Plan, wenn du die Übung hinzufügst. Leer lassen, wenn nichts vorgegeben ist.“ Beim Ändern gilt (Annahme): Die Werte wirken nur bei **neuen** Positionen, nicht bei bestehenden.

### 4.6 Abschnitte „Material“ und „Ort“ (optional)
- **Material:** `TokenField`: Feld „Material hinzufügen“ (Hilfe „Zum Beispiel Stuhl oder Theraband“) mit Knopf „Hinzufügen“ (48); **Enter fügt hinzu**. Darunter die gewählten Einträge als Chips (Höhe 32 dp, Trefferfläche 48 dp), jeder mit eigenem Ziel „{Material} entfernen“ (`close`); Chips brechen um. Eintrag wird getrimmt; ein doppelter (ohne Beachtung der Groß- und Kleinschreibung) wird nicht aufgenommen, Ansage „{Material} ist schon dabei“. Darunter `secondary` „Schon verwendet“ mit bis zu acht Vorschlag-Chips aus dem Material der Übungen von Praxis und Katalog (Tipp fügt hinzu; Annahme, entfällt ohne Daten). Reihenfolge der Einträge bleibt wie eingegeben.
- **Ort:** drei Kacheln „Zuhause“, „Praxis“, „Fitnessstudio“ (Texte Bestand `locationLabel`), **Mehrfachauswahl**, Stil wie „Freischaltung“ (Rand `control`, gewählt 3 dp `text1`, Haken-Feld, Zusatz „Ausgewählt“ im Label). Nebeneinander ab 360 dp Breite und unter 130 % Schrift, sonst untereinander. Hilfe: „Wo der Patient die Übung machen kann“. Keine Auswahl ist erlaubt. **Keine Emoji, keine Symbole je Ort.**

### 4.7 Abschnitt „Zuweisen“ und „Damit anfangen“

**Optional.** Ohne gewählten Patienten wird nur die Übung gespeichert und ist für alle Pläne der Praxis wiederverwendbar (PB-F AK 3). Aufbau:
```
 Zuweisen                                              heading
 Optional. Die Übung erscheint am Ende der gewählten Phase
 im Plan der Patienten.                                secondary
 [ Patienten wählen ]                                  SecondaryButton 48
 ─────────────────────────────────────────────
 Jonas Keller                       ›                  SettingsRow 56+
 Phase 2 · Aufbau · ab sofort                          secondary
 ─────────────────────────────────────────────
 Anna Roth                          ›
 Phase 3 · Rückkehr · ab 5. Jan.
 ─────────────────────────────────────────────
 Damit anfangen                              [ ◉ Ein ]  SwitchRow
 Der Patient sieht die Übung sofort.                    hint
```
- **„Patienten wählen“** (bei bestehender Auswahl „Patienten ändern“) öffnet `FormPanel` „Patienten“: Suchfeld „Patient suchen“, darunter die Patienten der Praxis (Name `bodyStrong`, Zeile 2 `secondary` Verletzung), je Zeile ein Haken-Feld (Mehrfachauswahl, `ChoiceRow`-Maße, 56 dp). **Nicht wählbar** (Zeile deaktiviert, fokussierbar, Grund als Wort in Zeile 2): „Keine aktive Verletzung“, „Plan ohne Phase“, „Zugang gelöscht“, „Wird gelöscht“. „Eingeladen“ und „Verbunden“ sind wählbar. Im Fuß steht „3 ausgewählt“ (Zahl Condensed) und `PrimaryButton` „Übernehmen“ (am Handy fest). Schließen mit Änderungen fragt nicht nach (Auswahl ist Entwurf).
- **Phase je Patient:** Vorbelegt ist die **aktuelle Phase** des Plans (ohne aktuelle die erste). Tipp auf die Zeile öffnet `FormPanel` „Phase von {Name}“ mit Radiogruppe der Phasen (`ChoiceRow`, „1 · Aufbau“, bei der aktuellen der Marker „aktuelle Phase“) und `CuraTextButton` „Nicht zuweisen“. Nur Phasen **dieses** Patienten und seines aktuellen Plans.
- **Damit anfangen** (`SwitchRow`, nur sichtbar, wenn mindestens ein Patient gewählt ist): **ein Schalter für alle gewählten Patienten** (offene Entscheidung 5). **Ein** (Standard): „Der Patient sieht die Übung sofort.“ (`release = active`). **Aus**: „Die Übung ist vorbereitet und erscheint später.“ Dann zwei Kacheln wie in Plan 9.3, **„Ab Datum“** und **„Mit Phase“**, mit Erklärung. „Ab Datum“ zeigt das Feld „Datum“ (`showCuraDatePicker`, Pflicht, nicht in der Vergangenheit; Annahme). „Mit Phase“ bedeutet: Die Übung erscheint, sobald der Patient die **für ihn gewählte Phase** erreicht; es gibt kein eigenes Phasenfeld (offene Entscheidung 6). Der Erklärtext darunter: „Mit Phase: Die Übung erscheint, sobald der Patient die gewählte Phase erreicht.“
- **Zeile 2 je Patient** zeigt Phase und Wirkung als Wort, damit die Folge ohne Öffnen lesbar ist: „Phase 2 · Aufbau · ab sofort“ (aktuelle Phase, Ein), „Phase 3 · Rückkehr · ab 5. Jan.“, „Phase 3 · Rückkehr · mit Phase 3“, „Phase 2 · Aufbau · vorbereitet“ nie ohne Bezug (stets mit Datum oder Phase).
- **Zahlen der Übung** (Sätze usw.) kommen aus den Vorgaben (4.5); je Patient anpassen geht im Plan-Editor, nicht hier (Annahme, „Werte aus den Übungs-Vorgaben, wenn nicht angegeben“, Plan 6.11).
- **Übung schon im Plan** des Patienten: Die Zeile in der Auswahl trägt `secondary` „Schon im Plan“ und bleibt wählbar (zweite Position möglich); nur wenn die Daten dafür vorliegen (offene Entscheidung 12).

## 5. Speichern, Prüfung und Fehler

**Speichern ist immer aktiv** (wie Plan 9.5, nicht „deaktiviert + Hinweis“), die Prüfung läuft beim Senden. Reihenfolge des Vorgangs aus Sicht des Nutzers: 1 Übung, 2 Bilder, 3 Zuweisung. **Der Nutzer sieht eine Aktion „Speichern“ mit Fortschrittswort**, keine drei Schritte.

| Zustand | Darstellung |
|---|---|
| Ungültig | `ValidationSummary` (`NoticeCard error`) „Die Übung lässt sich noch nicht speichern“, darunter je Fehler eine Zeile als `CuraTextButton` mit Ort und Feld: „Name: fehlt“, „Beschreibung: fehlt“, „Sätze: Zahl größer als 0“, „Datum: fehlt“ (Damit anfangen), „Patient Jonas Keller, Phase: fehlt“; Tipp springt zum Feld, öffnet bei Bedarf das Panel; Fokus beim Erscheinen auf den Titel der Karte; dieselben Fehler **inline** am Feld (Text + `alertTriangle`). Ein Bild, das noch läuft, ist **kein** Fehler (Speichern wartet, s. u.) |
| Speichern läuft | Knopf „Wird gespeichert“ mit Ring; alle Felder lesbar und gesperrt; Live-Region „Übung wird gespeichert“; bei Bildern darunter `secondary` „Bild 2 von 3 wird hochgeladen“ (Zahlen Condensed), Zeilen zeigen „Wird hochgeladen“; Schließen und Zurück gesperrt (Seite nicht verlassbar); kein zweiter Aufruf bei doppeltem Tipp |
| Erfolg (alles) | zurück zur Liste (Neu) bzw. Seite schließt (Ändern); Fokus auf die gespeicherte Zeile; `CuraSnackbar` „Übung gespeichert“ bzw. „Übung gespeichert und 3 Patienten zugewiesen“ (ohne Rückgängig) |
| Fehler, offline | `NoticeCard error` über dem Formular: „Übung konnte nicht gespeichert werden“ bzw. „Keine Verbindung“, „Deine Änderungen bleiben erhalten.“, „Nochmal versuchen“ (gleiche Anfrage, keine zweite Übung); Fokus auf die Karte |
| **Teilweise gespeichert: Bilder** | Die Übung ist gespeichert, mindestens ein Bild nicht: Seite bleibt, jetzt im Zustand „Übung ändern“ (die Übung hat eine ID), `NoticeCard error` „Übung gespeichert, {N} Bilder fehlen“, „Versuche das Hochladen noch einmal.“ mit „Nochmal versuchen“; die betroffenen Zeilen zeigen „Hochladen fehlgeschlagen“; eine Zuweisung läuft erst, wenn die Bilder fertig sind **oder** der Nutzer sie entfernt hat (Annahme, offene Entscheidung 13) |
| **Teilweise gespeichert: Zuweisung** | Übung und Bilder gespeichert, Zuweisung nicht: `NoticeCard error` „Übung gespeichert, Zuweisung nicht“, „Bei {N} Patienten wurde nichts geändert. Die Übung steht in deiner Praxis zur Verfügung.“ und die Liste der Gründe nach 5.1; Seite bleibt im Zustand „Übung ändern“ mit unveränderter Auswahl |
| Konflikt (Übung) | `NoticeCard error` „Die Übung wurde inzwischen geändert“, „Ein anderer Physio oder ein anderes Fenster hat die Übung gespeichert. Lade sie neu, um weiterzuarbeiten. Deine Änderungen gehen dabei verloren.“, `SecondaryButton` „Neu laden“ → `DiscardDialog` „Änderungen verwerfen?“ (nur wenn die Prüfung `updated_at` gebaut wird, offene Entscheidung 11) |
| Sitzung abgelaufen | Anmeldung über der Seite, Entwurf **einschließlich gewählter Dateien** bleibt (E-V3-10, Entscheidung 6) |
| Schließen mit Änderungen | `DiscardDialog` „Änderungen verwerfen?“ (Bestand, `PhysioUnsavedGuard`); bei Wechsel in der Seitenleiste ebenso. Neuladen der Seite verwirft den Entwurf samt gewählten Dateien |
| Laden (Ändern) | Platzhalter in Abschnittsform ≤ 300 ms, dann Ring „Übung wird geladen“; Fehler `NoticeCard error` „Übung konnte nicht geladen werden“ + „Nochmal versuchen“; nicht gefunden (anderer Physio hat gelöscht): „Übung nicht gefunden“, „Sie wurde gelöscht oder gehört nicht zu deiner Praxis.“, „Zur Liste“ |

**Speichern während ein Bild läuft:** Beim Auswählen eines Bildes beginnt kein Upload (Annahme, offene Entscheidung 11); Bilder laufen **als Teil von „Speichern“**. Läuft ein Upload (nach „Nochmal versuchen“ einer Zeile), ist „Speichern“ deaktiviert (fokussierbar, Hinweis „Warte, bis die Bilder hochgeladen sind“).

### 5.1 Zuweisung: alles oder nichts, Fehler je Patient
- Ist **ein** gewählter Patient ungültig, wird **bei keinem** zugewiesen (Plan 6.11, DB-T67). Die Fehlerkarte nennt **jeden** betroffenen Patienten mit Grund: `NoticeCard error` „Zuweisung nicht möglich“, „Bei keinem Patienten wurde etwas geändert.“, darunter je Patient eine Zeile als `CuraTextButton` „{Name}: {Grund}“, die zur Zeile in „Zuweisen“ springt: „Die Phase gibt es nicht mehr“, „Der Plan ist abgeschlossen“, „Der Patient gehört nicht zu deiner Praxis“, „Der Plan hat keine Phase“, „Datum liegt in der Vergangenheit“. Weitere Aktionen: `SecondaryButton` „Patienten ändern“ und „Nochmal versuchen“. Betroffene Zeilen tragen `alertTriangle` und den Grund in Zeile 2.
- Kann der Server den Grund nicht je Patient nennen, steht nur „Zuweisung nicht möglich“ mit der Liste aller gewählten Namen und „Prüfe Phase und Plan der Patienten.“ (Rückfall, Annahme; Datenfrage in Abschnitt 13 Nr. 1).
- Nach Erfolg erscheinen die Patienten **nicht** mehr als Auswahl (Seite schließt); beim erneuten Öffnen ist die Auswahl leer.

### 5.2 Übung löschen (nur beim Ändern)
`SecondaryButton` „Übung löschen“ (neutral, am Ende des Formulars, am Rechner unter dem Formular links) → `CuraDialog` „Übung löschen?“, „Die Übung und ihre Bilder werden gelöscht. Das lässt sich nicht rückgängig machen.“, Aktionen „Übung löschen“ (`PrimaryButton` `ink`) / „Abbrechen“ (Anfangsfokus). **Läuft:** Knopf „Wird gelöscht“. **Erfolg:** Liste, Snackbar „Übung gelöscht“. **Steht in Plänen** (Server lehnt ab): `NoticeCard error` „Übung steht in Plänen“, „Sie ist noch in mindestens einem Plan und kann nicht gelöscht werden. Nimm sie zuerst aus den Plänen.“ **Anderer Fehler:** „Übung konnte nicht gelöscht werden“, „Nochmal versuchen“. Katalog-Übungen haben den Knopf nicht.

## 6. Konsistenz mit dem Plan-Editor (L6)
- **Katalog im Plan-Editor** (Hinzufügen): Die Zeile 64 dp bekommt links die `ExerciseImageTile` 48 (Abstand 12 zum Text); Name, „Material · Ort“ und der `InfoChip` „Beispiel“ bleiben. Ohne Bild der Rückfall. **Die Plan-Zeile und das Positions-Panel bleiben ohne Bild** (am Handy fehlt der Platz, Ergänzung 6 Abweichung (d)).
- Zahlenfelder, Fehlerwort „Zahl größer als 0“, „Dauer: ca. N Min“, „Ab Datum“/„Mit Phase“ und `ValidationSummary` sind dieselben Bausteine und Wortlaute wie im Plan.
- Eine im Baukasten zugewiesene Übung steht im Plan des Patienten am **Ende der gewählten Phase** (Bestand der Plan-Logik); der Plan-Editor lädt sie beim nächsten Öffnen. Ist der Plan gerade im Editor geöffnet (anderes Fenster), greift dort der Versionskonflikt „Der Plan wurde inzwischen geändert“.

## 7. Anzeige beim Patienten (Patienten-App, Texte in `lib/l10n/strings_de.dart`)

Keine neue Fläche, **kein neues Layout**: Bilder erscheinen an den Stellen, die Brief v3 4, 7.7 und 12 bereits vorsehen. Nur Reihenfolge, Zustände und Texte:

### 7.1 Liste „Heute“: `ExerciseRow`
- Links statt der Nummer die **Bildkachel 48 dp** (`CuraDim.imageTile`, Brief v3 4), **nur** wenn die Übung mindestens ein Bild hat; ohne Bild bleibt die Nummer `rowNumber` (Bestand). So springt die Spalte innerhalb einer Liste nicht: Hat **irgendeine** Zeile der Liste ein Bild, zeigen alle Zeilen eine Kachel (die ohne Bild den Rückfall `dumbbell`) und die Nummer steht im Label; hat keine eins, bleibt die Nummer (Annahme, offene Entscheidung 8).
- Zeilenhöhe bleibt 64 dp; Name, Meta, Abhakfeld wie im Bestand. Die Kachel ist **für den Screenreader ausgeblendet** (Name steht daneben); das Label der Zeile ändert sich nicht.
- **Laden:** Rückfall-Kachel, kein Ring; das Bild blendet nach dem Laden in 200 ms ein (`FadeIn`, bei „Bewegung reduzieren“ sofort). **Fehler und offline:** der Rückfall bleibt, **ohne Fehlertext** (die Zeile bleibt bedienbar).

### 7.2 Übungsdetail (Vollbild bzw. Sheet wie im Bestand)
- Ganz oben die **Bilder** (`ExerciseImageView`) **untereinander**, Abstand 12, jedes volle Breite, höchstens 280 dp hoch; kein Karussell, keine Wischgeste. Darunter Name, Beschreibung, Kurzanleitung, Chips Material und Ort (Bestand).
- Jedes Bild trägt das Label „Bild 1 von 2: {Bildbeschreibung}“ bzw. „Bild 1 von 2: {Name}“.
- **Bild lädt (Zustand je Bild):** Fläche `raised` in der Höhe 180 dp, statisch; nach 300 ms ein Ring.
- **Bild lädt nicht:** an der Stelle des Bildes `raised` mit `alertTriangle` (`text2`, **kein Rot**), „Bild konnte nicht geladen werden“, `CuraTextButton` „Nochmal versuchen“ (48).
- **Offline:** an der Stelle `raised` mit `wifiOff`, „Bilder brauchen eine Verbindung.“ (ohne Knopf; beim Wiederverbinden lädt das Bild nach Rückkehr in die Ansicht). Es gibt **keinen Zwischenspeicher für Bilder** (O-35); Beschreibung und Werte stehen weiter da.
- **Ohne Bild:** kein Bildblock im Detail (nichts Leeres, kein Platzhalter), Text beginnt oben.

### 7.3 Session: Übungsbild
- Bestand: Karte Radius 12 mit Bild oder Rückfall. Mit Bild: **Bild 1** (`contain` auf `card`, Rand Haarlinie), Höhe wie der Bestand (`imageHeight`). Weitere Bilder zeigt die Session nicht (offene Entscheidung 7); sie stehen im Detail.
- Der Bereich bleibt für den Screenreader **ausgeblendet**, **außer** die Übung hat eine Bildbeschreibung: Dann liest er sie einmal beim Wechsel zur Übung (Ansage nach dem Namen).
- **Bild lädt nicht oder offline:** der Rückfall bleibt, **ohne Hinweis**, damit der Ablauf der Session nie unterbrochen wird; nichts wartet auf ein Bild (Session läuft vollständig offline, RF-3). Vorgeladene Bilder (während des Ladens der Session im Hintergrund) sind Technik (Abschnitt 13).

### 7.4 Physio-Katalogzeile
Siehe Abschnitt 6.

### 7.5 Vorschau im Baukasten (Rechner Spalte, Handy Panel)
- **Titel „Vorschau“**, Hinweis `secondary` „So sieht der Patient die Übung.“ `Segmented` **„Liste“ · „Detail“ · „Session“** (48, Tastatur: Pfeiltasten). Die Vorschau nutzt dieselben Bausteine wie die Patienten-App (`ExerciseRow`, Detailaufbau, Session-Bildbereich) in einer Fläche `card` mit Haarlinie, Innenabstand 12, **nicht bedienbar** (kein Fokus, `ExcludeSemantics`); Inhalt kommt live aus dem Entwurf, **auch lokale, noch nicht hochgeladene Bilder**.
- **Liste:** eine `ExerciseRow` mit Kachel 48, Name, Meta „3 × 12 Wdh. · 6 Min · Stuhl“. **Detail:** Bilder untereinander, Name, Beschreibung, Kurzanleitung, Chips. **Session:** der Bildbereich mit Bild 1, darunter Name, Kurzanleitung, Chips.
- Leere Felder: Name zeigt „Name der Übung“ in `text2`; Beschreibung nichts; kein Bild = Rückfall. **Kein Manny und keine `ExerciseCard`** (sie enthält Manny, im Physio-Bereich gibt es ihn nirgends); Abweichung (a).
- **Handy:** Knopf „Vorschau ansehen“ im Abschnitt „Übung“ öffnet `FormPanel` „Vorschau“ (Abweichung (b)); ab 130 % Schrift am Rechner ebenso.

## 8. Responsives Verhalten und Accessibility

| Fenster | Verhalten |
|---|---|
| 320 × 568 | Liste: Name bricht um, Meta zweizeilig, Segmented „Alle · Deine Praxis · Katalog“ untereinander (je 48) statt nebeneinander, wenn die Worte nicht passen; Baukasten: numerische Felder, Ort-Kacheln, „Nach oben/Nach unten“ untereinander; Bildzeile Vorschau 56 dp, Titel und Status brechen um; Knöpfe volle Breite |
| 360 und 390 × 844 | eine Spalte; Zahlenfelder zu zweit; Ort-Kacheln nebeneinander ab 360 dp |
| 840 bis 1023 | Seitenleiste, eine Spalte bis 640 dp, Panels als Seitenpanel 360 dp |
| 1024 × 768 | Liste als Tabelle; Baukasten zweispaltig (Formular flex, Vorschau 360 dp), Abstände 24 |
| 1280 × 800 | wie 1024, Vorschau 400 dp |
| 130 bis 200 % | immer eine Spalte, auch am Rechner; Vorschau als Panel; Fuß wandert ans Ende des Inhalts; Zeilen wachsen, nichts gekürzt (Namen, Material, Bildtitel, Gründe voll); Chips umbrechen |

- **Hell, Dunkel, Hoher Kontrast:** Alle Flächen aus Tokens. **Fotos bleiben unverändert** (kein Abdunkeln, keine Tönung); jedes Bild und jede Bildkachel trägt in allen Themen den Rand (Haarlinie `cardBorder`, im Hohen Kontrast 1,5 dp `text1` 40 %), damit ein helles Foto im dunklen Thema begrenzt bleibt. Rückfall `dumbbell` in `text3`, im Hohen Kontrast `text1`. Ort-Kacheln: Rand `control`, im Hohen Kontrast `text1` 70 %.
- **Semantik:**
  - Liste: Zeilen als Liste „Übungen“ mit Gruppenüberschriften (Ebene 2); Zeilenlabel „Kniebeuge am Stuhl, 3 Sätze zu 12 Wiederholungen, Material Stuhl, Ort Zuhause, Beispiel, mit Bild“; Zustand von Filter und Quelle als Zusatz („Filter, 2 aktiv“, „Alle, ausgewählt“).
  - Baukasten: eine Überschrift Ebene 1, Abschnitte Ebene 2; Felder mit Labels; Pflichtfelder „Pflichtfeld“ im Label; Fehler am Feld mit Beschreibung; Ort-Kacheln als Gruppe „Ort, Mehrfachauswahl“ mit `checked`; Bildzeile „Bild 2 von 3, Wird hochgeladen. Doppeltippen zum Bearbeiten“, Chips „{Material}, entfernen“.
  - Ansagen (je Ereignis einmal, höflich): „2 Bilder hinzugefügt“, „Bild 2 nach oben verschoben, jetzt Bild 1“, „Bild entfernt“, „Übung wird gespeichert“, „Alle Bilder hochgeladen“, „Übung gespeichert“; Fehler zur Dateiauswahl **assertive**, einmal.
  - Vorschau ist ausgeblendet; alle ihre Inhalte stehen im Formular.
- **Tastatur:** Zurück, Felder in visueller Reihenfolge, Abschnitte, „Bild hinzufügen“ (Enter, Leertaste), Bildzeilen, Material-Feld (Enter fügt hinzu, Backspace in leerem Feld entfernt **nicht** den letzten Chip), Chips (Enter entfernt), Ort-Kacheln (Leertaste wählt), Patientenzeilen, Speichern. Esc schließt Panels, der Fokus kehrt zum Auslöser zurück. Alles ohne Hover, Ziehen oder Langdruck; Reihenfolge der Bilder über „Nach oben/Nach unten“. Fokusring 3 dp.
- **Bewegung reduzieren:** Panels erscheinen sofort, Bilder blenden nicht ein, Zeilen wechseln ohne Animation; der Ladering bleibt (einzige Dauerschleife).
- **Ziele** ≥ 48 dp, Abstand ≥ 8 dp (Chips: Treffer 48, Optik 32); Bildzeile mit zwei Zielen (Zeile, „Nochmal versuchen“) trennt sie um 8 dp.
- **Dateiauswahl:** Sie ist die des Systems; die App setzt davor keinen eigenen Dialog.

## 9. Texte

**Physio** (`lib/l10n/strings_physio_de.dart`) und **Patient** (`lib/l10n/strings_de.dart`); Zahlen in Texten sind Platzhalter, die Werte (Limit, MB) kommen aus Konstanten, nicht aus Strings.

**Bestand, unverändert nutzen:** „Übungen“, „Übung suchen“, „Hinzufügen“, „Sätze“, „Wiederholungen“, „Dauer je Satz (Sekunden)“, „Gewicht (kg)“, „Pause (Sekunden)“, „Leer lassen, wenn nichts vorgegeben ist“, „Dauer: ca. N Min“, „Zahl größer als 0“, „Ab Datum“, „Mit Phase“, „Datum“, „aktuelle Phase“, „Beispiel“, „Nach oben“, „Nach unten“, „Fertig“, „Speichern“, „Wird gespeichert“, „Nicht gespeichert“, „Gespeichert“, „Änderungen verwerfen?“, „Neu laden“, „Nochmal versuchen“, „Keine Verbindung“, „Deine Änderungen bleiben erhalten.“, „Übungen werden geladen“, „Übungen konnten nicht geladen werden“, „Noch keine Übungen“, „Keine Treffer“, Orte (`locationLabel`), „Keine aktive Verletzung“, „Zugang gelöscht“, „Wird gelöscht“, „Patient suchen“, „Rückgängig“.

**Neu, alle [Vorschlag]:** sämtliche in Anführungszeichen stehenden Wortlaute der Abschnitte 2 bis 6 und 7.2, soweit nicht oben als Bestand geführt. Zusätzlich:

| Ort | Wortlaut |
|---|---|
| Liste | „{N} Übungen · {M} aus deiner Praxis“, „1 Übung · 1 aus deiner Praxis“, „{N} Übungen · keine aus deiner Praxis“; Gruppen „Deine Praxis“, „Katalog von CuraOne“; Quelle „Alle“, „Deine Praxis“, „Katalog“; „Neue Übung“, „Filter“, „Filter · {N}“, „Filter zurücksetzen“, „Ort“, „Bild“, „Mit Bild“, „Ohne Bild“, „Keine Vorgaben“, „Noch keine eigenen Übungen“, „Mit diesen Filtern gibt es keine Übung.“ |
| Einzahl | „Eine Übung“, „1 von 1 Bild“, „1 Patient“, „Ein Patient wird beim Speichern zugewiesen.“, „{Material} ist schon dabei“ |
| Katalog | „Katalog-Übung“, „Diese Übung gehört CuraOne und lässt sich nicht ändern. Lege eine Kopie in deiner Praxis an, um sie anzupassen.“, „Kopie anlegen“, „{Name} (Kopie)“, „Kopie von {Name}. Bilder werden nicht übernommen.“ |
| Baukasten | „Neue Übung“, „Übung ändern“, „Übung deiner Praxis“, „Änderungen gelten für alle Pläne, in denen die Übung steht.“, Abschnitte „Übung“, „Bilder“, „Vorgaben“, „Material“, „Ort“, „Zuweisen“, Felder „Name“, „Beschreibung“, „Ausgangsposition, Ablauf und worauf der Patient achten soll“, „Kurzanleitung für die Session“, „Erscheint in der Session unter dem Namen. Ein bis zwei kurze Sätze.“, „Diese Werte übernimmt der Plan, wenn du die Übung hinzufügst. Leer lassen, wenn nichts vorgegeben ist.“, „Material hinzufügen“, „Zum Beispiel Stuhl oder Theraband“, „{Material} entfernen“, „Schon verwendet“, „Wo der Patient die Übung machen kann“, „Ausgewählt“ |
| Bilder | „{N} von {Max} Bildern“, „JPEG, PNG oder WebP, höchstens {MB} MB“, „Das erste Bild erscheint in der Liste und in der Session.“, „Bild hinzufügen“, „Bild {N}“, „Bild {N} · Titelbild“, „Noch nicht hochgeladen“, „Wird hochgeladen“, „Hochladen fehlgeschlagen“, „Hochladen abgebrochen“, „Hochladen abbrechen“, „Wird beim Speichern ersetzt“, „Bild ersetzen“, „Bild entfernen“, „Bild entfernt“, „Bildbeschreibung“, „Für Screenreader. Beschreibe, was zu sehen ist, zum Beispiel die Ausgangsposition.“, „Eine Übung hat höchstens {Max} Bilder“, Dateimeldungen aus 4.3, „Bild {N} von {M} wird hochgeladen“, „Warte, bis die Bilder hochgeladen sind“ |
| Zuweisen | „Optional. Die Übung erscheint am Ende der gewählten Phase im Plan der Patienten.“, „Patienten wählen“, „Patienten ändern“, „Patienten“, „{N} ausgewählt“, „Übernehmen“, „Plan ohne Phase“, „Phase von {Name}“, „Nicht zuweisen“, „Schon im Plan“, „Damit anfangen“, „Der Patient sieht die Übung sofort.“, „Die Übung ist vorbereitet und erscheint später.“, „Mit Phase: Die Übung erscheint, sobald der Patient die gewählte Phase erreicht.“, „Phase {N} · {Titel} · ab sofort“, „… · ab {Datum}“, „… · mit Phase {N}“, „{N} Patienten werden beim Speichern zugewiesen.“ |
| Speichern | „Die Übung lässt sich noch nicht speichern“, Fehlerzeilen „Name: fehlt“, „Beschreibung: fehlt“, „Datum: fehlt“, „Patient {Name}, Phase: fehlt“, „Übung konnte nicht gespeichert werden“, „Übung gespeichert“, „Übung gespeichert und {N} Patienten zugewiesen“, „Übung gespeichert, {N} Bilder fehlen“, „Versuche das Hochladen noch einmal.“, „Übung gespeichert, Zuweisung nicht“, „Bei {N} Patienten wurde nichts geändert. Die Übung steht in deiner Praxis zur Verfügung.“, „Zuweisung nicht möglich“, „Bei keinem Patienten wurde etwas geändert.“, Gründe aus 5.1, „Prüfe Phase und Plan der Patienten.“, „Die Übung wurde inzwischen geändert“, „Ein anderer Physio oder ein anderes Fenster hat die Übung gespeichert. Lade sie neu, um weiterzuarbeiten. Deine Änderungen gehen dabei verloren.“, „Übung wird geladen“, „Übung konnte nicht geladen werden“, „Übung nicht gefunden“, „Sie wurde gelöscht oder gehört nicht zu deiner Praxis.“, „Zur Liste“ |
| Löschen | „Übung löschen“, „Übung löschen?“, „Die Übung und ihre Bilder werden gelöscht. Das lässt sich nicht rückgängig machen.“, „Übung gelöscht“, „Übung steht in Plänen“, „Sie ist noch in mindestens einem Plan und kann nicht gelöscht werden. Nimm sie zuerst aus den Plänen.“, „Übung konnte nicht gelöscht werden“ |
| Vorschau | „Vorschau“, „Vorschau ansehen“, „So sieht der Patient die Übung.“, „Liste“, „Detail“, „Session“, „Name der Übung“ |
| Screenreader | „Bild {N} von {M}: {Beschreibung oder Name}“, „{N} Bilder hinzugefügt“, „Bild {N} nach oben verschoben, jetzt Bild {M}“, „Alle Bilder hochgeladen“, „{N} Bilder konnten nicht hochgeladen werden“, „Übung wird gespeichert“, „{Name}, gespeichert“, „Pflichtfeld“ |
| **Patient** (`strings_de.dart`) | „Bild {N} von {M}: {Beschreibung oder Name}“, „Bild konnte nicht geladen werden“, „Nochmal versuchen“ (Bestand, falls vorhanden), „Bilder brauchen eine Verbindung.“ |

Regeln: Satzschreibung, kein „!“, kein Emoji, kein Punkt hinter Titeln, Labels, Knöpfen und Werten; Sätze mit Punkt; keine Begrüßung, kein Hype („Mach deine Übung lebendig“); **kein Wort „Dateien hierher ziehen“**; Maßeinheiten mit geschütztem Leerzeichen („5 MB“).

## 10. Unslop-Vorgaben je Durchgang

1. **Abstände:** 4, 8, 12, 16, 24; Zeilen: Liste 72 dp (Handy) bzw. 64 dp (Tabelle), Bildzeile 80 dp, Patientenzeile 56 dp; Abschnitte 24, Label zu Feld 4 bis 8; Bildkachel zu Text 12; Zeilen einer Liste alle gleich hoch.
2. **Farbe:** neutrale Rampe; **eine** Akzentverwendung wie bisher (`ink` für die Hauptaktion „Neue Übung“ bzw. „Speichern“, Moos nur im Marker „aktuelle Phase“, in der Snackbar-Aktion und im An-Zustand des Schalters „Damit anfangen“ laut E-V3-10a Nr. 4); `error` nur für Fehlertext und -rand (Upload, Speichern, Löschen), **nie** für ein Bild, das auf Patientenseite nicht lädt; keine Tönung über Fotos.
3. **Icons:** vorhandenes Set, 20 dp in Zeilen und Knöpfen, 16 dp inline, `text2`; kein Symbol je Ort, Material, Abschnitt oder Bild-Art.
4. **Texte:** Abschnitt 9; jeder Zähler nennt seinen Bezug („2 von 4 Bildern“).
5. **Typografie:** `titleXL`, `heading`, `bodyStrong`, `body`, `secondary`, `meta`; Zahlen Condensed an Zählstellen; Gewichte 400 bis 600; tabellarische Ziffern.
6. **Layout:** Liste mit zwei Gruppen, Baukasten mit Formular und Vorschau in ungleichen Spalten (flex gegen 400 dp), keine gleich großen Kachelraster, keine Kartenrasteransicht der Übungen.
7. **Details:** Radien Karte und Bild 12, Knopf, Feld, Zeile, Bildkachel und Bildvorschau 10, Chip und Marker 6; Bildkachel in Zeile ist **kein** verschachtelter Radius (keine umgebende Karte); Haarlinien; keine Schatten.
8. **Visuals:** keine Illustration außer dem Rückfall `dumbbell`; kein Manny; **kein** Bildfilter, Overlay oder Verlauf über Bildern; Fotos zeigen sich unverändert.
9. **Motion:** Panel 200 ms, Druck 120 ms, Bild blendet 200 ms ein, eine Kurve; Ladering einzige Dauerschleife; keine Fortschrittsanimation, kein Wackeln beim Verschieben.

## 11. UI-Akzeptanzkriterien

**Liste**
- UI-L8-1: Das Ziel „Übungen“ zeigt nicht mehr den Platzhalter, sondern Titel „Übungen“ (Ebene 1), den Untertitel „{N} Übungen · {M} aus deiner Praxis“ (Zahlen Condensed), „Neue Übung“, `Segmented` „Alle · Deine Praxis · Katalog“, Suche „Übung suchen“ und „Filter“.
- UI-L8-2: Die Gruppen stehen als „Deine Praxis“ und „Katalog von CuraOne“, je alphabetisch; Beispiele tragen den `InfoChip` „Beispiel“ (Wort und Rahmen).
- UI-L8-3: Jede Zeile zeigt Bildkachel 48 dp, Name (nie gekürzt, bricht um), Meta aus vorhandenen Vorgaben („Keine Vorgaben“, wenn keine) und ist ein einziges Ziel; ab 1024 dp und unter 130 % Schrift steht die Tabelle mit den Spalten Übung, Umfang, Material, Ort.
- UI-L8-4: Die Suche findet nach Name und Material ohne Beachtung von Groß- und Kleinschreibung und Akzenten; „Keine Treffer“ erscheint mit dem Suchbegriff; die Trefferzahl wird nach 400 ms angesagt.
- UI-L8-5: Der Filter „Ort“ lässt eine Übung durch, wenn sie einen der gewählten Orte hat; der Filter „Bild“ unterscheidet „Mit Bild“ und „Ohne Bild“; „Filter · N“ nennt die Zahl; „Filter zurücksetzen“ stellt alles zurück.
- UI-L8-6: Ist die Gruppe „Deine Praxis“ leer, steht „Noch keine eigenen Übungen“ mit „Neue Übung“; Katalog und Praxis beide leer: `NoticeCard` „Noch keine Übungen“; Laden, Fehler und offline wie 2.3, ohne Zwischenspeicher.
- UI-L8-7: Eine Übung der Praxis öffnet den Baukasten; eine Katalog-Übung öffnet die schreibgeschützte Seite mit „Kopie anlegen“, die den Baukasten mit „{Name} (Kopie)“ ohne Bilder öffnet.

**Baukasten, Aufbau**
- UI-L8-8: Der Baukasten ist eine Vollbild-Seite (Handy ohne Leiste, Rechner mit Seitenleiste) mit den Abschnitten Übung, Bilder, Vorgaben, Material, Ort, Zuweisen in dieser Reihenfolge; Name und Beschreibung stehen zuerst; beim Ändern steht „Änderungen gelten für alle Pläne, in denen die Übung steht.“
- UI-L8-9: Ab 1024 dp und unter 130 % Schrift stehen Formular und Vorschau in zwei Spalten (Vorschau 400 bzw. 360 dp, bleibt beim Scrollen stehen), „Speichern“ oben rechts; sonst eine Spalte, „Speichern“ fest im Fuß (ab 130 % Schrift am Ende) und „Vorschau ansehen“ als Panel.
- UI-L8-10: Die Vorschau hat `Segmented` „Liste · Detail · Session“, zeigt Name, Beschreibung, Kurzanleitung, Chips und Bilder live aus dem Entwurf (auch noch nicht hochgeladene), ist nicht bedienbar, für Screenreader ausgeblendet und enthält weder Manny noch `ExerciseCard`.
- UI-L8-11: Name und Beschreibung sind Pflicht (nach dem Trimmen, auch geschützte Leerzeichen und Zeilenumbrüche); alle weiteren Felder sind optional; leere Vorgaben bedeuten „nicht vorgegeben“, Werte müssen > 0 sein.
- UI-L8-12: „Speichern“ ist immer aktiv; bei Fehlern erscheint `ValidationSummary` „Die Übung lässt sich noch nicht speichern“ mit je einer Zeile **Ort und Feld** („Name: fehlt“, „Beschreibung: fehlt“, „Sätze: Zahl größer als 0“), Tipp springt zum Feld, dieselben Fehler stehen am Feld.
- UI-L8-13: Material lässt sich per Enter und Knopf hinzufügen, doppelte Einträge werden nicht aufgenommen (mit Ansage), jeder Chip hat ein eigenes Entfernen-Ziel von 48 dp; Ort ist eine Mehrfachauswahl aus Zuhause, Praxis, Fitnessstudio, auch leer; kein Emoji oder Symbol je Ort.

**Bilder**
- UI-L8-14: „Bild hinzufügen“ öffnet die Dateiauswahl des Systems mit Mehrfachauswahl; Abbruch ändert nichts und zeigt keinen Hinweis.
- UI-L8-15: Dateien über 5 MB, mit anderem Format als JPEG, PNG, WebP oder unlesbare werden **nicht aufgenommen**; je Datei erscheint eine Meldung mit Dateiname und Grund (Wortlaut aus 4.3), mit `alertTriangle` und `error`, als Ansage; gültige Dateien derselben Auswahl werden aufgenommen.
- UI-L8-16: Mit 4 Bildern ist „Bild hinzufügen“ deaktiviert, fokussierbar, mit Hinweis; zu viele gewählte Dateien ergeben „{N} Bilder wurden nicht hinzugefügt.“ und die ersten passen hinein.
- UI-L8-17: Jede Bildzeile zeigt Vorschau 64 dp, „Bild N“ (Bild 1 mit „· Titelbild“) und den Zustand als **Wort**: „Gespeichert“, „Noch nicht hochgeladen“, „Wird hochgeladen“ (mit Ring), „Hochladen fehlgeschlagen“ (mit `alertTriangle` und „Nochmal versuchen“), „Hochladen abgebrochen“, „Wird beim Speichern ersetzt“; es gibt keine Prozentzahl und keinen Fortschrittsbalken.
- UI-L8-18: Bei laufendem Upload bietet die Zeile „Hochladen abbrechen“; nach Abbruch bleibt das Bild als „Hochladen abgebrochen“ mit „Nochmal versuchen“, die übrigen Teile lassen sich speichern.
- UI-L8-19: Das Bild-Panel zeigt Vorschau, Bildbeschreibung (optional, höchstens 200 Zeichen), „Nach oben“/„Nach unten“ (am Rand deaktiviert, fokussierbar), „Bild ersetzen“, „Bild entfernen“ und „Fertig“; die Reihenfolge ist ohne Ziehen bedienbar und wird angesagt.
- UI-L8-20: „Bild entfernen“ entfernt aus dem Entwurf ohne Dialog, zeigt „Bild entfernt“ mit „Rückgängig“; gelöscht wird erst beim Speichern; Bild 2 wird nach Entfernen von Bild 1 zum Titelbild.
- UI-L8-21: Ein Bild ist nur über „Speichern“ im Storage; Schließen mit Änderungen fragt „Änderungen verwerfen?“; eine fehlgeschlagene Zeile lässt sich einzeln wiederholen, ohne die Übung zweimal anzulegen.

**Zuweisung und „Damit anfangen“**
- UI-L8-22: „Zuweisen“ ist optional; ohne Auswahl wird nur die Übung gespeichert; mit Auswahl steht über dem Speichern-Knopf „{N} Patienten werden beim Speichern zugewiesen.“
- UI-L8-23: Die Patientenauswahl ist eine Mehrfachauswahl mit Suche; Patienten ohne aktive Verletzung, ohne Phase, mit gelöschtem Zugang oder „Wird gelöscht“ stehen deaktiviert und fokussierbar mit Grund als Wort; „Eingeladen“ und „Verbunden“ sind wählbar.
- UI-L8-24: Jeder gewählte Patient hat eine Phase (vorbelegt: aktuelle Phase), wählbar nur aus den Phasen **seines** aktuellen Plans; Zeile 2 zeigt „Phase N · Titel · ab sofort | ab {Datum} | mit Phase N“.
- UI-L8-25: „Damit anfangen“ erscheint erst mit gewähltem Patienten, ist standardmäßig Ein („sofort“); Aus zeigt „Ab Datum“ (Pflicht-Datum) und „Mit Phase“ mit Erklärtext; Zustand nie nur über Farbe.
- UI-L8-26: Schlägt die Zuweisung fehl, ist bei **keinem** Patienten etwas geändert; die Fehlerkarte „Zuweisung nicht möglich“ nennt **jeden** betroffenen Patienten mit Grund, die Zeile springt zum Patienten; die Übung bleibt gespeichert und die Seite bleibt mit der Auswahl offen.
- UI-L8-27: Bei Erfolg zeigt die Snackbar „Übung gespeichert und {N} Patienten zugewiesen“, die Liste zeigt die Übung, der Fokus liegt auf ihrer Zeile.

**Speichern, Zustände, Löschen**
- UI-L8-28: Während des Speicherns ist der Knopf „Wird gespeichert“ mit Ring, die Felder sind gesperrt, die Seite nicht verlassbar; ein doppelter Tipp erzeugt einen Vorgang und keine zweite Übung.
- UI-L8-29: Bei Fehler und offline steht `NoticeCard error` mit „Deine Änderungen bleiben erhalten.“ und „Nochmal versuchen“; alle Eingaben und gewählten Dateien bleiben; „Nochmal versuchen“ legt keine zweite Übung an.
- UI-L8-30: Sind Übung gespeichert und Bilder oder Zuweisung nicht, steht „Übung gespeichert, {N} Bilder fehlen“ bzw. „Übung gespeichert, Zuweisung nicht“, die Seite bleibt im Zustand „Übung ändern“.
- UI-L8-31: „Übung löschen“ (nur Praxis-Übungen, nur beim Ändern) fragt mit `CuraDialog` (Anfangsfokus „Abbrechen“); steht die Übung in Plänen, erscheint „Übung steht in Plänen“ mit dem Grund; Erfolg zeigt „Übung gelöscht“.
- UI-L8-32: Ändert ein anderer Physio die Übung zwischenzeitlich, erscheint (falls gebaut) „Die Übung wurde inzwischen geändert“ mit „Neu laden“ und Rückfrage.

**Patienten-App**
- UI-L8-33: Hat eine Übung ein Bild, zeigt `ExerciseRow` die Bildkachel 48 dp (Bild 1, `cover`, Radius 10, Haarlinie); in einer Liste mit gemischten Zeilen zeigen alle Zeilen die Kachel (ohne Bild der Rückfall) und die Zeilenhöhe bleibt 64 dp; ohne jedes Bild bleibt die Nummer.
- UI-L8-34: Das Übungsdetail zeigt alle Bilder untereinander (volle Breite, Seitenverhältnis, höchstens 280 dp hoch) vor dem Text, mit Label „Bild N von M: …“; ohne Bild gibt es keinen Bildblock.
- UI-L8-35: Die Session zeigt Bild 1 in der Bildkarte (Radius 12, Haarlinie); ohne Bild den Rückfall `dumbbell`; die Karte ist nie leer.
- UI-L8-36: Laden: Rückfall-Kachel, kein Ring in 48 dp; im Detail Fläche 180 dp und nach 300 ms ein Ring. Fehler: im Detail `alertTriangle`, „Bild konnte nicht geladen werden“ und „Nochmal versuchen“, **ohne Rot**; in Liste und Session nur der Rückfall ohne Text.
- UI-L8-37: Offline zeigt das Detail „Bilder brauchen eine Verbindung.“ mit `wifiOff`; Liste und Session zeigen den Rückfall; Beschreibung und Werte bleiben; die Session wird durch ein fehlendes Bild nie blockiert oder verzögert.
- UI-L8-38: Ist die Bildbeschreibung gesetzt, liest der Screenreader sie im Detail und einmal beim Wechsel zur Übung in der Session; die Bildkachel in der Liste ist ausgeblendet.

**Querschnitt**
- UI-L8-39: Bei 320, 360 und 390 dp, 130 % und 200 % Schrift gibt es kein horizontales Scrollen, nichts ist abgeschnitten (Namen, Bildtitel, Gründe, Dateimeldungen voll), jede Aktion erreichbar, Zahlenfelder, Ort-Kacheln und Knopfpaare stehen untereinander, wenn sie nicht passen; Grenzfälle 839/840, 1023/1024 und 1199/1200 dp sind geprüft.
- UI-L8-40: Alle Funktionen sind per Tastatur erreichbar (Reihenfolge nach Abschnitt 8), mit 3 dp Fokusring; nichts verlangt Hover, Ziehen, Wischen oder Langdruck; Esc schließt Panels, der Fokus kehrt zum Auslöser zurück.
- UI-L8-41: Text erreicht ≥ 4,5:1, Ränder von Feldern, Kacheln und Bildern ≥ 3:1 in Hell, Dunkel und Hohem Kontrast; jedes Foto trägt in allen Themen einen Rand und bleibt unverändert (kein Overlay, keine Tönung).
- UI-L8-42: Unslop: kein Verlauf, Glow, Blur, Emoji oder Ausrufezeichen, keine Gewichte über 600, keine Versalien mit Sperrung, keine gestrichelte Ablagefläche, kein Prozentfortschritt, keine Bildkarten-Raster, kein Manny, kein Symbol je Ort, keine Karte in der Karte, `error` nie für Patienten-Bildfehler.
- UI-L8-43: Alle Texte stehen in `strings_physio_de.dart` bzw. `strings_de.dart`, Maße (48, 64, 80, 180, 240, 280, Limit der Bilder, MB) in `lib/theme/` bzw. einer gemeinsamen Konstante; der Bildspeicher ist privat, die App nutzt keine öffentliche URL (Technik).
- UI-L8-44: Goldens (nach Nutzerfreigabe) nach der Szenarioliste in Abschnitt 14, je Handy und 1280; ausgewählte zusätzlich 320, 1024, Dunkel, Hoher Kontrast, 130 % und 200 %.

## 12. Abweichungen, Annahmen, offene Entscheidungen

**Abweichungen (zur Freigabe):**
- (a) **Vorschau ohne `ExerciseCard`** (Brief v3 UI-V3-78 nennt `ExerciseRow` und `ExerciseCard`): Die Karte enthält Manny, der im Physio-Bereich nirgends steht. Die Vorschau zeigt Zeile, Detail und Session-Bildbereich.
- (b) **Vorschau auch am Handy** als Panel (UI-V3-78: nur am Rechner).
- (c) **Kein eigenes Illustrationsmotiv für „kein Bild“** (RF-1: „neutrale Illustration“): Es bleibt die Symbolkachel `dumbbell` des Bestands; eine gemalte Illustration wäre Dekoration und verlangte neues Material.
- (d) **Baukasten als Seite mit Abschnitten statt Karten und `PrimaryPill`** (Brief v2 7.10): gilt nach Brief v3 13.
- (e) **Speichern immer aktiv** statt deaktiviert (wie Plan-Editor, E-V3-10 Abweichung (e)).
- (f) **Katalogzeile im Plan-Editor mit Bildkachel**, Plan-Zeile ohne.
- (g) **Ersetzt die Platzhalterseite** „Der Übungs-Baukasten kommt später“ samt Strings.
- (h) **Bildkachel statt Nummer** in `ExerciseRow` nur mit Bild (Brief v3 4 sagt „Nummer oder Bildkachel“), mit der Regel „alle Zeilen einer Liste gleich“ gegen springende Spalten.

**Annahmen (bis zur Klärung):**
- **Datenmodell** (Plan F2-9 lag nicht vor): `exercises` hat die Spalten aus Migration 02; `exercise_images` hat `kind`, `storage_path`, `position`; **`kind` wird in der Oberfläche nicht gezeigt** (alle Bilder `other`, Reihenfolge über `position`); eine Spalte für die **Bildbeschreibung** und Textgrenzen existieren **nicht** und müssen ergänzt werden (offene Entscheidungen 1 und 9).
- Der Physio-Bereich hat keinen Zwischenspeicher; Eingaben bleiben bei Fehlern; Dateien bleiben bis zum Neuladen der Seite im Speicher des Entwurfs.
- **Alle Physios der Praxis** dürfen Praxis-Übungen ändern und löschen (RLS laut Plan).
- Vorgaben wirken nur auf **neue** Positionen; die Zuweisung nutzt Vorgaben, wenn kein anderer Wert angegeben ist (Plan 6.11).
- Bilder werden im Browser **vor** dem Upload auf Format und Größe geprüft; ob der Client Fotos verkleinert, ist offene Entscheidung 3.
- Die Patienten-App lädt Bilder über den privaten Speicher mit der Sitzung; es gibt keinen Bild-Cache (O-35).
- Filter bleiben innerhalb der Sitzung erhalten.

**Offene Entscheidungen (Empfehlung zuerst):**
1. **[blockierend vor F2-9a] Bildbeschreibung (Alt-Text) je Bild:** ja, optional, höchstens 200 Zeichen (Empfehlung) oder nein. *Auswirkung:* Ohne sie liest der Screenreader nur „Bild 1 von 2: {Name}“ und Sehbehinderte erfahren nichts über die Ausgangsposition; braucht eine neue Spalte `alt_text`. Mit „nein“ entfällt das Feld im Bild-Panel.
2. **[blockierend vor F2-9a] Zahl der Bilder je Übung:** höchstens 4 (Empfehlung), eines, oder unbegrenzt. *Auswirkung:* Grenze in der Datenbank (Trigger oder Funktion), Zähler und Limit-Texte; „eines“ vereinfacht Bild-Panel (keine Reihenfolge) und Session; unbegrenzt braucht Paginierung in Detail und Vorschau.
3. **Fotos verkleinern vor dem Upload:** ja, auf eine Kante von höchstens 1600 px und JPEG (Empfehlung) oder nein. *Auswirkung:* Handyfotos sind oft größer als 5 MB; ohne Verkleinern scheitert das häufigste Bild an „zu groß“ (O-24 Annahme 5 MB bleibt). Mit „ja“ braucht der Client Bildverarbeitung (Technik F2-9c).
4. **Katalog-Übung:** nur lesen mit „Kopie anlegen“ (Empfehlung), gar nicht öffnen (Zeile ohne Ziel), oder direkt änderbar (nicht möglich ohne neue RLS). *Auswirkung:* ohne Kopie lässt sich eine Beispielübung nie anpassen.
5. **„Damit anfangen“:** ein Schalter für alle gewählten Patienten (Empfehlung) oder je Patient. *Auswirkung:* je Patient verlängert die Zuweisung deutlich; das Datenmodell erlaubt es, der Plan-Editor ändert es danach einzeln.
6. **„Mit Phase“:** erscheint mit der **gewählten** Phase des Patienten (Empfehlung, kein Extra-Feld) oder frei wählbare Phase je Patient. *Auswirkung:* Letzteres entspricht dem Plan-Editor, macht die Zuweisung aber zweistufig.
7. **Session:** nur das Titelbild (Empfehlung) oder Umschalten zwischen allen Bildern (zusätzliche Bedienung mitten im Training). *Auswirkung:* Aufwand und Ablenkung in der Session; weitere Bilder stehen im Detail.
8. **`ExerciseRow` mit Kachel statt Nummer:** nur mit Bild, Liste einheitlich (Empfehlung) oder Kachel stets (die Nummer entfällt überall) oder Nummer und Kachel zusammen. *Auswirkung:* Wiedererkennung der Reihenfolge (Nummer) gegen Bildruhe.
9. **Textgrenzen:** Name 100, Beschreibung 2000, Kurzanleitung 300, Material je 40 Zeichen und höchstens 10 Einträge, Bildbeschreibung 200 (Empfehlung) oder keine. *Auswirkung:* Constraints in F2-9a; ohne sie sind überlange Texte in Listen, Session und Vorschau unkontrolliert.
10. **Vorschau am Handy** als Panel (Empfehlung) oder nur am Rechner (UI-V3-78 wörtlich). *Auswirkung:* Am Handy sieht der Physio sonst erst beim Patienten, wie das Bild zugeschnitten wird.
11. **Zeitpunkt des Uploads und Konflikte:** Upload erst beim Speichern (Empfehlung; keine verwaisten Dateien) oder sofort bei der Auswahl (schnelleres Feedback, aber Dateien ohne Übung). Dazu die Prüfung auf gleichzeitige Änderung (`updated_at`, Empfehlung ja). *Auswirkung:* Technik und Dauer von „Speichern“.
12. **Doppelte Zuweisung:** Hinweis „Schon im Plan“ (Empfehlung, falls die Daten dafür ohne Mehraufwand vorliegen) oder kein Hinweis. *Auswirkung:* ohne ihn entstehen leicht zwei Positionen derselben Übung.
13. **Zuweisung bei fehlgeschlagenem Bild:** Zuweisung wartet, bis alle Bilder fertig sind oder entfernt wurden (Empfehlung) oder läuft trotzdem. *Auswirkung:* Der Patient sieht eine Übung ohne Bild, wenn sie trotzdem läuft.
14. **Wortlaute** (Abschnitt 9) und Abweichungen (a) bis (h) gesammelt freigeben.

## 13. Technische Hinweise und Abgrenzung

1. **Datenbedarf, vor F2-9a abzugleichen:** `assign_exercise` muss **je Patient** den Grund einer Ablehnung liefern (UI-L8-26); sonst gilt der Rückfall aus 5.1. Neue Spalten für Bildbeschreibung (Entscheidung 1) und Textgrenzen (9); eine Grenze für die Zahl der Bilder (2); `updated_at`-Prüfung beim Speichern (11); Material-Vorschläge aus `exercises.materials` der Praxis und des Katalogs; „Schon im Plan“ (12) braucht eine Abfrage der Positionen im aktuellen Plan je Patient.
2. **Sicherheit (Plan 6.11):** privater Bucket, keine öffentlichen URLs, Bilder per Download mit Sitzung; die Patienten-App darf Bilder nur zu Übungen im aktuellen Plan laden. Gestaltung nimmt das als gegeben; die Oberfläche zeigt nie einen Pfad oder eine URL.
3. **Dateiauswahl:** `file_picker` (Plan 8, Lizenz in F2-9c); Mehrfachauswahl, Typfilter JPEG/PNG/WebP, Prüfung der Größe und des Formats im Client **vor** dem Upload (Dateiendung **und** Inhalt, nicht nur die Endung).
4. **Bausteine** in `lib/ui/components/`: `exercise_image_tile.dart`, `exercise_image_view.dart`, `image_draft_row.dart`, `token_field.dart`, `exercise_list_row.dart`; nur `lib/physio/exercises/` bekommt die Seiten (Liste, Baukasten, Katalog-Detail, Bild-Panel, Patientenauswahl, Phasenauswahl, Vorschau). `ExerciseImageTile` und `ExerciseImageView` dienen beiden Apps; sie laden über eine übergebene Funktion, damit `lib/ui/components/` keine Backend-Pakete kennt.
5. **Logik in `lib/logic/` ohne Flutter:** Prüfung des Entwurfs (Pflicht, Zahlen > 0, Zählung der Bilder, Dateigrenzen), Sortierung und Gruppierung der Liste, Suche und Filter (Akzente), Zeilentext der Zuweisung („Phase 3 · … · ab 5. Jan.“), Verteilung der Fehler je Patient. Alle als reine Funktionen mit festen Fixtures testbar.
6. **Routen** „Übung“ (Katalog-Detail), „Neue Übung“ und „Übung ändern“ in `PhysioRoutes` und `hidesNavOnPhone` (Baukasten und Katalog-Detail ohne Leiste am Handy); Baukasten, Bild-Panel mit Beschreibung und Patientenauswahl melden sich bei `PhysioUnsavedGuard` an; die Liste lädt nach Rückkehr neu.
7. **Patienten-App:** `ExerciseRow` bekommt einen optionalen Bildparameter (Bild, Zustand, Label); die Übungs-Detailansicht und der Bildbereich in `exercise_view.dart` nutzen `ExerciseImageView`/`ExerciseImageTile`. Das Bildladen beginnt, wenn die Zeile sichtbar wird; die Session lädt das Titelbild der **nächsten** Übung vor (Technik), blockiert aber nie.
8. **Bestehende Goldens:** Die Physio-Platzhalterseite entfällt (Goldens `ph-exercises*` neu); Katalog im Plan-Editor ändert sich durch die Kachel; Patienten-Goldens `heute*`, Detail und Session bleiben **ohne Bild** unverändert (Rückfall ist Bestand), neue Goldens kommen für den Fall mit Bild. Alle Änderungen brauchen eine Nutzerfreigabe der Goldens.
9. **Bilddarstellung in Tests:** Fotos in Tests sind synthetische Dateien (einfarbige Flächen mit Rand), keine echten Fotos; echte Fotos kommen nicht ins Repository.

**Nicht enthalten:** KI-Bild, KI-Übung und Vorschläge (Ausschnitt 3), Ziehen von Dateien auf die Seite, Bildbearbeitung (Zuschnitt, Drehen, Filter) in der App, Video, Bilder für Katalog-Übungen, Bildart je Bild (Start, Ende, Weitere), Stapelaktionen (mehrere Übungen löschen oder zuweisen), Übungen kopieren aus anderen Praxen, Wiederherstellen gelöschter Übungen, Zuweisung je Patient mit eigenen Werten (im Plan-Editor), Versionsverlauf einer Übung, Bild-Cache offline, Änderungen an der Plan-Zeile oder am Positions-Panel.

## 14. Szenarioliste (Goldens und Matrix, nach Nutzerfreigabe)

Registry `scenarios_physio*.dart`; Kennung `ph-ex-…` (Physio) und `ex-img-…` (Patienten-App). Viewports Handy 390 × 844 und 1280 × 800; markierte (*) zusätzlich 320, 1024, Dunkel, Hoher Kontrast, 130 % und 200 %.

| Fläche | Szenarien |
|---|---|
| Liste | gefüllt Alle (*), nur Praxis, nur Katalog, Praxis leer (Katalog gefüllt), alles leer, Suche mit Treffern, Suche ohne Treffer, Filter aktiv (Panel und Zeile), Filter ohne Treffer, Laden, Fehler, offline |
| Katalog-Detail | Beispiel, ohne Beispiel, „Kopie anlegen“ |
| Baukasten neu | leer (*), gefüllt ohne Bilder, Kopie (Hinweiszeile), Fehlerzusammenfassung mit mehreren Zeilen, Vorgaben mit Fehler, Material mit Chips und Vorschlägen, Ort mit zwei Kacheln gewählt |
| Bilder | eine Zeile gespeichert, vier Zeilen (Limit, Knopf deaktiviert), läuft, neu, fehlgeschlagen, abgebrochen, wird ersetzt, Meldungen (zu groß, Format, unlesbar, Limit), Bild-Panel (mit Beschreibung, Rand oben, Rand unten), Entfernen mit Snackbar |
| Zuweisen | leer, zwei gewählt mit Zeile 2, Patientenauswahl (mit gesperrten Gründen), Phasenwahl, „Damit anfangen“ Ein, Aus mit „Ab Datum“, Aus mit „Mit Phase“, Fehlerkarte mit drei Patienten, Teilerfolg Zuweisung |
| Speichern | läuft (mit Bildfortschritt), Fehler, offline, Teilerfolg Bilder, Konflikt, Sitzung abgelaufen |
| Ändern | geladen, Laden, Fehler, nicht gefunden, Lösch-Dialog, „Übung steht in Plänen“ |
| Vorschau | Rechnerspalte Liste, Detail, Session; Handy-Panel; ohne Bild, mit Bild, Name leer |
| Plan-Editor | Katalogzeilen mit und ohne Bildkachel |
| Patienten-App (`ex-img-…`) | `ExerciseRow` mit Bild, gemischt, ohne Bild; Detail mit zwei Bildern, ohne Bild, Bild lädt, Bild lädt nicht, offline; Session mit Bild und Rückfall; je Hell und Dunkel, Hoher Kontrast, 200 % |

**Kein Mockup-Lauf nötig** (Optik unverändert); die Szenarien oben sind die Referenz für die Abnahme.

---
**Zur Freigabe:** Abschnitte 1 bis 11 als verbindlicher Brief, Abschnitt 12 (Abweichungen (a) bis (h), Entscheidungen 1 bis 14) vom Nutzer entscheiden lassen. Die Entscheidungen 1 und 2 müssen **vor F2-9a** fallen, weil sie Spalten und Grenzen der Migration bestimmen.
