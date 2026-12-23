-- L8 / Migration 12 (F2-9a): Uebungs-Baukasten mit Bildern: Haertung von exercises, Tabelle exercise_images
-- (Alt-Text, Server-Pfad, Bildgrenze), Bucket exercise-images samt Policies auf storage.objects und
-- public.assign_exercise (alles oder nichts, Wiederholung, Fehler je Patient) und public.replace_exercise_image
-- (atomarer Bildtausch, Abschnitt 5; Nutzerentscheidung Option B)
-- (Plan F2-9, Abschnitt 1; Plan Ausschnitt 2 v2.3, 6.2, 6.11, 6.13; Brief-Ergaenzung 8, E-V3-12).
-- Idempotent (IF NOT EXISTS, CREATE OR REPLACE, DROP POLICY/TRIGGER IF EXISTS, REVOKE/GRANT wiederholbar,
-- Bucket per ON CONFLICT). Migrationen 01 bis 11 bleiben unveraendert.
--
-- Fehlercodes (Meldungstext = Code fuer die App):
--   42501  not_allowed (Aufrufer; Uebung/Patient fremder Praxis; unbekannte und fremde IDs gleich beantwortet)
--   22023  invalid_payload (Form von p_assignments), invalid_release, invalid_value (je Patient, assign_exercise)
--   P0001  foreign_id (Uebung/Positions-ID/Phase), plan_closed, no_phase (je Patient, assign_exercise),
--          image_limit (exercise_images)
--   23514  invalid_text, text_too_long, too_many_materials (exercises, exercise_images.alt_text)
--
-- Entscheidungen des Nutzers (fuer diese Migration massgeblich, gelten vor dem Plantext):
--   * hoechstens 4 Bilder je Uebung (nicht 6)
--   * Name 100, Beschreibung 2000, Kurzanleitung 300 Zeichen; Material hoechstens 10 Eintraege je 40 Zeichen
--     (Brief-Ergaenzung 8, offene Entscheidung 9, Empfehlung, mit dem Brief freigegeben)
--   * optionale Bildbeschreibung alt_text je Bild, hoechstens 200 Zeichen
--   * Bilder werden vor dem Upload verkleinert und als JPEG neu kodiert: der Bucket erlaubt nur image/jpeg
--     (Ablage 5 MiB; Eingangsgrenze 20 MB / 50 Megapixel gilt nur im Client)
--   * Uebungen bearbeiten ja, in der Oberflaeche loeschen nein (das Recht fuer ungenutzte Uebungen bleibt)
--
-- Annahmen dieser Migration (im Rueckmeldungsblock des Pakets einzeln genannt):
--   A1  Zeichen werden als Codepunkte gezaehlt (char_length), nicht als UTF-16-Einheiten; die App zaehlt gleich oder
--       strenger (Dart-length zaehlt UTF-16 und ist damit nie lockerer).
--   A2  Beim UPDATE einer Uebung werden Texte nur geprueft, wenn sie sich aendern (Altdaten ueber der Grenze
--       blockieren keine Aenderung anderer Spalten).
--   A3  assign_exercise wertet die Wiederholung je Element aus (eine schon vorhandene item_id wird uebersprungen,
--       die uebrigen Elemente werden normal verarbeitet); der Plan sprach von "mindestens einer".

-- ---------------------------------------------------------------------------
-- Voraussetzung: Supabase Storage (Schema storage). Lokal bildet tests/shim/supabase_roles.sql es nach.
-- ---------------------------------------------------------------------------
DO $$
BEGIN
  IF pg_catalog.to_regclass('storage.objects') IS NULL OR pg_catalog.to_regclass('storage.buckets') IS NULL THEN
    RAISE EXCEPTION 'storage_missing: Schema storage (Supabase Storage) ist nicht vorhanden' USING ERRCODE = '55000';
  END IF;
END
$$;

-- ---------------------------------------------------------------------------
-- 1. exercises: Spalten-INSERT, Textpruefung, updated_at serverseitig
-- ---------------------------------------------------------------------------
-- Vorher galt INSERT auf alle Spalten: is_example und created_at waren faelschbar (Plan 1.2). Tabellenrecht
-- entziehen (das entzieht auch Spaltenrechte), dann gezielt vergeben. created_by/created_by_role setzt Trigger t30.
REVOKE INSERT ON public.exercises FROM authenticated;
GRANT INSERT (id, practice_id, name, description, default_sets, default_reps, default_duration_sec,
              default_weight_kg, pause_sec, materials, locations, short_instruction)
  ON public.exercises TO authenticated;

