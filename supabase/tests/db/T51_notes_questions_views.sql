-- DB-T51 notes_questions_views (Plan F2-8 1.6): v_practice_notes (Name der Verletzung und des Autors) und
-- v_patient_questions (Name der Verletzung, Name des Physios bei "besprochen"); Praxistrennung; Patient 0 Zeilen.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_user(t.id('phys_a2'));
INSERT INTO public.practice_notes (id, patient_id, text) VALUES (t.id('n51'), t.id('pat_a1'), 'Notiz von A2');
SELECT public.mark_question_discussed(t.id('q_pat_a1'), true);
SELECT t.is((SELECT author_name FROM public.v_practice_notes WHERE id = t.id('n51')), 'Physio A2', 'Notiz: Name des Autors');
SELECT t.is((SELECT injury_label FROM public.v_practice_notes WHERE id = t.id('n51')), 'Knie'::text, 'Notiz: Name der Verletzung');
SELECT t.is((SELECT text FROM public.v_practice_notes WHERE id = t.id('n51')), 'Notiz von A2', 'Notiz: Text');
SELECT t.is(t.count(format('SELECT 1 FROM public.v_practice_notes WHERE patient_id = %L', t.id('pat_a1'))), 2::bigint, 'zwei Notizen des Patienten');
SELECT t.is((SELECT discussed_by_name FROM public.v_patient_questions WHERE id = t.id('q_pat_a1')), 'Physio A2', 'Frage: Name von "besprochen von"');
SELECT t.is((SELECT status FROM public.v_patient_questions WHERE id = t.id('q_pat_a1')), 'discussed', 'Frage: besprochen');
SELECT t.is((SELECT injury_label FROM public.v_patient_questions WHERE id = t.id('q_pat_a1')), 'Knie'::text, 'Frage: Name der Verletzung');
SELECT t.is((SELECT discussed_by_name FROM public.v_patient_questions WHERE id = t.id('q_pat_a3')), NULL::text, 'offene Frage: kein Name');
-- Physio geloescht -> Name NULL, Frage bleibt
SELECT t.as_admin();
DELETE FROM public.physios WHERE id = t.id('phys_a2');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT discussed_by_name FROM public.v_patient_questions WHERE id = t.id('q_pat_a1')), NULL::text, 'Physio geloescht: Name NULL');
SELECT t.is((SELECT author_name FROM public.v_practice_notes WHERE id = t.id('n51')), NULL::text, 'Physio geloescht: Autorname NULL');
SELECT t.is(t.count('SELECT 1 FROM public.v_patient_questions'), 2::bigint, 'Praxis A: zwei Fragen');
-- Praxis B sieht nichts von Praxis A
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.count('SELECT 1 FROM public.v_patient_questions'), 1::bigint, 'Praxis B: nur die eigene Frage');
SELECT t.is(t.count('SELECT 1 FROM public.v_practice_notes'), 1::bigint, 'Praxis B: nur die eigene Notiz');
-- Patient und anonym
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.count('SELECT 1 FROM public.v_patient_questions'), 0::bigint, 'Patient: v_patient_questions 0 Zeilen');
SELECT t.is(t.count('SELECT 1 FROM public.v_practice_notes'), 0::bigint, 'Patient: v_practice_notes 0 Zeilen');
SELECT t.as_anon();
SELECT t.throws('SELECT 1 FROM public.v_practice_notes', '42501', 'anon: v_practice_notes verweigert');
SELECT t.throws('SELECT 1 FROM public.v_patient_questions', '42501', 'anon: v_patient_questions verweigert');
