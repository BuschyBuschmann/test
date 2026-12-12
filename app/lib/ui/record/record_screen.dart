// `RecordScreen` „Mein Plan und meine Verletzung“ (F2-4b3 B3-4; Plan 9 „Akte“,
// B3-A1 bis B3-A13; Design-Brief v3 5.1, 7.12, 8; Ergänzung v2-E2 A7 bis A9):
// die Akte des Backend-Modus als **Vollbild-Route ohne Leiste** (R2) mit Zurück
// (48 dp, Anfangsfokus). Sie wird nur mit Sitzung gebaut (Profil → Zeile); im
// Demo-Modus gibt es sie nicht.
//
// Vier Karten in dieser Reihenfolge (V2-96):
// 1. „Verletzung und Plan“: Verletzung, „Woche N · Phase P · Titel“, Plan-
//    Überblick (`RecordPhaseRow`, ▶ **und** „aktuell“), „Zuletzt von deinem
//    Physio geändert: <Datum>“. Ohne Plan steht statt des Überblicks die
//    `PlanPendingCard` (eigene Karte unter Karte 1); die Karten 2 bis 4 bleiben.
// 2. „Behandler“ (`RecordTreaterRow`, Kontakt als Text).
// 3. „Termine“: „Kommende“ (aufsteigend) und „Vergangene“ (absteigend) aus
//    `BackendSession.appointmentEntries` (Framework plus Warteschlange), eigene
//    Termine mit Bearbeiten-Knopf und `StatusChip`, „Termin hinzufügen“.
// 4. „Krankengeschichte“ (nur lesen, absteigend).
//
// Zustände: Laden (`RecordLoadingView`), Fehler ohne Zwischenspeicher
// (`PathErrorView`, Fokus auf der Karte, „Nochmal versuchen“), „Nicht aktuell“
// (`StaleNotice` unter dem Kopf; der Inhalt steht sofort da), leer je Karte.
//
// Schreiben (B3-A5, B3-A6, B3-A11): „Termin hinzufügen“ und Bearbeiten öffnen
// das `AppointmentSheet`; Speichern und Löschen laufen über
// `BackendSession.saveOwnAppointment` bzw. `deleteOwnAppointment` (Tor
// `canWrite` zuerst, nichts anderes ruft die Warteschlange). Ist das Tor zu
// („Alles löschen“, `dataGone`, gelöste Bindung, Neubindung), sind „Termin
// hinzufügen“ und Bearbeiten deaktiviert. Nach dem Speichern bzw. Löschen
// bestätigen Snackbar (ohne „Rückgängig“, R8) und Ansage; sie erscheinen nur,
// wenn die Sitzung den Schritt wirklich angewendet hat. Der Fokus kehrt auf den
// Auslöser zurück (nach dem Löschen auf „Termin hinzufügen“).
//
// Datenschutz (B3-A16): Titel, Orte und Einträge stehen nur in den Zeilen,
// nicht in Ansagen, Logs oder Fehlermeldungen.
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/framework.dart';
import '../../logic/record_view.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../theme/tokens.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';
import '../components/cura_icon_button.dart';
import '../components/cura_snackbar.dart';
import '../components/page_header.dart';
import '../components/plan_pending_card.dart';
import '../components/plan_refresh.dart';
import '../components/probe_keys.dart';
import '../components/screen_frame.dart';
import '../components/stale_notice.dart';
import '../path/path_error_view.dart';
import 'appointment_sheet.dart';
import 'record_appointment_row.dart';
import 'record_history_row.dart';
import 'record_loading_view.dart';
import 'record_phase_row.dart';
import 'record_treater_row.dart';

