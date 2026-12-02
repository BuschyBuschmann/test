// Reine Himmelsfunktion (Design-Brief v3, 3.7): aus einer festen Uhr die
// Tageszeit-Phase des Himmels über dem Eisberg, **ohne Überblendung**
// ([skyPhaseAt], [resolveSkyPhase]). Die v2-Mischung zweier Phasen ist mit V3-8
// entfallen.
// Kein Flutter-Import (KONVENTIONEN Regel 3). Die Uhr für den Himmel kommt nur
// über diese Datei ([WorldClock]); Tests setzen eine feste Uhr.
//
// Zeitregel (lokale Gerätezeit): Morgen 5–10, Mittag 10–17, Abend 17–21,
// Nacht 21–5 Uhr. Die Grenze gehört zur späteren Phase.
import 'clock.dart';

/// Die vier Tageszeiten des Himmels.
enum WorldPhase { morning, midday, evening, night }

/// Auswahl „Himmel“ (Profil → Darstellung): Automatisch (Standard) oder ein
/// fester Look ohne Überblendung.
enum WorldChoice {
  automatic,
  morning,
  midday,
  evening,
  night;

  /// Name im Speicher (`curaone.display.v1`).
  String get jsonName => name;

  static WorldChoice fromJsonName(Object? value) {
    for (final WorldChoice c in WorldChoice.values) {
      if (c.name == value) return c;
    }
    return WorldChoice.automatic;
  }

  /// Fester Look; `null` bei „Automatisch“.
  WorldPhase? get fixedPhase => switch (this) {
    WorldChoice.automatic => null,
    WorldChoice.morning => WorldPhase.morning,
    WorldChoice.midday => WorldPhase.midday,
    WorldChoice.evening => WorldPhase.evening,
    WorldChoice.night => WorldPhase.night,
  };
}

/// Stunde (lokal, volle Stunde), ab der eine Phase beginnt.
const Map<WorldPhase, int> kWorldPhaseStartHour = <WorldPhase, int>{
  WorldPhase.morning: 5,
  WorldPhase.midday: 10,
  WorldPhase.evening: 17,
  WorldPhase.night: 21,
};

/// Reihenfolge der Phasen im Tageslauf.
const List<WorldPhase> kWorldPhaseOrder = <WorldPhase>[
  WorldPhase.morning,
  WorldPhase.midday,
  WorldPhase.evening,
  WorldPhase.night,
];

/// Phase, die zu [minuteOfDay] (0 … 1440, auch gebrochen) ohne Überblendung
/// gilt.
WorldPhase worldPhaseAtMinute(double minuteOfDay) {
  // Die Nacht läuft über Mitternacht: vor 5 Uhr gilt noch sie.
  WorldPhase result = WorldPhase.night;
  for (final WorldPhase p in kWorldPhaseOrder) {
    if (minuteOfDay >= kWorldPhaseStartHour[p]! * 60) result = p;
  }
  return result;
}

/// Himmelsphase zur lokalen Zeit [time], **ohne Überblendung** (Brief v3 3.7):
/// Morgen 5–10, Mittag 10–17, Abend 17–21, Nacht 21–5 Uhr. Die Grenze gehört
/// zur späteren Phase (`05:00` ist Morgen, `04:59` noch Nacht).
WorldPhase skyPhaseAt(DateTime time) => worldPhaseAtMinute(
  time.hour * 60.0 + time.minute + time.second / 60 + time.millisecond / 60000,
);

/// Himmel für eine Auswahl: fester Himmel oder die Zeitregel ohne
/// Überblendung.
WorldPhase resolveSkyPhase(WorldChoice choice, DateTime now) =>
    choice.fixedPhase ?? skyPhaseAt(now);

/// Die Uhr des Himmels: der einzige Ort, an dem der Himmel die Gerätezeit liest.
/// Produktion `WorldClock()` (Systemuhr), Tests eine feste Uhr.
class WorldClock {
  const WorldClock([this._clock = DateTime.now]);

  final Clock _clock;

  DateTime now() => _clock();

  /// Himmelsphase ohne Überblendung (Brief v3 3.7).
  WorldPhase skyPhaseFor(WorldChoice choice) => resolveSkyPhase(choice, now());
}
