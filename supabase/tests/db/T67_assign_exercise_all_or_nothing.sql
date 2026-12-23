-- DB-T67 assign_exercise_all_or_nothing (Plan F2-9 1.3, L8; Brief-Ergaenzung 8 UI-L8-26): gueltige Zuweisung legt je Patient
-- eine Position am Ende der gewaehlten Phase an (Version +1, Vorgaben der Uebung, null = ohne); jeder ungueltige Eintrag
-- (fremde Praxis, fremde Phase, Plan geschlossen, Phase aus anderem Plan, Plan ohne Phase, Freischaltung unvollstaendig,
-- doppelter Patient, Wert 0) aendert bei KEINEM Patienten etwas; Fehler je Patient im DETAIL; Aufrufer zuerst; jeder Status.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_user(t.id('phys_a1'));
INSERT INTO public.exercises (id, practice_id, name, description, default_sets, default_reps, default_duration_sec, default_weight_kg, pause_sec)
VALUES (t.id('ex67'), t.id('practice_a'), 'Zuweisbar', 'Mit Vorgaben', 3, 12, 40, 2.5, 45);
SELECT t.as_admin();
\o
SELECT ph.id AS ph_a1_1 FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a1') AND ph.position = 0 \gset
SELECT ph.id AS ph_a1_2 FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a1') AND ph.position = 1 \gset
SELECT ph.id AS ph_a3 FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a3') \gset
SELECT ph.id AS ph_b1 FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_b1') \gset
SELECT pl.id AS plan_a1, pl.version AS v_a1 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') \gset
SELECT pl.id AS plan_a3, pl.version AS v_a3 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a3') \gset
SELECT pl.id AS plan_a2, pl.version AS v_a2 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a2') \gset
SELECT count(*) AS n_a1_p1 FROM public.plan_items WHERE phase_id = :'ph_a1_1' \gset
SELECT count(*) AS n_a3 FROM public.plan_items WHERE plan_id = :'plan_a3' \gset
\o /dev/null

-- Fixture: Zustand von Plaenen und Positionen als Text (zum Vergleich "nichts geaendert")
CREATE OR REPLACE FUNCTION t.plans_state() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT coalesce(string_agg(pl.patient_id::text || ':' || pl.version || ':' ||
           (SELECT count(*) FROM public.plan_items pi WHERE pi.plan_id = pl.id), ';' ORDER BY pl.id), '') FROM public.plans pl
$$;
SELECT t.as_admin();
SELECT t.plans_state() AS st0 \gset
\o /dev/null

