// Notiz zu einem Patienten (F2-8, Brief 7, 4.7): Prüfung mit Unicode-Trim,
// Länge in Codepunkten wie `char_length` am Server und die Notiz-ID für das
// idempotente `INSERT`. Eine Wiederholung nach unklarer Antwort behält die ID
// (Server: `23505` = Erfolg); geänderter Text nach einem Sendeversuch bekommt
// eine neue. Notiztext nie in `toString`. Reine Dart-Logik.
import 'ids.dart';
import 'text_trim.dart';

/// Höchstlänge einer Notiz in Zeichen (Nutzerentscheid 2000, Server-`CHECK`).
const int kNoteMaxLength = 2000;

/// Länge, ab der der Zähler erscheint (90 %).
const int kNoteHintFromLength = kNoteMaxLength * 9 ~/ 10;

enum NoteIssue {
  /// Nach dem Trimmen ist nichts übrig (auch NBSP, `\v`).
  empty,

  /// Mehr als [kNoteMaxLength] Zeichen nach dem Trimmen.
  tooLong,
}

/// Länge des gesendeten Textes (getrimmt, Codepunkte).
int noteLength(String text) => trimUnicode(text).runes.length;

/// Zeichen bis zur Höchstlänge; negativ: so viele zu viel.
int noteCharsLeft(String text) => kNoteMaxLength - noteLength(text);

/// Der Zähler soll erscheinen (ab 1800 Zeichen, auch darüber).
bool noteShowsCounter(String text) => noteLength(text) >= kNoteHintFromLength;

/// Probleme eines Textes; höchstens eines.
List<NoteIssue> noteIssues(String text) {
  final int n = noteLength(text);
  if (n == 0) return const <NoteIssue>[NoteIssue.empty];
  if (n > kNoteMaxLength) return const <NoteIssue>[NoteIssue.tooLong];
  return const <NoteIssue>[];
}

/// Eingabe für das Anlegen (ohne Notiztext in `toString`).
class NoteRequest {
  const NoteRequest({required this.id, required this.text});

  final String id;

  /// Getrimmt; Zeilenumbrüche im Text bleiben.
  final String text;

  @override
  String toString() => 'NoteRequest($id)';
}

class NotePreparation {
  const NotePreparation({
    required this.form,
    this.request,
    this.issues = const <NoteIssue>[],
  });

  /// Formular nach dem Versuch (bei Erfolg an die ID gebunden).
  final NoteForm form;

  /// `null`, wenn [issues] nicht leer ist.
  final NoteRequest? request;
  final List<NoteIssue> issues;

  bool get isValid => request != null;
}

class NoteForm {
  const NoteForm._({required this.noteId, this.text = '', this.boundText});

  /// Leeres Formular mit frischer Notiz-ID.
  factory NoteForm.initial({String Function()? newId}) =>
      NoteForm._(noteId: (newId ?? newUuid)());

  /// ID, die der nächste Sendeversuch trägt.
  final String noteId;

  /// Eingabe wie getippt.
  final String text;

  /// Getrimmter Text des letzten Sendeversuchs, an den [noteId] gebunden ist.
  final String? boundText;

  /// Ein Sendeversuch war schon an [noteId] gebunden.
  bool get wasSubmitted => boundText != null;

  /// Es gibt etwas, das beim Schließen verworfen würde.
  bool get isDirty => !isBlankText(text);

  List<NoteIssue> get issues => noteIssues(text);
  bool get isValid => issues.isEmpty;

  /// Ändert den Text. Ändert sich nach einem Sendeversuch der getrimmte Text,
  /// bekommt das Formular eine neue ID; sonst bleibt sie.
  NoteForm copyWith({String? text, String Function()? newId}) {
    final String next = text ?? this.text;
    final String? bound = boundText;
    if (bound != null && trimUnicode(next) != bound) {
      return NoteForm._(noteId: (newId ?? newUuid)(), text: next);
    }
    return NoteForm._(noteId: noteId, text: next, boundText: bound);
  }

  /// Prüft den Text und bindet die ID an ihn.
  NotePreparation prepare() {
    final List<NoteIssue> found = issues;
    if (found.isNotEmpty) return NotePreparation(form: this, issues: found);
    final String trimmed = trimUnicode(text);
    return NotePreparation(
      form: NoteForm._(noteId: noteId, text: text, boundText: trimmed),
      request: NoteRequest(id: noteId, text: trimmed),
    );
  }

  @override
  String toString() => 'NoteForm($noteId)';
}
