-- DB-T61 injury_id_server_side (Plan 12.2, 6.3, MINOR-4, MINOR-D): Client-Wert fuer injury_id wird
-- immer ueberschrieben; training_sessions aus plan_id (fremder Plan -> 42501); Session des alten
-- Tags mit altem plan_id nach Verletzungswechsel -> alte Verletzung; exercise_results = Verletzung
-- ihrer Session; Session eines anderen Patienten -> 42501, nichts geschrieben.
-- (session_checkups ab L4 ueber submit_session_checkup, daily_checkups/patient_questions ab L5; Verletzungswechsel per Admin
-- nachgebildet; der echte Wechsel ueber start_new_injury steht in DB-T62/T87/T90.)
-- practice_notes (L7): injury_id serverseitig, Client-Wert ueberschrieben, aktive bzw. zuletzt gestartete Verletzung.
-- MINOR-G (L5): daily_checkups gehoeren zu der an local_day aktiven Verletzung (am Wechseltag zur NEUEN,
-- vor allen Verletzungen zur fruehesten), patient_questions zur beim Eingang aktiven Verletzung.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
\o
SELECT pl.id AS plan_old, pl.injury_id AS injury_old FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') \gset
SELECT pl.id AS plan_a3, pl.injury_id AS injury_a3 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a3') \gset
\o /dev/null
SELECT t.as_user(t.id('anon_a1'), true);
-- gefaelschte injury_id (von Clara) wird ueberschrieben
INSERT INTO public.training_sessions (id, patient_id, injury_id, plan_id, local_day, mode)
VALUES (t.id('ts_f'), t.id('pat_a1'), :'injury_a3', :'plan_old', t.today(), 'checklist');
INSERT INTO public.exercise_results (id, patient_id, injury_id, training_session_id, local_day, status)
VALUES (t.id('er_f'), t.id('pat_a1'), :'injury_a3', t.id('ts_f'), t.today(), 'done');
SELECT t.is((SELECT injury_id FROM public.training_sessions WHERE id = t.id('ts_f')), :'injury_old'::uuid, 'Session: injury_id aus plan_id, Client-Wert ueberschrieben');
SELECT t.is((SELECT injury_id FROM public.exercise_results WHERE id = t.id('er_f')), :'injury_old'::uuid, 'Ergebnis: injury_id der Session, Client-Wert ueberschrieben');
-- Check-up: injury_id der Session (kein Client-Wert moeglich, kein INSERT-Grant)
SELECT public.submit_session_checkup(t.id('sc_f'), t.id('ts_f'), t.today(), 3, '[]');
SELECT t.is((SELECT injury_id FROM public.session_checkups WHERE id = t.id('sc_f')), :'injury_old'::uuid, 'Check-up: injury_id der Session');
SELECT t.throws(format('INSERT INTO public.session_checkups (id, patient_id, injury_id, training_session_id, local_day, rating) VALUES (gen_random_uuid(), %L, %L, %L, current_date, 3)',
                t.id('pat_a1'), :'injury_a3', t.id('ts_f')), '42501', 'Check-up: direktes INSERT mit gefaelschter injury_id verweigert');
-- fremder Plan
SELECT t.throws(format('INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode) VALUES (gen_random_uuid(), %L, %L, current_date, ''checklist'')',
                t.id('pat_a1'), :'plan_a3'), '42501', 'fremder plan_id -> 42501');
SELECT t.throws(format('INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode) VALUES (gen_random_uuid(), %L, gen_random_uuid(), current_date, ''checklist'')',
                t.id('pat_a1')), '42501', 'unbekannter plan_id -> 42501');
-- Session einer anderen Patientin (MINOR-D)
SELECT t.throws(format('INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, status) VALUES (%L, %L, %L, current_date, ''done'')',
                t.id('er_minor_d'), t.id('pat_a1'), t.id('ts_pat_a3')), '42501', 'exercise_results mit Session einer anderen Patientin -> 42501');
SELECT t.throws(format('SELECT public.submit_session_checkup(%L, %L, %L, 3, ''[]'')', t.id('sc_minor_d'), t.id('ts_pat_a3'), t.today()),
                '42501', 'session_checkups mit Session einer anderen Patientin -> 42501', 'foreign_training_session');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.exercise_results WHERE id = t.id('er_minor_d')), 0::bigint, 'nichts geschrieben');