SELECT t.as_user(t.id('phys_a1'));
-- (1) Gueltig: A ohne Wertschluessel (Vorgaben), B mit null und eigenen Werten, vorbereitet mit Phase
SELECT t.lives(format($q$SELECT public.assign_exercise(%L, %L::jsonb)$q$, t.id('ex67'), jsonb_build_array(
  jsonb_build_object('item_id', t.id('i67_a1'), 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_1'),
  jsonb_build_object('item_id', t.id('i67_a3'), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'release', 'prepared',
                     'release_with_phase_id', :'ph_a3', 'sets', NULL, 'reps', 5, 'weight_kg', 7.25))), 'gueltige Zuweisung an zwei Patienten');
SELECT t.as_admin();
SELECT t.is((SELECT position FROM public.plan_items WHERE id = t.id('i67_a1')), :n_a1_p1::integer, 'Anna: Position am Ende der Phase (max + 1)');
SELECT t.is((SELECT position FROM public.plan_items WHERE id = t.id('i67_a3')), :n_a3::integer, 'Clara: Position am Ende');
SELECT t.is((SELECT version FROM public.plans WHERE id = :'plan_a1'), :v_a1 + 1, 'Anna: Plan-Version +1');
SELECT t.is((SELECT version FROM public.plans WHERE id = :'plan_a3'), :v_a3 + 1, 'Clara: Plan-Version +1');
SELECT t.is((SELECT updated_by FROM public.plans WHERE id = :'plan_a1'), t.id('phys_a1'), 'updated_by = Aufrufer');
SELECT t.is((SELECT concat_ws('/', sets, reps, duration_sec, weight_kg, pause_sec, release, release_on, release_with_phase_id IS NULL) FROM public.plan_items WHERE id = t.id('i67_a1')),
            '3/12/40/2.50/45/active/t', 'Anna: Vorgaben der Uebung uebernommen, aktiv');
SELECT t.is((SELECT concat_ws('/', coalesce(sets::text, 'NULL'), reps, duration_sec, weight_kg, pause_sec, release, release_with_phase_id = :'ph_a3') FROM public.plan_items WHERE id = t.id('i67_a3')),
            'NULL/5/40/7.25/45/prepared/t', 'Clara: null = ohne, eigener Wert, uebrige Vorgaben, vorbereitet mit Phase');
SELECT t.is((SELECT concat_ws('/', plan_id = :'plan_a1', phase_id = :'ph_a1_1', exercise_id = t.id('ex67')) FROM public.plan_items WHERE id = t.id('i67_a1')), 't/t/t', 'Plan, Phase, Uebung stimmen');
-- Patient sieht die Uebung danach (aktuelle Plan-Uebung, auch vorbereitet)
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.count(format('SELECT 1 FROM public.exercises WHERE id = %L', t.id('ex67'))), 1::bigint, 'Anna sieht die zugewiesene Uebung');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(t.count(format('SELECT 1 FROM public.exercises WHERE id = %L', t.id('ex67'))), 1::bigint, 'Clara sieht die vorbereitete Uebung');
-- Katalog-Uebung ist zuweisbar
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format($q$SELECT public.assign_exercise(%L, %L::jsonb)$q$, t.id('ex_cat3'), jsonb_build_array(
  jsonb_build_object('item_id', t.id('i67_cat'), 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_2', 'release', 'prepared', 'release_on', '2030-01-31'))), 'Katalog-Uebung vorbereitet ab Datum');
SELECT t.as_admin();
SELECT t.is((SELECT release_on::text FROM public.plan_items WHERE id = t.id('i67_cat')), '2030-01-31', 'Datum gespeichert');
SELECT t.plans_state() AS st1 \gset
\o /dev/null

-- (2) Alles oder nichts: je ein ungueltiger Eintrag neben gueltigen -> nichts geaendert
SELECT t.as_admin();
CREATE OR REPLACE FUNCTION t.bad_case(p_name text, p_bad jsonb, p_state text, p_msg text, p_like text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_good jsonb := jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a1'), 'phase_id', (SELECT ph.id FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a1') AND ph.position = 0));
BEGIN
  PERFORM t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex67'), jsonb_build_array(v_good, p_bad)), p_state, p_name || ' -> ' || p_msg, p_like);
  PERFORM t.as_admin();
  PERFORM t.is(t.plans_state(), current_setting('t.st1'), p_name || ': nichts geaendert (auch nicht beim gueltigen Patienten)');
  PERFORM t.as_user(t.id('phys_a1'));
END $$;
SELECT t.as_admin();
SELECT set_config('t.st1', :'st1', false);
SELECT t.as_user(t.id('phys_a1'));
SELECT t.bad_case('fremde Praxis', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_b1'), 'phase_id', :'ph_b1'), '42501', 'not_allowed', 'not_allowed');
SELECT t.bad_case('unbekannter Patient', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', gen_random_uuid(), 'phase_id', :'ph_a3'), '42501', 'not_allowed', 'not_allowed');
SELECT t.bad_case('Phase eines anderen Patienten', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a1_1'), 'P0001', 'foreign_id', 'foreign_id');
SELECT t.bad_case('Phase der Praxis B', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_b1'), 'P0001', 'foreign_id', 'foreign_id');
SELECT t.bad_case('unbekannte Phase', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', gen_random_uuid()), 'P0001', 'foreign_id', 'foreign_id');
SELECT t.bad_case('release_with_phase_id aus anderem Plan', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'release', 'prepared', 'release_with_phase_id', :'ph_a1_1'), 'P0001', 'foreign_id', 'foreign_id');
SELECT t.bad_case('Plan ohne Phase', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a2'), 'phase_id', :'ph_a3'), 'P0001', 'no_phase', 'no_phase');
SELECT t.bad_case('prepared ohne Datum und Phase', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'release', 'prepared'), '22023', 'invalid_release', 'invalid_release');
SELECT t.bad_case('prepared mit Datum und Phase', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'release', 'prepared', 'release_on', '2030-01-01', 'release_with_phase_id', :'ph_a3'), '22023', 'invalid_release', 'invalid_release');
SELECT t.bad_case('active mit Datum', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'release_on', '2030-01-01'), '22023', 'invalid_release', 'invalid_release');
SELECT t.bad_case('unbekannte Freischaltung', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'release', 'sofort'), '22023', 'invalid_release', 'invalid_release');
SELECT t.bad_case('Satzzahl 0', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'sets', 0), '22023', 'invalid_value', 'invalid_value');
SELECT t.bad_case('Wiederholungen negativ', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'reps', -2), '22023', 'invalid_value', 'invalid_value');
SELECT t.bad_case('Dauer 1,5', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'duration_sec', 1.5), '22023', 'invalid_value', 'invalid_value');
SELECT t.bad_case('Gewicht 0', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'weight_kg', 0), '22023', 'invalid_value', 'invalid_value');
SELECT t.bad_case('Gewicht 0,001 (rundet auf 0)', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'weight_kg', 0.001), '22023', 'invalid_value', 'invalid_value');
SELECT t.bad_case('Gewicht zu gross', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'weight_kg', 100000), '22023', 'invalid_value', 'invalid_value');
SELECT t.bad_case('Pause riesig', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'pause_sec', 99999999999), '22023', 'invalid_value', 'invalid_value');
SELECT t.bad_case('Zahl als Text', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'sets', 'drei'), '22023', 'invalid_payload', 'invalid_payload');
SELECT t.bad_case('unbekannter Schluessel', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'load_note', 'x'), '22023', 'invalid_payload', 'invalid_payload');
SELECT t.bad_case('Phase fehlt', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3')), '22023', 'invalid_payload', 'invalid_payload');
SELECT t.bad_case('item_id fehlt', jsonb_build_object('patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'), '22023', 'invalid_payload', 'invalid_payload');
SELECT t.bad_case('keine UUID', jsonb_build_object('item_id', 'abc', 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'), '22023', 'invalid_payload', 'invalid_payload');
SELECT t.bad_case('Datum ungueltig', jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'release', 'prepared', 'release_on', '2030-13-45'), '22023', 'invalid_payload', 'invalid_payload');
SELECT t.bad_case('Eintrag ist kein Objekt', '"x"'::jsonb, '22023', 'invalid_payload', 'invalid_payload');
-- doppelter Patient / doppelte item_id
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex67'), jsonb_build_array(
  jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'),
  jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))), '22023', 'doppelter Patient -> invalid_payload', 'invalid_payload');
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex67'), jsonb_build_array(
  jsonb_build_object('item_id', t.id('same'), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'),
  jsonb_build_object('item_id', t.id('same'), 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_1'))), '22023', 'doppelte item_id -> invalid_payload', 'invalid_payload');
-- Form der Liste
SELECT t.throws(format('SELECT public.assign_exercise(%L, ''[]'')', t.id('ex67')), '22023', 'leere Liste -> invalid_payload', 'invalid_payload');
SELECT t.throws(format('SELECT public.assign_exercise(%L, NULL)', t.id('ex67')), '22023', 'NULL -> invalid_payload', 'invalid_payload');
SELECT t.throws(format('SELECT public.assign_exercise(%L, ''{}'')', t.id('ex67')), '22023', 'Objekt statt Liste -> invalid_payload', 'invalid_payload');
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex67'),
  (SELECT jsonb_agg(jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', gen_random_uuid(), 'phase_id', gen_random_uuid())) FROM generate_series(1, 201))),
  '22023', '201 Eintraege -> invalid_payload', 'invalid_payload');
-- Uebung
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_b1'), jsonb_build_array(jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))),
                'P0001', 'Uebung der Praxis B -> foreign_id', 'foreign_id');
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', gen_random_uuid(), jsonb_build_array(jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))),
                'P0001', 'unbekannte Uebung -> foreign_id', 'foreign_id');
SELECT t.throws(format('SELECT public.assign_exercise(NULL, %L::jsonb)', jsonb_build_array(jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))),
                'P0001', 'Uebung NULL -> foreign_id', 'foreign_id');
