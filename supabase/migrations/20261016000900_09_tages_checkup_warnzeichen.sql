-- L5 / Migration 09 (F2-6a): Tages-Check-up, Warnzeichen, Frage an den Physio:
-- daily_checkups, warning_rules, warning_signs, patient_questions, Trigger app.raise_warning_signs,
-- RPCs submit_daily_checkup und ask_physio, MINOR-G (app.injury_for_patient_day nach local_day,
-- app.set_injury_id), delete_my_data mit erweitertem Loeschumfang
-- (Plan F2-6, Abschnitt 1; Plan Ausschnitt 2 v2.3, 6.2 bis 6.4, 6.9, 6.10, 6.13, 6.14).
-- Idempotent (IF NOT EXISTS, CREATE OR REPLACE, DROP POLICY/TRIGGER IF EXISTS, ON CONFLICT).
-- Migrationen 01 bis 08 bleiben unveraendert; geaendert werden hier nur per CREATE OR REPLACE
-- app.injury_for_patient_day, app.set_injury_id und public.delete_my_data.
--
-- Schreibwege: daily_checkups nur ueber submit_daily_checkup (append-only, kein INSERT/UPDATE/DELETE-
-- Grant); warning_signs nur ueber den Trigger (kein Grant fuer authenticated ausser SELECT, und dort
-- sieht nur der Physio der Praxis Zeilen, der Patient nie); patient_questions nur ueber ask_physio.
--
-- Fehlercodes (Meldungstext = Code fuer die App):
--   42501  not_allowed (Aufrufer), patient_not_active (nur im Wettlauf mit delete_my_data)
--   22023  invalid_local_day (Warteschlange stellt zurueck, 6.7 Nr. 3), id_required, invalid_value,
--          invalid_limitations, invalid_text, text_too_long
--   P0001  already_submitted (zweiter Tages-Check-up desselben Tages mit anderer ID; die App wertet
--          das als Erfolg), idempotency_mismatch (gleiche ID, anderer Patient oder anderer Tag)
--
-- Annahmen dieser Migration (im Rueckmeldungsblock des Pakets einzeln genannt):
--   F1  warning_signs.layer/level: layer = 'server' fuer den Check-up-Trigger (Werte device/server/model
--       aus KI-Plan v2.5, 4.x), level bleibt NULL (Chat-Stufen kommen mit Ausschnitt 3).
--   F2  warning_rules.id ist text, Schluessel (id, version); die Regelwerte stehen in rule jsonb.
--   F3  MINOR-G, Luecke zwischen zwei Verletzungen (close_injury ohne neue): der Check-up gehoert zur
--       zuletzt vor local_day gestarteten Verletzung.

-- ---------------------------------------------------------------------------
-- MINOR-G: Verletzung eines Tageseintrags nach local_day (Nutzerentscheid)
--   * an local_day aktiv: started_on <= local_day und (closed_on IS NULL oder local_day <= closed_on);
--     am Wechseltag decken beide Verletzungen den Tag, es gewinnt die NEUE (spaeteres started_on)
--   * Luecke nach einem Abschluss ohne neue Verletzung: die zuletzt gestartete mit started_on <= local_day
--   * local_day vor started_on aller Verletzungen: die fruehste Verletzung
-- Die ersten beiden Faelle sind zusammen "zuletzt gestartete mit started_on <= local_day".
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app.injury_for_patient_day(p uuid, p_local_day date) RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT coalesce(
    (SELECT i.id FROM public.injuries i
      WHERE i.patient_id = p AND i.started_on <= p_local_day
      ORDER BY i.started_on DESC, i.created_at DESC, i.id DESC
      LIMIT 1),
    (SELECT i.id FROM public.injuries i
      WHERE i.patient_id = p
      ORDER BY i.started_on ASC, i.created_at ASC, i.id ASC
      LIMIT 1))
$$;

