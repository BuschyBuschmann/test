-- DB-T98 exercise_write_rules (Plan F2-9 1.2, L8, Entscheidungen 2026-12-22): Schreibregeln fuer exercises:
-- is_example, created_at, updated_at, created_by(_role) per INSERT nicht setzbar (Spalten-INSERT); Unicode-Leerraum
-- und Laengen (Name 100, Beschreibung 2000, Kurzanleitung 300, Material 10 Eintraege je 40 Zeichen, als Codepunkte);
-- updated_at setzt der Server (Client-Wert ueberschrieben, waechst auch bei stehender Uhr); Aenderung mit altem Wert
-- trifft 0 Zeilen (Konfliktschutz der App); Altdaten ueber der Grenze blockieren keine Aenderung anderer Spalten.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_user(t.id('phys_a1'));

-- nicht setzbare Spalten
SELECT t.throws(format('INSERT INTO public.exercises (id, practice_id, name, description, is_example) VALUES (%L, %L, ''X'', ''Y'', true)', gen_random_uuid(), t.id('practice_a')),
                '42501', 'is_example per INSERT nicht setzbar');
SELECT t.throws(format('INSERT INTO public.exercises (id, practice_id, name, description, created_at) VALUES (%L, %L, ''X'', ''Y'', ''2000-01-01'')', gen_random_uuid(), t.id('practice_a')),
                '42501', 'created_at per INSERT nicht setzbar');
SELECT t.throws(format('INSERT INTO public.exercises (id, practice_id, name, description, updated_at) VALUES (%L, %L, ''X'', ''Y'', ''2000-01-01'')', gen_random_uuid(), t.id('practice_a')),
                '42501', 'updated_at per INSERT nicht setzbar');
SELECT t.throws(format('INSERT INTO public.exercises (id, practice_id, name, description, created_by) VALUES (%L, %L, ''X'', ''Y'', %L)', gen_random_uuid(), t.id('practice_a'), t.id('phys_a2')),
                '42501', 'created_by per INSERT nicht setzbar');
SELECT t.throws(format('INSERT INTO public.exercises (id, practice_id, name, description, created_by_role) VALUES (%L, %L, ''X'', ''Y'', ''seed'')', gen_random_uuid(), t.id('practice_a')),
                '42501', 'created_by_role per INSERT nicht setzbar');
SELECT t.throws(format('UPDATE public.exercises SET is_example = true WHERE id = %L', t.id('ex_a1')), '42501', 'is_example per UPDATE nicht setzbar');
SELECT t.throws(format('UPDATE public.exercises SET created_at = ''2000-01-01'' WHERE id = %L', t.id('ex_a1')), '42501', 'created_at per UPDATE nicht setzbar');
SELECT t.lives(format('INSERT INTO public.exercises (id, practice_id, name, description) VALUES (%L, %L, ''Neu'', ''Normal'')', t.id('ex98'), t.id('practice_a')), 'normale Anlage');
SELECT t.is((SELECT is_example::text FROM public.exercises WHERE id = t.id('ex98')), 'false', 'is_example = false (Vorgabe)');
SELECT t.is((SELECT created_by_role FROM public.exercises WHERE id = t.id('ex98')), 'physio', 'created_by_role = physio (Trigger)');

-- Unicode-Leerraum (kBlankCodeUnits): Name, Beschreibung, Kurzanleitung
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description) VALUES (%L, %L, ''B'')', t.id('practice_a'), E'\u00a0\u3000\u2028'), '23514', 'Name nur NBSP/ideographisch/Zeilentrenner -> invalid_text', 'invalid_text');
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description) VALUES (%L, ''N'', %L)', t.id('practice_a'), E'\u200b\u2060\ufeff'), '23514', 'Beschreibung nur Nullbreiten-Zeichen -> invalid_text', 'invalid_text');
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description, short_instruction) VALUES (%L, ''N'', ''B'', %L)', t.id('practice_a'), E'\u0085\u202f'), '23514', 'Kurzanleitung nur NEL/NNBSP -> invalid_text', 'invalid_text');
SELECT t.throws(format('UPDATE public.exercises SET name = %L WHERE id = %L', E'\u00a0', t.id('ex98')), '23514', 'UPDATE Name nur NBSP -> invalid_text', 'invalid_text');
SELECT t.lives(format('INSERT INTO public.exercises (practice_id, name, description) VALUES (%L, %L, %L)', t.id('practice_a'), E'\u00a0Mit Text\u00a0', 'B'), 'NBSP um Text ist Inhalt');
-- NULL-Fall bleibt bei NOT NULL (23502), nicht beim Trigger
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name) VALUES (%L, ''N'')', t.id('practice_a')), '23502', 'fehlende Beschreibung weiter 23502');

-- Laengen (Codepunkte): Grenze ok, eins darueber nicht
SELECT t.lives(format('INSERT INTO public.exercises (practice_id, name, description, short_instruction) VALUES (%L, %L, %L, %L)',
                      t.id('practice_a'), repeat('a', 100), repeat('b', 2000), repeat('c', 300)), 'Grenzen 100/2000/300 werden angenommen');
