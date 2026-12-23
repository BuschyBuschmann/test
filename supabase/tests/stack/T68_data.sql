-- Testdaten fuer DB-T68 (Stack-Skript T68_storage_exercise_images.sh). NUR gegen den LOKALEN Stack bzw. die lokale Nachbildung.
-- Aufruf (das Skript uebergibt die Werte): psql -v ON_ERROR_STOP=1 -v pra=.. -v prb=.. -v uid_a=.. -v uid_b=.. -v uid_p=.. -v uid_p2=..
--   -v ex=.. -v exb=.. -v img=.. -v pat=.. -v pat2=.. -v ph=.. -v ph2=.. -v item=.. -f T68_data.sql
-- Voraussetzung: die Konten uid_a, uid_b (Physios), uid_p, uid_p2 (anonyme Patientensitzungen) existieren in auth.users.
-- Die Aufrufe laufen wie im echten Betrieb: Rolle authenticated mit den JWT-Anspruechen der jeweiligen Sitzung
-- (sub, is_anonymous), also ueber die RPCs create_patient, save_plan, redeem_invitation, assign_exercise und mit den echten
-- RLS-Policies. Nur Praxen und Physio-Zeilen entstehen als Verwaltungsrolle (wie die Einrichtung der Praxis).
-- Ergebnis: Praxis A (Physio A) mit Uebung :ex samt Bild :img, die Patient :pat (Sitzung uid_p) zugewiesen ist;
-- Patient :pat2 (Sitzung uid_p2) hat einen Plan OHNE diese Uebung; Praxis B (Physio B) mit Uebung :exb.
\set ON_ERROR_STOP 1

-- Pepper fuer Einladungscodes: nur wenn noch keiner gesetzt ist (lokaler Platzhalter, nie ein echter Wert)
INSERT INTO app.secrets (name, value) VALUES ('invite_pepper', 'T68-LOKALER-TEST-PEPPER-KEIN-ECHTER-WERT') ON CONFLICT (name) DO NOTHING;

INSERT INTO public.practices (id, name) VALUES (:'pra', 'T68 Praxis A'), (:'prb', 'T68 Praxis B');
INSERT INTO public.physios (id, practice_id, display_name) VALUES (:'uid_a', :'pra', 'T68 Physio A'), (:'uid_b', :'prb', 'T68 Physio B');

-- Physio A: Uebung, Bild, zwei Patienten mit je einer Phase
SET ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'uid_a', 'role', 'authenticated', 'is_anonymous', false)::text, false);
INSERT INTO public.exercises (id, practice_id, name, description) VALUES (:'ex', :'pra', 'T68 Uebung', 'Testuebung fuer Bilder');
INSERT INTO public.exercise_images (id, exercise_id, kind) VALUES (:'img', :'ex', 'start');
SELECT code AS code_pat FROM public.create_patient(:'pat', 'T68-Patient', 'Knie', NULL, (now() AT TIME ZONE 'UTC')::date) \gset
SELECT code AS code_pat2 FROM public.create_patient(:'pat2', 'T68-Patient-2', 'Knie', NULL, (now() AT TIME ZONE 'UTC')::date) \gset
SELECT version AS v_pat FROM public.plans WHERE patient_id = :'pat' AND NOT closed \gset
SELECT version AS v_pat2 FROM public.plans WHERE patient_id = :'pat2' AND NOT closed \gset
SELECT public.save_plan(:'pat', :v_pat,
  json_build_object('current_phase_id', :'ph', 'phases', json_build_array(json_build_object('id', :'ph', 'position', 0, 'title', 'Phase 1', 'planned_weeks', 2)), 'items', json_build_array())::jsonb);
SELECT public.save_plan(:'pat2', :v_pat2,
  json_build_object('current_phase_id', :'ph2', 'phases', json_build_array(json_build_object('id', :'ph2', 'position', 0, 'title', 'Phase 1', 'planned_weeks', 2)), 'items', json_build_array())::jsonb);
SELECT public.assign_exercise(:'ex', json_build_array(json_build_object('item_id', :'item', 'patient_id', :'pat', 'phase_id', :'ph'))::jsonb);
RESET ROLE;

-- Patienten binden ihre Sitzungen (anonym), wie die App beim Einloesen des Codes
SET ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'uid_p', 'role', 'authenticated', 'is_anonymous', true)::text, false);
SELECT public.redeem_invitation(:'code_pat') AS redeem_pat \gset
RESET ROLE;
SET ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'uid_p2', 'role', 'authenticated', 'is_anonymous', true)::text, false);
SELECT public.redeem_invitation(:'code_pat2') AS redeem_pat2 \gset
RESET ROLE;
SELECT set_config('request.jwt.claims', '', false);
\if :{?redeem_pat}
\else
  \echo 'FEHLER: redeem_invitation lieferte nichts'
  \quit 3
\endif
SELECT (:'redeem_pat' = 'ok' AND :'redeem_pat2' = 'ok') AS bindung_ok \gset
\if :bindung_ok
\else
  \echo 'FEHLER: Bindung fehlgeschlagen:' :redeem_pat :redeem_pat2
  \quit 3
\endif

-- Physio B: eigene Uebung in Praxis B
SET ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'uid_b', 'role', 'authenticated', 'is_anonymous', false)::text, false);
INSERT INTO public.exercises (id, practice_id, name, description) VALUES (:'exb', :'prb', 'T68 Uebung B', 'Testuebung Praxis B');
RESET ROLE;
SELECT set_config('request.jwt.claims', '', false);
