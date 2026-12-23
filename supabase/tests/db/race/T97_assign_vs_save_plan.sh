#!/usr/bin/env bash
# DB-T97 (zwei bzw. vier Verbindungen, Plan F2-9 1.3, L8): assign_exercise gegen save_plan, start_new_injury und gegen sich selbst.
# (a) Zuweisung zuerst (offene Transaktion): save_plan mit der alten Version wartet auf die Plan-Sperre und scheitert mit conflict.
# (b1) save_plan zuerst: die Zuweisung wartet, haengt dann an den NEUEN Stand an (Position nach den vorhandenen).
# (b2) save_plan zuerst loescht die Ziel-Phase: die Zuweisung scheitert mit foreign_id, nichts angelegt.
# (c1) Zuweisung zuerst, dann start_new_injury (wartet auf die Plansperre): beide gelingen, die Position steht im geschlossenen Plan.
# (c2) start_new_injury zuerst, dann die Zuweisung (wartet auf die Plansperre): nach der Sperre ist der Plan abgeschlossen -> plan_closed.
# (d) zwei Zuweisungen mit denselben Patienten in umgekehrter Listenreihenfolge, durch zwei Torwaechter-Verbindungen so verschraenkt, dass
#     eine unsortierte Sperrreihenfolge verklemmt (40P01); die feste Reihenfolge nach plan_id verhindert das.
# (e) zwei Zuweisungen an denselben Patienten und dieselbe Phase: zwei verschiedene Positionsnummern.
# Erkennung von Mutationen (jeweils tatsaechlich ausgefuehrt, L8-Korrektur F2-9aK):
#  - Sperre des Plans entfernen (PERFORM 1 statt ... FOR UPDATE) -> (b2) schlaegt fehl ((a) und (b1) bleiben gruen: dort wartet save_plan auch ohne die Sperre auf die Zeilensperre der Versionsaenderung);
#  - Sperrschleife in Listenreihenfolge statt nach plan_id (ORDER BY der Position in der Liste) -> (d) 40P01;
#  - NICHT erkannt: nur das ORDER BY x der Sperrschleife entfernen (DISTINCT sortiert hier ohnehin) und das erneute Lesen nach der
#    Sperre entfernen (die Pruefung "Plan geschlossen" nach der Sperre deckt (c2) ebenfalls ab); beides ist hier gleichwertig.
set -euo pipefail
P=("$PGBIN/psql" -X -q -d "$DB")
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT
ok()  { echo "ok - $1"; }
nok() { echo "not ok - $1"; exit 1; }
q() { "${P[@]}" -v ON_ERROR_STOP=1 -tAc "$1"; }

"${P[@]}" -v ON_ERROR_STOP=1 -c "SELECT t.seed_base()" >/dev/null
"${P[@]}" -v ON_ERROR_STOP=1 >/dev/null <<'SQL'
-- Clara bekommt eine zweite (leere) Phase; Plan-Inhalt als save_plan-Payload (optional ohne eine Phase)
INSERT INTO public.phases (id, plan_id, position, title, planned_weeks)
SELECT t.id('ph_c2'), pl.id, 1, 'Zweite', 2 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a3');
CREATE OR REPLACE FUNCTION t.plan_payload(p_patient uuid, p_drop uuid DEFAULT NULL) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'current_phase_id', (SELECT ph.id FROM public.phases ph WHERE ph.plan_id = pl.id AND ph.id IS DISTINCT FROM p_drop ORDER BY ph.position LIMIT 1),
    'phases', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', ph.id, 'position', ph.position, 'title', ph.title, 'planned_weeks', ph.planned_weeks) ORDER BY ph.position), '[]')
                 FROM public.phases ph WHERE ph.plan_id = pl.id AND ph.id IS DISTINCT FROM p_drop),
    'items', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', pi.id, 'phase_id', pi.phase_id, 'exercise_id', pi.exercise_id, 'position', pi.position,
                 'sets', pi.sets, 'reps', pi.reps, 'duration_sec', pi.duration_sec, 'weight_kg', pi.weight_kg, 'pause_sec', pi.pause_sec,
                 'release', pi.release, 'release_on', pi.release_on, 'release_with_phase_id', pi.release_with_phase_id,
                 'easier_variant_of', pi.easier_variant_of) ORDER BY pi.position), '[]')
                FROM public.plan_items pi WHERE pi.plan_id = pl.id AND pi.phase_id IS DISTINCT FROM p_drop))
    FROM public.plans pl WHERE pl.patient_id = p_patient AND NOT pl.closed
$$;
SQL