SELECT t.lives(format('INSERT INTO public.exercises (practice_id, name, description) VALUES (%L, %L, ''B'')', t.id('practice_a'), repeat(E'\U0001F4AA', 100)),
               '100 Emoji (4-Byte-Zeichen) im Namen: Codepunkte zaehlen');
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description) VALUES (%L, %L, ''B'')', t.id('practice_a'), repeat('a', 101)), '23514', 'Name 101 -> text_too_long', 'text_too_long');
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description) VALUES (%L, ''N'', %L)', t.id('practice_a'), repeat('b', 2001)), '23514', 'Beschreibung 2001 -> text_too_long', 'text_too_long');
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description, short_instruction) VALUES (%L, ''N'', ''B'', %L)', t.id('practice_a'), repeat('c', 301)), '23514', 'Kurzanleitung 301 -> text_too_long', 'text_too_long');
SELECT t.throws(format('UPDATE public.exercises SET description = %L WHERE id = %L', repeat('b', 2001), t.id('ex98')), '23514', 'UPDATE Beschreibung 2001 -> text_too_long', 'text_too_long');
-- Material: hoechstens 10 Eintraege, je 40 Zeichen, nicht leer
SELECT t.lives(format('INSERT INTO public.exercises (practice_id, name, description, materials) VALUES (%L, ''N'', ''B'', %L)', t.id('practice_a'),
                      ARRAY(SELECT repeat('m', 40 - (i % 2)) FROM generate_series(1, 10) i)), '10 Materialien je hoechstens 40 Zeichen werden angenommen');
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description, materials) VALUES (%L, ''N'', ''B'', %L)', t.id('practice_a'),
                       ARRAY(SELECT 'm' || i FROM generate_series(1, 11) i)), '23514', '11 Materialien -> too_many_materials', 'too_many_materials');
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description, materials) VALUES (%L, ''N'', ''B'', %L)', t.id('practice_a'),
                       ARRAY[repeat('m', 41)]), '23514', 'Material mit 41 Zeichen -> text_too_long', 'text_too_long');
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description, materials) VALUES (%L, ''N'', ''B'', %L)', t.id('practice_a'),
                       ARRAY['Band', E'\u00a0']), '23514', 'leeres Material (NBSP) -> invalid_text', 'invalid_text');
SELECT t.throws(format('INSERT INTO public.exercises (practice_id, name, description, materials) VALUES (%L, ''N'', ''B'', ARRAY[''Band'', NULL])', t.id('practice_a')),
                '23514', 'NULL-Eintrag im Material weiter 23514 (CHECK)');
-- DETAIL nennt das Feld (PostgREST: details)
DO $$
DECLARE v_detail text;
BEGIN
  BEGIN
    INSERT INTO public.exercises (practice_id, name, description) VALUES (t.id('practice_a'), 'N', repeat('b', 2001));
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_detail = PG_EXCEPTION_DETAIL;
  END;
  PERFORM t.is(v_detail, 'description', 'Fehler nennt das Feld im DETAIL');
END $$;

-- updated_at serverseitig; Konfliktschutz
SELECT t.as_admin();
SELECT updated_at::text AS u0 FROM public.exercises WHERE id = t.id('ex98') \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('UPDATE public.exercises SET pause_sec = 30, updated_at = ''2000-01-01'' WHERE id = %L AND updated_at = %L', t.id('ex98'), :'u0'), 'Aenderung mit geladenem Wert und gesendetem updated_at');
SELECT t.ok((SELECT updated_at > :'u0'::timestamptz FROM public.exercises WHERE id = t.id('ex98')), 'updated_at ist gewachsen, Client-Wert 2000-01-01 ueberschrieben');
SELECT t.is(t.val(format('WITH u AS (UPDATE public.exercises SET pause_sec = 45 WHERE id = %L AND updated_at = %L RETURNING 1) SELECT count(*) FROM u', t.id('ex98'), :'u0')), '0',
            'zweite Aenderung mit dem alten Wert trifft 0 Zeilen (Konflikt)');
SELECT t.is((SELECT pause_sec::text FROM public.exercises WHERE id = t.id('ex98')), '30', 'dabei nichts ueberschrieben');
-- stehende Uhr: der Wert waechst trotzdem
SELECT t.as_admin();
SELECT t.set_clock('2000-01-01T00:00:00Z');
SELECT updated_at::text AS u1 FROM public.exercises WHERE id = t.id('ex98') \gset
\o /dev/null
SELECT t.as_user(t.id('phys_a1'));
SELECT t.lives(format('UPDATE public.exercises SET pause_sec = 31 WHERE id = %L', t.id('ex98')), 'Aenderung bei stehender Uhr');
SELECT t.ok((SELECT updated_at > :'u1'::timestamptz FROM public.exercises WHERE id = t.id('ex98')), 'updated_at waechst auch bei stehender Uhr');
SELECT t.as_admin();
SELECT t.reset_clock();

