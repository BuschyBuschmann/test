-- DB-T82 checkup_warnings_order_independent (Plan 12.2, MINOR-5; F2-6a): Fixture-Folgen (Schmerz-
-- Anstieg, Stimmungskette, Schwellung) in Reihenfolge, umgekehrt und gemischt eingefuegt ergeben die
-- gleiche Menge (reason_code, local_day); ein verspaeteter Vortag erzeugt pain_rise fuer den Folgetag.
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
CREATE TABLE t.fx82 (day integer, pain integer, mood integer, swelling integer);
INSERT INTO t.fx82 VALUES (1, 1, 2, 0), (2, 5, 2, 0), (3, 5, 2, 0), (4, 1, 2, 0), (5, 2, 2, 0), (6, 6, 2, 0), (7, 7, 2, 3),
                          (9, 2, 2, 0), (10, 3, 3, 0);
GRANT SELECT ON t.fx82 TO PUBLIC;
-- erwartet: pain_rise@2 (1 -> 5), @6 (2 -> 6); pain_high@7; swelling_severe@7; Kette Tage 1-7 (7 Tage) -> mood_low_streak@5,@6,@7;
-- Tag 9 (mood 2) ohne Nachbarn und Tag 10 (mood 3): keine weiteren Zeichen
CREATE FUNCTION pg_temp.run(p_order integer[]) RETURNS text LANGUAGE plpgsql AS $$
DECLARE d integer; f t.fx82;
BEGIN
  PERFORM t.prep_checkups('pat_a1');
  PERFORM t.as_user(t.id('anon_a1'), true);
  FOREACH d IN ARRAY p_order LOOP
    SELECT * INTO f FROM t.fx82 WHERE day = d;
    PERFORM t.cu('dc82_' || d, t.d(d), f.pain, f.mood, f.swelling);
  END LOOP;
  PERFORM t.as_admin();
  RETURN t.signs('pat_a1');
END $$;
SELECT t.is(pg_temp.run(ARRAY[1,2,3,4,5,6,7,9,10]),
            'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7,pain_high@7,pain_rise@2,pain_rise@6,swelling_severe@7',
            'in Reihenfolge: erwartete Menge');
SELECT t.is(pg_temp.run(ARRAY[10,9,7,6,5,4,3,2,1]), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7,pain_high@7,pain_rise@2,pain_rise@6,swelling_severe@7', 'umgekehrt: gleiche Menge');
SELECT t.is(pg_temp.run(ARRAY[4,1,7,2,6,3,5,10,9]), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7,pain_high@7,pain_rise@2,pain_rise@6,swelling_severe@7', 'gemischt A: gleiche Menge');
SELECT t.is(pg_temp.run(ARRAY[5,6,7,1,2,3,4,9,10]), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7,pain_high@7,pain_rise@2,pain_rise@6,swelling_severe@7', 'gemischt B: gleiche Menge');
SELECT t.is(pg_temp.run(ARRAY[7,6,5,4,3,2,1,9,10]), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7,pain_high@7,pain_rise@2,pain_rise@6,swelling_severe@7', 'gemischt C: gleiche Menge');
SELECT t.is(pg_temp.run(ARRAY[2,4,6,1,3,5,7,9,10]), 'mood_low_streak@5,mood_low_streak@6,mood_low_streak@7,pain_high@7,pain_rise@2,pain_rise@6,swelling_severe@7', 'gerade vor ungerade: gleiche Menge');
-- verspaeteter Vortag erzeugt pain_rise fuer den Folgetag
SELECT t.prep_checkups('pat_a1');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc82_late6', t.d(16), 6);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), '', 'Tag 16 (Schmerz 6) allein: kein Zeichen');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc82_late5', t.d(15), 2);
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a1'), 'pain_rise@16', 'verspaeteter Vortag 15 erzeugt pain_rise fuer Tag 16');
SELECT t.is((SELECT trigger_checkup_id FROM public.warning_signs WHERE patient_id = t.id('pat_a1')), t.id('dc82_late5'), 'trigger_checkup_id = der verspaetete Vortag');
-- zwei Patienten mit denselben relativen Tagen: gleiche Menge
SELECT t.prep_checkups('pat_a1');
SELECT t.prep_checkups('pat_a3');
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.cu('dc82_p1_' || d, t.d(d), f.pain, f.mood, f.swelling) FROM generate_series(1, 7) d, LATERAL (SELECT * FROM t.fx82 WHERE day = d) f;
SELECT t.as_user(t.id('anon_a3'), true);
SELECT t.cu('dc82_p3_' || d, t.d(d), f.pain, f.mood, f.swelling) FROM generate_series(7, 1, -1) d, LATERAL (SELECT * FROM t.fx82 WHERE day = d) f;
SELECT t.as_admin();
SELECT t.is(t.signs('pat_a3'), t.signs('pat_a1'), 'zwei Patienten, gegenlaeufige Reihenfolge: gleiche Menge');
