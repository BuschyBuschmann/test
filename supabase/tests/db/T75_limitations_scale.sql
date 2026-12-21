-- DB-T75 limitations_scale (Plan 12.2, 6.2, O-19; F2-6a): limitations ist ein Einzelwert aus
-- none/mild/marked/severe; Listen, andere Werte, Gross-/Kleinschreibung, leer, NULL -> Fehler.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.lives(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, %L, 3)', gen_random_uuid(), t.d(i), v), 'limitations = ' || v || ' angenommen')
  FROM (VALUES (1, 'none'), (2, 'mild'), (3, 'marked'), (4, 'severe')) x(i, v);
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, %L, 3)', gen_random_uuid(), t.d(10), v), '22023', 'limitations = ' || coalesce(nullif(v, ''), '(leer)') || ' abgelehnt', 'invalid_limitations')
  FROM (VALUES (''), ('light'), ('None'), ('SEVERE'), ('{none,mild}'), ('["none"]'), ('none,mild'), ('keine'), ('stark')) x(v);
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, NULL, 3)', gen_random_uuid(), t.d(10)), '22023', 'limitations NULL abgelehnt', 'invalid_limitations');
SELECT t.as_admin();
SELECT t.is((SELECT string_agg(limitations, ',' ORDER BY local_day) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1')), 'none,mild,marked,severe', 'genau die vier gueltigen gespeichert');
SELECT t.is((SELECT data_type FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'daily_checkups' AND column_name = 'limitations'), 'text', 'limitations ist ein Einzelwert (text), keine Liste');
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, %L, 3, 3, 3, 0, ''light'', 3)', gen_random_uuid(), t.id('pat_a1'), t.d(11)), '23514', 'CHECK limitations in der Tabelle');
