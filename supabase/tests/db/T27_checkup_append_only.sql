-- DB-T27 checkup_append_only (Plan 12.2; F2-6a): Patient (und Physio, anonyme Sitzung) koennen
-- daily_checkups und session_checkups weder direkt einfuegen noch aendern oder loeschen; der Schreibweg
-- ist ausschliesslich die RPC; der Physio liest nur.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
CREATE FUNCTION pg_temp.run(p_role text, p_sql text, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_role = 'patient' THEN PERFORM t.as_user(t.id('anon_a1'), true);
  ELSIF p_role = 'physio' THEN PERFORM t.as_user(t.id('phys_a1'));
  ELSE PERFORM t.as_anon(); END IF;
  PERFORM t.throws(p_sql, '42501', p_msg);
END $$;
SELECT pg_temp.run(r, format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, current_date - 40, 3, 3, 3, 0, ''none'', 3)', gen_random_uuid(), t.id('pat_a1')), r || ': INSERT daily_checkups -> 42501')
  FROM unnest(ARRAY['patient', 'physio', 'anon']) r;
SELECT pg_temp.run(r, format('UPDATE public.daily_checkups SET pain = 0 WHERE id = %L', t.id('dc_pat_a1')), r || ': UPDATE daily_checkups -> 42501')
  FROM unnest(ARRAY['patient', 'physio', 'anon']) r;
SELECT pg_temp.run(r, format('DELETE FROM public.daily_checkups WHERE id = %L', t.id('dc_pat_a1')), r || ': DELETE daily_checkups -> 42501')
  FROM unnest(ARRAY['patient', 'physio', 'anon']) r;
SELECT pg_temp.run(r, format('UPDATE public.session_checkups SET rating = 1 WHERE id = %L', t.id('sc_pat_a1')), r || ': UPDATE session_checkups -> 42501')
  FROM unnest(ARRAY['patient', 'physio', 'anon']) r;
SELECT pg_temp.run(r, format('DELETE FROM public.session_checkups WHERE id = %L', t.id('sc_pat_a1')), r || ': DELETE session_checkups -> 42501')
  FROM unnest(ARRAY['patient', 'physio', 'anon']) r;
SELECT t.as_admin();
SELECT t.is((SELECT pain FROM public.daily_checkups WHERE id = t.id('dc_pat_a1')), 7, 'Check-up unveraendert');
SELECT t.is((SELECT rating FROM public.session_checkups WHERE id = t.id('sc_pat_a1')), 4, 'Check-up nach der Einheit unveraendert');
-- keine Schreibrechte im Katalog (Spalten und Tabelle)
SELECT t.is((SELECT string_agg(c.relname || ':' || a.privilege_type, ', ') FROM pg_class c
               JOIN pg_namespace n ON n.oid = c.relnamespace,
               LATERAL (SELECT p.privilege_type FROM unnest(ARRAY['INSERT', 'UPDATE', 'DELETE', 'TRUNCATE']) p(privilege_type)
                         WHERE has_table_privilege('authenticated', c.oid, p.privilege_type)) a
              WHERE n.nspname = 'public' AND c.relname IN ('daily_checkups', 'session_checkups', 'session_checkup_items', 'warning_signs', 'warning_rules', 'patient_questions')), NULL,
            'authenticated hat auf Check-up-, Warnzeichen-, Regel- und Fragetabellen keine Schreibrechte');
SELECT t.is((SELECT count(*) FROM information_schema.column_privileges WHERE table_schema = 'public' AND grantee = 'authenticated'
              AND table_name IN ('daily_checkups', 'warning_signs', 'patient_questions') AND privilege_type IN ('INSERT', 'UPDATE')), 0::bigint, 'keine Spalten-Schreibrechte');
-- Physio liest
SELECT t.as_user(t.id('phys_a1'));
SELECT t.ok(t.count('SELECT 1 FROM public.daily_checkups') > 0, 'Physio liest daily_checkups');