SELECT t.is((SELECT count(*) FROM public.session_checkups WHERE id = t.id('sc_minor_d')), 0::bigint, 'Check-up: nichts geschrieben');
-- Tages-Check-up und Frage vor dem Wechsel: einzige Verletzung
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc61_before', t.today() + 1);
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc61_before')), :'injury_old'::uuid, 'Tages-Check-up vor dem Wechsel -> Verletzung');
SELECT public.ask_physio(t.id('q61_before'), 'Frage vor dem Wechsel');
SELECT t.is((SELECT injury_id FROM public.patient_questions WHERE id = t.id('q61_before')), :'injury_old'::uuid, 'Frage vor dem Wechsel -> aktive Verletzung');
SELECT t.as_admin();
DELETE FROM public.warning_signs WHERE patient_id = t.id('pat_a1');
DELETE FROM public.daily_checkups WHERE patient_id = t.id('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
-- Verletzungswechsel (Nachbildung start_new_injury); die alte Verletzung laeuft 10 Tage bis zum Wechseltag heute
SELECT t.as_admin();
UPDATE public.injuries SET closed_on = t.today(), started_on = t.today() - 10 WHERE id = :'injury_old';
UPDATE public.plans SET closed = true WHERE id = :'plan_old';
INSERT INTO public.injuries (id, patient_id, label, reference_date, started_on) VALUES (t.id('inj_new'), t.id('pat_a1'), 'Neu', t.today(), t.today());
INSERT INTO public.plans (id, patient_id, injury_id) VALUES (t.id('plan_new'), t.id('pat_a1'), t.id('inj_new'));
-- MINOR-G (Trigger): Tag innerhalb der alten Verletzung, Wechseltag, Tag nach dem Wechsel, Tag vor allen Verletzungen
SELECT t.as_service();
INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES
  (t.id('dc61_in_old'), t.id('pat_a1'), t.today() - 5, 1, 3, 3, 0, 'none', 3),
  (t.id('dc61_switch'), t.id('pat_a1'), t.today(), 1, 3, 3, 0, 'none', 3),
  (t.id('dc61_after'), t.id('pat_a1'), t.today() + 1, 1, 3, 3, 0, 'none', 3),
  (t.id('dc61_before_all'), t.id('pat_a1'), t.today() - 30, 1, 3, 3, 0, 'none', 3);
SELECT t.as_admin();
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc61_in_old')), :'injury_old'::uuid, 'MINOR-G: Tag in der alten Verletzung -> alte Verletzung');
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc61_switch')), t.id('inj_new'), 'MINOR-G: Wechseltag -> NEUE Verletzung (Nutzerentscheid)');
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc61_after')), t.id('inj_new'), 'MINOR-G: Tag nach dem Wechsel -> neue Verletzung');
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc61_before_all')), :'injury_old'::uuid, 'MINOR-G: Tag vor allen Verletzungen -> fruehesten Verletzung');
-- Tag nach dem Wechsel bei offener neuer Verletzung
SELECT t.is(app.injury_for_patient_day(t.id('pat_a1'), t.today() + 5), t.id('inj_new'), 'offene neue Verletzung, spaeterer Tag -> neue Verletzung');
DELETE FROM public.warning_signs WHERE patient_id = t.id('pat_a1');
DELETE FROM public.daily_checkups WHERE patient_id = t.id('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
-- ueber die RPC (Client-Pfad): Wechseltag und Folgetag -> neue Verletzung
SELECT t.cu('dc61_rpc_switch', t.today());
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc61_rpc_switch')), t.id('inj_new'), 'RPC: Check-up am Wechseltag -> neue Verletzung');
SELECT t.cu('dc61_rpc_late', t.today() - 1);
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc61_rpc_late')), :'injury_old'::uuid, 'RPC: verspaeteter Check-up des Vortags (nach dem Wechsel gesendet) -> alte Verletzung');
-- Frage: aktive Verletzung beim Eingang (B-32), nicht nach Tag
SELECT public.ask_physio(t.id('q61_after'), 'Frage nach dem Wechsel');
SELECT t.is((SELECT injury_id FROM public.patient_questions WHERE id = t.id('q61_after')), t.id('inj_new'), 'Frage nach dem Wechsel -> aktive (neue) Verletzung');
SELECT t.is((SELECT injury_id FROM public.patient_questions WHERE id = t.id('q61_before')), :'injury_old'::uuid, 'Frage vor dem Wechsel behaelt die alte Verletzung');
-- Notiz (Physio): aktive Verletzung beim Eingang; gefaelschte injury_id ueberschrieben
SELECT t.as_user(t.id('phys_a1'));
INSERT INTO public.practice_notes (id, patient_id, injury_id, text) VALUES (t.id('n61_after'), t.id('pat_a1'), :'injury_old', 'Notiz nach dem Wechsel');
SELECT t.is((SELECT injury_id FROM public.practice_notes WHERE id = t.id('n61_after')), t.id('inj_new'), 'Notiz nach dem Wechsel -> aktive (neue) Verletzung, Client-Wert ueberschrieben');
SELECT t.is((SELECT injury_id FROM public.practice_notes WHERE id = t.id('note_pat_a1')), :'injury_old'::uuid, 'Notiz vor dem Wechsel behaelt die alte Verletzung');
SELECT t.as_user(t.id('anon_a1'), true);
-- Client-Wert wird nicht angenommen: kein INSERT-Grant, die RPC kennt keinen injury_id-Parameter
SELECT t.throws(format('INSERT INTO public.daily_checkups (id, patient_id, injury_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (gen_random_uuid(), %L, %L, current_date, 3, 3, 3, 0, ''none'', 3)',
                t.id('pat_a1'), :'injury_a3'), '42501', 'Tages-Check-up: direktes INSERT mit gefaelschter injury_id verweigert');
SELECT t.as_user(t.id('anon_a1'), true);
-- offline gespeicherte Session des alten Tags mit altem plan_id, nach dem Wechsel gesendet
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode)
VALUES (t.id('ts_offline'), t.id('pat_a1'), :'plan_old', t.today() - 1, 'guided');
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, status)
VALUES (t.id('er_offline'), t.id('pat_a1'), t.id('ts_offline'), t.today() - 1, 'done');
SELECT t.is((SELECT injury_id FROM public.training_sessions WHERE id = t.id('ts_offline')), :'injury_old'::uuid, 'alte Session nach dem Wechsel -> alte Verletzung');
SELECT t.is((SELECT injury_id FROM public.exercise_results WHERE id = t.id('er_offline')), :'injury_old'::uuid, 'Ergebnis der alten Session -> alte Verletzung');
SELECT public.submit_session_checkup(t.id('sc_offline'), t.id('ts_offline'), t.today() - 1, 4, '[]');
SELECT t.is((SELECT injury_id FROM public.session_checkups WHERE id = t.id('sc_offline')), :'injury_old'::uuid, 'Check-up der alten Session nach dem Wechsel -> alte Verletzung');
INSERT INTO public.training_sessions (id, patient_id, injury_id, plan_id, local_day, mode)
VALUES (t.id('ts_new'), t.id('pat_a1'), :'injury_old', t.id('plan_new'), t.today(), 'guided');
SELECT t.is((SELECT injury_id FROM public.training_sessions WHERE id = t.id('ts_new')), t.id('inj_new'), 'neue Session mit neuem Plan -> neue Verletzung');
SELECT public.submit_session_checkup(t.id('sc_new'), t.id('ts_new'), t.today(), 5, '[]');
SELECT t.is((SELECT injury_id FROM public.session_checkups WHERE id = t.id('sc_new')), t.id('inj_new'), 'Check-up der neuen Session -> neue Verletzung');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM pg_trigger WHERE tgname = 't20_set_injury_id'
              AND tgrelid IN ('public.training_sessions'::regclass, 'public.exercise_results'::regclass,
                              'public.session_checkups'::regclass, 'public.daily_checkups'::regclass,
                              'public.patient_questions'::regclass, 'public.practice_notes'::regclass)), 6::bigint,
            'Trigger t20_set_injury_id an allen Tabellen mit injury_id (L2)');
