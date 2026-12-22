-- DB-T87 new_injury_reassigns_checkups (Plan F2-8 1.4, L5-Auflage 1 / f2-6-plan MINOR 1): start_new_injury haengt
-- Tages-Check-ups ab dem Wechseltag in die neue Verletzung um und bewertet die Check-up-Warnzeichen neu:
-- pain_rise und mood_low_streak, die ihren Vortag bzw. ihre Kette in der alten Verletzung hatten, entfallen;
-- pain_high und swelling_severe bleiben samt seen_at; Check-ups vor dem Wechseltag bleiben in der alten Verletzung.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
-- Ausgangslage: Verletzung seit 30 Tagen; Tage 35..40 (heute = 40) mit Stimmung 2, Schmerz 2,2,2,2,2,8 (Stimmungskette ab 5 Tagen)
CREATE FUNCTION pg_temp.setup(p_pat text, p_anon text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM t.prep_checkups(p_pat);
  UPDATE public.injuries SET started_on = t.d(30), reference_date = t.d(30) WHERE patient_id = t.id(p_pat) AND closed_on IS NULL;
  PERFORM t.as_user(t.id(p_anon), true);
  PERFORM t.cu('dc87_' || p_pat || '_35', t.d(35), 2, 2);
  PERFORM t.cu('dc87_' || p_pat || '_36', t.d(36), 2, 2);
  PERFORM t.cu('dc87_' || p_pat || '_37', t.d(37), 2, 2);
  PERFORM t.cu('dc87_' || p_pat || '_38', t.d(38), 2, 2);
  PERFORM t.cu('dc87_' || p_pat || '_39', t.d(39), 2, 2);
  PERFORM t.cu('dc87_' || p_pat || '_40', t.d(40), 8, 2);
  PERFORM t.as_admin();
END $$;
SELECT pg_temp.setup('pat_a1', 'anon_a1');
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@39,mood_low_streak@40,pain_high@40,pain_rise@40', 'vor dem Wechsel: Kette ab Tag 39, Schmerz hoch und Anstieg am Tag 40');
UPDATE public.warning_signs SET seen_at = '2026-01-01 10:00:00+00' WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high';
-- Wechsel am heutigen Tag (Tag 40): nur Tag 40 wechselt die Verletzung
SELECT t.as_user(t.id('phys_a1'));
SELECT public.start_new_injury(t.id('pat_a1'), t.id('inj87_new'), (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL), 'Neu', NULL, t.today());
SELECT t.as_admin();
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc87_pat_a1_40')), t.id('inj87_new'), 'Check-up des Wechseltags jetzt in der neuen Verletzung');
SELECT t.is((SELECT injury_id <> t.id('inj87_new') FROM public.daily_checkups WHERE id = t.id('dc87_pat_a1_39')), true, 'Check-up des Vortags bleibt in der alten Verletzung');
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@39,pain_high@40', 'nach dem Wechsel: Anstieg und Kette des Wechseltags entfallen, Schmerz hoch bleibt');
SELECT t.is((SELECT seen_at FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high'), '2026-01-01 10:00:00+00'::timestamptz, 'pain_high behaelt seen_at');
SELECT t.is((SELECT count(*) FROM public.warning_signs ws WHERE ws.patient_id = t.id('pat_a1') AND NOT EXISTS (SELECT 1 FROM app.expected_checkup_warnings(t.id('pat_a1')) e WHERE e.reason_code = ws.reason_code AND e.local_day = ws.local_day)), 0::bigint, 'jedes verbleibende Zeichen steht in der Sollmenge');
SELECT t.is((SELECT count(*) FROM app.expected_checkup_warnings(t.id('pat_a1')) e WHERE NOT EXISTS (SELECT 1 FROM public.warning_signs ws WHERE ws.patient_id = t.id('pat_a1') AND e.reason_code = ws.reason_code AND e.local_day = ws.local_day)), 0::bigint, 'jedes Soll-Zeichen ist vorhanden');
-- Wechsel am Vortag (Tag 39): Tage 39 und 40 wechseln, Kette 35..38 in der alten Verletzung ist zu kurz
SELECT pg_temp.setup('pat_a3', 'anon_a3');
SELECT t.is(t.signs('pat_a3'), 'mood_low_streak@39,mood_low_streak@40,pain_high@40,pain_rise@40', 'Patient 2 vor dem Wechsel: gleiche Lage');
SELECT t.as_user(t.id('phys_a1'));
SELECT public.start_new_injury(t.id('pat_a3'), t.id('inj87_new3'), (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a3') AND closed_on IS NULL), 'Neu', NULL, t.today() - 1);
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a3') AND injury_id = t.id('inj87_new3')), 2::bigint, 'zwei Check-ups (Tage 39 und 40) in der neuen Verletzung');
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a3') AND injury_id <> t.id('inj87_new3')), 4::bigint, 'vier Check-ups (Tage 35 bis 38) in der alten Verletzung');
SELECT t.is(t.signs('pat_a3'), 'pain_high@40,pain_rise@40', 'beide Ketten (alt: 4 Tage, neu: 2 Tage) zu kurz: nur Schmerzzeichen, Anstieg (beide Tage jetzt neu) bleibt');
-- dritter Wechsel am selben Tag: Tag 40 zieht in die dritte Verletzung, sein Vortag (39) bleibt in der zweiten
SELECT t.as_user(t.id('phys_a1'));
SELECT public.start_new_injury(t.id('pat_a3'), t.id('inj87_new3b'), t.id('inj87_new3'), 'Noch eine', NULL, t.today());
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a3'), 'pain_high@40', 'Anstieg entfaellt, weil der Vortag nun zu einer anderen Verletzung gehoert; Schmerz hoch bleibt');
