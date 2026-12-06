<!-- Entwurf F2-D3, Stand 2026-12-06. Nach Nutzerfreigabe als Abschnitt E-V3-7 an docs/design/design-brief-v3.md anhängen (nur Anhang, keine Änderung bestehender Zeilen außer den unten genannten Kriterien). -->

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
