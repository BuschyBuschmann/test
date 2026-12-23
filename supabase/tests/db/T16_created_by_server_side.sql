-- DB-T16 created_by_server_side (Plan 12.2, 6.3, m-3): gefaelschtes created_by/created_by_role
-- wird ueberschrieben (appointments, plan_templates, exercise_images); bei exercises ist created_by ab L8 per INSERT
-- nicht mehr setzbar (Spalten-INSERT), der Trigger setzt es.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_user(t.id('anon_a1'), true);
INSERT INTO public.appointments (id, patient_id, starts_at, title, created_by, created_by_role)
VALUES (t.id('apt_fake'), t.id('pat_a1'), now(), 'gefaelscht', t.id('phys_a1'), 'physio');
SELECT t.as_user(t.id('phys_a1'));
INSERT INTO public.appointments (id, patient_id, starts_at, title, created_by, created_by_role)
VALUES (t.id('apt_fake2'), t.id('pat_a1'), now(), 'gefaelscht', t.id('anon_a1'), 'patient');
-- L8: Spalten-INSERT; created_by/created_by_role liefert der Client nie (Faelschung wird verweigert), der Trigger setzt sie
SELECT t.throws(format('INSERT INTO public.exercises (id, practice_id, name, description, created_by, created_by_role) VALUES (%L, %L, ''Neu'', ''Neu'', %L, ''seed'')',
                       t.id('ex_fake0'), t.id('practice_a'), t.id('phys_a2')), '42501', 'Uebung: created_by/created_by_role per INSERT nicht setzbar');
INSERT INTO public.exercises (id, practice_id, name, description)
VALUES (t.id('ex_fake'), t.id('practice_a'), 'Neu', 'Neu');
INSERT INTO public.exercise_images (id, exercise_id, kind, position)
VALUES (t.id('img_fake'), t.id('ex_fake'), 'other', 0);
INSERT INTO public.plan_templates (id, practice_id, name, created_by, created_by_role)
VALUES (t.id('tpl_fake'), t.id('practice_a'), 'Neu', t.id('phys_b1'), 'patient');
SELECT t.as_admin();
SELECT t.is((SELECT created_by::text || '/' || created_by_role FROM public.appointments WHERE id = t.id('apt_fake')),
            t.id('anon_a1')::text || '/patient', 'Patient-Termin: created_by = Aufrufer, Rolle patient');
SELECT t.is((SELECT created_by::text || '/' || created_by_role FROM public.appointments WHERE id = t.id('apt_fake2')),
            t.id('phys_a1')::text || '/physio', 'Physio-Termin: created_by = Aufrufer, Rolle physio');
SELECT t.is((SELECT created_by::text || '/' || created_by_role FROM public.exercises WHERE id = t.id('ex_fake')),
            t.id('phys_a1')::text || '/physio', 'Uebung: created_by = Aufrufer');
SELECT t.is((SELECT created_by::text || '/' || created_by_role FROM public.exercise_images WHERE id = t.id('img_fake')),
            t.id('phys_a1')::text || '/physio', 'Uebungsbild: created_by = Aufrufer, Rolle physio');
SELECT t.is((SELECT created_by_role FROM public.exercise_images WHERE id = t.id('img_a1')), 'seed', 'Uebungsbild per privilegierter Sitzung: Rolle seed');
SELECT t.is((SELECT created_by::text || '/' || created_by_role FROM public.plan_templates WHERE id = t.id('tpl_fake')),
            t.id('phys_a1')::text || '/physio', 'Vorlage: created_by = Aufrufer');
SELECT t.ok((SELECT bool_and(tgenabled = 'O') FROM pg_trigger WHERE tgname = 't30_set_created_by') AND
            (SELECT count(*) FROM pg_trigger WHERE tgname = 't30_set_created_by') = 4, 'Trigger an 4 Tabellen aktiv');
