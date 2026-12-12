-- L4 / Migration 08 (F2-5a): Check-up nach der Einheit: session_checkups, session_checkup_items,
-- submit_session_checkup; delete_my_data mit erweitertem Loeschumfang (Plan F2-5, Abschnitt 2;
-- Plan Ausschnitt 2 v2.3, 6.2, 6.4, 6.13, 6.14). Idempotent (IF NOT EXISTS, CREATE OR REPLACE,
-- DROP POLICY/TRIGGER IF EXISTS). Migrationen 01 bis 07 bleiben unveraendert.
--
-- Abweichung von 6.2 (Annahme D2): session_checkup_items traegt zusaetzlich patient_id
-- (Fremdschluessel (checkup_id, patient_id) auf session_checkups (id, patient_id), CASCADE).
-- Damit gelten Schreibsperre (app.lock_patient_for_write liest patient_id aus der Zeile),
-- Praxis-Isolation, Katalogtests (DB-T70/T71) und die SELECT-Policy einheitlich, ohne Join.
-- Annahme D1: UNIQUE (training_session_id): hoechstens ein Check-up je Session.
--
-- Schreibweg: nur die RPC submit_session_checkup (kein INSERT/UPDATE/DELETE-Grant, append-only).
-- Fehlercodes (Meldungstext = Code fuer die App):
--   42501  not_allowed (Aufrufer), patient_not_active (nur im Wettlauf mit delete_my_data),
--          foreign_training_session (Session gehoert nicht dem Aufrufer; die App haelt den Eintrag)
--   22023  local_day_mismatch (dauerhaft; bewusst nicht invalid_local_day, das die Warteschlange
--          zurueckstellt), invalid_rating, invalid_payload, skip_reason_not_allowed
--   P0001  idempotency_mismatch (gleiche ID, andere Session/anderer Patient)
--   23505  zweiter Check-up derselben Session mit anderer ID (gilt in der Warteschlange als Erfolg)

-- ---------------------------------------------------------------------------
-- Tabellen
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.session_checkups (
  id                  uuid PRIMARY KEY,                  -- Geraete-ID
  patient_id          uuid NOT NULL REFERENCES public.patients (id),
  injury_id           uuid NOT NULL REFERENCES public.injuries (id),  -- Trigger, aus der Session
  training_session_id uuid,                              -- SET NULL, wenn die Session geloescht wird
  local_day           date NOT NULL,
  rating              integer NOT NULL CHECK (rating BETWEEN 1 AND 5),
  created_at          timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (training_session_id, patient_id)
    REFERENCES public.training_sessions (id, patient_id) ON DELETE SET NULL (training_session_id),
  UNIQUE (training_session_id),                          -- D1: ein Check-up je Session
  UNIQUE (id, patient_id)
);
CREATE INDEX IF NOT EXISTS session_checkups_patient_day_idx ON public.session_checkups (patient_id, local_day);
CREATE INDEX IF NOT EXISTS session_checkups_injury_idx ON public.session_checkups (injury_id);

