// Timer und Zähler im Übungsdetail (TR-3.1; Brief E-V3-8, Abschnitt 10; Plan
// F2-5d). Reine Dart-Logik (KONVENTIONEN 3): nur für die gezeigte Übung, ohne
// Session, schreibt nichts. Die Zeit kommt immer aus einer übergebenen Uhr
// (Regel 17), der Zustand ist unveränderlich; die Anzeige leitet alles aus dem
// Zustand und der Uhrzeit ab, die Signale (Cues) entstehen nur in [tick].
import '../l10n/strings_de.dart';
import 'session_cues.dart' show SessionCue;
import 'session_machine.dart' show kTenSecondsMs;

/// Was das Detail zeigt: ein Timer (Zeitübung) oder einen Zähler.
enum DetailKind { timer, counter }

/// Ziel einer Übung im Detail: Dauer je Satz oder Wiederholungen je Satz.
class DetailGoal {
  const DetailGoal.timer(this.seconds) : kind = DetailKind.timer, reps = 0;

  const DetailGoal.counter(this.reps) : kind = DetailKind.counter, seconds = 0;

  final DetailKind kind;
  final int seconds;
  final int reps;

  @override
  bool operator ==(Object other) =>
      other is DetailGoal &&
      other.kind == kind &&
      other.seconds == seconds &&
      other.reps == reps;

  @override
  int get hashCode => Object.hash(kind, seconds, reps);
}

final RegExp _amountPattern = RegExp(r'^(?:(\d+) × )?(.+)$');

/// Ziel aus dem Umfang, wie ihn „Heute“ zeigt („3 × 30 Sek.“, „2 Min“,
/// „3 × 12 Wdh.“, bei eigenen Übungen „3 × 10“). `null` bei Übungen ohne Zahl
/// und ohne Dauer („3 Sätze“, leer, freier Text): dort gibt es keinen
/// Abschnitt.
DetailGoal? detailGoalOf(String amount) {
  final RegExpMatch? m = _amountPattern.firstMatch(amount.trim());
  if (m == null) return null;
  final String per = m.group(2)!;
  final int? n = int.tryParse(per.split(' ').first);
  if (n == null || n < 1) return null;
  if (per == S.amountSeconds(n)) return DetailGoal.timer(n);
  if (per == S.amountMinutes(n)) return DetailGoal.timer(n * 60);
  if (per == S.amountReps(n) || per == '$n') return DetailGoal.counter(n);
  return null;
}

enum DetailTimerPhase { ready, running, paused, ended }

/// Ergebnis eines Taktes: der Zustand danach und die ausgelösten Signale.
class DetailTick {
  const DetailTick(this.timer, this.cues);

  final DetailTimer timer;
  final List<SessionCue> cues;
}

/// Countdown der Zeitübung (ein Satz).
class DetailTimer {
  const DetailTimer({
    required this.durationMs,
    this.phase = DetailTimerPhase.ready,
    this.startedAt,
    this.carriedMs = 0,
    this.tenCued = false,
  });

  /// Bereit mit der Dauer [seconds].
  factory DetailTimer.ready(int seconds) =>
      DetailTimer(durationMs: seconds * kMillisPerSecond);

  static const int kMillisPerSecond = 1000;

  final int durationMs;
  final DetailTimerPhase phase;

  /// Beginn des laufenden Abschnitts (nur in `running`).
  final DateTime? startedAt;

  /// Verbrauchte Zeit vor dem laufenden Abschnitt (Pausen zählen nicht).
  final int carriedMs;

  /// „Noch 10 Sekunden“ ist schon gemeldet.
  final bool tenCued;

  DetailTimer _copy({
    DetailTimerPhase? phase,
    DateTime? startedAt,
    bool clearStart = false,
    int? carriedMs,
    bool? tenCued,
  }) => DetailTimer(
    durationMs: durationMs,
    phase: phase ?? this.phase,
    startedAt: clearStart ? null : (startedAt ?? this.startedAt),
    carriedMs: carriedMs ?? this.carriedMs,
    tenCued: tenCued ?? this.tenCued,
  );

  int _usedMs(DateTime now) {
    final DateTime? s = startedAt;
    if (phase != DetailTimerPhase.running || s == null) return carriedMs;
    final int run = now.difference(s).inMilliseconds;
    return carriedMs + (run < 0 ? 0 : run);
  }

  /// Restzeit in Millisekunden (0 nach Ablauf).
  int remainingMs(DateTime now) {
    if (phase == DetailTimerPhase.ended) return 0;
    final int left = durationMs - _usedMs(now);
    return left < 0 ? 0 : (left > durationMs ? durationMs : left);
  }

  /// Zeigt die Zeile „noch 10 Sekunden“: läuft, Dauer über 10 s, höchstens
  /// 10 s übrig (wie die Session; bleibt bis zum Ablauf).
  bool tenLeft(DateTime now) =>
      phase == DetailTimerPhase.running &&
      durationMs > kTenSecondsMs &&
      remainingMs(now) <= kTenSecondsMs;

  /// Start bzw. „Nochmal“: von vorn.
  DetailTimer start(DateTime now) => DetailTimer(
    durationMs: durationMs,
    phase: DetailTimerPhase.running,
    startedAt: now,
  );

  DetailTimer pause(DateTime now) => phase != DetailTimerPhase.running
      ? this
      : _copy(
          phase: DetailTimerPhase.paused,
          carriedMs: _usedMs(now),
          clearStart: true,
        );

  DetailTimer resume(DateTime now) => phase != DetailTimerPhase.paused
      ? this
      : _copy(phase: DetailTimerPhase.running, startedAt: now);

  DetailTimer reset() => DetailTimer(durationMs: durationMs);

  /// Rechnet bis [now]: Ablauf und die Signale „noch 10 Sekunden“ und „Zeit
  /// abgelaufen“, je einmal. Schon abgelaufen: nur der Zustand, kein Signal.
  DetailTick tick(DateTime now) {
    if (phase != DetailTimerPhase.running) {
      return DetailTick(this, const <SessionCue>[]);
    }
    final int left = remainingMs(now);
    if (left <= 0) {
      return DetailTick(
        DetailTimer(
          durationMs: durationMs,
          phase: DetailTimerPhase.ended,
          tenCued: true,
        ),
        const <SessionCue>[SessionCue.timerEnd],
      );
    }
    if (!tenCued && durationMs > kTenSecondsMs && left <= kTenSecondsMs) {
      return DetailTick(_copy(tenCued: true), const <SessionCue>[
        SessionCue.tenSecondsLeft,
      ]);
    }
    return DetailTick(this, const <SessionCue>[]);
  }
}

/// Zähler der Zählübung (Wiederholungen eines Satzes).
class DetailCounter {
  const DetailCounter({required this.goal, this.count = 0});

  final int goal;
  final int count;

  bool get goalReached => count >= goal;

  DetailCounter plus() => DetailCounter(goal: goal, count: count + 1);

  DetailCounter minus() =>
      count <= 0 ? this : DetailCounter(goal: goal, count: count - 1);

  DetailCounter reset() => DetailCounter(goal: goal);
}
