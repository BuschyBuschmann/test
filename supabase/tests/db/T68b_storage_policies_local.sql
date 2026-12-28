-- DB-T68b storage_policies_local (Plan F2-9 1.4 und 1.6, L8): Policies des Buckets exercise-images gegen die lokale
-- Nachbildung von storage.objects (tests/shim) oder die echten Tabellen (stack/run_stack.sh). Bucket privat, 5 MiB, nur image/jpeg. Matrix: Physio beider Praxen,
-- Patient (Plan-Uebung aktiv/vorbereitet, nicht im Plan, alter Plan, ohne Zeile, inaktiv), ungebundene Sitzung, anon;
-- kaputte Pfade; Objekt ohne Zeile (Waise); kein Zugriff auf andere Buckets; kein UPDATE.
-- NICHT nachgebildet (nur am Stack, DB-T68 in tests/stack): Storage-API, Rechtepruefung des Dienstes, Groessen- und
-- Typgrenzen, signierte/oeffentliche URLs, Caching, die echte Migrationsrolle.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_admin();

-- Bucket
SELECT t.is((SELECT public::text FROM storage.buckets WHERE id = 'exercise-images'), 'false', 'Bucket exercise-images ist nicht oeffentlich');
SELECT t.is((SELECT file_size_limit FROM storage.buckets WHERE id = 'exercise-images'), 5242880::bigint, 'Bucket: Ablage hoechstens 5 MiB');
SELECT t.is((SELECT allowed_mime_types FROM storage.buckets WHERE id = 'exercise-images'), ARRAY['image/jpeg'], 'Bucket: nur image/jpeg (die App kodiert neu)');
SELECT t.is((SELECT count(*) FROM pg_policies WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname LIKE 'exercise_images_objects_%'), 3::bigint, 'drei Policies (SELECT, INSERT, DELETE)');
SELECT t.is((SELECT string_agg(cmd, ',' ORDER BY cmd) FROM pg_policies WHERE schemaname = 'storage' AND policyname LIKE 'exercise_images_objects_%'), 'DELETE,INSERT,SELECT', 'kein UPDATE, kein ALL');
SELECT t.is((SELECT string_agg(DISTINCT array_to_string(roles, ','), ';') FROM pg_policies WHERE schemaname = 'storage' AND policyname LIKE 'exercise_images_objects_%'), 'authenticated', 'alle Policies nur fuer authenticated');
SELECT t.is((SELECT relrowsecurity::text FROM pg_class WHERE oid = 'storage.objects'::regclass), 'true', 'RLS auf storage.objects an');
-- Policy-Text: jede Policy bindet an den Bucket (bucket_id = 'exercise-images'); sonst gaelte sie fuer fremde Buckets
SELECT t.ok((SELECT qual ~ 'bucket_id = ''exercise-images''::text' AND qual ~ 'can_read_exercise_image' FROM pg_policies WHERE schemaname = 'storage' AND policyname = 'exercise_images_objects_select'), 'SELECT-Policy: bucket_id und can_read_exercise_image im Ausdruck');
SELECT t.ok((SELECT with_check ~ 'bucket_id = ''exercise-images''::text' AND with_check ~ 'can_write_exercise_image' FROM pg_policies WHERE schemaname = 'storage' AND policyname = 'exercise_images_objects_insert'), 'INSERT-Policy: bucket_id und can_write_exercise_image im Ausdruck');
SELECT t.ok((SELECT qual ~ 'bucket_id = ''exercise-images''::text' AND qual ~ 'can_delete_exercise_image' FROM pg_policies WHERE schemaname = 'storage' AND policyname = 'exercise_images_objects_delete'), 'DELETE-Policy: bucket_id und can_delete_exercise_image im Ausdruck');

