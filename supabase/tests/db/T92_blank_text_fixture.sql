-- DB-T92 blank_text_fixture (Plan F2-8 1.5; L5-Auflage 3): app.is_blank_text behandelt genau die Zeichen als Leerraum,
-- die kBlankCodeUnits in app/lib/logic/text_trim.dart nennt. Gemeinsame Quelle: fixtures/blank_text/blank_code_units.json
-- (Dart liest sie nur). Pruefungen: Fixture = Dart-Liste, jedes Zeichen allein leer, mit Text nicht leer,
-- und kein anderer Codepunkt der BMP ist leer.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
\set fx_blank `cat "$SUPABASE_DIR/tests/fixtures/blank_text/blank_code_units.json"`
\set dart_src `cat "$SUPABASE_DIR/../app/lib/logic/text_trim.dart"`
SELECT set_config('fx.blank', :'fx_blank', false), set_config('fx.dart', :'dart_src', false);
SELECT t.as_admin();
CREATE TABLE t.fx92 AS SELECT (v)::integer AS cp FROM jsonb_array_elements_text(current_setting('fx.blank')::jsonb -> 'code_points') v;
CREATE TABLE t.dart92 AS
  SELECT ('x' || lpad(m[1], 8, '0'))::bit(32)::integer AS cp
    FROM regexp_matches(substring(current_setting('fx.dart') from 'kBlankCodeUnits = <int>\{(.*?)\};'), '0x([0-9A-Fa-f]+)', 'g') m;
GRANT SELECT ON t.fx92, t.dart92 TO PUBLIC;
SELECT t.is((SELECT count(*) FROM t.dart92), (SELECT count(*) FROM t.fx92), 'Fixture und Dart-Liste: gleiche Anzahl');
SELECT t.is((SELECT count(*) FROM t.fx92 WHERE cp NOT IN (SELECT cp FROM t.dart92)), 0::bigint, 'Fixture enthaelt nichts, was Dart nicht kennt');
SELECT t.is((SELECT count(*) FROM t.dart92 WHERE cp NOT IN (SELECT cp FROM t.fx92)), 0::bigint, 'Dart enthaelt nichts, was die Fixture nicht kennt');
SELECT t.ok((SELECT count(*) FROM t.fx92) >= 31, 'Fixture hat mindestens 31 Zeichen');
SELECT t.is((SELECT count(*) FROM t.fx92 WHERE NOT app.is_blank_text(chr(cp))), 0::bigint, 'jedes Zeichen der Fixture allein ist leer');
SELECT t.is((SELECT count(*) FROM t.fx92 WHERE NOT app.is_blank_text(repeat(chr(cp), 5))), 0::bigint, 'jedes Zeichen mehrfach ist leer');
SELECT t.is((SELECT count(*) FROM t.fx92 WHERE app.is_blank_text('a' || chr(cp) || 'b') OR app.is_blank_text(chr(cp) || 'b') OR app.is_blank_text('a' || chr(cp))), 0::bigint, 'mit Text zusammen nie leer');
SELECT t.is((SELECT array_agg(i ORDER BY i) FROM generate_series(1, 65535) i
              WHERE i NOT BETWEEN 55296 AND 57343 AND app.is_blank_text(chr(i))),
            (SELECT array_agg(cp ORDER BY cp) FROM t.fx92), 'in der BMP ist genau die Fixture-Menge leer');
SELECT t.is(app.is_blank_text(NULL), true, 'NULL ist leer');
SELECT t.is(app.is_blank_text(''), true, 'leere Zeichenkette ist leer');
SELECT t.is(app.is_blank_text('x'), false, 'x ist nicht leer');
SELECT t.is(app.is_blank_text(E'\u00a0x\u00a0'), false, 'NBSP um Text ist nicht leer');
-- Wirkung in den Schreibwegen
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.throws(format('SELECT public.ask_physio(%L, %L)', gen_random_uuid(), E'\u3000\u2028'), '22023', 'ask_physio: ideographisch/Zeilentrenner -> invalid_text', 'invalid_text');
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('INSERT INTO public.practice_notes (id, patient_id, text) VALUES (%L, %L, %L)', gen_random_uuid(), t.id('pat_a1'), E'\u0085\u202f'), '22023', 'Notiz: NEL/NNBSP -> invalid_text', 'invalid_text');
SELECT t.throws(format('SELECT public.start_new_injury(%L, %L, (SELECT id FROM public.injuries WHERE patient_id = %L AND closed_on IS NULL), %L, NULL, %L)', t.id('pat_a1'), gen_random_uuid(), t.id('pat_a1'), E'\u1680\u205f', t.today()), '22023', 'start_new_injury: Name nur Leerraum -> injury_or_template_required', 'injury_or_template_required');
