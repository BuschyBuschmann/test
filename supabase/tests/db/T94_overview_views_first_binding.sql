-- DB-T94 overview_views_first_binding (F2-8aK, M2/M3/L7-A7): (1) Kachel 4 zaehlt ab der ERSTEN Bindung, eine
-- Neubindung (Geraetewechsel, bound_at wird ueberschrieben) aendert counted_from nicht; first_bound_at ist
-- unveraenderlich und bleibt nach delete_my_data; (2) v_training_days: planned_count ist NULL oder >= done_count
-- (nie "3 von 2"); (3) v_exercise_feedback: eine geloeschte Uebung behaelt ihren Namen (Momentaufnahme).
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();

-- --- (1) erste Bindung zaehlt (pat_a2 ist beim Seed nur eingeladen) ---
SELECT t.as_admin();
UPDATE public.injuries SET started_on = t.today() - 20, reference_date = t.today() - 20 WHERE patient_id = t.id('pat_a2');
SELECT t.is((SELECT first_bound_at FROM public.patients WHERE id = t.id('pat_a2')), NULL::timestamptz, 'eingeladen, nie gebunden: first_bound_at NULL');
SELECT t.set_clock(now() - interval '10 days');
SELECT t.is(t.redeem('anon_a2_first', t.code('pat_a2')), 'ok', 'erste Bindung vor 10 Tagen');
SELECT t.reset_clock();
SELECT t.as_user(t.id('phys_a2'));
INSERT INTO t.codes SELECT 'pat_a2_new', code FROM public.regenerate_invitation(t.id('pat_a2'));
SELECT t.as_admin();
SELECT t.is(t.redeem('anon_a2_second', t.code('pat_a2_new')), 'ok_rebound', 'Neubindung heute');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is((SELECT (bound_at AT TIME ZONE 'UTC')::date FROM public.patients WHERE id = t.id('pat_a2')), t.today(), 'bound_at: Tag der Neubindung (ueberschrieben)');
SELECT t.is((SELECT (first_bound_at AT TIME ZONE 'UTC')::date FROM public.patients WHERE id = t.id('pat_a2')), t.today() - 10, 'first_bound_at: Tag der ersten Bindung bleibt');
SELECT t.is((SELECT counted_from || '/' || counted_from_reason FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a2')),
            (t.today() - 10) || '/binding', 'Training: Zaehlbeginn = erste Bindung, nicht die Neubindung');
-- first_bound_at laesst sich nicht mehr aendern (auch nicht durch direktes Schreiben)
SELECT t.as_admin();
UPDATE public.patients SET first_bound_at = now() WHERE id = t.id('pat_a2');
SELECT t.is((SELECT (first_bound_at AT TIME ZONE 'UTC')::date FROM public.patients WHERE id = t.id('pat_a2')), t.today() - 10, 'first_bound_at unveraenderlich');
SELECT t.is((SELECT first_bound_at IS NOT NULL FROM public.patients WHERE id = t.id('pat_a1')), true, 'Seed-Patient gebunden: first_bound_at gesetzt');
-- delete_my_data laesst die Patientenzeile und damit first_bound_at stehen
SELECT t.as_user(t.id('anon_a2_second'), true);
SELECT t.is(public.delete_my_data(), 'ok', 'delete_my_data');
SELECT t.as_admin();
SELECT t.is((SELECT (first_bound_at AT TIME ZONE 'UTC')::date FROM public.patients WHERE id = t.id('pat_a2')), t.today() - 10, 'first_bound_at nach delete_my_data erhalten');

-- --- (2) planned_count nie kleiner als done_count ---
CREATE TEMP TABLE items94 AS
  SELECT pi.id AS item, row_number() OVER (ORDER BY pi.position, pi.id) AS n
    FROM public.plan_items pi JOIN public.plans pl ON pl.id = pi.plan_id WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
GRANT SELECT ON items94 TO PUBLIC;
SELECT t.as_service();
-- Tag -3: zwei Sessions mit je 2 Positionen, zusammen 3 verschiedene erledigt (Plan zwischendurch geaendert)
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode, items)
SELECT t.id('ts94_a'), t.id('pat_a1'), pl.id, t.today() - 3, 'checklist', jsonb_build_array(1, 2) FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode, items)
SELECT t.id('ts94_b'), t.id('pat_a1'), pl.id, t.today() - 3, 'checklist', jsonb_build_array(1, 2) FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, plan_item_id, status)
SELECT t.id('er94_' || n), t.id('pat_a1'), CASE WHEN n = 3 THEN t.id('ts94_b') ELSE t.id('ts94_a') END, t.today() - 3, item, 'done'
  FROM items94 WHERE n <= 3;