-- injury_id serverseitig (Rumpf aus Migration 04; Zweig fuer Tageseintraege erweitert):
--   daily_checkups: nach local_day (MINOR-G); patient_questions, practice_notes: aktive Verletzung
--   beim Eingang (B-32; diese Tabellen haben kein local_day).
CREATE OR REPLACE FUNCTION app.set_injury_id() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_injury  uuid;
  v_patient uuid;
BEGIN
  IF TG_TABLE_NAME = 'training_sessions' THEN
    -- Verletzung des mitgesendeten Plans; der Plan muss diesem Patienten gehoeren
    SELECT pl.injury_id, pl.patient_id INTO v_injury, v_patient
      FROM public.plans pl WHERE pl.id = NEW.plan_id;
    IF NOT FOUND OR v_patient IS DISTINCT FROM NEW.patient_id THEN
      RAISE EXCEPTION 'foreign_plan' USING ERRCODE = '42501';
    END IF;
  ELSIF TG_TABLE_NAME IN ('exercise_results', 'session_checkups') THEN
    -- Verletzung der referenzierten Session; Session muss demselben Patienten gehoeren
    SELECT ts.injury_id, ts.patient_id INTO v_injury, v_patient
      FROM public.training_sessions ts WHERE ts.id = NEW.training_session_id;
    IF NOT FOUND OR v_patient IS DISTINCT FROM NEW.patient_id THEN
      RAISE EXCEPTION 'foreign_training_session' USING ERRCODE = '42501';
    END IF;
  ELSIF TG_TABLE_NAME = 'daily_checkups' THEN
    -- MINOR-G: die an local_day aktive Verletzung, nicht die beim Eingang aktive
    v_injury := app.injury_for_patient_day(NEW.patient_id, NEW.local_day);
    IF v_injury IS NULL THEN
      RAISE EXCEPTION 'no_active_injury' USING ERRCODE = '42501';
    END IF;
  ELSE
    -- Fragen, Notizen: aktive Verletzung beim Eingang (B-32), interne Variante ohne Aufruferpruefung
    v_injury := app.active_injury_id_internal(NEW.patient_id);
    IF v_injury IS NULL THEN
      RAISE EXCEPTION 'no_active_injury' USING ERRCODE = '42501';
    END IF;
  END IF;
  NEW.injury_id := v_injury;
  RETURN NEW;
END
$$;

-- ---------------------------------------------------------------------------
-- Tabellen
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.daily_checkups (
  id          uuid PRIMARY KEY,                                  -- Geraete-ID
  patient_id  uuid NOT NULL REFERENCES public.patients (id),
  injury_id   uuid NOT NULL REFERENCES public.injuries (id),     -- Trigger, nach local_day (MINOR-G)
  local_day   date NOT NULL,
  reported_at timestamptz NOT NULL DEFAULT now(),
  pain        integer NOT NULL CHECK (pain BETWEEN 0 AND 10),
  wellbeing   integer NOT NULL CHECK (wellbeing BETWEEN 1 AND 5),
  motivation  integer NOT NULL CHECK (motivation BETWEEN 1 AND 5),
  swelling    integer NOT NULL CHECK (swelling BETWEEN 0 AND 3),
  limitations text    NOT NULL CHECK (limitations IN ('none', 'mild', 'marked', 'severe')),
  mood        integer NOT NULL CHECK (mood BETWEEN 1 AND 5),
  UNIQUE (patient_id, local_day),                                -- einmal je lokalem Tag
  UNIQUE (id, patient_id)
);
CREATE INDEX IF NOT EXISTS daily_checkups_injury_day_idx ON public.daily_checkups (injury_id, local_day);

-- Regeln (entschiedene Werte aus O-2, nicht vorlaeufig; keine Spalte is_provisional).
-- Aenderung der Schwellen = neue Migration (neue version), kein Client.
CREATE TABLE IF NOT EXISTS public.warning_rules (
  id      text    NOT NULL,                                      -- = reason_code der Regel
  version integer NOT NULL CHECK (version >= 1),
  rule    jsonb   NOT NULL,
  active  boolean NOT NULL DEFAULT true,
  PRIMARY KEY (id, version)
);

