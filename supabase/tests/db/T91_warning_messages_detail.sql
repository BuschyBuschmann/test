-- DB-T91 warning_messages_detail (Plan F2-8 1.6, Brief 13): v_warning_messages liefert je Meldung Schmerzwert und
-- Wert des Vortags (Text "8 von 10", "von 3 auf 7 zum Vortag"), Tage, Zeichen- und Check-up-IDs und "ungesehen";
-- Stimmungskette = eine Meldung; mark_warnings_seen mit den Zeichen-IDs der Meldung macht sie gesehen.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc91_a', t.d(35), 3, 2);
SELECT t.cu('dc91_b', t.d(36), 3, 2);
SELECT t.cu('dc91_c', t.d(37), 3, 2);
SELECT t.cu('dc91_2', t.d(38), 3, 2);
SELECT t.cu('dc91_3', t.d(39), 3, 2);
SELECT t.cu('dc91_4', t.d(40), 7, 3, 3);
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT string_agg(reason_code, ',' ORDER BY reason_code) FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), 'mood_low_streak,pain_high,pain_rise,swelling_severe', 'vier Meldungen: Stimmung (eine), Schmerz hoch, Anstieg, Schwellung');
SELECT t.is((SELECT pain || '/' || previous_pain FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high'), '7/3', 'Schmerz hoch: 7, Vortag 3');
SELECT t.is((SELECT pain || '/' || previous_pain FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_rise'), '7/3', 'Anstieg: von 3 auf 7');
SELECT t.is((SELECT local_days FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high'), ARRAY[t.d(40)], 'Tag der Meldung');
SELECT t.is((SELECT checkup_ids FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high'), ARRAY[t.id('dc91_4')], 'Check-up-ID der Meldung');
SELECT t.is((SELECT local_days FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'mood_low_streak'), ARRAY[t.d(39)], 'Stimmungskette: Tage 35..39 (Stimmung 2, ab fuenf Tagen), Zeichen am Tag 39');
SELECT t.is((SELECT pain FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'mood_low_streak'), NULL::integer, 'Stimmungsmeldung ohne Schmerzwert');
SELECT t.is((SELECT injury_id FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high'), (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL), 'Verletzung der Meldung');
SELECT t.is((SELECT bool_and(unseen) FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), true, 'alle ungesehen');
-- ohne Vortag: previous_pain NULL
SELECT t.as_admin();
DELETE FROM public.warning_signs WHERE patient_id = t.id('pat_a1');
DELETE FROM public.daily_checkups WHERE patient_id = t.id('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc91_5', t.d(40), 9, 3);
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT pain || '/' || coalesce(previous_pain::text, 'kein Vortag') FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high'), '9/kein Vortag', 'Schmerz hoch ohne Vortag: previous_pain NULL');
-- gesehen: ueber die IDs der Meldung
SELECT public.mark_warnings_seen(t.id('pat_a1'), (SELECT sign_ids FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high'));
SELECT t.is((SELECT unseen FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high'), false, 'Meldung gesehen');
-- Praxis B sieht nichts
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.count(format('SELECT 1 FROM public.v_warning_messages WHERE patient_id = %L', t.id('pat_a1'))), 0::bigint, 'fremde Praxis: nichts');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.count('SELECT 1 FROM public.v_warning_messages'), 0::bigint, 'Patient: 0 Zeilen');
