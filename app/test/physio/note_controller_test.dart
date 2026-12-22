// Notiz anlegen (Plan F2-8, PB-C; L7-A11, A17): Prüfung, Tor gegen Doppeltipp,
// Wiederholung nach verlorener Antwort ohne Dublette, nur die letzte Antwort
// zählt, Entwurf nur im Arbeitsspeicher.
import 'dart:async';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/note_form.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/note_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;
  late NoteController c;
  int ids = 0;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
    ids = 0;
    c = NoteController(s, 'pat-jonas', newId: () => 'note-${++ids}');
  });

  int noteCount() => fake.notes.values
      .where((FakeNoteRow n) => n.patientId == 'pat-jonas')
      .length;

  test(
    'Speichern: Autor, Verletzung, Zeit vom Server; Panel darf schließen',
    () async {
      c.setText('  Kniebeuge sauber.\nTreppe noch unsicher.  ');
      expect(c.hasUnsavedInput, isTrue);
      expect(c.canSubmit, isTrue);
      expect(await c.submit(), isTrue);
      expect(c.state, NoteState.saved);
      expect(c.hasUnsavedInput, isFalse);
      final FakeNoteRow n = fake.notes['note-1']!;
      expect(n.text, 'Kniebeuge sauber.\nTreppe noch unsicher.');
      expect(n.authorId, 'ph-anna');
      expect(n.injuryId, 'inj-pat-jonas');
    },
  );

  test(
    'leer (auch NBSP und \\v) und zu lang: Eingabefehler ohne Aufruf',
    () async {
      expect(c.canSubmit, isFalse);
      expect(await c.submit(), isFalse);
      expect(c.issues, <NoteIssue>[NoteIssue.empty]);
      c.setText('\u00A0\u000B ');
      expect(c.hasUnsavedInput, isFalse);
      expect(await c.submit(), isFalse);
      expect(c.issues, <NoteIssue>[NoteIssue.empty]);
      c.setText('x' * (kNoteMaxLength + 1));
      expect(await c.submit(), isFalse);
      expect(c.issues, <NoteIssue>[NoteIssue.tooLong]);
      expect(fake.calls['addNote'], isNull);
      c.setText('x' * kNoteMaxLength);
      expect(c.issues, isEmpty);
      expect(await c.submit(), isTrue);
    },
  );

  test(
    'Doppeltipp: ein Aufruf, Eingabe während des Speicherns gesperrt',
    () async {
      c.setText('Text');
      final Completer<void> gate = fake.hold('addNote');
      final Future<bool> first = c.submit();
      await settle();
      expect(c.isSaving, isTrue);
      expect(c.isBusy, isTrue);
      expect(c.canSubmit, isFalse);
      c.setText('anderer Text');
      expect(c.form.text, 'Text');
      expect(await c.submit(), isFalse);
      gate.complete();
      expect(await first, isTrue);
      expect(fake.calls['addNote'], 1);
      expect(noteCount(), 3);
    },
  );

  test('Fehler: Text bleibt, Wiederholung nutzt dieselbe ID', () async {
    c.setText('Text');
    fake.failNext('addNote', PhysioFakeBackend.offline);
    expect(await c.submit(), isFalse);
    expect(c.state, NoteState.failed);
    expect(c.error, PhysioErrorKind.offline);
    expect(c.form.text, 'Text');
    expect(c.hasUnsavedInput, isTrue);
    expect(await c.submit(), isTrue);
    expect(fake.notes.containsKey('note-1'), isTrue);
    expect(ids, 1);
  });

  test('Antwort verloren: Wiederholung legt keine zweite Notiz an', () async {
    c.setText('Text');
    fake.failNext('addNote', PhysioFakeBackend.timeout, afterEffect: true);
    expect(await c.submit(), isFalse);
    expect(c.error, PhysioErrorKind.timeout);
    expect(noteCount(), 3, reason: 'der Server hat sie schon');
    expect(await c.submit(), isTrue);
    expect(noteCount(), 3);
  });

  test('geänderter Text nach einem Versuch bekommt eine neue ID', () async {
    c.setText('Text');
    fake.failNext('addNote', PhysioFakeBackend.timeout);
    await c.submit();
    final String first = c.form.noteId;
    c.setText('Text und mehr');
    expect(c.form.noteId, isNot(first));
    expect(await c.submit(), isTrue);
  });

  test('Server lehnt den Text ab (invalid_text, text_too_long)', () async {
    c.setText('Text');
    fake.failNext(
      'addNote',
      const BackendFailure(
        FailureKind.rejected,
        sqlState: '22023',
        message: 'text_too_long',
      ),
    );
    expect(await c.submit(), isFalse);
    expect(c.error, PhysioErrorKind.textTooLong);
    fake.failNext(
      'addNote',
      const BackendFailure(
        FailureKind.rejected,
        sqlState: '22023',
        message: 'invalid_text',
      ),
    );
    expect(await c.submit(), isFalse);
    expect(c.error, PhysioErrorKind.invalidText);
  });

  test('fremder Patient: nicht erlaubt, Text bleibt', () async {
    final NoteController other = NoteController(s, 'pat-nord');
    other.setText('Text');
    expect(await other.submit(), isFalse);
    expect(other.error, PhysioErrorKind.notAllowed);
    expect(other.hasUnsavedInput, isTrue);
  });

  test(
    'Abmelden während des Speicherns: Antwort wird verworfen, Entwurf weg',
    () async {
      c.setText('Text');
      final Completer<void> gate = fake.hold('addNote');
      final Future<bool> pending = c.submit();
      await settle();
      await s.signOut();
      gate.complete();
      expect(await pending, isFalse);
      expect(c.state, NoteState.editing);
      expect(c.form.text, '');
      expect(c.hasUnsavedInput, isFalse);
    },
  );

  test('Sitzung abgelaufen und erneuert: Speichern gelingt', () async {
    fake
      ..refreshSucceeds = true
      ..expireSession(emitEvent: false);
    c.setText('Text');
    expect(await c.submit(), isTrue);
  });

  test(
    'Sitzung abgelaufen: Fehler, Text bleibt für die erneute Anmeldung',
    () async {
      fake.expireSession(emitEvent: false);
      c.setText('Text');
      expect(await c.submit(), isFalse);
      expect(c.error, PhysioErrorKind.sessionExpired);
      expect(c.form.text, 'Text');
    },
  );

  test('dispose während des Speicherns: keine Benachrichtigung mehr', () async {
    c.setText('Text');
    int notified = 0;
    c.addListener(() => notified++);
    final Completer<void> gate = fake.hold('addNote');
    final Future<bool> pending = c.submit();
    await settle();
    final int before = notified;
    c.dispose();
    gate.complete();
    expect(await pending, isFalse);
    expect(notified, before);
  });

  test('reset: neues Formular mit neuer ID', () async {
    c.setText('Text');
    await c.submit();
    c.reset();
    expect(c.state, NoteState.editing);
    expect(c.form.text, '');
    expect(c.form.noteId, 'note-2');
  });

  test('Notiztext nicht in toString', () {
    c.setText('Geheimer Befund');
    expect(c.form.toString().contains('Geheimer'), isFalse);
    expect(c.toString().contains('Geheimer'), isFalse);
  });
}
