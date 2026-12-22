-- DB-T72 views_security_invoker (Plan 12.2, 6.1; F2-7a, vorgezogen aus L7): jede Sicht in public und
-- app ist security_invoker = true (die Sicht liest unter den Policies des Aufrufers, nie mit den
-- Rechten des Besitzers); keine materialisierten Sichten; Rechte der Sichten nur SELECT fuer
-- authenticated.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.ok((SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
              WHERE n.nspname IN ('public', 'app') AND c.relkind = 'v') >= 1, 'Katalogabfrage findet mindestens eine Sicht');
SELECT t.is((SELECT string_agg(n.nspname || '.' || c.relname, ', ' ORDER BY n.nspname, c.relname)
               FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
              WHERE n.nspname IN ('public', 'app') AND c.relkind = 'v'
                AND NOT coalesce(c.reloptions @> ARRAY['security_invoker=true'] OR c.reloptions @> ARRAY['security_invoker=on'], false)),
            NULL, 'jede Sicht in public und app hat security_invoker');
SELECT t.is((SELECT string_agg(n.nspname || '.' || c.relname, ', ')
               FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
              WHERE n.nspname IN ('public', 'app') AND c.relkind = 'm'), NULL, 'keine materialisierten Sichten in public und app');
SELECT t.ok(EXISTS (SELECT 1 FROM pg_class WHERE oid = 'public.v_patient_list'::regclass AND relkind = 'v'
                       AND reloptions @> ARRAY['security_invoker=true']), 'v_patient_list: security_invoker = true');
-- Rechte: nur SELECT fuer authenticated, nichts fuer anon und PUBLIC
SELECT t.ok(has_table_privilege('authenticated', 'public.v_patient_list', 'SELECT'), 'authenticated: SELECT auf v_patient_list');
SELECT t.ok(NOT has_table_privilege('authenticated', 'public.v_patient_list', 'INSERT')
            AND NOT has_table_privilege('authenticated', 'public.v_patient_list', 'UPDATE')
            AND NOT has_table_privilege('authenticated', 'public.v_patient_list', 'DELETE'), 'authenticated: kein Schreibrecht auf die Sicht');
SELECT t.ok(NOT has_table_privilege('anon', 'public.v_patient_list', 'SELECT'), 'anon: kein SELECT auf v_patient_list');
-- Wirkung: ein Physio ohne Rechte auf eine zugrunde liegende Spalte/Zeile sieht sie nicht, auch nicht
-- ueber die Sicht (Besitzer der Sicht ist postgres, wuerde alles sehen)
SELECT t.is((SELECT relowner::regrole::text FROM pg_class WHERE oid = 'public.v_patient_list'::regclass), 'postgres', 'Besitzer der Sicht: postgres');
-- alle Sichten der Uebersicht (F2-8a): security_invoker, nur SELECT fuer authenticated, Besitzer postgres
CREATE TEMP TABLE views72 (v text);
INSERT INTO views72 VALUES ('v_patient_list'), ('v_wellbeing_overview'), ('v_warning_messages'), ('v_pain_trend'),
  ('v_training_since_last_appointment'), ('v_training_days'), ('v_exercise_feedback'), ('v_injury_history'),
  ('v_practice_notes'), ('v_patient_questions');
GRANT SELECT ON views72 TO PUBLIC;
SELECT t.is((SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = 'public' AND c.relkind = 'v'),
            (SELECT count(*) FROM views72), 'jede Sicht in public ist in diesem Test eingeordnet (10)');
SELECT t.ok(EXISTS (SELECT 1 FROM pg_class WHERE oid = ('public.' || v)::regclass AND relkind = 'v' AND reloptions @> ARRAY['security_invoker=true']), v || ': security_invoker = true') FROM views72;
SELECT t.ok(has_table_privilege('authenticated', 'public.' || v, 'SELECT') AND NOT has_table_privilege('authenticated', 'public.' || v, 'INSERT')
            AND NOT has_table_privilege('authenticated', 'public.' || v, 'UPDATE') AND NOT has_table_privilege('authenticated', 'public.' || v, 'DELETE')
            AND NOT has_table_privilege('anon', 'public.' || v, 'SELECT'), v || ': nur SELECT fuer authenticated, nichts fuer anon') FROM views72;
SELECT t.is((SELECT relowner::regrole::text FROM pg_class WHERE oid = ('public.' || v)::regclass), 'postgres', v || ': Besitzer postgres') FROM views72;
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list'), 1::bigint, 'Physio B: Sicht liefert nur die eigene Praxis');
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list WHERE practice_id <> ' || quote_literal(t.id('practice_b'))), 0::bigint, 'Physio B: keine Zeile der Praxis A');
