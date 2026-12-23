#!/usr/bin/env bash
# DB-T99b (zwei bis drei Verbindungen, Plan F2-9 4.4 Option B, L8): replace_exercise_image unter Gleichzeitigkeit.
# Die Uebung hat 4 Bilder. A tauscht ein Bild und haelt die Transaktion offen; gleichzeitig
#   (1) legt ein Kollege ein weiteres Bild an: er wartet auf die Sperre der Uebungszeile und scheitert danach mit image_limit
#       (nie 5 Bilder; nie 3 oder 0, weil A erst am Ende committet),
#   (2) tauscht ein Kollege ein anderes Bild: er wartet und gelingt danach (2 Tausch-Aufrufe serialisiert, am Ende 4 Bilder),
#   (3) tauscht ein Kollege dasselbe alte Bild: er wartet; danach ist es weg und er bekommt not_allowed (kein Doppeltausch).
# Reihenfolge der Sperren: Waehrend B wartet, ist die alte Zeile NICHT durch B gesperrt (die Uebungszeile kommt zuerst).
# (4) Tausch gegen gleichzeitige Alt-Text-Aenderung, (5) Tausch gegen gleichzeitiges Loeschen derselben Zeile (Mutation: FOR UPDATE der
# alten Zeile entfernen -> verlorene Aenderung bzw. wiederaufgelebtes Bild).
# Erkennung von Mutationen: FOR NO KEY UPDATE auf der Uebungszeile in replace_exercise_image entfernen -> B hat die alte
# Zeile schon geloescht und gesperrt (SKIP LOCKED liefert 0); Insert-vor-Delete -> Tausch bei 4 Bildern scheitert (T99).
set -euo pipefail
P=("$PGBIN/psql" -X -q -d "$DB")
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT
ok()  { echo "ok - $1"; }
nok() { echo "not ok - $1"; exit 1; }
q() { "${P[@]}" -v ON_ERROR_STOP=1 -tAc "$1"; }
cnt() { q "SELECT count(*) FROM public.exercise_images WHERE exercise_id = t.id('ex_a1')"; }
"${P[@]}" -v ON_ERROR_STOP=1 -c "SELECT t.seed_base()" >/dev/null

setup() {  # img_a1 + r1..r3 = 4 Bilder
  "${P[@]}" -v ON_ERROR_STOP=1 >/dev/null <<'SQL'
SELECT t.as_user(t.id('phys_a1'));
DELETE FROM public.exercise_images WHERE exercise_id = t.id('ex_a1') AND id <> t.id('img_a1');
INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (t.id('r1'), t.id('ex_a1'), 1), (t.id('r2'), t.id('ex_a1'), 2), (t.id('r3'), t.id('ex_a1'), 3);
SQL
}
# (1) Tausch gegen Anlegen eines 5. Bildes
setup
[ "$(cnt)" = "4" ] && ok "Ausgangslage: 4 Bilder" || nok "Ausgangslage ($(cnt))"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
SELECT public.replace_exercise_image(t.id('r1'), t.id('n1'));
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a2'));
INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (t.id('r5'), t.id('ex_a1'), 4);
SQL
PID_B=$!
sleep 0.7
W="$("${P[@]}" -tAc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'race_b' AND wait_event_type = 'Lock'")"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "Anlegen wartet auf die Sperre der Uebungszeile" || nok "wartet nicht ($W)"
[ "$RC_A" = "0" ] && ok "Tausch gelingt" || nok "A: $(cat "$OUT/a")"
[ "$RC_B" != "0" ] && grep -q 'image_limit' "$OUT/b" && ok "Anlegen danach: image_limit" || nok "B: rc=$RC_B $(cat "$OUT/b")"
[ "$(cnt)" = "4" ] && ok "genau 4 Bilder (nie 5)" || nok "Anzahl $(cnt)"
[ "$(q "SELECT count(*) FROM public.exercise_images WHERE id IN (t.id('n1'), t.id('r1'))")" = "1" ] && [ "$(q "SELECT count(*) FROM public.exercise_images WHERE id = t.id('n1')")" = "1" ] && ok "neues Bild da, altes weg" || nok "Tauschergebnis"

