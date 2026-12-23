#!/usr/bin/env bash
# DB-T97b (zwei Verbindungen, Plan F2-9 1.1, L8): Grenze 4 Bilder je Uebung unter Gleichzeitigkeit.
# Die Uebung hat 3 Bilder; zwei Physios legen gleichzeitig je ein weiteres an (A haelt die Transaktion offen).
# Erwartung: genau eines gelingt, das andere scheitert mit image_limit (Sperre der Uebungszeile im Trigger), am Ende 4 Bilder.
# Erkennung von Mutationen: FOR NO KEY UPDATE in app.set_image_path entfernen -> beide gelingen, 5 Bilder.
set -euo pipefail
P=("$PGBIN/psql" -X -q -d "$DB")
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT
ok()  { echo "ok - $1"; }
nok() { echo "not ok - $1"; exit 1; }
q() { "${P[@]}" -v ON_ERROR_STOP=1 -tAc "$1"; }
"${P[@]}" -v ON_ERROR_STOP=1 -c "SELECT t.seed_base()" >/dev/null
"${P[@]}" -v ON_ERROR_STOP=1 >/dev/null <<'SQL'
SELECT t.as_user(t.id('phys_a1'));
INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (t.id('r1'), t.id('ex_a1'), 1), (t.id('r2'), t.id('ex_a1'), 2);
SQL
[ "$(q "SELECT count(*) FROM public.exercise_images WHERE exercise_id = t.id('ex_a1')")" = "3" ] && ok "Ausgangslage: 3 Bilder" || nok "Ausgangslage"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (t.id('r3'), t.id('ex_a1'), 3);
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<'SQL' &
SELECT t.as_user(t.id('phys_a2'));
INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (t.id('r4'), t.id('ex_a1'), 3);
SQL
PID_B=$!
sleep 0.7
W="$("${P[@]}" -tAc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'race_b' AND wait_event_type = 'Lock'")"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "zweiter INSERT wartet auf die Sperre der Uebungszeile" || nok "wartet nicht ($W)"
[ "$RC_A" = "0" ] && ok "erster INSERT gelingt" || nok "A: $(cat "$OUT/a")"
[ "$RC_B" != "0" ] && grep -q 'image_limit' "$OUT/b" && ok "zweiter INSERT: image_limit" || nok "B: rc=$RC_B $(cat "$OUT/b")"
[ "$(q "SELECT count(*) FROM public.exercise_images WHERE exercise_id = t.id('ex_a1')")" = "4" ] && ok "genau 4 Bilder" || nok "Anzahl"
