-- DB-T69 exercise_images_rows (Plan F2-9 1.1, L8): Sichtbarkeit wie exercises (Physio Praxis, Patient nur Plan-Uebungen,
-- fremde Praxis/ungebunden/anon nichts); Pfad, Ersteller und Rolle setzt der Server (geliefert -> verweigert);
-- Uebung fremd/Katalog/unbekannt -> 42501 (gleiche Antwort); Grenze 4 Bilder; UPDATE nur kind/position/alt_text;
-- Alt-Text (Leerraum, 200 Zeichen); DELETE; Kaskade beim Loeschen der Uebung; Patient schreibt nie.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_admin();
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_unbound'), true);

-- Sichtbarkeit
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.count('SELECT 1 FROM public.exercise_images'), 1::bigint, 'Physio A1 sieht genau das Bild der Praxis A');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('img_a1'))), 1::bigint, 'Kollege A2 sieht das Bild (praxisweit)');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('img_a1'))), 0::bigint, 'Physio B sieht das Bild der Praxis A nicht');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('img_b1'))), 1::bigint, 'Physio B sieht sein eigenes');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('img_a1'))), 1::bigint, 'Clara (ex_a1 in ihrem Plan) sieht das Bild');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.count('SELECT 1 FROM public.exercise_images'), 0::bigint, 'Anna (ex_a1 nicht in ihrem Plan) sieht kein Bild');
SELECT t.as_user(t.id('anon_b1'), true);
SELECT t.is((SELECT string_agg(id::text, ',') FROM public.exercise_images), t.id('img_b1')::text, 'Dora (ex_b1 in ihrem Plan) sieht nur das Bild der Praxis B');
SELECT t.as_user(t.id('anon_unbound'), true);
SELECT t.is(t.count('SELECT 1 FROM public.exercise_images'), 0::bigint, 'ungebundene Sitzung sieht nichts');
SELECT t.as_anon();
SELECT t.throws('SELECT 1 FROM public.exercise_images', '42501', 'anon: verweigert');

-- Schreiben als Physio: Pfad, Ersteller, Rolle serverseitig
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id, kind, position, alt_text) VALUES (%L, %L, ''start'', 1, ''Endposition'')', t.id('img_n1'), t.id('ex_a1')),
               'Physio legt ein Bild fuer eine Praxisuebung an');
SELECT t.is((SELECT storage_path FROM public.exercise_images WHERE id = t.id('img_n1')), t.image_path('practice_a', 'ex_a1', 'img_n1'), 'Pfad praxis/uebung/bild.jpg setzt der Server');
SELECT t.is((SELECT created_by::text || '/' || created_by_role FROM public.exercise_images WHERE id = t.id('img_n1')), t.id('phys_a1')::text || '/physio', 'Ersteller und Rolle serverseitig');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, storage_path) VALUES (%L, %L, %L)', t.id('img_x'), t.id('ex_a1'), t.image_path('practice_b', 'ex_b1', 'img_b1')),
                '42501', 'gelieferter Pfad (auch fremde Praxis) -> verweigert (kein Spalten-INSERT)');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, created_by) VALUES (%L, %L, %L)', t.id('img_x'), t.id('ex_a1'), t.id('phys_a2')), '42501', 'gelieferter Ersteller -> verweigert');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, created_by_role) VALUES (%L, %L, ''seed'')', t.id('img_x'), t.id('ex_a1')), '42501', 'gelieferte Rolle -> verweigert');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, created_at) VALUES (%L, %L, ''2000-01-01'')', t.id('img_x'), t.id('ex_a1')), '42501', 'gelieferte Zeit -> verweigert');
