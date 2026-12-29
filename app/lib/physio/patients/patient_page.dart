// Patientenseite als Übersicht (Brief E-V3-11, 2): Kopf mit Name, Verletzung,
// Woche, Phase, letztem Termin und den Wegen „Übersicht aktualisieren“,
// „Historie“ und „Plan bearbeiten“; darunter die Kacheln 2 bis 8 (Kachel 1
// bleibt ohne Fläche), „Verwaltung“ (Akte, Hauptphysio, Patientendaten) und
// „Zugang“. Jede Kachel ist ein Ziel und öffnet ihr Detail als Panel. Plan-
// Editor (F2-7d1) und Akte (F2-7d2) sind hier nur Ziele; Hauptphysio, neuer
// Code und Patientendaten arbeiten über den `PatientPageController`, die
// Kacheln über den `PatientBoardController`. Nach jedem Erfolg wird die
// Patientenliste neu geladen (Review F2-7bR M8), damit Reiter und Einladung
// dort stimmen.
//
// Beide Panels speichern erst mit „Speichern“ und zeigen Fehler im Panel; laufen
// sie, lässt sich das Panel nicht schließen. „Patientendaten“ fragt beim
// Schließen mit Eingaben nach („Änderungen verwerfen?“).
import 'dart:async';

import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart'
    show PatientOverview, PhysioProfile, PracticePhysio;

import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart' show LocalDay;
import '../../logic/physio_patient_list.dart';
import '../../logic/phase_summary.dart' show weekNumberSince;
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/choice_row.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_card.dart';
import '../../ui/components/cura_dialog.dart';
import '../../ui/components/cura_pressable.dart';
import '../../ui/components/cura_snackbar.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/settings_row.dart';
import '../../ui/routes/cura_date_picker.dart';
import '../../ui/routes/cura_dialog_route.dart';
import '../shell/physio_chrome.dart';
import '../shell/physio_routes.dart';
import '../history/history_page.dart';
import '../invite/access_screen.dart';
import '../overview/note_panel.dart';
import '../overview/overview_details.dart';
import '../overview/overview_grid.dart';
import '../overview/overview_tiles.dart';
import '../plan_editor/plan_editor_page.dart';
import '../record/record_page.dart';
import '../shell/placeholder_pages.dart';
import '../shell/reference_date_hint.dart';
import '../state/new_patient_controller.dart' show AccessCode;
import '../state/note_controller.dart';
import '../state/patient_board_controller.dart';
import '../state/patient_page_controller.dart';
import '../state/physio_scope.dart';
import '../state/physio_session.dart';
import 'patient_status_chip.dart';

class PatientPage extends StatefulWidget {
  const PatientPage({super.key, required this.patientId});

  final String patientId;

  @override
  State<PatientPage> createState() => _PatientPageState();
}

