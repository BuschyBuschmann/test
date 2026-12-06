# Übergabe an die nächste Sitzung

Stand: 2026-12-06 · Branch: `claude/festive-gates-14nhzf` · Letzter verifizierter Commit: `df31504` (V3-K3), danach `fddfb61` (KONVENTIONEN 9–13) und `308d6b9` (Pitch-Screenshots).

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

## Offene Punkte

- **Golden-Freigabe:** Der Nutzer gibt die neuen Goldens (ca. 140, davon 84 in V3-K, 10 in V3-K2, 20 in V3-K3 geändert) gesammelt frei. Er hat „nach dem Pitch“ gewählt. Noch offen.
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
3. Golden-Freigabe einholen, danach ggf. ein volles `shoot.mjs` und `main_smoke.mjs`.
