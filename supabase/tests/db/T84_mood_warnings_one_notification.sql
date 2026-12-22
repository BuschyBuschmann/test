-- DB-T84 mood_warnings_one_notification (Plan 12.2, 6.9, N-16; F2-6a Trigger-Teil, F2-8a Sicht
-- v_warning_messages): Check-ups Tage 1-4 und 6-7 mit mood <= 2, danach Tag 5 -> drei
-- mood_low_streak (Tage 5, 6, 7) mit derselben trigger_checkup_id; in Reihenfolge eingefuegt -> drei
-- Zeichen mit drei verschiedenen trigger_checkup_id.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc84_' || d, t.d(d), 2, 2) FROM unnest(ARRAY[1,2,3,4,6,7]) d;
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), '', 'vor Tag 5: kein Zeichen');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.cu('dc84_5', t.d(5), 2, 2), false, 'Tag 5 schliesst die Luecke: warning_raised false (Stimmung)');
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7', 'drei Zeichen fuer Tage 5, 6, 7');
SELECT t.is((SELECT count(DISTINCT trigger_checkup_id) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 1::bigint, 'alle drei haben dieselbe trigger_checkup_id (eine gemeinsame Meldung)');
SELECT t.is((SELECT min(trigger_checkup_id::text) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), t.id('dc84_5')::text, 'trigger_checkup_id = der Check-up von Tag 5');
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND daily_checkup_id <> trigger_checkup_id), 2::bigint, 'zwei Zeichen beziehen sich auf die Check-ups der Tage 6 und 7');
-- in Reihenfolge: je Tag eine eigene Meldung
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc84_' || d, t.d(d), 2, 2) FROM generate_series(1, 7) d;
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7', 'in Reihenfolge: dieselben drei Zeichen');
SELECT t.is((SELECT count(DISTINCT trigger_checkup_id) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 3::bigint, 'in Reihenfolge: drei verschiedene trigger_checkup_id (drei Meldungen)');
SELECT t.ok((SELECT bool_and(trigger_checkup_id = daily_checkup_id) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 'jedes Zeichen traegt die ID seines eigenen Check-ups');

-- Sicht v_warning_messages (L7, F2-8a): in Reihenfolge je Tag eine Meldung (jetzt: drei Meldungen);
-- ausserdem der Eingang mit Luecke (eine Meldung mit drei Tagen)
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT count(*) FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), 3::bigint, 'in Reihenfolge: drei Meldungen');
SELECT t.is((SELECT string_agg(array_length(local_days, 1)::text, ',') FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), '1,1,1', 'in Reihenfolge: je Meldung ein Tag');
SELECT t.as_admin();
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc84_' || d, t.d(d), 2, 2) FROM unnest(ARRAY[1,2,3,4,6,7,5]) d;
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT count(*) FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), 1::bigint, 'mit Luecke: eine Meldung');
SELECT t.is((SELECT array_length(local_days, 1) FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), 3, 'die Meldung hat drei Tage');
SELECT t.is((SELECT local_days FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), ARRAY[t.d(5), t.d(6), t.d(7)], 'Tage 5, 6, 7 aufsteigend');
SELECT t.is((SELECT array_length(sign_ids, 1) FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), 3, 'drei Zeichen-IDs');
SELECT t.is((SELECT array_length(checkup_ids, 1) FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), 3, 'drei Check-up-IDs');
SELECT t.is((SELECT reason_code || '/' || unseen FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), 'mood_low_streak/true', 'Grund Stimmung, ungesehen');
SELECT t.is((SELECT pain FROM public.v_warning_messages WHERE patient_id = t.id('pat_a1')), NULL::integer, 'Stimmungs-Meldung ohne Schmerzwert');
SELECT t.is((SELECT unseen_warning_count FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a1')), 1::bigint, 'v_wellbeing_overview zaehlt eine Meldung');
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 1::bigint, 'v_patient_list zaehlt dieselbe eine Meldung');