class _PatientPageState extends State<PatientPage> {
  PatientPageController? _c;
  PatientBoardController? _board;
  PhysioUnsavedGuard? _guard;
  final Map<BoardTile, FocusNode> _tileNodes = <BoardTile, FocusNode>{
    for (final BoardTile t in BoardTile.values)
      t: FocusNode(debugLabel: 'Kachel ${t.name}'),
  };
  final FocusNode _historyButton = FocusNode(debugLabel: 'Historie');
  final FocusNode _nameFocus = FocusNode(debugLabel: 'Name des Patienten');
  final FocusNode _physioRow = FocusNode(debugLabel: 'Zeile Hauptphysio');
  final FocusNode _dataRow = FocusNode(debugLabel: 'Zeile Patientendaten');
  final FocusNode _codeButton = FocusNode(debugLabel: 'Neuen Code erzeugen');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final PhysioUnsavedGuard? g = PhysioShellScope.maybeOf(context)?.guard;
    if (!identical(g, _guard)) {
      _guard?.unregister(_nothingUnsaved);
      _guard = g;
      _guard?.register(_nothingUnsaved, isBusy: _codeRunning);
    }
    if (_c != null) return;
    final PhysioSession session = PhysioScope.of(context);
    // Die Physios der Praxis gleich mit: Die Zeile „Hauptphysio“ nennt den Namen.
    _c = PatientPageController(session, widget.patientId)..loadPhysios();
    _board = PatientBoardController(session, widget.patientId);
    _c!.addListener(_syncBoardToHeader);
    _loadAll();
  }

  bool _nothingUnsaved() => false;

  /// „Neuen Code erzeugen“ läuft: Beim Verlassen ginge der neue Code verloren,
  /// der alte ist dann schon ungültig.
  bool _codeRunning() => _c?.regenerateState == ActionState.running;

  @override
  void dispose() {
    _guard?.unregister(_nothingUnsaved);
    _c?.dispose();
    _board?.dispose();
    for (final FocusNode n in _tileNodes.values) {
      n.dispose();
    }
    _historyButton.dispose();
    _nameFocus.dispose();
    _physioRow.dispose();
    _dataRow.dispose();
    _codeButton.dispose();
    super.dispose();
  }

  PatientPageController get c => _c!;
  PatientBoardController get board => _board!;

  SnackbarController? get _snack =>
      PhysioShellScope.maybeOf(context)?.snackbars;

  /// Die Liste zeigt sonst alten Reiter, alte Phase und alte Einladung.
  void _refreshList() => PhysioScope.of(context).patients.load();

  // --- Aktionen -------------------------------------------------------------

  Future<void> _plan(PatientListRow row) async {
    await Navigator.of(context).push<void>(
      physioRoute<void>(
        context,
        PhysioRoutes.plan(row.patientId),
        (BuildContext context) => PlanEditorPage(
          patientId: row.patientId,
          backLabel: row.displayName,
        ),
      ),
    );
    // Phase und Zahlen der Übersicht können sich geändert haben.
    if (mounted) _loadAll();
  }

  Future<void> _record(PatientListRow row) async {
    await Navigator.of(context).push<void>(
      physioRoute<void>(
        context,
        PhysioRoutes.record(row.patientId),
        (BuildContext context) =>
            RecordPage(patientId: row.patientId, backLabel: row.displayName),
      ),
    );
    // Die Zeile „Akte“ nennt Anzahlen, die sich geändert haben können.
    if (mounted) _loadAll();
  }

  Future<void> _mainPhysio(PatientListRow row) async {
    if (c.physiosState != PageLoadState.ready) c.loadPhysios();
    final PhysioSession session = PhysioScope.of(context);
    final _MainPhysioModel model = _MainPhysioModel(
      c,
      PhysioShellScope.maybeOf(context)?.guard,
    );
    final bool? saved = await showFormPanel<bool>(
      context: context,
      title: SP.mainPhysioTitle,
      trigger: _physioRow,
      bodyBuilder: (BuildContext _) =>
          _MainPhysioBody(model: model, me: session.profile?.id ?? ''),
      footerBuilder: (BuildContext _) => _MainPhysioFooter(model: model),
    );
    if (saved == true && mounted) {
      _refreshList();
      _snack?.show(const CuraSnackbarMessage(text: SP.mainPhysioChanged));
    }
  }

  Future<void> _patientData(PatientListRow row, PatientOverview o) async {
    final PhysioSession session = PhysioScope.of(context);
    // Ein alter Fehler gehört nicht in das neu geöffnete Panel.
    c.clearDataResult();
    final bool? saved = await showFormPanel<bool>(
      context: context,
      title: SP.patientDataTitle,
      trigger: _dataRow,
      bodyBuilder: (BuildContext panel) => _PatientDataBody(
        controller: c,
        overview: o,
        today: LocalDay.from(session.clock()),
        guard: _guard,
      ),
    );
    if (saved == true && mounted) {
      _refreshList();
      _snack?.show(const CuraSnackbarMessage(text: SP.patientDataSaved));
    }
  }

  Future<void> _regenerate(PatientListRow row) async {
    final bool revokes = regenerateRevokesDevice(row.status);
    final bool? ok = await Navigator.of(context).push<bool>(
      CuraDialogRoute<bool>(
        context: context,
        builder: (BuildContext dialog) => CuraDialog(
          title: SP.regenerateTitle,
          message: revokes
              ? SP.regenerateBodyConnected
              : SP.regenerateBodyInvited,
          actions: <Widget>[
            PrimaryButton(
              label: SP.regenerate,
              onPressed: () => Navigator.of(dialog).pop(true),
            ),
            CuraTextButton(
              label: SP.cancel,
              autofocus: true,
              onPressed: () => Navigator.of(dialog).pop(false),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await c.regenerateInvitation();
    if (!mounted) return;
    if (c.newCode != null) {
      _refreshList();
      final AccessCode shown = c.newCode!;
      await Navigator.of(context).push<void>(
        physioRoute<void>(
          context,
          PhysioRoutes.access(row.patientId),
          (BuildContext context) => AccessScreen(
            initial: shown,
            title: SP.newCodeFor(shown.firstName),
            onDone: () => Navigator.of(context).maybePop(),
            onRegenerate: () async {
              await c.regenerateInvitation();
              final AccessCode? next = c.newCode;
              if (next != null && mounted) _refreshList();
              return next;
            },
          ),
        ),
      );
      if (mounted) c.clearNewCode();
      if (mounted) _codeButton.requestFocus();
    } else if (c.regenerateState == ActionState.failed) {
      _snack?.show(const CuraSnackbarMessage(text: SP.regenerateFailed));
    }
  }

  // --- Übersicht laden ------------------------------------------------------

  /// Kopf und Kacheln laden (Öffnen, „Übersicht aktualisieren“, Rückkehr aus
  /// Plan, Akte und Historie).
  ///
  /// `true`, wenn der Kopf dieses Aufrufs übernommen wurde und die Kacheln
  /// dazu geladen wurden; `false`, wenn ein neueres Laden ihn überholt hat.
  Future<bool> _loadAll() async {
    if (!await c.load()) return false;
    if (!mounted) return false;
    final PatientOverview? o = c.overview;
    if (o == null) return true;
    // Der Kopf ist nicht aktuell (Laden gescheitert): Seine Verletzung ist
    // unsicher, die Kacheln werden nicht dafür geladen. Der Hinweis „Nicht
    // aktuell“ steht auf der Seite, „Nochmal versuchen“ lädt neu.
    if (c.headerStale) return true;
    await _loadBoard(o);
    return true;
  }

  Future<void> _loadBoard(PatientOverview o) {
    final PatientListStatus st = statusOf(
      o.row,
      PhysioScope.of(context).clock(),
    );
    // „Gesehen“ nur, wenn Kachel 2 angezeigt wird (verbunden, aktive Verletzung).
    return board.load(
      injuryId: o.row.injuryId,
      markWarningsSeen:
          st == PatientListStatus.active && o.row.injuryId != null,
    );
  }

  /// Lädt der Kopf auf irgendeinem Weg (Hauptphysio, Patientendaten, neuer
  /// Code) eine andere aktive Verletzung als die der Kacheln, laden die
  /// Kacheln dafür neu: Der Reset greift, Altwerte bleiben nicht stehen.
  void _syncBoardToHeader() {
    if (!mounted || _board == null || !board.loadedOnce) return;
    final PatientOverview? o = c.overview;
    if (o == null || c.headerStale || c.headerLoading) return;
    if (o.row.injuryId == board.injuryId) return;
    unawaited(_loadBoard(o));
  }

  Future<void> _refresh() async {
    if (c.headerLoading) return;
    if (!await _loadAll()) return;
    // „Übersicht aktualisiert“ nur, wenn Kopf und alle Kacheln neu sind.
    if (!mounted || c.headerStale || board.hasStale || board.hasFailed) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      SP.overviewRefreshed,
      Directionality.of(context),
    );
  }

  Future<void> _history(PatientListRow row) async {
    final bool? created = await Navigator.of(context).push<bool>(
      physioRoute<bool>(
        context,
        PhysioRoutes.history(row.patientId),
        (BuildContext context) => HistoryPage(
          patientId: row.patientId,
          patientName: row.displayName,
          dataDeleted: switch (statusOf(row, PhysioScope.of(context).clock())) {
            PatientListStatus.deleting ||
            PatientListStatus.accessDeleted => true,
            _ => false,
          },
        ),
      ),
    );
    if (!mounted) return;
    _loadAll();
    if (created == true) {
      // Neue Verletzung angelegt: Fokus auf den Namen, Snackbar.
      _nameFocus.requestFocus();
      _snack?.show(const CuraSnackbarMessage(text: SP.newInjuryCreated));
    } else {
      _historyButton.requestFocus();
    }
  }

  // --- Details --------------------------------------------------------------

  OverviewEnv _env(BuildContext context, PatientOverview o) {
    final double width = MediaQuery.sizeOf(context).width;
    final bool large = physioLargeText(context);
    final bool multi = width >= CuraOverviewDim.threeColumnsFrom && !large;
    final bool tight = multi && width < CuraOverviewDim.roomyFrom;
    return OverviewEnv(
      today: LocalDay.from(PhysioScope.of(context).clock()),
      largeText: large,
      multiColumn: multi,
      padding: tight
          ? CuraOverviewDim.tilePaddingTight
          : CuraOverviewDim.tilePadding,
      activeInjuryId: o.row.injuryId,
    );
  }

  Future<void> _openDetail(BoardTile tile) async {
    final PatientOverview? o = c.overview;
    if (o == null) return;
    final OverviewEnv env = _env(context, o);
    final PatientBoardController b = board;
    if (tile == BoardTile.notes) return _openNotes(o, env);
    final (
      String title,
      Widget Function() body,
      bool planFooter,
    ) = switch (tile) {
      BoardTile.wellbeing => (
        SP.tileWellbeing,
        () => WellbeingDetail(board: b, env: env),
        false,
      ),
      BoardTile.trend => (
        SP.tilePain,
        () => PainDetail(board: b, env: env),
        false,
      ),
      BoardTile.training => (
        trainingTitle(b.training.value?.since),
        () => TrainingDetail(board: b, env: env),
        false,
      ),
      BoardTile.exercises => (
        SP.tileExercises,
        () => ExercisesDetail(board: b, env: env),
        false,
      ),
      BoardTile.plan => (
        SP.tilePhase,
        () => PhaseDetail(board: b, env: env),
        true,
      ),
      BoardTile.questions => (
        SP.tileQuestions,
        () => QuestionsDetail(board: b, env: env),
        false,
      ),
      BoardTile.notes => (SP.notesTitle, () => const SizedBox.shrink(), false),
    };
    final DetailAction? action = await showFormPanel<DetailAction>(
      context: context,
      title: title,
      subtitle: o.row.displayName,
      trigger: _tileNodes[tile],
      bodyBuilder: (BuildContext _) => body(),
      footerBuilder: planFooter && o.row.injuryId != null
          ? (BuildContext _) => const PhaseDetailFooter()
          : null,
    );
    if (action == DetailAction.editPlan && mounted) await _plan(o.row);
  }

  /// Panel „Notizen“: Feld „Neue Notiz“ und bisherige Notizen. Nach dem
  /// Speichern lädt Kachel 8 neu und zeigt die neue Notiz.
  Future<void> _openNotes(PatientOverview o, OverviewEnv env) async {
    final NoteController note = NoteController(
      PhysioScope.of(context),
      widget.patientId,
    );
    final bool large = physioLargeText(context);
    final PatientBoardController b = board;
    // Hat ein Speichern gestartet, kennt die Anzeige den Stand des Servers
    // nicht sicher (die Antwort kann verloren gegangen sein).
    bool attempted = false;
    void watch() {
      if (note.state == NoteState.saving) attempted = true;
    }

    note.addListener(watch);
    final bool? saved = await showFormPanel<bool>(
      context: context,
      title: SP.notesTitle,
      subtitle: o.row.displayName,
      trigger: _tileNodes[BoardTile.notes],
      bodyBuilder: (BuildContext _) => NotesPanelBody(
        board: b,
        env: env,
        note: note,
        guard: _guard,
        saveInBody: large,
      ),
      footerBuilder: large
          ? null
          : (BuildContext _) => NoteSaveButton(note: note),
    );
    note.removeListener(watch);
    if (!mounted) return;
    // Nach jedem Speicherversuch neu laden, auch nach einem gescheiterten:
    // Ging die Antwort verloren, steht die Notiz womöglich schon da.
    // „Nochmal versuchen“ bleibt idempotent (gleiche Notiz-ID).
    if (saved == true || attempted) {
      unawaited(b.reloadTile(BoardTile.notes));
    }
    if (saved == true) {
      _snack?.show(
        const CuraSnackbarMessage(
          text: SP.noteSaved,
          dismissOnInteraction: true,
        ),
      );
    }
  }

  // --- Anzeige --------------------------------------------------------------

  String _date(DateTime t, DateTime now) {
    final DateTime l = t.toLocal();
    return SP.dateShort(l.year, l.month, l.day, now.year);
  }

  @override
  Widget build(BuildContext context) {
    final PhysioSession session = PhysioScope.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool multi =
        width >= CuraOverviewDim.threeColumnsFrom && !physioLargeText(context);
    final ValueListenable<double>? snack = PhysioShellScope.maybeOf(context)
        ?.snackbarHeight;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[c, board, ?snack]),
      builder: (BuildContext context, _) {
        final PatientOverview? o = c.overview;
        // Solange die Snackbar steht, endet die Seite über ihr: Sie darf den
        // letzten Inhalt nicht verdecken.
        final double snackHeight = snack?.value ?? 0;
        final double bottom =
            CuraSpace.s6 +
            (snackHeight > 0
                ? snackHeight + CuraOverviewDim.snackbarClearance
                : 0);
        final Widget page = PhysioPageFrame(
          docTitle: o == null
              ? SP.docTitle(SP.listTitle)
              : SP.docTitle(o.row.displayName, SP.listTitle),
          maxWidth: multi ? null : CuraOverviewDim.singleColumnMax,
          builder: (BuildContext context, double width) =>
              NotificationListener<ScrollStartNotification>(
                onNotification: (ScrollStartNotification _) {
                  // Mit Screenreader läuft kein Timer: Die Meldung endet,
                  // sobald gescrollt wird.
                  if (MediaQuery.accessibleNavigationOf(context)) {
                    final SnackbarController? s = _snack;
                    if (s?.current?.dismissOnInteraction ?? false) {
                      s!.close(SnackbarCloseReason.dismissed);
                    }
                  }
                  return false;
                },
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(bottom: bottom),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[..._content(context, session, o, multi)],
                  ),
                ),
              ),
        );
        return PopScope(canPop: !_codeRunning(), child: page);
      },
    );
  }

  List<Widget> _content(
    BuildContext context,
    PhysioSession session,
    PatientOverview? o,
    bool multi,
  ) {
    switch (c.state) {
      case PageLoadState.initial:
      case PageLoadState.loading:
        return const <Widget>[
          PhysioBackRow(label: SP.listTitle),
          PhysioLoadingView(label: SP.patientLoading, rows: 3),
        ];
      case PageLoadState.notFound:
        return <Widget>[
          const PhysioBackRow(label: SP.listTitle),
          const PhysioHeading(title: SP.patientNotFoundTitle),
          const SizedBox(height: CuraSpace.s4),
          NoticeCard(
            kind: NoticeKind.info,
            title: SP.patientNotFoundTitle,
            message: SP.patientNotFoundBody,
            action: SecondaryButton(
              label: SP.toList,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ];
      case PageLoadState.error:
        return <Widget>[
          const PhysioBackRow(label: SP.listTitle),
          const PhysioHeading(title: SP.listTitle),
          const SizedBox(height: CuraSpace.s4),
          NoticeCard(
            kind: NoticeKind.error,
            title: SP.patientLoadFailed,
            message: '',
            action: SecondaryButton(label: SP.retry, onPressed: _loadAll),
          ),
        ];
      case PageLoadState.ready:
        return _ready(context, session, o!, multi);
    }
  }

  bool get _anyTileValue =>
      board.wellbeing.hasValue ||
      board.trend.hasValue ||
      board.training.hasValue ||
      board.exercises.hasValue ||
      board.plan.hasValue ||
      board.questions.hasValue ||
      board.notes.hasValue;

  static DateTime? _oldest(DateTime? a, DateTime? b) =>
      a == null ? b : (b == null || a.isBefore(b) ? a : b);

  List<Widget> _ready(
    BuildContext context,
    PhysioSession session,
    PatientOverview o,
    bool multi,
  ) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final PatientListRow row = o.row;
    final DateTime now = session.clock();
    final PatientListStatus st = statusOf(row, now);
    final bool active = st == PatientListStatus.active;
    final OverviewEnv env = _env(context, o);
    final OverviewMode mode = switch (st) {
      PatientListStatus.active =>
        row.injuryId == null ? OverviewMode.noInjury : OverviewMode.full,
      PatientListStatus.invitedOpen ||
      PatientListStatus.invitedExpired ||
      PatientListStatus.invitedNoCode => OverviewMode.notConnected,
      PatientListStatus.deleting ||
      PatientListStatus.accessDeleted => OverviewMode.noPatientData,
    };
    // Der Code ist bei „Eingeladen“ und „Code abgelaufen“ das Dringende.
    final bool accessFirst = mode == OverviewMode.notConnected;
    final double gap = multi && env.padding == CuraOverviewDim.tilePadding
        ? CuraOverviewDim.gap
        : CuraOverviewDim.gapTight;
    final DateTime? staleAt = _oldest(board.staleSince, c.headerStaleSince);
    final Widget access = _accessSection(context, row, st, now, t, col);
    final Widget management = _managementSection(context, row, o, t, col);
    return <Widget>[
      _topBar(context, row, multi),
      _header(context, row, o, st, active, now, multi),
      SizedBox(height: gap),
      if (accessFirst) ...<Widget>[access, SizedBox(height: gap)],
      if (staleAt != null) ...<Widget>[
        NoticeCard(
          kind: NoticeKind.stale,
          title: SP.staleTitle(
            staleAt.toLocal().hour,
            staleAt.toLocal().minute,
          ),
          message: SP.staleBody,
          action: SecondaryButton(label: SP.retry, onPressed: _refresh),
        ),
        SizedBox(height: gap),
      ],
      OverviewGrid(
        board: board,
        env: env,
        mode: mode,
        firstName: row.firstName,
        nodes: _tileNodes,
        onOpen: _openDetail,
        onRetryTile: board.reloadTile,
        onRetryAll: _refresh,
        onOpenHistory: () => _history(row),
      ),
      if (board.isLoading && !_anyTileValue)
        const Padding(
          padding: EdgeInsets.only(top: CuraSpace.s4),
          child: PhysioLoadingView(
            key: ValueKey<String>('overview-loading'),
            label: SP.overviewLoading,
            rows: 0,
          ),
        ),
      const SizedBox(height: CuraSpace.s6),
      if (multi && !accessFirst)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(flex: 2, child: management),
            SizedBox(width: gap),
            Expanded(child: access),
          ],
        )
      else ...<Widget>[
        management,
        const SizedBox(height: CuraSpace.s6),
        if (!accessFirst) access,
      ],
    ];
  }

  /// Zurück-Zeile; am Handy steht „Übersicht aktualisieren“ rechts daneben.
  Widget _topBar(BuildContext context, PatientListRow row, bool multi) => Row(
    children: <Widget>[
      const Expanded(child: PhysioBackRow(label: SP.listTitle)),
      if (!multi) _refreshButton(),
    ],
  );

  Widget _refreshButton() => _RefreshButton(
    busy: (board.isLoading && _anyTileValue) || c.headerLoading,
    onPressed: _refresh,
  );

  Widget _header(
    BuildContext context,
    PatientListRow row,
    PatientOverview o,
    PatientListStatus st,
    bool active,
    DateTime now,
    bool multi,
  ) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String? injury = row.injuryLabel == null
        ? null
        : SP.injuryWeekPhase(
            row.injuryLabel!,
            weekNumberSince(o.referenceDate, LocalDay.from(now)),
            row.phaseNumber,
          );
    final int? days = daysSinceLastAppointment(row, now);
    final TextStyle secondary = t.secondary.copyWith(color: col.text2);
    final bool hasPlan = row.injuryId != null;
    final Widget identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PhysioHeading(title: row.displayName, focusNode: _nameFocus),
        if (injury != null)
          Text(injury, style: secondary)
        else if (row.injuryId == null)
          Text(SP.noInjury, style: secondary),
        if (days != null || active)
          Text(
            days == null ? SP.noAppointment : SP.lastAppointmentLine(days),
            style: secondary,
          ),
        // Der Chip steht nur, wenn er etwas zu tun gibt („Verbunden“ steht in
        // der Karte Zugang).
        if (!active) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          PatientStatusChip(status: st),
        ],
      ],
    );
    final Widget historyButton = SecondaryButton(
      label: SP.historyTitle,
      focusNode: _historyButton,
      expand: !multi,
      onPressed: () => _history(row),
    );
    final Widget planButton = SecondaryButton(
      label: SP.editPlan,
      expand: !multi,
      onPressed: () => _plan(row),
    );
    if (multi) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: identity),
          const SizedBox(width: CuraSpace.s3),
          _refreshButton(),
          const SizedBox(width: CuraSpace.s2),
          historyButton,
          if (hasPlan) ...<Widget>[
            const SizedBox(width: CuraSpace.s2),
            planButton,
          ],
        ],
      );
    }
    final bool stacked =
        MediaQuery.sizeOf(context).width < CuraOverviewDim.buttonsStackBelow ||
        physioLargeText(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        identity,
        const SizedBox(height: CuraSpace.s3),
        if (stacked) ...<Widget>[
          historyButton,
          if (hasPlan) ...<Widget>[
            const SizedBox(height: CuraSpace.s2),
            planButton,
          ],
        ] else
          Row(
            children: <Widget>[
              Expanded(child: historyButton),
              if (hasPlan) ...<Widget>[
                const SizedBox(width: CuraSpace.s2),
                Expanded(child: planButton),
              ],
            ],
          ),
      ],
    );
  }

  Widget _managementSection(
    BuildContext context,
    PatientListRow row,
    PatientOverview o,
    CuraTypography t,
    CuraColors col,
  ) {
    final PhysioSession session = PhysioScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            SP.managementHeading,
            style: t.heading.copyWith(color: col.text1),
          ),
        ),
        const SizedBox(height: CuraSpace.s2),
        CuraCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SettingsRow(
                title: SP.rowRecord,
                value: SP.recordSummary(
                  o.treaterCount,
                  o.appointmentCount,
                  o.historyCount,
                ),
                stackLongValue: true,
                onPressed: () => _record(row),
              ),
              SettingsRow(
                title: SP.rowMainPhysio,
                value: _mainPhysioValue(row, session),
                stackLongValue: true,
                focusNode: _physioRow,
                onPressed: () => _mainPhysio(row),
              ),
              if (row.injuryId != null)
                SettingsRow(
                  title: SP.rowPatientData,
                  focusNode: _dataRow,
                  onPressed: () => _patientData(row, o),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _accessSection(
    BuildContext context,
    PatientListRow row,
    PatientListStatus st,
    DateTime now,
    CuraTypography t,
    CuraColors col,
  ) {
    final bool canRegen = canRegenerateInvitation(row.status);
    final bool regenBusy = c.regenerateState == ActionState.running;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            SP.accessHeading,
            style: t.heading.copyWith(color: col.text1),
          ),
        ),
        const SizedBox(height: CuraSpace.s2),
        CuraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                _accessText(row, st, now),
                style: t.body.copyWith(color: col.text1),
              ),
              if (canRegen) ...<Widget>[
                const SizedBox(height: CuraSpace.s3),
                SecondaryButton(
                  label: SP.regenerate,
                  focusNode: _codeButton,
                  busy: regenBusy,
                  busyStatus: SP.regenerateBusy,
                  onPressed: regenBusy ? () {} : () => _regenerate(row),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// „Anna Meyer (du)“, „Ben Ott“, „Kein Hauptphysio“. Solange der Name lädt,
  /// steht kein Wert; lässt er sich nicht laden, ein Ersatzwort.
  String? _mainPhysioValue(PatientListRow row, PhysioSession session) {
    final String? id = row.mainPhysioId;
    if (id == null) return SP.noMainPhysio;
    final PhysioProfile? me = session.profile;
    if (me != null && id == me.id) {
      return SP.physioChoice(me.displayName, true);
    }
    for (final PracticePhysio p in c.physios) {
      if (p.id == id) return p.displayName;
    }
    return switch (c.physiosState) {
      PageLoadState.initial || PageLoadState.loading => null,
      _ => SP.mainPhysioUnknown,
    };
  }

  String _accessText(PatientListRow r, PatientListStatus s, DateTime now) =>
      switch (s) {
        PatientListStatus.invitedOpen =>
          r.invitationExpiresAt == null
              ? SP.accessInvitedNoCode
              : SP.accessInvited(_date(r.invitationExpiresAt!, now)),
        PatientListStatus.invitedExpired =>
          r.invitationExpiresAt == null
              ? SP.accessInvitedNoCode
              : SP.accessExpired(_date(r.invitationExpiresAt!, now)),
        PatientListStatus.invitedNoCode => SP.accessInvitedNoCode,
        PatientListStatus.active =>
          r.boundAt == null
              ? SP.statusConnected
              : SP.accessConnected(_date(r.boundAt!, now)),
        PatientListStatus.deleting => SP.accessDeleting,
        PatientListStatus.accessDeleted => SP.accessDeleted,
      };
}

/// „Übersicht aktualisieren“ (48 dp): bei laufendem Laden ein Ring statt des
/// Symbols, der Inhalt der Kacheln bleibt stehen.
class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return CuraPressable(
      onPressed: busy ? () {} : onPressed,
      semanticLabel: busy
          ? SP.pairWords(SP.refreshOverview, SP.busyWait)
          : SP.refreshOverview,
      tooltip: SP.refreshOverview,
      builder: (BuildContext context, bool pressed) => SizedBox.square(
        dimension: CuraSize.touchTarget,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: pressed ? c.raised : null,
          ),
          child: Center(
            child: busy
                ? SizedBox.square(
                    dimension: CuraDim.progressSize,
                    child: CircularProgressIndicator(
                      strokeWidth: CuraDim.progressStroke,
                      color: c.text1,
                    ),
                  )
                : CuraIcon(CuraIcons.sync, color: c.text1),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Panel Hauptphysio
// ---------------------------------------------------------------------------

/// Wahl im Panel „Hauptphysio ändern“: gewechselt wird erst mit „Speichern“.
class _MainPhysioModel extends ChangeNotifier {
  _MainPhysioModel(this.controller, this._guard)
    : selected = controller.overview?.row.mainPhysioId {
    _guard?.register(_nothingUnsaved, isBusy: _isBusy);
  }

  final PatientPageController controller;
  final PhysioUnsavedGuard? _guard;
  late final String? _current = controller.overview?.row.mainPhysioId;

  String? selected;
  bool busy = false;
  bool failed = false;
  bool _disposed = false;

  bool _nothingUnsaved() => false;
  bool _isBusy() => busy;

  String? get current => _current;
  bool get canSave => !busy && selected != null && selected != _current;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void select(String id) {
    if (busy) return;
    selected = id;
    failed = false;
    _changed();
  }

  /// `true` nach dem Wechsel; bei einem Fehler steht die Karte im Panel.
  Future<bool> save() async {
    final String? id = selected;
    if (!canSave || id == null) return false;
    busy = true;
    failed = false;
    _changed();
    final bool ok = await controller.setMainPhysio(id);
    busy = false;
    failed = !ok;
    _changed();
    return ok;
  }

  @override
  void dispose() {
    _disposed = true;
    _guard?.unregister(_nothingUnsaved);
    super.dispose();
  }
}

Future<void> _saveMainPhysio(
  BuildContext context,
  _MainPhysioModel model,
) async {
  final NavigatorState navigator = Navigator.of(context);
  if (await model.save() && navigator.mounted) navigator.pop(true);
}

class _MainPhysioBody extends StatefulWidget {
  const _MainPhysioBody({required this.model, required this.me});

  final _MainPhysioModel model;
  final String me;

  @override
  State<_MainPhysioBody> createState() => _MainPhysioBodyState();
}

class _MainPhysioBodyState extends State<_MainPhysioBody> {
  late final Listenable _both = Listenable.merge(<Listenable>[
    widget.model,
    widget.model.controller,
  ]);

  @override
  void dispose() {
    widget.model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final _MainPhysioModel model = widget.model;
    final PatientPageController controller = model.controller;
    return ListenableBuilder(
      listenable: _both,
      builder: (BuildContext context, _) {
        final Widget list;
        switch (controller.physiosState) {
          case PageLoadState.initial:
          case PageLoadState.loading:
            list = const PhysioLoadingView(label: SP.physiosLoading, rows: 3);
          case PageLoadState.error:
          case PageLoadState.notFound:
            list = NoticeCard(
              kind: NoticeKind.error,
              title: SP.physiosFailed,
              message: '',
              action: SecondaryButton(
                label: SP.retry,
                onPressed: controller.loadPhysios,
              ),
            );
          case PageLoadState.ready:
            list = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final PracticePhysio p in controller.physios) ...<Widget>[
                  ChoiceRow(
                    title: SP.physioChoice(p.displayName, p.id == widget.me),
                    subtitle: p.id == model.current ? SP.currentMark : null,
                    selected: p.id == model.selected,
                    autofocus: p.id == model.selected,
                    onSelected: model.busy ? null : () => model.select(p.id),
                  ),
                  const SizedBox(height: CuraSpace.s2),
                ],
              ],
            );
        }
        return PopScope(
          canPop: !model.busy,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                SP.mainPhysioHint,
                style: t.secondary.copyWith(color: col.text2),
              ),
              const SizedBox(height: CuraSpace.s3),
              if (model.failed) ...<Widget>[
                NoticeCard(
                  kind: NoticeKind.error,
                  title: SP.mainPhysioFailed,
                  message: '',
                  action: SecondaryButton(
                    label: SP.retry,
                    onPressed: () => _saveMainPhysio(context, model),
                  ),
                ),
                const SizedBox(height: CuraSpace.s3),
              ],
              list,
            ],
          ),
        );
      },
    );
  }
}

