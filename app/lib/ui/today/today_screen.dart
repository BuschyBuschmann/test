// `TodayScreen` (Design-Brief v3 7.1a, 7.2, 7.3, 8, 9; Plan Redesign v3, V3-7):
// der Tab „Heute“ in zwei Ansichten über **eine** Quelle (`TodayData`): die
// Anzeigetafel (A, Standard) und der Kartenstapel (D). Die Einstellung
// `todayView` (Profil → Darstellung) wählt; ein Wechsel wirkt sofort.
//
// RF-B3 a (volles Layout, Fehlendes fehlt sichtbar): Es gibt noch kein Abhaken
// der Übungen, keinen Check-up-Einstieg, keine Session und keinen Plan vom
// Physio. Darum zeigen die Zeilen kein Kästchen, es gibt keinen Check-up, und der
// Knopf heißt bis L3 „Training eintragen“ (Variante „Start“); er öffnet das
// Bestätigungs-Sheet (`TrainingModeSheet`). Tauschen und Entfernen stehen im
// Übungsdetail (Tipp auf eine Zeile bzw. die Übungskarte).
//
// - Heute A: `TodayBoard` (Titel „Heute“ ohne Namen, Untertitel mit Datum,
//   Woche und Name der Einheit, Freeze-Chip, Zellen Streak, Wochenziel „N von
//   4“, Return to Sport; Manny ragt über die Unterkante), darunter Übungen
//   (Zeitwahl `Segmented`, `ExerciseRow`s) und Termine. Der Startknopf steht
//   fest über der Leiste; ab 130 % Schrift als letztes Element im Inhalt.
// - Heute D: Titel, Datum, Chips Streak und Freeze, Zeile „Wochenziel · N von
//   4 Trainings“, `ExerciseCard` mit der gewählten Übung, „Vorige“/„Nächste“
//   (Wischen ist nie der einzige Weg), Zeitwahl, „Alle Übungen“, Termine.
// - „Training eintragen“ öffnet „Wie willst du trainieren?“; es merkt sich beim
//   Öffnen den Tag (`openedDay`). „Eintragen“ trägt für diesen Tag ein (auch
//   über Mitternacht, N-11), schließt das Sheet und zeigt „Eingetragen“ mit
//   „Rückgängig“ (8 s). „Entfernen“ zeigt „Entfernt“ mit „Rückgängig“. Nach
//   jeder Aktion, die einen Tageswechsel ausgelöst hat, übernimmt
//   `HomeShellState.dayChanged` die Folgen.
// - Laden und Fehler (Brief 8): statische Platzhalter bzw. `PathErrorView`.
//
// Die Logik (Tagesprogramm, Eintragen, Rückgängig, Tageswechsel) kommt
// unverändert aus `lib/logic/` und dem `AppController`.
//
// Backend-Modus (F2-4b2 B2-4, `TodayData.bound`): dieselben Ansichten, aber aus
// dem Plan (`resolveTodayData`). Die Zeilen tragen ein Abhakfeld (`DayBox`,
// `BackendSession.checkItem/uncheckItem` am angezeigten Tag), über der Liste
// steht „N von M“, die Karte von Heute D zählt die abgehakten Übungen. Ohne
// Funktion fehlen „Training eintragen“, „Eigene Übung“, Beispieltermine und
// der Beispielfakt. „Fertig für heute“ (B2-5, Erratum §6): Primärknopf in der
// festen Leiste (Heute D: am Listenende), wenn alle Übungen abgehakt sind;
// Sekundärknopf am Listenende, wenn mindestens eine, aber nicht alle
// abgehakt sind. Beide rufen `BackendSession.finishToday` und öffnen dieselbe
// Zusammenfassung (`AbschlussScreen`); danach steht „Heute erledigt“, ein
// entfernter Haken öffnet den Tag wieder (N2). Tipp auf eine Zeile bzw. die
// Karte öffnet das Übungsdetail aus dem Plan (`PlanExerciseDetailSheet`, B2-6):
// Tauschen über `BackendSession.swapItem`, Entfernen über `removeItem` mit
// „Entfernt“ und „Rückgängig“ (`undoRemoveItem`); beides nur für offene
// Übungen, Haken und Streak bleiben. Der Hinweis „Nicht aktuell“ (A8) steht oben, die Karte „Eintrag nicht
// gesendet“ (A10) hinter der Liste (vor „Termine“); Plan ohne Phasen (A5)
// zeigt `PlanPendingCard`, Plan ohne Heute-Inhalt „Heute noch nichts
// geplant.“, alle offenen Übungen entfernt „Du hast alle Übungen für heute
// entfernt.“ (Rückgängig bleibt erreichbar).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/semantics.dart';

import '../../l10n/strings_de.dart';
import '../../logic/app_state.dart';
import '../../logic/clock.dart';
import '../../logic/daily_checkup_draft.dart'
    show DailyCheckupDay, DailyCheckupStage;