-- Zweiter Lauf der Migration setzt den Bucket wieder auf die Sollwerte (privat, 5 MiB, nur JPEG), auch wenn er veraendert wurde
UPDATE storage.buckets SET public = true, file_size_limit = 1, allowed_mime_types = ARRAY['image/png'] WHERE id = 'exercise-images';
SELECT t.is((SELECT public::text FROM storage.buckets WHERE id = 'exercise-images'), 'true', 'Fixture: Bucket absichtlich oeffentlich gemacht');
\getenv t_supabase_dir SUPABASE_DIR
\i :t_supabase_dir/migrations/20261016001200_12_baukasten_storage.sql
SELECT t.as_admin();
SELECT t.is((SELECT public::text FROM storage.buckets WHERE id = 'exercise-images'), 'false', 'Migration erneut: Bucket wieder privat');
SELECT t.is((SELECT file_size_limit FROM storage.buckets WHERE id = 'exercise-images'), 5242880::bigint, 'Migration erneut: 5 MiB');
SELECT t.is((SELECT allowed_mime_types FROM storage.buckets WHERE id = 'exercise-images'), ARRAY['image/jpeg'], 'Migration erneut: nur image/jpeg');
SELECT t.is((SELECT count(*) FROM pg_policies WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname LIKE 'exercise_images_objects_%'), 3::bigint, 'Migration erneut: weiter genau drei Policies');

-- Objekte (als Admin, wie es der Storage-Dienst nach dem Upload tut)
INSERT INTO storage.buckets (id, name, public) VALUES ('misc', 'misc', false);
INSERT INTO storage.objects (bucket_id, name) VALUES
  ('exercise-images', t.image_path('practice_a', 'ex_a1', 'img_a1')),          -- Bild mit Zeile, Praxis A, Uebung in Claras Plan
  ('exercise-images', t.image_path('practice_a', 'ex_a1', 'img_orphan')),      -- Waise: Datei ohne Zeile
  ('exercise-images', t.image_path('practice_b', 'ex_b1', 'img_b1')),          -- Praxis B, Dora hat ex_b1
  ('misc',            t.image_path('practice_a', 'ex_a1', 'img_a1'));          -- gleicher Name in anderem Bucket
CREATE TEMP TABLE p (k text PRIMARY KEY, path text);
INSERT INTO p VALUES ('a1', t.image_path('practice_a', 'ex_a1', 'img_a1')), ('orphan', t.image_path('practice_a', 'ex_a1', 'img_orphan')),
  ('b1', t.image_path('practice_b', 'ex_b1', 'img_b1')),
  ('new_a', t.image_path('practice_a', 'ex_a1', 'img_new')),
  ('new_a2', t.image_path('practice_a', 'ex_a2', 'img_new2')),
  ('cat', t.image_path('practice_a', 'ex_cat1', 'img_cat')),                      -- Katalog-Uebung unter Praxis A
  ('foreign_ex', t.image_path('practice_a', 'ex_b1', 'img_fx')),                  -- Uebung der Praxis B unter Praxis A
  ('b_new', t.image_path('practice_b', 'ex_b1', 'img_bnew')),
  ('unknown_ex', t.image_path('practice_a', 'ex_unbekannt', 'img_u'));
GRANT SELECT ON p TO PUBLIC;
-- Pruefabfrage "Dateien ohne Bildzeile" (supabase/tests/README.md, Plan 4.4): findet die Waise und die Datei einer geloeschten Uebung
BEGIN;
INSERT INTO storage.objects (bucket_id, name) VALUES ('exercise-images', t.image_path('practice_a', 'ex_geloescht', 'img_gone'));
SELECT t.is((SELECT string_agg(q.exercise_exists::text, ',' ORDER BY q.name) FROM (
  SELECT o.name,
         EXISTS (SELECT 1 FROM public.exercises e WHERE e.id::text = split_part(o.name, '/', 2)) AS exercise_exists
    FROM storage.objects o
   WHERE o.bucket_id = 'exercise-images'
     AND NOT EXISTS (SELECT 1 FROM public.exercise_images ei WHERE ei.storage_path = o.name)) q),
  (SELECT string_agg(x.e::text, ',' ORDER BY x.n) FROM (VALUES (t.image_path('practice_a', 'ex_a1', 'img_orphan'), true),
                                                              (t.image_path('practice_a', 'ex_geloescht', 'img_gone'), false)) x(n, e)),
  'Pruefabfrage: genau die Waise (Uebung vorhanden) und die Datei der geloeschten Uebung');
