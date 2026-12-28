-- DB-T100 auth_signup_hook (L9, Migration 13): app.before_user_created laesst nur anonyme Konten zu; ausfuehrbar nur fuer
-- supabase_auth_admin; aendert nichts. Ereignisse in der Form von GoTrue v2.180.0 (am Stack aufgezeichnet, Werte ersetzt).
-- Die Admin-API (POST /admin/users) ruft den Hook nicht auf; das belegt nur der Stack (stack/T100_auth_signup_hook.sh).
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_admin();

CREATE TEMP TABLE ev (k text PRIMARY KEY, e jsonb, allowed boolean NOT NULL);
INSERT INTO ev
SELECT v.k, jsonb_build_object(
         'metadata', jsonb_build_object('uuid', t.id('ev'), 'time', '2026-12-28T00:00:00Z', 'name', 'before-user-created', 'ip_address', '127.0.0.1'),
         'user', jsonb_build_object('id', t.id('neu'), 'aud', 'authenticated', 'role', '', 'email', '', 'phone', '',
                                    'app_metadata', '{}'::jsonb, 'user_metadata', '{}'::jsonb, 'identities', '[]'::jsonb,
                                    'created_at', '0001-01-01T00:00:00Z', 'updated_at', '0001-01-01T00:00:00Z', 'is_anonymous', false) || v.u),
       v.allowed
  FROM (VALUES
    ('anonyme Anmeldung', '{"is_anonymous": true}'::jsonb, true),
    ('E-Mail-Registrierung', '{"email": "x@example.test", "app_metadata": {"provider": "email", "providers": ["email"]}}', false),
    ('Telefon-Registrierung', '{"phone": "491500000000", "app_metadata": {"provider": "phone", "providers": ["phone"]}}', false),
    ('externer Anbieter', '{"email": "x@example.test", "app_metadata": {"provider": "google", "providers": ["google"]}}', false),
    ('is_anonymous nur in user_metadata/app_metadata', '{"email": "x@example.test", "user_metadata": {"is_anonymous": true, "role": "service_role"}, "app_metadata": {"is_anonymous": true}}', false),
    ('is_anonymous als Text', '{"is_anonymous": "true"}', false),
    ('is_anonymous null', '{"is_anonymous": null}', false)
  ) v(k, u, allowed);
INSERT INTO ev VALUES ('leeres Ereignis', '{}', false), ('ohne user', '{"is_anonymous": true}', false),
  ('user ist kein Objekt', '{"user": "x"}', false), ('Ereignis ist ein Array', '[{"user": {"is_anonymous": true}}]', false),
  ('JSON null', 'null', false), ('SQL NULL', NULL, false);
GRANT SELECT ON ev TO PUBLIC;
CREATE TEMP TABLE before AS SELECT (SELECT count(*) FROM auth.users) AS users, (SELECT count(*) FROM public.physios) AS physios;

-- Aufruf wie GoTrue: Rolle supabase_auth_admin
SET ROLE supabase_auth_admin;
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT * FROM ev ORDER BY allowed DESC, k LOOP
    IF r.allowed THEN
      PERFORM t.is(app.before_user_created(r.e), '{}'::jsonb, format('Hook: %s -> erlaubt', r.k));
    ELSE
      PERFORM t.is(app.before_user_created(r.e), '{"error": {"http_code": 403, "message": "Registrierung nicht erlaubt"}}'::jsonb,
                   format('Hook: %s -> abgelehnt (403)', r.k));
    END IF;
  END LOOP;
END $$;
-- sonst oeffnet das Schemarecht nichts
SELECT t.throws('SELECT 1 FROM app.secrets', '42501', 'supabase_auth_admin liest app.secrets nicht');
SELECT t.as_admin();
SELECT t.ok((SELECT users = (SELECT count(*) FROM auth.users) AND physios = (SELECT count(*) FROM public.physios) FROM before),
            'der Hook aendert keine Konten');

-- Rechte: genau eine zusaetzliche Rolle, genau eine Funktion
SELECT t.is((SELECT string_agg(coalesce(r.rolname, 'PUBLIC'), ',' ORDER BY r.rolname)
               FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
               LEFT JOIN pg_roles r ON r.oid = a.grantee
              WHERE p.oid = 'app.before_user_created(jsonb)'::regprocedure AND a.grantee <> p.proowner),
            'supabase_auth_admin', 'EXECUTE nur fuer supabase_auth_admin (neben dem Eigentuemer)');
SELECT t.ok((SELECT NOT p.prosecdef FROM pg_proc p WHERE p.oid = 'app.before_user_created(jsonb)'::regprocedure),
            'Hook laeuft mit den Rechten des Aufrufers (SECURITY INVOKER)');
SELECT t.is((SELECT string_agg(p.oid::regprocedure::text, ',') FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
              WHERE n.nspname = 'app' AND has_function_privilege('supabase_auth_admin', p.oid, 'EXECUTE')),
            'app.before_user_created(jsonb)', 'supabase_auth_admin fuehrt in app nur den Hook aus');
SELECT t.is((SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
              WHERE n.nspname = 'app' AND c.relkind IN ('r', 'v', 'm', 'p')
                AND has_table_privilege('supabase_auth_admin', c.oid, 'SELECT, INSERT, UPDATE, DELETE')),
            0::bigint, 'supabase_auth_admin hat kein Tabellenrecht in app');
SELECT t.ok(NOT has_schema_privilege('supabase_auth_admin', 'app', 'CREATE'), 'supabase_auth_admin legt in app nichts an');
SELECT t.as_anon();
SELECT t.throws('SELECT app.before_user_created(''{}'')', '42501', 'anon: nicht ausfuehrbar');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws('SELECT app.before_user_created(''{}'')', '42501', 'Patient: nicht ausfuehrbar');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws('SELECT app.before_user_created(''{}'')', '42501', 'Physio: nicht ausfuehrbar');
SELECT t.as_service();
SELECT t.throws('SELECT app.before_user_created(''{}'')', '42501', 'service_role: nicht ausfuehrbar');
SELECT t.as_admin();

-- config.toml schaltet genau diese Funktion ein; anonyme und E-Mail-Anmeldung bleiben an
\getenv t_supabase_dir SUPABASE_DIR
\set cfg `cat "$SUPABASE_DIR/config.toml"`
SELECT t.is((regexp_match(:'cfg', '\[auth\.hook\.before_user_created\][^\[]*?\n\s*enabled\s*=\s*(true|false)'))[1], 'true', 'config.toml: Hook eingeschaltet');
SELECT t.is((regexp_match(:'cfg', '\[auth\.hook\.before_user_created\][^\[]*?\n\s*uri\s*=\s*"([^"]*)"'))[1],
            'pg-functions://postgres/app/before_user_created', 'config.toml: Hook zeigt auf app.before_user_created');
SELECT t.is((regexp_match(:'cfg', '\[auth\.email\][^\[]*?\n\s*enable_signup\s*=\s*(true|false)'))[1], 'true', 'config.toml: E-Mail-Anmeldung an (Physio-Anmeldung)');
SELECT t.is((regexp_match(:'cfg', '\nenable_anonymous_sign_ins\s*=\s*(true|false)'))[1], 'true', 'config.toml: anonyme Anmeldung an');
