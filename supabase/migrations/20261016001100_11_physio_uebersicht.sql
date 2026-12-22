-- L7 / Migration 11 (F2-8a): Physio-Patientenuebersicht: practice_notes, mark_question_discussed,
-- mark_warnings_seen, start_new_injury (mit Neubewertung der Wechseltag-Check-ups), Sichten fuer die
-- Kacheln 2 bis 8 und die Historie, L5-Auflagen (ask_physio, Unicode-Leerraum, set_injury_id)
-- (Plan F2-8, Abschnitt 1; Plan Ausschnitt 2 v2.3, 6.2 bis 6.4, 6.8 bis 6.10, 6.12 bis 6.14; Brief-Ergaenzung 7).
-- Idempotent (IF NOT EXISTS, CREATE OR REPLACE, DROP POLICY/TRIGGER IF EXISTS, REVOKE/GRANT wiederholbar).
-- Migrationen 01 bis 10 bleiben unveraendert; neu gefasst werden hier per CREATE OR REPLACE nur
-- app.set_injury_id() und public.ask_physio(uuid, text).
--
-- Fehlercodes (Meldungstext = Code fuer die App):
--   42501  not_allowed (Aufrufer; unbekannte und fremde IDs gleich beantwortet), foreign_template,
--          no_active_injury (nur noch ohne jede Verletzung)
--   22023  invalid_value (NULL-Wert), id_required, injury_or_template_required, invalid_local_day,
--          invalid_text, text_too_long, invalid_payload
--   P0001  conflict (start_new_injury: aktive Verletzung weicht von der erwarteten ab),
--          idempotency_mismatch (gleiche ID, anderer Patient)
--
-- Entscheidungen des Nutzers (fuer diese Migration massgeblich):
--   * Eine Verletzung wird nie ohne neue abgeschlossen: kein close_injury, nur start_new_injury (O-29, F2 = nein).
--   * Warnzeichen gelten als gesehen beim Oeffnen der Uebersicht: mark_warnings_seen mit den angezeigten IDs.
--   * Kachel 5 "Uebungen gut/schlecht" zeigt die letzten 30 Tage: die Sicht liefert Tageszeilen, die App summiert
--     das Fenster (R2-23: kein Servertag in Verhaeltnissen).
--   * Notizen: hoechstens 2000 Zeichen, nicht aenderbar und nicht loeschbar (O-26).
--
-- Annahmen dieser Migration (im Rueckmeldungsblock des Pakets einzeln genannt):
--   A1  start_new_injury prueft die vorhandene p_id (Wiederholung) direkt nach den Sperren und vor den
--       Eingabepruefungen, damit eine Wiederholung nicht an einem inzwischen abgelaufenen Tag scheitert
--       (gleiche Idee wie bei ask_physio, Auflage 2).
--   A2  Beim Wechsel werden nur pain_rise und mood_low_streak ab dem fruehesten umgehaengten Tag geloescht,
--       sofern die Sollmenge sie nicht mehr enthaelt; pain_high und swelling_severe nie.
--   A3  Der Streak (v_training_since_last_appointment) ist der zuletzt gemeldete Wert aller Sessions des
--       Patienten (nicht nur der aktiven Verletzung): der Streak bleibt ueber den Wechsel (B-26).
--   A4  v_exercise_feedback liefert eine Zeile je Patient, Verletzung, Tag und Uebung; die App summiert
--       "letzte 30 Tage" mit ihrer Uhr.

-- ---------------------------------------------------------------------------
-- app.is_blank_text: leer, wenn nach Entfernen der Zeichen aus kBlankCodeUnits (text_trim.dart) nichts bleibt.
-- Nicht als CHECK (authenticated braeuchte sonst EXECUTE beim direkten INSERT), sondern in den Definer-
-- Funktionen und im Notiz-Trigger. Die Liste steht auch in tests/fixtures/blank_text/ (DB-T92).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app.is_blank_text(p_text text) RETURNS boolean
LANGUAGE sql IMMUTABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT p_text IS NULL
         OR pg_catalog.translate(
              p_text,
              E'\t\n\u000b\f\r \u0085\u00a0\u1680\u180e\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009'
              || E'\u200a\u200b\u200c\u200d\u2028\u2029\u202f\u205f\u2060\u3000\ufeff',
              '') = ''
$$;

-- ---------------------------------------------------------------------------
-- app.set_injury_id (Rumpf aus Migration 09): Zweig Fragen und Notizen (Auflage 2/MINOR 3 aus L5):
-- aktive Verletzung, sonst die zuletzt gestartete; no_active_injury nur noch ohne jede Verletzung.
-- Eine Frage in der Luecke zwischen zwei Verletzungen geht damit nicht verloren (Regel wie F3, Migration 09).
-- ---------------------------------------------------------------------------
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
    -- Fragen, Notizen (kein local_day): aktive Verletzung beim Eingang (B-32), sonst die zuletzt gestartete
    v_injury := coalesce(
      app.active_injury_id_internal(NEW.patient_id),
      (SELECT i.id FROM public.injuries i
        WHERE i.patient_id = NEW.patient_id
        ORDER BY i.started_on DESC, i.created_at DESC, i.id DESC
        LIMIT 1));
    IF v_injury IS NULL THEN
      RAISE EXCEPTION 'no_active_injury' USING ERRCODE = '42501';
    END IF;
  END IF;
  NEW.injury_id := v_injury;
  RETURN NEW;
END
$$;