-- Texte: nur Unicode-Leerraum (app.is_blank_text, Migration 11) und Laengen. NULL laesst der Trigger durch
-- (NOT NULL meldet 23502, wie bisher). Privilegierte Sitzungen (Seed) sind nicht ausgenommen.
CREATE OR REPLACE FUNCTION app.check_exercise() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_m text;
BEGIN
  IF NEW.name IS NOT NULL AND (TG_OP = 'INSERT' OR NEW.name IS DISTINCT FROM OLD.name) THEN
    IF app.is_blank_text(NEW.name) THEN
      RAISE EXCEPTION 'invalid_text' USING ERRCODE = '23514', DETAIL = 'name';
    END IF;
    IF pg_catalog.char_length(NEW.name) > 100 THEN
      RAISE EXCEPTION 'text_too_long' USING ERRCODE = '23514', DETAIL = 'name';
    END IF;
  END IF;
  IF NEW.description IS NOT NULL AND (TG_OP = 'INSERT' OR NEW.description IS DISTINCT FROM OLD.description) THEN
    IF app.is_blank_text(NEW.description) THEN
      RAISE EXCEPTION 'invalid_text' USING ERRCODE = '23514', DETAIL = 'description';
    END IF;
    IF pg_catalog.char_length(NEW.description) > 2000 THEN
      RAISE EXCEPTION 'text_too_long' USING ERRCODE = '23514', DETAIL = 'description';
    END IF;
  END IF;
  IF NEW.short_instruction IS NOT NULL
     AND (TG_OP = 'INSERT' OR NEW.short_instruction IS DISTINCT FROM OLD.short_instruction) THEN
    IF app.is_blank_text(NEW.short_instruction) THEN
      RAISE EXCEPTION 'invalid_text' USING ERRCODE = '23514', DETAIL = 'short_instruction';
    END IF;
    IF pg_catalog.char_length(NEW.short_instruction) > 300 THEN
      RAISE EXCEPTION 'text_too_long' USING ERRCODE = '23514', DETAIL = 'short_instruction';
    END IF;
  END IF;
  IF NEW.materials IS NOT NULL AND (TG_OP = 'INSERT' OR NEW.materials IS DISTINCT FROM OLD.materials) THEN
    IF pg_catalog.cardinality(NEW.materials) > 10 THEN
      RAISE EXCEPTION 'too_many_materials' USING ERRCODE = '23514', DETAIL = 'materials';
    END IF;
    FOREACH v_m IN ARRAY NEW.materials LOOP
      -- NULL-Eintraege meldet die bestehende CHECK-Bedingung
      IF v_m IS NOT NULL THEN
        IF app.is_blank_text(v_m) THEN
          RAISE EXCEPTION 'invalid_text' USING ERRCODE = '23514', DETAIL = 'materials';
        END IF;
        IF pg_catalog.char_length(v_m) > 40 THEN
          RAISE EXCEPTION 'text_too_long' USING ERRCODE = '23514', DETAIL = 'materials';
        END IF;
      END IF;
    END LOOP;
  END IF;
  RETURN NEW;
END
$$;

-- updated_at setzt der Server; der Wert waechst auch bei stehender Uhr (Konfliktpruefung der App:
-- UPDATE ... WHERE id = ... AND updated_at = <geladener Wert>, 0 Zeilen = inzwischen geaendert)
CREATE OR REPLACE FUNCTION app.touch_exercise() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  NEW.updated_at := greatest(app.utc_now(), OLD.updated_at + INTERVAL '1 microsecond');
  RETURN NEW;
END
$$;

REVOKE EXECUTE ON FUNCTION app.check_exercise(), app.touch_exercise() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS t20_check_exercise ON public.exercises;
CREATE TRIGGER t20_check_exercise
  BEFORE INSERT OR UPDATE ON public.exercises
  FOR EACH ROW EXECUTE FUNCTION app.check_exercise();
DROP TRIGGER IF EXISTS t40_touch_updated_at ON public.exercises;
CREATE TRIGGER t40_touch_updated_at
  BEFORE UPDATE ON public.exercises
  FOR EACH ROW EXECUTE FUNCTION app.touch_exercise();

