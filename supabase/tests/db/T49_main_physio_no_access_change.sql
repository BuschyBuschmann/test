-- DB-T49 main_physio_no_access_change (Plan F2-7, Abschnitt 1; 6.4, N-4; F2-7a): Der Wechsel des
-- Hauptphysios aendert keine Sichtbarkeit und keine Rechte: nach dem Wechsel sehen beide Physios der
-- Praxis weiter alle Patienten der Praxis und koennen Plan und Akte schreiben; Patient und Physio der
-- fremden Praxis sehen und koennen unveraendert.
\set ON_ERROR_STOP 1
\o /dev/null
\ir _plan_base.psql
SELECT t.seed_base();
-- zweiter Plan-Payload mit eigenen IDs (Phasen- und Positions-IDs sind global eindeutig)
SELECT replace(replace(replace(replace(replace(:'base', '{{ph1}}', '{{qh1}}'), '{{ph2}}', '{{qh2}}'), '{{it1}}', '{{qi1}}'), '{{it2}}', '{{qi2}}'), '{{it3}}', '{{qi3}}') AS base2 \gset
-- Vorher: Sicht der Physios, Patient, fremde Praxis
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.count('SELECT id FROM public.patients'), 3::bigint, 'vorher: A1 sieht 3 Patienten der Praxis A');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is(t.count('SELECT id FROM public.patients'), 3::bigint, 'vorher: A2 sieht 3 Patienten der Praxis A');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.count('SELECT id FROM public.patients'), 1::bigint, 'vorher: B1 sieht 1 Patient');
-- Wechsel: Anna A1 -> A2, Ben A2 -> A1, Clara A1 -> A2
SELECT t.as_user(t.id('phys_a1'));
SELECT public.set_main_physio(t.id('pat_a1'), t.id('phys_a2'));
SELECT public.set_main_physio(t.id('pat_a2'), t.id('phys_a1'));
SELECT public.set_main_physio(t.id('pat_a3'), t.id('phys_a2'));
SELECT t.as_admin();
SELECT t.is((SELECT string_agg(first_name || '=' || main_physio_id::text, ',' ORDER BY first_name)
               FROM public.patients WHERE practice_id = t.id('practice_a')),
            'Anna=' || t.id('phys_a2') || ',Ben=' || t.id('phys_a1') || ',Clara=' || t.id('phys_a2'), 'Hauptphysios gewechselt');
-- Nachher: beide Physios sehen weiter alle Patienten und deren Akte, Plan, Warnzeichen
DO $$
DECLARE ph text;
BEGIN
  FOREACH ph IN ARRAY ARRAY['phys_a1', 'phys_a2'] LOOP
    PERFORM t.as_user(t.id(ph));
    PERFORM t.is(t.count('SELECT id FROM public.patients'), 3::bigint, ph || ': sieht weiter 3 Patienten');
    PERFORM t.is(t.count('SELECT id FROM public.plans'), 3::bigint, ph || ': sieht weiter 3 Plaene');
    PERFORM t.is(t.count('SELECT id FROM public.treaters'), 3::bigint, ph || ': sieht weiter alle Behandler der Praxis');
    PERFORM t.is(t.count('SELECT id FROM public.warning_signs'), 4::bigint, ph || ': sieht weiter alle Warnzeichen der Praxis');
    PERFORM t.is(t.count('SELECT patient_id FROM public.v_patient_list'), 3::bigint, ph || ': Patientenliste weiter 3 Zeilen');
  END LOOP;
END $$;
-- Plan schreiben: beide Physios (auch der, der nicht Hauptphysio ist)
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.save_plan('pat_a1', :'base'), 2, 'A1 (nicht mehr Hauptphysio) speichert den Plan von Anna');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is(t.save_plan('pat_a2', :'base2'), 2, 'A2 (nicht Hauptphysio) speichert den Plan von Ben');
SELECT t.is(t.save_plan('pat_a1', :'base'), 3, 'A2 (Hauptphysio) speichert den Plan von Anna');
-- Akte schreiben: beide Physios
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('INSERT INTO public.treaters (id, patient_id, role, name) VALUES (%L, %L, ''Hausarzt'', ''Dr. A1'')', t.id('tr49_a1'), t.id('pat_a1')), 'A1 legt Behandler bei Anna an');
SELECT t.lives(format('INSERT INTO public.appointments (id, patient_id, starts_at, title) VALUES (%L, %L, now(), ''T'')', t.id('apt49_a1'), t.id('pat_a1')), 'A1 legt Termin bei Anna an');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is(t.val(format('WITH u AS (UPDATE public.treaters SET phone = ''1'' WHERE id = %L RETURNING 1) SELECT count(*) FROM u', t.id('tr49_a1'))), '1', 'A2 aendert den Behandler von A1');
SELECT t.lives(format('INSERT INTO public.history_entries (id, patient_id, kind, title) VALUES (%L, %L, ''op'', ''X'')', t.id('he49_a2'), t.id('pat_a2')), 'A2 legt Krankengeschichte bei Ben an');
SELECT t.is(t.val(format('WITH u AS (UPDATE public.appointments SET title = ''x'' WHERE id = %L RETURNING 1) SELECT count(*) FROM u', t.id('apt49_a1'))), '0', 'A2 aendert den Termin von A1 weiterhin nicht (nur eigene)');
-- Patient: sieht nur sich; fremde Praxis unveraendert
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.count('SELECT id FROM public.patients'), 1::bigint, 'Anna sieht weiter nur sich');
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list'), 0::bigint, 'Anna: Patientenliste 0 Zeilen');
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a1')), '42501', 'Anna kann den Hauptphysio nicht aendern');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.count('SELECT id FROM public.patients'), 1::bigint, 'B1 sieht weiter 1 Patient');
SELECT t.is(t.count('SELECT id FROM public.plans WHERE patient_id <> ' || quote_literal(t.id('pat_b1'))), 0::bigint, 'B1 sieht keine Plaene der Praxis A');
SELECT t.throws(format('SELECT public.save_plan(%L, 1, %L::jsonb)', t.id('pat_a1'), t.j(:'base')), '42501', 'B1 speichert weiterhin keinen Plan der Praxis A');
SELECT t.as_admin();
SELECT t.is((SELECT main_physio_id FROM public.patients WHERE id = t.id('pat_b1')), t.id('phys_b1'), 'Hauptphysio der fremden Praxis unveraendert');
SELECT t.is((SELECT count(*) FROM public.patients WHERE practice_id = t.id('practice_a')), 3::bigint, 'Praxis A: weiter 3 Patienten (keine Zuordnung zur Praxis geaendert)');
-- keine neuen Rechte: weiterhin nur main_physio_id veraendert (Statuswerte unveraendert)
SELECT t.is((SELECT string_agg(first_name || ':' || status, ',' ORDER BY first_name) FROM public.patients WHERE practice_id = t.id('practice_a')),
            'Anna:active,Ben:invited,Clara:active', 'Status der Patienten unveraendert');