-- ---------------------------------------------------------------------------
-- patients.first_bound_at (F2-8aK, M2): Zeitpunkt der ERSTEN Bindung. redeem_invitation ueberschreibt bound_at
-- bei jeder Neubindung (Geraetewechsel); Kachel 4 zaehlt aber ab der ersten Bindung (Entscheidung des Nutzers).
--   * Pflege ausschliesslich per Trigger t05_keep_first_bound_at (Migration 05 bleibt unveraendert):
--     INSERT: first_bound_at, sonst bound_at; UPDATE: einmal gesetzt unveraenderlich (auch gegen direktes
--     Schreiben), sonst bound_at. Erst ab dem ersten bound_at gesetzt, nie zurueckgesetzt.
--   * Backfill bestehender Zeilen: fruehestes Ereignis 'bound' aus account_events, sonst bound_at. Bei bereits
--     neu gebundenen Patienten ohne solches Ereignis ist das der Zeitpunkt der letzten Bindung (Naeherung).
--   * delete_my_data (Migration 05/08/09) loescht account_events, laesst die Patientenzeile aber stehen: die
--     Spalte bleibt wie bound_at erhalten (kein Gesundheitsdatum, Verlauf der Praxis bleibt, O-9).
--   * Lesen fuer authenticated wie bound_at (Spalten-Grant); Schreiben nur ueber den Trigger (kein UPDATE-Grant).
-- ---------------------------------------------------------------------------
ALTER TABLE public.patients ADD COLUMN IF NOT EXISTS first_bound_at timestamptz;

CREATE OR REPLACE FUNCTION app.keep_first_bound_at() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    NEW.first_bound_at := coalesce(OLD.first_bound_at, NEW.first_bound_at, NEW.bound_at);
  ELSE
    NEW.first_bound_at := coalesce(NEW.first_bound_at, NEW.bound_at);
  END IF;
  RETURN NEW;
END
$$;

DROP TRIGGER IF EXISTS t05_keep_first_bound_at ON public.patients;
CREATE TRIGGER t05_keep_first_bound_at
  BEFORE INSERT OR UPDATE ON public.patients
  FOR EACH ROW EXECUTE FUNCTION app.keep_first_bound_at();

UPDATE public.patients pt
   SET first_bound_at = coalesce(
         (SELECT pg_catalog.min(ae.at) FROM public.account_events ae
           WHERE ae.patient_id = pt.id AND ae.kind = 'bound'),
         pt.bound_at)
 WHERE pt.first_bound_at IS NULL AND pt.bound_at IS NOT NULL;

GRANT SELECT (first_bound_at) ON public.patients TO authenticated;

-- ---------------------------------------------------------------------------
-- Tabelle practice_notes (Plan 6.2, 6.10, O-26): Notizen der Praxis, der Patient sieht nichts.
-- Schreibweg: direktes INSERT unter RLS (wie die Akte); kein UPDATE/DELETE fuer authenticated.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.practice_notes (
  id         uuid PRIMARY KEY,                                     -- Client-ID (Wiederholung = 23505)
  patient_id uuid NOT NULL REFERENCES public.patients (id),
  injury_id  uuid NOT NULL,                                        -- Trigger t20: aktive bzw. zuletzt gestartete Verletzung
  author_id  uuid REFERENCES public.physios (id) ON DELETE SET NULL,  -- Trigger t10: Aufrufer; Physio geloescht -> NULL
  created_at timestamptz NOT NULL DEFAULT now(),                   -- Trigger t10: Serverzeit
  text       text NOT NULL CHECK (btrim(text, E' \t\r\n') <> '' AND char_length(text) <= 2000),
  FOREIGN KEY (injury_id, patient_id) REFERENCES public.injuries (id, patient_id)
);
CREATE INDEX IF NOT EXISTS practice_notes_patient_idx ON public.practice_notes (patient_id, created_at);
CREATE INDEX IF NOT EXISTS practice_notes_injury_idx ON public.practice_notes (injury_id);

ALTER TABLE public.practice_notes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.practice_notes FROM anon, authenticated;
GRANT SELECT, INSERT ON public.practice_notes TO authenticated;

-- nur Physios der Praxis des Patienten; keine Patientenklausel (DB-T50)
DROP POLICY IF EXISTS practice_notes_select ON public.practice_notes;
CREATE POLICY practice_notes_select ON public.practice_notes FOR SELECT TO authenticated
  USING (app.physio_can_see_patient(patient_id));
DROP POLICY IF EXISTS practice_notes_insert ON public.practice_notes;
CREATE POLICY practice_notes_insert ON public.practice_notes FOR INSERT TO authenticated
  WITH CHECK (app.physio_can_see_patient(patient_id));

-- t10 (vor t20!): Aufrufer zuerst, damit no_active_injury nichts ueber fremde Patienten verraet.
-- Ueberschreibt author_id und created_at; privilegierte Sitzungen (Seed) behalten gelieferte Werte.
CREATE OR REPLACE FUNCTION app.set_note_author() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NOT app.is_privileged_session() THEN
    IF NEW.patient_id IS NULL OR NOT app.physio_can_see_patient(NEW.patient_id) THEN
      RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
    END IF;
    NEW.author_id := app.uid();
    NEW.created_at := app.utc_now();
  END IF;
  IF app.is_blank_text(NEW.text) THEN
    RAISE EXCEPTION 'invalid_text' USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.char_length(NEW.text) > 2000 THEN
    RAISE EXCEPTION 'text_too_long' USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END
$$;

DROP TRIGGER IF EXISTS t10_set_note_author ON public.practice_notes;
CREATE TRIGGER t10_set_note_author
  BEFORE INSERT ON public.practice_notes
  FOR EACH ROW EXECUTE FUNCTION app.set_note_author();
DROP TRIGGER IF EXISTS t20_set_injury_id ON public.practice_notes;
CREATE TRIGGER t20_set_injury_id
  BEFORE INSERT ON public.practice_notes
  FOR EACH ROW EXECUTE FUNCTION app.set_injury_id();

