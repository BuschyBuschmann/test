// Typen der Szenario-Registry (V3-2: aus `scenarios.dart` herausgelöst, ohne
// inhaltliche Änderung). `scenarios.dart` exportiert diese Datei, die Importe
// der Prüfumgebung (`preview_app`, Matrix, Tests) bleiben unverändert.
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/framework.dart' show Framework, PatientQuestion;
import '../logic/session_machine.dart' show SessionState;
import '../ui/components/probe_keys.dart';
import 'preview_script.dart' show kPreviewScrollEnd;

/// Marker für die Prüfungen. Namen mit Präfix `overlay:` zählen als Overlay
/// (schwebt über dem Inhalt), `probe:` als Messpunkt für die Pipette.
abstract final class PreviewKeys {
  static const ValueKey<String> nav = ProbeKeys.nav;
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
    this.todayBubble = false,
    this.daysAfterTaps = 0,
    this.deleteMode = DeleteSeedMode.normal,
    this.bound,
  });

  /// Szenario auf dem Ziel **Pfad**: Die App startet wie in der Produktion auf
  /// Heute (Brief v3 5.1); das Skript tippt zuerst das Ziel Pfad der Leiste
  /// (der echte Weg) und danach [taps]; soll der Pfad ans Ende scrollen, steht
  /// [kPreviewScrollEnd] in [taps].
  factory AppSeed.viaPath({
    AppState? state,
    List<String> taps = const <String>[],
    DateTime? now,
    PathSeedMode pathMode = PathSeedMode.ready,
    bool focusField = false,
  }) => AppSeed(
    state: state,
    taps: <String>[S.navPath, ...taps],
    now: now,
    pathMode: pathMode,
    focusField: focusField,
  );

  /// Backend-Modus: gebundener Patient mit Plan (`sk-*`); `null` = Demo.
  final BoundSeed? bound;

  /// Derselbe Start mit anderem Backend-Zustand (L8: Übungsbilder).
  AppSeed withBound(BoundSeed seed) => AppSeed(
    state: state,
    unreadable: unreadable,
    deleteFirst: deleteFirst,
    loadError: loadError,
    focusField: focusField,
    taps: taps,
    now: now,
    pathMode: pathMode,
    todayMode: todayMode,
    todayBubble: todayBubble,
    daysAfterTaps: daysAfterTaps,
    deleteMode: deleteMode,
    bound: seed,
  );

  /// Verhalten des Löschens (Löschdialog-Szenarien).
  final DeleteSeedMode deleteMode;

  /// Ladezustand des Tabs Heute.
  final TodaySeedMode todayMode;

  /// Zeigt der Tab Heute den Tagessatz (Sprechblase, E-V3-6)? Standard aus,
  /// damit nur Szenarien, die ihn zeigen sollen, ihn haben; die echte App
  /// zeigt ihn einmal am Tag.
  final bool todayBubble;

  /// Nach den Tipps springt die Szenario-Uhr um so viele Kalendertage weiter
  /// und die Shell prüft den Tageswechsel wie nach einem Fortsetzen der App
  /// (`today-newday-snackbar`).
  final int daysAfterTaps;

  /// Uhrzeit der Fake-Uhr dieses Szenarios; `null` = die der Umgebung
  /// (`ScenarioEnv.now`). Z. B. 19:00 Uhr für die Streak-Gefahr-Blase.
  final DateTime? now;

  /// Ladezustand des Pfad-Tabs.
  final PathSeedMode pathMode;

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

/// Zustand der Akte (F2-4b3 B3-5): sie lädt nie bzw. scheitert, obwohl Home
/// steht (das Start-Gate zeigt Home nur mit Plan; die Prüfumgebung blendet den
/// Plan für die Akte aus). Nur Prüfumgebung (`ak-record-loading`,
/// `ak-record-error`).
enum RecordSeedMode { ready, loading, error }

/// Wie der Bildabruf der Patienten-App (`downloadExerciseImage`) ausgeht
/// (L8, F2-9d): normal, hängt (Laden), scheitert am Server (Fehler) oder ohne
/// Verbindung (offline).
enum ImageDownloadSeed { normal, loading, failed, offline }

/// Ein eigener Termin steht in der Warteschlange (`ak-appt-sending`,
/// `ak-appt-waiting`): „Wird gesendet“ (Versand hängt) bzw. „Wartet auf
/// Verbindung“ (ein Versuch scheiterte, jeder weitere hängt).
enum PendingAppointmentSeed { none, sending, waiting }

/// Der Check-up nach der Einheit bleibt in der Warteschlange stehen
/// (`cn-entry-sending`, `cn-entry-waiting`): „Wird gesendet“ (der Versand
/// hängt) bzw. „Wartet auf Verbindung“ (der erste Versuch scheitert ohne
/// Verbindung, jeder weitere hängt). Start und Ergebnisse der Session gehen
/// ganz normal durch.
enum CheckupSendSeed { normal, sending, waiting }

/// Wie der Versand der Frage an den Physio ausgeht (`fq-*`): „Wird gesendet“
/// (der Versand hängt), „Wartet auf Verbindung“ (der erste Versuch scheitert
/// ohne Verbindung, jeder weitere hängt: die erste Frage wartet, weitere
/// gelten als „Wird gesendet“) oder dauerhaft abgelehnt (der Server nimmt die
/// Frage nie an; sie bleibt gehalten bis „Alles löschen“).
enum QuestionSendSeed { normal, sending, waiting, rejected }