-- ---------------------------------------------------------------------------
-- 2. exercise_images
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.exercise_images (
  id              uuid PRIMARY KEY,                      -- Client-ID, zugleich Dateiname
  exercise_id     uuid NOT NULL REFERENCES public.exercises (id) ON DELETE CASCADE,
  kind            text NOT NULL DEFAULT 'other' CHECK (kind IN ('start', 'end', 'other')),
  position        integer NOT NULL DEFAULT 0 CHECK (position >= 0),
  alt_text        text,                                   -- Bildbeschreibung fuer Screenreader (Trigger t20)
  storage_path    text NOT NULL UNIQUE,                   -- setzt der Server (Trigger t10)
  created_by      uuid,
  created_by_role text CHECK (created_by_role IS NULL OR created_by_role IN ('physio', 'patient', 'seed')),
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS exercise_images_exercise_idx ON public.exercise_images (exercise_id);

ALTER TABLE public.exercise_images ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.exercise_images FROM anon, authenticated;
GRANT SELECT, DELETE ON public.exercise_images TO authenticated;
GRANT INSERT (id, exercise_id, kind, position, alt_text) ON public.exercise_images TO authenticated;
GRANT UPDATE (kind, position, alt_text) ON public.exercise_images TO authenticated;

-- Pfad, Praxis und Bildgrenze serverseitig. Der Client liefert nie einen Pfad (kein Spalten-INSERT darauf):
-- sonst koennte ein Physio der Praxis A an seine Uebung den Pfad eines Bildes der Praxis B haengen.
-- Aufrufer zuerst; fremde, unbekannte und Katalog-Uebungen gleich beantwortet (42501).
CREATE OR REPLACE FUNCTION app.set_image_path() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_caller   uuid := app.current_physio_practice();
  v_priv     boolean := app.is_privileged_session();
  v_practice uuid;
BEGIN
  IF v_caller IS NULL AND NOT v_priv THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  -- Uebungszeile sperren: serialisiert die Zaehlung der Bilder; vertraegt sich mit KEY SHARE aus plan_items
  SELECT e.practice_id INTO v_practice
    FROM public.exercises e WHERE e.id = NEW.exercise_id FOR NO KEY UPDATE;
  IF NOT FOUND OR v_practice IS NULL OR (NOT v_priv AND v_practice IS DISTINCT FROM v_caller) THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  IF NEW.id IS NULL THEN
    RAISE EXCEPTION 'id_required' USING ERRCODE = '22023';
  END IF;
  -- Die eigene ID zaehlt nicht mit: Wiederholt die App das Eintragen des 4. Bildes (gleiche ID), antwortet die
  -- Datenbank mit 23505 (Primaerschluessel) statt mit image_limit; bei ON CONFLICT (id) DO NOTHING bleibt es wirkungslos.
  IF (SELECT pg_catalog.count(*) FROM public.exercise_images ei
       WHERE ei.exercise_id = NEW.exercise_id AND ei.id <> NEW.id) >= 4 THEN
    RAISE EXCEPTION 'image_limit' USING ERRCODE = 'P0001';
  END IF;
  NEW.storage_path := v_practice::text || '/' || NEW.exercise_id::text || '/' || NEW.id::text || '.jpg';
  RETURN NEW;
END
$$;

CREATE OR REPLACE FUNCTION app.check_image() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NEW.alt_text IS NOT NULL AND (TG_OP = 'INSERT' OR NEW.alt_text IS DISTINCT FROM OLD.alt_text) THEN
    IF app.is_blank_text(NEW.alt_text) THEN
      RAISE EXCEPTION 'invalid_text' USING ERRCODE = '23514', DETAIL = 'alt_text';
    END IF;
    IF pg_catalog.char_length(NEW.alt_text) > 200 THEN
      RAISE EXCEPTION 'text_too_long' USING ERRCODE = '23514', DETAIL = 'alt_text';
    END IF;
  END IF;
  RETURN NEW;
END
$$;

REVOKE EXECUTE ON FUNCTION app.set_image_path(), app.check_image() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS t10_set_image_path ON public.exercise_images;
CREATE TRIGGER t10_set_image_path
  BEFORE INSERT ON public.exercise_images
  FOR EACH ROW EXECUTE FUNCTION app.set_image_path();
DROP TRIGGER IF EXISTS t20_check_image ON public.exercise_images;
CREATE TRIGGER t20_check_image
  BEFORE INSERT OR UPDATE ON public.exercise_images
  FOR EACH ROW EXECUTE FUNCTION app.check_image();
DROP TRIGGER IF EXISTS t30_set_created_by ON public.exercise_images;
CREATE TRIGGER t30_set_created_by
  BEFORE INSERT ON public.exercise_images
  FOR EACH ROW EXECUTE FUNCTION app.set_created_by();

-- Policies: lesen = Sichtbarkeit der Uebung (erbt die Policy von exercises: Physio Katalog und eigene Praxis,
-- Patient nur Uebungen seines aktuellen Plans); schreiben nur Physio der Praxis der Uebung. Kein Patientenbezug.
DROP POLICY IF EXISTS exercise_images_select ON public.exercise_images;
CREATE POLICY exercise_images_select ON public.exercise_images FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.exercises e WHERE e.id = exercise_images.exercise_id));
DROP POLICY IF EXISTS exercise_images_insert_physio ON public.exercise_images;
CREATE POLICY exercise_images_insert_physio ON public.exercise_images FOR INSERT TO authenticated
  WITH CHECK (EXISTS (SELECT 1 FROM public.exercises e
                       WHERE e.id = exercise_images.exercise_id AND e.practice_id = app.current_physio_practice()));
DROP POLICY IF EXISTS exercise_images_update_physio ON public.exercise_images;
CREATE POLICY exercise_images_update_physio ON public.exercise_images FOR UPDATE TO authenticated
  USING (EXISTS (SELECT 1 FROM public.exercises e
                  WHERE e.id = exercise_images.exercise_id AND e.practice_id = app.current_physio_practice()))
  WITH CHECK (EXISTS (SELECT 1 FROM public.exercises e
                       WHERE e.id = exercise_images.exercise_id AND e.practice_id = app.current_physio_practice()));
DROP POLICY IF EXISTS exercise_images_delete_physio ON public.exercise_images;
CREATE POLICY exercise_images_delete_physio ON public.exercise_images FOR DELETE TO authenticated
  USING (EXISTS (SELECT 1 FROM public.exercises e
                  WHERE e.id = exercise_images.exercise_id AND e.practice_id = app.current_physio_practice()));

-- ---------------------------------------------------------------------------
-- 3. Bucket exercise-images und Policies auf storage.objects (Plan 1.4)
-- ---------------------------------------------------------------------------
-- Pfad <practice_id>/<exercise_id>/<image_id>.jpg mit kleingeschriebenen UUIDs. Die Umwandlung in UUIDs erfolgt
-- erst nach dem Musterabgleich: ein kaputter Name ergibt NULL ("nein"), keine Ausnahme.
CREATE OR REPLACE FUNCTION app.exercise_image_path_ids(p_name text) RETURNS uuid[]
LANGUAGE sql IMMUTABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT CASE
           WHEN p_name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.jpg$'
             THEN ARRAY[pg_catalog.split_part(p_name, '/', 1)::uuid,
                        pg_catalog.split_part(p_name, '/', 2)::uuid,
                        pg_catalog.replace(pg_catalog.split_part(p_name, '/', 3), '.jpg', '')::uuid]
         END
