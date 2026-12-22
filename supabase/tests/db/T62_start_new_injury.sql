-- DB-T62 start_new_injury (Plan F2-8 1.3, Entscheidung F2: neue Verletzung nur hierueber, nie ein Abschluss
-- ohne neue): schliesst die aktive Verletzung samt Plan, legt Verletzung und Plan neu an (leer oder aus Vorlage),
-- Idempotenz ueber die ID der neuen Verletzung (vor den Eingabepruefungen), Konflikt bei abweichender erwarteter
-- Verletzung, Eingabepruefungen, nichts halb geschrieben, jeder Patientenstatus, Aufrufer zuerst.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
\o
SELECT i.id AS inj_a1 FROM public.injuries i WHERE i.patient_id = t.id('pat_a1') AND i.closed_on IS NULL \gset
SELECT i.id AS inj_a3 FROM public.injuries i WHERE i.patient_id = t.id('pat_a3') AND i.closed_on IS NULL \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a1'));
-- Erfolg ohne Vorlage
SELECT t.lives(format('SELECT public.start_new_injury(%L, %L, %L, %L, NULL, %L)', t.id('pat_a1'), t.id('inj62_new'), :'inj_a1', '  Schulter  ', t.today()), 'neue Verletzung ohne Vorlage');
SELECT t.is((SELECT closed_on FROM public.injuries WHERE id = :'inj_a1'::uuid), t.today(), 'alte Verletzung am Wechseltag geschlossen');
SELECT t.is((SELECT closed FROM public.plans WHERE injury_id = :'inj_a1'::uuid), true, 'alter Plan geschlossen');
SELECT t.is((SELECT label || '/' || started_on || '/' || reference_date || '/' || coalesce(closed_on::text, 'offen') FROM public.injuries WHERE id = t.id('inj62_new')),
            'Schulter/' || t.today() || '/' || t.today() || '/offen', 'neue Verletzung: Name getrimmt, Beginn und Bezugstag = Wechseltag');