SELECT t.throws(format('INSERT INTO public.exercise_images (exercise_id) VALUES (%L)', t.id('ex_a1')), '22023', 'ohne ID -> id_required', 'id_required');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_n1'), t.id('ex_a1')), '23505', 'gleiche ID erneut -> 23505 (App wertet als Wiederholung)');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, kind) VALUES (%L, %L, ''front'')', t.id('img_x'), t.id('ex_a1')), '23514', 'unbekannte Art -> 23514');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, -1)', t.id('img_x'), t.id('ex_a1')), '23514', 'negative Position -> 23514');
-- fremde, Katalog- und unbekannte Uebung: dieselbe Antwort
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_x'), t.id('ex_b1')), '42501', 'Uebung der Praxis B -> 42501', 'not_allowed');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_x'), t.id('ex_cat1')), '42501', 'Katalog-Uebung -> 42501', 'not_allowed');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_x'), gen_random_uuid()), '42501', 'unbekannte Uebung -> 42501', 'not_allowed');
SELECT t.throws('INSERT INTO public.exercise_images (id, exercise_id) VALUES (gen_random_uuid(), NULL)', '42501', 'Uebung NULL -> 42501', 'not_allowed');
-- Patient und ungebundene Sitzung schreiben nie
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_x'), t.id('ex_a1')), '42501', 'Patient: INSERT -> 42501');
SELECT t.is(t.val(format('WITH u AS (UPDATE public.exercise_images SET position = 5 WHERE id = %L RETURNING 1) SELECT count(*) FROM u', t.id('img_a1'))), '0', 'Patient: UPDATE 0 Zeilen');
SELECT t.is(t.val(format('WITH d AS (DELETE FROM public.exercise_images WHERE id = %L RETURNING 1) SELECT count(*) FROM d', t.id('img_a1'))), '0', 'Patient: DELETE 0 Zeilen');
SELECT t.as_user(t.id('anon_unbound'), true);
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_x'), t.id('ex_a1')), '42501', 'ungebunden: INSERT -> 42501');

-- Grenze 4 Bilder (img_a1, img_n1 + zwei)
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 2)', t.id('img_n2'), t.id('ex_a1')), 'drittes Bild');
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 3)', t.id('img_n3'), t.id('ex_a1')), 'viertes Bild');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 4)', t.id('img_n4'), t.id('ex_a1')), 'P0001', 'fuenftes Bild -> image_limit', 'image_limit');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE exercise_id = %L', t.id('ex_a1'))), 4::bigint, 'genau 4 Bilder');
-- Wiederholung des 4. Bildes (gleiche ID bei vollen 4 Bildern): 23505 statt image_limit; die eigene Zeile zaehlt nicht mit
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 3)', t.id('img_n3'), t.id('ex_a1')), '23505', 'Wiederholung des 4. Bildes (gleiche ID, 4 Bilder) -> 23505, nicht image_limit');
SELECT t.is(t.val(format('WITH i AS (INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 3) ON CONFLICT (id) DO NOTHING RETURNING 1) SELECT count(*) FROM i', t.id('img_n3'), t.id('ex_a1'))), '0',
            'ON CONFLICT (id) DO NOTHING bei vollen 4 Bildern: kein Fehler, keine neue Zeile (Wiederholung wirkungslos)');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 4)', t.id('img_n4'), t.id('ex_a1')), 'P0001', 'neue ID bei vollen 4 Bildern bleibt image_limit', 'image_limit');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 4) ON CONFLICT (id) DO NOTHING', t.id('img_n4'), t.id('ex_a1')), 'P0001', 'neue ID mit ON CONFLICT DO NOTHING bei 4 Bildern: image_limit', 'image_limit');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE exercise_id = %L', t.id('ex_a1'))), 4::bigint, 'weiter genau 4 Bilder');
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_b2'), t.id('ex_a2')), 'andere Uebung hat ihre eigene Grenze');
-- Loeschen schafft Platz
SELECT t.is(t.val(format('WITH d AS (DELETE FROM public.exercise_images WHERE id = %L RETURNING 1) SELECT count(*) FROM d', t.id('img_n3'))), '1', 'Kollege loescht ein Bild');
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 3)', t.id('img_n4'), t.id('ex_a1')), 'danach wieder ein viertes');

