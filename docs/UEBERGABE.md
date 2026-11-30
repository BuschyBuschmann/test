# Übergabe an die nächste Sitzung

Stand: 2026-11-30 · Branch: `claude/festive-gates-14nhzf` · Vorherige Arbeit: Branch `claude/wonderful-bell-beag0y` (PR #8, gemergt 2026-10-21)

## Wo wir stehen

Projekt: Reha-Begleiter-App **CuraOne** (Physio, erster Typ Kreuzband/ACL) mit Flutter-App unter `app/` und Supabase-Backend unter `supabase/`.

**Neu in dieser Sitzung (2026-11-30):**
- Die Arbeitsstruktur wurde überarbeitet:
  - Der Skill `unslop` liegt jetzt unter `.claude/skills/unslop/` und ist im `ui-designer` verbindlich eingebunden.
  - Der `reviewer` hat eine Prüfliste für Postgres und Supabase.
  - Der `ui-designer` hat einen Mockup-Ablauf und eine Abnahme über Goldens.
  - `KONVENTIONEN.md` ist um Modelle, Commits und Design ergänzt.
  - `CLAUDE.md` regelt die Pflege dieser Übergabe.
- **Nutzerentscheidung:** Das jetzige Design (Brief v2 mit Ergänzungen und Errata) wird **vollständig neu entwickelt**. Maßgeblich ist unslop, kein KI-Look. Bis ein neuer Brief freigegeben ist, bleibt die gebaute App unverändert.

### Umsetzungsstand laut Git-Historie

Der Prüfstand wurde in dieser Sitzung nicht nachgeprüft.

| Lieferung (Plan Ausschnitt 2) | Stand |
|---|---|
| L1 Redesign-Migration auf Brief v2 | umgesetzt inkl. Korrekturrunden L1K–L1K3 |
| L2 Backend-Kern | Migrationen 01–07, DB-Tests, Korrekturen aus dem Sicherheitsreview (F2-1K, F2-1K2) und Seed-Werkzeug umgesetzt |
| L3 Patienten-App am Backend | begonnen; laut Commit `88e2d31` steht die Datenschicht (Repositories, Zwischenspeicher, Warteschlange, Schema 3) |
| L4–L9 | offen |

### Dokumente

| Dokument | Status |
|---|---|
| `docs/design/grunddesign-v2.md`, `design-brief-v2.md` + Ergänzungen 1–2, Errata E-V2-1 bis E-V2-9 | freigegeben, **werden durch das Redesign ersetzt** |
| `docs/plan/flutter-plan-ausschnitt-2.md` v2.2 | freigegeben (Auflagen N-17) |
| `docs/plan/ki-plan-v2.md` v2.5 | freigegeben |
| `docs/produkt/*` (Abläufe, Physio-Bereich, Feed, Manny-Gehirn, App-Prüfung, Vollständigkeit, Anregungen) | freigegeben bzw. gespeichert |
| `KONVENTIONEN.md` | verbindlich |

## Wichtige Entscheidungen

Die vollständigen Entscheidungen stehen in den Plänen und Briefs.

- Modelle: haiku für leichte, sonnet für normale und opus für schwere Pakete. Reviews laufen möglichst mit einem anderen Modell als die Umsetzung.
- Commits gibt es nur auf Nutzerauftrag. Zwischensicherungen nach jedem verifizierten Paket sind freigegeben.
- Gestaltung folgt unslop und hat Vorrang vor älteren Briefs.

## Stand Redesign (2026-11-30, abends)

- Runden v3 bis v3g (Mockups unter `docs/design/mockups/v3*`) wurden vom Nutzer **nicht** übernommen.
- Neuansatz v4: Der Nutzer favorisiert **Pfad A (Anzeigetafel) und Pfad B (Eisberg)** sowie **Heute A (Anzeigetafel) und Heute D (Kartenstapel)**. Die verfeinerten Screens liegen unter `docs/design/mockups/v4b-*`.
- Farben (`docs/design/mockups/v4c-*`): **Karmin auf dunklem Grund** gefällt dem Nutzer. Danach wurden Dunkelgrün (Tanne, Moos) und **Moos hell** gezeigt. Eine Entscheidung steht noch aus.
- **Grunddesign freigegeben, Entscheidungen des Nutzers (2026-11-30):**
  1. Themes Moos hell und Moos dunkel; Standard folgt der Systemeinstellung, dazu ein Umschalter im Profil.
  2. Heute A und Heute D in den Einstellungen wählbar, Standard ist Heute A.
  3. Pfad A und Eisberg wählbar, Standard ist der Eisberg.
  4. Für den Eisberg wird eine gemalte Illustration mit OpenAI-Bildern ausprobiert. Der Code-Eisberg bleibt als Rückfallebene.
  5. Die Tageszeit-Welt bleibt nur als Himmel über dem Eisberg, sonst entfällt sie.
  6. Das Wochenziel zählt einen Tag erst nach abgeschlossenem Training.
  7. Schrift: Barlow und Barlow Condensed.
  8. Die Textregeln von unslop werden umgesetzt.
  9. Der schwebende Manny-Knopf entfällt.
  10. Der Physio-Bereich nutzt dasselbe System, aber sachlicher.
- **Design-Brief v3 FREIGEGEBEN** (`docs/design/design-brief-v3.md`, UI-V3-1 bis UI-V3-84). Weitere Entscheidungen:
  - Startziel ist Heute.
  - Gezeichnete Linien-Gesichter statt Emoji.
  - Bei Hohem Kontrast immer der Code-Eisberg.
  - Physio-Detail am Rechner als Seitenpanel (400 dp).
  - `KONVENTIONEN.md` Nr. 2 lautet jetzt „Kein `BackdropFilter`“.
- **Eisberg-Bild (OpenAI):** Bis zu 3 Versuche sind freigegeben. Das Formular für den API-Schlüssel hat der Nutzer abgelehnt bzw. nicht genutzt. Ohne Schlüssel keine Generierung; der Schlüssel kann in den Umgebungseinstellungen als Netzwerk-Secret für `api.openai.com` hinterlegt werden. Prompt und Vorgaben stehen in Brief 7.6. Bis dahin gilt der Code-Eisberg.
- **Nächster Schritt:** Planungspaket an den `flutter-developer` für die Umsetzung von Brief v3.

## Nächste Schritte

1. **Redesign über Ablauf C (läuft, siehe oben):**
   - Der `ui-designer` erstellt ein Slop-Audit der gebauten App und eine unslop-Direction.
   - Das Grunddesign mit Mockups geht zur Freigabe.
   - Danach folgt der neue Design-Brief (v3) zur Freigabe.
   - Zu klären ist dabei, was mit Manny (Grafiken des Nutzers), der Tageszeit-Welt und den Inspirationsbildern unter `docs/design/inspiration/` passiert.
2. **Danach klären, wie sich das Redesign auf den Plan Ausschnitt 2 auswirkt.** L1 ist auf Brief v2 gebaut, L3 bis L8 haben Brief-Bezüge. Den Plan entsprechend anpassen.
3. **L3 fortsetzen.** Reihenfolge gegenüber dem Redesign mit dem Nutzer abstimmen.

## Offene Punkte

- Geräteprüfung durch den Nutzer: `docs/plan/kriterienbericht-v1.md`, Abschnitt 5 (D-1 bis D-14). Nach dem Redesign neu bewerten.
- KI-Entscheidungen E-7, E-15, E-27 und E-31. Sie werden erst für den KI-Ausschnitt gebraucht.
- Externe Schritte vor dem Betrieb (einzeln zur Freigabe): Supabase-Projekt in der EU, lokale Werkzeuge (Supabase-CLI, Docker), Pepper für den Einladungscode.
