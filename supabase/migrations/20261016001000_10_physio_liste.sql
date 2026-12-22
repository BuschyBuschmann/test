-- L6 / Migration 10 (F2-7a): Physio-Liste: set_main_physio und Sicht v_patient_list
-- (Plan F2-7, Abschnitt 1; Plan Ausschnitt 2 v2.3, 6.4, 6.9, 9 Patientenliste).
-- Idempotent (CREATE OR REPLACE, REVOKE/GRANT wiederholbar).
-- Migrationen 01 bis 09 bleiben unveraendert.
--
-- Fehlercodes set_main_physio (Meldungstext = Code fuer die App):
--   42501  not_allowed (Aufrufer ist kein Physio der Praxis des Patienten, unbekannte Patienten-ID,
--          Ziel-Physio unbekannt oder in fremder Praxis: jeweils dieselbe Antwort, kein Orakel)
--   22023  invalid_value (p_physio_id NULL: ein Hauptphysio wird gewechselt, nie entfernt)
--
-- Annahmen dieser Migration (im Rueckmeldungsblock des Pakets einzeln genannt):
--   A1  set_main_physio gilt fuer jeden Patientenstatus (Stammdatenpflege wie T44) und ist idempotent.
--   A2  v_patient_list.phase_position ist die gespeicherte, 0-basierte phases.position; phase_count
--       zaehlt alle Phasen des Plans der aktiven Verletzung.
--   A3  Warnzeichen zaehlen je Patient ueber alle seine Verletzungen (seen_at IS NULL), nicht nur ueber
--       die aktive; Stimmungs-Zeichen desselben trigger_checkup_id zaehlen einmal (6.9, N-16).
--   A4  Die Sicht liest die Zeit ueber den Definer-Helfer app.patient_list_now(): als security_invoker-
--       Sicht laeuft jeder Funktionsaufruf mit den Rechten des Aufrufers, app.utc_now() ist aber fuer
--       authenticated nicht ausfuehrbar (Migration 01). Der Helfer liefert nur die Uhrzeit.

-- ---------------------------------------------------------------------------
-- Hilfsfunktion: aktuelle UTC-Zeit fuer die Sicht (testbar ueber die Test-Uhr, kein now() in der Sicht)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app.patient_list_now() RETURNS timestamptz
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT app.utc_now()
$$;

REVOKE EXECUTE ON FUNCTION app.patient_list_now() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION app.patient_list_now() TO authenticated;

-- ---------------------------------------------------------------------------
-- set_main_physio: Hauptphysio eines Patienten auf einen Physio derselben Praxis setzen
-- Pruefreihenfolge ohne Orakel: Aufrufer (Physio der Praxis des Patienten), Wert, Ziel-Physio der
-- eigenen Praxis, erst dann Sperre und Schreiben. Aendert weder Rechte noch Sichtbarkeit (N-4):
-- alle Physios der Praxis sehen weiter alle Patienten der Praxis.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_main_physio(p_patient_id uuid, p_physio_id uuid)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  -- (1) Aufrufer: fremde, unbekannte, NULL-Patienten-ID und Nicht-Physios einheitlich not_allowed
  IF NOT app.physio_can_see_patient(p_patient_id) THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  -- (2) Wert: ein Hauptphysio wird nie entfernt
  IF p_physio_id IS NULL THEN
    RAISE EXCEPTION 'invalid_value' USING ERRCODE = '22023';
  END IF;

  -- (3) Ziel-Physio muss zur Praxis des Aufrufers gehoeren; unbekannte ID und fremde Praxis
  -- liefern dieselbe Antwort (kein Orakel ueber Physio-IDs fremder Praxen)
  IF NOT EXISTS (SELECT 1 FROM public.physios ph
                  WHERE ph.id = p_physio_id AND ph.practice_id = app.current_physio_practice()) THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  -- (4) Patientenzeile sperren (wie die Schreibwege der Patienten-RPCs), dann setzen; gleicher Wert
  -- ist Erfolg ohne Wirkung
  PERFORM 1 FROM public.patients pt WHERE pt.id = p_patient_id FOR UPDATE;
  UPDATE public.patients pt
     SET main_physio_id = p_physio_id
   WHERE pt.id = p_patient_id AND pt.main_physio_id IS DISTINCT FROM p_physio_id;
