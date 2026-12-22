-- DB-T52 question_insert_own_only (Plan 12.2, 6.4, 6.10; F2-6a): ask_physio nur fuer den eigenen,
-- gebundenen, aktiven Patienten; patient_id aus der Sitzung; kein direktes INSERT/UPDATE/DELETE;
-- idempotent; fremde ID -> idempotency_mismatch; Physio liest die Fragen seiner Praxis, Patient die eigenen.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_admin();
DELETE FROM public.patient_questions WHERE patient_id IN (t.id('pat_a1'), t.id('pat_a3'), t.id('pat_b1'));

-- Aufrufer
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('SELECT public.ask_physio(%L, ''Frage'')', gen_random_uuid()), '42501', 'Physio: ask_physio -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.ask_physio(%L, '''')', gen_random_uuid()), '42501', 'Physio mit leerem Text: zuerst 42501', 'not_allowed');
SELECT t.as_admin();
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_unbound52'), true);
SELECT t.as_user(t.id('anon_unbound52'), true);
SELECT t.throws(format('SELECT public.ask_physio(%L, ''Frage'')', gen_random_uuid()), '42501', 'ungebunden: ask_physio -> 42501', 'not_allowed');

-- Patient legt an: patient_id aus der Sitzung, Status offen, injury_id gesetzt
SELECT t.as_user(t.id('anon_a1'), true);
SELECT public.ask_physio(t.id('q52_a'), 'Darf ich schon joggen?');
SELECT t.as_admin();
SELECT t.ok((SELECT patient_id = t.id('pat_a1') AND status = 'open' AND discussed_at IS NULL AND discussed_by IS NULL
                    AND injury_id = (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1')) AND text = 'Darf ich schon joggen?'
               FROM public.patient_questions WHERE id = t.id('q52_a')), 'Frage: patient_id aus Sitzung, offen, injury_id gesetzt');
-- idempotent: gleiche ID, anderer Text -> Erfolg, Zeile unveraendert
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.lives(format('SELECT public.ask_physio(%L, ''ganz anderer Text'')', t.id('q52_a')), 'Wiederholung mit gleicher ID -> Erfolg');
SELECT t.as_admin();
SELECT t.ok((SELECT count(*) = 1 AND bool_and(text = 'Darf ich schon joggen?') FROM public.patient_questions WHERE patient_id = t.id('pat_a1')), 'Wiederholung: keine zweite Zeile, Text unveraendert');
-- fremde ID -> idempotency_mismatch, nichts geaendert
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.throws(format('SELECT public.ask_physio(%L, ''uebernommen?'')', t.id('q52_a')), 'P0001', 'ID eines anderen Patienten -> idempotency_mismatch', 'idempotency_mismatch');
SELECT t.as_admin();
SELECT t.is((SELECT patient_id FROM public.patient_questions WHERE id = t.id('q52_a')), t.id('pat_a1'), 'fremde Zeile unveraendert');
-- direkte Schreibwege fuer Patient und Physio: kein Recht
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('INSERT INTO public.patient_questions (id, patient_id, text) VALUES (%L, %L, ''direkt'')', gen_random_uuid(), t.id('pat_a1')), '42501', 'Patient: direktes INSERT -> 42501');
SELECT t.throws(format('UPDATE public.patient_questions SET status = ''discussed'', discussed_at = now() WHERE id = %L', t.id('q52_a')), '42501', 'Patient: UPDATE -> 42501');
SELECT t.throws(format('DELETE FROM public.patient_questions WHERE id = %L', t.id('q52_a')), '42501', 'Patient: DELETE -> 42501');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('INSERT INTO public.patient_questions (id, patient_id, text) VALUES (%L, %L, ''direkt'')', gen_random_uuid(), t.id('pat_a1')), '42501', 'Physio: direktes INSERT -> 42501');
SELECT t.throws(format('UPDATE public.patient_questions SET status = ''discussed'', discussed_at = now() WHERE id = %L', t.id('q52_a')), '42501', 'Physio: direktes UPDATE -> 42501 (Schreibweg ist mark_question_discussed, DB-T53)');
-- Sicht: Patient nur eigene, Physio der Praxis, nicht die fremde Praxis
SELECT t.as_user(t.id('anon_a3'), true);
SELECT public.ask_physio(t.id('q52_c'), 'Frage von Clara');
SELECT t.is((SELECT count(*) FROM public.patient_questions), 1::bigint, 'Patient sieht nur die eigene Frage');
SELECT t.as_user(t.id('anon_b1'), true);
SELECT public.ask_physio(t.id('q52_b'), 'Frage aus Praxis B');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is((SELECT count(*) FROM public.patient_questions), 2::bigint, 'Physio A2 sieht beide Fragen der Praxis A (Hauptphysio egal)');
SELECT t.is((SELECT count(*) FROM public.patient_questions WHERE patient_id = t.id('pat_b1')), 0::bigint, 'Physio A sieht keine Frage der Praxis B');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is((SELECT count(*) FROM public.patient_questions), 1::bigint, 'Physio B sieht nur seine Frage');