SELECT t.is((SELECT string_agg(c.relname, ', ') FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid JOIN pg_namespace n ON n.oid = c.relnamespace
              WHERE n.nspname = 'public' AND a.attname = 'injury_id' AND c.relkind = 'r' AND c.relname NOT IN ('plans')
                AND NOT EXISTS (SELECT 1 FROM pg_trigger tg WHERE tg.tgrelid = c.oid AND tg.tgname = 't20_set_injury_id')), NULL,
            'Pflichtliste 6.14: jede Patienten-Tabelle mit injury_id hat den Trigger (plans: per RPC)');
-- Luecke nach close_injury: alle Verletzungen geschlossen, Tag nach dem Ende -> zuletzt gestartete (F3 der Migration 09)
SELECT t.as_admin();
UPDATE public.injuries SET closed_on = t.today() + 1 WHERE id = t.id('inj_new');
SELECT t.is((SELECT count(*) FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL), 0::bigint, 'alle Verletzungen des Patienten geschlossen');
SELECT t.is(app.injury_for_patient_day(t.id('pat_a1'), t.today() + 5), t.id('inj_new'), 'Luecke nach close_injury (Tag nach allen Enden) -> zuletzt gestartete Verletzung');
SELECT t.is(app.injury_for_patient_day(t.id('pat_a1'), t.today() - 20), :'injury_old'::uuid, 'Tag vor allen Verletzungen -> fruehste');
SELECT t.as_service();
INSERT INTO public.daily_checkups (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood) VALUES (t.id('dc61_gap'), t.id('pat_a1'), t.today() + 5, 1, 3, 3, 0, 'none', 3);
SELECT t.as_user(t.id('phys_a1'));
INSERT INTO public.practice_notes (id, patient_id, text) VALUES (t.id('n61_gap'), t.id('pat_a1'), 'Notiz in der Luecke');
SELECT t.as_admin();
SELECT t.is((SELECT injury_id FROM public.practice_notes WHERE id = t.id('n61_gap')), t.id('inj_new'), 'Notiz in der Luecke (alle Verletzungen geschlossen) -> zuletzt gestartete Verletzung');
SELECT t.is((SELECT injury_id FROM public.daily_checkups WHERE id = t.id('dc61_gap')), t.id('inj_new'), 'Check-up in der Luecke nach close_injury -> zuletzt gestartete Verletzung, kein Fehler');
