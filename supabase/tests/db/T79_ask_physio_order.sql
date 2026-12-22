-- DB-T79 ask_physio_order (Plan F2-8 1.5, L5-Auflagen 2 und 3): vorhandene ID zuerst (gleicher Patient = Erfolg
-- ohne Wirkung auch bei leerem Text, anderer Patient = idempotency_mismatch), dann Text; Unicode-Leerraum zaehlt
-- als leer; Frage in der Luecke zwischen Verletzungen geht an die zuletzt gestartete (kein no_active_injury mehr).
\set ON_ERROR_STOP 1
\o /dev/null
SELECT t.seed_base();
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.lives(format('SELECT public.ask_physio(%L, ''Wiederholung (Antwort verloren)'')', t.id('q_pat_a1')), 'vorhandene eigene ID mit anderem Text: Erfolg ohne Wirkung');
SELECT t.lives(format('SELECT public.ask_physio(%L, %L)', t.id('q_pat_a1'), E' \u00a0'), 'vorhandene eigene ID mit leerem Text: Erfolg (ID vor Text)');
SELECT t.lives(format('SELECT public.ask_physio(%L, %L)', t.id('q_pat_a1'), repeat('x', 900)), 'vorhandene eigene ID mit zu langem Text: Erfolg (ID vor Text)');
SELECT t.is((SELECT text FROM public.patient_questions WHERE id = t.id('q_pat_a1')), 'Frage (Test) pat_a1', 'Text unveraendert');
SELECT t.throws(format('SELECT public.ask_physio(%L, %L)', t.id('q_pat_a3'), E' '), 'P0001', 'ID eines anderen Patienten (leerer Text) -> idempotency_mismatch', 'idempotency_mismatch');
SELECT t.throws(format('SELECT public.ask_physio(%L, ''Frage'')', t.id('q_pat_b1')), 'P0001', 'ID eines anderen Patienten -> idempotency_mismatch', 'idempotency_mismatch');
SELECT t.throws('SELECT public.ask_physio(NULL, ''Frage'')', '22023', 'ID NULL -> id_required', 'id_required');
-- Unicode-Leerraum
SELECT t.throws(format('SELECT public.ask_physio(%L, %L)', gen_random_uuid(), E'\u00a0'), '22023', 'NBSP -> invalid_text', 'invalid_text');
SELECT t.throws(format('SELECT public.ask_physio(%L, %L)', gen_random_uuid(), E'\u000b\f'), '22023', 'VT/FF -> invalid_text', 'invalid_text');
SELECT t.throws(format('SELECT public.ask_physio(%L, %L)', gen_random_uuid(), E'\u200b\u2060\ufeff'), '22023', 'ZWSP/WJ/BOM -> invalid_text', 'invalid_text');
SELECT t.lives(format('SELECT public.ask_physio(%L, %L)', t.id('q79_ok'), E'\u00a0Frage\u00a0'), 'NBSP um echten Text: angenommen');
-- Luecke: alle Verletzungen geschlossen -> zuletzt gestartete
SELECT t.as_admin();
UPDATE public.injuries SET closed_on = t.today() WHERE patient_id = t.id('pat_a1') AND closed_on IS NULL;
SELECT t.as_user(t.id('anon_a1'), true);
SELECT t.lives(format('SELECT public.ask_physio(%L, ''Frage in der Luecke'')', t.id('q79_gap')), 'Frage ohne aktive Verletzung angenommen');
SELECT t.as_admin();
SELECT t.is((SELECT injury_id FROM public.patient_questions WHERE id = t.id('q79_gap')),
            (SELECT id FROM public.injuries WHERE patient_id = t.id('pat_a1') ORDER BY started_on DESC, created_at DESC LIMIT 1), 'Luecke: zuletzt gestartete Verletzung');