CREATE TABLE IF NOT EXISTS public.warning_signs (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  patient_id         uuid NOT NULL REFERENCES public.patients (id),
  created_at         timestamptz NOT NULL DEFAULT now(),
  source             text NOT NULL CHECK (source IN ('checkup', 'chat')),
  layer              text NOT NULL CHECK (layer IN ('device', 'server', 'model')),
  level              text CHECK (level IS NULL OR level IN ('physio', 'arzt', 'notfall', 'krise')),
  reason_code        text NOT NULL,
  daily_checkup_id   uuid,                                       -- Check-up des Tages, auf den sich das Zeichen bezieht
  local_day          date,                                       -- Tag des ausloesenden Check-ups
  client_message_id  uuid,                                       -- Ausschnitt 3
  notify_patient     boolean NOT NULL DEFAULT false,
  trigger_checkup_id uuid,                                       -- Check-up, dessen Eingang das Zeichen erzeugt hat
  seen_at            timestamptz,
  -- keine Textspalte (Datenschutz, C-3)
  CHECK (source <> 'checkup' OR (daily_checkup_id IS NOT NULL AND local_day IS NOT NULL
                                 AND trigger_checkup_id IS NOT NULL
                                 AND reason_code IN ('pain_high', 'pain_rise', 'swelling_severe', 'mood_low_streak'))),
  FOREIGN KEY (daily_checkup_id, patient_id)
    REFERENCES public.daily_checkups (id, patient_id) ON DELETE CASCADE,
  FOREIGN KEY (trigger_checkup_id, patient_id)
    REFERENCES public.daily_checkups (id, patient_id) ON DELETE CASCADE
);
-- je Patient, Grund und Tag hoechstens ein Warnzeichen aus dem Check-up (Reihenfolgeunabhaengigkeit, 6.9)
CREATE UNIQUE INDEX IF NOT EXISTS warning_signs_checkup_unique_idx
  ON public.warning_signs (patient_id, reason_code, local_day) WHERE source = 'checkup';
CREATE INDEX IF NOT EXISTS warning_signs_trigger_idx ON public.warning_signs (trigger_checkup_id);
CREATE INDEX IF NOT EXISTS warning_signs_patient_idx ON public.warning_signs (patient_id, created_at);

CREATE TABLE IF NOT EXISTS public.patient_questions (
  id           uuid PRIMARY KEY,                                 -- Geraete-ID
  patient_id   uuid NOT NULL REFERENCES public.patients (id),
  injury_id    uuid NOT NULL REFERENCES public.injuries (id),    -- Trigger, aktive Verletzung beim Eingang (B-32)
  text         text NOT NULL CHECK (btrim(text, E' \t\r\n') <> '' AND char_length(text) <= 500),   -- O-34 [Vorschlag 500]
  created_at   timestamptz NOT NULL DEFAULT now(),
  status       text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'discussed')),
  discussed_at timestamptz,
  discussed_by uuid REFERENCES public.physios (id) ON DELETE SET NULL,
  CHECK ((status = 'open' AND discussed_at IS NULL AND discussed_by IS NULL)
         OR (status = 'discussed' AND discussed_at IS NOT NULL)),
  UNIQUE (id, patient_id)
);
CREATE INDEX IF NOT EXISTS patient_questions_patient_idx ON public.patient_questions (patient_id, created_at);
CREATE INDEX IF NOT EXISTS patient_questions_injury_idx ON public.patient_questions (injury_id);

-- Regeln mit den entschiedenen Werten (O-2, N-14, N-16)
INSERT INTO public.warning_rules (id, version, rule, active) VALUES
  ('pain_high',       1, '{"reason_code": "pain_high", "min": 7}'::jsonb, true),
  ('pain_rise',       1, '{"reason_code": "pain_rise", "delta": 3}'::jsonb, true),
  ('swelling_severe', 1, '{"reason_code": "swelling_severe", "min": 3}'::jsonb, true),
  ('mood_low_streak', 1, '{"reason_code": "mood_low_streak", "kind": "mood_streak", "mood_max": 2, "days": 5}'::jsonb, true)
