-- DB-T41 submit_daily_checkup_scope (Plan 12.2, 6.4, 6.9; F2-6a): nur der gebundene, aktive Patient;
-- patient_id aus der Sitzung; Rueckgabe nur warning_raised (boolean); Wiederholung derselben ID
-- idempotent mit gleicher Antwort, auch nachdem ein verspaeteter Vortag ein pain_rise fuer diesen Tag
-- erzeugt hat (NEU-7, trigger_checkup_id); fremde ID -> idempotency_mismatch; kein Orakel fuer
-- ungebundene Aufrufer.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.prep_checkups('pat_a1');
SELECT t.prep_checkups('pat_a3');

-- Aufrufer: Physio und ungebundene Sitzung -> not_allowed, vor Werten, Tag und Datenzugriff
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, ''none'', 3)', gen_random_uuid(), t.d(1)), '42501', 'Physio -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 99, 0, 0, 9, ''x'', 0)', gen_random_uuid(), t.today() + 30), '42501',
                'Physio mit ungueltigen Werten und Tag -> zuerst 42501', 'not_allowed');
SELECT t.as_admin();
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_unbound41'), true);
SELECT t.as_user(t.id('anon_unbound41'), true);
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, ''none'', 3)', t.id('dc_pat_a3'), t.d(1)), '42501',
                'ungebunden: fremde ID -> not_allowed (kein idempotency_mismatch)', 'not_allowed');
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, ''none'', 3)', gen_random_uuid(), t.today() + 30), '42501',
                'ungebunden: ungueltiger Tag -> not_allowed (kein invalid_local_day)', 'not_allowed');

-- Patient: Eintrag, patient_id aus der Sitzung, Werte gespeichert, Rueckgabe boolean
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.cu('dc41_a', t.d(1), 5, 4, 1), false, 'Schmerz 5 / Schwellung 1: warning_raised = false');
SELECT t.is(pg_typeof(public.submit_daily_checkup(t.id('dc41_a'), t.d(1), 5, 3, 3, 1, 'none', 4))::text, 'boolean', 'Rueckgabetyp boolean');
SELECT t.as_admin();
SELECT t.is((SELECT patient_id FROM public.daily_checkups WHERE id = t.id('dc41_a')), t.id('pat_a1'), 'patient_id aus der Sitzung');
SELECT t.ok((SELECT pain = 5 AND wellbeing = 3 AND motivation = 3 AND swelling = 1 AND limitations = 'none' AND mood = 4
                    AND local_day = t.d(1) AND injury_id IS NOT NULL AND reported_at IS NOT NULL
               FROM public.daily_checkups WHERE id = t.id('dc41_a')), 'Werte gespeichert, injury_id und reported_at gesetzt');
-- Wiederholung derselben ID mit anderen Werten: Erfolg, gleiche Antwort, Zeile unveraendert
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(public.submit_daily_checkup(t.id('dc41_a'), t.d(1), 9, 1, 1, 3, 'severe', 1), false, 'Wiederholung (andere Werte) -> gleiche Antwort false');
SELECT t.as_admin();
SELECT t.ok((SELECT count(*) = 1 AND bool_and(pain = 5 AND mood = 4) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1')), 'Wiederholung aendert nichts, keine zweite Zeile');
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 0::bigint, 'Wiederholung erzeugt keine Warnzeichen');

-- gleiche ID mit anderem Tag oder anderem Patienten -> idempotency_mismatch (P0001), nichts geaendert
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, ''none'', 3)', t.id('dc41_a'), t.d(2)), 'P0001', 'gleiche ID, anderer Tag -> idempotency_mismatch', 'idempotency_mismatch');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.throws(format('SELECT public.submit_daily_checkup(%L, %L, 3, 3, 3, 0, ''none'', 3)', t.id('dc41_a'), t.d(1)), 'P0001', 'ID eines anderen Patienten -> idempotency_mismatch', 'idempotency_mismatch');
SELECT t.as_admin();
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a3')), 0::bigint, 'nichts fuer den anderen Patienten geschrieben');
SELECT t.is((SELECT patient_id FROM public.daily_checkups WHERE id = t.id('dc41_a')), t.id('pat_a1'), 'fremde Zeile unveraendert');

-- NEU-7: Tag 11 zuerst (Schmerz 5, kein Zeichen), dann kommt der verspaetete Vortag 10 (Schmerz 1):
-- pain_rise fuer Tag 11 traegt die ID von Tag 10; die Wiederholung von Tag 11 antwortet unveraendert false
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.cu('dc41_d11', t.d(11), 5), false, 'Tag 11 (Schmerz 5): false');
SELECT t.is(t.cu('dc41_d10', t.d(10), 1), false, 'verspaeteter Vortag 10 (Schmerz 1): erzeugt pain_rise fuer Tag 11, trigger_checkup_id = Check-up 10, aber Zeichen gehoert zu Tag 11 -> false');
SELECT t.is(public.submit_daily_checkup(t.id('dc41_d11'), t.d(11), 5, 3, 3, 0, 'none', 3), false, 'Wiederholung Tag 11 nach dem nachtraeglichen pain_rise: weiterhin false (NEU-7)');
SELECT t.is(public.submit_daily_checkup(t.id('dc41_d10'), t.d(10), 1, 3, 3, 0, 'none', 3), false, 'Wiederholung Tag 10: weiterhin false (gleiche Antwort)');
SELECT t.is(t.cu('dc41_d9', t.d(9), 8), true, 'verspaeteter Check-up mit eigenem Schmerz 8 (pain_high fuer den eigenen Tag) -> true');
SELECT t.is(public.submit_daily_checkup(t.id('dc41_d9'), t.d(9), 8, 3, 3, 0, 'none', 3), true, 'Wiederholung des verspaeteten Check-ups mit eigenem Zeichen: weiterhin true');
SELECT t.as_admin();
SELECT t.is((SELECT trigger_checkup_id FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_rise'), t.id('dc41_d10'), 'pain_rise traegt die ID des verspaeteten Vortags');
SELECT t.is((SELECT daily_checkup_id FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_rise'), t.id('dc41_d11'), 'pain_rise bezieht sich auf den Check-up des Folgetags');

-- warning_raised nur fuer die eigene trigger_checkup_id: Zeichen eines anderen Check-ups zaehlen nicht
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(t.cu('dc41_c', t.d(3), 1), false, 'anderer Patient: kein Zeichen -> false');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.cu('dc41_e', t.d(20), 8), true, 'Schmerz 8 -> true');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(public.submit_daily_checkup(t.id('dc41_c'), t.d(3), 1, 3, 3, 0, 'none', 3), false, 'Antwort haengt nur an der eigenen Check-up-ID');
-- der Patient sieht nur eigene Check-ups (und keine Warnzeichen)
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id <> t.id('pat_a3')), 0::bigint, 'Patient sieht keine fremden Check-ups');
SELECT t.is((SELECT count(*) FROM public.daily_checkups), 1::bigint, 'Patient sieht seinen Check-up');