$$;

-- Lesen: Physio seiner Praxis (auch Waisen ohne Zeile, sonst nicht loeschbar); Patient nur mit einer Zeile in
-- exercise_images mit genau diesem Pfad, deren Uebung im aktuellen Plan steht (enger als 6.11: die Zeile ist Pflicht).
CREATE OR REPLACE FUNCTION app.can_read_exercise_image(p_name text) RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_ids      uuid[] := app.exercise_image_path_ids(p_name);
  v_practice uuid;
BEGIN
  IF v_ids IS NULL THEN
    RETURN false;
  END IF;
  v_practice := app.current_physio_practice();
  IF v_practice IS NOT NULL THEN
    RETURN v_ids[1] = v_practice;
  END IF;
  RETURN EXISTS (SELECT 1 FROM public.exercise_images ei
                  WHERE ei.storage_path = p_name
                    AND app.patient_can_see_exercise(ei.exercise_id));
END
$$;

-- Schreiben (INSERT): Physio, eigene Praxis im Pfad, Uebung gehoert dieser Praxis (nicht Katalog)
CREATE OR REPLACE FUNCTION app.can_write_exercise_image(p_name text) RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_ids      uuid[] := app.exercise_image_path_ids(p_name);
  v_practice uuid := app.current_physio_practice();
BEGIN
  IF v_ids IS NULL OR v_practice IS NULL OR v_ids[1] <> v_practice THEN
    RETURN false;
  END IF;
  RETURN EXISTS (SELECT 1 FROM public.exercises e WHERE e.id = v_ids[2] AND e.practice_id = v_practice);
END
$$;

-- Loeschen: Physio, eigene Praxis im Pfad; die Uebung muss nicht mehr existieren (sonst blieben Dateien
-- geloeschter Uebungen unloeschbar)
CREATE OR REPLACE FUNCTION app.can_delete_exercise_image(p_name text) RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_ids      uuid[] := app.exercise_image_path_ids(p_name);
  v_practice uuid := app.current_physio_practice();
BEGIN
  RETURN v_ids IS NOT NULL AND v_practice IS NOT NULL AND v_ids[1] = v_practice;
END
$$;

REVOKE EXECUTE ON FUNCTION app.exercise_image_path_ids(text), app.can_read_exercise_image(text),
  app.can_write_exercise_image(text), app.can_delete_exercise_image(text) FROM PUBLIC, anon, authenticated;
-- Die Policies rufen diese drei im Namen der Rolle authenticated auf
GRANT EXECUTE ON FUNCTION app.can_read_exercise_image(text), app.can_write_exercise_image(text),
  app.can_delete_exercise_image(text) TO authenticated;

-- Bucket: privat, 5 MiB, nur JPEG (die App kodiert vor dem Upload neu). Wiederholte Laeufe setzen die Werte erneut.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('exercise-images', 'exercise-images', false, 5242880, ARRAY['image/jpeg'])
ON CONFLICT (id) DO UPDATE
  SET public = false, file_size_limit = 5242880, allowed_mime_types = ARRAY['image/jpeg'];

-- Kein ALTER TABLE storage.objects (gehoert im echten Projekt nicht der Migrationsrolle, RLS ist dort an).
-- Kein UPDATE-Policy: Bilder sind unveraenderlich (Ersetzen = neue ID, atomar ueber replace_exercise_image). anon und alle anderen Buckets: keine Policy.
DROP POLICY IF EXISTS exercise_images_objects_select ON storage.objects;
CREATE POLICY exercise_images_objects_select ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'exercise-images' AND app.can_read_exercise_image(name));
DROP POLICY IF EXISTS exercise_images_objects_insert ON storage.objects;
CREATE POLICY exercise_images_objects_insert ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'exercise-images' AND app.can_write_exercise_image(name));
DROP POLICY IF EXISTS exercise_images_objects_delete ON storage.objects;
CREATE POLICY exercise_images_objects_delete ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'exercise-images' AND app.can_delete_exercise_image(name));

