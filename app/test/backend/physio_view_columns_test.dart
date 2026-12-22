// Spalten der Sichten aus Migration 11: Die Listen in `physio_row_mapping.dart`
// müssen genau die Spalten der Sichten sein (Vertrag
// `supabase/tests/README.md`, „Hinweise für L7“). Der Test liest die Migration
// im Repository; fehlt sie (Paket ohne `supabase/`), entfällt er.
import 'dart:io';

import 'package:curaone/backend/physio_row_mapping.dart';
import 'package:flutter_test/flutter_test.dart';

const String kMigration =
    '../supabase/migrations/20261016001100_11_physio_uebersicht.sql';

/// Spaltennamen der Select-Liste einer Sicht: Alias nach `AS`, sonst der letzte
/// Bezeichner. Kommas in Klammern trennen nichts.
List<String> columnsOfView(String sql, String view) {
  final int start = sql.indexOf('CREATE OR REPLACE VIEW public.$view');
  if (start < 0) throw StateError('Sicht $view fehlt');
  final int select = sql.indexOf(RegExp(r'^SELECT\b', multiLine: true), start);
  final int from = sql.indexOf(RegExp(r'^FROM\b', multiLine: true), select);
  final String list = sql.substring(select + 'SELECT'.length, from);
  final List<String> items = <String>[];
  final StringBuffer cur = StringBuffer();
  int depth = 0;
  for (final String line in list.split('\n')) {
    final String code = line.split('--').first;
    for (final int ch in code.codeUnits) {
      final String c = String.fromCharCode(ch);
      if (c == '(' || c == '[') depth++;
      if (c == ')' || c == ']') depth--;
      if (c == ',' && depth == 0) {
        items.add(cur.toString());
        cur.clear();
      } else {
        cur.write(c);
      }
    }
    cur.write('\n');
  }
  if (cur.toString().trim().isNotEmpty) items.add(cur.toString());
  return <String>[
    for (final String item in items)
      if (item.trim().isNotEmpty) _nameOf(item.trim()),
  ];
}

String _nameOf(String item) {
  final RegExpMatch? alias = RegExp(
    r'\bAS\s+(\w+)\s*$',
    caseSensitive: false,
  ).firstMatch(item);
  if (alias != null) return alias.group(1)!;
  final RegExpMatch plain = RegExp(r'(\w+)\s*$').firstMatch(item)!;
  return plain.group(1)!;
}

void main() {
  final File file = File(kMigration);
  final bool present = file.existsSync();
  final String sql = present ? file.readAsStringSync() : '';

  final Map<String, String> expected = <String, String>{
    'v_wellbeing_overview': kWellbeingColumns,
    'v_warning_messages': kWarningMessageColumns,
    'v_pain_trend': kPainTrendColumns,
    'v_training_since_last_appointment': kTrainingSinceColumns,
    'v_training_days': kTrainingDayColumns,
    'v_exercise_feedback': kExerciseFeedbackColumns,
    'v_injury_history': kInjuryHistoryColumns,
    'v_practice_notes': kPracticeNoteColumns,
    'v_patient_questions': kPatientQuestionColumns,
  };

  test('Parser: Alias, einfache Spalte, Klammern mit Kommas', () {
    const String demo = '''
CREATE OR REPLACE VIEW public.v_demo
WITH (security_invoker = true) AS
SELECT
  a.id AS id, -- Kommentar, mit Komma
  coalesce(x, ARRAY[]::date[]) AS days,
  b.name
FROM public.t a;''';
    expect(columnsOfView(demo, 'v_demo'), <String>['id', 'days', 'name']);
  });

  for (final MapEntry<String, String> e in expected.entries) {
    test('${e.key}: Spalten der App = Spalten der Migration', () {
      final List<String> real = columnsOfView(sql, e.key);
      final List<String> app = e.value.split(',');
      expect(
        app.toSet(),
        real.toSet(),
        reason: 'App-Liste und Select-Liste der Sicht müssen übereinstimmen',
      );
      expect(app.length, app.toSet().length, reason: 'keine Doppelten');
    }, skip: present ? false : 'Migration nicht im Repository');
  }
}
