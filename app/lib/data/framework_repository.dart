// Framework laden (Plan 8.2): vom Backend, mit Zwischenspeicher als Rückfall.
//
// - Erfolg: Zwischenspeicher aktualisieren, Ergebnis „aktuell“.
// - Fehler oder offline: Zwischenspeicher mit „nicht aktuell“ ([stale]); ohne
//   Zwischenspeicher [FrameworkLoadException] (Fehlerzustand mit „Nochmal
//   versuchen“).
// - Bindung gelöst (`access_deleted`, Konto weg): [BindingLostException]
//   durchreichen; die aufrufende Stelle löscht die lokalen Daten.
import 'dart:async';

import '../backend/backend_errors.dart';
import '../backend/patient_backend.dart';
import '../logic/backend_failure.dart';
import '../logic/clock.dart';
import '../logic/framework.dart';
import 'framework_cache.dart';

class FrameworkLoad {
  const FrameworkLoad({
    required this.framework,
    required this.loadedAt,
    required this.stale,
  });

  final Framework framework;

  /// Zeitpunkt des Ladens vom Server (UTC); bei [stale] der des Zwischenspeichers.
  final DateTime loadedAt;

  /// `true`: Zwischenspeicher, Hinweis „nicht aktuell“.
  final bool stale;
}

class FrameworkLoadException implements Exception {
  const FrameworkLoadException(this.cause);

  final BackendFailure cause;

  @override
  String toString() => 'FrameworkLoadException($cause)';
}

abstract class FrameworkRepository {
  /// [expectedPatientId]: Konto der App; ein Zwischenspeicher eines anderen
  /// Patienten wird verworfen.
  ///
  /// [mayWriteCache]: wird unmittelbar vor dem Schreiben des Zwischen-
  /// speichers gefragt; `false` (Bindung gelöst, „Alles löschen“, Neubindung
  /// seit Beginn des Ladens): nichts schreiben, das Ergebnis gilt nicht mehr
  /// (Plan 8.10, Review F2-4a1-R MAJOR-2).
  Future<FrameworkLoad> load({
    String? expectedPatientId,
    bool Function()? mayWriteCache,
  });

  /// Wartet auf begonnene Schreibvorgänge des Zwischenspeichers (vor dem
  /// lokalen Aufräumen).
  Future<void> settleCacheWrites();
}

class BackendFrameworkRepository implements FrameworkRepository {
  BackendFrameworkRepository({
    required this.backend,
    required this.cache,
    required this.clock,
  });

  final PatientBackend backend;
  final FrameworkCache cache;
  final Clock clock;

  int _pendingWrites = 0;
  Completer<void>? _writesDone;

  @override
  Future<void> settleCacheWrites() {
    if (_pendingWrites == 0) return Future<void>.value();
    return (_writesDone ??= Completer<void>()).future;
  }

  @override
  Future<FrameworkLoad> load({
    String? expectedPatientId,
    bool Function()? mayWriteCache,
  }) async {
    try {
      final Framework framework = await withSessionRefresh<Framework>(
        backend,
        backend.fetchFramework,
      );
      if (framework.patient.status == PatientStatus.accessDeleted) {
        throw const BindingLostException(
          'access_deleted',
          BindingLostCause.accessEnded,
        );
      }
      final DateTime now = clock().toUtc();
      // Prüfen und Schreiben ohne Pause dazwischen: wer danach aufräumt,
      // wartet über [settleCacheWrites] auf diesen Schreibvorgang.
      if (mayWriteCache?.call() ?? true) {
        _pendingWrites++;
        try {
          await cache.write(framework, now);
        } finally {
          if (--_pendingWrites == 0) {
            _writesDone?.complete();
            _writesDone = null;
          }
        }
      }
      return FrameworkLoad(framework: framework, loadedAt: now, stale: false);
    } on BackendFailure catch (failure) {
      final CachedFramework? cached = await cache.read();
      if (cached != null &&
          (expectedPatientId == null ||
              cached.framework.patient.id == expectedPatientId)) {
        return FrameworkLoad(
          framework: cached.framework,
          loadedAt: cached.savedAt,
          stale: true,
        );
      }
      throw FrameworkLoadException(failure);
    }
  }
}
