// Notiz zu einem Patienten (Plan F2-8, PB-C, 2 „F2-8b2“; Brief E-V3-11, 4.7).
// Formularlogik und Notiz-ID stehen in `lib/logic/note_form.dart`. Der Entwurf
// lebt nur im Arbeitsspeicher; die UI meldet ihn über [hasUnsavedInput] und
// [isBusy] bei `PhysioUnsavedGuard` an.
//
// Rennen: Während eines laufenden Aufrufs ist ein zweites „Speichern“ und jede
// Eingabe wirkungslos (Tor, Feld schreibgeschützt). Nur die Antwort des zuletzt
// gestarteten Aufrufs zählt; nach [discard], [reset] und [dispose] kommt keine
// ältere mehr an. Eine Wiederholung nach unklarer Antwort trägt dieselbe ID
// (der Server meldet `23505`, die Schicht wertet es als Erfolg): keine zweite
// Notiz.
import 'package:flutter/foundation.dart';

import '../../logic/note_form.dart';
import '../../logic/physio_error_kind.dart';
import 'physio_errors.dart';
import 'physio_session.dart';

enum NoteState { editing, saving, failed, saved }

class NoteController extends ChangeNotifier implements SessionBound {
  NoteController(this._session, this.patientId, {String Function()? newId})
    : _newId = newId,
      _form = NoteForm.initial(newId: newId) {
    _session.register(this);
  }

  final PhysioSession _session;
  final String patientId;
  final String Function()? _newId;

  NoteForm _form;
  NoteState _state = NoteState.editing;
  PhysioErrorKind? _error;
  List<NoteIssue> _issues = const <NoteIssue>[];
  int _request = 0;
  bool _disposed = false;

  NoteForm get form => _form;
  NoteState get state => _state;

  /// Fehler des Servers bzw. Netzes beim letzten Versuch (Eingaben bleiben).
  PhysioErrorKind? get error => _error;

  /// Eingabefehler des letzten Versuchs, „Speichern“ zu tippen (sonst leer).
  List<NoteIssue> get issues => _issues;

  bool get isSaving => _state == NoteState.saving;

  /// Die Notiz ist angekommen (das Panel schließt).
  bool get isSaved => _state == NoteState.saved;

  /// „Notiz speichern“ ist aktiv: Text vorhanden und kein Aufruf läuft.
  bool get canSubmit => !isSaving && !isSaved && _form.isValid;

  /// Es gibt Text, der beim Schließen verloren ginge („Änderungen verwerfen?“).
  bool get hasUnsavedInput => !isSaved && _form.isDirty;

  /// Ein Schreibvorgang läuft: nicht verlassen, nicht verwerfen.
  bool get isBusy => isSaving;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// Ändert den Text; wirkungslos während des Speicherns und danach.
  void setText(String value) {
    if (isSaving || isSaved) return;
    _form = _form.copyWith(text: value, newId: _newId);
    _issues = const <NoteIssue>[];
    _changed();
  }

  /// „Notiz speichern“ bzw. „Nochmal versuchen“. `true`, wenn die Notiz
  /// gespeichert ist. Bei Eingabefehlern kein Aufruf ([issues]); wirkungslos
  /// (`false`) während eines laufenden Aufrufs.
  Future<bool> submit() async {
    if (isSaving || isSaved) return isSaved;
    final NotePreparation prep = _form.prepare();
    if (!prep.isValid) {
      _issues = prep.issues;
      _changed();
      return false;
    }
    _form = prep.form;
    final NoteRequest request = prep.request!;
    final int token = ++_request;
    _state = NoteState.saving;
    _error = null;
    _issues = const <NoteIssue>[];
    _changed();
    try {
      await _session.run((b) => b.addNote(patientId, request));
      if (token != _request) return false;
      _state = NoteState.saved;
      _changed();
      return true;
    } on Object catch (e) {
      if (token != _request) return false;
      _error = physioErrorOf(e);
      _state = NoteState.failed;
      _changed();
      return false;
    }
  }

  /// Neues, leeres Formular (Panel neu geöffnet); eine noch laufende Antwort
  /// wird nicht mehr übernommen.
  void reset() {
    _request++;
    _form = NoteForm.initial(newId: _newId);
    _state = NoteState.editing;
    _error = null;
    _issues = const <NoteIssue>[];
    _changed();
  }

  @override
  void discard() => reset();

  @override
  void dispose() {
    _disposed = true;
    _request++;
    _session.unregister(this);
    super.dispose();
  }
}