-- Tag -4: eine Session mit 4 Positionen, 2 erledigt, 1 uebersprungen
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode, items)
SELECT t.id('ts94_c'), t.id('pat_a1'), pl.id, t.today() - 4, 'checklist', jsonb_build_array(1, 2, 3, 4) FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, plan_item_id, status)
SELECT t.id('er94c_' || n), t.id('pat_a1'), t.id('ts94_c'), t.today() - 4, item, CASE WHEN n <= 2 THEN 'done' ELSE 'skipped' END FROM items94 WHERE n <= 3;
-- Tag -6: leerer Snapshot -> NULL
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode, items)
SELECT t.id('ts94_d'), t.id('pat_a1'), pl.id, t.today() - 6, 'checklist', '[]' FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, plan_item_id, status)
SELECT t.id('er94d_1'), t.id('pat_a1'), t.id('ts94_d'), t.today() - 6, item, 'done' FROM items94 WHERE n = 1;
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT done_count || '/' || planned_count FROM public.v_training_days WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 3), '3/3', 'Trainingstag: 3 erledigt bei Snapshots mit 2 Positionen -> planned_count = 3, nie "3 von 2"');
SELECT t.is((SELECT done_count || '/' || planned_count FROM public.v_training_days WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 4), '2/4', 'Trainingstag: 2 erledigt von 4 geplant bleibt unveraendert');
SELECT t.is((SELECT planned_count FROM public.v_training_days WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 6), NULL::integer, 'Trainingstag mit leerem Snapshot: planned_count NULL (auch bei erledigter Position)');
SELECT t.ok(NOT EXISTS (SELECT 1 FROM public.v_training_days WHERE planned_count < done_count), 'Vertrag: planned_count ist nie kleiner als done_count');

-- --- (3) geloeschte Uebung behaelt ihren Namen ---
SELECT t.as_service();
INSERT INTO public.exercises (id, practice_id, name, description) VALUES (t.id('ex94_tmp'), t.id('practice_a'), 'Fluechtige Uebung', 'wird geloescht');
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode, items)
SELECT t.id('ts94_e'), t.id('pat_a1'), pl.id, t.today() - 2, 'checklist', jsonb_build_array(1) FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, plan_item_id, exercise_id, exercise_name, status)
SELECT t.id('er94e'), t.id('pat_a1'), t.id('ts94_e'), t.today() - 2, item, t.id('ex94_tmp'), 'Fluechtige Uebung', 'done' FROM items94 WHERE n = 1;
INSERT INTO public.session_checkups (id, patient_id, training_session_id, local_day, rating) VALUES (t.id('sc94_e'), t.id('pat_a1'), t.id('ts94_e'), t.today() - 2, 3);
INSERT INTO public.session_checkup_items (checkup_id, patient_id, plan_item_id, exercise_id, difficulty)
SELECT t.id('sc94_e'), t.id('pat_a1'), item, t.id('ex94_tmp'), 'hard' FROM items94 WHERE n = 1;
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT exercise_name FROM public.v_exercise_feedback WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 2), 'Fluechtige Uebung', 'Bewertungen: Name vor dem Loeschen der Uebung');
SELECT t.as_admin();
DELETE FROM public.exercises WHERE id = t.id('ex94_tmp');
SELECT t.is((SELECT count(*) FROM public.exercises WHERE id = t.id('ex94_tmp')), 0::bigint, 'Uebung geloescht');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT exercise_name || '/' || hard_count FROM public.v_exercise_feedback WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 2), 'Fluechtige Uebung/1', 'Bewertungen: geloeschte Uebung behaelt ihren Namen (Momentaufnahme aus dem Ergebnis)');