ROLLBACK;
-- Hilfsabfragen: Anzahl sichtbarer Objekte
CREATE OR REPLACE FUNCTION t.visible(p_bucket text DEFAULT 'exercise-images') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT coalesce(string_agg(p.k, ',' ORDER BY p.k), '') FROM storage.objects o JOIN p ON p.path = o.name WHERE o.bucket_id = p_bucket
$$;
GRANT EXECUTE ON FUNCTION t.visible(text) TO PUBLIC;

-- Physio A1: Praxis A (mit Waise), nichts von B, nichts aus anderen Buckets
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.visible(), 'a1,orphan', 'Physio A1 sieht die Dateien der Praxis A (auch die Waise), nicht B');
SELECT t.is(t.visible('misc'), '', 'Physio A1 sieht den anderen Bucket nicht');
SELECT t.is(t.count('SELECT 1 FROM storage.objects'), 2::bigint, 'insgesamt genau zwei Objekte sichtbar');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.is(t.visible(), 'a1,orphan', 'Kollege A2 ebenso');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.visible(), 'b1', 'Physio B sieht nur seine Datei');

-- Physio A1: schreiben
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''new_a'''), 'INSERT eigene Praxis, eigene Uebung');
SELECT t.lives(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''new_a2'''), 'INSERT eigene Praxis, andere eigene Uebung (auch ohne Bildzeile)');
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''b_new'''), '42501', 'INSERT in den Pfad der Praxis B verweigert');
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''cat'''), '42501', 'INSERT fuer Katalog-Uebung verweigert');
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''foreign_ex'''), '42501', 'INSERT unter eigener Praxis mit Uebung der Praxis B verweigert');
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''unknown_ex'''), '42501', 'INSERT fuer unbekannte Uebung verweigert');
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''misc'', path FROM p WHERE k = ''new_a'' AND false UNION ALL SELECT ''misc'', %L', t.image_path('practice_a', 'ex_a1', 'img_m')), '42501', 'INSERT in anderen Bucket verweigert (keine Policy)');
-- Pfad der Praxis B mit Uebung der Praxis A (jede Bedingung allein muss genuegen)
SELECT t.is(app.can_write_exercise_image(t.image_path('practice_b', 'ex_a1', 'img_x1')), false, 'Schreiben: Pfad Praxis B mit eigener Uebung -> false');
SELECT t.is(app.can_delete_exercise_image(t.image_path('practice_b', 'ex_b1', 'img_b1')), false, 'Loeschen: Pfad der Praxis B -> false (Funktion allein, ohne Hilfe der SELECT-Policy)');
SELECT t.is(app.can_delete_exercise_image(t.image_path('practice_a', 'ex_gibt_es_nicht', 'img_x2')), true, 'Loeschen: eigene Praxis, Uebung muss nicht existieren -> true');
SELECT t.is(app.can_read_exercise_image(t.image_path('practice_b', 'ex_b1', 'img_b1')), false, 'Lesen: Pfad der Praxis B -> false');
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) VALUES (''exercise-images'', %L)', t.image_path('practice_b', 'ex_a1', 'img_x1')), '42501', 'INSERT Pfad Praxis B mit Uebung der Praxis A verweigert');
-- kaputte Pfade
DO $$
DECLARE v_good text := t.image_path('practice_a', 'ex_a1', 'img_ok');
        -- Nur am echten Stack: BEFORE-INSERT-Trigger des Storage-Dienstes, laeuft vor der Policy
        v_trigger boolean := EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid = 'storage.objects'::regclass AND NOT tgisinternal
                                        AND tgname = 'objects_insert_create_prefix');
        v_state text;
        v_pa text := t.id('practice_a')::text; v_ex text := t.id('ex_a1')::text; v_img text := t.id('img_k')::text; v_bad text;