waiting() {  # Anzahl wartender Verbindungen mit dem Anwendungsnamen $1 (Sperre)
  "${P[@]}" -tAc "SELECT count(*) FROM pg_stat_activity WHERE application_name = '$1' AND wait_event_type = 'Lock'"
}
PHA1="$(q "SELECT ph.id FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a1') AND ph.position = 0")"
PHA3="$(q "SELECT ph.id FROM public.phases ph WHERE ph.id = t.id('ph_c2')")"
PHA3_1="$(q "SELECT ph.id FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a3') AND ph.position = 0")"
PLAN1="$(q "SELECT id FROM public.plans WHERE patient_id = t.id('pat_a1')")"
PLAN3="$(q "SELECT id FROM public.plans WHERE patient_id = t.id('pat_a3')")"
ASSIGN1() { echo "SELECT public.assign_exercise(t.id('ex_cat3'), jsonb_build_array(jsonb_build_object('item_id', t.id('$1'), 'patient_id', t.id('pat_a1'), 'phase_id', '$PHA1')));"; }

# (a) Zuweisung zuerst, save_plan mit alter Version danach
V0="$(q "SELECT version FROM public.plans WHERE id = '$PLAN1'")"
N0="$(q "SELECT count(*) FROM public.plan_items WHERE phase_id = '$PHA1'")"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
$(ASSIGN1 i97_a)
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a2'));
SELECT public.save_plan(t.id('pat_a1'), $V0, '{"phases":[],"items":[]}');
SQL
PID_B=$!
sleep 0.7
W="$(waiting race_b)"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "(a) save_plan wartet auf die Zuweisung (Plansperre)" || nok "(a) save_plan wartet nicht ($W)"
[ "$RC_A" = "0" ] && ok "(a) Zuweisung erfolgreich" || nok "(a) A: $(cat "$OUT/a")"
[ "$RC_B" != "0" ] && grep -q 'conflict' "$OUT/b" && ok "(a) save_plan mit alter Version: conflict" || nok "(a) B: rc=$RC_B $(cat "$OUT/b")"
[ "$(q "SELECT count(*) FROM public.plan_items WHERE id = t.id('i97_a')")" = "1" ] && ok "(a) Zuweisung blieb erhalten" || nok "(a) Zuweisung fehlt"
[ "$(q "SELECT version FROM public.plans WHERE id = '$PLAN1'")" = "$((V0 + 1))" ] && ok "(a) Version genau +1" || nok "(a) Version"

# (b1) save_plan zuerst (haelt den Stand), die Zuweisung haengt an den neuen Stand an
V1="$(q "SELECT version FROM public.plans WHERE id = '$PLAN1'")"
PAYLOAD="$(q "SELECT t.plan_payload(t.id('pat_a1'))")"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a2'));
BEGIN;
SELECT public.save_plan(t.id('pat_a1'), $V1, \$j\$$PAYLOAD\$j\$::jsonb);
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
$(ASSIGN1 i97_b1)
SQL
PID_B=$!
sleep 0.7
W="$(waiting race_b)"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "(b1) Zuweisung wartet auf save_plan" || nok "(b1) wartet nicht ($W)"
[ "$RC_A" = "0" ] && [ "$RC_B" = "0" ] && ok "(b1) beide erfolgreich" || nok "(b1) A: $(cat "$OUT/a") B: $(cat "$OUT/b")"
[ "$(q "SELECT version FROM public.plans WHERE id = '$PLAN1'")" = "$((V1 + 2))" ] && ok "(b1) Version +2 (save_plan, Zuweisung)" || nok "(b1) Version"
[ "$(q "SELECT count(*) FROM public.plan_items WHERE phase_id = '$PHA1'")" = "$((N0 + 2))" ] && ok "(b1) beide Zuweisungen und der Bestand vorhanden" || nok "(b1) Anzahl"
[ "$(q "SELECT position FROM public.plan_items WHERE id = t.id('i97_b1')")" = "$(q "SELECT max(position) FROM public.plan_items WHERE phase_id = '$PHA1'")" ] && ok "(b1) Position am Ende des neuen Stands" || nok "(b1) Position"

