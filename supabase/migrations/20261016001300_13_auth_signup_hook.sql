-- L9 / Migration 13: Auth-Hook "Before User Created" (Nutzerentscheidung "Config + Hook-Migration"): keine Selbstregistrierung
-- Idempotent: jede Anweisung darf erneut laufen. Liest und aendert keine Daten (auch nicht in auth.users).
--
-- Warum ein Hook: [auth] enable_signup muss fuer die anonymen Patientensitzungen an bleiben und [auth.email] enable_signup fuer
-- die Passwort-Anmeldung der Physios (aus -> 422 email_provider_disabled). Damit waere auch POST /auth/v1/signup offen.
--
-- Aufrufer ist GoTrue als Rolle supabase_auth_admin, vor dem Anlegen eines Kontos (Quelltext v2.180.0, am Stack bestaetigt):
--   * mit Hook: Registrierung per E-Mail/Telefon, Magic Link/OTP und externe Anbieter mit neuem Konto, anonyme Anmeldung,
--     Einladung (POST /invite) und generate_link (signup, invite) der Admin-API;
--   * ohne Hook: Konto anlegen ueber die Admin-API (POST /admin/users: Seed, Physio-Konten, Dashboard "Create new user").
-- Das Ereignis {"metadata": {uuid, time, name, ip_address}, "user": {...}} enthaelt KEIN Merkmal fuer Aufrufe mit dem
-- Servicekey. Deshalb gibt es keine Ausnahme dafuer: Einladung per E-Mail und generate_link fuer neue Konten werden wie eine
-- Selbstregistrierung abgelehnt; Physio-Konten entstehen nur ueber POST /admin/users.
--
-- Erlaubt ist nur user.is_anonymous = true (setzt GoTrue selbst; user_metadata/app_metadata im Ereignis zaehlen nicht, der
-- Aufrufer kann user_metadata frei fuellen). Alles andere, auch ein leeres oder unbekanntes Ereignis, wird abgelehnt.
-- SECURITY INVOKER: Die Funktion liest und schreibt nichts, sie braucht keine Rechte des Eigentuemers.
-- Der Hook wirkt erst, wenn er eingeschaltet ist: lokal supabase/config.toml, im echten Projekt X2-HOOK (tests/README.md).
CREATE OR REPLACE FUNCTION app.before_user_created(p_event jsonb) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path = '' AS $$
BEGIN
  IF p_event -> 'user' -> 'is_anonymous' = 'true'::jsonb THEN
    RETURN '{}'::jsonb;
  END IF;
  RETURN jsonb_build_object('error', jsonb_build_object('http_code', 403, 'message', 'Registrierung nicht erlaubt'));
END
$$;

REVOKE ALL ON FUNCTION app.before_user_created(jsonb) FROM PUBLIC, anon, authenticated, service_role;
GRANT USAGE ON SCHEMA app TO supabase_auth_admin;
GRANT EXECUTE ON FUNCTION app.before_user_created(jsonb) TO supabase_auth_admin;