-- Altdaten ueber der Grenze: eine Aenderung anderer Spalten bleibt moeglich, der Text selbst nicht ohne Kuerzung
ALTER TABLE public.exercises DISABLE TRIGGER t20_check_exercise;
UPDATE public.exercises SET description = repeat('l', 2500), name = repeat('n', 150) WHERE id = t.id('ex98');
ALTER TABLE public.exercises ENABLE TRIGGER t20_check_exercise;
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('UPDATE public.exercises SET pause_sec = 50 WHERE id = %L', t.id('ex98')), 'Altdaten ueber der Grenze: andere Spalte aenderbar');
SELECT t.throws(format('UPDATE public.exercises SET description = %L WHERE id = %L', repeat('m', 2400), t.id('ex98')), '23514', 'Altdaten: geaenderte Beschreibung ueber der Grenze -> text_too_long', 'text_too_long');
SELECT t.lives(format('UPDATE public.exercises SET description = %L, name = %L WHERE id = %L', repeat('k', 2000), repeat('n', 100), t.id('ex98')), 'gekuerzt: Aenderung moeglich');
-- Altdaten auch fuer Kurzanleitung und Material: tatsaechlich ungueltiger Altwert, andere Spalten und unveraenderte Werte bleiben moeglich
SELECT t.as_admin();
ALTER TABLE public.exercises DISABLE TRIGGER t20_check_exercise;
UPDATE public.exercises SET short_instruction = repeat('s', 400), materials = ARRAY['a','b','c','d','e','f','g','h','i','j','k', repeat('m', 50)] WHERE id = t.id('ex98');
ALTER TABLE public.exercises ENABLE TRIGGER t20_check_exercise;
SELECT t.is((SELECT char_length(short_instruction) || '/' || cardinality(materials) FROM public.exercises WHERE id = t.id('ex98')), '400/12', 'Fixture: Kurzanleitung 400 Zeichen, 12 Materialien (eines mit 50 Zeichen)');
SELECT t.as_user(t.id('phys_a2'));
SELECT t.lives(format('UPDATE public.exercises SET pause_sec = 55 WHERE id = %L', t.id('ex98')), 'Altdaten Kurzanleitung/Material: andere Spalten aenderbar');
SELECT t.lives(format('UPDATE public.exercises SET short_instruction = short_instruction, materials = materials WHERE id = %L', t.id('ex98')), 'Altwerte unveraendert gesetzt: kein Fehler');
SELECT t.throws(format('UPDATE public.exercises SET short_instruction = %L WHERE id = %L', repeat('t', 350), t.id('ex98')), '23514', 'Altwert 400: geaenderte Kurzanleitung ueber der Grenze -> text_too_long', 'text_too_long');
SELECT t.throws(format('UPDATE public.exercises SET materials = ARRAY[''a'',''b'',''c'',''d'',''e'',''f'',''g'',''h'',''i'',''j'',''k''] WHERE id = %L', t.id('ex98')), '23514', 'Altwert 12 Materialien: geaenderte Liste mit 11 -> too_many_materials', 'too_many_materials');
SELECT t.throws(format('UPDATE public.exercises SET materials = ARRAY[%L] WHERE id = %L', repeat('m', 41), t.id('ex98')), '23514', 'geaendertes Material mit 41 Zeichen -> text_too_long', 'text_too_long');
SELECT t.lives(format('UPDATE public.exercises SET short_instruction = %L, materials = ARRAY[''Band'', ''Matte''] WHERE id = %L', repeat('s', 300), t.id('ex98')), 'gekuerzt (300 Zeichen, 2 Materialien): Aenderung moeglich');
-- Trigger-Eigenschaften
SELECT t.as_admin();
SELECT t.ok((SELECT count(*) FROM pg_trigger WHERE tgrelid = 'public.exercises'::regclass AND tgname IN ('t20_check_exercise', 't40_touch_updated_at') AND tgenabled = 'O') = 2,
            'Trigger t20_check_exercise und t40_touch_updated_at aktiv');
SELECT t.ok((SELECT bool_and(p.prosecdef AND 'search_path=""' = ANY (p.proconfig)) FROM pg_proc p WHERE p.proname IN ('check_exercise', 'touch_exercise') AND p.pronamespace = 'app'::regnamespace),
            'Trigger-Funktionen sind Definer mit search_path = ''''');
SELECT t.ok(NOT has_function_privilege('authenticated', 'app.check_exercise()'::regprocedure, 'EXECUTE')
            AND NOT has_function_privilege('authenticated', 'app.touch_exercise()'::regprocedure, 'EXECUTE'), 'kein EXECUTE fuer authenticated');
-- auch privilegierte Sitzungen (Seed) sind nicht ausgenommen
SELECT t.as_service();
SELECT t.throws(format('INSERT INTO public.exercises (id, practice_id, name, description, created_by_role) VALUES (%L, %L, %L, ''B'', ''seed'')', gen_random_uuid(), t.id('practice_a'), repeat('a', 101)),
                '23514', 'Seed-Sitzung: Name 101 -> text_too_long', 'text_too_long');
SELECT t.lives(format('INSERT INTO public.exercises (id, practice_id, name, description, is_example, created_by_role) VALUES (%L, NULL, ''Katalog'', ''B'', true, ''seed'')', gen_random_uuid()),
               'Seed darf is_example setzen (Katalog)');