CREATE TABLE IF NOT EXISTS public.session_checkup_items (
  checkup_id       uuid NOT NULL,
  patient_id       uuid NOT NULL,                        -- D2
  plan_item_id     uuid NOT NULL,                        -- Momentaufnahme, kein FK
  exercise_id      uuid,                                 -- Momentaufnahme, kein FK
  difficulty       text CHECK (difficulty IS NULL OR difficulty IN ('easy', 'right', 'hard', 'pain')),
  weight_increased boolean,
  skip_reason      text CHECK (skip_reason IS NULL OR skip_reason IN ('time', 'pain', 'material', 'other')),
  PRIMARY KEY (checkup_id, plan_item_id),
  FOREIGN KEY (checkup_id, patient_id)
    REFERENCES public.session_checkups (id, patient_id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS session_checkup_items_patient_idx ON public.session_checkup_items (patient_id);

ALTER TABLE public.session_checkups      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.session_checkup_items ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.session_checkups, public.session_checkup_items FROM anon, authenticated;
GRANT SELECT ON public.session_checkups, public.session_checkup_items TO authenticated;

DROP POLICY IF EXISTS session_checkups_select ON public.session_checkups;
CREATE POLICY session_checkups_select ON public.session_checkups FOR SELECT TO authenticated
  USING (app.physio_can_see_patient(patient_id) OR patient_id = app.current_patient_id());
DROP POLICY IF EXISTS session_checkup_items_select ON public.session_checkup_items;
CREATE POLICY session_checkup_items_select ON public.session_checkup_items FOR SELECT TO authenticated
  USING (app.physio_can_see_patient(patient_id) OR patient_id = app.current_patient_id());

-- Trigger: t10 Schreibsperre (beide), t20 injury_id (nur Kopf; Zweig session_checkups seit Migration 04)
DROP TRIGGER IF EXISTS t10_lock_patient_for_write ON public.session_checkups;
CREATE TRIGGER t10_lock_patient_for_write
  BEFORE INSERT OR UPDATE OR DELETE ON public.session_checkups
  FOR EACH ROW EXECUTE FUNCTION app.lock_patient_for_write();
DROP TRIGGER IF EXISTS t20_set_injury_id ON public.session_checkups;
CREATE TRIGGER t20_set_injury_id
  BEFORE INSERT ON public.session_checkups
  FOR EACH ROW EXECUTE FUNCTION app.set_injury_id();

DROP TRIGGER IF EXISTS t10_lock_patient_for_write ON public.session_checkup_items;
CREATE TRIGGER t10_lock_patient_for_write
  BEFORE INSERT OR UPDATE OR DELETE ON public.session_checkup_items
  FOR EACH ROW EXECUTE FUNCTION app.lock_patient_for_write();

-- ---------------------------------------------------------------------------
-- submit_session_checkup
-- p_items: [{"plan_item_id": uuid, "exercise_id"?: uuid|null, "difficulty"?: easy|right|hard|pain|null,
--            "weight_increased"?: bool|null, "skip_reason"?: time|pain|material|other|null}]
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.submit_session_checkup(
  p_id uuid, p_training_session_id uuid, p_local_day date, p_rating integer, p_items jsonb)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_uid      uuid := app.uid();
  v_patient  uuid := app.current_patient_id();
  v_day      date;
  v_elem     jsonb;
  v_key      text;
  v_pi       text;
  v_ex       jsonb;
  v_pi_id    uuid;
  v_rows     integer;
  v_exist_p  uuid;
  v_exist_s  uuid;
BEGIN
  -- (1) Aufrufer: nur der gebundene, aktive Patient; fuer alle anderen einheitlich not_allowed
  IF v_patient IS NULL THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  -- (2) Patient unter Sperre (wartet auf delete_my_data/Neubindung, blockiert diese bis Ende)
  PERFORM 1 FROM public.patients pt
   WHERE pt.id = v_patient AND pt.auth_user_id = v_uid AND pt.status = 'active'
     FOR SHARE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'patient_not_active' USING ERRCODE = '42501';
  END IF;

  -- (3) Session muss diesem Patienten gehoeren (die App haelt den Eintrag dann, 8.11)
  SELECT ts.local_day INTO v_day
    FROM public.training_sessions ts
   WHERE ts.id = p_training_session_id AND ts.patient_id = v_patient;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'foreign_training_session' USING ERRCODE = '42501';
  END IF;

  -- (4) Tag muss dem Tag der Session entsprechen (dauerhafte Ablehnung, nicht zurueckstellen)
  IF p_local_day IS DISTINCT FROM v_day THEN
    RAISE EXCEPTION 'local_day_mismatch' USING ERRCODE = '22023';
  END IF;

  -- (5) Werte
  IF p_id IS NULL THEN
    RAISE EXCEPTION 'id_required' USING ERRCODE = '22023';
  END IF;
  IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
    RAISE EXCEPTION 'invalid_rating' USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(p_items) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
  END IF;

  FOR v_elem IN SELECT x.value FROM pg_catalog.jsonb_array_elements(p_items) x LOOP
    IF pg_catalog.jsonb_typeof(v_elem) IS DISTINCT FROM 'object' THEN
      RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
    END IF;
    -- nur bekannte Schluessel
    FOR v_key IN SELECT k FROM pg_catalog.jsonb_object_keys(v_elem) k LOOP
      IF v_key NOT IN ('plan_item_id', 'exercise_id', 'difficulty', 'weight_increased', 'skip_reason') THEN
        RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
      END IF;
    END LOOP;
    -- plan_item_id: Pflicht, UUID, je Check-up hoechstens einmal
    IF pg_catalog.jsonb_typeof(v_elem -> 'plan_item_id') IS DISTINCT FROM 'string' THEN
      RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
    END IF;
    v_pi := v_elem ->> 'plan_item_id';
    IF v_pi !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
    END IF;
    v_pi_id := v_pi::uuid;
    -- exercise_id: fehlt, null oder UUID
    v_ex := v_elem -> 'exercise_id';
    IF v_ex IS NOT NULL AND pg_catalog.jsonb_typeof(v_ex) <> 'null' THEN
      IF pg_catalog.jsonb_typeof(v_ex) <> 'string'
         OR (v_elem ->> 'exercise_id') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
        RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
      END IF;
    END IF;
    -- feste Wertelisten
    IF pg_catalog.jsonb_typeof(v_elem -> 'difficulty') IN ('number', 'boolean', 'object', 'array')
       OR (pg_catalog.jsonb_typeof(v_elem -> 'difficulty') = 'string'
           AND (v_elem ->> 'difficulty') NOT IN ('easy', 'right', 'hard', 'pain')) THEN
      RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
    END IF;
    IF pg_catalog.jsonb_typeof(v_elem -> 'weight_increased') IN ('number', 'string', 'object', 'array') THEN
      RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
    END IF;
    IF pg_catalog.jsonb_typeof(v_elem -> 'skip_reason') IN ('number', 'boolean', 'object', 'array')
       OR (pg_catalog.jsonb_typeof(v_elem -> 'skip_reason') = 'string'
           AND (v_elem ->> 'skip_reason') NOT IN ('time', 'pain', 'material', 'other')) THEN
      RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
    END IF;
    -- (6) skip_reason nur fuer Positionen, die in DIESER Session skipped sind
    IF pg_catalog.jsonb_typeof(v_elem -> 'skip_reason') = 'string' THEN
      IF NOT EXISTS (SELECT 1 FROM public.exercise_results er
                      WHERE er.training_session_id = p_training_session_id
                        AND er.patient_id = v_patient
                        AND er.plan_item_id = v_pi_id
                        AND er.status = 'skipped') THEN
        RAISE EXCEPTION 'skip_reason_not_allowed' USING ERRCODE = '22023';
      END IF;
    END IF;
  END LOOP;

  -- plan_item_id je Check-up hoechstens einmal (mengenbasiert, linear; alle Werte sind oben als UUID geprueft)
  IF (SELECT pg_catalog.count(*) <> pg_catalog.count(DISTINCT (x.value ->> 'plan_item_id')::uuid)
        FROM pg_catalog.jsonb_array_elements(p_items) x) THEN
    RAISE EXCEPTION 'invalid_payload' USING ERRCODE = '22023';
  END IF;

  -- (7) idempotent: Kopf ON CONFLICT (id) DO NOTHING, Positionen nur bei neuem Kopf.
  -- injury_id setzt der Trigger t20 aus der Session.
  INSERT INTO public.session_checkups (id, patient_id, training_session_id, local_day, rating)
  VALUES (p_id, v_patient, p_training_session_id, v_day, p_rating)
  ON CONFLICT (id) DO NOTHING;
  GET DIAGNOSTICS v_rows = ROW_COUNT;

  IF v_rows = 0 THEN
    -- gleiche ID erneut: Erfolg ohne Wirkung, aber nur fuer denselben Patienten und dieselbe Session
    SELECT sc.patient_id, sc.training_session_id INTO v_exist_p, v_exist_s
      FROM public.session_checkups sc WHERE sc.id = p_id;
    IF v_exist_p IS DISTINCT FROM v_patient OR v_exist_s IS DISTINCT FROM p_training_session_id THEN
      RAISE EXCEPTION 'idempotency_mismatch' USING ERRCODE = 'P0001';
    END IF;
    RETURN;
  END IF;

  INSERT INTO public.session_checkup_items
         (checkup_id, patient_id, plan_item_id, exercise_id, difficulty, weight_increased, skip_reason)
  SELECT p_id, v_patient,
         (x.value ->> 'plan_item_id')::uuid,
         (x.value ->> 'exercise_id')::uuid,
         x.value ->> 'difficulty',
         (x.value ->> 'weight_increased')::boolean,
         x.value ->> 'skip_reason'
    FROM pg_catalog.jsonb_array_elements(p_items) x;
END
$$;

-- ---------------------------------------------------------------------------
-- delete_my_data: Rumpf aus Migration 05, zusaetzlich Check-up-Positionen und -Koepfe
-- (vor den Sessions, damit kein SET NULL noetig wird)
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
  DELETE FROM public.session_checkup_items sci WHERE sci.patient_id = v_patient;
  DELETE FROM public.session_checkups sc WHERE sc.patient_id = v_patient;
  DELETE FROM public.exercise_results er WHERE er.patient_id = v_patient;
  DELETE FROM public.training_sessions ts WHERE ts.patient_id = v_patient;
  DELETE FROM public.appointments ap WHERE ap.patient_id = v_patient AND ap.created_by_role = 'patient';
  DELETE FROM public.consents c WHERE c.patient_id = v_patient;
  DELETE FROM public.account_events ae WHERE ae.patient_id = v_patient;

  -- bleibt bei der Praxis: Patientenzeile, Verletzungen, Plaene, Akte, Physio-Termine (O-9)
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
  public.submit_session_checkup(uuid, uuid, date, integer, jsonb),
  public.delete_my_data()
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION
  public.submit_session_checkup(uuid, uuid, date, integer, jsonb),
  public.delete_my_data()
TO authenticated;