/// Fester Knopf „Speichern“: aktiv, sobald eine andere Person gewählt ist.
class _MainPhysioFooter extends StatelessWidget {
  const _MainPhysioFooter({required this.model});

  final _MainPhysioModel model;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (BuildContext context, _) => PrimaryButton(
      label: SP.save,
      busy: model.busy,
      busyStatus: SP.saving,
      onPressed: model.canSave || model.busy
          ? () => _saveMainPhysio(context, model)
          : null,
    ),
  );
}

// ---------------------------------------------------------------------------
// Panel Patientendaten
// ---------------------------------------------------------------------------

class _PatientDataBody extends StatefulWidget {
  const _PatientDataBody({
    required this.controller,
    required this.overview,
    required this.today,
    this.guard,
  });

  final PatientPageController controller;
  final PatientOverview overview;
  final LocalDay today;
  final PhysioUnsavedGuard? guard;

  @override
  State<_PatientDataBody> createState() => _PatientDataBodyState();
}

class _PatientDataBodyState extends State<_PatientDataBody> {
  late final TextEditingController _last = TextEditingController(
    text: widget.overview.row.lastName ?? '',
  );
  late final TextEditingController _injury = TextEditingController(
    text: widget.overview.row.injuryLabel ?? '',
  );
  late LocalDay? _date = widget.overview.referenceDate;
  List<PatientDataIssue> _issues = const <PatientDataIssue>[];