ON CONFLICT (id, version) DO NOTHING;

-- RLS an, nie FORCE
ALTER TABLE public.daily_checkups   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.warning_rules    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.warning_signs    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patient_questions ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.daily_checkups, public.warning_rules, public.warning_signs, public.patient_questions
  FROM anon, authenticated;
GRANT SELECT ON public.daily_checkups, public.warning_signs, public.patient_questions TO authenticated;

DROP POLICY IF EXISTS daily_checkups_select ON public.daily_checkups;
CREATE POLICY daily_checkups_select ON public.daily_checkups FOR SELECT TO authenticated
  USING (app.physio_can_see_patient(patient_id) OR patient_id = app.current_patient_id());

-- Warnzeichen: nur der Physio der Praxis; der Patient liest sie nie (DB-T58, C-3)
DROP POLICY IF EXISTS warning_signs_select ON public.warning_signs;
CREATE POLICY warning_signs_select ON public.warning_signs FOR SELECT TO authenticated
  USING (app.physio_can_see_patient(patient_id));

DROP POLICY IF EXISTS patient_questions_select ON public.patient_questions;
CREATE POLICY patient_questions_select ON public.patient_questions FOR SELECT TO authenticated
  USING (app.physio_can_see_patient(patient_id) OR patient_id = app.current_patient_id());

-- Trigger: t10 Schreibsperre, t20 injury_id (BEFORE); t50 Warnzeichen (AFTER)
DROP TRIGGER IF EXISTS t10_lock_patient_for_write ON public.daily_checkups;
CREATE TRIGGER t10_lock_patient_for_write
  BEFORE INSERT OR UPDATE OR DELETE ON public.daily_checkups
  FOR EACH ROW EXECUTE FUNCTION app.lock_patient_for_write();
DROP TRIGGER IF EXISTS t20_set_injury_id ON public.daily_checkups;
CREATE TRIGGER t20_set_injury_id
  BEFORE INSERT ON public.daily_checkups
  FOR EACH ROW EXECUTE FUNCTION app.set_injury_id();

DROP TRIGGER IF EXISTS t10_lock_patient_for_write ON public.warning_signs;
CREATE TRIGGER t10_lock_patient_for_write
  BEFORE INSERT OR UPDATE OR DELETE ON public.warning_signs
  FOR EACH ROW EXECUTE FUNCTION app.lock_patient_for_write();

DROP TRIGGER IF EXISTS t10_lock_patient_for_write ON public.patient_questions;
CREATE TRIGGER t10_lock_patient_for_write
  BEFORE INSERT OR UPDATE OR DELETE ON public.patient_questions
  FOR EACH ROW EXECUTE FUNCTION app.lock_patient_for_write();
DROP TRIGGER IF EXISTS t20_set_injury_id ON public.patient_questions;
CREATE TRIGGER t20_set_injury_id
  BEFORE INSERT ON public.patient_questions
  FOR EACH ROW EXECUTE FUNCTION app.set_injury_id();