BEGIN
  FOREACH v_bad IN ARRAY ARRAY[
    'foo', '', v_pa, v_pa || '/' || v_ex, v_pa || '/' || v_ex || '/' || v_img,                 -- zu kurz, ohne Endung
    v_pa || '/' || v_ex || '/' || v_img || '.png', v_pa || '/' || v_ex || '/' || v_img || '.JPG',
    v_pa || '/' || v_ex || '/' || v_img || '.jpg/', v_pa || '/' || v_ex || '/' || v_img || '.jpg/x',
    '/' || v_pa || '/' || v_ex || '/' || v_img || '.jpg', v_pa || '//' || v_img || '.jpg',
    upper(v_pa) || '/' || v_ex || '/' || v_img || '.jpg',                                       -- Grossbuchstaben
    v_pa || '/' || v_ex || '/' || v_img || E'.jpg\n', v_pa || '/' || v_ex || '/' || v_img || '.jpg ',
    '../' || v_pa || '/' || v_ex || '/' || v_img || '.jpg', 'x/' || v_pa || '/' || v_ex || '/' || v_img || '.jpg',
    v_pa || '/' || v_ex || '/' || 'not-a-uuid' || '.jpg', replace(v_good, '-', '')
  ] LOOP
    -- Pfade mit leerem Teil ('', fuehrendes '/', '//', Ende '/'): der Prefix-Trigger des Storage-Dienstes scheitert daran vor
    -- der Policy mit 22004 bzw. 23502. Auch das ist eine Ablehnung; fuer alle anderen Pfade und ohne Trigger gilt nur 42501.
    v_state := '42501';
    IF v_trigger AND (v_bad = '' OR '' = ANY (string_to_array(v_bad, '/'))) THEN
      BEGIN
        EXECUTE format('INSERT INTO storage.objects (bucket_id, name) VALUES (''exercise-images'', %L)', v_bad);
      EXCEPTION WHEN null_value_not_allowed OR not_null_violation THEN v_state := SQLSTATE;   -- 22004, 23502
                WHEN insufficient_privilege THEN NULL;
      END;
    END IF;
    PERFORM t.throws(format('INSERT INTO storage.objects (bucket_id, name) VALUES (''exercise-images'', %L)', v_bad), v_state,
                     format('kaputter Pfad %L: INSERT verweigert', v_bad));
    PERFORM t.is(app.can_read_exercise_image(v_bad), false, format('kaputter Pfad %L: Lesen = false (keine Ausnahme)', v_bad));
    PERFORM t.is(app.can_delete_exercise_image(v_bad), false, format('kaputter Pfad %L: Loeschen = false', v_bad));
  END LOOP;
  PERFORM t.is(app.can_read_exercise_image(NULL), false, 'Pfad NULL: Lesen = false');
  PERFORM t.is(app.can_write_exercise_image(NULL), false, 'Pfad NULL: Schreiben = false');
  PERFORM t.is(app.can_delete_exercise_image(NULL), false, 'Pfad NULL: Loeschen = false');
END $$;
-- UPDATE: niemand (Bilder sind unveraenderlich)
SELECT t.is(t.val(format('WITH u AS (UPDATE storage.objects SET name = %L WHERE bucket_id = ''exercise-images'' AND name = %L RETURNING 1) SELECT count(*) FROM u',
                         t.image_path('practice_a', 'ex_a1', 'img_umbenannt'), t.image_path('practice_a', 'ex_a1', 'img_a1'))), '0', 'UPDATE (Umbenennen) trifft 0 Zeilen');
