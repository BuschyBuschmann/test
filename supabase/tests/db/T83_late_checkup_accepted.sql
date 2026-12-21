-- DB-T83 late_checkup_accepted (Plan 12.2, 6.7 Nr. 3, B-35, MAJOR-B; F2-6a): Tagesgrenze
-- Bindungstag - 1 <= local_day <= UTC-Datum + 1 (kein Hoechstalter): ein Tage spaeter gesendeter
-- Check-up wird angenommen und ausgewertet (Warnzeichen fuer seinen Tag, nachtraeglich fuer vorhandene
-- Folgetage); ausserhalb -> invalid_local_day (22023, die App stellt zurueck).
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
-- Grenzen mit der echten Uhr (Patientin Clara, Bindung heute)
SELECT t.prep_checkups('pat_a3');
SELECT t.as_admin();
UPDATE public.patients SET bound_at = app.utc_now() WHERE id = t.id('pat_a3');   -- Bindungstag = heute
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.lives(format('SELECT t.cu(%L, %L)', 'dc83_lo', t.today() - 1), 'Bindungstag - 1 -> angenommen');
SELECT t.throws(format('SELECT t.cu(%L, %L)', 'dc83_lo2', t.today() - 2), '22023', 'Bindungstag - 2 -> invalid_local_day', 'invalid_local_day');
SELECT t.lives(format('SELECT t.cu(%L, %L)', 'dc83_hi', t.today() + 1), 'UTC-Datum + 1 -> angenommen');
SELECT t.throws(format('SELECT t.cu(%L, %L)', 'dc83_hi2', t.today() + 2), '22023', 'UTC-Datum + 2 -> invalid_local_day', 'invalid_local_day');
SELECT t.throws(format('SELECT t.cu(%L, %L)', 'dc83_far', t.today() + 400), '22023', 'weit in der Zukunft -> invalid_local_day', 'invalid_local_day');
SELECT t.throws(format('SELECT t.cu(%L, %L)', 'dc83_old', t.today() - 4000), '22023', 'weit in der Vergangenheit (vor Bindung) -> invalid_local_day', 'invalid_local_day');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a3')), 2::bigint, 'abgelehnte Check-ups nicht gespeichert');

-- Server-Uhr auf Tag D+3: Check-up mit local_day = D wird angenommen und ausgewertet (D = heute, Bindung heute).
-- D wird vor dem Stellen der Uhr festgehalten (t.today() folgt der Uhr).
SELECT t.prep_checkups('pat_a1');
SELECT t.as_admin();
UPDATE public.patients SET bound_at = app.utc_now() WHERE id = t.id('pat_a1');
\o
SELECT t.today() AS d0 \gset
\o /dev/null
SELECT t.set_clock((:'d0'::date + 3)::timestamptz + interval '12 hours');
SELECT t.is(t.today(), :'d0'::date + 3, 'Server-Uhr steht auf D+3');
SELECT t.as_user(t.id('anon_a1'), true);
-- Folgetage D+1 (Schmerz 9) und D+2..D+4 (Stimmung 2) sind schon da
SELECT t.is(t.cu('dc83_d1', :'d0'::date + 1, 9, 2), true, 'Tag D+1 (Schmerz 9, mood 2): pain_high');
SELECT t.cu('dc83_d2', :'d0'::date + 2, 2, 2);
SELECT t.cu('dc83_d3', :'d0'::date + 3, 2, 2);
SELECT t.cu('dc83_d4', :'d0'::date + 4, 2, 2);
-- der Check-up von D kommt erst jetzt (3 Tage verspaetet, Schmerz 8, mood 2)
SELECT t.is(t.cu('dc83_d0', :'d0'::date, 8, 2), true, 'verspaeteter Check-up D (Schmerz 8) -> angenommen, warning_raised true');
-- Grenzen mit der verschobenen Uhr: UTC-Datum + 1 = D+4
SELECT t.throws(format('SELECT t.cu(%L, %L)', 'dc83_d5', :'d0'::date + 5), '22023', 'Uhr D+3: D+5 -> invalid_local_day', 'invalid_local_day');
SELECT t.throws(format('SELECT t.cu(%L, %L)', 'dc83_d6', :'d0'::date + 6), '22023', 'Uhr D+3: D+6 -> invalid_local_day', 'invalid_local_day');
SELECT t.as_admin();
SELECT t.reset_clock();
SELECT t.is((SELECT string_agg(reason_code || '@' || (local_day - :'d0'::date), ',' ORDER BY reason_code, local_day) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')),
            'mood_low_streak@4,pain_high@0,pain_high@1',
            'pain_high fuer D, Stimmungskette D..D+4 -> Zeichen fuer D+4 (nachtraeglich fuer den vorhandenen Folgetag); Anstiegsregel fuer D+1 greift nicht (Schmerz sinkt)');
SELECT t.is((SELECT trigger_checkup_id FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND reason_code = 'mood_low_streak'), t.id('dc83_d0'), 'das nachtraegliche Zeichen traegt die ID des verspaeteten Check-ups');
-- Anstiegsregel fuer D, falls ein verspaeteter Vortag niedrig ist
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc83_dm1', :'d0'::date - 1, 1, 3);
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_rise' AND local_day = :'d0'::date), 1::bigint, 'verspaeteter Vortag D-1 (Schmerz 1) erzeugt pain_rise fuer D (8 - 1 >= 3)');
-- Wiederholung derselben ID nach Uhrwechsel: weiterhin gleiche Antwort
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(public.submit_daily_checkup(t.id('dc83_d0'), :'d0'::date, 8, 3, 3, 0, 'none', 2), true, 'Wiederholung des verspaeteten Check-ups: gleiche Antwort true');
