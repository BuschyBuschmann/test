#!/usr/bin/env bash
# DB-T95 (zwei Verbindungen, F2-8aK M5): Wettlauf Tages-Check-up (submit_daily_checkup) gegen start_new_injury
# desselben Patienten, beide Reihenfolgen. Beide Wege nehmen zuerst die Patientenzeile (Check-up FOR SHARE,
# Wechsel FOR UPDATE) und dann denselben Advisory-Lock.
# (a) Wechsel zuerst (offene Transaktion), Check-up wartet und landet in der NEUEN Verletzung.
# (b) Check-up zuerst (offene Transaktion), Wechsel wartet und haengt den Check-up in die neue Verletzung um.
# Erkennung von Mutationen: Wer wartet, wartet auf die Patientenzeile (Sperrart transactionid), nicht auf den
# Advisory-Lock. Entfaellt FOR UPDATE im Wechsel, wartet der zweite Weg auf 'advisory' -> Test scheitert; entfaellt
# die Sperre ganz, landet der Check-up in der alten Verletzung (a) bzw. wird nicht umgehaengt (b).
# NICHT erkennbar: Entfernen nur des Advisory-Locks in start_new_injury. Gegen den RPC-Weg ist er redundant (die
# Zeilensperre schliesst denselben Wettlauf); beobachtbar ist das Ergebnis identisch.
set -euo pipefail
P=("$PGBIN/psql" -X -q -d "$DB")
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT
ok()  { echo "ok - $1"; }
nok() { echo "not ok - $1"; exit 1; }

"${P[@]}" -v ON_ERROR_STOP=1 -c "SELECT t.seed_base()" >/dev/null
# Check-ups des Tages entfernen (Seed legt je einen fuer heute an)
"${P[@]}" -v ON_ERROR_STOP=1 >/dev/null <<SQL
DELETE FROM public.warning_signs WHERE patient_id IN (t.id('pat_a1'), t.id('pat_a3'));
DELETE FROM public.daily_checkups WHERE patient_id IN (t.id('pat_a1'), t.id('pat_a3'));
SQL

waiting_locktype() {  # Sperrart, auf die race_b wartet
  "${P[@]}" -tAc "SELECT coalesce(string_agg(DISTINCT l.locktype, ','), '') FROM pg_locks l JOIN pg_stat_activity a ON a.pid = l.pid WHERE a.application_name = 'race_b' AND NOT l.granted"
}

# (a) Wechsel zuerst
EXP="$("${P[@]}" -tAc "SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a3') AND closed_on IS NULL")"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
SELECT public.start_new_injury(t.id('pat_a3'), t.id('inj95_a'), '$EXP', 'Neu A', NULL, t.today());
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('anon_a3'), true);
SELECT public.submit_daily_checkup(t.id('dc95_a'), t.today(), 4, 3, 3, 0, 'none', 3);
SQL
PID_B=$!
sleep 0.7
WAIT_TYPE="$(waiting_locktype)"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$WAIT_TYPE" = "transactionid" ] && ok "(a) Check-up wartet auf die Patientenzeile des Wechsels" || nok "(a) Check-up wartet auf '$WAIT_TYPE'"
[ "$RC_A" = "0" ] && ok "(a) Wechsel erfolgreich" || nok "(a) Wechsel: $(cat "$OUT/a")"
[ "$RC_B" = "0" ] && ok "(a) Check-up erfolgreich" || nok "(a) Check-up: $(cat "$OUT/b")"
N="$("${P[@]}" -tAc "SELECT count(*) FROM public.daily_checkups WHERE id = t.id('dc95_a') AND injury_id = t.id('inj95_a')")"
[ "$N" = "1" ] && ok "(a) Check-up liegt in der neuen Verletzung" || nok "(a) Check-up nicht in der neuen Verletzung ($N)"

# (b) Check-up zuerst
EXP="$("${P[@]}" -tAc "SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL")"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a2" 2>&1 <<SQL &
SELECT t.as_user(t.id('anon_a1'), true);
BEGIN;
SELECT public.submit_daily_checkup(t.id('dc95_b'), t.today(), 4, 3, 3, 0, 'none', 3);
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b2" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
SELECT public.start_new_injury(t.id('pat_a1'), t.id('inj95_b'), '$EXP', 'Neu B', NULL, t.today());
SQL
PID_B=$!
sleep 0.7
WAIT_TYPE="$(waiting_locktype)"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$WAIT_TYPE" = "transactionid" ] && ok "(b) Wechsel wartet auf die Patientenzeile des Check-ups" || nok "(b) Wechsel wartet auf '$WAIT_TYPE'"
[ "$RC_A" = "0" ] && ok "(b) Check-up erfolgreich" || nok "(b) Check-up: $(cat "$OUT/a2")"
[ "$RC_B" = "0" ] && ok "(b) Wechsel erfolgreich" || nok "(b) Wechsel: $(cat "$OUT/b2")"
N="$("${P[@]}" -tAc "SELECT count(*) FROM public.daily_checkups WHERE id = t.id('dc95_b') AND injury_id = t.id('inj95_b')")"
[ "$N" = "1" ] && ok "(b) Check-up wurde in die neue Verletzung umgehaengt" || nok "(b) Check-up nicht umgehaengt ($N)"
