-- DB-T89 mark_warnings_seen (Plan F2-8 1.2; Entscheidung F3): nur die uebergebenen Zeichen des Patienten mit
-- seen_at IS NULL werden gesetzt (praxisweit, eine gemeinsame seen_at); fremde und unbekannte IDs werden still
-- uebergangen; leere Liste = Erfolg; NULL-Liste -> invalid_value; ein nach dem Laden eingetroffenes Zeichen
-- bleibt ungesehen; bereits gesehene behalten ihren Zeitpunkt; Auswirkung auf v_patient_list und die Uebersicht.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_admin();
UPDATE public.warning_signs SET seen_at = NULL WHERE patient_id = t.id('pat_a1');
SELECT t.is(t.count(format('SELECT 1 FROM public.warning_signs WHERE patient_id = %L AND seen_at IS NULL', t.id('pat_a1'))), 2::bigint, 'Ausgang: zwei ungesehene Zeichen (Schmerz hoch, Schwellung)');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 2::bigint, 'Liste zaehlt zwei');
SELECT t.is((SELECT unseen_warning_count FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a1')), 2::bigint, 'Uebersicht zaehlt zwei');
-- ein Zeichen als gesehen markieren; das zweite "traf nach dem Laden ein"
SELECT t.lives(format('SELECT public.mark_warnings_seen(%L, ARRAY[(SELECT id FROM public.warning_signs WHERE patient_id = %L AND reason_code = ''pain_high'')])', t.id('pat_a1'), t.id('pat_a1')), 'ein Zeichen gesehen');
SELECT t.is(t.count(format('SELECT 1 FROM public.warning_signs WHERE patient_id = %L AND seen_at IS NULL', t.id('pat_a1'))), 1::bigint, 'nur das uebergebene gesehen');
SELECT t.is((SELECT reason_code FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND seen_at IS NULL), 'swelling_severe', 'Schwellung bleibt ungesehen');
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 1::bigint, 'Liste zaehlt eins');
-- gleiche seen_at fuer die ganze Praxis: der andere Physio sieht dieselbe Zeile gesehen
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a1')), 1::bigint, 'Kollegin: gleicher Stand praxisweit');
SELECT t.as_admin();
UPDATE public.warning_signs SET seen_at = '2026-01-01 10:00:00+00' WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high';
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.mark_warnings_seen(%L, (SELECT array_agg(id) FROM public.warning_signs WHERE patient_id = %L))', t.id('pat_a1'), t.id('pat_a1')), 'alle uebergeben');
SELECT t.is((SELECT seen_at FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high'), '2026-01-01 10:00:00+00'::timestamptz, 'bereits gesehenes behaelt seen_at');
SELECT t.is(t.count(format('SELECT 1 FROM public.warning_signs WHERE patient_id = %L AND seen_at IS NULL', t.id('pat_a1'))), 0::bigint, 'alle gesehen');
-- fremde und unbekannte IDs
SELECT t.as_admin();
UPDATE public.warning_signs SET seen_at = NULL WHERE patient_id IN (t.id('pat_a1'), t.id('pat_a3'), t.id('pat_b1'));
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.mark_warnings_seen(%L, ARRAY[(SELECT id FROM public.warning_signs WHERE patient_id = %L LIMIT 1), %L])', t.id('pat_a1'), t.id('pat_a3'), gen_random_uuid()), 'Zeichen eines anderen Patienten und unbekannte ID: Erfolg');
SELECT t.is(t.count(format('SELECT 1 FROM public.warning_signs WHERE patient_id IN (%L, %L) AND seen_at IS NOT NULL', t.id('pat_a1'), t.id('pat_a3'))), 0::bigint, 'nichts gesetzt');
SELECT t.lives(format('SELECT public.mark_warnings_seen(%L, ARRAY[]::uuid[])', t.id('pat_a1')), 'leere Liste: Erfolg');
SELECT t.throws(format('SELECT public.mark_warnings_seen(%L, NULL)', t.id('pat_a1')), '22023', 'NULL-Liste -> invalid_value', 'invalid_value');
SELECT t.throws(format('SELECT public.mark_warnings_seen(%L, ARRAY[]::uuid[])', t.id('pat_b1')), '42501', 'fremder Patient -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.mark_warnings_seen(%L, ARRAY[]::uuid[])', gen_random_uuid()), '42501', 'unbekannter Patient -> 42501 (gleich)', 'not_allowed');
SELECT t.throws(format('SELECT public.mark_warnings_seen(%L, NULL)', t.id('pat_b1')), '42501', 'fremder Patient mit NULL-Liste: zuerst 42501', 'not_allowed');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT public.mark_warnings_seen(%L, ARRAY[]::uuid[])', t.id('pat_a1')), '42501', 'Patient -> 42501', 'not_allowed');
