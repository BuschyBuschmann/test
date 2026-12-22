// Einstieg der Physio-Prüfumgebung (F2-7e). NUR mit
// `-t lib/main_physio_preview.dart` bauen; `main_physio.dart` und `main.dart`
// importieren nichts aus `lib/dev/` (Regel 24). Der Einstieg zeigt dieselbe
// `PhysioEntryApp` wie das Produkt, aber über dem Fake-Backend aus
// `lib/dev/physio_fake_backend.dart` (alle Daten erfunden, keine Zugangsdaten
// außer dem Demo-Passwort des Fakes).
//
// Warum ein eigener Einstieg und nicht `main_preview.dart`: Die Physio-App hat
// eine eigene `MaterialApp` und einen eigenen Scope, die Szenarien liegen in
// einer eigenen Registry (`scenarios_physio.dart`), und die Patienten-Vorschau
// (Szenarien, `scenarios.json`, Tests) bleibt unverändert.
//
// URL-Parameter wie `main_preview.dart`:
//   scenario  Kennung aus `scenarios_physio.dart` (ohne: Liste). Für die
//             Browser-Skripte, die selbst bedienen, startet `ph-login-empty`
//             ohne Skript auf der Anmeldung des Fake-Backends.
//   scale     Textskalierung (linear), z. B. 2.0
//   hc=1      Hoher Kontrast
//   rm=1      Bewegung reduzieren
//   theme     system (Standard), light, dark
//   a11y=1    Semantik-Baum aktivieren (ARIA im Web)
//   dumpText=1 JSON-Liste aller Texte nach dem Einschwingen ausgeben
//
// Konsole (Playwright liest sie): `CURA_ENV {json}` direkt nach dem Start,
// `CURA_READY {"settled":bool,...}` sobald das Skript des Szenarios abgelaufen
// ist und keine Animation mehr läuft, `CURA_ERROR` bei einem Fehler im Skript,
// `CURA_DUMP {json}` bei `dumpText=1`.
import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';

import 'dev/physio_preview.dart';
import 'dev/preview_app.dart' show PreviewConfig;
import 'dev/scenarios_physio.dart';
import 'dev/text_probe.dart';
import 'theme/cura_motion.dart';
import 'theme/font_licenses.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  final PreviewConfig config = PreviewConfig.fromQuery(
    Uri.base.queryParameters,
  );
  if (config.semantics) SemanticsBinding.instance.ensureSemantics();
  final PhysioPreviewStatus status = PhysioPreviewStatus();
  final PhysioScenario? scenario = physioScenarioById(config.scenarioId ?? '');
  runApp(
    scenario == null
        ? PhysioScenarioIndex(
            ids: <String>[
              for (final PhysioScenario s in kPhysioScenarios) s.id,
            ],
          )
        : PhysioPreviewApp(config: config, scenario: scenario, status: status),
  );
  _announce('CURA_ENV', jsonEncode(_environment(config, scenario)));
  if (scenario == null) {
    status.finish();
  }
  unawaited(_afterSettle(config, scenario, status));
}

// Die Konsole ist der Kanal zu Playwright.
// ignore: avoid_print
void _announce(String marker, String payload) => print('$marker $payload');

ui.FlutterView get _view =>
    WidgetsBinding.instance.platformDispatcher.views.first;

Map<String, Object?> _environment(
  PreviewConfig config,
  PhysioScenario? scenario,
) {
  final ui.PlatformDispatcher d = WidgetsBinding.instance.platformDispatcher;
  final ui.AccessibilityFeatures f = d.accessibilityFeatures;
  return <String, Object?>{
    'scenario': config.scenarioId,
    'loops': scenario?.loops ?? false,
    'physio': true,
    'override': <String, Object?>{
      'scale': config.textScale,
      'hc': config.highContrast,
      'rm': config.reduceMotion,
      'theme': config.theme.name,
    },
    'system': <String, Object?>{
      'highContrast': f.highContrast,
      'disableAnimations': f.disableAnimations,
      'reduceMotion': f.reduceMotion,
      'textScaleFactor': d.textScaleFactor,
    },
  };
}

/// Einschwingen: erst muss das Skript des Szenarios abgelaufen sein, dann
/// keine Animation mehr laufen (drei Abfragen in Folge). Szenarien mit
/// Dauer-Animation (`loops`) warten höchstens 2 s darauf.
const Duration _maxScript = Duration(seconds: 40);
const Duration _maxSettleLoops = Duration(seconds: 2);
const Duration _maxSettleRest = Duration(seconds: 10);
const int _idlePolls = 3;

Future<void> _afterSettle(
  PreviewConfig config,
  PhysioScenario? scenario,
  PhysioPreviewStatus status,
) async {
  await WidgetsBinding.instance.endOfFrame;
  final Stopwatch script = Stopwatch()..start();
  while (!status.done && script.elapsed < _maxScript) {
    await Future<void>.delayed(CuraMotion.fastDuration);
  }
  if (status.error != null) _announce('CURA_ERROR', status.error!);
  int idle = 0;
  final Stopwatch watch = Stopwatch()..start();
  final Duration limit = (scenario?.loops ?? false)
      ? _maxSettleLoops
      : _maxSettleRest;
  while (watch.elapsed < limit && idle < _idlePolls) {
    await Future<void>.delayed(CuraMotion.fastDuration);
    final SchedulerBinding b = SchedulerBinding.instance;
    idle = (b.transientCallbackCount == 0 && !b.hasScheduledFrame)
        ? idle + 1
        : 0;
  }
  try {
    if (config.dumpText) _dump(config);
  } catch (e, st) {
    _announce('CURA_ERROR', '$e $st');
  }
  _announce(
    'CURA_READY',
    jsonEncode(<String, Object?>{
      'settled': idle >= _idlePolls,
      'scriptDone': status.done,
      'scriptMs': script.elapsedMilliseconds,
      'waitedMs': watch.elapsedMilliseconds,
      'transientCallbacks': SchedulerBinding.instance.transientCallbackCount,
      'frameScheduled': SchedulerBinding.instance.hasScheduledFrame,
    }),
  );
}

void _dump(PreviewConfig config) {
  final ui.FlutterView view = _view;
  final Size size = view.physicalSize / view.devicePixelRatio;
  final TextProbe probe = probeTexts(view: size);
  _announce(
    'CURA_DUMP',
    jsonEncode(<String, Object?>{
      'scenario': config.scenarioId,
      'view': <String, Object?>{
        'w': size.width,
        'h': size.height,
        'dpr': view.devicePixelRatio,
      },
      'texts': <Map<String, Object?>>[
        for (final ProbedText t in probe.texts) t.toJson(),
      ],
    }),
  );
}
