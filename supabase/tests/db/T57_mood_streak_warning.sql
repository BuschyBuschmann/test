-- DB-T57 mood_streak_warning (Plan 12.2, 6.9, N-16, MINOR-5, MINOR-G; F2-6a): Stimmungs-Kette:
-- 5 aufeinanderfolgende Kalendertage mit Check-up und mood <= 2 -> mood_low_streak fuer Tag 5 und je
-- weiteren Tag; 4 Tage, mood 3 oder ein Tag ohne Check-up -> keines; Einfuegen ausser der Reihe
-- ergibt dieselbe Menge; Wiederholung derselben ID erzeugt nichts zusaetzlich; Zaehlung je Verletzung
-- (Verletzungswechsel, MINOR-G: ein nach dem Wechsel eingegangener Check-up eines frueheren Tages
-- gehoert zur alten Verletzung). Tage: t.d(n); t.signs() zeigt 'reason@n'.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();

CREATE FUNCTION pg_temp.run(p_days integer[], p_mood integer DEFAULT 2) RETURNS void LANGUAGE plpgsql AS $$
DECLARE d integer;
BEGIN
  PERFORM t.prep_checkups('pat_a1');
  PERFORM t.as_user(t.id('anon_a1'), true);
  FOREACH d IN ARRAY p_days LOOP
    PERFORM t.cu('dc57_' || d, t.d(d), 2, p_mood);
  END LOOP;
  PERFORM t.as_admin();
END $$;

-- 5 Tage -> Tag 5
SELECT pg_temp.run(ARRAY[1,2,3,4,5]);
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5', '5 Tage in Folge (mood 2): Zeichen fuer Tag 5');
-- 7 Tage -> Tage 5, 6, 7
SELECT pg_temp.run(ARRAY[1,2,3,4,5,6,7]);
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7', '7 Tage: je ein weiteres Zeichen an Tag 6 und 7');
-- 4 Tage -> keines
SELECT pg_temp.run(ARRAY[1,2,3,4]);
SELECT t.is(t.signs('pat_a1'), '', '4 Tage: kein Zeichen');
-- mood 3 -> keines
SELECT pg_temp.run(ARRAY[1,2,3,4,5], 3);
SELECT t.is(t.signs('pat_a1'), '', '5 Tage mit mood 3: kein Zeichen');
-- mood 1 zaehlt mit
SELECT pg_temp.run(ARRAY[1,2,3,4,5], 1);
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5', 'mood 1 zaehlt (<= 2)');
-- ein Tag mit mood 3 mitten in der Folge unterbricht
SELECT pg_temp.run(ARRAY[1,2,4,5,6]);
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc57_3', t.d(3), 2, 3);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), '', 'Tag 3 mit mood 3 unterbricht: Tage 1-2 und 4-6 ergeben keine Kette');
-- Tag ohne Check-up unterbricht: 1-4, Luecke, 6-9
SELECT pg_temp.run(ARRAY[1,2,3,4,6,7,8,9]);
SELECT t.is(t.signs('pat_a1'), '', 'Tage 1-4, Luecke, 6-9: kein Zeichen');
-- die Luecke wird nachtraeglich geschlossen: Tage 1-9 -> Zeichen fuer Tage 5-9
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc57_5', t.d(5), 2, 2);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7,mood_low_streak@8,mood_low_streak@9', 'Luecke nachtraeglich geschlossen: Zeichen fuer 5 bis 9');
-- Einfuegen ausser der Reihe: Endmenge wie in Reihenfolge
SELECT pg_temp.run(ARRAY[1,2,4,5,3]);
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5', 'Tag 3 zuletzt: dieselbe Endmenge');
SELECT pg_temp.run(ARRAY[5,4,3,2,1]);
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5', 'umgekehrte Reihenfolge: dieselbe Endmenge');
SELECT pg_temp.run(ARRAY[7,6,1,2,3,4,5]);
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7', 'Tage 6 und 7 zuerst, Kette danach geschlossen: Zeichen fuer 5, 6, 7');
-- Wiederholung derselben ID: nichts zusaetzlich
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc57_7', t.d(7), 2, 2);
SELECT t.cu('dc57_3', t.d(3), 2, 2);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7', 'Wiederholung derselben IDs: nichts zusaetzlich');
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1')), 7::bigint, 'Wiederholung: keine zusaetzlichen Check-ups');
-- Details der Zeichen: ohne Text, Stimmungs-Zeichen melden den Patienten nicht
SELECT t.ok((SELECT bool_and(source = 'checkup' AND layer = 'server' AND level IS NULL AND NOT notify_patient AND seen_at IS NULL
                             AND daily_checkup_id = (SELECT dc.id FROM public.daily_checkups dc WHERE dc.patient_id = ws.patient_id AND dc.local_day = ws.local_day))
               FROM public.warning_signs ws WHERE patient_id = t.id('pat_a1')), 'Zeichen: source checkup, notify_patient false, Bezug auf den Check-up des Tages');

