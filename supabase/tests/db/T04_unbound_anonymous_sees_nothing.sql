-- DB-T04 unbound_anonymous_sees_nothing (Plan 12.2, 6.14): anonyme, ungebundene Sitzung
-- (Rolle authenticated, is_anonymous = true, keine Bindung): alle Tabellen 0 Zeilen bzw. kein Recht.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_unbound'), true);
\o
SELECT id AS plan_a1 FROM public.plans WHERE patient_id = t.id('pat_a1') \gset
\o /dev/null
SELECT t.as_user(t.id('anon_unbound'), true);

DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT n.nspname, c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname IN ('public', 'app') AND c.relkind IN ('r', 'v', 'm', 'p')
            ORDER BY 1, 2 LOOP
    PERFORM t.ok(t.sees_nothing(format('SELECT 1 FROM %I.%I', r.nspname, r.relname)),
                 format('ungebunden: %s.%s 0 Zeilen oder kein Recht', r.nspname, r.relname));
  END LOOP;
END $$;
-- Hilfsfunktionen liefern nichts
SELECT t.is(app.current_patient_id(), NULL::uuid, 'current_patient_id() = null');
SELECT t.is(app.current_physio_practice(), NULL::uuid, 'current_physio_practice() = null');
SELECT t.is(app.patient_can_see_exercise(t.id('ex_cat1')), false, 'patient_can_see_exercise = false');
-- Schreiben scheitert
SELECT t.throws(format('INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode) VALUES (%L, %L, %L, current_date, ''checklist'')',
                gen_random_uuid(), t.id('pat_a1'), :'plan_a1'), '42501', 'ungebunden: INSERT training_sessions (fremder Patient, echter Plan) verweigert');
SELECT t.throws(format('SELECT public.submit_session_checkup(%L, %L, current_date, 3, ''[]'')', gen_random_uuid(), t.id('ts_pat_a1')),
                '42501', 'ungebunden: submit_session_checkup verweigert', 'not_allowed');
SELECT t.throws(format('INSERT INTO public.session_checkups (id, patient_id, training_session_id, local_day, rating) VALUES (%L, %L, %L, current_date, 3)',
                gen_random_uuid(), t.id('pat_a1'), t.id('ts_pat_a1')), '42501', 'ungebunden: INSERT session_checkups verweigert');
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, current_date, 3, 3, 3, 0, ''none'', 3)', gen_random_uuid()),
                '42501', 'ungebunden: submit_daily_checkup verweigert (auch bei vorhandenem Tag/fremder ID: kein Orakel)', 'not_allowed');
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, current_date - 30, 3, 3, 3, 0, ''none'', 3)', t.id('dc_pat_a1')),
                '42501', 'ungebunden: fremde Check-up-ID und ungueltiger Tag -> not_allowed, nicht invalid_local_day/idempotency_mismatch', 'not_allowed');
SELECT t.throws(format('SELECT public.ask_physio(%L, ''Frage'')', gen_random_uuid()), '42501', 'ungebunden: ask_physio verweigert', 'not_allowed');
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, current_date, 3, 3, 3, 0, ''none'', 3)',
                gen_random_uuid(), t.id('pat_a1')), '42501', 'ungebunden: INSERT daily_checkups verweigert');
SELECT t.throws(format('INSERT INTO public.patient_questions (id, patient_id, text) VALUES (%L, %L, ''x'')', gen_random_uuid(), t.id('pat_a1')),
                '42501', 'ungebunden: INSERT patient_questions verweigert');
SELECT t.throws(format('INSERT INTO public.warning_signs (patient_id, source, layer, reason_code) VALUES (%L, ''checkup'', ''server'', ''pain_high'')', t.id('pat_a1')),
                '42501', 'ungebunden: INSERT warning_signs verweigert');
SELECT t.throws(format('INSERT INTO public.appointments (patient_id, starts_at, title) VALUES (%L, now(), ''x'')', t.id('pat_a1')),
                '42501', 'ungebunden: INSERT appointments verweigert');
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, ''x'')', gen_random_uuid(), t.id('pat_a1')),
                '42501', 'ungebunden: INSERT practice_notes verweigert');
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, true)', t.id('q_pat_a1')), '42501', 'ungebunden: mark_question_discussed verweigert', 'not_allowed');
SELECT t.throws(format('SELECT public.mark_warnings_seen(%L, ARRAY[]::uuid[])', t.id('pat_a1')), '42501', 'ungebunden: mark_warnings_seen verweigert', 'not_allowed');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, NULL, ''Knie'', NULL, %L)', t.id('pat_a1'), gen_random_uuid(), t.today()), '42501', 'ungebunden: start_new_injury verweigert', 'not_allowed');