# (2) zwei Tausche verschiedener Bilder
setup
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
SELECT public.replace_exercise_image(t.id('r1'), t.id('m1'));
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a2'));
SELECT public.replace_exercise_image(t.id('r2'), t.id('m2'));
SQL
PID_B=$!
sleep 0.7
W="$("${P[@]}" -tAc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'race_b' AND wait_event_type = 'Lock'")"
# Sperrreihenfolge: B hat die alte Zeile r2 noch nicht angefasst (Uebungszeile zuerst)
FREE="$("${P[@]}" -tAc "SELECT count(*) FROM (SELECT 1 FROM public.exercise_images WHERE id = t.id('r2') FOR UPDATE SKIP LOCKED) s")"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "zweiter Tausch wartet auf die Uebungszeile" || nok "wartet nicht ($W)"
[ "$FREE" = "1" ] && ok "Sperrreihenfolge: wartender Tausch haelt die alte Bildzeile noch nicht" || nok "alte Zeile bereits gesperrt/geloescht ($FREE)"
[ "$RC_A" = "0" ] && [ "$RC_B" = "0" ] && ok "beide Tausche gelingen nacheinander" || nok "A: $(cat "$OUT/a") B: $(cat "$OUT/b")"
[ "$(cnt)" = "4" ] && [ "$(q "SELECT count(*) FROM public.exercise_images WHERE id IN (t.id('m1'), t.id('m2'), t.id('r3'), t.id('img_a1'))")" = "4" ] && ok "genau 4 Bilder: m1, m2, r3, img_a1" || nok "Endstand"

# (3) zweimal dasselbe alte Bild tauschen
setup
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
SELECT public.replace_exercise_image(t.id('r1'), t.id('d1'));
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a2'));
SELECT public.replace_exercise_image(t.id('r1'), t.id('d2'));
SQL
PID_B=$!
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$RC_A" = "0" ] && ok "erster Tausch von r1 gelingt" || nok "A: $(cat "$OUT/a")"
[ "$RC_B" != "0" ] && grep -q 'not_allowed' "$OUT/b" && ok "zweiter Tausch desselben Bildes: not_allowed (kein Doppeltausch)" || nok "B: rc=$RC_B $(cat "$OUT/b")"
[ "$(cnt)" = "4" ] && [ "$(q "SELECT count(*) FROM public.exercise_images WHERE id = t.id('d2')")" = "0" ] && [ "$(q "SELECT count(*) FROM public.exercise_images WHERE id = t.id('d1')")" = "1" ] && ok "4 Bilder, nur d1 ist neu" || nok "Endstand"

# (4) Kollege aendert den Alt-Text des alten Bildes (Transaktion offen), danach startet der Tausch: er wartet auf die
# Zeilensperre der alten Zeile (FOR UPDATE) und uebernimmt danach den NEUEN Alt-Text (keine verlorene Aenderung)
setup
"${P[@]}" -v ON_ERROR_STOP=1 -c "UPDATE public.exercise_images SET alt_text = 'alt' WHERE id = t.id('r1')" >/dev/null
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a2'));
BEGIN;
UPDATE public.exercise_images SET alt_text = 'neu' WHERE id = t.id('r1');
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a1'));
SELECT public.replace_exercise_image(t.id('r1'), t.id('u1'));
SQL
PID_B=$!
sleep 0.7
W="$("${P[@]}" -tAc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'race_b' AND wait_event_type = 'Lock'")"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "Tausch wartet auf die gleichzeitige Alt-Text-Aenderung" || nok "wartet nicht ($W)"
[ "$RC_A" = "0" ] && [ "$RC_B" = "0" ] && ok "Aenderung und Tausch gelingen nacheinander" || nok "A: $(cat "$OUT/a") B: $(cat "$OUT/b")"
[ "$(q "SELECT alt_text FROM public.exercise_images WHERE id = t.id('u1')")" = "neu" ] && ok "neue Zeile traegt den geaenderten Alt-Text (keine verlorene Aenderung)" || nok "Alt-Text: $(q "SELECT coalesce(alt_text,'(null)') FROM public.exercise_images WHERE id = t.id('u1')")"

# (5) Kollege loescht das alte Bild (Transaktion offen), danach startet der Tausch: nach dem Warten ist die alte Zeile weg,
# der Tausch endet mit not_allowed und legt KEIN neues Bild an (kein Wiederaufleben)
setup
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a2'));
BEGIN;
DELETE FROM public.exercise_images WHERE id = t.id('r1');
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a1'));
SELECT public.replace_exercise_image(t.id('r1'), t.id('v1'));
SQL
PID_B=$!
sleep 0.7
W="$("${P[@]}" -tAc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'race_b' AND wait_event_type = 'Lock'")"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "Tausch wartet auf das gleichzeitige Loeschen" || nok "wartet nicht ($W)"
[ "$RC_A" = "0" ] && ok "Loeschen gelingt" || nok "A: $(cat "$OUT/a")"
[ "$RC_B" != "0" ] && grep -q 'not_allowed' "$OUT/b" && ok "Tausch des geloeschten Bildes: not_allowed" || nok "B: rc=$RC_B $(cat "$OUT/b")"
[ "$(cnt)" = "3" ] && [ "$(q "SELECT count(*) FROM public.exercise_images WHERE id = t.id('v1')")" = "0" ] && ok "3 Bilder, kein wiederaufgelebtes Bild" || nok "Endstand $(cnt)"
