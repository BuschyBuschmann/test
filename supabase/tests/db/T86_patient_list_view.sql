-- DB-T86 patient_list_view (Plan F2-7, Abschnitt 1; 6.9, N-4, N-16, O-30; F2-7a): Sicht
-- v_patient_list: eine Zeile je Patient der eigenen Praxis; Verletzung, Phase, letzter Termin,
-- Einladung, Warnzeichen-Zaehlung gleich 6.9 (Stimmung eines Eingangs = eine Meldung, seen_at
-- blendet aus); fehlerfrei ohne aktive Verletzung und mit mehreren Verletzungen; Praxis-Isolation;
-- Patient, anonym und ungebunden sehen nichts.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();

-- Spaltenvertrag fuer die App (F2-7b2)
SELECT t.is((SELECT string_agg(a.attname, ',' ORDER BY a.attnum) FROM pg_attribute a
              WHERE a.attrelid = 'public.v_patient_list'::regclass AND a.attnum > 0 AND NOT a.attisdropped),
            'patient_id,practice_id,first_name,last_name,status,main_physio_id,bound_at,created_at,injury_id,injury_label,injury_started_on,phase_title,phase_position,phase_count,last_appointment_at,invitation_expires_at,unseen_warning_count,unseen_warning_reasons',
            'Spalten der Sicht');

-- Praxis-Isolation, eine Zeile je Patient
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list'), 3::bigint, 'Physio A1: 3 Zeilen (Praxis A)');
SELECT t.is((SELECT count(DISTINCT patient_id) FROM public.v_patient_list), 3::bigint, 'eine Zeile je Patient');
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list WHERE patient_id = ' || quote_literal(t.id('pat_b1'))), 0::bigint, 'Physio A1: Patient der Praxis B nicht sichtbar');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list'), 3::bigint, 'Physio A2 (nicht Hauptphysio): 3 Zeilen');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list'), 1::bigint, 'Physio B1: 1 Zeile');
SELECT t.is((SELECT patient_id FROM public.v_patient_list), t.id('pat_b1'), 'Physio B1: Dora');

-- Patient, anonym ungebunden, anon: nichts
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list'), 0::bigint, 'Patient: 0 Zeilen');
SELECT t.as_admin();
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_free'), true);
SELECT t.as_user(t.id('anon_free'), true);
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list'), 0::bigint, 'ungebunden anonym: 0 Zeilen');
SELECT t.as_anon();
SELECT t.ok(t.sees_nothing('SELECT patient_id FROM public.v_patient_list'), 'anon: verweigert oder 0 Zeilen');
SELECT t.throws('SELECT patient_id FROM public.v_patient_list', '42501', 'anon: permission denied');