SELECT t.is(t.val(format('WITH u AS (UPDATE storage.objects SET metadata = ''{}'' WHERE bucket_id = ''exercise-images'' RETURNING 1) SELECT count(*) FROM u')), '0', 'UPDATE (Metadaten) trifft 0 Zeilen');
-- Loeschen: eigene Praxis (auch Waise), fremde nicht
SELECT t.is(t.val(format('WITH d AS (DELETE FROM storage.objects WHERE bucket_id = ''exercise-images'' AND name IN (SELECT path FROM p WHERE k = ''orphan'') RETURNING 1) SELECT count(*) FROM d')), '1', 'Waise der eigenen Praxis loeschbar');
SELECT t.is(t.val(format('WITH d AS (DELETE FROM storage.objects WHERE bucket_id = ''exercise-images'' AND name IN (SELECT path FROM p WHERE k = ''b1'') RETURNING 1) SELECT count(*) FROM d')), '0', 'Datei der Praxis B nicht loeschbar');
SELECT t.is(t.val(format('WITH d AS (DELETE FROM storage.objects WHERE bucket_id = ''misc'' RETURNING 1) SELECT count(*) FROM d')), '0', 'anderer Bucket nicht loeschbar');
SELECT t.as_user(t.id('phys_b1'));
SELECT t.is(t.val(format('WITH d AS (DELETE FROM storage.objects WHERE bucket_id = ''exercise-images'' AND name IN (SELECT path FROM p WHERE k IN (''a1'', ''new_a'')) RETURNING 1) SELECT count(*) FROM d')), '0', 'Physio B loescht keine Dateien der Praxis A');
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''new_a'''), '42501', 'Physio B: INSERT in Pfad der Praxis A verweigert');
SELECT t.lives(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''b_new'''), 'Physio B: INSERT in der eigenen Praxis');