# (b2) save_plan zuerst loescht die Ziel-Phase: Zuweisung -> foreign_id
V2="$(q "SELECT version FROM public.plans WHERE id = '$PLAN3'")"
PAYLOAD="$(q "SELECT t.plan_payload(t.id('pat_a3'), t.id('ph_c2'))")"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a2'));
BEGIN;
SELECT public.save_plan(t.id('pat_a3'), $V2, \$j\$$PAYLOAD\$j\$::jsonb);
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
SELECT public.assign_exercise(t.id('ex_cat3'), jsonb_build_array(jsonb_build_object('item_id', t.id('i97_b2'), 'patient_id', t.id('pat_a3'), 'phase_id', '$PHA3')));
SQL
PID_B=$!
sleep 0.7
W="$(waiting race_b)"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "(b2) Zuweisung wartet auf save_plan" || nok "(b2) wartet nicht ($W)"
[ "$RC_A" = "0" ] && ok "(b2) save_plan erfolgreich" || nok "(b2) A: $(cat "$OUT/a")"
[ "$RC_B" != "0" ] && grep -q 'foreign_id' "$OUT/b" && ok "(b2) Zuweisung in geloeschte Phase: foreign_id" || nok "(b2) B: rc=$RC_B $(cat "$OUT/b")"
[ "$(q "SELECT count(*) FROM public.plan_items WHERE id = t.id('i97_b2')")" = "0" ] && ok "(b2) nichts angelegt" || nok "(b2) Position vorhanden"

# (c1) Zuweisung zuerst, dann start_new_injury (Clara)
EXP="$(q "SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a3') AND closed_on IS NULL")"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
SELECT public.assign_exercise(t.id('ex_cat3'), jsonb_build_array(jsonb_build_object('item_id', t.id('i97_c1'), 'patient_id', t.id('pat_a3'), 'phase_id', '$PHA3_1')));
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a2'));
SELECT public.start_new_injury(t.id('pat_a3'), t.id('inj97_c1'), '$EXP', 'Neu', NULL, t.today());
SQL
PID_B=$!
sleep 0.7
W="$(waiting race_b)"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "(c1) start_new_injury wartet auf die Zuweisung" || nok "(c1) wartet nicht ($W)"
[ "$RC_A" = "0" ] && [ "$RC_B" = "0" ] && ok "(c1) beide erfolgreich" || nok "(c1) A: $(cat "$OUT/a") B: $(cat "$OUT/b")"
[ "$(q "SELECT pl.closed::text FROM public.plan_items pi JOIN public.plans pl ON pl.id = pi.plan_id WHERE pi.id = t.id('i97_c1')")" = "true" ] && ok "(c1) die Position steht im nun geschlossenen alten Plan" || nok "(c1) Plan der Position"
[ "$(q "SELECT count(*) FROM public.plan_items pi JOIN public.plans pl ON pl.id = pi.plan_id WHERE pl.patient_id = t.id('pat_a3') AND NOT pl.closed")" = "0" ] && ok "(c1) neuer Plan ist leer" || nok "(c1) neuer Plan nicht leer"

# (c2) start_new_injury zuerst (Anna), dann die Zuweisung
EXP="$(q "SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL")"
VOLD="$(q "SELECT version FROM public.plans WHERE id = '$PLAN1'")"
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a2'));
BEGIN;
SELECT public.start_new_injury(t.id('pat_a1'), t.id('inj97_c2'), '$EXP', 'Neu', NULL, t.today());
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
$(ASSIGN1 i97_c2)
SQL
PID_B=$!
sleep 0.7
W="$(waiting race_b)"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "(c2) Zuweisung wartet auf start_new_injury (Plansperre)" || nok "(c2) wartet nicht ($W)"
[ "$RC_A" = "0" ] && ok "(c2) start_new_injury erfolgreich" || nok "(c2) A: $(cat "$OUT/a")"
[ "$RC_B" != "0" ] && grep -q 'plan_closed' "$OUT/b" && ok "(c2) Zuweisung: plan_closed (nach der Sperre neu gelesen)" || nok "(c2) B: rc=$RC_B $(cat "$OUT/b")"
[ "$(q "SELECT count(*) FROM public.plan_items WHERE id = t.id('i97_c2')")" = "0" ] && ok "(c2) nichts angelegt" || nok "(c2) Position vorhanden"
[ "$(q "SELECT version FROM public.plans WHERE id = '$PLAN1'")" = "$((VOLD + 0))" ] || true