SELECT t.is((SELECT closed::text || '/' || (SELECT count(*) FROM public.phases ph WHERE ph.plan_id = pl.id) FROM public.plans pl WHERE pl.injury_id = t.id('inj62_new')), 'false/0', 'neuer Plan leer und offen');
SELECT t.is(t.count(format('SELECT 1 FROM public.injuries WHERE patient_id = %L AND closed_on IS NULL', t.id('pat_a1'))), 1::bigint, 'genau eine aktive Verletzung');
SELECT t.is((SELECT updated_by FROM public.plans WHERE injury_id = t.id('inj62_new')), t.id('phys_a1'), 'Plan: Physio als Bearbeiter');
-- Wiederholung: gleiche ID = Erfolg ohne Wirkung, auch mit nun falscher erwarteter Verletzung und blindem Namen
SELECT t.lives(format('SELECT public.start_new_injury(%L, %L, %L, %L, NULL, %L)', t.id('pat_a1'), t.id('inj62_new'), :'inj_a1', 'Schulter', t.today()), 'Wiederholung (Antwort verloren) -> Erfolg');
SELECT t.lives(format('SELECT public.start_new_injury(%L, %L, NULL, '''', NULL, NULL)', t.id('pat_a1'), t.id('inj62_new')), 'Wiederholung ignoriert auch ungueltige Eingaben');
SELECT t.is(t.count(format('SELECT 1 FROM public.injuries WHERE patient_id = %L', t.id('pat_a1'))), 2::bigint, 'weiterhin zwei Verletzungen');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, NULL, ''X'', NULL, %L)', t.id('pat_a3'), t.id('inj62_new'), t.today()), 'P0001', 'ID gehoert zu anderem Patienten -> idempotency_mismatch', 'idempotency_mismatch');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, ''X'', NULL, %L)', t.id('pat_a3'), :'inj_a1', :'inj_a3', t.today()), 'P0001', 'ID einer fremden alten Verletzung -> idempotency_mismatch', 'idempotency_mismatch');
-- Konflikt: erwartete Verletzung weicht ab (nichts geaendert)
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, ''Hand'', NULL, %L)', t.id('pat_a1'), t.id('inj62_c1'), :'inj_a1', t.today()), 'P0001', 'erwartet die schon geschlossene -> conflict', 'conflict');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, NULL, ''Hand'', NULL, %L)', t.id('pat_a1'), t.id('inj62_c2'), t.today()), 'P0001', 'erwartet "keine" bei aktiver -> conflict', 'conflict');
SELECT t.is(t.count(format('SELECT 1 FROM public.injuries WHERE patient_id = %L', t.id('pat_a1'))), 2::bigint, 'Konflikt schreibt nichts');
-- Vorlage: Name aus der Vorlage, Plan kopiert (Katalog und eigene Praxis)
SELECT t.lives(format('SELECT public.start_new_injury(%L, %L, %L, NULL, %L, %L, %L)', t.id('pat_a3'), t.id('inj62_t'), :'inj_a3', t.id('tpl_a'), t.today(), t.today() - 3), 'neue Verletzung aus eigener Vorlage, Name NULL');
SELECT t.is((SELECT label || '/' || reference_date FROM public.injuries WHERE id = t.id('inj62_t')), 'Huefte/' || (t.today() - 3), 'Name aus der Vorlage, Bezugstag wie uebergeben');
SELECT t.is((SELECT count(*) FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.injury_id = t.id('inj62_t')), 1::bigint, 'Plan aus Vorlage: eine Phase');
SELECT t.is((SELECT count(*) FROM public.plan_items pi JOIN public.plans pl ON pl.id = pi.plan_id WHERE pl.injury_id = t.id('inj62_t')), 1::bigint, 'Plan aus Vorlage: eine Position');
SELECT t.lives(format('SELECT public.start_new_injury(%L, %L, %L, ''Eigener Name'', %L, %L)', t.id('pat_a3'), t.id('inj62_t2'), t.id('inj62_t'), t.id('tpl_ex'), t.today()), 'Katalogvorlage mit eigenem Namen');
SELECT t.is((SELECT label FROM public.injuries WHERE id = t.id('inj62_t2')), 'Eigener Name', 'eigener Name hat Vorrang');
-- Eingaben (Konflikt-Erwartung stimmt jeweils, damit die Eingabepruefung greift)
\o
SELECT i.id AS inj_a3b FROM public.injuries i WHERE i.patient_id = t.id('pat_a3') AND i.closed_on IS NULL \gset
\o /dev/null
SELECT t.throws(format('SELECT public.start_new_injury(%L, NULL, %L, ''X'', NULL, %L)', t.id('pat_a3'), :'inj_a3b', t.today()), '22023', 'ID NULL -> id_required', 'id_required');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, NULL, NULL, %L)', t.id('pat_a3'), t.id('inj62_e1'), :'inj_a3b', t.today()), '22023', 'weder Name noch Vorlage -> injury_or_template_required', 'injury_or_template_required');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, %L, NULL, %L)', t.id('pat_a3'), t.id('inj62_e2'), :'inj_a3b', E' \t\u00a0\u200b', t.today()), '22023', 'nur Unicode-Leerraum als Name -> injury_or_template_required', 'injury_or_template_required');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, ''X'', NULL, NULL)', t.id('pat_a3'), t.id('inj62_e3'), :'inj_a3b'), '22023', 'Tag NULL -> invalid_local_day', 'invalid_local_day');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, ''X'', NULL, %L)', t.id('pat_a3'), t.id('inj62_e4'), :'inj_a3b', t.today() + 5), '22023', 'Tag zu weit in der Zukunft -> invalid_local_day', 'invalid_local_day');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, ''X'', NULL, %L)', t.id('pat_a3'), t.id('inj62_e5'), :'inj_a3b', t.today() - 1), '22023', 'Tag vor Beginn der aktiven Verletzung -> invalid_local_day', 'invalid_local_day');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, ''X'', %L, %L)', t.id('pat_a3'), t.id('inj62_e6'), :'inj_a3b', t.id('tpl_b'), t.today()), '42501', 'Vorlage der fremden Praxis -> foreign_template', 'foreign_template');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, ''X'', %L, %L)', t.id('pat_a3'), t.id('inj62_e7'), :'inj_a3b', gen_random_uuid(), t.today()), '42501', 'unbekannte Vorlage -> foreign_template (gleich)', 'foreign_template');
SELECT t.is(t.count(format('SELECT 1 FROM public.injuries WHERE patient_id = %L AND closed_on IS NULL AND id = %L', t.id('pat_a3'), :'inj_a3b')), 1::bigint, 'nach allen Fehlern: alte Verletzung offen, nichts halb geschrieben');
SELECT t.is(t.count(format('SELECT 1 FROM public.injuries WHERE patient_id = %L', t.id('pat_a3'))), 3::bigint, 'nach allen Fehlern: keine neue Verletzung');
-- Aufrufer: fremder und unbekannter Patient gleich; Patient und anonym verweigert
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, NULL, ''X'', NULL, %L)', t.id('pat_b1'), gen_random_uuid(), t.today()), '42501', 'fremder Patient -> 42501', 'not_allowed');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, NULL, ''X'', NULL, %L)', gen_random_uuid(), gen_random_uuid(), t.today()), '42501', 'unbekannter Patient -> 42501 (gleich)', 'not_allowed');
SELECT t.throws(format('SELECT public.start_new_injury(%L, NULL, NULL, '''', NULL, NULL)', t.id('pat_b1')), '42501', 'fremder Patient mit leeren Werten: zuerst 42501', 'not_allowed');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, %L, ''X'', NULL, %L)', t.id('pat_a1'), gen_random_uuid(), t.id('inj62_new'), t.today()), '42501', 'Patient -> 42501', 'not_allowed');
-- nicht gebundener Patient (Status invited): erlaubt
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('SELECT public.start_new_injury(%L, %L, (SELECT id FROM public.injuries WHERE patient_id = %L AND closed_on IS NULL), ''Neu'', NULL, %L)', t.id('pat_a2'), t.id('inj62_a2'), t.id('pat_a2'), t.today()), 'ungebundener Patient: neue Verletzung');
