-- DB-T55 daily_checkup_once_per_day (Plan 12.2, 6.4, 6.9; F2-6a): ein Check-up je Patient und Tag;
-- zweite Meldung am selben Tag mit anderer ID -> already_submitted (P0001, nichts geschrieben);
-- gleiche ID erneut -> Erfolg; anderer Tag und anderer Patient am selben Tag sind frei.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.prep_checkups('pat_a1');
SELECT t.prep_checkups('pat_a3');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc55_a', t.d(1), 4);
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 2, 2, 2, 0, ''none'', 2)', gen_random_uuid(), t.d(1)), 'P0001',
                'zweiter Check-up desselben Tages mit anderer ID -> already_submitted', 'already_submitted');
SELECT t.is(t.cu('dc55_a', t.d(1), 4), false, 'gleiche ID erneut -> Erfolg (false)');
SELECT t.lives(format('SELECT t.cu(%L, %L)', 'dc55_b', t.d(2)), 'anderer Tag -> angenommen');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.lives(format('SELECT t.cu(%L, %L)', 'dc55_c', t.d(1)), 'anderer Patient am selben Tag -> angenommen');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1')), 2::bigint, 'Patient 1: zwei Zeilen (Tage 1 und 2)');
SELECT t.is((SELECT pain FROM public.daily_checkups WHERE id = t.id('dc55_a')), 4, 'erster Check-up unveraendert');
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1') AND local_day = t.d(1)), 1::bigint, 'je Tag eine Zeile');
-- Eindeutigkeit auch in der Tabelle (Verwaltungssitzung)
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (%L, %L, %L, 3, 3, 3, 0, ''none'', 3)',
                gen_random_uuid(), t.id('pat_a1'), t.d(1)), '23505', 'UNIQUE (patient_id, local_day) in der Tabelle');
-- Reihenfolge der Pruefungen: der doppelte Tag zeigt sich erst nach gueltigen Werten und gueltigem Tag
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 99, 2, 2, 0, ''none'', 2)', gen_random_uuid(), t.d(1)), '22023', 'ungueltiger Wert vor already_submitted', 'invalid_value');
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 2, 2, 2, 0, ''none'', 2)', gen_random_uuid(), t.today() + 5), '22023', 'ungueltiger Tag vor already_submitted', 'invalid_local_day');
