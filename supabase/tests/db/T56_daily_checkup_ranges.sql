-- DB-T56 daily_checkup_ranges (Plan 12.2, 6.2; F2-6a): Werte ausserhalb der Skalen und fehlende
-- Werte -> Fehler (Schmerz 0-10, Wohlbefinden/Motivation/Stimmung 1-5, Schwellung 0-3); Grenzen
-- werden angenommen; die Tabelle prueft dieselben Bereiche per CHECK.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
CREATE FUNCTION pg_temp.call(p_pain text, p_well text, p_mot text, p_swell text, p_lim text, p_mood text, p_day text DEFAULT NULL) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT format('SELECT public.submit_daily_checkup(%L, %L, %s, %s, %s, %s, %s, %s)', gen_random_uuid(), coalesce(p_day, t.d(1)::text),
                coalesce(p_pain, 'NULL'), coalesce(p_well, 'NULL'), coalesce(p_mot, 'NULL'), coalesce(p_swell, 'NULL'),
                coalesce(quote_literal(p_lim), 'NULL'), coalesce(p_mood, 'NULL'))
$$;
-- ausserhalb
SELECT t.throws(pg_temp.call('-1', '3', '3', '0', 'none', '3'), '22023', 'Schmerz -1', 'invalid_value');
SELECT t.throws(pg_temp.call('11', '3', '3', '0', 'none', '3'), '22023', 'Schmerz 11', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '0', '3', '0', 'none', '3'), '22023', 'Wohlbefinden 0', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '6', '3', '0', 'none', '3'), '22023', 'Wohlbefinden 6', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '3', '0', '0', 'none', '3'), '22023', 'Motivation 0', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '3', '6', '0', 'none', '3'), '22023', 'Motivation 6', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '3', '3', '-1', 'none', '3'), '22023', 'Schwellung -1', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '3', '3', '4', 'none', '3'), '22023', 'Schwellung 4', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '3', '3', '0', 'none', '0'), '22023', 'Stimmung 0', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '3', '3', '0', 'none', '6'), '22023', 'Stimmung 6', 'invalid_value');
-- fehlend
SELECT t.throws(pg_temp.call(NULL, '3', '3', '0', 'none', '3'), '22023', 'Schmerz fehlt', 'invalid_value');
SELECT t.throws(pg_temp.call('5', NULL, '3', '0', 'none', '3'), '22023', 'Wohlbefinden fehlt', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '3', NULL, '0', 'none', '3'), '22023', 'Motivation fehlt', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '3', '3', NULL, 'none', '3'), '22023', 'Schwellung fehlt', 'invalid_value');
SELECT t.throws(pg_temp.call('5', '3', '3', '0', NULL, '3'), '22023', 'Einschraenkungen fehlen', 'invalid_limitations');
SELECT t.throws(pg_temp.call('5', '3', '3', '0', 'none', NULL), '22023', 'Stimmung fehlt', 'invalid_value');
SELECT t.throws('SELECT public.submit_daily_checkup(NULL, ' || quote_literal(t.d(1)::text) || ', 5, 3, 3, 0, ''none'', 3)', '22023', 'ID fehlt', 'id_required');
SELECT t.throws('SELECT public.submit_daily_checkup(' || quote_literal(gen_random_uuid()::text) || ', NULL, 5, 3, 3, 0, ''none'', 3)', '22023', 'Tag fehlt', 'invalid_local_day');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1')), 0::bigint, 'kein fehlerhafter Aufruf hat etwas geschrieben');
-- Grenzen
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.lives(pg_temp.call('0', '1', '1', '0', 'none', '1', t.d(1)::text), 'untere Grenzen (Schmerz 0, 1, 1, Schwellung 0, Stimmung 1)');
SELECT t.lives(pg_temp.call('10', '5', '5', '3', 'severe', '5', t.d(2)::text), 'obere Grenzen (Schmerz 10, 5, 5, Schwellung 3, Stimmung 5)');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1')), 2::bigint, 'beide Grenz-Check-ups gespeichert');
-- Tabelle: CHECK-Constraints (Verwaltungssitzung)
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, %L, 11, 3, 3, 0, ''none'', 3)', gen_random_uuid(), t.id('pat_a1'), t.d(3)), '23514', 'CHECK Schmerz');
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, %L, 3, 6, 3, 0, ''none'', 3)', gen_random_uuid(), t.id('pat_a1'), t.d(3)), '23514', 'CHECK Wohlbefinden');
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, %L, 3, 3, 0, 0, ''none'', 3)', gen_random_uuid(), t.id('pat_a1'), t.d(3)), '23514', 'CHECK Motivation');
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, %L, 3, 3, 3, 4, ''none'', 3)', gen_random_uuid(), t.id('pat_a1'), t.d(3)), '23514', 'CHECK Schwellung');
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, %L, 3, 3, 3, 0, ''none'', 0)', gen_random_uuid(), t.id('pat_a1'), t.d(3)), '23514', 'CHECK Stimmung');
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations) VALUES (%L, %L, %L, 3, 3, 3, 0, ''none'')', gen_random_uuid(), t.id('pat_a1'), t.d(3)), '23502', 'NOT NULL Stimmung');