import '../../logic/date_format.dart';
import '../../logic/day_program.dart';
import '../../logic/framework.dart' as fw;
import '../../logic/display_settings.dart' as settings show TodayView;
import '../../logic/placeholder_pools.dart';
import '../../logic/plural.dart';
import '../../logic/record_view.dart' show AppointmentEntry;
import '../../logic/session_checkup_draft.dart';
import '../../logic/session_machine.dart' show SessionPhase, SessionState;
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/display_scope.dart';
import '../../state/session_scope.dart';
import '../../state/transient_ui.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../theme/tokens.dart';
import '../components/bottom_nav.dart';
import '../components/cura_buttons.dart';
import '../components/cura_snackbar.dart';
import '../components/fade_in.dart';
import '../exercise_images/patient_exercise_images.dart';
import '../components/info_chip.dart';
import '../components/manny.dart' show MannyPose;
import '../components/manny_bubble.dart';
import '../components/notice_card.dart';
import '../components/page_header.dart';
import '../components/plan_pending_card.dart';
import '../components/plan_refresh.dart';
import '../components/probe_keys.dart';
import '../components/segment_bar.dart';
import '../components/segmented.dart';
import '../components/size_reporter.dart';
import '../components/stale_notice.dart';
import '../components/sync_notice.dart';
import '../components/tab_page.dart';
import '../home/home_shell.dart';
import '../path/path_error_view.dart';
import '../routes/route_focus.dart';
import '../session/session_screen.dart';
import 'components/exercise_card.dart';
import 'components/exercise_detail_sheet.dart';
import 'components/exercise_row.dart';
import 'components/prev_next_row.dart';
import 'components/time_fields.dart';
import 'components/today_board.dart';
import 'components/today_sections.dart';
import 'custom_exercise_dialog.dart';
import '../checkup/checkup_entry_card.dart';
import '../checkup/checkup_sheet.dart';
import '../checkup/daily_checkup_sheet.dart';
import '../session/finish_screen.dart';
import 'primary_action_row.dart';
import 'today_appointments.dart';
import 'today_data.dart';
import 'today_loading_view.dart';
import 'today_resolve.dart';
import 'today_source.dart';
import 'training_mode_sheet.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.load, required this.onRetry});

  /// Ladezustand (verwaltet die `HomeShell`).
  final TodayLoadState load;
  final VoidCallback onRetry;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  final FocusNode _startFocus = FocusNode(debugLabel: 'Training eintragen');
  final FocusNode _checkupFocus = FocusNode(debugLabel: 'Check-up');
  final CheckupDraftBox _checkupBox = CheckupDraftBox();
  final FocusNode _dailyFocus = FocusNode(debugLabel: 'Tages-Check-up');
  final DailyCheckupBox _dailyBox = DailyCheckupBox();
  final FocusNode _customFocus = FocusNode(debugLabel: 'Eigene Übung');
  final FocusNode _finishFocus = FocusNode(debugLabel: 'Fertig für heute');
  final FocusNode _emptyFocus = FocusNode(debugLabel: 'Alles entfernt');

  /// Fokusknoten der Übungszeilen (Fokus nach „Entfernen“ und nach dem Sheet).
  final Map<String, FocusNode> _rowFocus = <String, FocusNode>{};

  /// Vom Nutzer gewählte Übung der Karte (Heute D), 0-basiert; `null`, solange
  /// er weder „Vorige“/„Nächste“ noch eine Zeile benutzt hat. Dann zeigt die
  /// Karte im Backend-Modus die erste noch offene Übung (UI-V3-26/-27).
  int? _cardPick;

  /// Tag und Ansicht, für die [_cardPick] gilt; ein Wechsel setzt die Wahl
  /// zurück (neuer Tag: die Karte startet wieder bei der ersten offenen Übung).
  LocalDay? _pickDay;
  bool? _pickCards;

  /// Gemessene Höhe der festen Leiste mit dem Startknopf (Heute A).
  double _barHeight = 0;

  FocusNode _rowNode(String id) =>
      _rowFocus.putIfAbsent(id, () => FocusNode(debugLabel: 'Übung $id'));

  /// Fokusknoten der Abhakfelder (der Fokus bleibt nach dem Haken am Feld).
  final Map<String, FocusNode> _checkFocus = <String, FocusNode>{};

  FocusNode _checkNode(String id) =>
      _checkFocus.putIfAbsent(id, () => FocusNode(debugLabel: 'Abhaken $id'));

  /// Zahl nicht gesendeter Einträge, bei der der Nutzer die Karte (A10) mit
  /// dem X ausgeblendet hat; nur im Arbeitsspeicher (N5). Sie kehrt zurück,
  /// sobald mehr Einträge warten.
  int? _syncDismissedAt;

  AppController? _controllerRef;
  bool _bubbleScheduled = false;

  @override
  void initState() {
    super.initState();
    _controllerRef = context
        .getInheritedWidgetOfExactType<AppScope>()!
        .notifier;
    _controllerRef!.transient.addListener(_onTransient);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final BackendSession? session = SessionScope.maybeOf(context);
    if (session != null) {
      _trackSyncDismissal(session.deferredCount + session.blockedCount);
    }
  }

  /// Die Blase (Tagessatz) wurde gezeigt oder geschlossen.
  void _onTransient() {
    if (!mounted) return;
    // Nie mitten im Bauen/Layouten neu bauen lassen.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controllerRef?.transient.removeListener(_onTransient);
    _startFocus.dispose();
    _checkupFocus.dispose();
    _dailyFocus.dispose();
    _customFocus.dispose();
    _finishFocus.dispose();
    _emptyFocus.dispose();
    for (final FocusNode n in _rowFocus.values) {
      n.dispose();
    }
    for (final FocusNode n in _checkFocus.values) {
      n.dispose();
    }
    super.dispose();
  }

  AppController get _controller =>
      _controllerRef ??
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  HomeShellState get _shell => HomeShellScope.of(context);

  // -------------------------------------------------------------------------
  // Aktionen
  // -------------------------------------------------------------------------

  /// Folgen eines Tageswechsels, den eine Aktion ausgelöst hat (Plan 4.6).
  void _afterMutation(DayChangeResult change) {
    if (change.changed) unawaited(_shell.dayChanged());
  }

  void _selectTime(int minutes) =>
      _afterMutation(_controller.selectTime(minutes));

  /// Haken setzen oder zurücknehmen (Backend-Modus). Der Zustand zum
  /// Tippzeitpunkt entscheidet (ein Doppeltipp setzt nie „an“ und „aus“ aus
  /// derselben alten Sicht); der angezeigte Tag geht mit, damit ein Haken nie
  /// auf einen inzwischen gewechselten Tag wirkt.
  Future<void> _toggle(DisplayedExercise e) async {
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    final HomeShellState shell = _shell;
    final AppController c = _controller;
    final LocalDay shown = c.state.day.dayKey;
    final bool checked = c.state.day.checked.contains(e.id);
    try {
      if (checked) {
        await session.uncheckItem(e.id, forDay: shown);
      } else {
        await session.checkItem(e.id, forDay: shown);
      }
    } on Object catch (err) {
      debugPrint('Haken nicht gesetzt: $err');
    }
    if (!mounted) return;
    if (c.state.day.dayKey != shown) unawaited(shell.dayChanged());
  }

  /// „Fertig für heute“ (beide Knöpfe): Tor und Abschluss über die Sitzung,
  /// dann die Zusammenfassung ohne Rückfrage. Wirkungslos (Doppeltipp, Tor
  /// zu, anderer Tag) öffnet nichts. Die Knöpfe verschwinden mit dem
  /// Abschluss; der Fokus geht danach auf das erste Abhakfeld, und „Heute
  /// erledigt“ wird angesagt (B2-A16).
  Future<void> _finish(TodayData d) async {
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    final HomeShellState shell = _shell;
    final AppController c = _controller;
    final LocalDay shown = c.state.day.dayKey;
    final String? firstId = d.exercises.isEmpty ? null : d.exercises.first.id;
    PlanWrite result = PlanWrite.unchanged;
    try {
      result = await session.finishToday();
    } on Object catch (err) {
      debugPrint('Abschluss nicht gesetzt: $err');
    }
    if (!mounted) return;
    if (c.state.day.dayKey != shown) {
      unawaited(shell.dayChanged());
      return;
    }
    if (result != PlanWrite.applied) return;
    await _openAbschluss();
    if (!mounted) return;
    if (firstId != null) {
      final FocusNode node = _checkNode(firstId);
      if (node.context?.mounted ?? false) node.requestFocus();
    }
    SemanticsService.sendAnnouncement(
      View.of(context),
      S.trainingDone,
      Directionality.of(context),
    );
  }

  /// Abschluss-Vollbild nach „Fertig für heute“ bzw. nach dem Ende der
  /// letzten Übung. Danach Check-up gespeichert (Snackbar, Fokus auf den
  /// Eintrag) oder „Später“ (der Eintrag erscheint auf Heute).
  Future<void> _openAbschluss() async {
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    final HomeShellState shell = _shell;
    final Route<AbschlussExit> route = AbschlussScreen.route(context, session);
    shell.todayRoutes.register(route);
    final AbschlussExit? exit = await pushReturningFocus<AbschlussExit>(
      Navigator.of(context),
      route,
    );
    if (!mounted) return;
    // Neu bauen: die Feier-Blase wartet auf die Rückkehr der Seite.
    setState(() {});
    if (exit == AbschlussExit.checkupSaved) {
      shell.snackbar.show(CuraSnackbarMessage(text: S.cuSaved));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && (_checkupFocus.context?.mounted ?? false)) {
          _checkupFocus.requestFocus();
        }
      });
    }
  }

  String _blockName(CheckupBlock b, BackendSession session) =>
      session.framework?.exerciseById(b.exerciseId)?.name ??
      b.exerciseName ??
      '';

  /// „Los“ am Check-up-Eintrag: das Blatt mit dem gemerkten Entwurf.
  Future<void> _openCheckup() async {
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    final HomeShellState shell = _shell;
    final CheckupExit? exit = await Navigator.of(context).push<CheckupExit>(
      CheckupSheet.route(
        context,
        session: session,
        box: _checkupBox,
        view: session.abschluss(),
        nameOf: (CheckupBlock b) => _blockName(b, session),
      ),
    );
    if (!mounted) return;
    setState(() {});
    if (exit == CheckupExit.saved) {
      shell.snackbar.show(CuraSnackbarMessage(text: S.cuSaved));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && (_checkupFocus.context?.mounted ?? false)) {
          _checkupFocus.requestFocus();
        }
      });
    }
  }

  /// Eintrag „Wie lief dein Training?“ (Brief 7); null ohne Angebot.
  Widget? _checkupEntry(BackendSession? session) {
    final CheckupEntry? entry = session?.checkupEntry();
    if (entry == null) return null;
    return CheckupEntryCard(
      entry: entry,
      onOpen: _openCheckup,
      focusNode: _checkupFocus,
    );
  }

  // -------------------------------------------------------------------------
  // Tages-Check-up, fester Hinweis, Kürzung (F2-6c1, Ergänzung 5)
  // -------------------------------------------------------------------------

  /// „Los“ bzw. „Weiter“ an der Karte „Wie geht’s dir heute?“: das Sheet mit
  /// dem gemerkten Entwurf. Nach „Fertig“ Snackbar „Gespeichert“ und Fokus auf
  /// die Zeile „Check-up erledigt“; X und Wegziehen lassen den Entwurf stehen.
  Future<void> _openDaily() async {
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    final HomeShellState shell = _shell;
    final LocalDay openedDay =
        session.dailyCheckup?.day ?? _controller.state.day.dayKey;
    final Route<DailyCheckupExit> route = DailyCheckupSheet.route(
      context,
      session: session,
      box: _dailyBox,
      day: openedDay,
    );
    shell.todayRoutes.register(route);
    final DailyCheckupExit? exit = await Navigator.of(context)
        .push<DailyCheckupExit>(route);
    if (!mounted) return;
    setState(() {});
    if (exit == DailyCheckupExit.saved) {
      shell.snackbar.show(CuraSnackbarMessage(text: S.cuSaved));
      _focusDailyLater();
    } else {
      _focusDailyLater();
    }
  }

  void _focusDailyLater() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (_dailyFocus.context?.mounted ?? false)) {
        _dailyFocus.requestFocus();
      }
    });
  }

  /// „Heute nicht“: nur lokal, mit „Rückgängig“ (6 s). Der Fokus geht auf die
  /// nächste Stelle (Einheit-Eintrag oder erste Übung).
  Future<void> _skipDaily() async {
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    final HomeShellState shell = _shell;
    PlanWrite result = PlanWrite.unchanged;
    try {
      result = await session.dismissDailyCheckup();
    } on Object catch (err) {
      debugPrint('Check-up nicht übersprungen: ${err.runtimeType}');
    }
    if (!mounted || result != PlanWrite.applied) return;
    shell.snackbar.show(
      CuraSnackbarMessage(
        text: S.dcSkippedSnack,
        actionLabel: S.undo,
        actionSemanticsLabel: S.dcUndoSkipLabel,
        onAction: () => unawaited(_undoSkipDaily(session)),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_checkupFocus.context?.mounted ?? false) {
        _checkupFocus.requestFocus();
        return;
      }
      final List<DisplayedExercise> now = _currentExercises();
      if (now.isNotEmpty) {
        final FocusNode node = _rowNode(now.first.id);
        if (node.context?.mounted ?? false) node.requestFocus();
      }
    });
  }

  Future<void> _undoSkipDaily(BackendSession session) async {
    try {
      await session.reopenDailyCheckup();
    } on Object catch (err) {
      debugPrint('Überspringen nicht zurückgenommen: ${err.runtimeType}');
    }
    if (!mounted) return;
    setState(() {});
    _focusDailyLater();
  }

  /// Karte „Wie geht’s dir heute?“ (Tag); `null` ohne Backend-Modus, nach
  /// „Heute nicht“ und solange das Schreibtor zu ist (nichts zu tun).
  Widget? _dailyEntry(BackendSession? session) {
    final DailyCheckupDay? day = session?.dailyCheckup;
    if (session == null || day == null) return null;
    final DailyEntry entry;
    switch (day.stage) {
      case DailyCheckupStage.open:
        if (!session.canWrite) return null;
        entry = _dailyBox.isStartedFor(day.day)
            ? DailyEntry(
                DailyEntryStatus.begun,
                questionNumber: _dailyBox.questionNumber,
              )
            : const DailyEntry(DailyEntryStatus.offered);
      case DailyCheckupStage.dismissed:
        return null;
      case DailyCheckupStage.sending:
        entry = const DailyEntry(DailyEntryStatus.sending);
      case DailyCheckupStage.waiting:
        entry = const DailyEntry(DailyEntryStatus.waiting);
      case DailyCheckupStage.done:
        entry = const DailyEntry(DailyEntryStatus.sent);
    }
    return CheckupEntryCard.day(
      key: const ValueKey<String>('daily-checkup-entry'),
      day: entry,
      onOpen: _openDaily,
      onSkip: () => unawaited(_skipDaily()),
      focusNode: _dailyFocus,
    );
  }

  /// Fester Hinweis nach `warning_raised` (Ergänzung 5, 4): nicht wegklickbar,
  /// ohne Knopf, bis Tagesende; höflich angesagt, ohne Fokusraub.
  Widget? _warningNotice(BackendSession? session) {
    if (session == null || !session.showsDailyWarning) return null;
    return const FadeIn(
      key: ValueKey<String>('daily-warning'),
      child: NoticeCard(
        kind: NoticeKind.fixedHint,
        title: S.warnTitle,
        message: S.warnBody,
      ),
    );
  }

  /// „Heute etwas kürzer“ (Ergänzung 5, 6.1): neutral, ohne Knopf und X.
  Widget? _shortenedNotice(TodayData d) {
    if (!d.bound || !d.shortened) return null;
    return FadeIn(
      key: const ValueKey<String>('daily-shortened'),
      child: NoticeCard(
        kind: NoticeKind.info,
        icon: CuraIcons.chevronDown,
        title: S.shortTitle,
        message: S.shortBody(totalMinutes(d.exercises), d.unshortenedMinutes),
      ),
    );
  }

  /// Die Hinweise über den Einträgen in fester Reihenfolge: fester Hinweis,
  /// dann „Heute etwas kürzer“ (jeweils mit Abstand 12 danach).
  List<Widget> _topNotices(TodayData d, BackendSession? session) => <Widget>[
    for (final Widget? w in <Widget?>[
      _warningNotice(session),
      _shortenedNotice(d),
    ])
      if (w != null) ...<Widget>[w, const SizedBox(height: CuraSpace.s3)],
  ];

  void _swap(DisplayedExercise exercise) =>
      _afterMutation(_controller.swapExercise(exercise.id));

  void _remove(DisplayedExercise exercise) {
    final AppController c = _controller;
    final HomeShellState shell = _shell;
    final List<DisplayedExercise> before = _currentExercises();
    final int index = before.indexWhere(
      (DisplayedExercise e) => e.id == exercise.id,
    );
    final RemoveResult result = c.removeExercise(exercise.id);
    final RemovalToken? token = result.token;
    if (token != null) _focusAfterRemove(index);
    if (result.dayChanged) {
      // Der Tag hat gewechselt: kein Rückgängig für einen Eintrag, der auf
      // dem neuen Tag wirkte (Ergänzung 1, 3.4: das Fenster endet).
      unawaited(shell.dayChanged());
      c.transient.endUndoWindow();
      return;
    }
    if (token == null) return;
    _showUndo(
      text: S.removedSnackbar,
      actionSemantics: S.undoRemovedLabel,
      owns: (UndoEntry? e) => e is RemovalUndo && identical(e.token, token),
      onUndo: () {
        final UndoResult r = c.undoRemove(token);
        if (r.dayChanged) unawaited(shell.dayChanged());
      },
    );
  }

  List<DisplayedExercise> _currentExercises() {
    if (SessionScope.read(context) != null) {
      // Backend-Modus: dieselbe Liste wie die Anzeige (`planItemsForDay`).
      return resolveTodayData(context).exercises;
    }
    final AppState state = _controller.state;
    return deriveExercises(state.day, state.prefs.timeChoice);
  }

  /// Tauschen im Backend-Modus (aus dem Übungsdetail): Tor und Tausch über
  /// die Sitzung am angezeigten Tag; liefert die danach gezeigte Position.
  String? _swapPlan(String itemId) {
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return null;
    final LocalDay shown = _controller.state.day.dayKey;
    final PlanEdit edit = session.swapItem(itemId, forDay: shown);
    if (edit.dayChanged) unawaited(_shell.dayChanged());
    return edit.write == PlanWrite.applied ? edit.itemId : null;
  }

  /// Entfernen im Backend-Modus: Tor und Schritt über die Sitzung, dann
  /// „Entfernt“ mit „Rückgängig“ (gleiches Fenster wie im Demo-Modus).
  void _removePlan(String itemId) {
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    final HomeShellState shell = _shell;
    final AppController c = _controller;
    final List<DisplayedExercise> before = _currentExercises();
    final int index = before.indexWhere(
      (DisplayedExercise e) => e.id == itemId,
    );
    final PlanEdit edit = session.removeItem(
      itemId,
      forDay: c.state.day.dayKey,
    );
    if (edit.dayChanged) {
      unawaited(shell.dayChanged());
      c.transient.endUndoWindow();
      return;
    }
    final RemovalToken? token = edit.token;
    if (token == null) return;
    _focusAfterRemove(index);
    _showUndo(
      text: S.removedSnackbar,
      actionSemantics: S.undoRemovedLabel,
      owns: (UndoEntry? e) => e is RemovalUndo && identical(e.token, token),
      onUndo: () {
        final PlanEdit r = session.undoRemoveItem(token);
        if (r.dayChanged) unawaited(shell.dayChanged());
      },
    );
  }

  /// Fokus nach „Entfernen“ (F-7): Die Zeile, die an die Stelle der entfernten
  /// rückt, übernimmt ihn; fehlt sie, geht er auf „Eigene Übung“. Der entfernte
  /// Auslöser ist weg, der Fokus fiele sonst an den Anfang der Seite. Im
  /// Backend-Modus (ohne „Eigene Übung“) geht er sonst auf die letzte Zeile.
  void _focusAfterRemove(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final List<DisplayedExercise> now = _currentExercises();
      if (index >= 0 && index < now.length) {
        _rowNode(now[index].id).requestFocus();
      } else if (SessionScope.read(context) == null) {
        _customFocus.requestFocus();
      } else if (now.isNotEmpty) {
        _rowNode(now.last.id).requestFocus();
      } else if (_emptyFocus.context?.mounted ?? false) {
        // Letzte offene Übung entfernt: der Fokus geht auf den Hinweis.
        _emptyFocus.requestFocus();
      }
    });
  }

  /// Zeigt „… Rückgängig“ (8 s). Die Snackbar entscheidet über das Ende des
  /// Fensters (Ablauf mit Pause bei Fokus und Zeiger, kein Ablauf bei
  /// Screenreader); wenn sie endet, endet das Fenster, sofern es noch ihrem
  /// Eintrag gehört (eine neue Snackbar ersetzt die alte, deren Fenster dann
  /// schon durch das neue ersetzt wurde).
  void _showUndo({
    required String text,
    required String actionSemantics,
    required bool Function(UndoEntry? entry) owns,
    required VoidCallback onUndo,
  }) {
    final TransientUi transient = _controller.transient;
    transient.holdUndoWindow();
    _shell.snackbar.show(
      CuraSnackbarMessage(
        text: text,
        duration: SnackbarTokens.long,
        actionLabel: S.undo,
        actionSemanticsLabel: actionSemantics,
        onAction: onUndo,
        onClosed: (SnackbarCloseReason _) {
          if (owns(transient.undo)) transient.endUndoWindow();
        },
      ),
    );
  }

  Future<void> _startTraining() async {
    final HomeShellState shell = _shell;
    // Der Tag, den der Nutzer sieht (Plan 7.5): auf ihn trägt das Sheet ein,
    // auch wenn bis zum Tipp auf „Eintragen“ Mitternacht vergeht.
    final LocalDay openedDay = _controller.state.day.dayKey;
    bool handled = false;
    final Route<void> route = TrainingModeSheet.route(
      context,
      onLog: (BuildContext sheetContext) {
        if (handled) return;
        handled = true;
        _logTraining(sheetContext, openedDay);
      },
    );
    shell.todayRoutes.register(route);
    await pushReturningFocus<void>(
      Navigator.of(context),
      route,
      trigger: _startFocus,
    );
  }

  void _logTraining(BuildContext sheetContext, LocalDay openedDay) {
    final AppController c = _controller;
    final HomeShellState shell = _shell;
    final TrainingResult result = c.logTraining(forDay: openedDay);
    if (result.dayChanged) {
      // Eintrag über Mitternacht: `dayChanged` schließt das Sheet, wartet das
      // Ende der Entfernung ab und prüft dann die Bedingung für Snackbar und
      // Ansage (Plan 4.6, Reihenfolge).
      unawaited(shell.dayChanged());
      return;
    }
    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
    final TrainingSnapshot? snapshot = result.snapshot;
    if (snapshot == null) return;
    _showUndo(
      text: S.loggedSnackbar,
      actionSemantics: S.undoLoggedLabel,
      owns: (UndoEntry? e) =>
          e is TrainingUndo && identical(e.snapshot, snapshot),
      onUndo: () {
        final UndoResult r = c.undoTraining(snapshot);
        if (r.applied && mounted) {
          SemanticsService.sendAnnouncement(
            View.of(context),
            S.loggedUndoneAnnouncement,
            Directionality.of(context),
          );
        }
        if (r.dayChanged) unawaited(shell.dayChanged());
      },
    );
  }

  Future<void> _addCustom() async {
    final HomeShellState shell = _shell;
    final Route<CustomExerciseInput?> route = CustomExerciseDialog.route(
      context,
    );
    shell.todayRoutes.register(route);
    final CustomExerciseInput? input =
        await pushReturningFocus<CustomExerciseInput?>(
          Navigator.of(context),
          route,
          trigger: _customFocus,
        );
    if (input == null || !mounted) return;
    _afterMutation(
      _controller.addCustomExercise(
        name: input.name,
        reps: input.reps,
        minutes: input.minutes,
      ),
    );
  }

  /// Übungsdetail (Tauschen, Entfernen); „Entfernen“ wirkt nach dem Schließen.
  Future<void> _openDetail(DisplayedExercise e, FocusNode? trigger) async {
    final HomeShellState shell = _shell;
    final Route<ExerciseDetailResult?> route = ExerciseDetailSheet.route(
      context,
      exerciseId: e.id,
      name: e.name,
      onSwap: _swap,
    );
    shell.todayRoutes.register(route);
    final ExerciseDetailResult? result =
        await pushReturningFocus<ExerciseDetailResult?>(
          Navigator.of(context),
          route,
          trigger: trigger,
        );
    if (result == ExerciseDetailResult.remove && mounted) _remove(e);
  }

  /// Übungsdetail aus dem Plan (Backend-Modus, B2-6). Nach einem Tausch geht
  /// der Fokus auf die Zeile der eingetauschten Übung (die alte Zeile ist
  /// weg); „Entfernen“ wirkt nach dem Schließen.
  Future<void> _openPlanDetail(DisplayedExercise e) async {
    final HomeShellState shell = _shell;
    String shown = e.id;
    final Route<ExerciseDetailResult?> route = PlanExerciseDetailSheet.route(
      context,
      itemId: e.id,
      name: e.name,
      onSwap: (String itemId) {
        final String? next = _swapPlan(itemId);
        if (next != null) shown = next;
        return next;
      },
    );
    shell.todayRoutes.register(route);
    final ExerciseDetailResult? result =
        await pushReturningFocus<ExerciseDetailResult?>(
          Navigator.of(context),
          route,
          trigger: _rowNode(e.id),
        );
    if (!mounted) return;
    if (result == ExerciseDetailResult.remove) {
      _removePlan(shown);
      return;
    }
    if (shown != e.id) {
      final FocusNode node = _rowNode(shown);
      if (node.context?.mounted ?? false) node.requestFocus();
    }
  }

  // -------------------------------------------------------------------------
  // Bausteine
  // -------------------------------------------------------------------------

  /// Bildkachel der Zeile (Brief E-V3-12, 7.1): nur im Backend-Modus und nur,
  /// wenn **irgendeine** Übung der Liste ein Bild hat; dann zeigen alle Zeilen
  /// eine Kachel (ohne Bild den Rückfall), sonst bleibt die Nummer.
  Widget? _imageTile(DisplayedExercise e, TodayData d) {
    if (!d.bound) return null;
    final fw.Framework? framework = SessionScope.maybeOf(context)?.framework;
    if (framework == null) return null;
    fw.ExerciseImageRef? titleOf(DisplayedExercise x) {
      final String? id = x.exerciseId;
      final fw.Exercise? ex = id == null ? null : framework.exerciseById(id);
      return ex == null ? null : fw.titleImageOf(ex);
    }

    if (!d.exercises.any((DisplayedExercise x) => titleOf(x) != null)) {
      return null;
    }
    return PatientImageTile(
      key: ValueKey<String>('tile:${e.id}'),
      image: titleOf(e),
    );
  }

  /// Zeile einer Übung (Heute A: Tipp öffnet das Detail; Heute D: Tipp wählt
  /// die Übung für die Karte).
  Widget _row(
    DisplayedExercise e,
    int index,
    TodayData d, {
    required VoidCallback? onTap,
    bool next = false,
  }) {
    final bool checked = d.checked.contains(e.id);
    final ShortenedInfo? sh = e.shortened;
    // Bei großer Schrift sagt die Meta-Zeile schon „Leichtere Variante statt
    // …“; der Chip daneben würde die Zeile über den Bildschirm hinaus
    // verlängern (320 dp, 200 %). „gekürzt“ bleibt immer.
    final bool bigText =
        MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
        CuraTodayDim.lighterChipHideFromScale;
    return ExerciseRow(
      key: ValueKey<String>('exercise:${e.id}'),
      imageTile: _imageTile(e, d),
      number: index + 1,
      name: e.name,
      meta: _exerciseMeta(e),
      semanticLabel: _exerciseSemantics(e),
      tag: sh == null || (sh.isLighter && bigText)
          ? null
          : InfoChip(
              icon: CuraIcons.chevronDown,
              iconSize: CuraDim.metaTagIcon,
              label: sh.isLighter ? S.variantChip : S.shortChip,
            ),
      done: d.bound ? checked : d.dayDone,
      next:
          next &&
          !d.dayDone &&
          !(d.bound && d.checkedCount == d.exercises.length),
      focusNode: _rowNode(e.id),
      onPressed: onTap,
      check: d.bound
          ? ExerciseCheck(
              checked: checked,
              onToggle: () => unawaited(_toggle(e)),
              label: S.exerciseCheckLabel(e.name, checked),
              hint: checked ? S.exerciseCheckHintOff : S.exerciseCheckHintOn,
              focusNode: _checkNode(e.id),
            )
          : null,
    );
  }

  /// Meta einer Übung: Umfang und Dauer; gekürzt „2 × 12 statt 3 × 12 · 4 Min“,
  /// leichtere Variante „Leichtere Variante statt Kniebeuge · 4 Min“.
  String _exerciseMeta(DisplayedExercise e) {
    final ShortenedInfo? sh = e.shortened;
    if (sh == null) return S.exerciseMeta(e.reps, e.minutes);
    return S.exerciseMeta(
      sh.isLighter ? S.shortVariantMeta(sh.lighterOf!) : sh.amountText!,
      e.minutes,
    );
  }

  String _exerciseSemantics(DisplayedExercise e) {
    final ShortenedInfo? sh = e.shortened;
    if (sh == null) return S.exerciseLabel(e.name, e.reps, e.minutes);
    return sh.isLighter
        ? S.exerciseLabelVariant(
            e.name,
            S.shortVariantMeta(sh.lighterOf!),
            e.minutes,
          )
        : S.exerciseLabelShortened(e.name, sh.amountText!, e.minutes);
  }

  /// „Nicht aktuell“ (A8, Backend-Modus): steht oben, vor der Übungsliste.
  Widget? _staleNotice(TodayData d, BackendSession? session) {
    if (!d.bound || session == null || !d.stale) return null;
    return StaleNotice(
      savedAt: d.staleSince ?? session.clock(),
      clock: session.clock,
      onRefresh: () => refreshPlan(session),
    );
  }

  /// Merkt sich außerhalb von `build`, ab welcher Zahl nicht gesendeter
  /// Einträge die Karte (A10) ausgeblendet ist: bei 0 wird es vergessen, bei
  /// weniger Einträgen als beim Ausblenden sinkt die Marke mit (ein späterer
  /// neuer Eintrag bringt die Karte zurück). Läuft bei jeder Änderung der
  /// Sitzung (`didChangeDependencies`).
  void _trackSyncDismissal(int unsent) {
    final int? dismissed = _syncDismissedAt;
    if (unsent == 0) {
      _syncDismissedAt = null;
    } else if (dismissed != null && unsent < dismissed) {
      _syncDismissedAt = unsent;
    }
  }

  /// „Eintrag nicht gesendet“ (A10, Backend-Modus): steht hinter der Liste
  /// (nach „Fertig für heute“, vor „Termine“).
  Widget? _syncNotice(TodayData d, BackendSession? session) {
    if (!d.bound || session == null) return null;
    final int unsent = d.unsentCount;
    final int? hiddenAt = _syncDismissedAt;
    if (unsent == 0 || (hiddenAt != null && unsent <= hiddenAt)) return null;
    return SyncNotice(
      count: unsent,
      onRetry: () async {
        try {
          await session.drainNow(retryDeferred: true);
        } on Object catch (err) {
          debugPrint('Nochmal senden gescheitert: $err');
          return false;
        }
        return session.deferredCount + session.blockedCount == 0;
      },
      onDismiss: () => setState(() => _syncDismissedAt = unsent),
    );
  }

  /// Termine: Beispieltermine im Demo-Modus, sonst die der Akte (lesend, N8).
  Widget _appointments(TodayData d, LocalDay day) {
    if (!d.bound) {
      return AppointmentsSection(appointments: appointmentsFor(day));
    }
    return AppointmentsSection.lines(
      lines: appointmentLinesFor(
        // Dieselbe Sicht wie die Akte: Framework plus Warteschlange (R7).
        <fw.Appointment>[
          for (final AppointmentEntry e
              in SessionScope.maybeOf(context)?.appointmentEntries() ??
                  const <AppointmentEntry>[])
            e.appointment,
        ],
        day,
      ),
    );
  }

  /// Leerzustand der Liste: „Eigene Übung“ nur im Demo-Modus.
  Widget _emptyExercises(TodayData d) {
    if (!d.bound) {
      return EmptyExercises(onCustom: _addCustom, focusNode: _customFocus);
    }
    if (d.allRemoved) {
      // Alles entfernt: eigener Text; die Karte nimmt den Fokus nach dem
      // Entfernen der letzten Übung auf.
      return Focus(
        focusNode: _emptyFocus,
        child: const NoticeCard(
          kind: NoticeKind.info,
          message: S.todayAllRemoved,
        ),
      );
    }
    return const NoticeCard(
      kind: NoticeKind.info,
      message: S.todayNothingPlanned,
    );
  }

  /// Plan ohne Phasen (A5): Kopf „Heute“ mit Datum, die Hinweise und die
  /// Karte „Dein Physio stellt deinen Plan noch zusammen“; kein Knopf zum
  /// Abschluss.
  Widget _pendingView(
    BuildContext context,
    TodayData d,
    LocalDay day,
    BackendSession? session,
  ) {
    final CuraColors c = CuraColors.of(context);
    final HomeShellState shell = HomeShellScope.of(context);
    _reportGroup(shell, 0);
    return ColoredBox(
      color: c.page,
      child: ValueListenableBuilder<double>(
        valueListenable: shell.snackbarHeight,
        builder: (BuildContext context, double snack, Widget? _) {
          return TabPage(
            header: PageHeader(
              title: S.todayTitle,
              subtitle: formatDateLong(day),
            ),
            extraReserve: snack > 0 ? CuraSpace.snackbarGap + snack : 0,
            children: <Widget>[
              if (_warningNotice(session) case final Widget warn) ...<Widget>[
                warn,
                const SizedBox(height: CuraSpace.s3),
              ],
              ?_staleNotice(d, session),
              ?_syncNotice(d, session),
              PlanPendingCard(
                body: S.planPendingBodyToday,
                onRefresh: () => session == null
                    ? Future<bool>.value(false)
                    : refreshPlan(session),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _customButton() {
    return SecondaryButton(
      label: S.customAdd,
      semanticLabel: S.customAddLabel,
      icon: CuraIcons.plus,
      focusNode: _customFocus,
      onPressed: _addCustom,
    );
  }

  /// Zustand des Hauptknopfs. Demo: Start/Erledigt/gesperrt. Backend-Modus:
  /// „Fertig für heute“ nur, wenn alle Übungen abgehakt sind und der Tag
  /// offen ist; „Heute erledigt“ nach dem Abschluss; sonst keiner (B2-A5).
  TrainingButtonState _mainState(TodayData d) {
    if (d.dayDone) return TrainingButtonState.done;
    if (d.bound) {
      // „Fertig für heute“ hat Vorrang (alles abgehakt), dann die geführte
      // Session (F2-5b2): „Training fortsetzen“ bei laufender, sonst „Training
      // starten“; nur mit offenen Übungen und offenem Schreibtor.
      if (d.exercises.isNotEmpty && d.checkedCount == d.exercises.length) {
        return TrainingButtonState.finish;
      }
      final BackendSession? session = SessionScope.maybeOf(context);
      if (session == null || !session.canWrite || d.exercises.isEmpty) {
        return TrainingButtonState.hidden;
      }
      return session.hasResumableSession
          ? TrainingButtonState.resume
          : TrainingButtonState.begin;
    }
    return d.exercises.isEmpty
        ? TrainingButtonState.disabled
        : TrainingButtonState.start;
  }

  /// „Übung N von M“ der laufenden Session (Meta von „Training fortsetzen“).
  String? _resumeMeta() {
    final SessionState? g = SessionScope.maybeOf(context)?.guided;
    if (g == null || !g.isActive) return null;
    final int i = g.phase == SessionPhase.packing ? 0 : g.index;
    return S.exerciseOfN(i + 1, g.items.length);
  }

  /// Start- bzw. Fortsetzen-Knopf: Demo trägt ein, Backend führt die Session.
  void _onStart(TodayData d) {
    if (d.bound) {
      unawaited(_startGuided());
    } else {
      unawaited(_startTraining());
    }
  }

  /// „Training starten“ bzw. „Training fortsetzen“ (F2-5b2): startet die
  /// Session (nur, wenn keine läuft) und öffnet das Vollbild. Rückkehr: nach
  /// „Beenden“ Snackbar „Training beendet“ (kein Abschluss, E2), nach dem
  /// Ende der letzten Übung die Zusammenfassung.
  Future<void> _startGuided() async {
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    final HomeShellState shell = _shell;
    final AppController c = _controller;
    final LocalDay shown = c.state.day.dayKey;
    if (!session.hasResumableSession) {
      PlanWrite result = PlanWrite.unchanged;
      try {
        result = await session.startSession();
      } on Object catch (err) {
        debugPrint('Session nicht gestartet: $err');
      }
      if (!mounted) return;
      if (c.state.day.dayKey != shown) {
        unawaited(shell.dayChanged());
        return;
      }
      if (result != PlanWrite.applied) return;
    }
    if (!session.hasResumableSession) return;
    final SessionExit? exit = await Navigator.of(context)
        .push<SessionExit>(SessionScreen.route(context, session));
    if (!mounted) return;
    setState(() {});
    switch (exit) {
      case SessionExit.ended:
        shell.snackbar.show(CuraSnackbarMessage(text: S.endedSnack));
        final FocusNode node = _startFocus.context?.mounted ?? false
            ? _startFocus
            : _finishFocus;
        if (node.context?.mounted ?? false) node.requestFocus();
      case SessionExit.finished:
        await _openAbschluss();
      case null:
        break;
    }
  }

  String? _cardStartLabel(TodayData d) {
    if (d.dayDone) return null;
    if (!d.bound) return S.trainingLog;
    return switch (_mainState(d)) {
      TrainingButtonState.begin => S.trainingStart,
      TrainingButtonState.resume => S.resumeTraining,
      _ => null,
    };
  }

  Widget _startRow(TodayData d, {required bool probe}) {
    return PrimaryActionRow(
      state: _mainState(d),
      openCount: d.dayDone
          ? 0
          : (d.bound
                ? d.exercises.length - d.checkedCount
                : d.exercises.length),
      resumeMeta: _resumeMeta(),
      onStart: () => _onStart(d),
      onFinish: () => unawaited(_finish(d)),
      startFocusNode: d.bound ? _finishFocus : _startFocus,
      probe: probe,
    );
  }

  /// Sekundärknopf am Listenende (Erratum §6): mindestens eine Übung
  /// abgehakt, mindestens eine offen, Tag noch offen. Sonst nichts.
  List<Widget> _earlyFinish(TodayData d) {
    final int open = d.exercises.length - d.checkedCount;
    if (!d.bound || d.dayDone || d.checkedCount < 1 || open < 1) {
      return const <Widget>[];
    }
    return <Widget>[
      const SizedBox(height: CuraSpace.s3),
      SecondaryButton(
        label: S.finishedToday,
        semanticLabel: S.finishedTodayEarlyLabel(open),
        semanticHint: S.finishedTodayHint,
        outlined: true,
        focusNode: _finishFocus,
        onPressed: () => unawaited(_finish(d)),
      ),
    ];
  }

  /// Meldet die Höhe der festen Leiste an Snackbar-Host und Reserve. 0, wenn
  /// keine Leiste steht (Heute D, ab 130 % Schrift, anderes Ziel).
  void _reportGroup(HomeShellState shell, double value) {
    if (shell.todayGroupHeight.value == value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) shell.todayGroupHeight.value = value;
    });
  }

  // -------------------------------------------------------------------------
  // Tagessatz (Sprechblase auf Heute A, E-V3-6)
  // -------------------------------------------------------------------------

  /// Anlass des Tagessatzes: nach dem Training die Feier, sonst der
  /// Beispielfakt; ohne Übungen gibt es keinen Anlass (dann steht die Zeile
  /// „Übungen“ neben Manny). Es wird nichts als „gezeigt“ verbucht: die
  /// Pfad-Blasen bleiben unberührt.
  BubbleDecision? _todayDecision(TodayData d) {
    // Backend-Modus: nur die Feier nach „Fertig für heute“, kein Beispielfakt
    // (B2-A14).
    if (d.bound && !d.dayDone) return null;
    if (d.dayDone) {
      return const BubbleDecision(
        occasion: MannyOccasion.celebration,
        pose: MannyPose.feiernd,
      );
    }
    if (d.exercises.isNotEmpty) {
      return const BubbleDecision(
        occasion: MannyOccasion.fact,
        pose: MannyPose.neutral,
      );
    }
    return null;
  }

  /// Zeigt den Tagessatz beim Sichtbarwerden von Heute (einmal pro Tag).
  void _scheduleBubble(LocalDay day) {
    if (_bubbleScheduled) return;
    _bubbleScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bubbleScheduled = false;
      if (!mounted || widget.load != TodayLoadState.ready) return;
      if (_shell.activeTab != HomeTab.today) return;
      // Unter einer Route (Sheet, Dialog, Chat) erscheint keine Blase.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      final TransientUi t = _controller.transient;
      if (t.todayBubbleSuppressed ||
          t.todayBubbleVisible ||
          t.todayBubbleDay == day) {
        return;
      }
      t.showTodayBubble(day);
    });
  }

  // -------------------------------------------------------------------------
  // Heute A
  // -------------------------------------------------------------------------

  Widget _boardView(BuildContext context, TodayData d, LocalDay day) {
    final CuraColors c = CuraColors.of(context);
    final HomeShellState shell = HomeShellScope.of(context);
    final bool active = shell.activeTab == HomeTab.today;
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);
    final bool along = scale >= CuraTodayDim.buttonAlongFromScale;
    // Backend-Modus: Leiste nur mit „Fertig für heute“ bzw. „Heute erledigt“
    // (keine Leiste ohne Funktion).
    final bool hasMain = _mainState(d) != TrainingButtonState.hidden;
    final bool bar = active && !along && hasMain;
    final double group = bar
        ? math.max(0, _barHeight - CuraSpace.pageMargin)
        : 0;
    _reportGroup(shell, group);

    final List<DisplayedExercise> ex = d.exercises;
    final TransientUi tu = _controller.transient;
    final BubbleDecision? decision = _todayDecision(d);
    if (active &&
        decision != null &&
        !tu.todayBubbleSuppressed &&
        tu.todayBubbleDay != day) {
      _scheduleBubble(day);
    }
    final bool bubbleOpen = decision != null && tu.todayBubbleVisible && active;
    final BackendSession? session = SessionScope.maybeOf(context);
    final Widget? stale = _staleNotice(d, session);
    final Widget? sync = _syncNotice(d, session);
    final Widget? checkupEntry = _checkupEntry(session);
    final Widget? dailyEntry = _dailyEntry(session);
    // Steht der Hinweis „Nicht aktuell“ oder die Blase zwischen Zone und
    // Liste, rückt die Zeile „Übungen“ direkt über die Liste.
    // Ebenso bei Hinweisen und den Check-up-Karten: sie stehen immer über der
    // Zeile „Übungen“ (F2-L5R D-MINOR 4).
    final bool headerBelow =
        bubbleOpen ||
        stale != null ||
        dailyEntry != null ||
        checkupEntry != null ||
        _warningNotice(session) != null ||
        _shortenedNotice(d) != null;
    final Widget header = TodaySectionHeader(
      title: exercisesHeading(ex),
      trailing: ex.isNotEmpty && d.bound
          ? S.countOfTotal(d.checkedCount, ex.length)
          : (ex.isNotEmpty && d.dayDone
                ? S.countOfTotal(ex.length, ex.length)
                : null),
    );
    // Neben Manny steht die Blase; ist sie zu oder gibt es keinen Anlass,
    // rückt die Zeile „Übungen“ dorthin, damit kein leeres Band bleibt.
    final Widget? zone = bubbleOpen
        ? MannyBubble(
            text: _controller.bubbleText(decision),
            onClose: tu.dismissTodayBubble,
            arrowOffset: CuraSpace.s3,
          )
        : (headerBelow ? null : header);
    final Widget exercises = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (headerBelow) ...<Widget>[
          header,
          const SizedBox(height: CuraSpace.s3),
        ],
        // Ohne Übungen im Backend-Modus hat die Zeitwahl nichts zu wählen.
        if (!(d.bound && ex.isEmpty)) ...<Widget>[
          Segmented<int>(
            groupLabel: S.timeChoiceGroup,
            options: <SegmentedOption<int>>[
              for (final int m in kTimeChoices)
                SegmentedOption<int>(value: m, label: S.timeChoiceText(m)),
            ],
            value: _controller.state.prefs.timeChoice,
            onChanged: _selectTime,
          ),
          const SizedBox(height: CuraSpace.s3),
        ],
        if (ex.isEmpty)
          _emptyExercises(d)
        else ...<Widget>[
          ExerciseListCard(
            rows: <Widget>[
              for (int i = 0; i < ex.length; i++)
                _row(
                  ex[i],
                  i,
                  d,
                  onTap: d.bound
                      ? () => _openPlanDetail(ex[i])
                      : () => _openDetail(ex[i], _rowNode(ex[i].id)),
                ),
            ],
          ),
          if (!d.bound) ...<Widget>[
            const SizedBox(height: CuraSpace.s3),
            _customButton(),
          ],
          ..._earlyFinish(d),
        ],
        if (sync != null) ...<Widget>[
          const SizedBox(height: CuraSpace.s3),
          sync,
        ],
      ],
    );

    final Widget body = Padding(
      padding: EdgeInsets.fromLTRB(
        CuraSpace.pageMargin,
        // 8 dp Abstand zur Trefferfläche Mannys (sie ragt um den Rand unter die
        // Zone).
        CuraSpace.s2 + CuraSize.mannyHitMargin,
        CuraSpace.pageMargin,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ..._topNotices(d, session),
          if (stale != null) ...<Widget>[
            stale,
            const SizedBox(height: CuraSpace.s3),
          ],
          if (dailyEntry != null) ...<Widget>[
            dailyEntry,
            const SizedBox(height: CuraSpace.s3),
          ],
          if (checkupEntry != null) ...<Widget>[
            checkupEntry,
            const SizedBox(height: CuraSpace.s3),
          ],
          exercises,
          const SizedBox(height: CuraSpace.s6),
          _appointments(d, day),
          if (along && hasMain) ...<Widget>[
            const SizedBox(height: CuraSpace.s6),
            _startRow(d, probe: false),
          ],
        ],
      ),
    );

    return ColoredBox(
      color: c.page,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ValueListenableBuilder<double>(
              valueListenable: shell.snackbarHeight,
              builder: (BuildContext context, double snack, Widget? _) {
                final double reserve =
                    BottomNav.occupiedHeight(context) +
                    CuraSpace.pageMargin +
                    (bar ? group : 0) +
                    (snack > 0 ? CuraSpace.snackbarGap + snack : 0);
                return SingleChildScrollView(
                  key: ProbeKeys.scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      KeyedSubtree(
                        key: ProbeKeys.scrollHeader,
                        child: TodayBoard(
                          data: d,
                          day: day,
                          onMannyTap: () => shell.openChat(),
                          mannyPose: bubbleOpen
                              ? decision.pose
                              : MannyPose.neutral,
                          zone: zone,
                        ),
                      ),
                      body,
                      SizedBox(height: reserve),
                    ],
                  ),
                );
              },
            ),
          ),
          if (bar)
            Positioned(
              left: 0,
              right: 0,
              bottom: BottomNav.occupiedHeight(context),
              child: SizeReporter(
                onSize: (Size size) {
                  if (mounted && size.height != _barHeight) {
                    setState(() => _barHeight = size.height);
                  }
                },
                child: PrimaryActionBar(child: _startRow(d, probe: true)),
              ),
            ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Heute D
  // -------------------------------------------------------------------------

  /// Index der ersten noch offenen Übung (Backend-Modus); sonst 0 (Demo-Modus
  /// ohne Haken, oder alle abgehakt).
  int _firstOpen(TodayData d) {
    if (!d.bound) return 0;
    final int i = d.exercises.indexWhere(
      (DisplayedExercise e) => !d.checked.contains(e.id),
    );
    return i < 0 ? 0 : i;
  }

  /// Index der Übung, die in der laufenden Session gerade dran ist (die Karte
  /// zeigt sie nach der Rückkehr); `null` ohne laufende Session.
  int? _runningIndex(TodayData d) {
    final SessionState? g = SessionScope.maybeOf(context)?.guided;
    if (!d.bound || g == null || !g.isActive) return null;
    if (g.phase == SessionPhase.packing || g.items.isEmpty) return null;
    final int at = g.index >= g.items.length ? g.items.length - 1 : g.index;
    final int i = d.exercises.indexWhere(
      (DisplayedExercise e) => e.id == g.items[at].itemId,
    );
    return i < 0 ? null : i;
  }

  Widget _cardsView(BuildContext context, TodayData d, LocalDay day) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final HomeShellState shell = HomeShellScope.of(context);
    _reportGroup(shell, 0);
    final List<DisplayedExercise> ex = d.exercises;
    final int index = ex.isEmpty
        ? 0
        : (_cardPick ?? _runningIndex(d) ?? _firstOpen(d)).clamp(
            0,
            ex.length - 1,
          );
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);

    final Color flame = c.isDark ? c.reward : c.leadText;
    final Widget chips = Wrap(
      spacing: CuraSpace.s2,
      runSpacing: CuraSpace.s2,
      children: <Widget>[
        InfoChip(
          icon: CuraIcons.flame,
          iconColor: flame,
          label: d.frozen
              ? '${d.streak.count} ${S.streakFrozenWord}'
              : '${d.streak.count}',
          semanticLabel: d.frozen
              ? S.streakFrozenLabel(tage(d.streak.count))
              : S.streakLabel(tage(d.streak.count)),
        ),
        InfoChip(
          icon: CuraIcons.snowflake,
          label: '${d.streak.freezes}',
          semanticLabel: S.freezesLabel(d.streak.freezes),
        ),
      ],
    );

    final Widget goalBar = SegmentBar(
      count: d.weekTotal,
      filled: d.weekDone,
      todayIndex: d.todayIndex,
      starIndex: d.weekTotal - 1,
    );
    final Widget goalText = Semantics(
      container: true,
      label: S.weekGoalCount(d.weekDone, d.weekTotal),
      excludeSemantics: true,
      child: Text(
        S.weekGoalCount(d.weekDone, d.weekTotal),
        style: t.body.copyWith(color: c.text1),
      ),
    );
    final Widget goalLine = scale >= CuraTodayDim.buttonAlongFromScale
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              goalText,
              const SizedBox(height: CuraSpace.s2),
              goalBar,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: goalText),
              const SizedBox(width: CuraSpace.s3),
              SizedBox(
                width: CuraTodayDim.goalBarWidth,
                child: Padding(
                  padding: const EdgeInsets.only(top: CuraSpace.s2),
                  child: goalBar,
                ),
              ),
            ],
          );

    final Widget stage;
    if (ex.isEmpty) {
      stage = _emptyExercises(d);
    } else {
      final DisplayedExercise e = ex[index];
      void swipe(int delta) => setState(() {
        _cardPick = (index + delta).clamp(0, ex.length - 1);
      });
      final String? unitName = d.unitName;
      final String label = d.dayDone
          ? S.trainingDone
          : S.labelWithValue(
              S.cardKicker(unitName, index + 1, ex.length),
              _exerciseSemantics(e),
            );
      stage = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ExerciseCard(
            kicker: d.dayDone
                ? (unitName ?? S.trainingDone)
                : S.cardKicker(
                    unitName,
                    index + 1,
                    ex.length,
                    unitOwnLine:
                        MediaQuery.sizeOf(context).width <
                            CuraTodayDim.cardCompactBelowWidth ||
                        scale >= CuraTodayDim.buttonAlongFromScale,
                  ),
            symbol: d.unitSymbol,
            duration: S.approxMinutes(totalMinutes(ex)),
            title: d.dayDone ? S.trainingDone : e.name,
            meta: d.dayDone
                ? S.weekGoalCount(d.weekDone, d.weekTotal)
                : _exerciseMeta(e),
            metaTag: d.dayDone || e.shortened == null
                ? null
                : (e.shortened!.isLighter ? S.variantChip : S.shortChip),
            semanticLabel: label,
            segments: ex.length,
            segmentsDone: d.dayDone
                ? ex.length
                : (d.bound ? d.checkedCount : 0),
            finished: d.dayDone,
            startLabel: _cardStartLabel(d),
            startMeta: _mainState(d) == TrainingButtonState.resume
                ? _resumeMeta()
                : null,
            startSemanticLabel:
                _mainState(d) == TrainingButtonState.resume &&
                    _resumeMeta() != null
                ? S.resumeTrainingLabel(_resumeMeta()!)
                : null,
            onStart: () => _onStart(d),
            startFocusNode: _startFocus,
            onOpenDetail: d.bound
                ? () => _openPlanDetail(e)
                : () => _openDetail(e, _rowNode(e.id)),
            onMannyTap: () => shell.openChat(),
            onSwipe: swipe,
          ),
          const SizedBox(height: CuraTodayDim.cardMannyOverlap),
          if (!d.dayDone)
            // Bei großer Schrift passen beide nicht nebeneinander: Umbruch in
            // eine zweite Zeile statt Überlauf.
            PrevNextRow(
              runSpacing: CuraSpace.s2,
              children: <Widget>[
                CuraTextButton(
                  label: S.prevExercise,
                  semanticLabel: index > 0 ? null : S.prevExerciseOff,
                  icon: CuraIcons.chevronLeft,
                  onPressed: index > 0 ? () => swipe(-1) : null,
                ),
                CuraTextButton(
                  label: S.nextExercise,
                  semanticLabel: index < ex.length - 1
                      ? null
                      : S.nextExerciseOff,
                  icon: CuraIcons.chevronRight,
                  iconAtEnd: true,
                  onPressed: index < ex.length - 1 ? () => swipe(1) : null,
                ),
              ],
            ),
        ],
      );
    }

    final Widget all = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TodaySectionHeader(
          title: S.allExercises,
          trailing: ex.isNotEmpty && d.bound
              ? S.countOfTotal(d.checkedCount, ex.length)
              : (ex.isNotEmpty && d.dayDone
                    ? S.countOfTotal(ex.length, ex.length)
                    : null),
        ),
        const SizedBox(height: CuraSpace.s3),
        if (ex.isNotEmpty) ...<Widget>[
          ExerciseListCard(
            rows: <Widget>[
              for (int i = 0; i < ex.length; i++)
                _row(
                  ex[i],
                  i,
                  d,
                  next: i == index,
                  onTap: () => setState(() => _cardPick = i),
                ),
            ],
          ),
          if (!d.bound) ...<Widget>[
            const SizedBox(height: CuraSpace.s3),
            _customButton(),
          ],
          ..._earlyFinish(d),
          // Heute D hat keine feste Leiste: der Primärknopf steht am
          // Listenende.
          if (d.bound &&
              _mainState(d) == TrainingButtonState.finish) ...<Widget>[
            const SizedBox(height: CuraSpace.s3),
            _startRow(d, probe: false),
          ],
        ],
      ],
    );

    return ColoredBox(
      color: c.page,
      child: ValueListenableBuilder<double>(
        valueListenable: shell.snackbarHeight,
        builder: (BuildContext context, double snack, Widget? _) {
          return TabPage(
            header: PageHeader(
              title: S.todayTitle,
              subtitle: formatDateLong(day),
              trailing: chips,
            ),
            extraReserve: snack > 0 ? CuraSpace.snackbarGap + snack : 0,
            children: <Widget>[
              // Reihenfolge der Hinweise wie auf Heute A (Brief 2.1): fester
              // Hinweis, „Heute etwas kürzer“, „Nicht aktuell“.
              ..._topNotices(d, SessionScope.maybeOf(context)),
              ?_staleNotice(d, SessionScope.maybeOf(context)),
              goalLine,
              if (_dailyEntry(SessionScope.maybeOf(context))
                  case final Widget daily) ...<Widget>[
                daily,
                const SizedBox(height: CuraSpace.s3),
              ],
              if (_checkupEntry(SessionScope.maybeOf(context))
                  case final Widget entry) ...<Widget>[
                entry,
                const SizedBox(height: CuraSpace.s3),
              ],
              stage,
              if (!(d.bound && ex.isEmpty)) ...<Widget>[
                TimeFields(
                  choices: kTimeChoices,
                  selected: _controller.state.prefs.timeChoice,
                  onSelected: _selectTime,
                ),
                const SizedBox(height: CuraSpace.s2),
              ],
              all,
              ?_syncNotice(d, SessionScope.maybeOf(context)),
              const SizedBox(height: CuraSpace.s2),
              _appointments(d, day),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.load) {
      case TodayLoadState.loading:
        return const TodayLoadingView();
      case TodayLoadState.error:
        return PathErrorView(
          onRetry: widget.onRetry,
          message: S.todayLoadError,
        );
      case TodayLoadState.ready:
        break;
    }
    final AppController controller = AppScope.of(context);
    final LocalDay day = controller.state.day.dayKey;
    final TodayData data = resolveTodayData(context);
    switch (data.content) {
      case TodayContent.unavailable:
        // Gebundener Patient, Plan (noch) nicht da: nie Demo-Daten.
        return const TodayLoadingView();
      case TodayContent.noPhases:
        return _pendingView(context, data, day, SessionScope.maybeOf(context));
      case TodayContent.items:
      case TodayContent.nothingPlanned:
        break;
    }
    final bool cards =
        DisplayScope.maybeOf(context)?.settings.todayView ==
        settings.TodayView.cards;
    if (_pickDay != day || _pickCards != cards) {
      _cardPick = null;
      _pickDay = day;
      _pickCards = cards;
    }
    return cards
        ? _cardsView(context, data, day)
        : _boardView(context, data, day);
  }
}
