-- DB-T77 warning_rules_decided (Plan 12.2, 6.9, O-2, N-16; F2-6a): Schmerz 7 -> pain_high, 6 -> keines;
-- Anstieg 3 zum Vortag derselben Verletzung -> pain_rise, 2 -> keines, ohne Vortag -> keines,
-- Vortag einer anderen Verletzung -> keines (MINOR-G: Zuordnung nach local_day); Schwellung 3 ->
-- swelling_severe, 2 -> keines; notify_patient true fuer Schmerz/Schwellung; warning_raised entsprechend;
-- warning_rules ohne is_provisional, mit den entschiedenen Werten.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
-- (Tag, Schmerz, Schwellung) mit Luecken, damit sich die Faelle nicht beeinflussen
SELECT t.is(t.cu('dc77_1', t.d(1), 7), true, 'Schmerz 7: pain_high, warning_raised true');
SELECT t.is(t.cu('dc77_4', t.d(4), 6), false, 'Schmerz 6: kein Zeichen, false');
SELECT t.is(t.cu('dc77_7', t.d(7), 1), false, 'Tag 7 (Schmerz 1): false');
SELECT t.is(t.cu('dc77_8', t.d(8), 4), true, 'Tag 8 (Schmerz 4, Anstieg 3 zu Tag 7): pain_rise, true');
SELECT t.is(t.cu('dc77_11', t.d(11), 1), false, 'Tag 11 (Schmerz 1): false');
SELECT t.is(t.cu('dc77_12', t.d(12), 3), false, 'Tag 12 (Anstieg 2): kein Zeichen, false');
SELECT t.is(t.cu('dc77_15', t.d(15), 5), false, 'Tag 15 (Schmerz 5, kein Vortag): kein Zeichen, false');
SELECT t.is(t.cu('dc77_18', t.d(18), 0, 3, 3), true, 'Schwellung 3: swelling_severe, true');
SELECT t.is(t.cu('dc77_21', t.d(21), 0, 3, 2), false, 'Schwellung 2: kein Zeichen, false');
SELECT t.is(t.cu('dc77_24', t.d(24), 8, 3, 3), true, 'Schmerz 8 und Schwellung 3 im selben Check-up: ein warning_raised true');
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'pain_high@1,pain_high@24,pain_rise@8,swelling_severe@18,swelling_severe@24', 'genau die erwarteten Zeichen');
SELECT t.ok((SELECT bool_and(notify_patient) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 'notify_patient = true fuer pain_high, pain_rise, swelling_severe');
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND trigger_checkup_id = t.id('dc77_24')), 2::bigint, 'zwei Zeichen mit trigger_checkup_id des Check-ups 24');
-- pain_rise ueber die Verletzungsgrenze (MINOR-G): Tag 31 gehoert zu A, Tag 32 (Wechseltag) zu B
SELECT t.prep_checkups('pat_a3');
\o
SELECT id AS inj_a77 FROM public.injuries WHERE patient_id = t.id('pat_a3') \gset
\o /dev/null
UPDATE public.injuries SET started_on = t.d(-5), closed_on = t.d(32) WHERE id = :'inj_a77';
INSERT INTO public.injuries (id, patient_id, label, reference_date, started_on) VALUES (t.id('inj_b77'), t.id('pat_a3'), 'Neu', t.d(32), t.d(32));
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(t.cu('dc77_c31', t.d(31), 1), false, 'A: Tag 31 Schmerz 1');
SELECT t.is(t.cu('dc77_c32', t.d(32), 6), false, 'B (Wechseltag): Schmerz 6, Vortag aus anderer Verletzung -> kein pain_rise, false');
SELECT t.is(t.cu('dc77_c33', t.d(33), 9), true, 'B: Tag 33 Schmerz 9, Anstieg 3 zum Vortag derselben Verletzung -> pain_rise und pain_high');
SELECT t.as_admin();
SELECT t.is((SELECT string_agg(reason_code || '@' || (local_day - t.d(0)), ',' ORDER BY reason_code) FROM public.warning_signs WHERE patient_id = t.id('pat_a3')), 'pain_high@33,pain_rise@33', 'Vortag der anderen Verletzung zaehlt nicht');
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc77_c32')), t.id('inj_b77'), 'Wechseltag gehoert zur neuen Verletzung B (Nutzerentscheid MINOR-G)');
-- derselbe Fall in der Reihenfolge Tag 32 zuerst, spaeter Tag 31 (verspaetet): ebenfalls kein pain_rise fuer Tag 32
SELECT t.prep_checkups('pat_a3');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.cu('dc77_c32', t.d(32), 6);
SELECT t.cu('dc77_c31', t.d(31), 1);
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a3')), 0::bigint, 'verspaeteter Vortag aus anderer Verletzung erzeugt kein pain_rise');
-- Regeln
SELECT t.is((SELECT count(*) FROM pg_attribute WHERE attrelid = 'public.warning_rules'::regclass AND attname = 'is_provisional'), 0::bigint, 'warning_rules hat keine Spalte is_provisional');
SELECT t.is((SELECT string_agg(id || ':' || version || ':' || active || ':' || (rule - 'reason_code' - 'kind')::text, ' | ' ORDER BY id) FROM public.warning_rules),
            'mood_low_streak:1:true:{"days": 5, "mood_max": 2} | pain_high:1:true:{"min": 7} | pain_rise:1:true:{"delta": 3} | swelling_severe:1:true:{"min": 3}',
            'entschiedene Werte: Schmerz 7, Anstieg 3, Schwellung 3, Stimmung <= 2 an 5 Tagen');