-- ---------------------------------------------------------------------------
-- app.expected_checkup_warnings: Sollmenge der Check-up-Warnzeichen eines Patienten aus den aktiven
-- Regeln (gleiche Auswertung wie app.raise_warning_signs, aber ueber alle Check-ups und je Verletzung).
-- Grundlage fuer die Neubewertung beim Verletzungswechsel; DB-T88 vergleicht beide Wege.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app.expected_checkup_warnings(p uuid)
RETURNS TABLE (reason_code text, daily_checkup_id uuid, local_day date)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  WITH r AS (
    SELECT (SELECT w.rule FROM public.warning_rules w WHERE w.id = 'pain_high' AND w.active ORDER BY w.version DESC LIMIT 1) AS r_high,
           (SELECT w.rule FROM public.warning_rules w WHERE w.id = 'pain_rise' AND w.active ORDER BY w.version DESC LIMIT 1) AS r_rise,
           (SELECT w.rule FROM public.warning_rules w WHERE w.id = 'swelling_severe' AND w.active ORDER BY w.version DESC LIMIT 1) AS r_swell,
           (SELECT w.rule FROM public.warning_rules w WHERE w.id = 'mood_low_streak' AND w.active ORDER BY w.version DESC LIMIT 1) AS r_mood
  ), c AS (
    SELECT dc.id, dc.injury_id, dc.local_day, dc.pain, dc.swelling, dc.mood
      FROM public.daily_checkups dc WHERE dc.patient_id = p
  )
  SELECT 'pain_high'::text, c.id, c.local_day
    FROM c, r WHERE r.r_high IS NOT NULL AND c.pain >= (r.r_high ->> 'min')::integer
  UNION ALL
  SELECT 'swelling_severe'::text, c.id, c.local_day
    FROM c, r WHERE r.r_swell IS NOT NULL AND c.swelling >= (r.r_swell ->> 'min')::integer
  UNION ALL
  SELECT 'pain_rise'::text, c.id, c.local_day
    FROM c
    JOIN c pv ON pv.injury_id = c.injury_id AND pv.local_day = c.local_day - 1
    CROSS JOIN r
   WHERE r.r_rise IS NOT NULL AND c.pain - pv.pain >= (r.r_rise ->> 'delta')::integer
  UNION ALL
  SELECT 'mood_low_streak'::text, g.id, g.local_day
    FROM (SELECT x.id, x.local_day,
                 pg_catalog.row_number() OVER (PARTITION BY x.injury_id, x.grp ORDER BY x.local_day) AS n
            FROM (SELECT c.id, c.local_day, c.injury_id,
                         c.local_day - (pg_catalog.row_number() OVER (PARTITION BY c.injury_id ORDER BY c.local_day))::integer AS grp
                    FROM c, r
                   WHERE r.r_mood IS NOT NULL AND c.mood <= (r.r_mood ->> 'mood_max')::integer) x) g,
         r
   WHERE g.n >= (r.r_mood ->> 'days')::integer
$$;

-- ---------------------------------------------------------------------------
-- app.reassign_checkups_after_injury_change (Auflage 1, f2-6-plan MINOR 1):
--   * haengt Tages-Check-ups um, deren Verletzung nach app.injury_for_patient_day nun abweicht
--     (dieselbe Funktion wie beim Eingang, damit es keine zweite Regel gibt)
--   * loescht pain_rise und mood_low_streak ab dem fruehesten umgehaengten Tag, sofern die Sollmenge sie
--     nicht mehr enthaelt (Vortag bzw. Kette gehoert jetzt zur anderen Verletzung)
--   * pain_high und swelling_severe haengen nur am eigenen Tag und bleiben samt seen_at
--   * neue Zeichen entstehen dabei nicht (Umhaengen kuerzt nur Ketten der alten Verletzung)
-- Nur aus start_new_injury, unter Patienten- und Advisory-Sperre.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app.reassign_checkups_after_injury_change(p uuid) RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_min date;
BEGIN
  WITH moved AS (
    UPDATE public.daily_checkups dc
       SET injury_id = app.injury_for_patient_day(dc.patient_id, dc.local_day)
     WHERE dc.patient_id = p
       AND dc.injury_id IS DISTINCT FROM app.injury_for_patient_day(dc.patient_id, dc.local_day)
    RETURNING dc.local_day)
  SELECT pg_catalog.min(m.local_day) INTO v_min FROM moved m;

  IF v_min IS NULL THEN
    RETURN;
  END IF;

  DELETE FROM public.warning_signs ws
   WHERE ws.patient_id = p
     AND ws.source = 'checkup'
     AND ws.reason_code IN ('pain_rise', 'mood_low_streak')
     AND ws.local_day >= v_min
     AND NOT EXISTS (SELECT 1 FROM app.expected_checkup_warnings(p) e
                      WHERE e.reason_code = ws.reason_code AND e.local_day = ws.local_day);
END
$$;

-- ---------------------------------------------------------------------------
-- mark_question_discussed: Frage "besprochen" setzen oder zuruecknehmen (nur Physio der Praxis)
-- Pruefreihenfolge: Aufrufer (unbekannte, fremde und NULL-ID gleich), Wert, Sperre, Schreiben.
-- Gleicher Zustand erneut = Erfolg ohne Wirkung (Zeitpunkt und Physio bleiben).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.mark_question_discussed(p_question_id uuid, p_discussed boolean)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_patient uuid;
  v_status  text;
BEGIN
  -- (1) Aufrufer: Frage suchen und Zugehoerigkeit ihres Patienten pruefen
  SELECT q.patient_id INTO v_patient FROM public.patient_questions q WHERE q.id = p_question_id;
  IF v_patient IS NULL OR NOT app.physio_can_see_patient(v_patient) THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  -- (2) Wert
  IF p_discussed IS NULL THEN
    RAISE EXCEPTION 'invalid_value' USING ERRCODE = '22023';
  END IF;

  -- (3) Sperre: Patient vor Frage (wartet auf delete_my_data, Sperrreihenfolge wie die anderen Schreibwege)
  PERFORM 1 FROM public.patients pt WHERE pt.id = v_patient FOR NO KEY UPDATE;
  SELECT q.status INTO v_status FROM public.patient_questions q WHERE q.id = p_question_id FOR UPDATE;
  IF NOT FOUND THEN
    -- inzwischen geloescht (delete_my_data): wie unbekannt
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  -- (4) setzen bzw. zuruecknehmen; gleicher Zustand = Erfolg ohne Wirkung
  IF p_discussed THEN
    IF v_status <> 'discussed' THEN
      UPDATE public.patient_questions q
         SET status = 'discussed', discussed_at = app.utc_now(), discussed_by = app.uid()
       WHERE q.id = p_question_id;
    END IF;
  ELSE
    IF v_status <> 'open' THEN
      UPDATE public.patient_questions q
         SET status = 'open', discussed_at = NULL, discussed_by = NULL
       WHERE q.id = p_question_id;
    END IF;
  END IF;