/// Backend-Modus eines App-Szenarios (F2-4b1-7): ein gebundener Patient mit
/// diesem Plan. Die Prüfumgebung baut die echte Sitzung über einem
/// Fake-Backend im Arbeitsspeicher (`preview_backend.dart`); die App startet
/// wie nach einem Neustart eines gebundenen Geräts (Plan laden, dann Home).
class BoundSeed {
  const BoundSeed({
    required this.framework,
    this.stale = false,
    this.rejectFirstSend = false,
    this.holdRetry = false,
    this.record = RecordSeedMode.ready,
    this.pendingAppointment = PendingAppointmentSeed.none,
    this.writeGateClosed = false,
    this.storedSession,
    this.checkupSend = CheckupSendSeed.normal,
    this.dailySend = CheckupSendSeed.normal,
    this.questionSend = QuestionSendSeed.normal,
    this.serverQuestions = const <PatientQuestion>[],
    this.imageFiles = const <String, Uint8List>{},
    this.imageDownload = ImageDownloadSeed.normal,
  });

  /// Der Plan des Patienten (Server und, bei [stale], Zwischenspeicher).
  final Framework framework;

  /// Der Server ist nicht erreichbar: der Plan stammt aus dem
  /// Zwischenspeicher („Nicht aktuell“, A8).
  final bool stale;

  /// Der Server lehnt das erste Senden ab (`sh-sync-notice`): der Eintrag
  /// bleibt zurück und „Eintrag nicht gesendet“ erscheint (A10).
  final bool rejectFirstSend;

  /// Alle Sendeversuche nach dem abgelehnten hängen (`sh-sync-busy`): bei
  /// „Nochmal senden“ steht der Ring dauerhaft („Wird gesendet“).
  final bool holdRetry;

  /// Laden bzw. Fehler der Akte ([RecordSeedMode]); sonst steht sie bereit.
  final RecordSeedMode record;

  /// Ein eigener Termin in der Warteschlange (nach dem Start eingereiht).
  final PendingAppointmentSeed pendingAppointment;

  /// Das Schreibtor der Sitzung ist zu (`canWrite` false, wie bei „Alles
  /// löschen“ oder Neubindung): „Termin hinzufügen“ und Bearbeiten sind
  /// deaktiviert.
  final bool writeGateClosed;

  /// Gespeicherte Session beim Start (F2-5b3): wie nach einem Neustart der App
  /// mitten im Training; die Sitzung stellt sie pausiert wieder her, Heute
  /// zeigt „Training fortsetzen“ (`se-today-resume`).
  final SessionState? storedSession;

  /// Wie der Versand des Check-ups nach der Einheit ausgeht.
  final CheckupSendSeed checkupSend;

  /// Wie der Versand des Tages-Check-ups ausgeht (`dc-*`): nur dieser Eintrag
  /// bleibt stehen, alles andere geht normal durch.
  final CheckupSendSeed dailySend;

  /// Wie der Versand einer Frage an den Physio ausgeht (`fq-*`).
  final QuestionSendSeed questionSend;

  /// Fragen, die der Server schon kennt (`patient_questions` des Patienten).
  /// Bei [stale] liegen sie dagegen im Zwischenspeicher: dann stehen sie
  /// in `framework.questions`.
  final List<PatientQuestion> serverQuestions;

  /// Dateien des privaten Bildspeichers nach Pfad (L8): die Übungsbilder, die
  /// das Fake-Backend der Patienten-App ausliefert.
  final Map<String, Uint8List> imageFiles;

  /// Wie der Bildabruf ausgeht ([ImageDownloadSeed]).
  final ImageDownloadSeed imageDownload;

  /// Dieselbe Ausgangslage mit anderem Plan und anderen Bildern (L8).
  BoundSeed withImages({
    required Framework framework,
    required Map<String, Uint8List> files,
    ImageDownloadSeed download = ImageDownloadSeed.normal,
  }) => BoundSeed(
    framework: framework,
    stale: stale,
    rejectFirstSend: rejectFirstSend,
    holdRetry: holdRetry,
    record: record,
    pendingAppointment: pendingAppointment,
    writeGateClosed: writeGateClosed,
    storedSession: storedSession,
    checkupSend: checkupSend,
    dailySend: dailySend,
    questionSend: questionSend,
    serverQuestions: serverQuestions,
    imageFiles: files,
    imageDownload: download,
  );
}

typedef AppSeedBuilder = AppSeed Function(ScenarioEnv env);

class Scenario {
  const Scenario({
    required this.id,
    this.builder,
    this.app,
    this.expectsPrimary = false,
    this.primaryBarBelowScale,
    this.expectsNav = false,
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

  /// Das Szenario enthält den Primärbutton ([PreviewKeys.primary]); die
  /// Matrix prüft ihn dann auf Sichtbarkeit und Treffbarkeit.
  final bool expectsPrimary;

  /// Heute A (Brief 9): Der Primärbutton steht nur **unter** dieser Textskalierung
  /// fest in der Startleiste und trägt dort den Marker; ab dieser Skalierung
  /// liegt er im Scrollinhalt ohne Marker (die Erreichbarkeitsprüfung der Matrix
  /// deckt ihn dann ab). `null`: der Marker steht bei jeder Skalierung.
  final double? primaryBarBelowScale;

  /// Das Szenario enthält eine dauerhaft laufende Animation (Fortschrittskreis):
  /// kein `pumpAndSettle`, und bei „Bewegung reduzieren“ sind genau diese
  /// Fortschrittsanzeigen als laufende Animation erlaubt.
  final bool loops;

  /// Das Szenario enthält Nav, Kopf bzw. Chat-Fuß mit dem jeweiligen Marker
  /// (`overlay:nav`, `header`, `overlay:chat-footer`). Fehlt der Marker, ist das ein harter Befund der
  /// Matrix; ohne Flag würde die jeweilige Prüfung still entfallen.
  final bool expectsNav;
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
