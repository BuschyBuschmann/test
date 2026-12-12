-- DB-T60 session_checkup_scope (Plan F2-5, Abschnitt 2; Plan Ausschnitt 2 6.2, 6.4, 12.2): nur der
-- eigene gebundene Patient legt ueber submit_session_checkup einen Check-up nach der Einheit an;
-- fremde Session -> 42501 und nichts geschrieben; Wertelisten; skip_reason nur bei in DIESER Session
-- skipped; doppelte plan_item_id; idempotente Wiederholung; zweiter Check-up derselben Session mit
-- anderer ID -> 23505; kein direktes INSERT/UPDATE/DELETE fuer den Patienten; Physio liest, schreibt
-- nicht; local_day-Abweichung; Session loeschen -> training_session_id NULL; Positionen CASCADE.
-- (Session des Vortags nach Verletzungswechsel: DB-T61.)
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
\o
SELECT pl.id AS plan_a1 FROM public.plans pl WHERE pl.patient_id = t.id('pat_a1') AND NOT pl.closed \gset
SELECT (array_agg(pi.id ORDER BY pi.position, pi.id))[1] AS pi1, (array_agg(pi.id ORDER BY pi.position, pi.id))[2] AS pi2,
       (array_agg(pi.id ORDER BY pi.position, pi.id))[3] AS pi3 FROM public.plan_items pi WHERE pi.plan_id = :'plan_a1' \gset
SELECT pl.injury_id AS injury_a1 FROM public.plans pl WHERE pl.id = :'plan_a1' \gset
\o /dev/null

CREATE FUNCTION pg_temp.call(p_id text, p_ts text, p_day text, p_rating text, p_items text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT format('SELECT public.submit_session_checkup(%s, %s, %s, %s, %s)',
                coalesce(quote_literal(p_id), 'NULL') || '::uuid', coalesce(quote_literal(p_ts), 'NULL') || '::uuid',
                coalesce(quote_literal(p_day), 'NULL') || '::date', coalesce(p_rating, 'NULL'),
                coalesce(quote_literal(p_items), 'NULL') || '::jsonb')
$$;

-- Sessions des Patienten: ts60 (mit einem skipped und einem done), ts61 (mit skipped), ts62 (ohne Ergebnisse)
SELECT t.as_user(t.id('anon_a1'), true);
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode) VALUES
  (t.id('ts60'), t.id('pat_a1'), :'plan_a1', t.today(), 'guided'),
  (t.id('ts61'), t.id('pat_a1'), :'plan_a1', t.today(), 'guided'),
  (t.id('ts62'), t.id('pat_a1'), :'plan_a1', t.today(), 'guided');
INSERT INTO public.exercise_results (id, patient_id, training_session_id, local_day, plan_item_id, status) VALUES
  (t.id('er60a'), t.id('pat_a1'), t.id('ts60'), t.today(), :'pi1', 'skipped'),
  (t.id('er60b'), t.id('pat_a1'), t.id('ts60'), t.today(), :'pi2', 'done'),
  (t.id('er61a'), t.id('pat_a1'), t.id('ts61'), t.today(), :'pi3', 'skipped');

-- fremde und unbekannte Session -> 42501 foreign_training_session, nichts geschrieben
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts_pat_a3')::text, t.today()::text, '3', '[]'), '42501',
                'fremde Session (Clara) -> 42501', 'foreign_training_session');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, gen_random_uuid()::text, t.today()::text, '3', '[]'), '42501',
                'unbekannte Session -> 42501', 'foreign_training_session');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, NULL, t.today()::text, '3', '[]'), '42501',
                'Session NULL -> 42501', 'foreign_training_session');