-- Patient: nur Datei MIT Zeile, deren Uebung im aktuellen Plan steht
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(t.visible(), 'a1', 'Clara (ex_a1 im Plan): sieht die Datei mit Zeile, nicht die Waise, nicht B');
SELECT t.is(t.visible('misc'), '', 'Clara: anderer Bucket nichts');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.visible(), '', 'Anna (ex_a1 nicht im Plan): sieht nichts');
SELECT t.as_user(t.id('anon_b1'), true);
SELECT t.is(t.visible(), 'b1', 'Dora (ex_b1 im Plan): nur die Datei der eigenen Praxis');
-- Schreiben und Loeschen als Patient
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''new_a'''), '42501', 'Patient: INSERT verweigert');
SELECT t.is(t.val(format('WITH d AS (DELETE FROM storage.objects WHERE bucket_id = ''exercise-images'' RETURNING 1) SELECT count(*) FROM d')), '0', 'Patient: DELETE trifft 0 Zeilen');
SELECT t.is(t.val(format('WITH u AS (UPDATE storage.objects SET name = name RETURNING 1) SELECT count(*) FROM u')), '0', 'Patient: UPDATE trifft 0 Zeilen');

-- Zuweisung macht die Datei sichtbar: aktiv und vorbereitet; Zeile entfernen macht sie wieder unsichtbar
SELECT t.as_admin();
\o
SELECT ph.id AS ph_a1_1 FROM public.phases ph JOIN public.plans pl ON pl.id = ph.plan_id WHERE pl.patient_id = t.id('pat_a1') AND ph.position = 0 \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.assign_exercise(%L, %L::jsonb)', t.id('ex_a1'), jsonb_build_array(
  jsonb_build_object('item_id', t.id('i68_a1'), 'patient_id', t.id('pat_a1'), 'phase_id', :'ph_a1_1', 'release', 'prepared', 'release_on', '2030-01-01'))), 'ex_a1 vorbereitet an Anna zugewiesen');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.visible(), 'a1', 'Anna: vorbereitete Plan-Uebung genuegt (kein Datumsbezug)');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.val(format('WITH d AS (DELETE FROM public.exercise_images WHERE id = %L RETURNING 1) SELECT count(*) FROM d', t.id('img_a1'))), '1', 'Bildzeile entfernt (Datei noch da)');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.visible(), '', 'Anna: Datei ohne Zeile ist sofort unsichtbar');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(t.visible(), '', 'Clara: ebenso');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.visible(), 'a1,new_a,new_a2', 'Physio sieht die Datei weiterhin (zum Loeschen)');
-- Zeile wieder anlegen (neuer Eintrag, gleicher Pfad): Datei sichtbar fuer Berechtigte
SELECT t.lives(format('INSERT INTO public.exercise_images (id, exercise_id) VALUES (%L, %L)', t.id('img_a1'), t.id('ex_a1')), 'Zeile mit gleicher ID wieder angelegt');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.visible(), 'a1', 'Anna: Datei wieder sichtbar');

-- alter Plan: Verletzungswechsel bei Anna -> Plan ohne ex_a1
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('SELECT public.start_new_injury(%L, %L, (SELECT id FROM public.injuries WHERE patient_id = %L AND closed_on IS NULL), ''Neu'', NULL, %L)',
                      t.id('pat_a1'), t.id('inj68'), t.id('pat_a1'), t.today()), 'Verletzungswechsel bei Anna');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.is(t.visible(), '', 'Anna: Uebung nur im alten Plan -> Datei unsichtbar');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.is(t.visible(), 'a1,new_a,new_a2', 'Physio liest weiter');

-- inaktive Patienten: kein Zugriff
SELECT t.as_admin();
UPDATE public.patients SET status = 'deleting' WHERE id = t.id('pat_a3');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(t.visible(), '', 'Clara im Status deleting: nichts');
SELECT t.as_admin();
UPDATE public.patients SET status = 'active' WHERE id = t.id('pat_a3');
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.is(t.visible(), 'a1', 'Clara wieder aktiv: sichtbar');
SELECT t.is(public.delete_my_data(), 'ok', 'Clara loescht ihre Daten');
SELECT t.is(t.visible(), '', 'nach delete_my_data (Bindung weg): nichts');

-- ungebundene anonyme Sitzung und anon
SELECT t.as_admin();
INSERT INTO auth.users (id, is_anonymous) VALUES (t.id('anon_unbound'), true);
SELECT t.as_user(t.id('anon_unbound'), true);
SELECT t.is(t.visible(), '', 'ungebundene Sitzung: nichts');
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''new_a'''), '42501', 'ungebunden: INSERT verweigert');
SELECT t.is(t.val(format('WITH d AS (DELETE FROM storage.objects RETURNING 1) SELECT count(*) FROM d')), '0', 'ungebunden: DELETE 0 Zeilen');
SELECT t.as_anon();
SELECT t.is(t.count('SELECT 1 FROM storage.objects'), 0::bigint, 'anon: 0 Objekte');
SELECT t.throws(format('INSERT INTO storage.objects (bucket_id, name) SELECT ''exercise-images'', path FROM p WHERE k = ''new_a'''), '42501', 'anon: INSERT verweigert');
SELECT t.is(t.val('WITH d AS (DELETE FROM storage.objects RETURNING 1) SELECT count(*) FROM d'), '0', 'anon: DELETE 0 Zeilen');
SELECT t.is(t.count('SELECT 1 FROM storage.buckets'), 0::bigint, 'anon: Buckets nicht lesbar (RLS ohne Policy)');
-- Die Hilfsfunktionen fuer anon nicht ausfuehrbar
SELECT t.throws('SELECT app.can_read_exercise_image(''x'')', '42501', 'anon: can_read_exercise_image nicht ausfuehrbar');
SELECT t.as_admin();
SELECT t.ok(NOT has_function_privilege('authenticated', 'app.exercise_image_path_ids(text)'::regprocedure, 'EXECUTE'), 'exercise_image_path_ids: intern, ohne EXECUTE');
SELECT t.is((SELECT count(*) FROM storage.objects WHERE bucket_id = 'exercise-images'), 5::bigint, 'Endbestand: 3 Ausgangsdateien + 3 erlaubte Uploads - 1 geloeschte Waise = 5 (alle verweigerten Zugriffe haben nichts veraendert)');