-- ---------------------------------------------------------------------------
-- app.raise_warning_signs: Warnzeichen aus dem Tages-Check-up (6.9)
-- Reihenfolgeunabhaengig: Beim Eingang des Check-ups fuer Tag X werden ausgewertet
--   * pain_high, swelling_severe fuer X (haengen nur an der eigenen Zeile),
--   * pain_rise fuer X und X+1 (der Vortag kann verspaetet gekommen sein),
--   * mood_low_streak fuer X und alle vorhandenen Folgetage der zusammenhaengenden Kette.
-- Alles je Verletzung (injury_id des neuen Check-ups). ON CONFLICT DO NOTHING: vorhandene Zeichen
-- bleiben, nichts wird geloescht; die Menge haengt nur von den Check-up-Daten ab.
-- trigger_checkup_id = NEW.id an allen in diesem Eingang angelegten Zeichen.
-- notify_patient: true fuer Schmerz/Schwellung, false fuer die Stimmungs-Kette (C-3).
-- Ein Advisory-Lock je Patient serialisiert gleichzeitige Eingaenge (jede Auswertung sieht die
-- festgeschriebenen Zeilen der anderen).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app.raise_warning_signs() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  r_high  jsonb;
  r_rise  jsonb;
  r_swell jsonb;
  r_mood  jsonb;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(
            pg_catalog.hashtextextended('daily_checkups:' || NEW.patient_id::text, 0));

  SELECT w.rule INTO r_high FROM public.warning_rules w
   WHERE w.id = 'pain_high' AND w.active ORDER BY w.version DESC LIMIT 1;
  SELECT w.rule INTO r_rise FROM public.warning_rules w
   WHERE w.id = 'pain_rise' AND w.active ORDER BY w.version DESC LIMIT 1;
  SELECT w.rule INTO r_swell FROM public.warning_rules w
   WHERE w.id = 'swelling_severe' AND w.active ORDER BY w.version DESC LIMIT 1;
  SELECT w.rule INTO r_mood FROM public.warning_rules w
   WHERE w.id = 'mood_low_streak' AND w.active ORDER BY w.version DESC LIMIT 1;

  IF r_high IS NOT NULL AND NEW.pain >= (r_high ->> 'min')::integer THEN
    INSERT INTO public.warning_signs
           (patient_id, source, layer, reason_code, daily_checkup_id, local_day, notify_patient, trigger_checkup_id)
    VALUES (NEW.patient_id, 'checkup', 'server', 'pain_high', NEW.id, NEW.local_day, true, NEW.id)
    ON CONFLICT DO NOTHING;
  END IF;

  IF r_swell IS NOT NULL AND NEW.swelling >= (r_swell ->> 'min')::integer THEN
    INSERT INTO public.warning_signs
           (patient_id, source, layer, reason_code, daily_checkup_id, local_day, notify_patient, trigger_checkup_id)
    VALUES (NEW.patient_id, 'checkup', 'server', 'swelling_severe', NEW.id, NEW.local_day, true, NEW.id)
    ON CONFLICT DO NOTHING;
  END IF;

  -- Anstieg zum Vortag derselben Verletzung: fuer X und, falls schon vorhanden, X+1
  IF r_rise IS NOT NULL THEN
    INSERT INTO public.warning_signs
           (patient_id, source, layer, reason_code, daily_checkup_id, local_day, notify_patient, trigger_checkup_id)
    SELECT c.patient_id, 'checkup', 'server', 'pain_rise', c.id, c.local_day, true, NEW.id
      FROM public.daily_checkups c
      JOIN public.daily_checkups pv
        ON pv.patient_id = c.patient_id AND pv.injury_id = c.injury_id AND pv.local_day = c.local_day - 1
     WHERE c.patient_id = NEW.patient_id
       AND c.injury_id = NEW.injury_id
       AND c.local_day IN (NEW.local_day, NEW.local_day + 1)
       AND c.pain - pv.pain >= (r_rise ->> 'delta')::integer
    ON CONFLICT DO NOTHING;
  END IF;

  -- Stimmungs-Kette: aufeinanderfolgende Kalendertage derselben Verletzung mit Check-up und
  -- mood <= mood_max; ab dem days-ten Tag der Kette je Tag ein Zeichen (Tag 5, 6, 7, ...).
  IF r_mood IS NOT NULL THEN
    INSERT INTO public.warning_signs
           (patient_id, source, layer, reason_code, daily_checkup_id, local_day, notify_patient, trigger_checkup_id)
    SELECT r.patient_id, 'checkup', 'server', 'mood_low_streak', r.id, r.local_day, false, NEW.id
      FROM (SELECT g.patient_id, g.id, g.local_day,
                   pg_catalog.row_number() OVER (PARTITION BY g.grp ORDER BY g.local_day) AS n
              FROM (SELECT c.patient_id, c.id, c.local_day,
                           c.local_day - (pg_catalog.row_number() OVER (ORDER BY c.local_day))::integer AS grp
                      FROM public.daily_checkups c
                     WHERE c.patient_id = NEW.patient_id
                       AND c.injury_id = NEW.injury_id
                       AND c.mood <= (r_mood ->> 'mood_max')::integer) g) r
     WHERE r.n >= (r_mood ->> 'days')::integer
       AND r.local_day >= NEW.local_day
    ON CONFLICT DO NOTHING;
  END IF;

  RETURN NULL;
