-- DB-T48 main_physio_same_practice (Plan F2-7, Abschnitt 1; 6.4, N-4; F2-7a): set_main_physio setzt den
-- Hauptphysio auf einen Physio derselben Praxis; Aufrufer vor Datenzugriff geprueft; fremde und
-- unbekannte Patienten-ID sowie fremder und unbekannter Ziel-Physio liefern dieselbe Antwort (kein
-- Orakel); NULL -> invalid_value; idempotent; jeder Patientenstatus.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.is((SELECT main_physio_id FROM public.patients WHERE id = t.id('pat_a1')), t.id('phys_a1'), 'Ausgang: Anna hat Hauptphysio A1 (Anleger)');
-- Physio derselben Praxis (nicht der Hauptphysio) setzt auf sich selbst
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a2')), 'A2 setzt sich als Hauptphysio von Anna');
SELECT t.as_admin();
SELECT t.is((SELECT main_physio_id FROM public.patients WHERE id = t.id('pat_a1')), t.id('phys_a2'), 'Hauptphysio von Anna = A2');
-- idempotent
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a2')), 'gleicher Wert erneut: Erfolg');
SELECT t.as_admin();
SELECT t.is((SELECT main_physio_id FROM public.patients WHERE id = t.id('pat_a1')), t.id('phys_a2'), 'unveraendert A2');
-- zurueck auf A1 durch A1 selbst
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a1')), 'A1 setzt zurueck auf A1');
SELECT t.as_admin();
SELECT t.is((SELECT main_physio_id FROM public.patients WHERE id = t.id('pat_a1')), t.id('phys_a1'), 'Hauptphysio von Anna = A1');
-- die Funktion ist void und aendert nur main_physio_id
SELECT t.is((SELECT prorettype::regtype::text FROM pg_proc WHERE oid = 'public.set_main_physio(uuid,uuid)'::regprocedure), 'void', 'Rueckgabe void');

-- Aufrufer: Physio fremder Praxis, Patient, anonym ungebunden, anon -> 42501 not_allowed
SELECT t.as_user(t.id('phys_b1'));
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a2')), '42501', 'Physio fremder Praxis -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_b1')), '42501', 'Physio fremder Praxis, eigener Ziel-Physio -> not_allowed', 'not_allowed');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a2')), '42501', 'Patient (eigene ID) -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a3'), t.id('phys_a2')), '42501', 'Patient (fremde ID) -> not_allowed', 'not_allowed');
SELECT t.as_admin();
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_free'), true);
SELECT t.as_user(t.id('anon_free'), true);
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a2')), '42501', 'ungebundene anonyme Sitzung -> not_allowed', 'not_allowed');
SELECT t.as_anon();
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a2')), '42501', 'anon -> 42501 (kein EXECUTE)');
SELECT t.as_admin();
SELECT t.is((SELECT main_physio_id FROM public.patients WHERE id = t.id('pat_a1')), t.id('phys_a1'), 'nach allen Fehlversuchen unveraendert');

-- kein Orakel: fremder Patient, unbekannter Patient und NULL liefern dieselbe Antwort
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_b1'), t.id('phys_a2')), '42501', 'fremder Patient -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', gen_random_uuid(), t.id('phys_a2')), '42501', 'unbekannte Patienten-ID -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.set_main_physio(NULL, %L)', t.id('phys_a2')), '42501', 'Patienten-ID NULL -> not_allowed', 'not_allowed');
-- Aufrufer vor Wert: fremder Patient mit NULL-Ziel -> 42501, nicht 22023
SELECT t.throws(format('SELECT public.set_main_physio(%L, NULL)', t.id('pat_b1')), '42501', 'fremder Patient mit NULL-Ziel: zuerst not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.set_main_physio(%L, NULL)', gen_random_uuid()), '42501', 'unbekannter Patient mit NULL-Ziel: zuerst not_allowed', 'not_allowed');
-- Ziel: Physio fremder Praxis, unbekannte ID -> dieselbe Antwort
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_b1')), '42501', 'Ziel in fremder Praxis -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), gen_random_uuid()), '42501', 'unbekannte Ziel-ID -> not_allowed', 'not_allowed');
-- ein Patient oder anderes Auth-Konto ist kein Physio-Ziel
SELECT t.throws(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('anon_a1')), '42501', 'Ziel = Auth-Konto eines Patienten -> not_allowed', 'not_allowed');
-- NULL: ein Hauptphysio wird nie entfernt
SELECT t.throws(format('SELECT public.set_main_physio(%L, NULL)', t.id('pat_a1')), '22023', 'Ziel NULL -> invalid_value', 'invalid_value');
SELECT t.as_admin();
SELECT t.is((SELECT main_physio_id FROM public.patients WHERE id = t.id('pat_a1')), t.id('phys_a1'), 'Ausgang nach Fehlern unveraendert');
SELECT t.is((SELECT main_physio_id FROM public.patients WHERE id = t.id('pat_b1')), t.id('phys_b1'), 'fremder Patient unveraendert');

-- jeder Patientenstatus: invited (pat_a2), active (pat_a1), deleting, access_deleted (pat_a3)
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(public.delete_my_data(), 'ok', 'Clara loescht ihre Daten (access_deleted)');
SELECT t.as_admin();
UPDATE public.patients SET status = 'deleting' WHERE id = t.id('pat_a1');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a2'), t.id('phys_a1')), 'invited: setzen');
SELECT t.lives(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a3'), t.id('phys_a2')), 'access_deleted: setzen');
SELECT t.lives(format('SELECT public.set_main_physio(%L, %L)', t.id('pat_a1'), t.id('phys_a2')), 'deleting: setzen');
SELECT t.as_admin();
SELECT t.is((SELECT string_agg(status || ':' || (SELECT display_name FROM public.physios WHERE id = main_physio_id), ',' ORDER BY first_name)
               FROM public.patients WHERE practice_id = t.id('practice_a')),
            'deleting:Physio A2,invited:Physio A1,access_deleted:Physio A2', 'Hauptphysios je Status gesetzt, Status unveraendert');

-- Nur main_physio_id und nichts sonst: Einladungen, Plaene unveraendert (kein Schreiben in andere Tabellen)
SELECT t.is((SELECT count(*) FROM public.invitations WHERE patient_id = t.id('pat_a2') AND revoked_at IS NULL AND redeemed_at IS NULL), 1::bigint, 'offene Einladung von Ben unveraendert');