-- ---------------------------------------------------------------------------
-- 4. assign_exercise(p_exercise_id, p_assignments) -> void  (Plan 1.3)
-- p_assignments: Liste mit 1 bis 200 Objekten, je Patient eines:
--   {"item_id","patient_id","phase_id" (Pflicht), "release","release_on","release_with_phase_id",
--    "sets","reps","duration_sec","weight_kg","pause_sec"}
-- Fehlt ein Wertschluessel, gilt die Vorgabe der Uebung; null heisst bewusst "ohne".
-- Fehler: Der Meldungstext ist der Code des ERSTEN fehlerhaften Patienten; DETAIL (PostgREST: details) enthaelt
-- ein JSON-Array [{"patient_id": "...", "code": "plan_closed|no_phase|foreign_id|invalid_release|invalid_value"}]
-- ueber ALLE fehlerhaften Patienten. SQLSTATE: P0001 (plan_closed, no_phase, foreign_id), 22023 (invalid_*).
-- Ein fremder oder unbekannter Patient ergibt ohne Hinweis 42501 not_allowed (kein Orakel).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assign_exercise(p_exercise_id uuid, p_assignments jsonb)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  c_uuid     CONSTANT text := '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';
  v_practice uuid;
  v_uid      uuid := app.uid();
  v_ex       public.exercises%ROWTYPE;
  v_n        integer;
  v_i        integer;
  v_el       jsonb;
  v_key      text;
  v_nums     text[] := ARRAY['sets', 'reps', 'duration_sec', 'weight_kg', 'pause_sec'];
  v_numkey   text;
  v_numval   numeric;
  v_items    uuid[] := '{}';
  v_patients uuid[] := '{}';
  v_plans    uuid[];     -- vor der Sperre aufgeloest (je Element)
  v_plans2   uuid[];     -- nach der Sperre erneut gelesen
  v_lock     uuid;
  v_skip     boolean[];
  v_item     uuid;
  v_patient  uuid;
  v_plan     uuid;
  v_phase    uuid;
  v_with     uuid;
  v_release  text;
  v_on       date;
  v_reason   text;
  v_errs     jsonb := '[]'::jsonb;
  v_first    text;
  v_state    text;
  v_found_p  uuid;
  v_found_e  uuid;
  v_pos      integer;
  v_sets     integer;
  v_reps     integer;
  v_dur      integer;
  v_pause    integer;
  v_weight   numeric;
  v_touched  uuid[] := '{}';