-- UPDATE nur kind, position, alt_text
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('UPDATE public.exercise_images SET storage_path = %L WHERE id = %L', t.image_path('practice_b', 'ex_b1', 'img_b1'), t.id('img_a1')), '42501', 'storage_path nicht aenderbar');
SELECT t.throws(format('UPDATE public.exercise_images SET exercise_id = %L WHERE id = %L', t.id('ex_a2'), t.id('img_a1')), '42501', 'exercise_id nicht aenderbar');
SELECT t.throws(format('UPDATE public.exercise_images SET created_by = %L WHERE id = %L', t.id('phys_a2'), t.id('img_a1')), '42501', 'created_by nicht aenderbar');
SELECT t.throws(format('UPDATE public.exercise_images SET id = %L WHERE id = %L', t.id('img_zz'), t.id('img_a1')), '42501', 'id nicht aenderbar');
SELECT t.lives(format('UPDATE public.exercise_images SET kind = ''end'', position = 7, alt_text = ''Neu beschrieben'' WHERE id = %L', t.id('img_a1')), 'kind, position, alt_text aenderbar');
SELECT t.is((SELECT kind || '/' || position || '/' || alt_text FROM public.exercise_images WHERE id = t.id('img_a1')), 'end/7/Neu beschrieben', 'Werte uebernommen');
SELECT t.is((SELECT storage_path FROM public.exercise_images WHERE id = t.id('img_a1')), t.image_path('practice_a', 'ex_a1', 'img_a1'), 'Pfad blieb');
SELECT t.throws(format('UPDATE public.exercise_images SET kind = ''x'' WHERE id = %L', t.id('img_a1')), '23514', 'kind ausserhalb der Liste -> 23514');
SELECT t.lives(format('UPDATE public.exercise_images SET alt_text = NULL WHERE id = %L', t.id('img_a1')), 'Alt-Text darf leer (NULL) sein');
-- Alt-Text
SELECT t.throws(format('UPDATE public.exercise_images SET alt_text = %L WHERE id = %L', E'\u00a0\u3000', t.id('img_a1')), '23514', 'Alt-Text nur Unicode-Leerraum -> invalid_text', 'invalid_text');
SELECT t.throws(format('UPDATE public.exercise_images SET alt_text = '''' WHERE id = %L', t.id('img_a1')), '23514', 'Alt-Text leer -> invalid_text', 'invalid_text');
SELECT t.lives(format('UPDATE public.exercise_images SET alt_text = %L WHERE id = %L', repeat('a', 200), t.id('img_a1')), 'Alt-Text 200 Zeichen');
SELECT t.throws(format('UPDATE public.exercise_images SET alt_text = %L WHERE id = %L', repeat('a', 201), t.id('img_a1')), '23514', 'Alt-Text 201 -> text_too_long', 'text_too_long');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id, alt_text) VALUES (%L, %L, %L)', t.id('img_x'), t.id('ex_a2'), E'\u200b'), '23514', 'INSERT mit leerem Alt-Text -> invalid_text', 'invalid_text');
SELECT t.lives(format('UPDATE public.exercise_images SET position = 8 WHERE id = %L', t.id('img_n1')), 'Reihenfolge ohne Alt-Text aenderbar (Altwert wird nicht neu geprueft)');
-- Altdaten: ungueltiger Alt-Text (zu lang, nur Leerraum) blockiert andere Spalten nicht; nur eine Aenderung des Textes wird geprueft
SELECT t.as_admin();
ALTER TABLE public.exercise_images DISABLE TRIGGER t20_check_image;
UPDATE public.exercise_images SET alt_text = repeat('z', 250) WHERE id = t.id('img_n1');
UPDATE public.exercise_images SET alt_text = E'\u200b' WHERE id = t.id('img_n2');
ALTER TABLE public.exercise_images ENABLE TRIGGER t20_check_image;
SELECT t.is((SELECT char_length(alt_text) FROM public.exercise_images WHERE id = t.id('img_n1')), 250, 'Fixture: Altwert mit 250 Zeichen steht in der Tabelle');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('UPDATE public.exercise_images SET position = 6, kind = ''start'' WHERE id = %L', t.id('img_n1')), 'Alt-Text-Altwert zu lang: andere Spalten aenderbar');
SELECT t.lives(format('UPDATE public.exercise_images SET alt_text = alt_text WHERE id = %L', t.id('img_n1')), 'Alt-Text-Altwert unveraendert gesetzt: kein Fehler');
SELECT t.throws(format('UPDATE public.exercise_images SET alt_text = %L WHERE id = %L', repeat('y', 260), t.id('img_n1')), '23514', 'Altwert zu lang: geaenderter Text ueber der Grenze -> text_too_long', 'text_too_long');
SELECT t.lives(format('UPDATE public.exercise_images SET position = 7 WHERE id = %L', t.id('img_n2')), 'Alt-Text-Altwert nur Leerraum: andere Spalten aenderbar');
SELECT t.throws(format('UPDATE public.exercise_images SET alt_text = E''\u3000'' WHERE id = %L', t.id('img_n2')), '23514', 'Altwert Leerraum: geaenderter Text nur Leerraum -> invalid_text', 'invalid_text');
SELECT t.lives(format('UPDATE public.exercise_images SET alt_text = %L WHERE id = %L', repeat('k', 200), t.id('img_n1')), 'gekuerzt auf 200: Aenderung moeglich');
SELECT t.lives(format('UPDATE public.exercise_images SET alt_text = NULL WHERE id = %L', t.id('img_n2')), 'Alt-Text auf NULL: moeglich');
-- fremde Praxis aendert und loescht nichts
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.val(format('WITH u AS (UPDATE public.exercise_images SET position = 9 WHERE id = %L RETURNING 1) SELECT count(*) FROM u', t.id('img_a1'))), '0', 'Physio B: UPDATE 0 Zeilen');
SELECT t.is(t.val(format('WITH d AS (DELETE FROM public.exercise_images WHERE id = %L RETURNING 1) SELECT count(*) FROM d', t.id('img_a1'))), '0', 'Physio B: DELETE 0 Zeilen');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_x'), t.id('ex_a1')), '42501', 'Physio B: INSERT an Uebung der Praxis A -> 42501');

-- Kaskade: Uebung loeschen (ungenutzt) nimmt ihre Zeilen mit; genutzte Uebung bleibt (RESTRICT) samt Bildern
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.val(format('WITH d AS (DELETE FROM public.exercises WHERE id = %L RETURNING 1) SELECT count(*) FROM d', t.id('ex_a2'))), '1', 'ungenutzte Uebung mit Bild loeschbar');
SELECT t.as_admin();
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE exercise_id = %L', t.id('ex_a2'))), 0::bigint, 'Bildzeilen sind mit der Uebung verschwunden');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('DELETE FROM public.exercises WHERE id = %L', t.id('ex_a1')), '23503', 'genutzte Uebung nicht loeschbar');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE exercise_id = %L', t.id('ex_a1'))), 4::bigint, 'ihre Bilder bleiben');

-- Privilegierte Sitzung (Seed, Verwaltung): Pfad weiter vom Server, Katalog ohne Bilder
SELECT t.as_service();
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id, storage_path) VALUES (%L, %L, ''egal/egal/egal.jpg'')', t.id('img_s1'), t.id('ex_b1')), 'Seed-Sitzung darf Bilder anlegen');
SELECT t.is((SELECT storage_path FROM public.exercise_images WHERE id = t.id('img_s1')), t.image_path('practice_b', 'ex_b1', 'img_s1'), 'auch hier ueberschreibt der Server den Pfad');
SELECT t.is((SELECT created_by_role FROM public.exercise_images WHERE id = t.id('img_s1')), 'seed', 'Rolle seed');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_s2'), t.id('ex_cat1')), '42501', 'Katalog-Uebung auch fuer die Seed-Sitzung ohne Bilder', 'not_allowed');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_s3'), gen_random_uuid()), '42501', 'unbekannte Uebung auch fuer die Seed-Sitzung', 'not_allowed');

-- Trigger und Rechte
SELECT t.as_admin();
SELECT t.ok((SELECT count(*) FROM pg_trigger WHERE tgrelid = 'public.exercise_images'::regclass AND tgname IN ('t10_set_image_path', 't20_check_image', 't30_set_created_by') AND tgenabled = 'O') = 3,
            'drei Trigger auf exercise_images aktiv');
SELECT t.ok(NOT has_function_privilege('authenticated', 'app.set_image_path()'::regprocedure, 'EXECUTE')
            AND NOT has_function_privilege('authenticated', 'app.check_image()'::regprocedure, 'EXECUTE'), 'Trigger-Funktionen ohne EXECUTE fuer authenticated');
SELECT t.ok((SELECT relrowsecurity AND NOT relforcerowsecurity FROM pg_class WHERE oid = 'public.exercise_images'::regclass), 'RLS ENABLE, nicht FORCE');