-- je Verletzung (N-16, MINOR-G): Verletzung A bis zum Wechseltag d(5), danach B
-- (Nachbildung start_new_injury; am Wechseltag gehoert der Check-up zur NEUEN Verletzung)
SELECT pg_temp.run(ARRAY[]::integer[]);
\o
SELECT id AS inj_a57, t.id('inj_b57') AS inj_b57 FROM public.injuries WHERE patient_id = t.id('pat_a1') \gset
\o /dev/null
UPDATE public.injuries SET started_on = t.d(-5), closed_on = t.d(5) WHERE id = :'inj_a57';
INSERT INTO public.injuries (id, patient_id, label, reference_date, started_on) VALUES (:'inj_b57', t.id('pat_a1'), 'Neu', t.d(5), t.d(5));
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc57_1', t.d(1), 2, 2);
SELECT t.cu('dc57_2', t.d(2), 2, 2);
SELECT t.cu('dc57_4', t.d(4), 2, 2);
SELECT t.cu('dc57_5', t.d(5), 2, 2);
SELECT t.cu('dc57_6', t.d(6), 2, 2);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), '', 'Tage 1-4 bei A, Tage 5-6 bei B (Wechseltag zaehlt zu B): keines');
SELECT t.is((SELECT string_agg(local_day - t.d(0) || ':' || (CASE injury_id WHEN :'inj_a57' THEN 'A' WHEN :'inj_b57' THEN 'B' END), ',' ORDER BY local_day) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1')),
            '1:A,2:A,4:A,5:B,6:B', 'MINOR-G: Tage vor dem Wechsel -> A, Wechseltag und danach -> B');
-- verspaeteter Tag 3 der alten Verletzung geht NACH dem Wechsel ein: gehoert zu A, schliesst dort die Tage 1-4;
-- zusammen mit Tag 0 (ebenfalls spaet) entsteht in A die Kette 0-4 -> Zeichen fuer Tag 4
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc57_3', t.d(3), 2, 2);
SELECT t.as_admin();
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc57_3')), :'inj_a57'::uuid, 'verspaeteter Check-up (Tag 3) nach dem Wechsel -> alte Verletzung A');
SELECT t.is(t.signs('pat_a1'), '', 'A hat erst Tage 1-4 (4 Tage), B nur 5-6: weiterhin keines');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc57_0', t.d(0), 2, 2);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@4', 'Tag 0 (A) schliesst die Kette 0-4 in A: Zeichen fuer Tag 4; B zaehlt nicht mit');
SELECT t.is((SELECT ws.trigger_checkup_id FROM public.warning_signs ws WHERE ws.patient_id = t.id('pat_a1')), t.id('dc57_0'), 'trigger_checkup_id = der spaet eingegangene Check-up');
SELECT t.is((SELECT dc.injury_id FROM public.warning_signs ws JOIN public.daily_checkups dc ON dc.id = ws.daily_checkup_id WHERE ws.patient_id = t.id('pat_a1')), :'inj_a57'::uuid, 'das Zeichen gehoert zu Verletzung A');
-- B: Tage 5-9 -> Zeichen fuer Tag 9 (5. Tag der Kette in B)
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc57_7', t.d(7), 2, 2);
SELECT t.cu('dc57_8', t.d(8), 2, 2);
SELECT t.cu('dc57_9', t.d(9), 2, 2);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@4,mood_low_streak@9', 'Tage 5-9 bei B: Zeichen fuer Tag 9 (5. Tag in B)');
-- Tag vor allen Verletzungen -> fruehste Verletzung A
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc57_m8', t.d(-8), 2, 3);
SELECT t.as_admin();
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc57_m8')), :'inj_a57'::uuid, 'MINOR-G: Tag vor started_on aller Verletzungen -> fruehste Verletzung A');
