-- DB-T99 replace_exercise_image (Plan F2-9 4.4 Option B, L8): atomarer Bildtausch.
-- Tausch bei weniger als 4 und bei 4 Bildern (Grenze bleibt 4), Uebernahme von kind/position/alt_text, Ueberschreiben,
-- Pfad serverseitig, Rueckgabe des alten Pfads, Wiederholung idempotent (auch gegen fremde/andere Uebung/unbekannte alte ID: kein Orakel), Rechte (fremde Praxis, Katalog, Patient,
-- ungebunden, anon), kein Orakel, Fehlercodes, alles oder nichts (Fehler beim Eintragen rollt das Loeschen zurueck).
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id, kind, position, alt_text) VALUES (%L, %L, ''end'', 5, ''Alt'')', t.id('o1'), t.id('ex_a1')), 'Fixture: Bild o1');

-- Tausch bei weniger als 4 Bildern: Uebernahme von kind, position, alt_text; Rueckgabe = alter Pfad; Pfad der neuen Zeile serverseitig
SELECT t.is(public.replace_exercise_image(t.id('o1'), t.id('n1')), t.image_path('practice_a', 'ex_a1', 'o1'), 'Rueckgabe: Pfad der alten Datei');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('o1'))), 0::bigint, 'alte Zeile weg');
SELECT t.is((SELECT kind || '/' || position || '/' || alt_text || '/' || storage_path FROM public.exercise_images WHERE id = t.id('n1')),
            'end/5/Alt/' || t.image_path('practice_a', 'ex_a1', 'n1'), 'neue Zeile: kind, position, alt_text uebernommen, Pfad aus Praxis/Uebung/neuer ID');
SELECT t.is((SELECT created_by::text || '/' || created_by_role FROM public.exercise_images WHERE id = t.id('n1')), t.id('phys_a1')::text || '/physio', 'Ersteller und Rolle serverseitig (der Aufrufer)');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE exercise_id = %L', t.id('ex_a1'))), 2::bigint, 'Anzahl unveraendert (img_a1 + n1)');

