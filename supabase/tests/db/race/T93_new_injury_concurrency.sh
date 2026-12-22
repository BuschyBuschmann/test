#!/usr/bin/env bash
# DB-T93 (zwei Verbindungen, Plan F2-8 1.3/1.7): zwei gleichzeitige start_new_injury-Aufrufe fuer denselben Patienten.
# (a) verschiedene IDs, gleiche erwartete Verletzung: der zweite wartet auf den ersten (Patientensperre) und
#     scheitert mit conflict; genau eine neue Verletzung, genau eine aktive.
# (b) gleiche ID und gleiche Parameter: beide erfolgreich, genau eine neue Verletzung, kein 23505.
set -euo pipefail
P=("$PGBIN/psql" -X -q -d "$DB")
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT
ok()  { echo "ok - $1"; }
nok() { echo "not ok - $1"; exit 1; }

"${P[@]}" -v ON_ERROR_STOP=1 -c "SELECT t.seed_base()" >/dev/null
EXP="$("${P[@]}" -tAc "SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL")"

# (a) verschiedene IDs
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
SELECT public.start_new_injury(t.id('pat_a1'), t.id('inj93_a'), '$EXP', 'Erste', NULL, t.today());
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a2'));
SELECT public.start_new_injury(t.id('pat_a1'), t.id('inj93_b'), '$EXP', 'Zweite', NULL, t.today());
SQL
PID_B=$!
sleep 0.7
WAITING="$("${P[@]}" -tAc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'race_b' AND wait_event_type = 'Lock'")"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$WAITING" = "1" ] && ok "zweiter Aufruf wartet auf den ersten (Lock)" || nok "zweiter Aufruf wartet nicht (wartend: $WAITING)"
[ "$RC_A" = "0" ] && ok "erster Aufruf erfolgreich" || nok "A: $(cat "$OUT/a")"
[ "$RC_B" != "0" ] && grep -q 'conflict' "$OUT/b" && ok "zweiter Aufruf: conflict" || nok "B: rc=$RC_B $(cat "$OUT/b")"
N="$("${P[@]}" -tAc "SELECT count(*) FROM public.injuries WHERE patient_id = t.id('pat_a1')")"
[ "$N" = "2" ] && ok "genau eine neue Verletzung" || nok "Verletzungen: $N"
N="$("${P[@]}" -tAc "SELECT count(*) FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL AND id = t.id('inj93_a')")"
[ "$N" = "1" ] && ok "die erste ist die aktive" || nok "aktive: $N"

# (b) gleiche ID
EXP2="$("${P[@]}" -tAc "SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a3') AND closed_on IS NULL")"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a2" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
SELECT public.start_new_injury(t.id('pat_a3'), t.id('inj93_c'), '$EXP2', 'Gleich', NULL, t.today());
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b2" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
SELECT public.start_new_injury(t.id('pat_a3'), t.id('inj93_c'), '$EXP2', 'Gleich', NULL, t.today());
SQL
PID_B=$!
sleep 0.7
WAITING="$("${P[@]}" -tAc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'race_b' AND wait_event_type = 'Lock'")"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$WAITING" = "1" ] && ok "gleiche ID: zweiter Aufruf wartet" || nok "gleiche ID: wartet nicht ($WAITING)"
[ "$RC_A" = "0" ] && [ "$RC_B" = "0" ] && ! grep -q '23505\|duplicate key' "$OUT/b2" && ok "gleiche ID: beide erfolgreich, kein 23505" || nok "A: $(cat "$OUT/a2") B: $(cat "$OUT/b2")"
N="$("${P[@]}" -tAc "SELECT count(*) FROM public.injuries WHERE patient_id = t.id('pat_a3')")"
[ "$N" = "2" ] && ok "gleiche ID: genau eine neue Verletzung" || nok "Verletzungen: $N"