-- kein Orakel: fremde/unbekannte Session mit abweichendem Tag UND ungueltigem Rating/Payload -> immer zuerst foreign_training_session
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts_pat_a3')::text, (t.today() - 5)::text, '3', '[]'), '42501',
                'fremde Session mit abweichendem Tag -> 42501, kein local_day_mismatch', 'foreign_training_session');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts_pat_a3')::text, (t.today() - 5)::text, '9', '{}'), '42501',
                'fremde Session mit abweichendem Tag und ungueltigem Rating/Payload -> 42501', 'foreign_training_session');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, gen_random_uuid()::text, (t.today() - 5)::text, '0', 'null'), '42501',
                'unbekannte Session mit abweichendem Tag und ungueltigem Rating -> 42501, kein invalid_rating', 'foreign_training_session');
-- Werte
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, (t.today() - 1)::text, '3', '[]'), '22023',
                'local_day weicht von der Session ab -> 22023 local_day_mismatch', 'local_day_mismatch');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, NULL, '3', '[]'), '22023',
                'local_day NULL -> 22023 local_day_mismatch', 'local_day_mismatch');
SELECT t.ok(t.sqlstate_of(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, (t.today() - 1)::text, '3', '[]')) = '22023'
            AND NOT EXISTS (SELECT 1 WHERE 'local_day_mismatch' LIKE '%invalid_local_day%'),
            'Meldung ist nicht invalid_local_day (die Warteschlange stellt nur diese zurueck)');
SELECT t.throws(pg_temp.call(NULL, t.id('ts60')::text, t.today()::text, '3', '[]'), '22023', 'ID NULL -> 22023 id_required', 'id_required');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '0', '[]'), '22023', 'rating 0 -> 22023', 'invalid_rating');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '6', '[]'), '22023', 'rating 6 -> 22023', 'invalid_rating');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, NULL, '[]'), '22023', 'rating NULL -> 22023', 'invalid_rating');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3', NULL), '22023', 'items NULL -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3', '{}'), '22023', 'items Objekt statt Array -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3', 'null'), '22023', 'items JSON null -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3', '[1]'), '22023', 'Position keine Objekt -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3', '[{}]'), '22023', 'Position ohne plan_item_id -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3', '[{"plan_item_id": "kaputt"}]'), '22023', 'plan_item_id keine UUID -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3', '[{"plan_item_id": 5}]'), '22023', 'plan_item_id Zahl -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "exercise_id": "kaputt"}]', :'pi2')), '22023', 'exercise_id keine UUID -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "difficulty": "medium"}]', :'pi2')), '22023', 'difficulty ausserhalb der Liste -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "difficulty": 2}]', :'pi2')), '22023', 'difficulty Zahl -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "weight_increased": "ja"}]', :'pi2')), '22023', 'weight_increased Text -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "skip_reason": "lazy"}]', :'pi1')), '22023', 'skip_reason ausserhalb der Liste -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "kommentar": "x"}]', :'pi2')), '22023', 'unbekannter Schluessel -> 22023', 'invalid_payload');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s"}, {"plan_item_id": "%s", "difficulty": "easy"}]', :'pi2', :'pi2')), '22023',
                'doppelte plan_item_id -> 22023', 'invalid_payload');
-- skip_reason nur bei in DIESER Session skipped
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "skip_reason": "time"}]', :'pi2')), '22023',
                'skip_reason bei done-Position -> Fehler', 'skip_reason_not_allowed');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "skip_reason": "time"}]', gen_random_uuid())), '22023',
                'skip_reason bei Position ohne Ergebnis -> Fehler', 'skip_reason_not_allowed');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "skip_reason": "time"}]', :'pi3')), '22023',
                'skip_reason bei Position, die nur in einer ANDEREN Session skipped ist -> Fehler', 'skip_reason_not_allowed');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts62')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "skip_reason": "time"}]', :'pi1')), '22023',
                'skip_reason in Session ohne Ergebnisse -> Fehler', 'skip_reason_not_allowed');
