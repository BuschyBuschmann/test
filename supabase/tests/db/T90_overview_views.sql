-- DB-T90 overview_views (Plan F2-8 1.6): Inhalt von v_wellbeing_overview, v_pain_trend, v_training_since_last_appointment,
-- v_training_days, v_exercise_feedback und v_injury_history (Spaltenform siehe tests/README.md), jeweils nur fuer
-- die eigene Praxis; Patienten ohne Daten liefern definierte Leerwerte.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
-- Sitzungen und Ergebnisse (Seed-Sitzung, ohne Tagespruefung) fuer pat_a1: Plan-Positionen holen
SELECT t.as_admin();
CREATE TEMP TABLE items90 AS
  SELECT pi.id AS item, row_number() OVER (ORDER BY pi.position, pi.id) AS n
    FROM public.plan_items pi JOIN public.plans pl ON pl.id = pi.plan_id WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
GRANT SELECT ON items90 TO PUBLIC;
-- --- Kachel 2: Wohlbefinden ---
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT pain || '/' || wellbeing || '/' || motivation || '/' || swelling || '/' || limitations || '/' || mood || '/' || last_local_day FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a1')),
            '7/3/3/3/mild/4/' || t.today(), 'Wohlbefinden: letzter Check-up der aktiven Verletzung mit allen Werten');
