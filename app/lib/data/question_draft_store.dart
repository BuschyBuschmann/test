// Speicher des Entwurfs der Frage an meinen Physio (Plan F2-6, 8.8;
// Ergänzung 5, UI-L5-36): ein JSON-Dokument unter `curaone.questiondraft.v1`
// (`kQuestionDraftStorageKey`, in `kAllStorageKeys`, von „Alles löschen“
// entfernt). Es hält nur den ungesendeten Text; nach dem Senden und beim
// Löschen wird es entfernt.
//
// Das Lesen wirft nie: Unlesbares, ein falscher Typ oder ein leerer Text gelten
// als „kein Entwurf“ (Unbrauchbares wird entfernt). Der Text steht nie in Logs
// (Datenschutz).
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;

import 'data_eraser.dart';
import 'key_value_store.dart';
import 'state_store.dart';

abstract class QuestionDraftStore implements DataEraser {
  /// Der gespeicherte Entwurf; `null`, wenn keiner da oder er unbrauchbar ist
  /// (wirft nie).
  Future<String?> load();

  /// Ersetzt den Entwurf; ein leerer Text entfernt ihn.
  Future<void> save(String text);

  Future<void> clear();
}

class StoreQuestionDraftStore implements QuestionDraftStore {
  StoreQuestionDraftStore(this._store);

  final KeyValueStore _store;

  @override
  Future<String?> load() async {
    final String? raw;
    try {
      raw = await _store.read(kQuestionDraftStorageKey);
    } on Object catch (e) {
      debugPrint('Fragen-Entwurf nicht lesbar: ${e.runtimeType}');
      return null;
    }
    if (raw == null) return null;
    try {
      final Object? doc = jsonDecode(raw);
      if (doc is Map<String, Object?>) {
        final Object? text = doc['text'];
        if (text is String && text.trim().isNotEmpty) return text;
      }
    } on Object catch (e) {
      debugPrint('Fragen-Entwurf verworfen: ${e.runtimeType}');
    }
    try {
      await _store.remove(kQuestionDraftStorageKey);
    } on Object catch (e) {
      debugPrint('Fragen-Entwurf nicht entfernt: ${e.runtimeType}');
    }
    return null;
  }

  @override
  Future<void> save(String text) {
    if (text.trim().isEmpty) return clear();
    return _store.write(
      kQuestionDraftStorageKey,
      jsonEncode(<String, Object?>{'v': 1, 'text': text}),
    );
  }

  @override
  Future<void> clear() => _store.remove(kQuestionDraftStorageKey);

  @override
  Future<void> eraseAll() => clear();
}

/// Ohne Plattformspeicher (Prüfumgebung, Tests, Standard ohne Verdrahtung).
class MemoryQuestionDraftStore implements QuestionDraftStore {
  MemoryQuestionDraftStore([this.text]);

  String? text;

  @override
  Future<String?> load() async => text;

  @override
  Future<void> save(String value) async =>
      text = value.trim().isEmpty ? null : value;

  @override
  Future<void> clear() async => text = null;

  @override
  Future<void> eraseAll() => clear();
}