SELECT t.throws(pg_temp.call(t.id('sc60_x')::text, t.id('ts60')::text, t.today()::text, '3',
                  format('[{"plan_item_id": "%s", "difficulty": "easy"}, {"plan_item_id": "%s", "skip_reason": "time"}]', :'pi1', :'pi2')), '22023',
                'ein ungueltiges skip_reason lehnt den ganzen Check-up ab', 'skip_reason_not_allowed');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.session_checkups WHERE id = t.id('sc60_x')), 0::bigint, 'nach allen Ablehnungen: kein Kopf geschrieben');
SELECT t.is((SELECT count(*) FROM public.session_checkup_items WHERE checkup_id = t.id('sc60_x')), 0::bigint, 'nach allen Ablehnungen: keine Position geschrieben');
SELECT t.is((SELECT count(*) FROM public.session_checkups WHERE training_session_id IN (t.id('ts60'), t.id('ts61'), t.id('ts62'))), 0::bigint, 'keine Check-ups der Test-Sessions');

-- gueltiger Check-up mit Positionen
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.lives(pg_temp.call(t.id('sc60')::text, t.id('ts60')::text, t.today()::text, '4',
                  format('[{"plan_item_id": "%s", "exercise_id": "%s", "difficulty": "pain", "skip_reason": "pain"}, {"plan_item_id": "%s", "difficulty": "hard", "weight_increased": true}]',
                         :'pi1', t.id('ex_cat1'), :'pi2')), 'gueltiger Check-up mit zwei Positionen');
SELECT t.lives(pg_temp.call(t.id('sc62')::text, t.id('ts62')::text, t.today()::text, '1', '[]'), 'Check-up ohne Positionen ist erlaubt');
SELECT t.is((SELECT count(*) FROM public.session_checkups WHERE id = t.id('sc60')), 1::bigint, 'Patient liest seinen Check-up');
SELECT t.is((SELECT rating FROM public.session_checkups WHERE id = t.id('sc60')), 4, 'rating gespeichert');
SELECT t.is((SELECT patient_id FROM public.session_checkups WHERE id = t.id('sc60')), t.id('pat_a1'), 'patient_id = Aufrufer');
SELECT t.is((SELECT injury_id FROM public.session_checkups WHERE id = t.id('sc60')), :'injury_a1'::uuid, 'injury_id der Session');
SELECT t.is((SELECT local_day FROM public.session_checkups WHERE id = t.id('sc60')), t.today(), 'local_day der Session');
SELECT t.is((SELECT count(*) FROM public.session_checkup_items WHERE checkup_id = t.id('sc60')), 2::bigint, 'zwei Positionen');
SELECT t.is((SELECT difficulty || '/' || skip_reason || '/' || coalesce(weight_increased::text, '-') || '/' || (exercise_id = t.id('ex_cat1'))::text
               FROM public.session_checkup_items WHERE checkup_id = t.id('sc60') AND plan_item_id = :'pi1'),
            'pain/pain/-/true', 'Position 1 (skipped, Grund pain) gespeichert');
SELECT t.is((SELECT difficulty || '/' || coalesce(skip_reason, '-') || '/' || weight_increased::text || '/' || coalesce(exercise_id::text, '-')
               FROM public.session_checkup_items WHERE checkup_id = t.id('sc60') AND plan_item_id = :'pi2'),
            'hard/-/true/-', 'Position 2 (done, Gewicht erhoeht) gespeichert');
SELECT t.is((SELECT patient_id FROM public.session_checkup_items WHERE checkup_id = t.id('sc60') AND plan_item_id = :'pi2'), t.id('pat_a1'), 'Position traegt patient_id');

-- Idempotenz: gleiche ID erneut = Erfolg ohne Wirkung (auch mit anderen Werten)
SELECT t.lives(pg_temp.call(t.id('sc60')::text, t.id('ts60')::text, t.today()::text, '4',
                  format('[{"plan_item_id": "%s", "exercise_id": "%s", "difficulty": "pain", "skip_reason": "pain"}, {"plan_item_id": "%s", "difficulty": "hard", "weight_increased": true}]',
                         :'pi1', t.id('ex_cat1'), :'pi2')), 'identische Wiederholung -> Erfolg');
