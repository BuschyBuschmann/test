-- DB-T54 question_text_limits (Plan 12.2, 6.10, O-34 [Vorschlag 500]; F2-6a): leerer Text,
-- nur Leerraum, NULL -> Fehler; 501 Zeichen -> Fehler; 500 Zeichen (auch Mehrbyte) -> angenommen;
-- Tabellen-CHECK greift auch ohne RPC; Status/Besprochen-Zeitpunkt konsistent.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT public.ask_physio(%L, %L)', gen_random_uuid(), ''), '22023', 'leerer Text -> invalid_text', 'invalid_text');
SELECT t.throws(format('SELECT public.ask_physio(%L, %L)', gen_random_uuid(), E'  \n\t '), '22023', 'nur Leerraum -> invalid_text', 'invalid_text');
SELECT t.throws(format('SELECT public.ask_physio(%L, NULL)', gen_random_uuid()), '22023', 'Text NULL -> invalid_text', 'invalid_text');
SELECT t.throws('SELECT public.ask_physio(NULL, ''Frage'')', '22023', 'ID NULL -> id_required', 'id_required');
SELECT t.throws(format('SELECT public.ask_physio(%L, %L)', gen_random_uuid(), repeat('x', 501)), '22023', '501 Zeichen -> text_too_long', 'text_too_long');
SELECT t.throws(format('SELECT public.ask_physio(%L, %L)', gen_random_uuid(), repeat(chr(228), 501)), '22023', '501 Mehrbyte-Zeichen -> text_too_long', 'text_too_long');
SELECT t.lives(format('SELECT public.ask_physio(%L, %L)', t.id('q54_500'), repeat('x', 500)), '500 Zeichen -> angenommen');
SELECT t.lives(format('SELECT public.ask_physio(%L, %L)', t.id('q54_500m'), repeat(chr(228), 500)), '500 Mehrbyte-Zeichen (mehr als 500 Byte) -> angenommen');
SELECT t.lives(format('SELECT public.ask_physio(%L, %L)', t.id('q54_1'), 'x'), '1 Zeichen -> angenommen');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.patient_questions WHERE patient_id = t.id('pat_a1') AND id IN (t.id('q54_500'), t.id('q54_500m'), t.id('q54_1'))), 3::bigint, 'drei gueltige Fragen gespeichert');
SELECT t.is((SELECT count(*) FROM public.patient_questions WHERE patient_id = t.id('pat_a1') AND id NOT IN (t.id('q54_500'), t.id('q54_500m'), t.id('q54_1'), t.id('q_pat_a1'))), 0::bigint, 'fehlerhafte Aufrufe haben nichts geschrieben');
-- Tabellen-CHECK (Verwaltungs-/Seed-Sitzung)
SELECT t.throws(format('INSERT INTO public.patient_questions (id, patient_id, text) VALUES (%L, %L, %L)', gen_random_uuid(), t.id('pat_a1'), repeat('x', 501)), '23514', 'CHECK: 501 Zeichen');
SELECT t.throws(format('INSERT INTO public.patient_questions (id, patient_id, text) VALUES (%L, %L, ''   '')', gen_random_uuid(), t.id('pat_a1')), '23514', 'CHECK: nur Leerraum');
SELECT t.throws(format('INSERT INTO public.patient_questions (id, patient_id, text, status) VALUES (%L, %L, ''x'', ''discussed'')', gen_random_uuid(), t.id('pat_a1')), '23514', 'CHECK: besprochen ohne Zeitpunkt');
SELECT t.throws(format('INSERT INTO public.patient_questions (id, patient_id, text, status) VALUES (%L, %L, ''x'', ''erledigt'')', gen_random_uuid(), t.id('pat_a1')), '23514', 'CHECK: Status nur open/discussed');
SELECT t.lives(format('INSERT INTO public.patient_questions (id, patient_id, text, status, discussed_at, discussed_by) VALUES (%L, %L, ''x'', ''discussed'', now(), %L)', gen_random_uuid(), t.id('pat_a1'), t.id('phys_a1')), 'besprochen mit Zeitpunkt und Physio moeglich');