SELECT t.as_admin();
SELECT t.is(t.plans_state(), :'st1', 'nach allen Fehlerfaellen: kein Plan veraendert');

-- (3) Fehler je Patient: Meldung = Code des ersten, DETAIL nennt alle
SELECT t.as_admin();
UPDATE public.plans SET closed = true WHERE id = :'plan_a3';
SELECT t.as_user(t.id('phys_a1'));
DO $$
DECLARE v_state text; v_msg text; v_detail text; v_ok boolean := false;
BEGIN
  BEGIN
    PERFORM public.assign_exercise(t.id('ex67'), jsonb_build_array(
      jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a1'), 'phase_id', gen_random_uuid()),
      jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', (SELECT ph.id FROM public.phases ph WHERE ph.plan_id = (SELECT id FROM public.plans WHERE patient_id = t.id('pat_a3')) LIMIT 1)),
      jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a2'), 'phase_id', gen_random_uuid())));
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT, v_detail = PG_EXCEPTION_DETAIL;
    v_ok := true;
  END;
  PERFORM t.ok(v_ok, 'drei fehlerhafte Patienten: Fehler');
  PERFORM t.is(v_msg, 'foreign_id', 'Meldung = Code des ersten fehlerhaften Patienten (Anna: fremde Phase)');
  PERFORM t.is(v_state, 'P0001', 'SQLSTATE P0001');
  PERFORM t.is((v_detail::jsonb) @> jsonb_build_array(
                 jsonb_build_object('patient_id', t.id('pat_a1'), 'code', 'foreign_id'),
                 jsonb_build_object('patient_id', t.id('pat_a3'), 'code', 'plan_closed'),
                 jsonb_build_object('patient_id', t.id('pat_a2'), 'code', 'no_phase')), true, 'DETAIL nennt alle drei Patienten mit ihrem Grund');
  PERFORM t.is(jsonb_array_length(v_detail::jsonb), 3, 'genau drei Eintraege');
END $$;
SELECT t.as_admin();
UPDATE public.plans SET closed = false WHERE id = :'plan_a3';
-- Plan geschlossen und zugleich Verletzung abgeschlossen (ohne aktive Verletzung): plan_closed
UPDATE public.injuries SET closed_on = t.today() WHERE patient_id = t.id('pat_a3');
UPDATE public.plans SET closed = true WHERE id = :'plan_a3';
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex67'), jsonb_build_array(jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))),
                'P0001', 'Patient ohne aktive Verletzung -> plan_closed', 'plan_closed');
SELECT t.as_admin();
UPDATE public.injuries SET closed_on = NULL WHERE patient_id = t.id('pat_a3');
UPDATE public.plans SET closed = false WHERE id = :'plan_a3';

-- (4) Aufrufer: Physio fremder Praxis, Patient
SELECT t.as_user(t.id('phys_b1'));
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), jsonb_build_array(jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))),
                '42501', 'Physio B fuer Patient der Praxis A -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_a1'), jsonb_build_array(jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_b1'), 'phase_id', :'ph_b1'))),
                'P0001', 'Physio B mit Uebung der Praxis A -> foreign_id (Uebung vor Patient)', 'foreign_id');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), jsonb_build_array(jsonb_build_object('item_id', gen_random_uuid(), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))),
                '42501', 'Patient -> not_allowed', 'not_allowed');