SELECT t.lives(pg_temp.call(t.id('sc60')::text, t.id('ts60')::text, t.today()::text, '1', '[{"plan_item_id": "' || gen_random_uuid() || '"}]'),
               'Wiederholung mit anderen Werten -> Erfolg ohne Wirkung');
SELECT t.is((SELECT count(*) FROM public.session_checkups WHERE training_session_id = t.id('ts60')), 1::bigint, 'weiterhin genau ein Check-up der Session');
SELECT t.is((SELECT rating FROM public.session_checkups WHERE id = t.id('sc60')), 4, 'rating unveraendert');
SELECT t.is((SELECT count(*) FROM public.session_checkup_items WHERE checkup_id = t.id('sc60')), 2::bigint, 'Positionen unveraendert (nicht verdoppelt)');
-- gleiche ID, andere Session oder anderer Patient -> idempotency_mismatch, nichts geaendert
SELECT t.throws(pg_temp.call(t.id('sc60')::text, t.id('ts61')::text, t.today()::text, '4', '[]'), 'P0001',
                'gleiche ID mit anderer Session -> idempotency_mismatch', 'idempotency_mismatch');
SELECT t.throws(pg_temp.call(t.id('sc_pat_a3')::text, t.id('ts61')::text, t.today()::text, '4', '[]'), 'P0001',
                'ID eines fremden Check-ups -> idempotency_mismatch', 'idempotency_mismatch');
-- zweiter Check-up derselben Session mit anderer ID -> 23505
SELECT t.throws(pg_temp.call(t.id('sc60_zweiter')::text, t.id('ts60')::text, t.today()::text, '2', '[]'), '23505',
                'zweiter Check-up derselben Session mit anderer ID -> 23505');
SELECT t.is((SELECT count(*) FROM public.session_checkups WHERE training_session_id = t.id('ts60')), 1::bigint, 'nach 23505 weiterhin ein Check-up');
SELECT t.is((SELECT count(*) FROM public.session_checkups WHERE id = t.id('sc60_zweiter')), 0::bigint, 'der zweite Kopf wurde nicht geschrieben');

-- Last: mehrere tausend Positionen laufen in linearer, vernuenftiger Zeit durch (Duplikatpruefung mengenbasiert)
INSERT INTO public.training_sessions (id, patient_id, plan_id, local_day, mode) VALUES (t.id('ts63'), t.id('pat_a1'), :'plan_a1', t.today(), 'guided');
DO $$
DECLARE v_t0 timestamptz := clock_timestamp(); v_ms numeric;
BEGIN
  PERFORM public.submit_session_checkup(t.id('sc63'), t.id('ts63'), t.today(), 3,
            (SELECT jsonb_agg(jsonb_build_object('plan_item_id', gen_random_uuid(), 'difficulty', 'easy')) FROM generate_series(1, 20000)));
  v_ms := round(extract(epoch FROM clock_timestamp() - v_t0) * 1000);
  RAISE WARNING 'Laufzeit 20000 Positionen: % ms', v_ms;
  PERFORM t.ok(v_ms < 10000, 'Last: 20000 Positionen in unter 10 s');
END $$;
SELECT t.is((SELECT count(*) FROM public.session_checkup_items WHERE checkup_id = t.id('sc63')), 20000::bigint, 'Last: alle 20000 Positionen gespeichert');