  late final String _initialLast = widget.overview.row.lastName ?? '';
  late final String _initialInjury = widget.overview.row.injuryLabel ?? '';

  /// Speichern läuft (bis die Seite danach neu geladen ist).
  bool _busy = false;

  /// Gespeichert oder verworfen: nichts zählt mehr als ungespeichert.
  bool _closed = false;

  bool _isBusy() => _busy;
  bool _dirty() =>
      !_closed &&
      (_last.text != _initialLast ||
          _injury.text != _initialInjury ||
          _date != widget.overview.referenceDate);

  @override
  void initState() {
    super.initState();
    // Der `PopScope` hängt an den Eingaben.
    _last.addListener(_edited);
    _injury.addListener(_edited);
    widget.guard?.register(
      _dirty,
      message: SP.discardFormBody,
      isBusy: _isBusy,
    );
  }

  void _edited() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.guard?.unregister(_dirty);
    _last.dispose();
    _injury.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final LocalDay base = _date ?? widget.today;
    final DateTime? d = await showCuraDatePicker(
      context: context,
      initialDate: DateTime(base.year, base.month, base.day),
      firstDate: DateTime(widget.today.year - 20),
      lastDate: DateTime(widget.today.year + 1, 12, 31),
      currentDate: DateTime(
        widget.today.year,
        widget.today.month,
        widget.today.day,
      ),
    );
    if (d != null && mounted) {
      setState(() => _date = LocalDay(d.year, d.month, d.day));
    }
  }

  Future<void> _onPop(bool didPop) async {
    // Während des Speicherns bleibt das Panel offen: Ein Fehler steht darin.
    if (didPop || _busy) return;
    final NavigatorState navigator = Navigator.of(context);
    final bool discard = await askPhysioDiscard(
      context,
      message: SP.discardFormBody,
    );
    if (!discard || !mounted || _busy) return;
    _closed = true;
    navigator.pop();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final List<PatientDataIssue> issues = await widget.controller
        .savePatientData(
          lastName: _last.text,
          injuryLabel: _injury.text,
          referenceDate: _date,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _issues = issues;
    });
    if (issues.isEmpty && widget.controller.dataState == ActionState.done) {
      _closed = true;
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PatientPageController ctrl = widget.controller;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (BuildContext context, _) {
        final bool busy = _busy;
        final Widget form = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            CuraTextField(
              label: SP.lastNameLabel,
              controller: _last,
              readOnly: busy,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: CuraSpace.s3),
            CuraTextField(
              label: SP.injuryLabel,
              controller: _injury,
              readOnly: busy,
              textInputAction: TextInputAction.next,
            ),
            if (_issues.contains(PatientDataIssue.injuryLabelRequired))
              const FieldHint(text: SP.injuryRequired),
            const SizedBox(height: CuraSpace.s3),
            SettingsRow(
              title: SP.referenceDateLabel,
              value: _date == null
                  ? null
                  : SP.dateShort(
                      _date!.year,
                      _date!.month,
                      _date!.day,
                      widget.today.year,
                    ),
              stackLongValue: true,
              onPressed: busy ? null : _pick,
            ),
            const ReferenceDateHint(),
            if (_issues.contains(PatientDataIssue.referenceDateRequired))
              const FieldHint(text: SP.dateRequired),
            if (ctrl.dataState == ActionState.failed) ...<Widget>[
              const SizedBox(height: CuraSpace.s3),
              const NoticeCard(
                kind: NoticeKind.error,
                title: SP.patientDataFailed,
                message: '',
              ),
            ],
            const SizedBox(height: CuraSpace.s4),
            PrimaryButton(
              label: SP.save,
              busy: busy,
              busyStatus: SP.saving,
              onPressed: busy ? () {} : _save,
            ),
            const SizedBox(height: CuraSpace.s4),
          ],
        );
        return PopScope<Object?>(
          canPop: !busy && !_dirty(),
          onPopInvokedWithResult: (bool didPop, Object? _) => _onPop(didPop),
          child: form,
        );
      },
    );
  }
}
