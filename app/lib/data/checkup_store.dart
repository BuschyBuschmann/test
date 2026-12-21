// Speicher des Tages-Check-ups (Plan F2-6, 2, 8.1; A1, A3): ein JSON-Dokument
// unter `curaone.checkup.v1` (`kCheckupStorageKey`, in `kAllStorageKeys`,
// von „Alles löschen“ entfernt). Es hält **nur den heutigen Tag**: Stufe
// (Wegklicken je Tag), die heutigen Antworten (Kürzung und Hinweis müssen
// offline und nach einem Neustart wirken) und den offenen festen Hinweis.
// Ein Dokument eines früheren Tages wird beim Lesen verworfen (die Antworten
// gelten nur für ihren Tag), ein unlesbares ebenso; das Lesen wirft nie.
//
// Muster wie `session_store.dart`. Es ist ein eigener Schlüssel: kein
// Schema-Sprung des Zustandsdokuments (A1). Keine Antworten, Werte oder Tage
// in Logs (Datenschutz, L5-A13).
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;

import '../logic/clock.dart';
import '../logic/daily_checkup_draft.dart';
import '../logic/json_support.dart';
import 'data_eraser.dart';
import 'key_value_store.dart';
import 'state_store.dart';

abstract class CheckupStore implements DataEraser {
  /// Der Zustand für den Tag [today]; `null`, wenn nichts oder nur
  /// Unbrauchbares bzw. ein Dokument eines anderen Tages gespeichert ist
  /// (wirft nie). Ein früherer Tag wird dabei entfernt.
  Future<DailyCheckupDay?> load(LocalDay today);

  /// Ersetzt das Dokument (ein Tag, ein Dokument).
  Future<void> save(DailyCheckupDay day);

  Future<void> clear();
}

class StoreCheckupStore implements CheckupStore {
  StoreCheckupStore(this._store);

  final KeyValueStore _store;

  @override
  Future<DailyCheckupDay?> load(LocalDay today) async {
    final String? raw;
    try {
      raw = await _store.read(kCheckupStorageKey);
    } on Object catch (e) {
      debugPrint('Check-up nicht lesbar: ${e.runtimeType}');
      return null;
    }
    if (raw == null) return null;
    final DailyCheckupDay doc;
    try {
      doc = DailyCheckupDay.fromJson(asJson(jsonDecode(raw), 'Check-up'));
    } on Object catch (e) {
      debugPrint('Check-up verworfen: ${e.runtimeType}');
      await _removeQuietly();
      return null;
    }
    if (doc.day == today) return doc;
    // Älter als heute: verworfen. Liegt der Tag in der Zukunft (Uhr
    // zurückgestellt), bleibt das Dokument unberührt, gilt aber nicht.
    if (doc.day.isBefore(today)) await _removeQuietly();
    return null;
  }

  Future<void> _removeQuietly() async {
    try {
      await _store.remove(kCheckupStorageKey);
    } on Object catch (e) {
      debugPrint('Check-up nicht entfernt: ${e.runtimeType}');
    }
  }

  @override
  Future<void> save(DailyCheckupDay day) =>
      _store.write(kCheckupStorageKey, jsonEncode(day.toJson()));

  @override
  Future<void> clear() => _store.remove(kCheckupStorageKey);

  @override
  Future<void> eraseAll() => clear();
}

/// Ohne Plattformspeicher (Prüfumgebung, Tests, Standard ohne Verdrahtung).
class MemoryCheckupStore implements CheckupStore {
  MemoryCheckupStore([this.doc]);

  DailyCheckupDay? doc;

  /// Zahl der Speichervorgänge (Tests).
  int saves = 0;

  @override
  Future<DailyCheckupDay?> load(LocalDay today) async {
    final DailyCheckupDay? d = doc;
    if (d == null || d.day != today) return null;
    return d;
  }

  @override
  Future<void> save(DailyCheckupDay day) async {
    saves++;
    doc = day;
  }

  @override
  Future<void> clear() async => doc = null;

  @override
  Future<void> eraseAll() => clear();
}
