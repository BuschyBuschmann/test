-- DB-T88 expected_warnings_equal_trigger (Plan F2-8 1.4): die Sollmenge app.expected_checkup_warnings (Grundlage der
-- Neubewertung beim Verletzungswechsel) stimmt mit dem Ergebnis der Trigger-Auswertung ueberein: Fixture-Folge
-- aus DB-T82 in drei Reihenfolgen, mit Luecke, und ueber einen Verletzungswechsel hinweg.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
CREATE TABLE t.fx88 (day integer, pain integer, mood integer, swelling integer);
INSERT INTO t.fx88 VALUES (1, 1, 2, 0), (2, 5, 2, 0), (3, 5, 2, 0), (4, 1, 2, 0), (5, 2, 2, 0), (6, 6, 2, 0), (7, 7, 2, 3),
                          (9, 2, 2, 0), (10, 3, 3, 0), (11, 9, 2, 3), (12, 2, 2, 0);
GRANT SELECT ON t.fx88 TO PUBLIC;
CREATE FUNCTION pg_temp.diff(p_pat text) RETURNS bigint LANGUAGE sql AS $$
  SELECT (SELECT count(*) FROM public.warning_signs ws WHERE ws.patient_id = t.id(p_pat) AND ws.source = 'checkup'
            AND NOT EXISTS (SELECT 1 FROM app.expected_checkup_warnings(t.id(p_pat)) e WHERE e.reason_code = ws.reason_code AND e.local_day = ws.local_day))
       + (SELECT count(*) FROM app.expected_checkup_warnings(t.id(p_pat)) e
           WHERE NOT EXISTS (SELECT 1 FROM public.warning_signs ws WHERE ws.patient_id = t.id(p_pat) AND ws.source = 'checkup'
                               AND e.reason_code = ws.reason_code AND e.local_day = ws.local_day))
$$;
CREATE FUNCTION pg_temp.run(p_order integer[]) RETURNS void LANGUAGE plpgsql AS $$
DECLARE d integer; f t.fx88;
BEGIN
  PERFORM t.prep_checkups('pat_a1');
  PERFORM t.as_user(t.id('anon_a1'), true);
  FOREACH d IN ARRAY p_order LOOP
    SELECT * INTO f FROM t.fx88 WHERE day = d;
    PERFORM t.cu('dc88_' || d, t.d(d), f.pain, f.mood, f.swelling);
  END LOOP;
  PERFORM t.as_admin();
END $$;
SELECT pg_temp.run(ARRAY[1,2,3,4,5,6,7,9,10,11,12]);
SELECT t.is(pg_temp.diff('pat_a1'), 0::bigint, 'in Reihenfolge: Soll = Ist');
SELECT t.ok((SELECT count(*) FROM app.expected_checkup_warnings(t.id('pat_a1'))) > 0, 'Sollmenge nicht leer');
SELECT pg_temp.run(ARRAY[12,11,10,9,7,6,5,4,3,2,1]);
SELECT t.is(pg_temp.diff('pat_a1'), 0::bigint, 'umgekehrt: Soll = Ist');
SELECT pg_temp.run(ARRAY[4,1,7,2,12,6,3,5,10,9,11]);
SELECT t.is(pg_temp.diff('pat_a1'), 0::bigint, 'gemischt: Soll = Ist');
-- ueber einen Verletzungswechsel hinweg
UPDATE public.injuries SET started_on = t.d(0), reference_date = t.d(0) WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL;
SELECT t.as_user(t.id('phys_a1'));
SELECT public.start_new_injury(t.id('pat_a1'), t.id('inj88_new'), (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL), 'Neu', NULL, t.today());
SELECT t.as_admin();
SELECT t.is(pg_temp.diff('pat_a1'), 0::bigint, 'nach dem Wechsel: Soll = Ist');
-- Nach dem Wechsel gilt die Auswertung des Triggers je Verletzung: ein spaeter eintreffender Tag 41 (neue Verletzung)
-- bildet keine Kette mit den Tagen der alten
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc88_41', t.today() + 1, 2, 2);
SELECT t.as_admin();
SELECT t.is(pg_temp.diff('pat_a1'), 0::bigint, 'Tag nach dem Wechsel: Soll = Ist');
-- Aufrufer ohne Recht
SELECT t.as_user(t.id('phys_a1'));
SELECT t.throws(format('SELECT * FROM app.expected_checkup_warnings(%L)', t.id('pat_a1')), '42501', 'Physio: app.expected_checkup_warnings nicht ausfuehrbar');