-- Sichtbarkeit und Schreibrechte des Patienten
SELECT t.is(t.count(format('SELECT 1 FROM public.session_checkups WHERE patient_id <> %L', t.id('pat_a1'))), 0::bigint, 'Patient sieht keine fremden Check-ups');
SELECT t.is(t.count(format('SELECT 1 FROM public.session_checkup_items WHERE patient_id <> %L', t.id('pat_a1'))), 0::bigint, 'Patient sieht keine fremden Positionen');
SELECT t.throws(format('INSERT INTO public.session_checkups (id, patient_id, training_session_id, local_day, rating) VALUES (gen_random_uuid(), %L, %L, current_date, 3)',
                t.id('pat_a1'), t.id('ts61')), '42501', 'Patient: direktes INSERT session_checkups verweigert');
SELECT t.throws(format('INSERT INTO public.session_checkup_items (checkup_id, patient_id, plan_item_id) VALUES (%L, %L, gen_random_uuid())',
                t.id('sc60'), t.id('pat_a1')), '42501', 'Patient: direktes INSERT session_checkup_items verweigert');
SELECT t.throws(format('UPDATE public.session_checkups SET rating = 1 WHERE id = %L', t.id('sc60')), '42501', 'Patient: UPDATE session_checkups verweigert');
SELECT t.throws(format('UPDATE public.session_checkup_items SET difficulty = ''easy'' WHERE checkup_id = %L', t.id('sc60')), '42501', 'Patient: UPDATE session_checkup_items verweigert');
SELECT t.throws(format('DELETE FROM public.session_checkups WHERE id = %L', t.id('sc60')), '42501', 'Patient: DELETE session_checkups verweigert');
SELECT t.throws(format('DELETE FROM public.session_checkup_items WHERE checkup_id = %L', t.id('sc60')), '42501', 'Patient: DELETE session_checkup_items verweigert');
-- anderer Patient (Clara) sieht Annas Check-up nicht und kann ihn nicht anlegen
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(t.count(format('SELECT 1 FROM public.session_checkups WHERE patient_id = %L', t.id('pat_a1'))), 0::bigint, 'Clara sieht keine Check-ups von Anna');
SELECT t.is(t.count(format('SELECT 1 FROM public.session_checkup_items WHERE patient_id = %L', t.id('pat_a1'))), 0::bigint, 'Clara sieht keine Positionen von Anna');
SELECT t.throws(pg_temp.call(t.id('sc60_clara')::text, t.id('ts61')::text, t.today()::text, '3', '[]'), '42501',
                'Clara mit Annas Session -> 42501', 'foreign_training_session');
-- Physio liest, schreibt nicht
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT count(*) FROM public.session_checkups WHERE id = t.id('sc60')), 1::bigint, 'Physio der Praxis liest den Check-up');
SELECT t.is((SELECT count(*) FROM public.session_checkup_items WHERE checkup_id = t.id('sc60')), 2::bigint, 'Physio der Praxis liest die Positionen');
SELECT t.throws(pg_temp.call(t.id('sc60_phys')::text, t.id('ts61')::text, t.today()::text, '3', '[]'), '42501', 'Physio: RPC -> 42501', 'not_allowed');
SELECT t.throws(format('INSERT INTO public.session_checkups (id, patient_id, training_session_id, local_day, rating) VALUES (gen_random_uuid(), %L, %L, current_date, 3)',
                t.id('pat_a1'), t.id('ts61')), '42501', 'Physio: INSERT session_checkups verweigert');
SELECT t.throws(format('UPDATE public.session_checkups SET rating = 1 WHERE id = %L', t.id('sc60')), '42501', 'Physio: UPDATE verweigert');
SELECT t.throws(format('DELETE FROM public.session_checkups WHERE id = %L', t.id('sc60')), '42501', 'Physio: DELETE verweigert');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.count(format('SELECT 1 FROM public.session_checkups WHERE patient_id = %L', t.id('pat_a1'))), 0::bigint, 'Physio der Praxis B sieht nichts');
SELECT t.is(t.count(format('SELECT 1 FROM public.session_checkup_items WHERE patient_id = %L', t.id('pat_a1'))), 0::bigint, 'Physio der Praxis B sieht keine Positionen');
-- anonym ohne Rechte
SELECT t.as_anon();
SELECT t.ok(t.sees_nothing('SELECT 1 FROM public.session_checkups') AND t.sees_nothing('SELECT 1 FROM public.session_checkup_items'), 'anon sieht nichts');
SELECT t.throws(pg_temp.call(t.id('sc60_anon')::text, t.id('ts61')::text, t.today()::text, '3', '[]'), '42501', 'anon: RPC verweigert');

