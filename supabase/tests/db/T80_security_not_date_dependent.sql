-- DB-T80 security_not_date_dependent (Plan 12.2, 6.7 Nr. 2/3, MAJOR-2): keine Policy und keine in
-- Policies verwendete Hilfsfunktion (rekursiv) nutzt Datums-/Uhrzeitfunktionen; create_patient lehnt
-- local_day ausserhalb +-1 Tag um das UTC-Datum ab (Fixture d). Fixtures c/e/f/g stimmen mit den
-- Zeitzonendaten von Postgres ueberein. (storage.objects: Stack, L8/L9; submit_daily_checkup: L5.)
-- Ab L7: start_new_injury lehnt local_day ausserhalb +-1 Tag um das UTC-Datum ab (Fixture d).
\set ON_ERROR_STOP 1
\o /dev/null
\set fx_c `cat "$SUPABASE_DIR/tests/fixtures/local_day/c_timezones_midnight.json"`
\set fx_d `cat "$SUPABASE_DIR/tests/fixtures/local_day/d_out_of_range.json"`
\set fx_e `cat "$SUPABASE_DIR/tests/fixtures/local_day/e_dst_berlin_2026-10-25.json"`
\set fx_f `cat "$SUPABASE_DIR/tests/fixtures/local_day/f_session_over_midnight.json"`
\set fx_g `cat "$SUPABASE_DIR/tests/fixtures/local_day/g_checkup_0010.json"`
SELECT t.seed_base();

CREATE TEMP TABLE forbidden AS SELECT '(?i)\m(now|current_date|current_time|current_timestamp|localtime|localtimestamp|clock_timestamp|statement_timestamp|transaction_timestamp|timeofday|utc_now|utc_today)\M' AS re;
SELECT t.ok((SELECT count(*) FROM pg_policies WHERE schemaname IN ('public', 'app')) >= 30, 'Policies gefunden (mindestens 30)');
SELECT t.is((SELECT string_agg(tablename || '.' || policyname, ', ') FROM pg_policies, forbidden
              WHERE schemaname IN ('public', 'app') AND (coalesce(qual, '') || ' ' || coalesce(with_check, '')) ~ forbidden.re), NULL,
            'keine Policy verwendet Datums- oder Uhrzeitfunktionen');
-- in Policies verwendete Funktionen und rekursiv alle darin aufgerufenen app-Funktionen
CREATE TEMP TABLE policy_funcs AS
WITH RECURSIVE f(name) AS (
  SELECT DISTINCT m[1] FROM pg_policies, regexp_matches(coalesce(qual, '') || ' ' || coalesce(with_check, ''), 'app\.([a-z_]+)\(', 'g') m
   WHERE schemaname IN ('public', 'app')
  UNION
  SELECT m[1] FROM f JOIN pg_proc p ON p.proname = f.name AND p.pronamespace = 'app'::regnamespace,
         regexp_matches(p.prosrc, 'app\.([a-z_]+)\(', 'g') m
)
SELECT name FROM f;
SELECT t.is((SELECT string_agg(name, ',' ORDER BY name) FROM policy_funcs),
            'active_injury_id_internal,current_injury_id,current_patient_id,current_physio_practice,current_plan_id,is_anonymous,patient_can_see_exercise,physio_can_see_patient,uid',
            'erfasste Hilfsfunktionen der Policies (rekursiv)');
SELECT t.is((SELECT string_agg(p.proname, ', ') FROM pg_proc p JOIN policy_funcs f ON f.name = p.proname, forbidden
              WHERE p.pronamespace = 'app'::regnamespace AND p.prosrc ~ forbidden.re), NULL,
            'keine in Policies verwendete Hilfsfunktion nutzt Datums- oder Uhrzeitfunktionen');
SELECT t.ok((SELECT prosrc ~ 'now' FROM pg_proc WHERE oid = 'app.utc_now()'::regprocedure), 'Gegenprobe: das Suchmuster erkennt now() in app.utc_now');
-- Storage-Policies des Bildbuckets (Nachbildung des Schemas storage, L8) und ihre Hilfsfunktionen: ohne Datum und Uhr
SELECT t.is((SELECT count(*) FROM pg_policies WHERE schemaname = 'storage' AND policyname LIKE 'exercise_images_objects_%'), 3::bigint,
            'storage.objects: drei Policies des Bildbuckets (SELECT, INSERT, DELETE; kein UPDATE)');
SELECT t.is((SELECT string_agg(policyname, ', ') FROM pg_policies, forbidden
              WHERE schemaname = 'storage' AND (coalesce(qual, '') || ' ' || coalesce(with_check, '')) ~ forbidden.re), NULL,
            'keine Storage-Policy verwendet Datums- oder Uhrzeitfunktionen');
SELECT t.is((SELECT string_agg(p.proname, ', ') FROM pg_proc p, forbidden
              WHERE p.pronamespace = 'app'::regnamespace
                AND p.proname IN ('can_read_exercise_image', 'can_write_exercise_image', 'can_delete_exercise_image', 'exercise_image_path_ids')
                AND p.prosrc ~ forbidden.re), NULL, 'die Hilfsfunktionen der Storage-Policies nutzen keine Datums- oder Uhrzeitfunktionen');
SELECT t.is((SELECT count(*) FROM pg_policies WHERE schemaname = 'storage' AND (coalesce(qual, '') || coalesce(with_check, '')) ~ 'auth\.'), 0::bigint,
            'Storage-Policies greifen nicht direkt auf auth.* zu');
