#!/usr/bin/env bash
# DB-T31 race_delete_vs_insert (Plan 12.2, M-4): Verbindung A haelt delete_my_data offen, B schreibt
# eine Session und C ein Ergebnis im Namen desselben Patienten -> B und C warten auf die Sperre und
# scheitern danach mit 42501; D (submit_session_checkup), E (submit_daily_checkup) und F (ask_physio)
# ebenso; danach keine Zeilen des Patienten in training_sessions/exercise_results/session_checkups/
# session_checkup_items/daily_checkups/warning_signs/patient_questions.
# Aufruf durch run_local_pg.sh mit DB (Wegwerf-Datenbank aus der Vorlage) und PGBIN.
set -euo pipefail
P=("$PGBIN/psql" -X -q -d "$DB")
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT
ok()  { echo "ok - $1"; }
nok() { echo "not ok - $1"; exit 1; }

"${P[@]}" -v ON_ERROR_STOP=1 -c "SELECT t.seed_base()" >/dev/null
PLAN="$("${P[@]}" -tAc "SELECT id FROM public.plans WHERE patient_id = t.id('pat_a1')")"

PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('anon_a1'), true);
BEGIN;
SELECT 'A:' || public.delete_my_data();
SELECT pg_sleep(3);
COMMIT;
SQL
PID_A=$!
sleep 1
PGAPPNAME=race_b "${P[@]}" >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('anon_a1'), true);
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode)
VALUES (gen_random_uuid(), t.id('pat_a1'), '$PLAN', current_date, 'checklist');
SQL
PID_B=$!
PGAPPNAME=race_c "${P[@]}" >"$OUT/c" 2>&1 <<SQL &
SELECT t.as_user(t.id('anon_a1'), true);
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, status)
VALUES (gen_random_uuid(), t.id('pat_a1'), t.id('ts_pat_a1'), current_date, 'done');
SQL
PID_C=$!
# D: submit_session_checkup (Definer, Patient unter FOR SHARE) wartet ebenfalls auf delete_my_data
PGAPPNAME=race_d "${P[@]}" >"$OUT/d" 2>&1 <<SQL &
SELECT t.as_user(t.id('anon_a1'), true);
SELECT public.submit_session_checkup(gen_random_uuid(), t.id('ts_pat_a1'), t.today(), 3, '[]');
SQL
PID_D=$!
# E: submit_daily_checkup (Definer, Patient unter FOR SHARE) wartet ebenfalls; F: ask_physio ebenso
PGAPPNAME=race_e "${P[@]}" >"$OUT/e" 2>&1 <<SQL &
SELECT t.as_user(t.id('anon_a1'), true);
SELECT public.submit_daily_checkup(gen_random_uuid(), t.today() - 1, 8, 3, 3, 3, 'none', 2);
SQL
PID_E=$!
PGAPPNAME=race_f "${P[@]}" >"$OUT/f" 2>&1 <<SQL &
SELECT t.as_user(t.id('anon_a1'), true);
SELECT public.ask_physio(gen_random_uuid(), 'Frage im Wettlauf');
SQL
PID_F=$!
sleep 1
WAITING="$("${P[@]}" -tAc "SELECT count(*) FROM pg_stat_activity WHERE application_name IN ('race_b', 'race_c', 'race_d', 'race_e', 'race_f') AND wait_event_type = 'Lock'")"
wait "$PID_A" || nok "Verbindung A (delete_my_data) fehlgeschlagen: $(cat "$OUT/a")"
wait "$PID_B" || true
wait "$PID_C" || true
wait "$PID_D" || true
wait "$PID_E" || true
wait "$PID_F" || true

[ "$WAITING" = "5" ] && ok "B, C, D, E und F warten auf die Sperre von delete_my_data (pg_stat_activity: Lock)" || nok "B/C/D/E/F warten nicht (wartend: $WAITING)"
grep -q 'A:ok' "$OUT/a" && ok "A: delete_my_data -> ok" || nok "A: $(cat "$OUT/a")"
grep -q 'patient_not_active' "$OUT/b" && ok "B (training_sessions) scheitert nach dem Warten mit 42501 patient_not_active" || nok "B: $(cat "$OUT/b")"
grep -q 'patient_not_active' "$OUT/c" && ok "C (exercise_results) scheitert nach dem Warten mit 42501 patient_not_active" || nok "C: $(cat "$OUT/c")"
grep -q 'patient_not_active' "$OUT/d" && ok "D (submit_session_checkup) scheitert nach dem Warten mit 42501 patient_not_active" || nok "D: $(cat "$OUT/d")"
grep -q 'patient_not_active' "$OUT/e" && ok "E (submit_daily_checkup) scheitert nach dem Warten mit 42501 patient_not_active" || nok "E: $(cat "$OUT/e")"
grep -q 'patient_not_active' "$OUT/f" && ok "F (ask_physio) scheitert nach dem Warten mit 42501 patient_not_active" || nok "F: $(cat "$OUT/f")"
N="$("${P[@]}" -tAc "SELECT (SELECT count(*) FROM public.training_sessions WHERE patient_id = t.id('pat_a1')) + (SELECT count(*) FROM public.exercise_results WHERE patient_id = t.id('pat_a1'))")"
[ "$N" = "0" ] && ok "danach keine Zeilen des Patienten in training_sessions/exercise_results" || nok "Restzeilen: $N"
N2="$("${P[@]}" -tAc "SELECT (SELECT count(*) FROM public.session_checkups WHERE patient_id = t.id('pat_a1')) + (SELECT count(*) FROM public.session_checkup_items WHERE patient_id = t.id('pat_a1'))")"
[ "$N2" = "0" ] && ok "danach keine Check-ups und Positionen des Patienten" || nok "Restzeilen Check-ups: $N2"
N3="$("${P[@]}" -tAc "SELECT (SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1')) + (SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')) + (SELECT count(*) FROM public.patient_questions WHERE patient_id = t.id('pat_a1'))")"
[ "$N3" = "0" ] && ok "danach keine Tages-Check-ups, Warnzeichen und Fragen des Patienten" || nok "Restzeilen Tages-Check-ups/Fragen: $N3"
S="$("${P[@]}" -tAc "SELECT status FROM public.patients WHERE id = t.id('pat_a1')")"
[ "$S" = "access_deleted" ] && ok "Status access_deleted" || nok "Status: $S"