END
$$;

REVOKE EXECUTE ON FUNCTION public.set_main_physio(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_main_physio(uuid, uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- Sicht v_patient_list: eine Zeile je Patient der Praxis des Aufrufers
-- security_invoker: gelesen wird mit den Rechten und unter den Policies des Aufrufers; nur Spalten
-- aus Tabellen, die der Physio ohnehin lesen darf. Praxisfilter ueber app.current_physio_practice()
-- (Gleichheit, nie IS NULL): Patienten, anonyme und ungebundene Sitzungen sehen 0 Zeilen.
--   * aktive Verletzung = closed_on IS NULL (hoechstens eine, DB-T78); ohne aktive Verletzung sind
--     alle Verletzungs- und Phasenspalten NULL (kein Fehler)
--   * last_appointment_at = letzter vergangener Termin mit created_by_role = 'physio' (O-30)
--   * invitation_expires_at = expires_at der offenen Einladung (nicht eingeloest, nicht widerrufen);
--     "abgelaufen" bewertet die App
--   * Warnzeichen: nur seen_at IS NULL; Stimmungs-Zeichen desselben trigger_checkup_id zaehlen
--     einmal (6.9, N-16); ohne trigger_checkup_id (z. B. source = 'chat') zaehlt die Zeichen-ID;
--     keine Texte, keine Messwerte
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.v_patient_list
WITH (security_invoker = true) AS
SELECT
  p.id                AS patient_id,
  p.practice_id       AS practice_id,
  p.first_name        AS first_name,
  p.last_name         AS last_name,
  p.status            AS status,
  p.main_physio_id    AS main_physio_id,
  p.bound_at          AS bound_at,
  p.created_at        AS created_at,
  inj.id              AS injury_id,
  inj.label           AS injury_label,
  inj.started_on      AS injury_started_on,
  ph.title            AS phase_title,
  ph."position"       AS phase_position,
  pc.phase_count      AS phase_count,
  ap.last_appointment_at AS last_appointment_at,
  iv.invitation_expires_at AS invitation_expires_at,
  coalesce(w.cnt, 0)  AS unseen_warning_count,
  coalesce(w.reasons, ARRAY[]::text[]) AS unseen_warning_reasons
FROM public.patients p
LEFT JOIN LATERAL (
  SELECT i.id, i.label, i.started_on
    FROM public.injuries i
   WHERE i.patient_id = p.id AND i.closed_on IS NULL
   ORDER BY i.started_on DESC, i.created_at DESC, i.id DESC
   LIMIT 1
) inj ON true
LEFT JOIN public.plans pl ON pl.injury_id = inj.id
LEFT JOIN public.phases ph ON ph.id = pl.current_phase_id AND ph.plan_id = pl.id
LEFT JOIN LATERAL (
  SELECT count(*) AS phase_count FROM public.phases x WHERE x.plan_id = pl.id
) pc ON pl.id IS NOT NULL
LEFT JOIN LATERAL (
  SELECT max(a.starts_at) AS last_appointment_at
    FROM public.appointments a
   WHERE a.patient_id = p.id
     AND a.created_by_role = 'physio'
     AND a.starts_at <= app.patient_list_now()
) ap ON true
LEFT JOIN LATERAL (
  SELECT min(i.expires_at) AS invitation_expires_at
    FROM public.invitations i
   WHERE i.patient_id = p.id AND i.redeemed_at IS NULL AND i.revoked_at IS NULL
) iv ON true
LEFT JOIN LATERAL (
  SELECT count(DISTINCT CASE WHEN ws.reason_code = 'mood_low_streak'
                             THEN coalesce(ws.trigger_checkup_id::text, ws.id::text)
                             ELSE ws.id::text END) AS cnt,
         array_agg(DISTINCT ws.reason_code ORDER BY ws.reason_code) AS reasons
    FROM public.warning_signs ws
   WHERE ws.patient_id = p.id AND ws.seen_at IS NULL
) w ON true
WHERE p.practice_id = app.current_physio_practice();

REVOKE ALL ON public.v_patient_list FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.v_patient_list TO authenticated;
