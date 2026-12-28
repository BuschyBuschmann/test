-- DB-T02 no_force_rls_definer_sees_rows (Plan 12.2, 6.1 Nr. 1, M-1): RLS ist an, aber nicht
-- erzwungen; Definer-Funktionen (Eigentuemer postgres) sehen Zeilen, API-Rollen unterliegen RLS.
-- Gegenprobe mit FORCE: ohne BYPASSRLS (lokale Nachbildung) sieht dieselbe Funktion 0 Zeilen; mit BYPASSRLS (echtes
-- Supabase-Postgres) wirkt FORCE auf den Eigentuemer nicht. Dass der Verzicht auf FORCE noetig ist, belegt daher nur
-- der lokale Lauf; die uebrigen Pruefungen gelten in beiden Umgebungen.
-- Die Umgebung nennt der Runner (psql -v stack=0: run_local_pg.sh, stack=1: stack/run_stack.sh); sie wird nicht aus den
-- Rollenrechten erraten. Lokal ist NOBYPASSRLS Pflicht, sonst waere die Gegenprobe wertlos.
\set ON_ERROR_STOP 1
\o /dev/null
\if :{?stack}
\else
  \set stack fehlt
\endif
SELECT t.ok(:'stack' IN ('0', '1'), 'Umgebung vom Runner angegeben (psql -v stack=0|1)');
SELECT t.is((SELECT rolbypassrls FROM pg_roles WHERE rolname = 'postgres'), :'stack' = '1',
            CASE :'stack' WHEN '1' THEN 'Stack: Eigentuemer postgres hat BYPASSRLS'
                 ELSE 'lokal: Eigentuemer postgres hat kein BYPASSRLS (Gegenprobe aussagekraeftig)' END);
SELECT t.seed_base();

SELECT t.is((SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
              WHERE n.nspname IN ('public', 'app') AND c.relkind = 'r' AND c.relforcerowsecurity),
            0::bigint, 'keine Tabelle mit FORCE ROW LEVEL SECURITY');
SELECT t.ok((SELECT NOT rolsuper FROM pg_roles WHERE rolname = 'postgres'), 'Eigentuemer postgres ist kein SUPERUSER');
SELECT t.is((SELECT string_agg(rolname, ',') FROM pg_roles WHERE rolname IN ('anon', 'authenticated') AND (rolsuper OR rolbypassrls)),
            NULL, 'API-Rollen haben weder SUPERUSER noch BYPASSRLS');
SELECT t.ok((SELECT bool_and(pg_get_userbyid(c.relowner) = 'postgres') FROM pg_class c
               JOIN pg_namespace n ON n.oid = c.relnamespace
              WHERE n.nspname IN ('public', 'app') AND c.relkind IN ('r', 'v', 'S')),
            'alle Tabellen, Sichten und Sequenzen gehoeren der Migrationsrolle');
SELECT t.ok((SELECT bool_and(pg_get_userbyid(p.proowner) = 'postgres') FROM pg_proc p
               JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname IN ('public', 'app')),
            'alle Funktionen gehoeren der Migrationsrolle');

-- neuer Code fuer Ben (eingeladen)
SELECT t.create_patient('phys_a2', 'pat_a2', 'Ben', 'Schulter');

-- API-Rolle: unbound anonyme Sitzung sieht keine Einladungen (kein Recht bzw. 0 Zeilen)
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_x'), true);
SELECT t.as_user(t.id('anon_x'), true);
SELECT t.ok(t.sees_nothing('SELECT id FROM public.invitations'), 'API-Rolle sieht keine Einladungen (RLS/Rechte)');
SELECT t.ok(t.sees_nothing('SELECT id FROM public.patients'), 'API-Rolle sieht keine Patienten (RLS)');
-- Definer-Funktion liest die Einladung trotzdem
SELECT t.is(public.redeem_invitation(t.code('pat_a2')), 'ok', 'Definer-Funktion redeem_invitation sieht die Einladung (ohne FORCE)');

-- Gegenprobe mit FORCE
SELECT t.as_admin();
SELECT t.create_patient('phys_a1', 'pat_force', 'Fritz', 'Knie');
ALTER TABLE public.invitations FORCE ROW LEVEL SECURITY;
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_y'), true);
SELECT t.as_user(t.id('anon_y'), true);
SELECT t.is(public.redeem_invitation(t.code('pat_force')), CASE :'stack' WHEN '1' THEN 'ok' ELSE 'invalid' END,
            CASE :'stack' WHEN '1' THEN 'mit FORCE: Eigentuemer mit BYPASSRLS sieht die Zeilen weiterhin'
                 ELSE 'Gegenprobe: mit FORCE sieht dieselbe Definer-Funktion 0 Zeilen' END);
SELECT t.as_admin();
ALTER TABLE public.invitations NO FORCE ROW LEVEL SECURITY;
