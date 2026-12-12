// Speicher der geführten Session (Plan F2-5, Abschnitt 3; RF-2): ein
// JSON-Dokument unter `curaone.session.v1` (`kSessionStorageKey`, in
// `kAllStorageKeys`, von „Alles löschen“ entfernt). Muster wie
// `framework_cache.dart`/`display_store.dart`: Lesen ist tolerant — ein
// unlesbares Dokument ergibt „keine Session“ und wird entfernt, nie eine
// Ausnahme beim Start. Gespeichert wird bei jeder Zustandsänderung (nicht bei
// einem `tick` ohne Änderung).
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;

import '../logic/json_support.dart';
import '../logic/session_machine.dart';
import 'data_eraser.dart';
import 'key_value_store.dart';
import 'state_store.dart';

abstract class SessionStore implements DataEraser {
  /// `null`: nichts oder Unbrauchbares gespeichert (wirft nie).
  Future<SessionState?> load();

  Future<void> save(SessionState state);

  /// Entfernt das Dokument.
  Future<void> clear();
}

class StoreSessionStore implements SessionStore {
  StoreSessionStore(this._store);

  final KeyValueStore _store;

  @override
  Future<SessionState?> load() async {
    final String? raw;
    try {
      raw = await _store.read(kSessionStorageKey);
    } on Object catch (e) {
      // Ohne Inhalt (Datenschutz, L4-A20).
      debugPrint('Session nicht lesbar: ${e.runtimeType}');
      return null;
    }
    if (raw == null) return null;
    try {
      return SessionState.fromJson(asJson(jsonDecode(raw), 'Session'));
    } on Object catch (e) {
      debugPrint('Session verworfen: ${e.runtimeType}');
      await _removeQuietly();
      return null;
    }
  }

  Future<void> _removeQuietly() async {
    try {
      await _store.remove(kSessionStorageKey);
    } on Object catch (e) {
      debugPrint('Session nicht entfernt: ${e.runtimeType}');
    }
  }

  @override
  Future<void> save(SessionState state) =>
      _store.write(kSessionStorageKey, state.toJsonString());

  @override
  Future<void> clear() => _store.remove(kSessionStorageKey);

  @override
  Future<void> eraseAll() => clear();
}

/// Ohne Plattformspeicher (Prüfumgebung, Tests, Standard der Sitzung ohne
/// Verdrahtung).
class MemorySessionStore implements SessionStore {
  MemorySessionStore([this.state]);

  SessionState? state;

  /// Zahl der Speichervorgänge (Tests: kein Speichern bei `tick`).
  int saves = 0;

  @override
  Future<SessionState?> load() async => state;

  @override
  Future<void> save(SessionState value) async {
    saves++;
    state = value;
  }

  @override
  Future<void> clear() async => state = null;

  @override
  Future<void> eraseAll() => clear();
}
