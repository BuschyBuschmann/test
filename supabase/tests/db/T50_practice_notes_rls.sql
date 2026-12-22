-- DB-T50 practice_notes_rls (Plan F2-8 1.1/1.7, O-26): Notizen der Praxis. Physio der eigenen Praxis legt an
-- und liest; fremde Praxis, Patient und anonyme Sitzung sehen nichts und schreiben nichts; Autor und Zeit setzt
-- der Server (Client-Werte ueberschrieben); injury_id serverseitig; Text 1 bis 2000 Zeichen, Unicode-Leerraum
-- ist leer; keine Aenderung, kein Loeschen (auch nicht fuer den Autor).
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
-- eigene Praxis
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, %L)', t.id('n50_a'), t.id('pat_a1'), 'Kollegin schreibt'), 'Physio A2 (andere Physio derselben Praxis) legt Notiz an');
SELECT t.is((SELECT author_id FROM public.practice_notes WHERE id = t.id('n50_a')), t.id('phys_a2'), 'Autor = Aufrufer');
SELECT t.is(t.count(format('SELECT 1 FROM public.practice_notes WHERE patient_id = %L', t.id('pat_a1'))), 2::bigint, 'liest auch die Notiz des Kollegen');
-- Client-Werte fuer Autor und Zeit werden ueberschrieben
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('INSERT INTO public.practice_notes (id, patient_id, author_id, created_at, text) VALUES (%L, %L, %L, %L, %L)',
               t.id('n50_f'), t.id('pat_a1'), t.id('phys_a2'), '2001-01-01 00:00:00+00'::timestamptz, 'gefaelscht'), 'Client liefert Autor und Zeit');
SELECT t.is((SELECT author_id FROM public.practice_notes WHERE id = t.id('n50_f')), t.id('phys_a1'), 'Autor serverseitig = Aufrufer');
SELECT t.ok((SELECT created_at > now() - interval '1 minute' FROM public.practice_notes WHERE id = t.id('n50_f')), 'Zeit serverseitig');
SELECT t.is((SELECT injury_id FROM public.practice_notes WHERE id = t.id('n50_f')),
            (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL), 'injury_id = aktive Verletzung');
-- fremde Praxis: Patient der Praxis B
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, ''x'')', gen_random_uuid(), t.id('pat_b1')), '42501', 'fremder Patient -> 42501', 'not_allowed');
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, ''x'')', gen_random_uuid(), gen_random_uuid()), '42501', 'unbekannter Patient -> 42501 (gleich)', 'not_allowed');
SELECT t.is(t.count(format('SELECT 1 FROM public.practice_notes WHERE patient_id = %L', t.id('pat_b1'))), 0::bigint, 'Notizen der fremden Praxis unsichtbar');
-- Text
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, '''')', gen_random_uuid(), t.id('pat_a1')), '22023', 'leer -> invalid_text', 'invalid_text');
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, %L)', gen_random_uuid(), t.id('pat_a1'), E' \t\n '), '22023', 'nur Leerraum -> invalid_text', 'invalid_text');
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, %L)', gen_random_uuid(), t.id('pat_a1'), E'\u00a0\u200b\u3000'), '22023', 'nur Unicode-Leerraum (NBSP, ZWSP, ideographisch) -> invalid_text', 'invalid_text');
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, %L)', gen_random_uuid(), t.id('pat_a1'), repeat('x', 2001)), '22023', '2001 Zeichen -> text_too_long', 'text_too_long');
SELECT t.lives(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, %L)', t.id('n50_2000'), t.id('pat_a1'), repeat('x', 2000)), '2000 Zeichen angenommen');
SELECT t.lives(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, %L)', t.id('n50_2000m'), t.id('pat_a1'), repeat(chr(228), 2000)), '2000 Mehrbyte-Zeichen angenommen');
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, ''x'')', t.id('n50_2000'), t.id('pat_a1')), '23505', 'gleiche ID erneut -> 23505');
-- unveraenderbar
SELECT t.throws(format('UPDATE public.practice_notes SET text = ''neu'' WHERE id = %L', t.id('n50_f')), '42501', 'UPDATE verweigert (auch fuer den Autor)');
SELECT t.throws(format('DELETE FROM public.practice_notes WHERE id = %L', t.id('n50_f')), '42501', 'DELETE verweigert (auch fuer den Autor)');
-- Patient und anonym
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.count('SELECT 1 FROM public.practice_notes'), 0::bigint, 'Patient sieht keine Notiz');
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, ''x'')', gen_random_uuid(), t.id('pat_a1')), '42501', 'Patient: INSERT -> 42501');
SELECT t.as_anon();
SELECT t.throws('SELECT 1 FROM public.practice_notes', '42501', 'anon: SELECT verweigert');
-- Autor geloescht -> NULL, Notiz bleibt
SELECT t.as_admin();
DELETE FROM public.physios WHERE id = t.id('phys_a2');
SELECT t.is((SELECT author_id FROM public.practice_notes WHERE id = t.id('n50_a')), NULL::uuid, 'Physio geloescht: author_id NULL');
SELECT t.is(t.count(format('SELECT 1 FROM public.practice_notes WHERE id = %L', t.id('n50_a'))), 1::bigint, 'Notiz bleibt');
