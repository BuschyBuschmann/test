// Frage an meinen Physio (Plan F2-6, 8.8; Brief-Ergänzung 5, Teil B): die
// Liste eigener Fragen mit Status und die Zahl für die Profil-Zeile. Reine
// Dart-Logik ohne Flutter (KONVENTIONEN 3); keine Texte.
//
// Quellen, von unten nach oben (wie die Terminsicht, F2-4b3):
//  1. Server: `patient_questions` aus dem Framework (`offen`/`besprochen`,
//     auch aus dem Zwischenspeicher);
//  2. gesendet, aber noch nicht neu geladen: gilt als `offen` (sonst
//     verschwände die Frage zwischen Senden und nächstem Laden);
//  3. Warteschlange: noch nicht gesendet (`Wird gesendet`), nach einem
//     Fehlversuch oder zurückgestellt (`Wartet auf Verbindung`); dauerhaft
//     abgelehnt und gehalten: `Nicht gesendet` (Nutzerentscheid: gehalten
//     bis „Alles löschen“, ohne Verbindungszusage).
// Gleiche IDs ersetzen sich (die Server-Zeile gewinnt). Neueste zuerst.
import 'framework.dart';
import 'outbox.dart';
import 'text_trim.dart';

/// Höchstlänge einer Frage in Zeichen (Unicode-Codepunkte wie
/// `char_length` am Server; O-34 [Vorschlag 500], Nutzerentscheid 500).
const int kQuestionMaxLength = 500;

/// Länge von [text] so, wie sie gesendet wird: ohne führende und folgende
/// Leerzeichen und Zeilenumbrüche (die App sendet `trim`), gezählt in
/// Unicode-Codepunkten wie `char_length` am Server.
int questionLength(String text) => text.trim().runes.length;

/// Kann [text] gesendet werden? Nicht leer und getrimmt höchstens
/// [kQuestionMaxLength] Zeichen. „Leer“ ist dieselbe Regel wie am Server
/// (`is_blank_text`, F2-8): Text nur aus Leerraum im Sinn von
/// `kBlankCodeUnits` (auch NBSP und `\v`) gilt als leer ([isBlankText]).
bool isSendableQuestion(String text) =>
    !isBlankText(text) && questionLength(text) <= kQuestionMaxLength;

/// Zeichenzahl, ab der „noch N Zeichen“ erscheint (90 % der Höchstlänge).
const int kQuestionHintFromLength = kQuestionMaxLength * 9 ~/ 10;

/// Zeichen bis zur Höchstlänge; negativ: so viele zu viel.
int questionCharsLeft(String text) => kQuestionMaxLength - questionLength(text);

/// Status einer Frage in der Liste (Ergänzung 5, Statuswörter).
enum QuestionEntryStatus {
  /// In der Warteschlange, noch kein Fehlversuch.
  sending,

  /// Nach einem Fehlversuch, zurückgestellt oder gehalten.
  waiting,

  /// Vom Server dauerhaft abgelehnt, gehalten bis „Alles löschen“ (Nutzerentscheid
  /// F2-L5R): kein Versprechen, dass sie noch ankommt.
  notSent,

  /// Am Server, nicht besprochen.
  open,

  /// Am Server, besprochen.
  discussed;

  /// Zählt für die Profil-Zeile („N offen“: offen und nicht gesendet).
  bool get countsAsOpen => this != discussed;
}

/// Eine Zeile der Fragenliste.
class QuestionEntry {
  const QuestionEntry({
    required this.id,
    required this.text,
    required this.status,
    required this.createdAt,
    this.discussedAt,
  });

  final String id;
  final String text;
  final QuestionEntryStatus status;

  /// Am Server: `created_at`; noch nicht dort: Zeitpunkt des Einreihens.
  final DateTime createdAt;
  final DateTime? discussedAt;
}

/// Die Liste aus Server-Fragen [server], gesendeten noch nicht neu geladenen
/// Einträgen [sent] und der Warteschlange [outbox]; neueste zuerst.
List<QuestionEntry> questionEntries({
  required List<PatientQuestion> server,
  Iterable<OutboxEntry> sent = const <OutboxEntry>[],
  required Outbox outbox,
}) {
  final Map<String, QuestionEntry> byId = <String, QuestionEntry>{};
  for (final OutboxEntry e in outbox.entries) {
    if (e.kind != OutboxKind.questionSubmit) continue;
    final String id = '${e.payload['id']}';
    final bool waiting = e.attempts > 0 || e.deferred || e.isBlocked;
    byId[id] = QuestionEntry(
      id: id,
      text: '${e.payload['text']}',
      status: e.isHeldQuestion
          ? QuestionEntryStatus.notSent
          : waiting
          ? QuestionEntryStatus.waiting
          : QuestionEntryStatus.sending,
      createdAt: e.createdAt,
    );
  }
  for (final OutboxEntry e in sent) {
    if (e.kind != OutboxKind.questionSubmit) continue;
    final String id = '${e.payload['id']}';
    byId[id] = QuestionEntry(
      id: id,
      text: '${e.payload['text']}',
      status: QuestionEntryStatus.open,
      createdAt: e.createdAt,
    );
  }
  for (final PatientQuestion q in server) {
    byId[q.id] = QuestionEntry(
      id: q.id,
      text: q.text,
      status: q.status == QuestionStatus.discussed
          ? QuestionEntryStatus.discussed
          : QuestionEntryStatus.open,
      createdAt: q.createdAt,
      discussedAt: q.discussedAt,
    );
  }
  final List<QuestionEntry> out = byId.values.toList();
  // Neueste zuerst; stabil bei gleichem Zeitpunkt (spätere Eingänge vorn).
  final List<QuestionEntry> order = List<QuestionEntry>.of(out);
  out.sort((QuestionEntry a, QuestionEntry b) {
    final int c = b.createdAt.compareTo(a.createdAt);
    return c != 0 ? c : order.indexOf(b).compareTo(order.indexOf(a));
  });
  return List<QuestionEntry>.unmodifiable(out);
}

/// Zahl der Profil-Zeile: offene und nicht gesendete Fragen.
int openQuestionCount(List<QuestionEntry> entries) =>
    entries.where((QuestionEntry e) => e.status.countsAsOpen).length;