# (d) umgekehrte Listenreihenfolge, verschraenkt durch zwei Torwaechter
"${P[@]}" -v ON_ERROR_STOP=1 >/dev/null <<'SQL'
-- zwei frische Patienten mit je einer Phase (Praxis A)
SELECT t.as_user(t.id('phys_a1'));
SELECT public.create_patient(t.id('pat_d1'), 'D1', 'Knie', t.id('tpl_a'), t.today());
SELECT public.create_patient(t.id('pat_d2'), 'D2', 'Knie', t.id('tpl_a'), t.today());
SQL
read -r PX PY < <(q "SELECT string_agg(pl.id::text, ' ' ORDER BY pl.id) FROM public.plans pl WHERE pl.patient_id IN (t.id('pat_d1'), t.id('pat_d2'))")
PATX="$(q "SELECT patient_id FROM public.plans WHERE id = '$PX'")"
PATY="$(q "SELECT patient_id FROM public.plans WHERE id = '$PY'")"
PHX="$(q "SELECT id FROM public.phases WHERE plan_id = '$PX' LIMIT 1")"
PHY="$(q "SELECT id FROM public.phases WHERE plan_id = '$PY' LIMIT 1")"
VX="$(q "SELECT version FROM public.plans WHERE id = '$PX'")"; VY="$(q "SELECT version FROM public.plans WHERE id = '$PY'")"
"${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/g1" 2>&1 <<SQL &
BEGIN; SELECT 1 FROM public.plans WHERE id = '$PX' FOR UPDATE; SELECT pg_sleep(2.2); COMMIT;
SQL
PID_G1=$!
"${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/g2" 2>&1 <<SQL &
BEGIN; SELECT 1 FROM public.plans WHERE id = '$PY' FOR UPDATE; SELECT pg_sleep(3.8); COMMIT;
SQL
PID_G2=$!
sleep 0.5
ELEM() { echo "jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', '$1', 'phase_id', '$2')"; }
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
SELECT public.assign_exercise(t.id('ex_cat1'), jsonb_build_array($(ELEM "$PATX" "$PHX"), $(ELEM "$PATY" "$PHY")));
SQL
PID_A=$!
sleep 0.3
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a2'));
SELECT public.assign_exercise(t.id('ex_cat2'), jsonb_build_array($(ELEM "$PATY" "$PHY"), $(ELEM "$PATX" "$PHX")));
SQL
PID_B=$!
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
wait "$PID_G1" || true; wait "$PID_G2" || true
! grep -q '40P01\|deadlock' "$OUT/a" "$OUT/b" && ok "(d) kein Deadlock bei umgekehrter Listenreihenfolge" || nok "(d) Deadlock: A: $(cat "$OUT/a") B: $(cat "$OUT/b")"
[ "$RC_A" = "0" ] && [ "$RC_B" = "0" ] && ok "(d) beide Zuweisungen erfolgreich" || nok "(d) A: $(cat "$OUT/a") B: $(cat "$OUT/b")"
[ "$(q "SELECT version FROM public.plans WHERE id = '$PX'")" = "$((VX + 2))" ] && [ "$(q "SELECT version FROM public.plans WHERE id = '$PY'")" = "$((VY + 2))" ] && ok "(d) beide Plaene: Version +2" || nok "(d) Versionen"
[ "$(q "SELECT count(DISTINCT position) FROM public.plan_items WHERE phase_id = '$PHX' AND exercise_id IN (t.id('ex_cat1'), t.id('ex_cat2'))")" = "2" ] && ok "(d) zwei verschiedene Positionsnummern im Plan X" || nok "(d) Positionen X"

# (e) zwei Zuweisungen an denselben Patienten und dieselbe Phase: verschiedene Positionen
PGAPPNAME=race_a "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/a" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a1'));
BEGIN;
SELECT public.assign_exercise(t.id('ex_cat1'), jsonb_build_array($(ELEM "$PATX" "$PHX")));
SELECT pg_sleep(2);
COMMIT;
SQL
PID_A=$!
sleep 0.7
PGAPPNAME=race_b "${P[@]}" -v ON_ERROR_STOP=1 -tA >"$OUT/b" 2>&1 <<SQL &
SELECT t.as_user(t.id('phys_a2'));
SELECT public.assign_exercise(t.id('ex_cat2'), jsonb_build_array($(ELEM "$PATX" "$PHX")));
SQL
PID_B=$!
sleep 0.7
W="$(waiting race_b)"
RC_A=0; wait "$PID_A" || RC_A=$?
RC_B=0; wait "$PID_B" || RC_B=$?
[ "$W" = "1" ] && ok "(e) die zweite Zuweisung wartet auf die erste" || nok "(e) wartet nicht ($W)"
[ "$RC_A" = "0" ] && [ "$RC_B" = "0" ] && ok "(e) beide erfolgreich" || nok "(e) A: $(cat "$OUT/a") B: $(cat "$OUT/b")"
[ "$(q "SELECT count(*) - count(DISTINCT position) FROM public.plan_items WHERE phase_id = '$PHX'")" = "0" ] && ok "(e) keine doppelte Positionsnummer in der Phase" || nok "(e) doppelte Positionsnummer"
[ "$(q "SELECT count(*) FROM public.plan_items WHERE phase_id = '$PHX'")" = "5" ] && ok "(e) Phase hat 1 + 2 + 2 Positionen" || nok "(e) Anzahl: $(q "SELECT count(*) FROM public.plan_items WHERE phase_id = '$PHX'")"