class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  final SnackbarController _snackbar = SnackbarController();

  /// Gemessene Höhe der sichtbaren Snackbar: die Scroll-Reserve rechnet damit,
  /// damit sie den letzten Eintrag nie überdeckt.
  final ValueNotifier<double> _snackHeight = ValueNotifier<double>(0);
  final FocusNode _addFocus = FocusNode(debugLabel: 'Akte: Termin hinzufügen');
  final FocusNode _errorFocus = FocusNode(debugLabel: 'Akte: Fehler');
  final Map<String, FocusNode> _editFocus = <String, FocusNode>{};
  bool _sheetOpen = false;
  FrameworkStatus? _lastStatus;

  @override
  void initState() {
    super.initState();
    // Nach dem ersten Bau: das Laden meldet der Sitzung Zustandswechsel, die
    // nie mitten im Bauen auftreten dürfen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final FrameworkStatus? status = SessionScope.maybeOf(context)
        ?.frameworkStatus;
    // Fehler ohne Zwischenspeicher: der Fokus geht auf die Karte (A9).
    if (status == FrameworkStatus.error && _lastStatus != status) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && (_errorFocus.context?.mounted ?? false)) {
          _errorFocus.requestFocus();
        }
      });
    }
    _lastStatus = status;
  }

  @override
  void dispose() {
    _snackbar.dispose();
    _snackHeight.dispose();
    _addFocus.dispose();
    _errorFocus.dispose();
    for (final FocusNode n in _editFocus.values) {
      n.dispose();
    }
    super.dispose();
  }

  AppController get _controller =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  FocusNode _editNode(String id) =>
      _editFocus.putIfAbsent(id, () => FocusNode(debugLabel: 'Akte: Termin'));

  // -------------------------------------------------------------------------
  // Laden
  // -------------------------------------------------------------------------

  /// Wie beim Öffnen von „Heute“ (`SessionTodaySource`): steht der Plan da,
  /// lädt die Sitzung still neu (der Stand bleibt sichtbar), sonst beginnt ein
  /// Laden.
  void _prepare() {
    if (!mounted) return;
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    if (session.isFrameworkReady) {
      session.refreshInBackground();
    } else {
      unawaited(_retry(session));
    }
  }

  Future<void> _retry(BackendSession session) async {
    try {
      await session.retryFramework();
    } on Object catch (e) {
      // Ohne Inhalt der Antwort; der Zustand steht in der Sitzung.
      debugPrint('Akte nicht geladen: ${e.runtimeType}');
    }
  }

  // -------------------------------------------------------------------------
  // Termine schreiben
  // -------------------------------------------------------------------------

  Future<AppointmentWrite> _save(
    BackendSession session,
    AppointmentDraft draft,
    String? id,
  ) async {
    try {
      return await session.saveOwnAppointment(draft, id: id);
    } on Object catch (e) {
      debugPrint('Termin nicht gespeichert: ${e.runtimeType}');
      return const AppointmentWrite(PlanWrite.unchanged);
    }
  }

  Future<PlanWrite> _delete(BackendSession session, String id) async {
    try {
      return await session.deleteOwnAppointment(id);
    } on Object catch (e) {
      debugPrint('Termin nicht gelöscht: ${e.runtimeType}');
      return PlanWrite.unchanged;
    }
  }

  /// Öffnet das Sheet (neu oder [existing] ändern). Das Tor wird hier und in
  /// der Sitzung geprüft; die Rückmeldung (Snackbar, Ansage) folgt nur, wenn
  /// die Sitzung den Schritt angewendet hat.
  Future<void> _openSheet({Appointment? existing}) async {
    if (_sheetOpen) return;
    final BackendSession? session = SessionScope.read(context);
    if (session == null || !session.canWrite) return;
    _sheetOpen = true;
    final FocusNode trigger = existing == null
        ? _addFocus
        : _editNode(existing.id);
    Future<AppointmentWrite>? saving;
    Future<PlanWrite>? deleting;
    final Route<AppointmentSheetResult> route = AppointmentSheet.route(
      context,
      today: _controller.today,
      appointment: existing,
      onSave: (AppointmentDraft draft) {
        saving = _save(session, draft, existing?.id);
      },
      onDelete: existing == null
          ? null
          : () {
              deleting = _delete(session, existing.id);
            },
    );
    final AppointmentSheetResult? result = await Navigator.of(context)
        .push<AppointmentSheetResult>(route);
    _sheetOpen = false;
    if (!mounted) return;
    String? snack;
    String? announcement;
    switch (result) {
      case AppointmentSheetResult.saved:
        final AppointmentWrite? w = await saving;
        if (w?.write == PlanWrite.applied) {
          snack = S.appointmentSavedSnackbar;
          announcement = S.appointmentSavedAnnouncement;
        }
      case AppointmentSheetResult.deleted:
        final PlanWrite? w = await deleting;
        if (w == PlanWrite.applied) {
          snack = S.appointmentDeletedSnackbar;
          announcement = S.appointmentDeletedAnnouncement;
        }
      case null:
        break;
    }
    if (!mounted) return;
    // Nach dem Löschen ist die Zeile weg: der Fokus geht auf „Termin
    // hinzufügen“.
    final FocusNode target = result == AppointmentSheetResult.deleted
        ? _addFocus
        : trigger;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (target.context?.mounted ?? false) {
        target.requestFocus();
      } else if (_addFocus.context?.mounted ?? false) {
        _addFocus.requestFocus();
      }
    });
    if (snack != null && announcement != null) {
      _snackbar.show(
        CuraSnackbarMessage(text: snack, duration: SnackbarTokens.medium),
      );
      SemanticsService.sendAnnouncement(
        View.of(context),
        announcement,
        Directionality.of(context),
      );
    }
  }

  // -------------------------------------------------------------------------
  // Bau
  // -------------------------------------------------------------------------

  /// Zurück (48 dp, Anfangsfokus), darunter der Titel (ohne Untertitel: die
  /// Karte „Verletzung und Plan“ nennt Verletzung, Woche und Phase). Bei
  /// großer Schrift läuft der Titel mit dem Inhalt; der Zurück-Knopf bleibt
  /// stehen.
  Widget _backRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CuraSpace.s2,
        CuraSpace.s2,
        CuraSpace.pageMargin,
        0,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: CuraIconButton(
          icon: CuraIcons.arrowLeft,
          tooltip: S.back,
          autofocus: true,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }

  Widget _title() => const Padding(
    padding: EdgeInsets.only(left: CuraSpace.s2),
    child: PageHeader(title: S.recordTitle),
  );

  Widget _heading(BuildContext context, String text, {int level = 2}) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    // Gruppen (Ebene 3) sind leiser als die Zeilentitel darunter.
    final TextStyle style = level == 2
        ? t.heading.copyWith(color: c.text1)
        : t.secondary.copyWith(color: c.text2);
    return Semantics(
      container: true,
      header: true,
      headingLevel: level,
      child: Text(text, style: style),
    );
  }

  Widget _card(BuildContext context, String title, List<Widget> children) {
    return CuraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _heading(context, title),
          const SizedBox(height: CuraSpace.s2),
          ...children,
        ],
      ),
    );
  }

  /// Zeilen getrennt durch Haarlinien, als Liste für den Screenreader.
  Widget _list(BuildContext context, List<Widget> rows) {
    final CuraColors c = CuraColors.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0)
              SizedBox(
                height: CuraSize.hairline,
                child: ColoredBox(color: c.hair),
              ),
            rows[i],
          ],
        ],
      ),
    );
  }

  Widget _emptyText(BuildContext context, String text) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
      child: Text(text, style: t.body.copyWith(color: c.text2)),
    );
  }

  List<Widget> _overviewCard(
    BuildContext context,
    RecordOverview o,
    BackendSession session,
  ) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String injury = o.injuryLabel?.trim() ?? '';
    final String? phaseTitle = o.phaseTitle;
    final String phaseLine = phaseTitle == null || phaseTitle.trim().isEmpty
        ? S.phaseLineNoInjury(o.phase)
        : S.phaseLine(o.phase, phaseTitle);
    // Ohne Verletzungsdatum gibt es keine „Woche N“.
    final String stage = o.week > 0
        ? S.labelWithMeta(S.weekTitle(o.week), phaseLine)
        : phaseLine;
    final String? updated = o.planUpdatedText;
    final List<Widget> children = <Widget>[
      if (injury.isEmpty)
        _emptyText(context, S.recordNoInjury)
      else
        Padding(
          padding: const EdgeInsets.symmetric(vertical: CuraSpace.s1),
          child: Text(injury, style: t.title.copyWith(color: c.text1)),
        ),
      if (o.hasPlan) ...<Widget>[
        Text(stage, style: t.body.copyWith(color: c.text2)),
        const SizedBox(height: CuraSpace.s2),
        _list(context, <Widget>[
          for (final PlanPhaseLine line in o.phaseLines)
            RecordPhaseRow(
              key: ValueKey<String>('phase:${line.phaseId}'),
              line: line,
            ),
        ]),
        if (updated != null) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          Text(updated, style: t.secondary.copyWith(color: c.text2)),
        ],
      ],
    ];
    return <Widget>[
      _card(context, S.recordCardPlan, children),
      if (!o.hasPlan)
        PlanPendingCard(
          body: S.recordPlanPendingBody,
          onRefresh: () => refreshPlan(session),
        ),
    ];
  }

  Widget _treatersCard(BuildContext context, Framework fw) {
    return _card(context, S.recordCardTreaters, <Widget>[
      if (fw.treaters.isEmpty)
        _emptyText(context, S.recordNoTreaters)
      else
        _list(context, <Widget>[
          for (final Treater t in fw.treaters)
            RecordTreaterRow(
              key: ValueKey<String>('treater:${t.id}'),
              treater: t,
            ),
        ]),
    ]);
  }

  Widget _group(
    BuildContext context,
    String title,
    List<AppointmentEntry> entries,
    bool canWrite,
    int currentYear,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(
            top: CuraSpace.s4,
            bottom: CuraSpace.s1,
          ),
          child: _heading(context, title, level: 3),
        ),
        _list(context, <Widget>[
          for (final AppointmentEntry e in entries)
            RecordAppointmentRow(
              key: ValueKey<String>('appointment:${e.appointment.id}'),
              entry: e,
              currentYear: currentYear,
              editFocusNode: e.appointment.isOwn
                  ? _editNode(e.appointment.id)
                  : null,
              onEdit: canWrite
                  ? () => unawaited(_openSheet(existing: e.appointment))
                  : null,
            ),
        ]),
      ],
    );
  }

  Widget _appointmentsCard(
    BuildContext context,
    BackendSession session,
    bool canWrite,
  ) {
    final AppointmentGroups groups = groupAppointments(
      session.appointmentEntries(),
      session.clock(),
    );
    final int year = session.clock().toLocal().year;
    return _card(context, S.recordCardAppointments, <Widget>[
      if (groups.isEmpty)
        _emptyText(context, S.recordNoAppointments)
      else ...<Widget>[
        if (groups.upcoming.isNotEmpty)
          _group(context, S.recordUpcoming, groups.upcoming, canWrite, year),
        if (groups.past.isNotEmpty)
          _group(context, S.recordPast, groups.past, canWrite, year),
      ],
      const SizedBox(height: CuraSpace.s3),
      SecondaryButton(
        label: S.appointmentAdd,
        icon: CuraIcons.plus,
        focusNode: _addFocus,
        quietWhenDisabled: true,
        onPressed: canWrite ? () => unawaited(_openSheet()) : null,
      ),
    ]);
  }

  Widget _historyCard(BuildContext context, Framework fw) {
    final List<HistoryEntry> entries = sortedHistory(fw.history);
    return _card(context, S.recordCardHistory, <Widget>[
      if (entries.isEmpty)
        _emptyText(context, S.recordNoHistory)
      else
        _list(context, <Widget>[
          for (final HistoryEntry h in entries)
            RecordHistoryRow(
              key: ValueKey<String>('history:${h.id}'),
              entry: h,
            ),
        ]),
    ]);
  }

  /// Ab dieser Schrift läuft der Titel mit dem Inhalt (nur Zurück bleibt fest).
  static bool _along(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
      CuraSize.textScaleScrollAlong;

  /// Fester Kopf: Zurück und Titel stehen zusammen unter dem Marker `header`
  /// (der Zurück-Pfeil gehört zum Kopf und liegt nicht „unter“ ihm).
  Widget _header(BuildContext context) => KeyedSubtree(
    key: ProbeKeys.header,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[_backRow(context), _title()],
    ),
  );

  Widget _ready(
    BuildContext context,
    BackendSession session,
    Framework fw,
    RecordOverview overview,
  ) {
    final bool along = _along(context);
    final bool canWrite = session.canWrite;
    final List<Widget> blocks = <Widget>[
      if (session.frameworkStale)
        StaleNotice(
          savedAt: session.frameworkLoadedAt ?? session.clock(),
          clock: session.clock,
          onRefresh: () => refreshPlan(session),
        ),
      ..._overviewCard(context, overview, session),
      _treatersCard(context, fw),
      _appointmentsCard(context, session, canWrite),
      _historyCard(context, fw),
    ];
    final Widget title = KeyedSubtree(
      key: ProbeKeys.scrollHeader,
      child: _title(),
    );
    final Widget content = ValueListenableBuilder<double>(
      valueListenable: _snackHeight,
      builder: (BuildContext context, double snack, Widget? _) {
        return SingleChildScrollView(
          key: ProbeKeys.scroll,
          padding: EdgeInsets.fromLTRB(
            CuraSpace.pageMargin,
            CuraSpace.s2,
            CuraSpace.pageMargin,
            CuraSpace.pageMargin +
                (snack > 0 ? CuraSpace.snackbarGap + snack : 0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (along) title,
              if (along) const SizedBox(height: CuraSpace.s2),
              for (int i = 0; i < blocks.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: CuraSpace.s3),
                blocks[i],
              ],
            ],
          ),
        );
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (along) _backRow(context) else _header(context),
        Expanded(child: content),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Abhängigkeit vom Controller: „Alles löschen“ und `dataGone` schließen das
    // Schreibtor und werden hier sichtbar.
    AppScope.of(context);
    final BackendSession? session = SessionScope.maybeOf(context);
    final Framework? fw = session?.framework;
    final Widget body;
    if (session == null) {
      // Nie erreichbar (die Route gibt es nur im Backend-Modus).
      body = const SizedBox.shrink();
    } else if (fw != null) {
      body = _ready(
        context,
        session,
        fw,
        RecordOverview.from(fw, session.derivedPath()),
      );
    } else if (session.frameworkStatus == FrameworkStatus.error) {
      // Bei großer Schrift entfällt der Titel: er schöbe den Knopf aus dem Bild
      // (320 × 568 bei 200 %), und die Karte nennt die Akte selbst.
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_along(context))
            // Der sichtbare Titel entfällt; die Überschrift Ebene 1 bleibt für
            // den Screenreader (unsichtbar, 1 × 1 dp).
            KeyedSubtree(
              key: ProbeKeys.header,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _backRow(context),
                  // Fläche 1 × 1 dp, aber Höhe 0 im Layout (keine Verschiebung):
                  // ein Knoten ohne Fläche fiele aus dem Semantikbaum.
                  SizedBox(
                    height: 0,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned(
                          left: 0,
                          top: 0,
                          width: CuraSize.hairline,
                          height: CuraSize.hairline,
                          child: Semantics(
                            container: true,
                            header: true,
                            headingLevel: 1,
                            label: S.recordTitle,
                            child: const SizedBox.shrink(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            _header(context),
          Expanded(
            child: Focus(
              focusNode: _errorFocus,
              child: PathErrorView(
                message: S.recordLoadError,
                onRetry: () => unawaited(_retry(session)),
              ),
            ),
          ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _header(context),
          const Expanded(child: RecordLoadingView()),
        ],
      );
    }
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    return ScreenFrame(
      overlays: <Widget>[
        Positioned.fill(
          child: SnackbarHost(
            controller: _snackbar,
            onHeightChanged: (double h) => _snackHeight.value = h,
            bottomOffset: bottomInset + CuraSpace.snackbarGap,
          ),
        ),
      ],
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[Expanded(child: body)],
        ),
      ),
    );
  }
}