-- Datumsfreie Schemafunktion auch fuer auth.*: Policies nutzen auth nur ueber app.uid/app.is_anonymous
SELECT t.is((SELECT count(*) FROM pg_policies WHERE schemaname IN ('public', 'app') AND (coalesce(qual, '') || coalesce(with_check, '')) ~ 'auth\.'), 0::bigint,
            'Policies greifen nicht direkt auf auth.* zu');

-- Plausibilitaet sofortiger Aufrufe (create_patient) mit Fixture d
SELECT t.set_clock((:'fx_d'::jsonb ->> 'server_utc_instant')::timestamptz);
SELECT t.as_user(t.id('phys_a1'));
SELECT CASE WHEN c ->> 'immediate' = 'accepted'
         THEN t.lives(format('SELECT * FROM public.create_patient(%L, ''Fix'', ''Knie'', NULL, %L)', gen_random_uuid(), c ->> 'local_day'), 'create_patient angenommen: ' || (c ->> 'local_day'))
         ELSE t.throws(format('SELECT * FROM public.create_patient(%L, ''Fix'', ''Knie'', NULL, %L)', gen_random_uuid(), c ->> 'local_day'), '22023',
                       'create_patient invalid_local_day: ' || (c ->> 'local_day'), 'invalid_local_day')
       END
  FROM jsonb_array_elements(:'fx_d'::jsonb -> 'cases') c;
-- Fixture c: alle Zeitzonen-Faelle liegen innerhalb +-1 und werden bei passender Server-Uhr angenommen
SELECT t.as_admin();
SELECT set_config('fx.c', :'fx_c', false);
DO $$
DECLARE c jsonb;
BEGIN
  FOR c IN SELECT jsonb_array_elements(current_setting('fx.c')::jsonb -> 'cases') LOOP
    PERFORM t.as_admin();
    PERFORM t.is(((c ->> 'utc_instant')::timestamptz AT TIME ZONE (c ->> 'timezone'))::date, (c ->> 'local_day')::date,
                 format('Fixture c %s %s: local_day = Postgres-Zeitzone', c ->> 'timezone', c ->> 'device_time'));
    PERFORM t.set_clock((c ->> 'utc_instant')::timestamptz);
    PERFORM t.as_user(t.id('phys_a1'));
    PERFORM t.lives(format('SELECT * FROM public.create_patient(%L, ''Z'', ''Knie'', NULL, %L)', gen_random_uuid(), c ->> 'local_day'),
                    format('Fixture c %s: local_day %s angenommen', c ->> 'timezone', c ->> 'local_day'));
  END LOOP;
END $$;
SELECT t.as_admin();
SELECT t.is(((c ->> 'utc_instant')::timestamptz AT TIME ZONE 'Europe/Berlin')::date, (:'fx_e'::jsonb -> 'expect' ->> 'local_day')::date,
            'Fixture e ' || (c ->> 'device_time') || ': lokaler Tag 2026-10-25')
  FROM jsonb_array_elements(:'fx_e'::jsonb -> 'cases') c;
SELECT t.is(extract(epoch FROM ('2026-10-26 00:00 Europe/Berlin'::timestamptz - '2026-10-25 00:00 Europe/Berlin'::timestamptz)) / 3600,
            (:'fx_e'::jsonb -> 'expect' ->> 'day_length_hours')::numeric, 'Fixture e: Umstellungstag hat 25 Stunden');
SELECT t.is(((:'fx_f'::jsonb -> 'session_start' ->> 'utc_instant')::timestamptz AT TIME ZONE 'Europe/Berlin')::date, (:'fx_f'::jsonb -> 'expect' ->> 'local_day')::date,
            'Fixture f: Session-Start bestimmt den Tag');
SELECT t.is(((:'fx_g'::jsonb -> 'case' ->> 'utc_instant')::timestamptz AT TIME ZONE 'Europe/Berlin')::date, (:'fx_g'::jsonb -> 'expect' ->> 'local_day')::date,
            'Fixture g: 00:10 gehoert zum neuen Tag');

-- start_new_injury (L7): sofortiger Aufruf, gleiche +-1-Grenze wie create_patient (Fixture d); je Fall ein
-- eigener Patient mit Verletzungsbeginn am 2026-07-14, damit der Wechseltag nie vor started_on liegt
SELECT t.as_admin();
SELECT t.set_clock((:'fx_d'::jsonb ->> 'server_utc_instant')::timestamptz);
SELECT set_config('fx.d', :'fx_d', false);
DO $$
DECLARE c jsonb; i integer := 0; v_inj uuid; v_sql text;
BEGIN
  FOR c IN SELECT jsonb_array_elements(current_setting('fx.d')::jsonb -> 'cases') LOOP
    i := i + 1;
    PERFORM t.as_user(t.id('phys_a1'));
    PERFORM public.create_patient(t.id('p80_' || i), 'Fix', 'Knie', NULL, '2026-07-14');
    SELECT inj.id INTO v_inj FROM public.injuries inj WHERE inj.patient_id = t.id('p80_' || i) AND inj.closed_on IS NULL;
    v_sql := format('SELECT public.start_new_injury(%L, %L, %L, ''Neu'', NULL, %L)', t.id('p80_' || i), t.id('i80_' || i), v_inj, c ->> 'local_day');
    IF c ->> 'immediate' = 'accepted' THEN
      PERFORM t.lives(v_sql, 'start_new_injury angenommen: ' || (c ->> 'local_day'));
    ELSE
      PERFORM t.throws(v_sql, '22023', 'start_new_injury invalid_local_day: ' || (c ->> 'local_day'), 'invalid_local_day');
    END IF;
  END LOOP;
END $$;
SELECT t.as_admin();
SELECT t.reset_clock();
