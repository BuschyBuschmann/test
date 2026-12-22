-- DB-T45 seed_writes_without_binding (Plan 12.2, NEU-2, MINOR-C): service_role schreibt Verlauf
-- (training_sessions, exercise_results, session_checkups samt Positionen) und Termine fuer ungebundene Patienten ohne Patienten-JWT;
-- injury_id wird ueber die interne Variante korrekt gesetzt; ab L5 auch daily_checkups (samt Trigger-Warnzeichen)
-- und patient_questions; ab L7 practice_notes (Autor und Datum wie geliefert).
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
\o
SELECT pl.id AS plan_a2, pl.injury_id AS injury_a2 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a2') \gset
\o /dev/null
SELECT t.as_service();
SELECT t.lives(format('INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode, streak_after) VALUES (%L, %L, %L, %L, ''checklist'', 2)',
               t.id('ts_seed'), t.id('pat_a2'), :'plan_a2', t.today() - 1), 'service_role: Session fuer eingeladenen Patienten');
SELECT t.lives(format('INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, status) VALUES (%L, %L, %L, %L, ''done'')',
               t.id('er_seed'), t.id('pat_a2'), t.id('ts_seed'), t.today() - 1), 'service_role: Ergebnis');
SELECT t.lives(format('INSERT INTO public.session_checkups (id, patient_id, training_session_id, local_day, rating) VALUES (%L, %L, %L, %L, 4)',
               t.id('sc_seed'), t.id('pat_a2'), t.id('ts_seed'), t.today() - 1), 'service_role: Check-up');
SELECT t.lives(format('INSERT INTO public.session_checkup_items (checkup_id, patient_id, plan_item_id, difficulty) VALUES (%L, %L, gen_random_uuid(), ''easy'')',
               t.id('sc_seed'), t.id('pat_a2')), 'service_role: Check-up-Position');
SELECT t.lives(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, %L, 8, 3, 3, 0, ''none'', 3)',
               t.id('dc_seed'), t.id('pat_a2'), t.today() - 1), 'service_role: Tages-Check-up fuer eingeladenen Patienten');
SELECT t.lives(format('INSERT INTO public.patient_questions (id, patient_id, text) VALUES (%L, %L, ''Seed-Frage'')', t.id('q_seed'), t.id('pat_a2')), 'service_role: Frage');
SELECT t.lives(format('INSERT INTO public.practice_notes (id, patient_id, author_id, created_at, text) VALUES (%L, %L, %L, %L, ''Seed-Notiz'')',
               t.id('note_seed'), t.id('pat_a2'), t.id('phys_a2'), '2026-01-02 03:04:05+00'::timestamptz), 'service_role: Notiz mit gelieferten Werten fuer Autor und Datum');
SELECT t.lives(format('INSERT INTO public.appointments (id, patient_id, starts_at, title, created_by, created_by_role) VALUES (%L, %L, now(), ''Seed'', %L, ''physio'')',
               t.id('apt_seed'), t.id('pat_a2'), t.id('phys_a1')), 'service_role: Termin mit Physio-Rolle');
SELECT t.as_admin();
SELECT t.is((SELECT injury_id FROM public.training_sessions WHERE id = t.id('ts_seed')), :'injury_a2'::uuid, 'injury_id der Session gesetzt');
SELECT t.is((SELECT injury_id FROM public.exercise_results WHERE id = t.id('er_seed')), :'injury_a2'::uuid, 'injury_id des Ergebnisses gesetzt');
SELECT t.is((SELECT injury_id FROM public.session_checkups WHERE id = t.id('sc_seed')), :'injury_a2'::uuid, 'injury_id des Check-ups gesetzt');
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc_seed')), :'injury_a2'::uuid, 'injury_id des Tages-Check-ups gesetzt');
SELECT t.is((SELECT injury_id FROM public.patient_questions WHERE id = t.id('q_seed')), :'injury_a2'::uuid, 'injury_id der Frage gesetzt');
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE trigger_checkup_id = t.id('dc_seed') AND reason_code = 'pain_high'), 1::bigint, 'Trigger legt pain_high auch fuer Seed-Check-ups an');
SELECT t.is((SELECT injury_id FROM public.practice_notes WHERE id = t.id('note_seed')), :'injury_a2'::uuid, 'injury_id der Notiz gesetzt');
SELECT t.is((SELECT author_id FROM public.practice_notes WHERE id = t.id('note_seed')), t.id('phys_a2'), 'Seed behaelt den gelieferten Autor');
SELECT t.is((SELECT created_at FROM public.practice_notes WHERE id = t.id('note_seed')), '2026-01-02 03:04:05+00'::timestamptz, 'Seed behaelt das gelieferte Datum');
SELECT t.is((SELECT created_by_role FROM public.appointments WHERE id = t.id('apt_seed')), 'physio', 'Seed behaelt die gelieferte Rolle');
SELECT t.is(app.injury_for_patient_day(t.id('pat_a2'), t.today()), :'injury_a2'::uuid, 'interne Herleitung liefert die aktive Verletzung');
SELECT t.ok(NOT has_function_privilege('authenticated', 'app.active_injury_id_internal(uuid)', 'EXECUTE')
            AND NOT has_function_privilege('anon', 'app.active_injury_id_internal(uuid)', 'EXECUTE')
            AND NOT has_function_privilege('authenticated', 'app.injury_for_patient_day(uuid, date)', 'EXECUTE'),
            'interne Varianten nicht fuer API-Rollen ausfuehrbar');