BEGIN
  -- (1) Aufrufer, dann Uebung (Katalog oder eigene Praxis) gesperrt
  v_practice := app.current_physio_practice();
  IF v_practice IS NULL THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  SELECT e.* INTO v_ex
    FROM public.exercises e
   WHERE e.id = p_exercise_id AND (e.practice_id IS NULL OR e.practice_id = v_practice)
     FOR KEY SHARE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'foreign_id' USING ERRCODE = 'P0001';
  END IF;

  -- (2) Form: Liste 1 bis 200 Objekte, bekannte Schluessel, Typen, IDs vorhanden, item_id/patient_id eindeutig
  IF p_assignments IS NULL OR pg_catalog.jsonb_typeof(p_assignments) <> 'array' THEN
    RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
  END IF;
  v_n := pg_catalog.jsonb_array_length(p_assignments);
  IF v_n < 1 OR v_n > 200 THEN
    RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
  END IF;
  FOR v_i IN 0 .. v_n - 1 LOOP
    v_el := p_assignments -> v_i;
    IF pg_catalog.jsonb_typeof(v_el) <> 'object' THEN
      RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
    END IF;
    FOR v_key IN SELECT pg_catalog.jsonb_object_keys(v_el) LOOP
      IF v_key NOT IN ('item_id', 'patient_id', 'phase_id', 'release', 'release_on', 'release_with_phase_id',
                       'sets', 'reps', 'duration_sec', 'weight_kg', 'pause_sec') THEN
        RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
      END IF;
    END LOOP;
    -- Pflicht-IDs
    FOREACH v_key IN ARRAY ARRAY['item_id', 'patient_id', 'phase_id'] LOOP
      IF pg_catalog.jsonb_typeof(v_el -> v_key) IS DISTINCT FROM 'string'
         OR (v_el ->> v_key) !~ c_uuid THEN
        RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
      END IF;
    END LOOP;
    -- optionale ID
    IF v_el ? 'release_with_phase_id' AND pg_catalog.jsonb_typeof(v_el -> 'release_with_phase_id') <> 'null'
       AND (pg_catalog.jsonb_typeof(v_el -> 'release_with_phase_id') <> 'string'
            OR (v_el ->> 'release_with_phase_id') !~ c_uuid) THEN
      RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
    END IF;
    -- release: Text oder null (der Wert selbst wird je Patient geprueft)
    IF v_el ? 'release' AND pg_catalog.jsonb_typeof(v_el -> 'release') NOT IN ('null', 'string') THEN
      RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
    END IF;
    -- release_on: ISO-Datum oder null
    IF v_el ? 'release_on' AND pg_catalog.jsonb_typeof(v_el -> 'release_on') <> 'null' THEN
      IF pg_catalog.jsonb_typeof(v_el -> 'release_on') <> 'string'
         OR (v_el ->> 'release_on') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN
        RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
      END IF;
      BEGIN
        PERFORM (v_el ->> 'release_on')::date;
      EXCEPTION WHEN OTHERS THEN
        RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
      END;
    END IF;
    -- Zahlen: Zahl oder null (Wertebereich je Patient)
    FOREACH v_numkey IN ARRAY v_nums LOOP
      IF v_el ? v_numkey AND pg_catalog.jsonb_typeof(v_el -> v_numkey) NOT IN ('null', 'number') THEN
        RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
      END IF;
    END LOOP;
    v_items := v_items || (v_el ->> 'item_id')::uuid;
    v_patients := v_patients || (v_el ->> 'patient_id')::uuid;
  END LOOP;
  IF (SELECT pg_catalog.count(DISTINCT x) FROM pg_catalog.unnest(v_items) x) <> v_n
     OR (SELECT pg_catalog.count(DISTINCT x) FROM pg_catalog.unnest(v_patients) x) <> v_n THEN
    RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
  END IF;

  -- (3) jeder Patient gehoert zur Praxis; sonst einheitlich not_allowed ohne Hinweis, welcher
  IF (SELECT pg_catalog.count(*) FROM public.patients pt
       WHERE pt.id = ANY (v_patients) AND pt.practice_id = v_practice) <> v_n THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  -- (4) Sperren: aktuelle Plaene aller Patienten in fester Reihenfolge (nach plan_id), keine Patientenzeile.
  -- save_plan und set_current_phase sperren je genau einen Plan, start_new_injury haelt Patient und dann einen Plan:
  -- es entsteht kein Kreis. Danach wird der Zustand neu gelesen.
  v_plans := pg_catalog.array_fill(NULL::uuid, ARRAY[v_n]);
  v_plans2 := pg_catalog.array_fill(NULL::uuid, ARRAY[v_n]);
  v_skip := pg_catalog.array_fill(false, ARRAY[v_n]);
  FOR v_i IN 1 .. v_n LOOP
    v_plans[v_i] := app.current_plan_id(v_patients[v_i]);
  END LOOP;
  FOR v_lock IN SELECT DISTINCT x FROM pg_catalog.unnest(v_plans) x WHERE x IS NOT NULL ORDER BY x LOOP
    PERFORM 1 FROM public.plans pl WHERE pl.id = v_lock FOR UPDATE;
  END LOOP;
  FOR v_i IN 1 .. v_n LOOP
    v_plans2[v_i] := app.current_plan_id(v_patients[v_i]);
  END LOOP;

  -- (5) Wiederholung je Element: die item_id gibt es schon mit dieser Uebung bei diesem Patienten (in irgendeinem
  -- seiner Plaene, auch in einem inzwischen abgeschlossenen) -> der fruehere Aufruf war erfolgreich, ohne Wirkung.
  -- Gehoert die ID woanders hin: foreign_id.
  FOR v_i IN 1 .. v_n LOOP
    SELECT pl.patient_id, pi.exercise_id INTO v_found_p, v_found_e
      FROM public.plan_items pi JOIN public.plans pl ON pl.id = pi.plan_id
     WHERE pi.id = v_items[v_i];
    IF FOUND THEN
      IF v_found_p IS DISTINCT FROM v_patients[v_i] OR v_found_e IS DISTINCT FROM p_exercise_id THEN
        RAISE EXCEPTION 'foreign_id' USING ERRCODE = 'P0001';
      END IF;
      v_skip[v_i] := true;
    END IF;
  END LOOP;

  -- (6) Pruefung je Patient (alle Fehler sammeln, nichts schreiben)
  FOR v_i IN 1 .. v_n LOOP
    CONTINUE WHEN v_skip[v_i];
    v_el := p_assignments -> (v_i - 1);
    v_patient := v_patients[v_i];
    v_plan := v_plans2[v_i];
    v_reason := NULL;
    v_phase := (v_el ->> 'phase_id')::uuid;
    v_with := (v_el ->> 'release_with_phase_id')::uuid;
    v_release := coalesce(v_el ->> 'release', 'active');
    v_on := (v_el ->> 'release_on')::date;

    IF v_plan IS NULL OR v_plan IS DISTINCT FROM v_plans[v_i]
       OR coalesce((SELECT pl.closed FROM public.plans pl WHERE pl.id = v_plan), true) THEN
      v_reason := 'plan_closed';
    ELSIF NOT EXISTS (SELECT 1 FROM public.phases ph WHERE ph.plan_id = v_plan) THEN
      v_reason := 'no_phase';
    ELSIF NOT EXISTS (SELECT 1 FROM public.phases ph WHERE ph.id = v_phase AND ph.plan_id = v_plan)
          OR (v_with IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.phases ph
                                                  WHERE ph.id = v_with AND ph.plan_id = v_plan)) THEN
      v_reason := 'foreign_id';
    ELSIF NOT ((v_release = 'active' AND v_on IS NULL AND v_with IS NULL)
               OR (v_release = 'prepared' AND pg_catalog.num_nonnulls(v_on, v_with) = 1)) THEN
      v_reason := 'invalid_release';
    ELSE
      FOREACH v_numkey IN ARRAY v_nums LOOP
        IF pg_catalog.jsonb_typeof(v_el -> v_numkey) = 'number' THEN
          v_numval := (v_el ->> v_numkey)::numeric;
          IF v_numkey = 'weight_kg' THEN
            IF pg_catalog.round(v_numval, 2) <= 0 OR pg_catalog.round(v_numval, 2) > 9999.99 THEN
              v_reason := 'invalid_value';
            END IF;
          ELSIF v_numval <> pg_catalog.trunc(v_numval) OR v_numval < 1 OR v_numval > 2147483647 THEN
            v_reason := 'invalid_value';
          END IF;
        END IF;
      END LOOP;
    END IF;

    IF v_reason IS NOT NULL THEN
      IF v_first IS NULL THEN
        v_first := v_reason;
      END IF;
      v_errs := v_errs || pg_catalog.jsonb_build_array(
                  pg_catalog.jsonb_build_object('patient_id', v_patient, 'code', v_reason));
    END IF;
  END LOOP;
  IF v_first IS NOT NULL THEN
    v_state := CASE WHEN v_first IN ('invalid_release', 'invalid_value') THEN '22023' ELSE 'P0001' END;
    RAISE EXCEPTION '%', v_first USING ERRCODE = v_state, DETAIL = v_errs::text;
  END IF;

  -- (7) Anwenden: je Patient eine Position am Ende der Phase; Version +1 je betroffenem Plan
  FOR v_i IN 1 .. v_n LOOP
    CONTINUE WHEN v_skip[v_i];
    v_el := p_assignments -> (v_i - 1);
    v_plan := v_plans2[v_i];
    v_phase := (v_el ->> 'phase_id')::uuid;
    -- Ueberlaeuft die hoechste Position der Phase (2147483647), endet der Aufruf mit 22003 (numeric_value_out_of_range);
    -- die ganze Zuweisung wird zurueckgerollt. Praktisch unerreichbar, bewusst ohne eigenen Code.
    SELECT coalesce(pg_catalog.max(pi.position) + 1, 0) INTO v_pos
      FROM public.plan_items pi WHERE pi.phase_id = v_phase;
    v_sets   := CASE WHEN v_el ? 'sets' THEN (v_el ->> 'sets')::numeric::integer ELSE v_ex.default_sets END;
    v_reps   := CASE WHEN v_el ? 'reps' THEN (v_el ->> 'reps')::numeric::integer ELSE v_ex.default_reps END;
    v_dur    := CASE WHEN v_el ? 'duration_sec' THEN (v_el ->> 'duration_sec')::numeric::integer
                     ELSE v_ex.default_duration_sec END;
    v_pause  := CASE WHEN v_el ? 'pause_sec' THEN (v_el ->> 'pause_sec')::numeric::integer ELSE v_ex.pause_sec END;
    v_weight := CASE WHEN v_el ? 'weight_kg' THEN pg_catalog.round((v_el ->> 'weight_kg')::numeric, 2)
                     ELSE v_ex.default_weight_kg END;
    INSERT INTO public.plan_items (id, plan_id, phase_id, exercise_id, position, sets, reps, duration_sec,
      weight_kg, pause_sec, release, release_on, release_with_phase_id)
    VALUES (v_items[v_i], v_plan, v_phase, p_exercise_id, v_pos, v_sets, v_reps, v_dur, v_weight, v_pause,
            coalesce(v_el ->> 'release', 'active'), (v_el ->> 'release_on')::date,
            (v_el ->> 'release_with_phase_id')::uuid);
    v_touched := v_touched || v_plan;
  END LOOP;

  UPDATE public.plans pl
     SET version = pl.version + 1, updated_at = app.utc_now(), updated_by = v_uid
   WHERE pl.id IN (SELECT pg_catalog.unnest(v_touched));