SELECT t.as_admin();
SELECT t.is(t.plans_state(), :'st1', 'danach weiter nichts geaendert');

-- (5) Jeder Patientenstatus zulaessig (wie save_plan, T44): eingeladen (Ben), geloescht, im Loeschen
UPDATE public.patients SET status = 'access_deleted' WHERE id = t.id('pat_a3');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), jsonb_build_array(jsonb_build_object('item_id', t.id('i67_del'), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))),
               'Status access_deleted: Zuweisung moeglich');
SELECT t.as_admin();
UPDATE public.patients SET status = 'deleting' WHERE id = t.id('pat_a3');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat2'), jsonb_build_array(jsonb_build_object('item_id', t.id('i67_del2'), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))),
               'Status deleting: Zuweisung moeglich');
-- Ben (eingeladen) mit Phase ueber save_plan
SELECT t.is(t.save_plan('pat_a2', format($q$ {"current_phase_id": "{{ph_ben}}", "phases": [{"id": "{{ph_ben}}", "position": 0, "title": "P", "planned_weeks": 1}], "items": []} $q$)), 2, 'Ben: Plan mit einer Phase');
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat1'), jsonb_build_array(jsonb_build_object('item_id', t.id('i67_ben'), 'patient_id', t.id('pat_a2'), 'phase_id', t.id('ph_ben')))),
               'Status invited: Zuweisung moeglich');