-- Ueberschreiben: kind, position, alt_text; '' loescht den Alt-Text
SELECT t.lives(format('SELECT public.replace_exercise_image(%L, %L, ''start'', 2, ''Neu'')', t.id('n1'), t.id('n2')), 'Tausch mit ueberschriebenen Werten');
SELECT t.is((SELECT kind || '/' || position || '/' || alt_text FROM public.exercise_images WHERE id = t.id('n2')), 'start/2/Neu', 'Werte ueberschrieben');
SELECT t.lives(format('SELECT public.replace_exercise_image(%L, %L, NULL, NULL, '''')', t.id('n2'), t.id('n3')), 'Tausch mit leerem Alt-Text');
SELECT t.is((SELECT coalesce(alt_text, '(null)') || '/' || kind || '/' || position FROM public.exercise_images WHERE id = t.id('n3')), '(null)/start/2', '"" loescht den Alt-Text, kind/position uebernommen');
-- Alt-Text wird wie in der Tabelle geprueft; Fehler rollt alles zurueck (alte Zeile bleibt)
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L, NULL, NULL, %L)', t.id('n3'), t.id('n4'), E'\u00a0\u3000'), '23514', 'Alt-Text nur Leerraum -> invalid_text', 'invalid_text');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L, NULL, NULL, %L)', t.id('n3'), t.id('n4'), repeat('a', 201)), '23514', 'Alt-Text 201 -> text_too_long', 'text_too_long');
SELECT t.lives(format('SELECT public.replace_exercise_image(%L, %L, NULL, NULL, %L)', t.id('n3'), t.id('n4'), repeat('a', 200)), 'Alt-Text 200 Zeichen');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id IN (%L, %L)', t.id('n3'), t.id('n4'))), 1::bigint, 'nach Fehler und Erfolg genau eine der beiden Zeilen (n4)');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('n3'))), 0::bigint, 'n3 ersetzt');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L, ''front'')', t.id('n4'), t.id('n5')), '22023', 'unbekannte Art -> invalid_value', 'invalid_value');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L, NULL, -1)', t.id('n4'), t.id('n5')), '22023', 'negative Position -> invalid_value', 'invalid_value');
SELECT t.throws(format('SELECT public.replace_exercise_image(NULL, %L)', t.id('n5')), '22023', 'alte ID NULL -> invalid_payload', 'invalid_payload');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, NULL)', t.id('n4')), '22023', 'neue ID NULL -> invalid_payload', 'invalid_payload');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('n4'), t.id('n4')), '22023', 'gleiche IDs -> invalid_payload', 'invalid_payload');

-- Grenze: bei 4 Bildern gelingt der Tausch, danach weiter 4; ein 5. Bild bleibt unmoeglich
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 3), (%L, %L, 4)', t.id('g1'), t.id('ex_a1'), t.id('g2'), t.id('ex_a1')), 'Fixture: auf 4 Bilder auffuellen');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE exercise_id = %L', t.id('ex_a1'))), 4::bigint, 'Ausgangslage: 4 Bilder');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('g3'), t.id('ex_a1')), 'P0001', 'Kontrolle: direktes 5. Bild -> image_limit', 'image_limit');
SELECT t.is(public.replace_exercise_image(t.id('g1'), t.id('g1b'), NULL, 9), t.image_path('practice_a', 'ex_a1', 'g1'), 'Tausch bei 4 Bildern gelingt, alter Pfad zurueck');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE exercise_id = %L', t.id('ex_a1'))), 4::bigint, 'weiter genau 4 Bilder');
SELECT t.is((SELECT position FROM public.exercise_images WHERE id = t.id('g1b')), 9, 'position ueberschrieben (9)');
SELECT t.throws(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('g3'), t.id('ex_a1')), 'P0001', 'danach: 5. Bild weiter image_limit', 'image_limit');
-- neue ID gehoert einem anderen, noch bestehenden Bild derselben Uebung: 23505, nichts geaendert
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('g2'), t.id('g1b')), '23505', 'neue ID = anderes bestehendes Bild -> id_in_use', 'id_in_use');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('g2'))), 1::bigint, 'g2 blieb (alles oder nichts)');
-- neue ID gehoert einer Uebung einer anderen Praxis: 42501, nichts geaendert
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('g2'), t.id('img_b1')), '42501', 'neue ID = Bild der Praxis B -> not_allowed', 'not_allowed');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('g2'))), 1::bigint, 'g2 blieb');

-- Wiederholung (gleiche IDs nach Erfolg): Erfolg ohne Wirkung, alter Pfad erneut
SELECT t.is(public.replace_exercise_image(t.id('g1'), t.id('g1b'), NULL, 9), t.image_path('practice_a', 'ex_a1', 'g1'), 'Wiederholung: Erfolg, alter Pfad erneut');
SELECT t.is(public.replace_exercise_image(t.id('g1'), t.id('g1b'), 'end', 1, 'anders'), t.image_path('practice_a', 'ex_a1', 'g1'), 'Wiederholung mit anderen Werten: ebenfalls ohne Wirkung');
SELECT t.is((SELECT kind || '/' || position FROM public.exercise_images WHERE id = t.id('g1b')), 'other/9', 'Wiederholung aendert nichts (kind, position)');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE exercise_id = %L', t.id('ex_a1'))), 4::bigint, 'nach Wiederholung weiter 4 Bilder');
-- Wiederholung gegen anderes Bild: neue ID gehoert einer ANDEREN Uebung derselben Praxis -> not_allowed (Uebung kommt aus der alten Zeile)
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id, position) VALUES (%L, %L, 0)', t.id('o2'), t.id('ex_a2')), 'Fixture: Bild o2 in Uebung A2');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('g2'), t.id('o2')), '42501', 'neue ID = Bild einer anderen Uebung der Praxis -> not_allowed', 'not_allowed');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id IN (%L, %L)', t.id('g2'), t.id('o2'))), 2::bigint, 'g2 und o2 blieben');
-- Wiederholung gegen fremde/unbekannte alte ID: kein Orakel. Fremde (Praxis B) und unbekannte alte ID werden identisch
-- beantwortet (Erfolg, Pfad aus eigener Praxis/Uebung der neuen Zeile + alter ID), solange die neue Zeile in der eigenen Praxis liegt
SELECT t.is(public.replace_exercise_image(t.id('img_b1'), t.id('g1b')), t.image_path('practice_a', 'ex_a1', 'img_b1'), 'Wiederholung mit fremder alter ID: Erfolg (wie unbekannt)');
SELECT t.is(public.replace_exercise_image(t.id('unk1'), t.id('g1b')), t.image_path('practice_a', 'ex_a1', 'unk1'), 'Wiederholung mit unbekannter alter ID: Erfolg (identisch)');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('img_b1'))), 0::bigint, '(fremdes Bild bleibt fuer A unsichtbar)');
-- fremde/unbekannte alte ID mit unbekannter oder fremder neuer ID: ebenfalls identisch not_allowed
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('img_b1'), t.id('unk2')), '42501', 'fremde alte ID, unbekannte neue -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('unk1'), t.id('unk2')), '42501', 'unbekannte alte ID, unbekannte neue -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('unk1'), t.id('img_b1')), '42501', 'unbekannte alte ID, neue = fremdes Bild -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('g2'), t.id('img_b1')), '42501', 'eigene alte ID, neue = fremdes Bild -> not_allowed', 'not_allowed');
-- Kollege derselben Praxis darf tauschen
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('SELECT public.replace_exercise_image(%L, %L)', t.id('g2'), t.id('g2b')), 'Kollege der Praxis tauscht');
SELECT t.is((SELECT created_by::text FROM public.exercise_images WHERE id = t.id('g2b')), t.id('phys_a2')::text, 'Ersteller der neuen Zeile = Kollege');

-- Fremde Praxis, Katalog, unbekannt: dieselbe Antwort (kein Orakel), nichts geaendert
SELECT t.as_user(t.id('phys_b1'));
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, gen_random_uuid())', t.id('g1b')), '42501', 'Physio B: Bild der Praxis A -> not_allowed', 'not_allowed');
SELECT t.throws('SELECT public.replace_exercise_image(gen_random_uuid(), gen_random_uuid())', '42501', 'unbekannte alte ID -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('g1b'), t.id('g1')), '42501', 'Physio B: fremde alte ID, unbekannte neue -> not_allowed', 'not_allowed');
-- Wiederholung gegen fremde Zeile: unbekannte alte ID, neue ID gehoert einer Zeile der Praxis A -> not_allowed (kein Erfolg, kein Pfad)
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('unk1'), t.id('g1b')), '42501', 'Physio B: Wiederholung gegen fremde Zeile -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.replace_exercise_image(gen_random_uuid(), %L)', t.id('img_a1')), '42501', 'Physio B: Wiederholung gegen img_a1 -> not_allowed', 'not_allowed');
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, %L)', t.id('img_b1'), t.id('g1b')), '42501', 'Physio B: eigene alte ID, neue = Zeile der Praxis A -> not_allowed', 'not_allowed');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('img_b1'))), 1::bigint, 'img_b1 (eigenes Bild von B) blieb');
-- Katalog-Bilder kann der Trigger t10 nicht anlegen (Fixture bei abgeschaltetem Trigger, wie T69)
SELECT t.as_admin();
ALTER TABLE public.exercise_images DISABLE TRIGGER t10_set_image_path;
INSERT INTO public.exercise_images (id, exercise_id, storage_path) VALUES (t.id('cat_img'), t.id('ex_cat1'), 'katalog/' || t.id('cat_img') || '.jpg');
ALTER TABLE public.exercise_images ENABLE TRIGGER t10_set_image_path;
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, gen_random_uuid())', t.id('cat_img')), '42501', 'Katalog-Bild -> not_allowed', 'not_allowed');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('cat_img'))), 1::bigint, 'Katalog-Bild blieb');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('img_b1'))), 0::bigint, '(Sicht Physio A: Bild der Praxis B unsichtbar)');
SELECT t.as_admin();
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE id = %L', t.id('img_b1'))), 1::bigint, 'img_b1 (Praxis B) blieb');
SELECT t.is(t.count(format('SELECT 1 FROM public.exercise_images WHERE exercise_id = %L', t.id('ex_a1'))), 4::bigint, 'Praxis A: weiter 4 Bilder');

-- Patient (gebunden), ungebundene Sitzung, anon
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, gen_random_uuid())', t.id('g1b')), '42501', 'Patient: not_allowed', 'not_allowed');
SELECT t.throws('SELECT public.replace_exercise_image(NULL, NULL)', '42501', 'Patient mit ungueltigen Werten: zuerst 42501', 'not_allowed');
SELECT t.as_user(t.id('anon_unbound'), true);
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, gen_random_uuid())', t.id('g1b')), '42501', 'ungebundene Sitzung: not_allowed', 'not_allowed');
SELECT t.as_anon();
SELECT t.throws(format('SELECT public.replace_exercise_image(%L, gen_random_uuid())', t.id('g1b')), '42501', 'anon: kein EXECUTE');

-- Rechteinventar dieser Funktion
SELECT t.as_admin();
SELECT t.ok(NOT has_function_privilege('anon', 'public.replace_exercise_image(uuid,uuid,text,integer,text)', 'EXECUTE'), 'kein EXECUTE fuer anon');
SELECT t.ok(has_function_privilege('authenticated', 'public.replace_exercise_image(uuid,uuid,text,integer,text)', 'EXECUTE'), 'EXECUTE fuer authenticated');
SELECT t.ok((SELECT prosecdef FROM pg_proc WHERE oid = 'public.replace_exercise_image(uuid,uuid,text,integer,text)'::regprocedure), 'SECURITY DEFINER');
SELECT t.ok((SELECT 'search_path=""' = ANY (proconfig) FROM pg_proc WHERE oid = 'public.replace_exercise_image(uuid,uuid,text,integer,text)'::regprocedure), 'search_path leer gesetzt');