END
$$;

DROP TRIGGER IF EXISTS t50_raise_warning_signs ON public.daily_checkups;
CREATE TRIGGER t50_raise_warning_signs
  AFTER INSERT ON public.daily_checkups
  FOR EACH ROW EXECUTE FUNCTION app.raise_warning_signs();

REVOKE EXECUTE ON FUNCTION app.raise_warning_signs() FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- submit_daily_checkup: Rueckgabe nur warning_raised
--   = es gibt ein Warnzeichen mit notify_patient = true, trigger_checkup_id = p_id und
--   daily_checkup_id = p_id (nur Zeichen fuer den eigenen Tag; ein nachtraegliches pain_rise fuer
--   einen Folgetag meldet der verspaetete Check-up nicht)
--   (die Stimmungs-Kette zaehlt nicht, DB-T58). Wiederholung derselben ID: gleiche Antwort.
-- Pruefreihenfolge ohne Orakel: Aufrufer, Sperre, Werte, Tag, erst dann Datenzugriff auf Check-ups.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.submit_daily_checkup(
  p_id uuid, p_local_day date, p_pain integer, p_wellbeing integer, p_motivation integer,
  p_swelling integer, p_limitations text, p_mood integer)
RETURNS boolean
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_uid       uuid := app.uid();
  v_patient   uuid := app.current_patient_id();
  v_bound_at  timestamptz;
  v_exist_p   uuid;
  v_exist_day date;
