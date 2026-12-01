// Darstellungs-Einstellungen (Design-Brief v3 5.2, Plan 1.4): Thema,
// Heute-Ansicht, Pfad-Ansicht, Himmel (Schlüssel `world`), Ton, Vibration.
// Eigenes kleines Dokument unter `curaone.display.v1` (gleicher Schlüssel,
// kein Versionssprung), getrennt vom Zustandsdokument; es bleibt über den
// Neustart erhalten (V2-7) und wird von „Alles löschen“ mitgelöscht (B-21).
// Ein alter Schlüssel `reduceTransparency` wird beim Lesen ignoriert und
// nicht mehr geschrieben. Reine Dart-Logik, kein Flutter-Import.
import 'dart:convert';

import 'world_time.dart';

/// Thema der Inhaltsflächen (Brief v3 0.2 Nr. 1): folgt dem System oder ist
/// überschrieben.
enum ThemeChoice {
  system,
  light,
  dark;

  static ThemeChoice fromJsonName(Object? value) {
    for (final ThemeChoice c in ThemeChoice.values) {
      if (c.name == value) return c;
    }
    return ThemeChoice.system;
  }
}

/// Ansicht von Heute (Brief v3 0.2 Nr. 2): Anzeigetafel (Standard) oder
/// Kartenstapel.
enum TodayView {
  board,
  cards;

  static TodayView fromJsonName(Object? value) {
    for (final TodayView v in TodayView.values) {
      if (v.name == value) return v;
    }
    return TodayView.board;
  }
}

/// Ansicht des Pfads (Brief v3 0.2 Nr. 3): Eisberg (Standard) oder
/// Spielplan.
enum PathView {
  iceberg,
  schedule;

  static PathView fromJsonName(Object? value) {
    for (final PathView v in PathView.values) {
      if (v.name == value) return v;
    }
    return PathView.iceberg;
  }
}

class DisplaySettings {
  const DisplaySettings({
    this.world = WorldChoice.automatic,
    this.theme = ThemeChoice.system,
    this.todayView = TodayView.board,
    this.pathView = PathView.iceberg,
    this.sound = true,
    this.vibration = true,
  });

  /// Liest das gespeicherte Dokument **tolerant**: Die Einstellungen sind
  /// keine kritischen Daten. Kein JSON, falsche Struktur oder unbekannte
  /// Werte ergeben je Feld den Standard (nie eine Ausnahme).
  factory DisplaySettings.fromJsonString(String? raw) {
    if (raw == null) return const DisplaySettings();
    Object? parsed;
    try {
      parsed = jsonDecode(raw);
    } on FormatException {
      return const DisplaySettings();
    }
    if (parsed is! Map<String, Object?>) return const DisplaySettings();
    final Map<String, Object?> doc = parsed;
    bool flag(String key, bool fallback) {
      final Object? v = doc[key];
      return v is bool ? v : fallback;
    }

    return DisplaySettings(
      world: WorldChoice.fromJsonName(doc['world']),
      theme: ThemeChoice.fromJsonName(doc['theme']),
      todayView: TodayView.fromJsonName(doc['todayView']),
      pathView: PathView.fromJsonName(doc['pathView']),
      sound: flag('sound', true),
      vibration: flag('vibration', true),
    );
  }

  /// „Himmel“ im Eisberg: Automatisch oder ein fester Himmel (Schlüssel
  /// `world`, gleiche Werte wie bisher).
  final WorldChoice world;
  final ThemeChoice theme;

  /// Heute: Anzeigetafel (`board`) oder Kartenstapel (`cards`).
  final TodayView todayView;

  /// Pfad: Eisberg (`iceberg`) oder Spielplan (`schedule`).
  final PathView pathView;

  /// Ton und Vibration (Standard an, B-17); wirken ab L4.
  final bool sound;
  final bool vibration;

  DisplaySettings copyWith({
    WorldChoice? world,
    ThemeChoice? theme,
    TodayView? todayView,
    PathView? pathView,
    bool? sound,
    bool? vibration,
  }) {
    return DisplaySettings(
      world: world ?? this.world,
      theme: theme ?? this.theme,
      todayView: todayView ?? this.todayView,
      pathView: pathView ?? this.pathView,
      sound: sound ?? this.sound,
      vibration: vibration ?? this.vibration,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'world': world.jsonName,
    'theme': theme.name,
    'todayView': todayView.name,
    'pathView': pathView.name,
    'sound': sound,
    'vibration': vibration,
  };

  String toJsonString() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is DisplaySettings &&
      other.world == world &&
      other.theme == theme &&
      other.todayView == todayView &&
      other.pathView == pathView &&
      other.sound == sound &&
      other.vibration == vibration;

  @override
  int get hashCode =>
      Object.hash(world, theme, todayView, pathView, sound, vibration);
}
