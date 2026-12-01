// Typen der Szenario-Registry (V3-2: aus `scenarios.dart` herausgelöst, ohne
// inhaltliche Änderung). `scenarios.dart` exportiert diese Datei, die Importe
// der Prüfumgebung (`preview_app`, Matrix, Tests) bleiben unverändert.
import 'package:flutter/material.dart';

import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../theme/tokens.dart' show BlurTokens;
import '../ui/components/probe_keys.dart';
import 'preview_script.dart' show kPreviewScrollEnd;

/// Marker für die Prüfungen. Namen mit Präfix `overlay:` zählen als Overlay
/// (schwebt über dem Inhalt), `probe:` als Messpunkt für die Pipette.
abstract final class PreviewKeys {
  static const ValueKey<String> nav = ProbeKeys.nav;
  static const ValueKey<String> mannyButton = ProbeKeys.mannyButton;
  static const ValueKey<String> primaryRow = ProbeKeys.primaryRow;
  static const ValueKey<String> bubble = ProbeKeys.bubble;
  static const ValueKey<String> hint = ProbeKeys.hint;
  static const ValueKey<String> keyboard = ProbeKeys.keyboard;
  static const ValueKey<String> chatFooter = ProbeKeys.chatFooter;
  static const ValueKey<String> header = ProbeKeys.header;
  static const ValueKey<String> scroll = ProbeKeys.scroll;
  static const ValueKey<String> primary = ProbeKeys.primary;
  static const ValueKey<String> probeBackground = ProbeKeys.probeBackground;
  static const ValueKey<String> probePrimary = ProbeKeys.probePrimary;
  static const ValueKey<String> probeTitle = ProbeKeys.probeTitle;
}

/// Umgebung, die `main_preview` bzw. die Matrix dem Szenario mitgibt.
class ScenarioEnv {
  const ScenarioEnv({required this.now});

  /// Ortszeit der Fake-Uhr (URL-Parameter `now`).
  final DateTime now;

  /// Standard-Fixture (Plan 6.4): Mittwoch, 2026-10-07, 12:00.
  static final DateTime defaultNow = DateTime(2026, 10, 7, 12);
}

typedef ScenarioBuilder = Widget Function(
  BuildContext context,
  ScenarioEnv env,
);

/// Wie sich der Pfad-Tab eines App-Szenarios lädt (`path-loading`,
/// `path-error`); sonst sofort bereit.
enum PathSeedMode { ready, loading, error }

/// Wie sich der Tab Heute eines App-Szenarios lädt (`today-loading`,
/// `today-error`); sonst sofort bereit.
enum TodaySeedMode { ready, loading, error }

/// Wie sich „Alles löschen“ eines App-Szenarios verhält: gewöhnlich, langsam
/// (der Vorgang endet nie: `data-delete-busy`) oder mit Fehler
/// (`data-delete-error`).
enum DeleteSeedMode { normal, slow, failing }

/// Zustand einer **App-Szenarios** (Plan 12.4: `ob*`, `shell-*`): die echte
/// App (`CuraApp` mit StartGate, Routen und Speicher) startet mit diesem
/// Speicher. So laufen Matrix und Screenshots durch denselben Code wie die
/// Produktion.
class AppSeed {
  const AppSeed({
    this.state,
    this.unreadable = false,
    this.deleteFirst = false,
    this.loadError = false,
    this.focusField = false,
    this.taps = const <String>[],
    this.now,
    this.pathMode = PathSeedMode.ready,
    this.todayMode = TodaySeedMode.ready,
    this.scrollPathToEnd = false,
    this.daysAfterTaps = 0,
    this.deleteMode = DeleteSeedMode.normal,
    this.realStart = false,
  });

  /// Die App startet wie in der Produktion auf dem Ziel **Heute** (V3-3,
  /// Brief 5.1). Standard `false`: Das Skript tippt zuerst das Ziel Pfad (bis
  /// V3-8, damit die Szenarien der noch nicht umgebauten Bereiche ihre
  /// Ausgangslage behalten); Szenarien ohne Home (Onboarding, Start) sind
  /// davon nicht berührt.
  final bool realStart;

  bool get _prependsPath {
    final bool home =
        state != null &&
        state!.onboarding.completed &&
        !deleteFirst &&
        !unreadable &&
        !loadError;
    return home && !realStart;
  }

  /// Die Tipps, die das Skript tatsächlich ausführt: bei fertigem Onboarding
  /// und ohne [realStart] zuerst das Ziel Pfad (Übergang bis V3-8); das
  /// Scrollen ans Ende ([scrollPathToEnd]) folgt dann diesem Tipp.
  List<String> get scriptTaps => _prependsPath
      ? <String>[S.navPath, if (scrollPathToEnd) kPreviewScrollEnd, ...taps]
      : taps;

  /// Ob das Skript den Pfad vor allen Tipps ans Ende scrollt (sonst, bei
  /// vorangestelltem Pfad-Tipp, steht das Scrollen in [scriptTaps]).
  bool get scriptScrollPathToEnd => scrollPathToEnd && !_prependsPath;

  /// Verhalten des Löschens (Löschdialog-Szenarien).
  final DeleteSeedMode deleteMode;