SELECT t.is((SELECT position FROM public.plan_items WHERE id = t.id('i67_ben')), 0, 'leere Phase: Position 0');

-- (5b) Position am Ende der GEWAEHLTEN Phase: hat eine andere Phase desselben Plans die hoehere Position, zaehlt sie nicht mit
SELECT t.as_admin();
INSERT INTO public.plan_items (id, plan_id, phase_id, exercise_id, position) VALUES (t.id('i67_far'), :'plan_a1', :'ph_a1_2', t.id('ex_cat1'), 50);
SELECT max(position) AS max_p1 FROM public.plan_items WHERE phase_id = :'ph_a1_1' \gset
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat2'), jsonb_build_array(jsonb_build_object('item_id', t.id('i67_pos'), 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_1'))),
               'Zuweisung in Phase 1, Phase 2 desselben Plans hat Position 50');
SELECT t.as_admin();
SELECT t.is((SELECT position FROM public.plan_items WHERE id = t.id('i67_pos')), :max_p1::integer + 1, 'Position = hoechste Position der gewaehlten Phase + 1 (nicht ueber den ganzen Plan: nicht 51)');
SELECT t.is((SELECT position FROM public.plan_items WHERE id = t.id('i67_far')), 50, 'Position in der anderen Phase blieb unveraendert');
-- Ueberlauf der Position: hoechste Position 2147483647 in der Phase -> 22003, nichts angelegt, Version unveraendert
SELECT t.as_admin();
INSERT INTO public.plan_items (id, plan_id, phase_id, exercise_id, position) VALUES (t.id('i67_max'), :'plan_a1', :'ph_a1_2', t.id('ex_cat3'), 2147483647);
SELECT pl.version AS v_ovf FROM public.plans pl WHERE pl.id = :'plan_a1' \gset
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat2'), jsonb_build_array(jsonb_build_object('item_id', t.id('i67_ovf'), 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_2'))),
                '22003', 'Position 2147483647 in der Phase: Ueberlauf -> 22003');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.plan_items WHERE id = t.id('i67_ovf')), 0::bigint, 'Ueberlauf: nichts angelegt');
SELECT t.is((SELECT version FROM public.plans WHERE id = :'plan_a1'), :v_ovf::integer, 'Ueberlauf: Plan-Version unveraendert');
DELETE FROM public.plan_items WHERE id = t.id('i67_max');

-- (6) Zusammenspiel: save_plan mit alter Version scheitert nach der Zuweisung (conflict)
SELECT t.as_admin();
SELECT pl.version AS v_a1_now FROM public.plans pl WHERE pl.id = :'plan_a1' \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a2'));
SELECT t.throws(format('SELECT public.save_plan(%L, %s, ''{"phases":[],"items":[]}'')', t.id('pat_a1'), :v_a1_now - 1), 'P0001', 'offener Plan-Editor mit alter Version -> conflict', 'conflict');
SELECT t.is(t.count(format('SELECT 1 FROM public.plan_items WHERE id = %L', t.id('i67_a1'))), 1::bigint, 'Zuweisung blieb erhalten');