END
$$;

-- ---------------------------------------------------------------------------
-- mark_warnings_seen: nur die uebergebenen (angezeigten) Zeichen dieses Patienten mit seen_at IS NULL.
-- Fremde und unbekannte IDs in der Liste werden still uebergangen; ein erst nach dem Laden eingetroffenes
-- Zeichen bleibt ungesehen (Abweichung von der Signatur im Hauptplan 6.4, Plan F2-8 1.2).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.mark_warnings_seen(p_patient_id uuid, p_sign_ids uuid[])
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NOT app.physio_can_see_patient(p_patient_id) THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  IF p_sign_ids IS NULL THEN
    RAISE EXCEPTION 'invalid_value' USING ERRCODE = '22023';
  END IF;

  -- Patient zuerst (wartet auf start_new_injury und delete_my_data), dann die Zeichen
  PERFORM 1 FROM public.patients pt WHERE pt.id = p_patient_id FOR NO KEY UPDATE;

  UPDATE public.warning_signs ws
     SET seen_at = app.utc_now()
   WHERE ws.patient_id = p_patient_id
     AND ws.id = ANY (p_sign_ids)
     AND ws.seen_at IS NULL;
END
$$;

-- ---------------------------------------------------------------------------
-- start_new_injury: schliesst die aktive Verletzung samt Plan, legt eine neue mit leerem oder aus einer
-- Vorlage gefuelltem Plan an (Plan F2-8 1.3). p_id ist die ID der NEUEN Verletzung (Client-ID).
-- p_expected_injury_id ist die Verletzung, die der Physio beim Oeffnen als aktiv sah (NULL: keine).
-- Alles in einer Transaktion; jeder Patientenstatus (wie save_plan, T44).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.start_new_injury(
  p_patient_id         uuid,
  p_id                 uuid,
  p_expected_injury_id uuid,
  p_label              text,
  p_template_id        uuid,
  p_local_day          date,
  p_reference_date     date DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_practice    uuid;
  v_physio      uuid := app.uid();
  v_label_in    text;
  v_label       text;
  v_tpl_label   text;
  v_tpl_payload jsonb;
  v_exist_p     uuid;
  v_active      uuid;
  v_old_plan    uuid;
  v_plan        uuid;
BEGIN
  -- (1) Aufrufer
  IF NOT app.physio_can_see_patient(p_patient_id) THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;
  v_practice := app.current_physio_practice();
  IF p_id IS NULL THEN
    RAISE EXCEPTION 'id_required' USING ERRCODE = '22023';
  END IF;

  -- (2) Sperren: Patient, dann Advisory-Lock der Check-ups (wie submit_daily_checkup), dann Verletzung/Plan
  PERFORM 1 FROM public.patients pt WHERE pt.id = p_patient_id FOR UPDATE;
  PERFORM pg_catalog.pg_advisory_xact_lock(
            pg_catalog.hashtextextended('daily_checkups:' || p_patient_id::text, 0));

  -- (3) Wiederholung: die Verletzung p_id gibt es schon (Antwort ging verloren)
  SELECT i.patient_id INTO v_exist_p FROM public.injuries i WHERE i.id = p_id;
  IF FOUND THEN
    IF v_exist_p IS DISTINCT FROM p_patient_id THEN
      RAISE EXCEPTION 'idempotency_mismatch' USING ERRCODE = 'P0001';
    END IF;
    RETURN;
  END IF;

  -- (4) Eingaben (kein weiterer Datenzugriff ausser der Vorlage)
  v_label_in := CASE WHEN app.is_blank_text(p_label) THEN NULL ELSE pg_catalog.btrim(p_label) END;
  IF v_label_in IS NULL AND p_template_id IS NULL THEN
    RAISE EXCEPTION 'injury_or_template_required' USING ERRCODE = '22023';
  END IF;
  PERFORM app.check_local_day_immediate(p_local_day);
  IF p_template_id IS NOT NULL THEN
    SELECT t.injury_label, t.payload INTO v_tpl_label, v_tpl_payload
      FROM public.plan_templates t
     WHERE t.id = p_template_id
       AND (t.practice_id IS NULL OR t.practice_id = v_practice);
    IF NOT FOUND THEN
      RAISE EXCEPTION 'foreign_template' USING ERRCODE = '42501';
    END IF;
  END IF;
  v_label := coalesce(v_label_in,
                      CASE WHEN app.is_blank_text(v_tpl_label) THEN NULL ELSE pg_catalog.btrim(v_tpl_label) END);
  IF v_label IS NULL THEN
    RAISE EXCEPTION 'injury_or_template_required' USING ERRCODE = '22023';
  END IF;

  -- (5) erwartete Verletzung: sonst hat zwischenzeitlich jemand gewechselt (nichts geaendert)
  SELECT i.id INTO v_active
    FROM public.injuries i WHERE i.patient_id = p_patient_id AND i.closed_on IS NULL;
  IF v_active IS DISTINCT FROM p_expected_injury_id THEN
    RAISE EXCEPTION 'conflict' USING ERRCODE = 'P0001';
  END IF;

  -- (6) Wechseltag nicht vor Beginn oder Abschluss einer vorhandenen Verletzung
  IF EXISTS (SELECT 1 FROM public.injuries i
              WHERE i.patient_id = p_patient_id
                AND (p_local_day < i.started_on OR p_local_day < coalesce(i.closed_on, i.started_on))) THEN
    RAISE EXCEPTION 'invalid_local_day' USING ERRCODE = '22023';
  END IF;

  -- (7) alte Verletzung und ihren Plan schliessen
  IF v_active IS NOT NULL THEN
    SELECT pl.id INTO v_old_plan FROM public.plans pl WHERE pl.injury_id = v_active FOR UPDATE;
    UPDATE public.injuries i SET closed_on = p_local_day WHERE i.id = v_active;
    UPDATE public.plans pl
       SET closed = true, updated_at = app.utc_now(), updated_by = v_physio
     WHERE pl.id = v_old_plan;
  END IF;

  -- (8) neue Verletzung, neuer Plan (leer oder aus der Vorlage)
  INSERT INTO public.injuries (id, patient_id, label, reference_date, started_on)
  VALUES (p_id, p_patient_id, v_label, coalesce(p_reference_date, p_local_day), p_local_day);
  INSERT INTO public.plans (patient_id, injury_id, updated_by, updated_at)
  VALUES (p_patient_id, p_id, v_physio, app.utc_now())
  RETURNING id INTO v_plan;
  IF v_tpl_payload IS NOT NULL THEN
    PERFORM app.copy_template_into_plan(v_plan, v_tpl_payload, v_practice);
  END IF;

  -- (9) Tages-Check-ups ab dem Wechseltag umhaengen, Warnzeichen neu bewerten
  PERFORM app.reassign_checkups_after_injury_change(p_patient_id);
END
$$;

-- ---------------------------------------------------------------------------
-- ask_physio (Rumpf aus Migration 09, Auflagen 2 und 3 aus L5):
--   * nach Aufrufer, Sperre und id_required zuerst die vorhandene ID pruefen (gleicher Patient = Erfolg,
--     sonst idempotency_mismatch), DANN Text und Einfuegen: eine Wiederholung gelingt unabhaengig von der
--     Verletzung und einer verschaerften Textpruefung
--   * Leerraum nach app.is_blank_text (NBSP, \v und weitere unsichtbare Zeichen zaehlen als leer)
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

  -- Wiederholung derselben ID: Erfolg ohne Wirkung, aber nur fuer denselben Patienten
  SELECT q.patient_id INTO v_exist_p FROM public.patient_questions q WHERE q.id = p_id;
  IF FOUND THEN
    IF v_exist_p IS DISTINCT FROM v_patient THEN
      RAISE EXCEPTION 'idempotency_mismatch' USING ERRCODE = 'P0001';
    END IF;
    RETURN;
  END IF;

  IF app.is_blank_text(p_text) THEN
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
    -- gleichzeitiger zweiter Aufruf mit derselben ID: Erfolg, aber nur fuer denselben Patienten
    SELECT q.patient_id INTO v_exist_p FROM public.patient_questions q WHERE q.id = p_id;
    IF v_exist_p IS DISTINCT FROM v_patient THEN
      RAISE EXCEPTION 'idempotency_mismatch' USING ERRCODE = 'P0001';
    END IF;
  END IF;
END
$$;

-- ---------------------------------------------------------------------------
-- Rechte der Funktionen
-- ---------------------------------------------------------------------------
REVOKE EXECUTE ON FUNCTION
  app.is_blank_text(text),
  app.set_note_author(),
  app.keep_first_bound_at(),
  app.expected_checkup_warnings(uuid),
  app.reassign_checkups_after_injury_change(uuid),
  app.set_injury_id()
FROM PUBLIC, anon, authenticated;

REVOKE EXECUTE ON FUNCTION
  public.mark_question_discussed(uuid, boolean),
  public.mark_warnings_seen(uuid, uuid[]),
  public.start_new_injury(uuid, uuid, uuid, text, uuid, date, date),
  public.ask_physio(uuid, text)
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION
  public.mark_question_discussed(uuid, boolean),
  public.mark_warnings_seen(uuid, uuid[]),
  public.start_new_injury(uuid, uuid, uuid, text, uuid, date, date),
  public.ask_physio(uuid, text)
TO authenticated;

-- ---------------------------------------------------------------------------
-- Sichten (alle security_invoker, nur SELECT fuer authenticated). Jede Sicht liest nur Patienten der Praxis
-- des Aufrufers (Gleichheit mit app.current_physio_practice(), nie IS NULL): Patienten, anonyme und
-- ungebundene Sitzungen sehen 0 Zeilen, anon ist verweigert. Kein Servertag in Verhaeltnissen: "heute"
-- setzt die App mit ihrer Uhr ein (R2-23); einzige Ausnahme ist der letzte vergangene Physio-Termin ueber
-- app.patient_list_now() (wie v_patient_list).
-- ---------------------------------------------------------------------------

-- Kachel 2: letzter Tages-Check-up der aktiven Verletzung und Zahl ungesehener Meldungen.
-- unseen_warning_count zaehlt wie v_patient_list (Stimmungs-Zeichen eines trigger_checkup_id = eine Meldung).
CREATE OR REPLACE VIEW public.v_wellbeing_overview
WITH (security_invoker = true) AS
SELECT
  p.id                AS patient_id,
  inj.id              AS injury_id,
  c.local_day         AS last_local_day,
  c.pain              AS pain,
  c.wellbeing         AS wellbeing,
  c.motivation        AS motivation,
  c.swelling          AS swelling,
  c.limitations       AS limitations,
  c.mood              AS mood,
  coalesce(w.cnt, 0)  AS unseen_warning_count
FROM public.patients p
LEFT JOIN LATERAL (
  SELECT i.id
    FROM public.injuries i
   WHERE i.patient_id = p.id AND i.closed_on IS NULL
   ORDER BY i.started_on DESC, i.created_at DESC, i.id DESC
   LIMIT 1
) inj ON true
LEFT JOIN LATERAL (
  SELECT dc.local_day, dc.pain, dc.wellbeing, dc.motivation, dc.swelling, dc.limitations, dc.mood
    FROM public.daily_checkups dc
   WHERE dc.patient_id = p.id AND dc.injury_id = inj.id
   ORDER BY dc.local_day DESC
   LIMIT 1
) c ON true
LEFT JOIN LATERAL (
  SELECT count(DISTINCT CASE WHEN ws.reason_code = 'mood_low_streak'
                             THEN coalesce(ws.trigger_checkup_id::text, ws.id::text)
                             ELSE ws.id::text END) AS cnt
    FROM public.warning_signs ws
   WHERE ws.patient_id = p.id AND ws.seen_at IS NULL
) w ON true
WHERE p.practice_id = app.current_physio_practice();

-- Kachel 2 (Detail): je Meldung eine Zeile, ueber alle Verletzungen (wie die Liste).
-- Gruppierung (6.9, N-16): Stimmungs-Zeichen mit gleicher trigger_checkup_id = eine Meldung; alle anderen
-- Zeichen je eine Meldung. local_days, sign_ids, checkup_ids aufsteigend nach Tag. unseen = mindestens ein
-- Zeichen der Meldung hat seen_at IS NULL. pain/previous_pain: nur bei Einzelmeldungen (Schmerz hoch/gestiegen):
-- Schmerz des Check-ups der Meldung und des Vortags derselben Verletzung (NULL, wenn es ihn nicht gibt).
CREATE OR REPLACE VIEW public.v_warning_messages
WITH (security_invoker = true) AS
SELECT
  ws.patient_id AS patient_id,
  ws.reason_code AS reason_code,
  (array_agg(dc.injury_id ORDER BY ws.local_day NULLS LAST, ws.id))[1] AS injury_id,
  max(ws.created_at) AS created_at,
  coalesce(array_agg(ws.local_day ORDER BY ws.local_day, ws.id) FILTER (WHERE ws.local_day IS NOT NULL),
           ARRAY[]::date[]) AS local_days,
  array_agg(ws.id ORDER BY ws.local_day NULLS LAST, ws.id) AS sign_ids,
  coalesce(array_agg(ws.daily_checkup_id ORDER BY ws.local_day, ws.id) FILTER (WHERE ws.daily_checkup_id IS NOT NULL),
           ARRAY[]::uuid[]) AS checkup_ids,
  bool_or(ws.seen_at IS NULL) AS unseen,
  CASE WHEN ws.reason_code <> 'mood_low_streak' THEN max(dc.pain) END AS pain,
  CASE WHEN ws.reason_code <> 'mood_low_streak' THEN max(pv.pain) END AS previous_pain
FROM public.warning_signs ws
JOIN public.patients p ON p.id = ws.patient_id AND p.practice_id = app.current_physio_practice()
LEFT JOIN public.daily_checkups dc ON dc.id = ws.daily_checkup_id AND dc.patient_id = ws.patient_id
LEFT JOIN public.daily_checkups pv ON pv.patient_id = dc.patient_id AND pv.injury_id = dc.injury_id
                                  AND pv.local_day = dc.local_day - 1
GROUP BY ws.patient_id, ws.reason_code,
         CASE WHEN ws.reason_code = 'mood_low_streak'
              THEN coalesce(ws.trigger_checkup_id::text, ws.id::text)
              ELSE ws.id::text END;

-- Kacheln 2 und 3, Historie: Tageswerte je Tages-Check-up (Schmerzverlauf, "Verlauf" im Detail von Kachel 2).
-- Das Fenster (30 Tage) und die Verletzung waehlt die App.
CREATE OR REPLACE VIEW public.v_pain_trend
WITH (security_invoker = true) AS
SELECT
  dc.patient_id   AS patient_id,
  dc.injury_id    AS injury_id,
  dc.local_day    AS local_day,
  dc.pain         AS pain,
  dc.wellbeing    AS wellbeing,
  dc.motivation   AS motivation,
  dc.swelling     AS swelling,
  dc.limitations  AS limitations,
  dc.mood         AS mood
FROM public.daily_checkups dc
JOIN public.patients p ON p.id = dc.patient_id AND p.practice_id = app.current_physio_practice();

-- Kachel 4: Training seit dem letzten Physio-Termin, eine Zeile je Patient mit aktiver Verletzung.
--   counted_from        Tag nach dem letzten vergangenen Physio-Termin (UTC-Datum); ohne Termin der Tag der ERSTEN
--                       Bindung (first_bound_at, Neubindung/Geraetewechsel aendert ihn nicht), ohne Bindung
--                       started_on; nie vor started_on der aktiven Verletzung (O-30)
--   counted_from_reason 'appointment' | 'binding' | 'injury_start' (Titel der Kachel)
--   training_days       Tage ab counted_from mit mindestens einem Ergebnis done (aktive Verletzung)
--   streak_after/streak_local_day  zuletzt vom Geraet gemeldeter Streak aller Sessions mit seinem Tag (O-31)
--   skipped             jsonb-Array [{exercise_name, skip_reason, local_day}], neueste zuerst, ab counted_from
CREATE OR REPLACE VIEW public.v_training_since_last_appointment
WITH (security_invoker = true) AS
SELECT
  p.id                  AS patient_id,
  inj.id                AS injury_id,
  ap.last_appointment_at AS last_appointment_at,
  st.counted_from       AS counted_from,
  st.counted_from_reason AS counted_from_reason,
  coalesce(td.n, 0)     AS training_days,
  sa.streak_after       AS streak_after,
  sa.local_day          AS streak_local_day,
  coalesce(sk.skipped, '[]'::jsonb) AS skipped
FROM public.patients p
CROSS JOIN LATERAL (
  SELECT i.id, i.started_on
    FROM public.injuries i
   WHERE i.patient_id = p.id AND i.closed_on IS NULL
   ORDER BY i.started_on DESC, i.created_at DESC, i.id DESC
   LIMIT 1
) inj
LEFT JOIN LATERAL (
  SELECT max(a.starts_at) AS last_appointment_at
    FROM public.appointments a
   WHERE a.patient_id = p.id
     AND a.created_by_role = 'physio'
     AND a.starts_at <= app.patient_list_now()
) ap ON true
CROSS JOIN LATERAL (
  SELECT CASE WHEN b.base_day < inj.started_on THEN inj.started_on ELSE b.base_day END AS counted_from,
         CASE WHEN b.base_day < inj.started_on THEN 'injury_start' ELSE b.base_reason END AS counted_from_reason
    FROM (SELECT CASE WHEN ap.last_appointment_at IS NOT NULL
                      THEN (ap.last_appointment_at AT TIME ZONE 'UTC')::date + 1
                      WHEN p.first_bound_at IS NOT NULL
                      THEN (p.first_bound_at AT TIME ZONE 'UTC')::date
                      ELSE inj.started_on END AS base_day,
                 CASE WHEN ap.last_appointment_at IS NOT NULL THEN 'appointment'
                      WHEN p.first_bound_at IS NOT NULL THEN 'binding'
                      ELSE 'injury_start' END AS base_reason) b
) st
LEFT JOIN LATERAL (
  SELECT count(DISTINCT er.local_day) AS n
    FROM public.exercise_results er
   WHERE er.patient_id = p.id AND er.injury_id = inj.id
     AND er.status = 'done' AND er.local_day >= st.counted_from
) td ON true
LEFT JOIN LATERAL (
  SELECT ts.streak_after, ts.local_day
    FROM public.training_sessions ts
   WHERE ts.patient_id = p.id AND ts.streak_after IS NOT NULL
   ORDER BY ts.local_day DESC, ts.logged_at DESC, ts.id DESC
   LIMIT 1
) sa ON true
LEFT JOIN LATERAL (
  SELECT jsonb_agg(jsonb_build_object('exercise_name', x.name, 'skip_reason', x.reason, 'local_day', x.local_day)
                   ORDER BY x.local_day DESC, x.logged_at DESC, x.id) AS skipped
    FROM (SELECT er.id, er.local_day, er.logged_at,
                 coalesce(er.exercise_name, (SELECT e.name FROM public.exercises e WHERE e.id = er.exercise_id)) AS name,
                 (SELECT sci.skip_reason
                    FROM public.session_checkups sc
                    JOIN public.session_checkup_items sci ON sci.checkup_id = sc.id AND sci.plan_item_id = er.plan_item_id
                   WHERE sc.training_session_id = er.training_session_id
                   LIMIT 1) AS reason
            FROM public.exercise_results er
           WHERE er.patient_id = p.id AND er.injury_id = inj.id
             AND er.status = 'skipped' AND er.local_day >= st.counted_from) x
) sk ON true
WHERE p.practice_id = app.current_physio_practice();

-- Kachel 4 (Detail): Trainingstage = Tage mit mindestens einem Ergebnis done, je Verletzung.
--   done_count     verschiedene erledigte Positionen des Tages
--   planned_count  hoechste Zahl der Positionen einer Session des Tages (Momentaufnahme), NULL ohne Angabe;
--                  Vertrag: NULL oder >= done_count (wurden an einem Tag mit mehreren Sessions und geaendertem
--                  Plan mehr verschiedene Positionen erledigt als eine Session hatte, gilt done_count)
--   rating         Bewertung (1 bis 5) des juengsten Check-ups nach der Einheit des Tages, sonst NULL
CREATE OR REPLACE VIEW public.v_training_days
WITH (security_invoker = true) AS
SELECT
  d.patient_id     AS patient_id,
  d.injury_id      AS injury_id,
  d.local_day      AS local_day,
  d.done_count     AS done_count,
  CASE WHEN d.planned_count > 0 THEN greatest(d.planned_count, d.done_count)::integer END AS planned_count,
  r.rating         AS rating
FROM (
  SELECT er.patient_id, er.injury_id, er.local_day,
         count(DISTINCT coalesce(er.plan_item_id, er.id)) FILTER (WHERE er.status = 'done') AS done_count,
         max(jsonb_array_length(ts.items)) AS planned_count
    FROM public.exercise_results er
    JOIN public.training_sessions ts ON ts.id = er.training_session_id
   GROUP BY er.patient_id, er.injury_id, er.local_day
  HAVING bool_or(er.status = 'done')
) d
JOIN public.patients p ON p.id = d.patient_id AND p.practice_id = app.current_physio_practice()
LEFT JOIN LATERAL (
  SELECT sc.rating
    FROM public.session_checkups sc
   WHERE sc.patient_id = d.patient_id AND sc.injury_id = d.injury_id AND sc.local_day = d.local_day
   ORDER BY sc.created_at DESC, sc.id DESC
   LIMIT 1
) r ON true;

-- Kachel 5: Bewertungen je Patient, Verletzung, Tag und Uebung (Check-up nach der Einheit). "Letzte 30 Tage"
-- bildet die App aus den Tageszeilen. exercise_key = exercise_id der Position, sonst plan_item_id (Positionen
-- ohne Uebungs-ID); exercise_name = Name aus dem Ergebnis der Einheit (Momentaufnahme), sonst der aktuelle
-- Uebungsname: eine geloeschte Uebung behaelt ihren Namen. Nur Positionen mit Bewertung oder Gewicht erhoeht.
CREATE OR REPLACE VIEW public.v_exercise_feedback
WITH (security_invoker = true) AS
SELECT
  sc.patient_id   AS patient_id,
  sc.injury_id    AS injury_id,
  coalesce(sci.exercise_id, sci.plan_item_id) AS exercise_key,
  (array_agg(sci.exercise_id) FILTER (WHERE sci.exercise_id IS NOT NULL))[1] AS exercise_id,
  max(coalesce(
        (SELECT er.exercise_name FROM public.exercise_results er
          WHERE er.training_session_id = sc.training_session_id AND er.plan_item_id = sci.plan_item_id
            AND er.exercise_name IS NOT NULL LIMIT 1),
        (SELECT e.name FROM public.exercises e WHERE e.id = sci.exercise_id))) AS exercise_name,
  sc.local_day    AS local_day,
  count(*) FILTER (WHERE sci.difficulty = 'easy')  AS easy_count,
  count(*) FILTER (WHERE sci.difficulty = 'right') AS right_count,
  count(*) FILTER (WHERE sci.difficulty = 'hard')  AS hard_count,
  count(*) FILTER (WHERE sci.difficulty = 'pain')  AS pain_count,
  count(*) FILTER (WHERE sci.weight_increased IS TRUE) AS weight_increased_count
FROM public.session_checkups sc
JOIN public.session_checkup_items sci ON sci.checkup_id = sc.id
JOIN public.patients p ON p.id = sc.patient_id AND p.practice_id = app.current_physio_practice()
WHERE sci.difficulty IS NOT NULL OR sci.weight_increased IS TRUE
GROUP BY sc.patient_id, sc.injury_id, sc.local_day, coalesce(sci.exercise_id, sci.plan_item_id);

-- Historie und Kachel 6: eine Zeile je Verletzung.
--   phases jsonb [{id, position, title, planned_weeks, item_count}] nach position
--   training_days Tage mit mindestens einem Ergebnis done zwischen started_on und closed_on (bei der aktiven
--   Verletzung nach oben offen), damit die Trainingstreue nie ueber 100 % liegt
--   note_count Zahl der Notizen der Verletzung
CREATE OR REPLACE VIEW public.v_injury_history
WITH (security_invoker = true) AS
SELECT
  i.patient_id        AS patient_id,
  i.id                AS injury_id,
  i.label             AS label,
  i.reference_date    AS reference_date,
  i.started_on        AS started_on,
  i.closed_on         AS closed_on,
  pl.id               AS plan_id,
  pl.current_phase_id AS current_phase_id,
  coalesce(ph.phases, '[]'::jsonb) AS phases,
  coalesce(td.n, 0)   AS training_days,
  coalesce(nc.n, 0)   AS note_count
FROM public.injuries i
JOIN public.patients p ON p.id = i.patient_id AND p.practice_id = app.current_physio_practice()
LEFT JOIN public.plans pl ON pl.injury_id = i.id
LEFT JOIN LATERAL (
  SELECT jsonb_agg(jsonb_build_object('id', x.id, 'position', x."position", 'title', x.title,
                                      'planned_weeks', x.planned_weeks,
                                      'item_count', (SELECT count(*) FROM public.plan_items pi WHERE pi.phase_id = x.id))
                   ORDER BY x."position", x.id) AS phases
    FROM public.phases x WHERE x.plan_id = pl.id
) ph ON true
LEFT JOIN LATERAL (
  SELECT count(DISTINCT er.local_day) AS n
    FROM public.exercise_results er
   WHERE er.patient_id = i.patient_id AND er.injury_id = i.id AND er.status = 'done'
     AND er.local_day >= i.started_on AND (i.closed_on IS NULL OR er.local_day <= i.closed_on)
) td ON true
LEFT JOIN LATERAL (
  SELECT count(*) AS n FROM public.practice_notes n WHERE n.patient_id = i.patient_id AND n.injury_id = i.id
) nc ON true;

-- Kachel 8 und Historie: Notizen mit Name der Verletzung und des Autors (author_name NULL: Physio geloescht).
CREATE OR REPLACE VIEW public.v_practice_notes
WITH (security_invoker = true) AS
SELECT
  n.id           AS id,
  n.patient_id   AS patient_id,
  n.injury_id    AS injury_id,
  i.label        AS injury_label,
  n.author_id    AS author_id,
  ph.display_name AS author_name,
  n.created_at   AS created_at,
  n.text         AS text
FROM public.practice_notes n
JOIN public.patients p ON p.id = n.patient_id AND p.practice_id = app.current_physio_practice()
LEFT JOIN public.injuries i ON i.id = n.injury_id
LEFT JOIN public.physios ph ON ph.id = n.author_id;

-- Kachel 7: Fragen der Patienten mit Name der Verletzung und des Physios, der sie besprochen hat
-- (discussed_by_name NULL: noch offen oder Physio geloescht).
CREATE OR REPLACE VIEW public.v_patient_questions
WITH (security_invoker = true) AS
SELECT
  q.id           AS id,
  q.patient_id   AS patient_id,
  q.injury_id    AS injury_id,
  i.label        AS injury_label,
  q.text         AS text,
  q.created_at   AS created_at,
  q.status       AS status,
  q.discussed_at AS discussed_at,
  q.discussed_by AS discussed_by,
  ph.display_name AS discussed_by_name
FROM public.patient_questions q
JOIN public.patients p ON p.id = q.patient_id AND p.practice_id = app.current_physio_practice()
LEFT JOIN public.injuries i ON i.id = q.injury_id
LEFT JOIN public.physios ph ON ph.id = q.discussed_by;

REVOKE ALL ON
  public.v_wellbeing_overview, public.v_warning_messages, public.v_pain_trend,
  public.v_training_since_last_appointment, public.v_training_days, public.v_exercise_feedback,
  public.v_injury_history, public.v_practice_notes, public.v_patient_questions
FROM PUBLIC, anon, authenticated;
GRANT SELECT ON
  public.v_wellbeing_overview, public.v_warning_messages, public.v_pain_trend,
  public.v_training_since_last_appointment, public.v_training_days, public.v_exercise_feedback,
  public.v_injury_history, public.v_practice_notes, public.v_patient_questions
TO authenticated;