BEGIN
  -- (1) Aufrufer: nur der gebundene, aktive Patient; fuer alle anderen einheitlich not_allowed
  IF v_patient IS NULL THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  -- (2) Patient unter Sperre (wartet auf delete_my_data/Neubindung, blockiert diese bis Ende)
  SELECT pt.bound_at INTO v_bound_at
    FROM public.patients pt
   WHERE pt.id = v_patient AND pt.auth_user_id = v_uid AND pt.status = 'active'
     FOR SHARE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'patient_not_active' USING ERRCODE = '42501';
  END IF;

  -- (3) Werte (nur Eingaben, kein Datenzugriff)
  IF p_id IS NULL THEN
    RAISE EXCEPTION 'id_required' USING ERRCODE = '22023';
  END IF;
  IF p_pain IS NULL OR p_pain NOT BETWEEN 0 AND 10
     OR p_wellbeing IS NULL OR p_wellbeing NOT BETWEEN 1 AND 5
     OR p_motivation IS NULL OR p_motivation NOT BETWEEN 1 AND 5
     OR p_swelling IS NULL OR p_swelling NOT BETWEEN 0 AND 3
     OR p_mood IS NULL OR p_mood NOT BETWEEN 1 AND 5 THEN
    RAISE EXCEPTION 'invalid_value' USING ERRCODE = '22023';
  END IF;
  IF p_limitations IS NULL OR p_limitations NOT IN ('none', 'mild', 'marked', 'severe') THEN
    RAISE EXCEPTION 'invalid_limitations' USING ERRCODE = '22023';
  END IF;

  -- (4) Tagesgrenze fuer Warteschlangen-Eintraege (6.7 Nr. 3, B-35): Bindungstag - 1 <= local_day
  -- <= UTC-Datum + 1, kein Hoechstalter; invalid_local_day wird in der App zurueckgestellt.
  IF p_local_day IS NULL
     OR p_local_day < (v_bound_at AT TIME ZONE 'UTC')::date - 1
     OR p_local_day > app.utc_today() + 1 THEN
    RAISE EXCEPTION 'invalid_local_day' USING ERRCODE = '22023';
  END IF;

  -- (5) Eingaenge desselben Patienten nacheinander (auch fuer Seed-Pfade im Trigger): so sieht jede
  -- Auswertung die festgeschriebenen Check-ups der anderen und der Tag bleibt eindeutig.
  PERFORM pg_catalog.pg_advisory_xact_lock(
            pg_catalog.hashtextextended('daily_checkups:' || v_patient::text, 0));

  -- (6) Wiederholung derselben ID: Erfolg mit gleicher Antwort, aber nur fuer denselben Patienten
  -- und denselben Tag
  SELECT dc.patient_id, dc.local_day INTO v_exist_p, v_exist_day
    FROM public.daily_checkups dc WHERE dc.id = p_id;
  IF FOUND THEN
    IF v_exist_p IS DISTINCT FROM v_patient OR v_exist_day IS DISTINCT FROM p_local_day THEN
      RAISE EXCEPTION 'idempotency_mismatch' USING ERRCODE = 'P0001';
    END IF;
    RETURN EXISTS (SELECT 1 FROM public.warning_signs ws
                    WHERE ws.patient_id = v_patient AND ws.trigger_checkup_id = p_id
                      AND ws.daily_checkup_id = p_id
                      AND ws.notify_patient);
  END IF;

  -- (7) zweiter Check-up desselben Tages mit anderer ID
  IF EXISTS (SELECT 1 FROM public.daily_checkups dc
              WHERE dc.patient_id = v_patient AND dc.local_day = p_local_day) THEN
    RAISE EXCEPTION 'already_submitted' USING ERRCODE = 'P0001';
  END IF;

  -- (8) Einfuegen; injury_id setzt t20 (MINOR-G), Warnzeichen t50 (AFTER INSERT)
  INSERT INTO public.daily_checkups
         (id, patient_id, local_day, pain, wellbeing, motivation, swelling, limitations, mood)
  VALUES (p_id, v_patient, p_local_day, p_pain, p_wellbeing, p_motivation, p_swelling, p_limitations, p_mood);

  RETURN EXISTS (SELECT 1 FROM public.warning_signs ws
                  WHERE ws.patient_id = v_patient AND ws.trigger_checkup_id = p_id
                      AND ws.daily_checkup_id = p_id
                    AND ws.notify_patient);
END
$$;

-- ---------------------------------------------------------------------------
-- ask_physio: Frage an den Physio (kein Chat, keine Antwort); idempotent
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ask_physio(p_id uuid, p_text text)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_uid     uuid := app.uid();
  v_patient uuid := app.current_patient_id();
  v_rows    integer;
  v_exist_p uuid;
BEGIN
  IF v_patient IS NULL THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  PERFORM 1 FROM public.patients pt
   WHERE pt.id = v_patient AND pt.auth_user_id = v_uid AND pt.status = 'active'
     FOR SHARE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'patient_not_active' USING ERRCODE = '42501';
  END IF;

  IF p_id IS NULL THEN
    RAISE EXCEPTION 'id_required' USING ERRCODE = '22023';
  END IF;
  IF p_text IS NULL OR pg_catalog.btrim(p_text, E' \t\r\n') = '' THEN
    RAISE EXCEPTION 'invalid_text' USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.char_length(p_text) > 500 THEN
    RAISE EXCEPTION 'text_too_long' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.patient_questions (id, patient_id, text)
  VALUES (p_id, v_patient, p_text)
  ON CONFLICT (id) DO NOTHING;
  GET DIAGNOSTICS v_rows = ROW_COUNT;

  IF v_rows = 0 THEN
    -- gleiche ID erneut: Erfolg ohne Wirkung, aber nur fuer denselben Patienten
    SELECT q.patient_id INTO v_exist_p FROM public.patient_questions q WHERE q.id = p_id;
    IF v_exist_p IS DISTINCT FROM v_patient THEN
      RAISE EXCEPTION 'idempotency_mismatch' USING ERRCODE = 'P0001';
    END IF;
  END IF;