SELECT t.is((SELECT unseen_warning_count FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a1')), 2::bigint, 'Wohlbefinden: zwei ungesehene Meldungen (Schmerz hoch, Schwellung)');
SELECT t.is((SELECT pain FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a2')), NULL::integer, 'Patient ohne Check-up: Werte NULL');
SELECT t.is((SELECT unseen_warning_count FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a2')), 0::bigint, 'Patient ohne Check-up: 0 Meldungen');
SELECT t.is(t.count('SELECT 1 FROM public.v_wellbeing_overview'), 3::bigint, 'eine Zeile je Patient der Praxis (3)');
-- --- Kachel 2/3: Verlauf ---
SELECT t.as_service();
INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood)
VALUES (t.id('dc90_old'), t.id('pat_a1'), t.d(38), 3, 4, 2, 1, 'none', 5);
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.count(format('SELECT 1 FROM public.v_pain_trend WHERE patient_id = %L', t.id('pat_a1'))), 2::bigint, 'Verlauf: zwei Tage');
SELECT t.is((SELECT pain || '/' || wellbeing || '/' || motivation || '/' || swelling || '/' || limitations || '/' || mood FROM public.v_pain_trend WHERE patient_id = t.id('pat_a1') AND local_day = t.d(38)), '3/4/2/1/none/5', 'Verlauf: alle Tageswerte');
SELECT t.is((SELECT injury_id FROM public.v_pain_trend WHERE patient_id = t.id('pat_a1') AND local_day = t.d(38)), (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL), 'Verlauf: Verletzung');
-- --- Kachel 4: Training seit dem letzten Termin ---
SELECT t.is((SELECT counted_from || '/' || counted_from_reason || '/' || training_days || '/' || skipped::text FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a1')),
            t.today() || '/binding/1/[]', 'Training: ohne Termin ab Bindungstag (nicht vor Beginn der Verletzung), ein Trainingstag');
SELECT t.is((SELECT counted_from_reason || '/' || counted_from || '/' || training_days FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a2')), 'injury_start/' || t.today() || '/0', 'Training: ungebunden -> Beginn der Verletzung');
SELECT t.is((SELECT streak_after FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a1')), NULL::integer, 'Training: ohne gemeldeten Streak NULL');
-- Daten ergaenzen (Seed-Rolle): Verletzung seit 20 Tagen, Termin vor 3 Tagen, Sitzungen vor 5 und 1 Tagen
SELECT t.as_service();
UPDATE public.injuries SET started_on = t.today() - 20, reference_date = t.today() - 20 WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL;
INSERT INTO public.appointments (id, patient_id, starts_at, title, created_by_role, created_by)
VALUES (t.id('apt90_past'), t.id('pat_a1'), now() - interval '3 days', 'vergangener Termin', 'physio', t.id('phys_a1'));
INSERT INTO public.appointments (id, patient_id, starts_at, title, created_by_role, created_by)
VALUES (t.id('apt90_pat'), t.id('pat_a1'), now() - interval '10 days', 'eigener vergangener Termin', 'patient', NULL);
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode, items, streak_after)
SELECT t.id('ts90_old'), t.id('pat_a1'), pl.id, t.today() - 5, 'checklist', '[]', 2 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, plan_item_id, status)
SELECT t.id('er90_old'), t.id('pat_a1'), t.id('ts90_old'), t.today() - 5, item, 'done' FROM items90 WHERE n = 1;
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode, items, streak_after)
SELECT t.id('ts90_new'), t.id('pat_a1'), pl.id, t.today() - 1, 'checklist', jsonb_build_array(1, 2, 3, 4), 3 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, plan_item_id, exercise_name, status)
SELECT t.id('er90_n1'), t.id('pat_a1'), t.id('ts90_new'), t.today() - 1, item, 'Kniebeuge', 'done' FROM items90 WHERE n = 1;
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, plan_item_id, exercise_name, status)
SELECT t.id('er90_n2'), t.id('pat_a1'), t.id('ts90_new'), t.today() - 1, item, 'Bruecke', 'skipped' FROM items90 WHERE n = 2;
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, plan_item_id, exercise_name, status)
SELECT t.id('er90_n3'), t.id('pat_a1'), t.id('ts90_new'), t.today() - 1, item, 'Wadenheben', 'skipped' FROM items90 WHERE n = 3;
INSERT INTO public.session_checkups (id, patient_id, training_session_id, local_day, rating) VALUES (t.id('sc90_new'), t.id('pat_a1'), t.id('ts90_new'), t.today() - 1, 2);
INSERT INTO public.session_checkup_items (checkup_id, patient_id, plan_item_id, exercise_id, difficulty, weight_increased, skip_reason)
SELECT t.id('sc90_new'), t.id('pat_a1'), item, t.id('ex_cat1'), 'pain', true, NULL FROM items90 WHERE n = 1;
INSERT INTO public.session_checkup_items (checkup_id, patient_id, plan_item_id, difficulty, skip_reason)
SELECT t.id('sc90_new'), t.id('pat_a1'), item, NULL, 'time' FROM items90 WHERE n = 2;
INSERT INTO public.session_checkup_items (checkup_id, patient_id, plan_item_id, difficulty, weight_increased, skip_reason)
SELECT t.id('sc90_new'), t.id('pat_a1'), item, NULL, NULL, NULL FROM items90 WHERE n = 4;
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT counted_from || '/' || counted_from_reason FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a1')),
            ((now() - interval '3 days') AT TIME ZONE 'UTC')::date + 1 || '/appointment', 'Training: ab dem Tag nach dem letzten Physio-Termin (Patiententermine zaehlen nicht)');
SELECT t.is((SELECT training_days FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a1')), 2::bigint, 'Training: Tage vor dem Termin zaehlen nicht (heute und gestern ja, vor 5 Tagen nein)');
SELECT t.is((SELECT streak_after || '/' || streak_local_day FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a1')), '3/' || (t.today() - 1), 'Training: zuletzt gemeldeter Streak mit Tag');
SELECT t.is((SELECT jsonb_array_length(skipped) FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a1')), 2, 'Training: zwei uebersprungene');
SELECT t.is((SELECT count(*) FROM public.v_training_since_last_appointment, jsonb_array_elements(skipped) e WHERE patient_id = t.id('pat_a1') AND e ->> 'exercise_name' = 'Bruecke' AND e ->> 'skip_reason' = 'time'), 1::bigint, 'Training: Bruecke mit Grund time');
SELECT t.is((SELECT count(*) FROM public.v_training_since_last_appointment, jsonb_array_elements(skipped) e WHERE patient_id = t.id('pat_a1') AND e ->> 'exercise_name' = 'Wadenheben' AND e -> 'skip_reason' = 'null'::jsonb), 1::bigint, 'Training: Wadenheben ohne Grund (null)');
-- --- Kachel 4 Detail: Trainingstage ---
SELECT t.is(t.count(format('SELECT 1 FROM public.v_training_days WHERE patient_id = %L', t.id('pat_a1'))), 3::bigint, 'Trainingstage: drei Tage (heute, gestern, vor 5 Tagen)');
SELECT t.is((SELECT done_count || '/' || planned_count || '/' || rating FROM public.v_training_days WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 1), '1/4/2', 'Trainingstag: 1 erledigt von 4 geplant, Bewertung 2');
SELECT t.is((SELECT rating FROM public.v_training_days WHERE patient_id = t.id('pat_a1') AND local_day = t.today()), 4, 'Trainingstag heute: Bewertung 4 (Seed)');
SELECT t.is((SELECT planned_count FROM public.v_training_days WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 5), NULL::integer, 'Trainingstag ohne Angabe der Positionen: planned_count NULL');
SELECT t.is((SELECT rating FROM public.v_training_days WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 5), NULL::integer, 'Trainingstag ohne Check-up: Bewertung NULL');
-- --- Kachel 5: Bewertungen je Tag und Uebung ---
SELECT t.is((SELECT pain_count || '/' || weight_increased_count || '/' || easy_count || '/' || hard_count || '/' || right_count FROM public.v_exercise_feedback WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 1), '1/1/0/0/0', 'Bewertungen: pain 1, Gewicht erhoeht 1 (Zeilen ohne Angabe fehlen)');
SELECT t.is((SELECT exercise_name FROM public.v_exercise_feedback WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 1), 'Kniebeuge', 'Bewertungen: Name aus dem Ergebnis');
SELECT t.is((SELECT exercise_id FROM public.v_exercise_feedback WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 1), t.id('ex_cat1'), 'Bewertungen: exercise_id');
SELECT t.is((SELECT exercise_key FROM public.v_exercise_feedback WHERE patient_id = t.id('pat_a1') AND local_day = t.today() - 1), t.id('ex_cat1'), 'Bewertungen: exercise_key = exercise_id');
SELECT t.is(t.count(format('SELECT 1 FROM public.v_exercise_feedback WHERE patient_id = %L', t.id('pat_a1'))), 2::bigint, 'Bewertungen: zwei Tageszeilen (heute: right, gestern)');
SELECT t.is((SELECT right_count FROM public.v_exercise_feedback WHERE patient_id = t.id('pat_a1') AND local_day = t.today()), 1::bigint, 'Bewertungen: Seed-Check-up right');
-- --- Historie ---
SELECT t.is((SELECT jsonb_array_length(phases) || '/' || (phases -> 0 ->> 'item_count') || '/' || (phases -> 0 ->> 'title') FROM public.v_injury_history WHERE patient_id = t.id('pat_a1')), '2/2/Phase 1', 'Historie: zwei Phasen, Positionen je Phase, nach Position');
SELECT t.is((SELECT training_days || '/' || note_count || '/' || label FROM public.v_injury_history WHERE patient_id = t.id('pat_a1')), '3/1/Knie', 'Historie: drei Trainingstage, eine Notiz, Name');
-- Grenzfaelle vor dem Wechsel (F2-8aK M4): Ergebnis nach dem spaeteren Abschlusstag (Trainingstreue <= 100 %),
-- uebersprungene Uebung vor dem Zaehlbeginn und uebersprungene Uebung des heutigen Tages (alte Verletzung)
SELECT t.as_service();
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode, items)
SELECT t.id('ts90_today'), t.id('pat_a1'), pl.id, t.today(), 'checklist', '[]' FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed;
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, exercise_name, status)
VALUES (t.id('er90_future'), t.id('pat_a1'), t.id('ts90_today'), t.today() + 1, 'Nachtag', 'done'),
       (t.id('er90_sktoday'), t.id('pat_a1'), t.id('ts90_today'), t.today(), 'Heutige', 'skipped'),
       (t.id('er90_skold'), t.id('pat_a1'), t.id('ts90_old'), t.today() - 5, 'Alte', 'skipped');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT string_agg(e ->> 'exercise_name', ',' ORDER BY e ->> 'exercise_name') FROM public.v_training_since_last_appointment, jsonb_array_elements(skipped) e WHERE patient_id = t.id('pat_a1')),
            'Bruecke,Heutige,Wadenheben', 'Training: uebersprungene vor dem Zaehlbeginn (Alte, vor 5 Tagen) fehlen, die von heute zaehlen');
SELECT t.is((SELECT training_days FROM public.v_injury_history WHERE patient_id = t.id('pat_a1')), 4::bigint, 'Historie: aktive Verletzung ist nach oben offen (vier Tage inkl. morgen)');
SELECT public.start_new_injury(t.id('pat_a1'), t.id('inj90_new'), (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL), 'Schulter', NULL, t.today());
SELECT t.is(t.count(format('SELECT 1 FROM public.v_injury_history WHERE patient_id = %L', t.id('pat_a1'))), 2::bigint, 'Historie: zwei Verletzungen');
SELECT t.is((SELECT closed_on FROM public.v_injury_history WHERE injury_id = (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND label = 'Knie')), t.today(), 'Historie: alte Verletzung geschlossen');
SELECT t.is((SELECT training_days || '/' || note_count || '/' || jsonb_array_length(phases) FROM public.v_injury_history WHERE injury_id = t.id('inj90_new')), '0/0/0', 'Historie: neue Verletzung leer');
SELECT t.is((SELECT counted_from_reason || '/' || training_days FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a1')), 'injury_start/0', 'Training: nach dem Wechsel ab Beginn der neuen Verletzung, 0 Tage');
SELECT t.is((SELECT streak_after FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a1')), 3, 'Streak bleibt ueber den Wechsel');
SELECT t.is((SELECT training_days FROM public.v_injury_history WHERE injury_id = (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND label = 'Knie')), 3::bigint,
            'Historie: abgeschlossene Verletzung zaehlt nur Tage bis closed_on (kein Tag danach, Trainingstreue <= 100 %)');
SELECT t.is((SELECT skipped::text FROM public.v_training_since_last_appointment WHERE patient_id = t.id('pat_a1')), '[]',
            'Training: uebersprungene Uebungen der alten Verletzung zaehlen nicht zur neuen aktiven');
SELECT t.is((SELECT injury_id FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a1')), t.id('inj90_new'), 'Wohlbefinden: neue aktive Verletzung');
-- Der Check-up des Wechseltags haengt jetzt an der neuen Verletzung (T87); Meldungen gehoeren dem Patienten
SELECT t.is((SELECT pain || '/' || last_local_day || '/' || unseen_warning_count FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a1')), '7/' || t.today() || '/2', 'Wohlbefinden: Check-up des Wechseltags an der neuen Verletzung, zwei Meldungen');
-- Patient ohne Check-up wechselt die Verletzung: Zeile mit NULL-Werten und 0 Meldungen
SELECT t.as_user(t.id('phys_a2'));
SELECT public.start_new_injury(t.id('pat_a2'), t.id('inj90_a2'), (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a2') AND closed_on IS NULL), 'Nacken', NULL, t.today());
SELECT t.is((SELECT injury_id::text || '/' || coalesce(pain::text, 'NULL') || '/' || coalesce(last_local_day::text, 'NULL') || '/' || unseen_warning_count FROM public.v_wellbeing_overview WHERE patient_id = t.id('pat_a2')),
            t.id('inj90_a2')::text || '/NULL/NULL/0', 'Wohlbefinden: neue Verletzung ohne Check-up -> NULL-Werte, 0 Meldungen');
-- Praxis B sieht nichts von Praxis A
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.count(format('SELECT 1 FROM public.v_injury_history WHERE patient_id = %L', t.id('pat_a1'))), 0::bigint, 'Praxis B: Historie fremd 0 Zeilen');
SELECT t.is(t.count(format('SELECT 1 FROM public.v_training_days WHERE patient_id = %L', t.id('pat_a1'))), 0::bigint, 'Praxis B: Trainingstage fremd 0 Zeilen');
