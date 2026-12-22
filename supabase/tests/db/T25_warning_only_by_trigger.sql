-- DB-T25 warning_only_by_trigger (Plan 12.2, 6.2, 6.3; F2-6a, enthaelt DB-T26): warning_signs hat
-- keinen Schreibweg ausser dem Trigger; weder Patient noch Physio noch anonyme Sitzung koennen
-- einfuegen, aendern oder loeschen; der Trigger ist AFTER INSERT auf daily_checkups, Definer mit
-- search_path = '' und fuer API-Rollen nicht aufrufbar; keine Textspalte.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
\o
SELECT id AS dc_a1 FROM public.daily_checkups WHERE patient_id = t.id('pat_a1') \gset
SELECT id AS ws_a1 FROM public.warning_signs WHERE patient_id = t.id('pat_a1') LIMIT 1 \gset
\o /dev/null
SELECT t.ok(EXISTS (SELECT 1 FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 'Seed: Warnzeichen entstehen ueber den Trigger');
CREATE FUNCTION pg_temp.ins(p_patient uuid, p_dc uuid) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT format('INSERT INTO public.warning_signs (patient_id, source, layer, reason_code, daily_checkup_id, local_day, trigger_checkup_id, notify_patient) VALUES (%L, ''checkup'', ''server'', ''pain_high'', %L, current_date - 40, %L, true)',
                p_patient, p_dc, p_dc)
$$;
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(pg_temp.ins(t.id('pat_a1'), :'dc_a1'::uuid), '42501', 'Patient: INSERT warning_signs -> 42501');
SELECT t.throws(format('UPDATE public.warning_signs SET seen_at = now() WHERE id = %L', :'ws_a1'), '42501', 'Patient: UPDATE -> 42501');
SELECT t.throws(format('DELETE FROM public.warning_signs WHERE id = %L', :'ws_a1'), '42501', 'Patient: DELETE -> 42501');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(pg_temp.ins(t.id('pat_a1'), :'dc_a1'::uuid), '42501', 'Physio: INSERT warning_signs -> 42501');
SELECT t.throws(format('UPDATE public.warning_signs SET seen_at = now() WHERE id = %L', :'ws_a1'), '42501', 'Physio: direktes UPDATE -> 42501 (Schreibweg ist mark_warnings_seen, DB-T89)');
SELECT t.throws(format('DELETE FROM public.warning_signs WHERE id = %L', :'ws_a1'), '42501', 'Physio: DELETE -> 42501');
SELECT t.as_anon();
SELECT t.throws(pg_temp.ins(t.id('pat_a1'), :'dc_a1'::uuid), '42501', 'anon: INSERT -> 42501');
SELECT t.throws('SELECT 1 FROM public.warning_signs', '42501', 'anon: SELECT -> 42501');
SELECT t.as_admin();
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_unbound25'), true);
SELECT t.as_user(t.id('anon_unbound25'), true);
SELECT t.throws(pg_temp.ins(t.id('pat_a1'), :'dc_a1'::uuid), '42501', 'ungebunden: INSERT -> 42501');
-- Trigger-Funktion: nicht aufrufbar, Definer, search_path leer, AFTER INSERT auf daily_checkups
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws('SELECT app.raise_warning_signs()', '42501', 'Patient: app.raise_warning_signs() nicht ausfuehrbar');
SELECT t.as_admin();
SELECT t.ok((SELECT p.prosecdef AND 'search_path=""' = ANY (p.proconfig) FROM pg_proc p WHERE p.oid = 'app.raise_warning_signs()'::regprocedure),
            'raise_warning_signs ist Definer mit search_path = ''''  (DB-T26)');
SELECT t.ok(NOT has_function_privilege('authenticated', 'app.raise_warning_signs()', 'EXECUTE')
            AND NOT has_function_privilege('anon', 'app.raise_warning_signs()', 'EXECUTE'), 'kein EXECUTE fuer API-Rollen');
SELECT t.ok(EXISTS (SELECT 1 FROM pg_trigger tg WHERE tg.tgrelid = 'public.daily_checkups'::regclass AND tg.tgfoid = 'app.raise_warning_signs()'::regprocedure
                      AND tg.tgtype & 1 = 1 AND tg.tgtype & 2 = 0 AND tg.tgtype & 4 = 4), 'Trigger: AFTER INSERT FOR EACH ROW auf daily_checkups');
-- keine Textspalte, keine fremden Spalten
SELECT t.is((SELECT string_agg(a.attname, ',' ORDER BY a.attnum) FROM pg_attribute a WHERE a.attrelid = 'public.warning_signs'::regclass AND a.attnum > 0 AND NOT a.attisdropped),
            'id,patient_id,created_at,source,layer,level,reason_code,daily_checkup_id,local_day,client_message_id,notify_patient,trigger_checkup_id,seen_at',
            'Spalten laut Plan, keine Textspalte');
SELECT t.is((SELECT string_agg(a.attname, ',') FROM pg_attribute a WHERE a.attrelid = 'public.warning_rules'::regclass AND a.attnum > 0 AND NOT a.attisdropped AND a.attname LIKE '%provisional%'), NULL, 'warning_rules ohne is_provisional');
-- Check-Constraint: Check-up-Zeichen brauchen Bezug und bekannten Grund (Verwaltungssitzung)
SELECT t.throws(format('INSERT INTO public.warning_signs (patient_id, source, layer, reason_code) VALUES (%L, ''checkup'', ''server'', ''pain_high'')', t.id('pat_a1')), '23514', 'CHECK: Check-up-Zeichen ohne Bezug');
SELECT t.throws(format('INSERT INTO public.warning_signs (patient_id, source, layer, reason_code, daily_checkup_id, local_day, trigger_checkup_id) VALUES (%L, ''checkup'', ''server'', ''unbekannt'', %L, current_date, %L)', t.id('pat_a1'), :'dc_a1', :'dc_a1'), '23514', 'CHECK: unbekannter reason_code');
SELECT t.throws(format('INSERT INTO public.warning_signs (patient_id, source, layer, reason_code, daily_checkup_id, local_day, trigger_checkup_id) VALUES (%L, ''checkup'', ''server'', ''pain_rise'', %L, current_date - 20, %L)', t.id('pat_a1'), :'dc_a1', t.id('pat_a3')), '23503', 'FK: trigger_checkup_id muss ein Check-up desselben Patienten sein');