  /// Ladezustand des Tabs Heute.
  final TodaySeedMode todayMode;

  /// Nach den Tipps springt die Szenario-Uhr um so viele Kalendertage weiter
  /// und die Shell prüft den Tageswechsel wie nach einem Fortsetzen der App
  /// (`today-newday-snackbar`).
  final int daysAfterTaps;

  /// Uhrzeit der Fake-Uhr dieses Szenarios; `null` = die der Umgebung
  /// (`ScenarioEnv.now`). Z. B. 19:00 Uhr für die Streak-Gefahr-Blase.
  final DateTime? now;

  /// Ladezustand des Pfad-Tabs.
  final PathSeedMode pathMode;

  /// Der Hauptscrollbereich (Marker `scroll`: Pfad bzw. Liste von Heute) wird
  /// nach dem Start bis ans Ende gescrollt (unterste Unit bzw. letzter Eintrag
  /// über die Button-Gruppe geschoben).
  final bool scrollPathToEnd;

  /// Gespeicherter Zustand; `null` = Erststart (nichts gespeichert).
  final AppState? state;

  /// Der Speicher liefert unlesbaren Inhalt (N-12): Neustart mit Hinweis.
  final bool unreadable;

  /// Nach dem Laden läuft „Alles löschen“ (echter Löschweg): Onboarding
  /// Schritt 1 mit dem Hinweis „Alle Daten sind gelöscht.“.
  final bool deleteFirst;

  /// Der Speicher wirft beim Lesen einen Plattformfehler: StartGate-Fehler.
  final bool loadError;

  /// Nach den Tipps wird das erste Textfeld fokussiert (Tastatur-Szenarien):
  /// das Feld hat den Fokus und ist, wie in der echten App, in den Blick
  /// gescrollt.
  final bool focusField;

  /// Screenreader-Labels von Bausteinen, die nach dem Start „getippt“ werden;
  /// [kPreviewScrollEnd] scrollt an dieser Stelle den sichtbaren Hauptbereich
  /// ans Ende.
  final List<String> taps;
}

typedef AppSeedBuilder = AppSeed Function(ScenarioEnv env);

class Scenario {
  const Scenario({
    required this.id,
    this.builder,
    this.app,
    this.maxBackdrops = BlurTokens.maxPerScreen,
    this.expectsPrimary = false,
    this.expectsNav = false,
    this.expectsMannyButton = false,
    this.expectsHeader = false,
    this.expectsChatFooter = false,
    this.tablet = false,
    this.keyboard = false,
    this.loops = false,
    this.fixedTextScale,
  }) : assert(
         (builder == null) != (app == null),
         'Genau eines von builder und app',
       );

  /// Kennung für URL (`?scenario=`), Tests und Screenshot-Dateien.
  final String id;

  /// Baustein-Szenario: ein Widget im Gerüst der Prüfumgebung.
  final ScenarioBuilder? builder;

  /// App-Szenario: die echte App mit diesem Speicher (siehe [AppSeed]).
  final AppSeedBuilder? app;

  /// Obergrenze `BackdropFilter` (Pfad/Heute 2, Chat/Nachrichten 0, UI-6).
  final int maxBackdrops;

  /// Das Szenario enthält den Primärbutton ([PreviewKeys.primary]); die
  /// Matrix prüft ihn dann auf Sichtbarkeit und Treffbarkeit.
  final bool expectsPrimary;

  /// Das Szenario enthält eine dauerhaft laufende Animation (Fortschrittskreis):
  /// kein `pumpAndSettle`, und bei „Bewegung reduzieren“ sind genau diese
  /// Fortschrittsanzeigen als laufende Animation erlaubt.
  final bool loops;

  /// Das Szenario enthält Nav, Manny-Knopf, Kopf bzw. Chat-Fuß mit dem
  /// jeweiligen Marker (`overlay:nav`, `overlay:manny-button`, `header`,
  /// `overlay:chat-footer`). Fehlt der Marker, ist das ein harter Befund der
  /// Matrix; ohne Flag würde die jeweilige Prüfung still entfallen.
  final bool expectsNav;
  final bool expectsMannyButton;
  final bool expectsHeader;
  final bool expectsChatFooter;

  /// Fester Wert der Textskalierung (1,5 für `chat-manny-scale15` und
  /// `messages-scale15`, Fuß-Regel ab 1,5): überstimmt `scale` aus der URL.
  /// Die Matrix prüft solche Szenarien nur mit diesem Wert.
  final double? fixedTextScale;

  /// Zusätzlich bei 768 × 1024 prüfen (ContentFrame, Plan 12.2).
  final bool tablet;

  /// Tastatur-Szenario (Plan 12.4, B-10): die Prüfumgebung blendet eine
  /// Tastatur von 300 dp ein (`viewInsets.bottom` plus Platzhalterfläche mit
  /// dem Marker `overlay:keyboard`) und das Szenario fokussiert sein Textfeld.
  /// Die Matrix prüft es bei **allen** Viewports und Skalierungen ohne
  /// Ausnahme: das fokussierte Feld muss sichtbar, der Inhalt erreichbar sein.
  final bool keyboard;
}

// ---------------------------------------------------------------------------
// Gerüst
// ---------------------------------------------------------------------------