END
$$;

-- ---------------------------------------------------------------------------
-- delete_my_data: Rumpf aus Migration 08, zusaetzlich Warnzeichen, Tages-Check-ups und Fragen
-- (Warnzeichen vor den Check-ups; Notizen und Verletzungen bleiben bei der Praxis)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delete_my_data()
RETURNS text
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_uid     uuid := app.uid();
  v_patient uuid;
  v_status  text;
BEGIN
  IF v_uid IS NULL OR app.current_physio_practice() IS NOT NULL
     OR EXISTS (SELECT 1 FROM public.physios ph WHERE ph.id = v_uid) THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  -- wartet auf laufende Schreibvorgaenge (FOR SHARE) und blockiert neue (M-4)
  SELECT pt.id, pt.status INTO v_patient, v_status
    FROM public.patients pt WHERE pt.auth_user_id = v_uid FOR UPDATE;
  IF v_patient IS NULL OR v_status NOT IN ('active', 'deleting') THEN
    RETURN 'already_deleted';
  END IF;

  -- vom Patienten erzeugte Daten, solange der Status noch active ist (NEU-1)
  DELETE FROM public.warning_signs ws WHERE ws.patient_id = v_patient;
  DELETE FROM public.daily_checkups dc WHERE dc.patient_id = v_patient;
  DELETE FROM public.patient_questions pq WHERE pq.patient_id = v_patient;
  DELETE FROM public.session_checkup_items sci WHERE sci.patient_id = v_patient;
  DELETE FROM public.session_checkups sc WHERE sc.patient_id = v_patient;
  DELETE FROM public.exercise_results er WHERE er.patient_id = v_patient;
  DELETE FROM public.training_sessions ts WHERE ts.patient_id = v_patient;
  DELETE FROM public.appointments ap WHERE ap.patient_id = v_patient AND ap.created_by_role = 'patient';
  DELETE FROM public.consents c WHERE c.patient_id = v_patient;
  DELETE FROM public.account_events ae WHERE ae.patient_id = v_patient;

  -- bleibt bei der Praxis: Patientenzeile, Verletzungen, Plaene, Akte, Physio-Termine, Notizen (O-9)
  UPDATE public.patients pt
     SET manny_look = NULL, auth_user_id = NULL, status = 'access_deleted'
   WHERE pt.id = v_patient;
  -- Einladungen nach der Patientenzeile (Sperrreihenfolge, MINOR-1)
  UPDATE public.invitations i SET revoked_at = app.utc_now()
   WHERE i.patient_id = v_patient AND i.redeemed_at IS NULL AND i.revoked_at IS NULL;
  -- keine Auth-UUID zurueckbehalten (F2-1R NIT-4); eingeloest bleibt ueber redeemed_at erkennbar
  UPDATE public.invitations i SET redeemed_by = NULL
   WHERE i.patient_id = v_patient AND i.redeemed_by IS NOT NULL;
  DELETE FROM public.redeem_attempts ra WHERE ra.uid = v_uid;

  -- Auth-Konto des Aufrufers (B-7; im echten Stack in L9 zu bestaetigen, R2-12)
  DELETE FROM auth.users u WHERE u.id = v_uid;
  RETURN 'ok';
END
$$;

-- ---------------------------------------------------------------------------
-- EXECUTE nur fuer authenticated
-- ---------------------------------------------------------------------------
REVOKE EXECUTE ON FUNCTION
  public.submit_daily_checkup(uuid, date, integer, integer, integer, integer, text, integer),
  public.ask_physio(uuid, text),
  public.delete_my_data()
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION
  public.submit_daily_checkup(uuid, date, integer, integer, integer, integer, text, integer),
  public.ask_physio(uuid, text),
  public.delete_my_data()
TO authenticated;
