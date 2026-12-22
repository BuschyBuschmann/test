import 'package:curaone/logic/note_form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int n = 0;
  String gen() => 'n${n++}';
  setUp(() => n = 0);

  test('leer und nur Leerraum: empty (auch NBSP und \\v)', () {
    for (final String t in <String>[
      '',
      '  ',
      '\u00A0\u00A0',
      '\v',
      '\u200B\n',
    ]) {
      expect(noteIssues(t), <NoteIssue>[NoteIssue.empty], reason: t);
    }
    expect(NoteForm.initial(newId: gen).isValid, isFalse);
  });

  test('Grenze 2000 Zeichen nach dem Trimmen', () {
    expect(noteIssues('x' * kNoteMaxLength), isEmpty);
    expect(noteIssues('x' * (kNoteMaxLength + 1)), <NoteIssue>[
      NoteIssue.tooLong,
    ]);
    expect(noteIssues('\u00A0${'x' * kNoteMaxLength}\v'), isEmpty);
    expect(noteCharsLeft('x' * 2012), -12);
    expect(noteCharsLeft('abc'), 1997);
  });

  test('Länge in Codepunkten, nicht in UTF-16-Einheiten', () {
    final String emoji = '\u{1F600}' * kNoteMaxLength;
    expect(emoji.length, kNoteMaxLength * 2);
    expect(noteLength(emoji), kNoteMaxLength);
    expect(noteIssues(emoji), isEmpty);
    expect(noteIssues('$emoji\u{1F600}'), <NoteIssue>[NoteIssue.tooLong]);
  });

  test('Zähler erst ab 1800', () {
    expect(noteShowsCounter('x' * 1799), isFalse);
    expect(noteShowsCounter('x' * 1800), isTrue);
    expect(noteShowsCounter('x' * 2100), isTrue);
  });

  test('Anfrage ist getrimmt, Zeilenumbrüche bleiben', () {
    final NotePreparation p = NoteForm.initial(newId: gen)
        .copyWith(text: '\u00A0Kniebeuge\nsauber \v')
        .prepare();
    expect(p.isValid, isTrue);
    expect(p.request!.text, 'Kniebeuge\nsauber');
    expect(p.request!.id, 'n0');
    expect(p.form.wasSubmitted, isTrue);
  });

  test('ungültig: keine Anfrage, nicht gebunden', () {
    final NotePreparation p = NoteForm.initial(newId: gen).prepare();
    expect(p.request, isNull);
    expect(p.issues, <NoteIssue>[NoteIssue.empty]);
    expect(p.form.wasSubmitted, isFalse);
  });

  test('Wiederholung behält die ID, geänderter Text bekommt eine neue', () {
    final NoteForm bound = NoteForm.initial(newId: gen)
        .copyWith(text: 'A')
        .prepare()
        .form;
    // Nur Leerraum geändert: gleicher Inhalt, gleiche ID.
    final NoteForm same = bound.copyWith(text: ' A ', newId: gen);
    expect(same.noteId, 'n0');
    expect(same.prepare().request!.id, 'n0');
    final NoteForm other = bound.copyWith(text: 'B', newId: gen);
    expect(other.noteId, 'n1');
    expect(other.wasSubmitted, isFalse);
    // Vor dem ersten Versuch ändert sich die ID nie.
    final NoteForm fresh = NoteForm.initial(newId: gen);
    expect(fresh.copyWith(text: 'a').copyWith(text: 'b').noteId, fresh.noteId);
  });

  test('isDirty: nur echter Text zählt', () {
    final NoteForm f = NoteForm.initial(newId: gen);
    expect(f.isDirty, isFalse);
    expect(f.copyWith(text: '\u00A0').isDirty, isFalse);
    expect(f.copyWith(text: 'x').isDirty, isTrue);
  });

  test('toString ohne Notiztext', () {
    final NoteForm f = NoteForm.initial(newId: gen).copyWith(text: 'geheim');
    expect(f.toString(), isNot(contains('geheim')));
    expect(f.prepare().request.toString(), isNot(contains('geheim')));
  });
}