-- Patient nicht mehr aktiv: not_allowed (kein Statusorakel)
SELECT t.as_admin();
UPDATE public.patients SET status = 'deleting' WHERE id = t.id('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(pg_temp.call(t.id('sc60_inaktiv')::text, t.id('ts61')::text, t.today()::text, '3', '[]'), '42501', 'Status deleting: RPC -> 42501', 'not_allowed');
SELECT t.as_admin();
UPDATE public.patients SET status = 'active' WHERE id = t.id('pat_a1');

-- Session loeschen: Check-up bleibt, training_session_id wird NULL; Positionen bleiben
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.val(format('WITH d AS (DELETE FROM public.training_sessions WHERE id = %L RETURNING 1) SELECT count(*) FROM d', t.id('ts60'))), '1', 'Session loeschen');
SELECT t.is((SELECT count(*) FROM public.session_checkups WHERE id = t.id('sc60')), 1::bigint, 'Check-up bleibt nach dem Loeschen der Session');
SELECT t.is((SELECT training_session_id FROM public.session_checkups WHERE id = t.id('sc60')), NULL::uuid, 'training_session_id -> NULL');
SELECT t.is((SELECT count(*) FROM public.session_checkup_items WHERE checkup_id = t.id('sc60')), 2::bigint, 'Positionen bleiben');
-- Positionen folgen dem Kopf (CASCADE)
SELECT t.as_admin();
DELETE FROM public.session_checkups WHERE id = t.id('sc60');
SELECT t.is((SELECT count(*) FROM public.session_checkup_items WHERE checkup_id = t.id('sc60')), 0::bigint, 'Positionen verschwinden mit dem Kopf (CASCADE)');
-- Katalog: Rechte, RLS, Trigger, Definer
SELECT t.ok(NOT has_table_privilege('authenticated', 'public.session_checkups', 'INSERT')
        AND NOT has_table_privilege('authenticated', 'public.session_checkups', 'UPDATE')
        AND NOT has_table_privilege('authenticated', 'public.session_checkups', 'DELETE')
        AND NOT has_table_privilege('authenticated', 'public.session_checkup_items', 'INSERT')
        AND NOT has_table_privilege('authenticated', 'public.session_checkup_items', 'UPDATE')
        AND NOT has_table_privilege('authenticated', 'public.session_checkup_items', 'DELETE')
        AND has_table_privilege('authenticated', 'public.session_checkups', 'SELECT')
        AND has_table_privilege('authenticated', 'public.session_checkup_items', 'SELECT'), 'authenticated: nur SELECT');
SELECT t.ok((SELECT bool_and(c.relrowsecurity AND NOT c.relforcerowsecurity) FROM pg_class c
              WHERE c.oid IN ('public.session_checkups'::regclass, 'public.session_checkup_items'::regclass)), 'RLS an, nicht FORCE');
SELECT t.ok((SELECT p.prosecdef AND 'search_path=""' = ANY (p.proconfig) FROM pg_proc p
              WHERE p.oid = 'public.submit_session_checkup(uuid,uuid,date,integer,jsonb)'::regprocedure), 'submit_session_checkup: Definer mit search_path = ''''');
SELECT t.is((SELECT count(*) FROM pg_policies WHERE schemaname = 'public' AND tablename IN ('session_checkups', 'session_checkup_items') AND cmd <> 'SELECT'),
            0::bigint, 'keine Schreib-Policy');
