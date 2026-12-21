-- DB-T58 mood_warning_not_reported_to_patient (Plan 12.2, 6.9, C-3; F2-6a, enthaelt DB-T28): ein
-- Stimmungs-Zeichen allein -> warning_raised = false; Schmerz/Schwellung im selben Check-up -> true;
-- der Patient liest keine Warnzeichen (auch nicht die eigenen), der Physio der Praxis schon, fremde Praxis nicht.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.cu('dc58_1', t.d(1), 2, 2), false, 'Tag 1 (mood 2): false');
SELECT t.is(t.cu('dc58_2', t.d(2), 2, 2), false, 'Tag 2: false');
SELECT t.is(t.cu('dc58_3', t.d(3), 2, 2), false, 'Tag 3: false');
SELECT t.is(t.cu('dc58_4', t.d(4), 2, 2), false, 'Tag 4: false');
SELECT t.is(t.cu('dc58_5', t.d(5), 2, 2), false, 'Tag 5 loest mood_low_streak aus: warning_raised bleibt false');
SELECT t.is(public.submit_daily_checkup(t.id('dc58_5'), t.d(5), 2, 3, 3, 0, 'none', 2), false, 'Wiederholung Tag 5: weiterhin false');
SELECT t.is(t.cu('dc58_6', t.d(6), 2, 2), false, 'Tag 6 (weiteres Stimmungs-Zeichen): false');
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@6', 'die Stimmungs-Zeichen existieren');
SELECT t.ok((SELECT bool_and(NOT notify_patient) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 'notify_patient = false');
-- Schmerz im selben Check-up (Tag 7 setzt die Kette fort): true wegen pain_high, nicht wegen der Stimmung
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.cu('dc58_7', t.d(7), 7, 2), true, 'Tag 7: Stimmungskette plus Schmerz 7 -> true (wegen pain_high)');
SELECT t.is(t.cu('dc58_8', t.d(8), 2, 2), false, 'Tag 8: nur Stimmung -> false');
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7,mood_low_streak@8,pain_high@7,pain_rise@7', 'Zeichen nach Tag 8 (Tag 7: Schmerz 7 und Anstieg 5)');
-- Patient liest keine Warnzeichen (DB-T28): 0 Zeilen, auch nicht die eigenen
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is((SELECT count(*) FROM public.warning_signs), 0::bigint, 'Patient liest 0 Warnzeichen (auch eigene nicht)');
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 0::bigint, 'Patient liest 0 eigene Warnzeichen');
SELECT t.is((SELECT count(*) FROM public.daily_checkups WHERE patient_id = t.id('pat_a1')), 8::bigint, 'der Patient liest seine Check-ups weiterhin');
-- Physio der Praxis liest, fremde Praxis nicht
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 6::bigint, 'Physio der Praxis (nicht Hauptphysio) liest die 6 Zeichen');
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1') AND reason_code = 'mood_low_streak' AND NOT notify_patient), 4::bigint, 'Physio sieht 4 Stimmungs-Zeichen');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is((SELECT count(*) FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), 0::bigint, 'Physio der Praxis B liest nichts');