END
$$;

REVOKE EXECUTE ON FUNCTION public.assign_exercise(uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_exercise(uuid, jsonb) TO authenticated;

-- ---------------------------------------------------------------------------
-- 5. replace_exercise_image(p_old_id, p_new_id, p_kind, p_position, p_alt_text) -> text  (Plan F2-9 4.4, Option B)
-- Tauscht ein Bild atomar: alte Zeile weg, neue Zeile (neue vom Client erzeugte ID) in EINER Transaktion. Es gibt keinen
-- Zeitpunkt ohne Bild und keinen mit mehr als 4 Bildern; auch bei 4 Bildern gelingt der Tausch (die Grenze bleibt 4:
-- der Trigger t10 zaehlt nach dem Loeschen der alten Zeile, ein 5. Bild ist weiter unmoeglich).
-- Ablauf der App: neue Datei hochladen (Pfad <Praxis>/<Uebung>/<neue ID>.jpg) -> diese Funktion -> alte Datei per
-- Storage-API loeschen (Rueckgabewert = deren Pfad). Scheitert die Funktion, bleibt die neue Datei eine Waise.
-- Parameter: p_old_id, p_new_id Pflicht (verschieden). p_kind, p_position, p_alt_text: NULL = Wert der alten Zeile
--   uebernehmen; p_alt_text = '' (genau leer) loescht den Alt-Text; sonst gelten die Regeln der Tabelle (Trigger t20).
-- Rueckgabe: storage_path der ALTEN Zeile (Text), damit die App die alte Datei loescht. Wiederholung (alte Zeile fort,
--   neue Zeile schon in einer Uebung der Praxis des Aufrufers): Erfolg ohne Wirkung; der alte Pfad wird erneut
--   zurueckgegeben (deterministisch aus Praxis/Uebung/alter ID, ohne Datenzugriff auf die geloeschte Zeile).
--   Die alte ID zaehlt nur, wenn sie zu einer Uebung der EIGENEN Praxis gehoert. Eine alte ID aus fremder Praxis oder dem
--   Katalog wird behandelt wie eine unbekannte: gleiche Antwort (Erfolg bei vorhandener eigener neuer Zeile, sonst
--   not_allowed), also kein Orakel ueber fremde Bild-IDs. Der Wiederholungszweig belegt nur: "neue Zeile in meiner Praxis
--   da, alte Zeile nicht in derselben Uebung" (nicht, dass die alte je existierte oder wem sie gehoerte).
-- Fehler: 42501 not_allowed (Aufrufer kein Physio; unbekannte, fremde, Katalog-Uebung/-Zeile gleich beantwortet; weder alte
--   noch neue Zeile in der eigenen Praxis; neue ID gehoert einer anderen Uebung oder fremder Praxis), 22023 invalid_payload
--   (NULL, gleiche IDs), 22023 invalid_value (kind/position), 23505 id_in_use (neue ID ist ein anderes, noch bestehendes
--   Bild derselben Uebung), 23514 invalid_text / text_too_long (alt_text, Trigger t20).
-- Sperren in fester Reihenfolge wie der Trigger t10: Uebungszeile (FOR NO KEY UPDATE), danach die alte Bildzeile.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.replace_exercise_image(
  p_old_id uuid, p_new_id uuid, p_kind text DEFAULT NULL, p_position integer DEFAULT NULL, p_alt_text text DEFAULT NULL)
RETURNS text
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_caller   uuid := app.current_physio_practice();
  v_ex       uuid;
  v_new_ex   uuid;
  v_practice uuid;
  v_old      public.exercise_images%ROWTYPE;
  v_found    boolean;
  v_kind     text;
  v_pos      integer;
  v_alt      text;
BEGIN
  -- (1) Aufrufer zuerst (kein Physio: 42501, auch bei ungueltigen Werten)
  IF v_caller IS NULL THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  IF p_old_id IS NULL OR p_new_id IS NULL OR p_old_id = p_new_id THEN
    RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
  END IF;
  IF (p_kind IS NOT NULL AND p_kind NOT IN ('start', 'end', 'other')) OR (p_position IS NOT NULL AND p_position < 0) THEN
    RAISE EXCEPTION 'invalid_value' USING ERRCODE = '22023';
  END IF;
  -- (2) Uebung ermitteln (ohne Sperre; exercise_id einer Bildzeile ist unveraenderlich): aus der alten Zeile, sonst
  -- (Wiederholung) aus der neuen. Es zaehlen nur Zeilen von Uebungen der eigenen Praxis; fremde/Katalog-/unbekannte alte
  -- IDs sind hier nicht unterscheidbar (die alte Zeile hat Vorrang: gehoert sie einer anderen Uebung als die neue, kein Erfolg)
  SELECT ei.exercise_id INTO v_ex
    FROM public.exercise_images ei JOIN public.exercises e ON e.id = ei.exercise_id
   WHERE ei.id = p_old_id AND e.practice_id = v_caller;
  IF v_ex IS NULL THEN
    SELECT ei.exercise_id INTO v_ex
      FROM public.exercise_images ei JOIN public.exercises e ON e.id = ei.exercise_id
     WHERE ei.id = p_new_id AND e.practice_id = v_caller;
  END IF;
  IF v_ex IS NULL THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  -- (3) Uebungszeile sperren (wie Trigger t10), dann Praxis erneut pruefen (Absicherung; Katalog/fremd: 42501)
  SELECT e.practice_id INTO v_practice
    FROM public.exercises e WHERE e.id = v_ex FOR NO KEY UPDATE;
  IF NOT FOUND OR v_practice IS NULL OR v_practice IS DISTINCT FROM v_caller THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  -- (4) Zustand unter der Sperre neu lesen: alte Zeile sperren, Vorhandensein der neuen pruefen
  SELECT * INTO v_old FROM public.exercise_images ei
   WHERE ei.id = p_old_id AND ei.exercise_id = v_ex FOR UPDATE;
  v_found := FOUND;
  SELECT ei.exercise_id INTO v_new_ex FROM public.exercise_images ei WHERE ei.id = p_new_id;
  IF v_new_ex IS NOT NULL AND v_new_ex IS DISTINCT FROM v_ex THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  IF NOT v_found THEN
    IF v_new_ex IS NOT NULL THEN
      -- Wiederholung: der Tausch ist schon erfolgt; Erfolg ohne Wirkung
      RETURN v_practice::text || '/' || v_ex::text || '/' || p_old_id::text || '.jpg';
    END IF;
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  IF v_new_ex IS NOT NULL THEN
    RAISE EXCEPTION 'id_in_use' USING ERRCODE = '23505';
  END IF;
  -- (5) Tausch: erst loeschen, dann eintragen (der Trigger t10 zaehlt ohne die geloeschte Zeile, setzt den Pfad)
  v_kind := coalesce(p_kind, v_old.kind);
  v_pos  := coalesce(p_position, v_old.position);
  v_alt  := CASE WHEN p_alt_text IS NULL THEN v_old.alt_text WHEN p_alt_text = '' THEN NULL ELSE p_alt_text END;
  DELETE FROM public.exercise_images ei WHERE ei.id = p_old_id;
  INSERT INTO public.exercise_images (id, exercise_id, kind, position, alt_text)
  VALUES (p_new_id, v_ex, v_kind, v_pos, v_alt);
  RETURN v_old.storage_path;
END
$$;

REVOKE EXECUTE ON FUNCTION public.replace_exercise_image(uuid, uuid, text, integer, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.replace_exercise_image(uuid, uuid, text, integer, text) TO authenticated;
