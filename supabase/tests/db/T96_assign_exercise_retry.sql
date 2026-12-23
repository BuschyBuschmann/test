-- DB-T96 assign_exercise_retry (Plan F2-9 1.3 Nr. 5, L8): Wiederholung mit denselben IDs (verlorene Antwort) erzeugt keine zweite
-- Position und erhoeht die Version nicht, auch nach Verschieben der Position, Phasenwechsel oder Verletzungswechsel;
-- eine item_id, die woanders hingehoert (anderer Patient, andere Uebung), -> foreign_id; gemischt (eine vorhanden, eine neu):
-- nur die neue wird angelegt, nur deren Plan steigt.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_admin();
\o
SELECT ph.id AS ph_a1_1 FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a1') AND ph.position = 0 \gset
SELECT ph.id AS ph_a1_2 FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a1') AND ph.position = 1 \gset
SELECT ph.id AS ph_a3 FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a3') \gset
SELECT pl.id AS plan_a1 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') \gset
SELECT pl.id AS plan_a3 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a3') \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a1'));
SELECT jsonb_build_array(
  jsonb_build_object('item_id', t.id('i96_a1'), 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_1'),
  jsonb_build_object('item_id', t.id('i96_a3'), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'sets', 4)) AS payload \gset
\o /dev/null
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), :'payload'), 'erster Aufruf');
SELECT t.as_admin();
SELECT version AS v1_a1 FROM public.plans WHERE id = :'plan_a1' \gset
SELECT version AS v1_a3 FROM public.plans WHERE id = :'plan_a3' \gset
SELECT count(*) AS n1 FROM public.plan_items WHERE exercise_id = t.id('ex_cat3') \gset
\o /dev/null
SELECT t.is(:n1::integer, 2, 'zwei Positionen angelegt');

-- Wiederholung (Antwort ging verloren), auch durch einen Kollegen mit derselben Anfrage
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), :'payload'), 'identische Wiederholung gelingt');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), :'payload'), 'Wiederholung durch den Kollegen der Praxis gelingt');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.plan_items WHERE exercise_id = t.id('ex_cat3')), :n1::bigint, 'keine zweite Position');
SELECT t.is((SELECT version FROM public.plans WHERE id = :'plan_a1'), :v1_a1, 'Version von Annas Plan unveraendert');
SELECT t.is((SELECT version FROM public.plans WHERE id = :'plan_a3'), :v1_a3, 'Version von Claras Plan unveraendert');

-- Wiederholung mit geaenderten Werten: die Wiederholung aendert nichts (Werte werden nicht uebernommen)
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), jsonb_build_array(
  jsonb_build_object('item_id', t.id('i96_a3'), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3', 'sets', 9))), 'Wiederholung mit anderem Wert gelingt ohne Wirkung');
SELECT t.as_admin();
SELECT t.is((SELECT sets FROM public.plan_items WHERE id = t.id('i96_a3')), 4, 'Wert der ersten Anlage bleibt');

-- nach Verschieben (save_plan mit anderer Phase und Position) und nach Phasenwechsel
SELECT version AS v_now FROM public.plans WHERE id = :'plan_a1' \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(public.set_current_phase(t.id('pat_a1'), :'ph_a1_2'), :v_now + 1, 'Phasenwechsel erhoeht die Version');
SELECT t.as_admin();
UPDATE public.plan_items SET phase_id = :'ph_a1_2', position = 99 WHERE id = t.id('i96_a1');
SELECT version AS v2_a1 FROM public.plans WHERE id = :'plan_a1' \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), :'payload'), 'Wiederholung nach Verschieben und Phasenwechsel gelingt');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.plan_items WHERE exercise_id = t.id('ex_cat3') AND plan_id = :'plan_a1'), 1::bigint, 'weiter genau eine Position bei Anna');
SELECT t.is((SELECT version FROM public.plans WHERE id = :'plan_a1'), :v2_a1, 'Version unveraendert');
SELECT t.is((SELECT position FROM public.plan_items WHERE id = t.id('i96_a1')), 99, 'verschobene Position bleibt, wird nicht neu angelegt');

