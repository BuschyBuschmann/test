-- DB-T37 rpc_execute_grants (Plan 12.2, 6.4): jede RPC: kein EXECUTE fuer PUBLIC/anon, EXECUTE fuer
-- authenticated; Aufruferpruefung als erste Anweisung (je RPC ein Fall "falsche Rolle").
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT p.oid, p.oid::regprocedure::text AS sig FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE n.nspname = 'public' AND p.prokind = 'f' ORDER BY 2 LOOP
    PERFORM t.ok(NOT has_function_privilege('anon', r.oid, 'EXECUTE'), r.sig || ': kein EXECUTE fuer anon');
    PERFORM t.ok(NOT EXISTS (SELECT 1 FROM pg_proc p, aclexplode(coalesce(p.proacl, acldefault('f'::"char", p.proowner))) a
                              WHERE p.oid = r.oid AND a.grantee = 0), r.sig || ': kein EXECUTE fuer PUBLIC');
    PERFORM t.ok(has_function_privilege('authenticated', r.oid, 'EXECUTE'), r.sig || ': EXECUTE fuer authenticated');
    PERFORM t.ok((SELECT prosecdef FROM pg_proc WHERE oid = r.oid), r.sig || ': SECURITY DEFINER');
  END LOOP;
END $$;
-- falsche Rolle: Patient ruft Physio-RPCs
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT * FROM public.create_patient(%L, ''X'', ''Knie'', NULL, %L)', gen_random_uuid(), t.today()), '42501', 'Patient: create_patient -> 42501');
SELECT t.throws(format('SELECT * FROM public.regenerate_invitation(%L)', t.id('pat_a1')), '42501', 'Patient: regenerate_invitation (eigene ID) -> 42501');
SELECT t.throws(format('SELECT public.save_plan(%L, 1, ''{"phases":[],"items":[]}'')', t.id('pat_a1')), '42501', 'Patient: save_plan -> 42501');
SELECT t.throws(format('SELECT public.set_current_phase(%L, %L)', t.id('pat_a1'), gen_random_uuid()), '42501', 'Patient: set_current_phase -> 42501');
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a1')), '42501', 'Patient: set_main_physio (eigene ID) -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, true)', t.id('q_pat_a1')), '42501', 'Patient: mark_question_discussed (eigene Frage) -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.mark_warnings_seen(%L, ARRAY[]::uuid[])', t.id('pat_a1')), '42501', 'Patient: mark_warnings_seen (eigene ID) -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, NULL, ''X'', NULL, %L)', t.id('pat_a1'), gen_random_uuid(), t.today()), '42501', 'Patient: start_new_injury (eigene ID) -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.assign_exercise(%L, ''[]'')', t.id('ex_cat1')), '42501', 'Patient: assign_exercise -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.assign_exercise(%L, NULL)', t.id('ex_a1')), '42501', 'Patient mit ungueltigem Payload: assign_exercise zuerst 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, gen_random_uuid())', t.id('img_a1')), '42501', 'Patient: replace_exercise_image -> 42501', 'not_allowed');
SELECT t.throws('SELECT public.replace_exercise_image(NULL, NULL)', '42501', 'Patient mit NULL: replace_exercise_image zuerst 42501', 'not_allowed');
SELECT t.is(public.redeem_invitation('ABCDE-FGHJK'), 'not_allowed', 'Patient (gebunden): redeem_invitation -> not_allowed');
-- falsche Rolle: Physio ruft Patienten-RPCs
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws('SELECT public.accept_consent(''physio_sharing'', ''physio_sharing-2'')', '42501', 'Physio: accept_consent -> 42501');
SELECT t.throws('SELECT public.delete_my_data()', '42501', 'Physio: delete_my_data -> 42501');
SELECT t.throws(format('SELECT public.submit_session_checkup(%L, %L, %L, 3, ''[]'')', gen_random_uuid(), t.id('ts_pat_a1'), t.today()), '42501', 'Physio: submit_session_checkup -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, ''none'', 3)', gen_random_uuid(), t.today()), '42501', 'Physio: submit_daily_checkup -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.ask_physio(%L, ''Frage'')', gen_random_uuid()), '42501', 'Physio: ask_physio -> 42501', 'not_allowed');
SELECT t.throws('SELECT public.set_manny_look(''ohne'')', '42501', 'Physio: set_manny_look -> 42501');
SELECT t.throws('SELECT public.get_my_manny_look()', '42501', 'Physio: get_my_manny_look -> 42501');
SELECT t.is(public.redeem_invitation('ABCDE-FGHJK'), 'not_allowed', 'Physio: redeem_invitation -> not_allowed');
-- Aufruferpruefung vor Eingabepruefung: falsche Rolle mit ungueltigen Werten -> 42501, nicht 22023
SELECT t.throws('SELECT public.set_manny_look(''pink'')', '42501', 'Physio mit ungueltigem Wert: zuerst 42501');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT * FROM public.create_patient(%L, '''', NULL, NULL, NULL)', gen_random_uuid()), '42501', 'Patient mit ungueltigen Werten: create_patient zuerst 42501');
SELECT t.throws(format('SELECT public.set_main_physio(%L, NULL)', t.id('pat_a1')), '42501', 'Patient mit ungueltigem Wert (NULL): set_main_physio zuerst 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, NULL)', t.id('q_pat_a1')), '42501', 'Patient mit NULL: mark_question_discussed zuerst 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.mark_warnings_seen(%L, NULL)', t.id('pat_a1')), '42501', 'Patient mit NULL: mark_warnings_seen zuerst 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.start_new_injury(%L, NULL, NULL, '''', NULL, NULL)', t.id('pat_a1')), '42501', 'Patient mit leeren Werten: start_new_injury zuerst 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.assign_exercise(%L, ''[]'')', t.id('ex_a1')), '42501', 'Patient: assign_exercise zuerst 42501, nicht invalid_payload', 'not_allowed');
SELECT t.throws(format('SELECT public.save_plan(%L, 1, NULL)', t.id('pat_a1')), '42501', 'Patient mit ungueltigem Payload: save_plan zuerst 42501');
SELECT t.throws(format('SELECT public.submit_session_checkup(%L, %L, %L, 9, NULL)', gen_random_uuid(), t.id('ts_pat_a3'), t.today()), '42501', 'Patient, fremde Session, ungueltige Werte: submit_session_checkup zuerst 42501', 'foreign_training_session');
SELECT t.throws(format('SELECT public.submit_session_checkup(%L, %L, %L, 0, ''{}'')', gen_random_uuid(), t.id('ts_pat_a3'), t.today() - 5), '42501', 'Patient, fremde Session, abweichender Tag und ungueltige Werte: zuerst foreign_training_session (kein Orakel)', 'foreign_training_session');
SELECT t.throws(format('SELECT public.submit_session_checkup(%L, %L, %L, 0, ''{}'')', gen_random_uuid(), gen_random_uuid(), t.today() - 5), '42501', 'Patient, unbekannte Session, abweichender Tag und ungueltige Werte: zuerst foreign_training_session', 'foreign_training_session');
-- Patient (gebunden): Werte werden vor Tag und Datenzugriff geprueft
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 99, 0, 0, 9, ''x'', 0)', t.id('dc_pat_a3'), t.today() - 90), '22023', 'Patient: ungueltige Werte -> 22023 invalid_value (eigener Datenbereich)', 'invalid_value');
SELECT t.as_anon();
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a1')), '42501', 'anon: set_main_physio -> 42501 (kein EXECUTE)');
SELECT t.throws(format('SELECT public.mark_question_discussed(%L, true)', t.id('q_pat_a1')), '42501', 'anon: mark_question_discussed -> 42501 (kein EXECUTE)');
SELECT t.throws(format('SELECT public.mark_warnings_seen(%L, ARRAY[]::uuid[])', t.id('pat_a1')), '42501', 'anon: mark_warnings_seen -> 42501 (kein EXECUTE)');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, NULL, ''X'', NULL, %L)', t.id('pat_a1'), gen_random_uuid(), t.today()), '42501', 'anon: start_new_injury -> 42501 (kein EXECUTE)');
SELECT t.throws(format('SELECT public.assign_exercise(%L, ''[]'')', t.id('ex_a1')), '42501', 'anon: assign_exercise -> 42501 (kein EXECUTE)');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, gen_random_uuid())', t.id('img_a1')), '42501', 'anon: replace_exercise_image -> 42501 (kein EXECUTE)');
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, ''none'', 3)', gen_random_uuid(), t.today()), '42501', 'anon: submit_daily_checkup -> 42501 (kein EXECUTE)');
SELECT t.throws(format('SELECT public.ask_physio(%L, ''Frage'')', gen_random_uuid()), '42501', 'anon: ask_physio -> 42501 (kein EXECUTE)');
SELECT t.throws(format('SELECT public.submit_session_checkup(%L, %L, %L, 3, ''[]'')', gen_random_uuid(), t.id('ts_pat_a1'), t.today()), '42501', 'anon: submit_session_checkup -> 42501 (kein EXECUTE)');