-- Grunddaten der Zeilen (Anna: Vorlage mit zwei Phasen, eingeloest; Ben: eingeladen)
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT injury_label FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 'Knie', 'Anna: Verletzung');
SELECT t.is((SELECT phase_title FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 'Phase 1', 'Anna: aktuelle Phase');
SELECT t.is((SELECT phase_position FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 0, 'Anna: phase_position 0-basiert');
SELECT t.is((SELECT phase_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 2::bigint, 'Anna: 2 Phasen');
SELECT t.is((SELECT main_physio_id FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), t.id('phys_a1'), 'Anna: Hauptphysio');
SELECT t.is((SELECT status FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 'active', 'Anna: Status');
SELECT t.is((SELECT invitation_expires_at FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), NULL::timestamptz, 'Anna: eingeloest, keine offene Einladung');
SELECT t.is((SELECT last_appointment_at FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), NULL::timestamptz, 'Anna: nur zukuenftige Termine, kein letzter Termin');
SELECT t.is((SELECT status FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')), 'invited', 'Ben: eingeladen');
SELECT t.is((SELECT injury_label FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')), 'Schulter', 'Ben: Verletzung');

-- Einladung: offen / abgelaufen (Anzeige, bewertet die App) / widerrufen
SELECT t.as_admin();
SELECT t.is((SELECT expires_at FROM public.invitations WHERE patient_id = t.id('pat_a2') AND redeemed_at IS NULL AND revoked_at IS NULL) IS NOT NULL, true, 'Ausgang: Ben hat eine offene Einladung');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT invitation_expires_at FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')),
            (SELECT expires_at FROM public.invitations WHERE patient_id = t.id('pat_a2') AND redeemed_at IS NULL AND revoked_at IS NULL),
            'Ben: offene Einladung zeigt expires_at');
SELECT t.set_clock(now() + interval '30 days');
SELECT t.is((SELECT invitation_expires_at < app.patient_list_now() FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')), true, 'Ben: abgelaufene Einladung zeigt weiter expires_at (in der Vergangenheit)');
SELECT t.reset_clock();
-- neuer Code: alter widerrufen, neuer offen -> genau ein Wert, der neue
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT count(*) FROM public.regenerate_invitation(t.id('pat_a2'))), 1::bigint, 'Ben: neuer Code erzeugt');
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list WHERE patient_id = ' || quote_literal(t.id('pat_a2'))), 1::bigint, 'Ben: weiter genau eine Zeile (widerrufene Einladung vervielfacht nicht)');
SELECT t.is((SELECT invitation_expires_at FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')),
            (SELECT expires_at FROM public.invitations WHERE patient_id = t.id('pat_a2') AND redeemed_at IS NULL AND revoked_at IS NULL),
            'Ben: nur die neue offene Einladung zaehlt');
SELECT t.as_admin();
UPDATE public.invitations SET revoked_at = now() WHERE patient_id = t.id('pat_a2') AND revoked_at IS NULL;
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT invitation_expires_at FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')), NULL::timestamptz, 'Ben: alle Einladungen widerrufen -> NULL');
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list WHERE patient_id = ' || quote_literal(t.id('pat_a2'))), 1::bigint, 'Ben: weiter eine Zeile');

-- Letzter Termin: nur vergangene Termine des Physios (O-30); Patiententermin und Zukunft zaehlen nicht
SELECT t.as_user(t.id('phys_a1'));
INSERT INTO public.appointments (id, patient_id, starts_at, title) VALUES
  (t.id('apt86_old'), t.id('pat_a1'), now() - interval '10 days', 'alt'),
  (t.id('apt86_last'), t.id('pat_a1'), now() - interval '3 days', 'letzter'),
  (t.id('apt86_future'), t.id('pat_a1'), now() + interval '1 day', 'zukuenftig');
SELECT t.as_user(t.id('anon_a1'), true);
INSERT INTO public.appointments (id, patient_id, starts_at, title)
VALUES (t.id('apt86_pat'), t.id('pat_a1'), now() - interval '1 day', 'Patiententermin');
SELECT t.as_admin();
SELECT t.is((SELECT created_by_role FROM public.appointments WHERE id = t.id('apt86_pat')), 'patient', 'Ausgang: Patiententermin hat Rolle patient');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is((SELECT last_appointment_at FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')),
            (SELECT starts_at FROM public.appointments WHERE id = t.id('apt86_last')),
            'Anna: letzter vergangener Physio-Termin (Patiententermin und Zukunft zaehlen nicht)');
SELECT t.is((SELECT last_appointment_at FROM public.v_patient_list WHERE patient_id = t.id('pat_a3')), NULL::timestamptz, 'Clara: nur zukuenftiger Termin -> NULL');
-- Uhr: eine Woche zurueck -> der Termin vor 3 Tagen liegt in der Zukunft, der vor 10 Tagen ist der letzte
SELECT t.set_clock(now() - interval '5 days');
SELECT t.is((SELECT last_appointment_at FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')),
            (SELECT starts_at FROM public.appointments WHERE id = t.id('apt86_old')),
            'Test-Uhr 5 Tage zurueck: letzter Termin = der aeltere');
SELECT t.reset_clock();

-- Warnzeichen: Seed (Schmerz 7, Schwellung 3) = zwei Meldungen, Gruende sortiert
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 2::bigint, 'Anna (Seed): 2 Meldungen');
SELECT t.is((SELECT unseen_warning_reasons FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), ARRAY['pain_high', 'swelling_severe'], 'Anna (Seed): Gruende sortiert');
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')), 0::bigint, 'Ben: keine Meldung (0, nicht NULL)');
SELECT t.is((SELECT unseen_warning_reasons FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')), ARRAY[]::text[], 'Ben: Gruende leer (nicht NULL)');
-- Stimmung: drei Zeichen eines Eingangs = eine Meldung (6.9, N-16)
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc86_' || d, t.d(d), 2, 2) FROM unnest(ARRAY[1,2,3,4,6,7]) d;
SELECT t.cu('dc86_5', t.d(5), 2, 2);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7', 'Ausgang: drei Stimmungs-Zeichen');
SELECT t.is((SELECT count(DISTINCT trigger_checkup_id) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 1::bigint, 'Ausgang: ein Eingang');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 1::bigint, 'drei Stimmungs-Zeichen eines Eingangs = 1 Meldung');
SELECT t.is((SELECT unseen_warning_reasons FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), ARRAY['mood_low_streak'], 'Grund: mood_low_streak (einmal)');
-- Schmerz 8 am Tag 8 (Vortag 2): pain_high und pain_rise je eine Meldung -> 3
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc86_8', t.d(8), 8, 3);
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 3::bigint, 'Schmerz-Meldungen zaehlen je Zeichen: 1 Stimmung + pain_high + pain_rise');
SELECT t.is((SELECT unseen_warning_reasons FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), ARRAY['mood_low_streak', 'pain_high', 'pain_rise'], 'Gruende sortiert und verschieden');
-- gleiche Zaehlung wie 6.9 aus den Rohdaten
SELECT t.as_admin();
SELECT t.is((SELECT count(DISTINCT CASE WHEN reason_code = 'mood_low_streak' THEN trigger_checkup_id::text ELSE id::text END)
               FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND seen_at IS NULL), 3::bigint, 'Rohdaten-Gegenprobe: 3 Meldungen');
-- seen_at blendet aus
UPDATE public.warning_signs SET seen_at = now() WHERE patient_id = t.id('pat_a1') AND reason_code = 'pain_high';
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 2::bigint, 'pain_high gesehen: 2 Meldungen');
SELECT t.is((SELECT unseen_warning_reasons FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), ARRAY['mood_low_streak', 'pain_rise'], 'pain_high gesehen: Grund fehlt');
SELECT t.as_admin();
UPDATE public.warning_signs SET seen_at = now() WHERE patient_id = t.id('pat_a1') AND reason_code = 'mood_low_streak' AND daily_checkup_id = t.id('dc86_6');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 2::bigint, 'ein Stimmungs-Zeichen gesehen, zwei offen desselben Eingangs: weiter 1 Stimmungs-Meldung');
SELECT t.as_admin();
UPDATE public.warning_signs SET seen_at = now() WHERE patient_id = t.id('pat_a1');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 0::bigint, 'alles gesehen: 0');
SELECT t.is((SELECT unseen_warning_reasons FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), ARRAY[]::text[], 'alles gesehen: Gruende leer');
-- Warnzeichen von Clara beeinflussen Anna nicht, Praxis B bleibt getrennt
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a3')), 2::bigint, 'Clara (Seed): 2 Meldungen, unabhaengig von Anna');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list), 2::bigint, 'Physio B: Dora hat 2 Meldungen, nur die eigenen');

-- Patient ohne aktive Verletzung: Zeile bleibt, Verletzungs- und Phasenspalten NULL, kein Fehler
SELECT t.as_admin();
UPDATE public.injuries SET closed_on = t.today() WHERE patient_id = t.id('pat_a3');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list WHERE patient_id = ' || quote_literal(t.id('pat_a3'))), 1::bigint, 'Clara ohne aktive Verletzung: Zeile bleibt');
SELECT t.ok((SELECT injury_id IS NULL AND injury_label IS NULL AND injury_started_on IS NULL AND phase_title IS NULL
                    AND phase_position IS NULL AND phase_count IS NULL
               FROM public.v_patient_list WHERE patient_id = t.id('pat_a3')), 'Clara: alle Verletzungs- und Phasenspalten NULL');
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a3')), 2::bigint, 'Clara: Warnzeichen zaehlen weiter');
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list'), 3::bigint, 'Liste weiter 3 Zeilen');

-- Mehrere Verletzungen: abgeschlossene fruehere und aktive neue -> eine Zeile mit der aktiven
SELECT t.as_admin();
UPDATE public.injuries SET closed_on = t.today() WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL;
INSERT INTO public.injuries (id, patient_id, label, reference_date, started_on)
VALUES (t.id('inj86_new'), t.id('pat_a1'), 'Schulter neu', t.today(), t.today());
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.count('SELECT patient_id FROM public.v_patient_list WHERE patient_id = ' || quote_literal(t.id('pat_a1'))), 1::bigint, 'Anna mit zwei Verletzungen: eine Zeile');
SELECT t.is((SELECT injury_id FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), t.id('inj86_new'), 'Anna: die aktive Verletzung');
SELECT t.is((SELECT injury_label FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 'Schulter neu', 'Anna: Beschriftung der aktiven Verletzung');
SELECT t.ok((SELECT phase_title IS NULL AND phase_position IS NULL AND phase_count IS NULL
               FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 'Anna: aktive Verletzung ohne Plan -> Phasenspalten NULL (nicht die der frueheren Verletzung)');
-- Patient nur mit abgeschlossener Verletzung (Clara oben) und Patient mit Plan ohne Phasen
SELECT t.as_admin();
UPDATE public.plans SET current_phase_id = NULL WHERE patient_id = t.id('pat_a2');
DELETE FROM public.phases WHERE plan_id IN (SELECT id FROM public.plans WHERE patient_id = t.id('pat_a2'));
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT phase_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')), 0::bigint, 'Ben: Plan ohne Phasen -> phase_count 0');
SELECT t.is((SELECT phase_title FROM public.v_patient_list WHERE patient_id = t.id('pat_a2')), NULL::text, 'Ben: ohne aktuelle Phase -> phase_title NULL');

-- Mehrere Stimmungs-Eingaenge und Kombinationen (Review F2-7aR): Kette Tag 1-5 (Zeichen Tag 5, Eingang dc86b_5),
-- Luecke Tag 6 (mood 4), Kette Tag 7-11 (Zeichen Tag 11, Eingang dc86b_11) mit Schwellung 3 im selben Eingang
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc86b_' || d, t.d(d), 2, 2) FROM generate_series(1, 5) d;
SELECT t.cu('dc86b_6', t.d(6), 2, 4);
SELECT t.cu('dc86b_' || d, t.d(d), 2, 2) FROM generate_series(7, 10) d;
SELECT t.cu('dc86b_11', t.d(11), 2, 2, 3);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@11,swelling_severe@11', 'Ausgang: zwei Stimmungs-Zeichen und Schwellung');
SELECT t.is((SELECT count(DISTINCT trigger_checkup_id) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 2::bigint, 'Ausgang: zwei Eingaenge');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 3::bigint, 'zwei Stimmungs-Eingaenge = 2 Meldungen, plus Schwellung desselben Eingangs = 3');
SELECT t.is((SELECT unseen_warning_reasons FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), ARRAY['mood_low_streak', 'swelling_severe'], 'Gruende: Stimmung und Schwellung');
-- Stimmungs-Zeichen ohne trigger_checkup_id (source = 'chat'): zaehlt je Zeichen, faellt nicht auf 0
SELECT t.as_admin();
INSERT INTO public.warning_signs (id, patient_id, source, layer, reason_code) VALUES
  (t.id('ws86_chat1'), t.id('pat_a1'), 'chat', 'model', 'mood_low_streak'),
  (t.id('ws86_chat2'), t.id('pat_a1'), 'chat', 'model', 'mood_low_streak');
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND trigger_checkup_id IS NULL), 2::bigint, 'Ausgang: zwei Zeichen ohne trigger_checkup_id');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is((SELECT unseen_warning_count FROM public.v_patient_list WHERE patient_id = t.id('pat_a1')), 5::bigint, 'Stimmungs-Zeichen ohne trigger_checkup_id zaehlen je Zeichen (3 + 2)');