-- Verletzungswechsel (start_new_injury): die Position steht im geschlossenen Plan; die Wiederholung ist kein plan_closed
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.start_new_injury(%L, %L, (SELECT id FROM public.injuries WHERE patient_id = %L AND closed_on IS NULL), ''Neu'', NULL, %L)',
                      t.id('pat_a3'), t.id('inj96'), t.id('pat_a3'), t.today()), 'Verletzungswechsel bei Clara');
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), :'payload'), 'Wiederholung nach Verletzungswechsel: Erfolg ohne Wirkung (kein plan_closed)');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.plan_items pi JOIN public.plans pl ON pl.id = pi.plan_id WHERE pl.patient_id = t.id('pat_a3') AND pi.exercise_id = t.id('ex_cat3')), 1::bigint, 'keine Position im neuen Plan');
SELECT t.is((SELECT version FROM public.plans WHERE id = :'plan_a3'), :v1_a3, 'Version des geschlossenen Plans unveraendert');
SELECT t.is((SELECT version FROM public.plans pl WHERE pl.patient_id = t.id('pat_a3') AND NOT pl.closed), 1, 'Version des neuen Plans unveraendert');
-- eine NEUE Zuweisung (neue ID) geht in den neuen Plan; ohne Phase im neuen Plan -> no_phase
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), jsonb_build_array(
  jsonb_build_object('item_id', t.id('i96_new'), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))), 'P0001', 'neue ID nach Wechsel: neuer Plan ohne Phase -> no_phase', 'no_phase');

-- item_id gehoert woanders hin
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), jsonb_build_array(
  jsonb_build_object('item_id', t.id('i96_a1'), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph_a3'))), 'P0001', 'item_id eines anderen Patienten -> foreign_id', 'foreign_id');
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat2'), jsonb_build_array(
  jsonb_build_object('item_id', t.id('i96_a1'), 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_1'))), 'P0001', 'item_id mit anderer Uebung -> foreign_id', 'foreign_id');
SELECT t.as_admin();
SELECT t.is(t.count(format('SELECT 1 FROM public.plan_items WHERE id = %L', t.id('i96_a1'))), 1::bigint, 'bestehende Position unberuehrt');
-- ID einer Position aus der Praxis B (Fremdheit ohne Orakel: dieselbe Antwort wie bei jeder fremden ID)
\o
SELECT pi.id AS item_b1 FROM public.plan_items pi JOIN public.plans pl ON pl.id = pi.plan_id WHERE pl.patient_id = t.id('pat_b1') LIMIT 1 \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), jsonb_build_array(
  jsonb_build_object('item_id', :'item_b1'::uuid, 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_2'))),
  'P0001', 'item_id der Praxis B -> foreign_id', 'foreign_id');

-- gemischt: eine vorhandene, eine neue ID
SELECT t.as_admin();
SELECT version AS v3_a1 FROM public.plans WHERE id = :'plan_a1' \gset
SELECT pl.id AS plan_a3b FROM public.plans pl WHERE pl.patient_id = t.id('pat_a3') AND NOT pl.closed \gset
SELECT version AS v3_a3 FROM public.plans WHERE id = :'plan_a3b' \gset
SELECT t.as_user(t.id('phys_a1'));
SELECT t.save_plan('pat_a3', format($q$ {"current_phase_id": "{{ph96}}", "phases": [{"id": "{{ph96}}", "position": 0, "title": "P", "planned_weeks": 1}], "items": []} $q$));
\o
SELECT t.id('ph96') AS ph96 \gset
\o /dev/null
SELECT t.as_admin();
SELECT version AS v4_a3 FROM public.plans WHERE id = :'plan_a3b' \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_cat3'), jsonb_build_array(
  jsonb_build_object('item_id', t.id('i96_a1'), 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_1'),
  jsonb_build_object('item_id', t.id('i96_mix'), 'patient_id', t.id('pat_a3'), 'phase_id', :'ph96'))), 'gemischt: eine vorhandene, eine neue ID');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.plan_items WHERE id = t.id('i96_mix')), 1::bigint, 'die neue Position wurde angelegt');
SELECT t.is((SELECT count(*) FROM public.plan_items WHERE exercise_id = t.id('ex_cat3') AND plan_id = :'plan_a1'), 1::bigint, 'die vorhandene wurde nicht verdoppelt');
SELECT t.is((SELECT version FROM public.plans WHERE id = :'plan_a1'), :v3_a1, 'Annas Version unveraendert (nichts angelegt)');
SELECT t.is((SELECT version FROM public.plans WHERE id = :'plan_a3b'), :v4_a3 + 1, 'Claras neuer Plan: Version +1');
