-- DB-T53 mark_question_discussed (Plan F2-8 1.2; Plan 6.10): besprochen setzen und zuruecknehmen; Zeitpunkt und
-- Physio serverseitig; gleicher Zustand erneut = keine Aenderung; fremde, unbekannte und NULL-ID gleich
-- (42501 not_allowed); NULL-Wert -> invalid_value; Patient und anonym verweigert; gilt auch fuer ungebundene
-- und geloeschte Patienten (Frage bleibt dann nach delete_my_data nicht erhalten: wie unbekannt).
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.mark_question_discussed(%L, true)', t.id('q_pat_a1')), 'besprochen setzen');
SELECT t.is((SELECT status || '/' || (discussed_by = t.id('phys_a1')) || '/' || (discussed_at IS NOT NULL) FROM public.patient_questions WHERE id = t.id('q_pat_a1')), 'discussed/true/true', 'Status, Physio und Zeitpunkt gesetzt');
SELECT t.as_admin();
UPDATE public.patient_questions SET discussed_at = '2026-01-01 10:00:00+00' WHERE id = t.id('q_pat_a1');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('SELECT public.mark_question_discussed(%L, true)', t.id('q_pat_a1')), 'erneut besprochen (anderer Physio)');
SELECT t.is((SELECT discussed_at FROM public.patient_questions WHERE id = t.id('q_pat_a1')), '2026-01-01 10:00:00+00'::timestamptz, 'Zeitpunkt unveraendert');
SELECT t.is((SELECT discussed_by FROM public.patient_questions WHERE id = t.id('q_pat_a1')), t.id('phys_a1'), 'Physio unveraendert');
SELECT t.lives(format('SELECT public.mark_question_discussed(%L, false)', t.id('q_pat_a1')), 'zuruecknehmen');
SELECT t.is((SELECT status || '/' || coalesce(discussed_by::text, 'null') || '/' || coalesce(discussed_at::text, 'null') FROM public.patient_questions WHERE id = t.id('q_pat_a1')), 'open/null/null', 'wieder offen, ohne Zeitpunkt und Physio');
SELECT t.lives(format('SELECT public.mark_question_discussed(%L, false)', t.id('q_pat_a1')), 'offen erneut offen: Erfolg');
-- Fehler
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, NULL)', t.id('q_pat_a1')), '22023', 'NULL-Wert -> invalid_value', 'invalid_value');
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, true)', t.id('q_pat_b1')), '42501', 'Frage der fremden Praxis -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, true)', gen_random_uuid()), '42501', 'unbekannte Frage -> 42501 (gleich)', 'not_allowed');
SELECT t.throws('SELECT public.mark_question_discussed(NULL, true)', '42501', 'NULL-ID -> 42501 (gleich)', 'not_allowed');
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, NULL)', t.id('q_pat_b1')), '42501', 'fremde Frage mit NULL-Wert: zuerst 42501', 'not_allowed');
SELECT t.as_admin();
SELECT t.is((SELECT status FROM public.patient_questions WHERE id = t.id('q_pat_b1')), 'open', 'fremde Frage unveraendert');
-- Patient und anonym
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, true)', t.id('q_pat_a1')), '42501', 'Patient -> 42501', 'not_allowed');
SELECT t.as_anon();
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, true)', t.id('q_pat_a1')), '42501', 'anon -> 42501 (kein EXECUTE)');
-- Praxis B kann ihre eigene
SELECT t.as_user(t.id('phys_b1'));
SELECT t.lives(format('SELECT public.mark_question_discussed(%L, true)', t.id('q_pat_b1')), 'Praxis B: eigene Frage');
