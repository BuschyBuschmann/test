// Akte-Pflege (Ergänzung 6, 10; Plan F2-7d2): Behandler, Termine und
// Krankengeschichte eines Patienten. Die Seite liest über den
// `RecordController`, Eingaben laufen über `FormPanel` (Sheet am Handy,
// Seitenpanel am Rechner, siehe `record_forms.dart`). Termine anderer Autoren
// (anderer Physio, Patient, Beispiel) sind nur lesbar. Nach einer
// Terminänderung lädt die Patientenliste neu („Letzter Termin“).
//
// Aufbau: ab 1024 dp und unter 130 % Schrift zwei Spalten (links Termine und
// Behandler, rechts Krankengeschichte), sonst eine Spalte in der Reihenfolge
// Behandler, Termine, Krankengeschichte.
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show PhysioAppointment;
import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart' show LocalDay;
import '../../logic/framework.dart' show HistoryEntry, Treater;
import '../../logic/physio_error_kind.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_card.dart';
import '../../ui/components/cura_snackbar.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/notice_card.dart';
import '../shell/physio_chrome.dart';
import '../shell/placeholder_pages.dart' show PhysioBackRow;
import '../state/physio_scope.dart';
import '../state/record_controller.dart';
import 'record_forms.dart';
import 'record_rows.dart';

class RecordPage extends StatefulWidget {
  const RecordPage({
    super.key,
    required this.patientId,
    required this.backLabel,
  });

  final String patientId;

  /// Name des Patienten: Rückzeile, Untertitel und Dokumenttitel.
  final String backLabel;

  @override
  State<RecordPage> createState() => _RecordPageState();
}

enum _Section { treaters, appointments, history }

class _RecordPageState extends State<RecordPage> {
  RecordController? _c;
  bool _showAllPast = false;
  final Map<String, FocusNode> _rowNodes = <String, FocusNode>{};
  final Map<_Section, FocusNode> _addNodes = <_Section, FocusNode>{
    for (final _Section s in _Section.values)
      s: FocusNode(debugLabel: 'Hinzufügen ${s.name}'),
  };
  final Map<_Section, FocusNode> _headNodes = <_Section, FocusNode>{
    for (final _Section s in _Section.values)
      s: FocusNode(debugLabel: 'Karte ${s.name}'),
  };

  RecordController get c => _c!;

  SnackbarController? get _snack =>
      PhysioShellScope.maybeOf(context)?.snackbars;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null) return;
    _c = RecordController(PhysioScope.of(context), widget.patientId)..load();
  }

  @override
  void dispose() {
    _c?.dispose();
    for (final FocusNode n in <FocusNode>[
      ..._rowNodes.values,
      ..._addNodes.values,
      ..._headNodes.values,
    ]) {
      n.dispose();
    }
    super.dispose();
  }

  FocusNode _rowNode(String key) =>
      _rowNodes.putIfAbsent(key, () => FocusNode(debugLabel: key));

  LocalDay get _today => LocalDay.from(PhysioScope.of(context).clock());

  // --- Formulare --------------------------------------------------------------

  Set<String> _ids(_Section s) => switch (s) {
    _Section.treaters => <String>{
      for (final Treater t in c.record.treaters) 't:${t.id}',
    },
    _Section.appointments => <String>{
      for (final PhysioAppointment a in c.record.appointments) 'a:${a.id}',
    },
    _Section.history => <String>{
      for (final HistoryEntry h in c.record.history) 'h:${h.id}',
    },
  };

  Future<void> _open(
    RecordFormModel model, {
    required _Section section,
    required String title,
    required FocusNode trigger,
  }) async {
    final Set<String> before = _ids(section);
    final RecordFormOutcome? outcome = await showFormPanel<RecordFormOutcome>(
      context: context,
      title: title,
      trigger: trigger,
      bodyBuilder: (BuildContext _) => RecordFormBody(model: model),
      footerBuilder: (BuildContext _) => RecordFormFooter(model: model),
    );
    if (!mounted) return;
    if (outcome == null) {
      // Ohne Speichern geschlossen: ein neuer Eintrag bekommt später eine
      // neue ID.
      if (!model.isEdit) c.forgetPendingNew();
      return;
    }
    if (section == _Section.appointments) {
      // „Letzter Termin“ der Liste hängt an den Terminen.
      PhysioScope.of(context).patients.load();
    }
    if (outcome == RecordFormOutcome.saved) {
      _snack?.show(const CuraSnackbarMessage(text: SP.recordSaved));
      final Set<String> added = _ids(section).difference(before);
      final FocusNode node = added.isNotEmpty ? _rowNode(added.first) : trigger;
      _reveal(node);
    } else {
      _snack?.show(const CuraSnackbarMessage(text: SP.recordDeleted));
      _reveal(_headNodes[section]!);
    }
  }

  void _reveal(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !node.canRequestFocus) return;
      node.requestFocus();
      final BuildContext? ctx = node.context;
      if (ctx != null) Scrollable.ensureVisible(ctx);
    });
  }

  PhysioUnsavedGuard? get _guard => PhysioShellScope.maybeOf(context)?.guard;

  void _editTreater(Treater? t) => _open(
    TreaterFormModel(c, _guard, existing: t),
    section: _Section.treaters,
    title: SP.treaterPanelTitle,
    trigger: t == null ? _addNodes[_Section.treaters]! : _rowNode('t:${t.id}'),
  );

  void _editAppointment(PhysioAppointment? a) => _open(
    AppointmentFormModel(
      c,
      _guard,
      treaters: c.record.treaters,
      today: _today,
      existing: a,
    ),
    section: _Section.appointments,
    title: SP.appointmentPanelTitle,
    trigger: a == null
        ? _addNodes[_Section.appointments]!
        : _rowNode('a:${a.id}'),
  );

  void _editHistory(HistoryEntry? h) => _open(
    HistoryFormModel(c, _guard, today: _today, existing: h),
    section: _Section.history,
    title: SP.historyPanelTitle,
    trigger: h == null ? _addNodes[_Section.history]! : _rowNode('h:${h.id}'),
  );

  // --- Bau --------------------------------------------------------------------

  bool _twoColumns(BuildContext context) =>
      PhysioShellScope.wideOf(context) &&
      MediaQuery.sizeOf(context).width >= CuraPhysioDim.tableFromWidth &&
      !physioLargeText(context);

  @override
  Widget build(BuildContext context) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ListenableBuilder(
      listenable: c,
      builder: (BuildContext context, _) => PhysioPageFrame(
        docTitle: SP.docTitle(SP.recordTitle, widget.backLabel),
        builder: (BuildContext context, double width) => SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: CuraSpace.s6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PhysioBackRow(label: widget.backLabel),
              const PhysioHeading(title: SP.recordTitle),
              Text(widget.backLabel, style: t.body.copyWith(color: col.text2)),
              const SizedBox(height: CuraSpace.s4),
              ..._content(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    switch (c.state) {
      case RecordLoadState.initial:
      case RecordLoadState.loading:
        return const <Widget>[
          PhysioLoadingView(label: SP.recordLoading, rows: 3),
        ];
      case RecordLoadState.error:
        final bool offline = _c!.error == PhysioErrorKind.offline;
        return <Widget>[
          NoticeCard(
            kind: NoticeKind.error,
            icon: offline ? CuraIcons.wifiOff : null,
            title: offline ? SP.offlineTitle : SP.recordLoadFailed,
            message: offline ? SP.listOfflineBody : '',
            action: SecondaryButton(label: SP.retry, onPressed: c.load),
          ),
        ];
      case RecordLoadState.ready:
        final Widget treaters = _treatersCard(context);
        final Widget appointments = _appointmentsCard(context);
        final Widget history = _historyCard(context);
        const SizedBox gap = SizedBox(height: CuraSpace.s4);
        if (_twoColumns(context)) {
          return <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[appointments, gap, treaters],
                  ),
                ),
                const SizedBox(width: CuraSpace.s6),
                Expanded(child: history),
              ],
            ),
          ];
        }
        return <Widget>[treaters, gap, appointments, gap, history];
    }
  }

  /// Karte mit Überschrift Ebene 2, Zeilen und „… hinzufügen“.
  Widget _card({
    required _Section section,
    required String heading,
    required List<Widget> rows,
    required String addLabel,
    required VoidCallback onAdd,
    required String empty,
  }) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Focus(
            focusNode: _headNodes[section],
            skipTraversal: true,
            child: Semantics(
              header: true,
              child: Text(heading, style: t.heading.copyWith(color: col.text1)),
            ),
          ),
          const SizedBox(height: CuraSpace.s2),
          if (rows.isEmpty)
            NoticeCard(kind: NoticeKind.info, message: empty)
          else
            ..._separated(rows, col),
          const SizedBox(height: CuraSpace.s3),
          SecondaryButton(
            label: addLabel,
            icon: CuraIcons.plus,
            focusNode: _addNodes[section],
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }

  List<Widget> _separated(List<Widget> rows, CuraColors col) => <Widget>[
    for (int i = 0; i < rows.length; i++) ...<Widget>[
      if (i > 0)
        SizedBox(
          height: CuraSize.hairline,
          child: ColoredBox(color: col.hair),
        ),
      rows[i],
    ],
  ];

  Widget _treatersCard(BuildContext context) => _card(
    section: _Section.treaters,
    heading: SP.treatersHeading,
    addLabel: SP.addTreater,
    empty: SP.emptyTreaters,
    onAdd: () => _editTreater(null),
    rows: <Widget>[
      for (final Treater t in c.record.treaters)
        TreaterRow(
          key: ValueKey<String>('t:${t.id}'),
          treater: t,
          editNode: _rowNode('t:${t.id}'),
          onEdit: () => _editTreater(t),
        ),
    ],
  );

  Widget _historyCard(BuildContext context) => _card(
    section: _Section.history,
    heading: SP.historyHeading,
    addLabel: SP.addHistory,
    empty: SP.emptyHistory,
    onAdd: () => _editHistory(null),
    rows: <Widget>[
      for (final HistoryEntry h in c.record.history)
        HistoryRow(
          key: ValueKey<String>('h:${h.id}'),
          entry: h,
          today: _today,
          editNode: _rowNode('h:${h.id}'),
          onEdit: () => _editHistory(h),
        ),
    ],
  );

  Widget _appointmentRow(PhysioAppointment a) {
    String? treaterName;
    for (final Treater t in c.record.treaters) {
      if (t.id == a.treaterId) treaterName = t.name;
    }
    final bool editable = c.canEditAppointment(a);
    return AppointmentRow(
      key: ValueKey<String>('a:${a.id}'),
      appointment: a,
      today: _today,
      treaterName: treaterName,
      editable: editable,
      editNode: _rowNode('a:${a.id}'),
      onEdit: editable ? () => _editAppointment(a) : null,
    );
  }

  Widget _appointmentsCard(BuildContext context) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final DateTime now = PhysioScope.of(context).clock();
    final List<PhysioAppointment> all = c.record.appointments;
    final List<PhysioAppointment> upcoming = <PhysioAppointment>[
      for (final PhysioAppointment a in all)
        if (!a.startsAt.isBefore(now)) a,
    ];
    final List<PhysioAppointment> past = <PhysioAppointment>[
      for (final PhysioAppointment a in all.reversed)
        if (a.startsAt.isBefore(now)) a,
    ];
    final bool collapsed =
        !_showAllPast && past.length > CuraPhysioDim.recordPastVisible;
    final List<PhysioAppointment> shownPast = collapsed
        ? past.take(CuraPhysioDim.recordPastVisible).toList()
        : past;
    Widget group(String label, List<PhysioAppointment> list) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: CuraSpace.s2),
          child: Semantics(
            header: true,
            child: Text(label, style: t.secondary.copyWith(color: col.text2)),
          ),
        ),
        ..._separated(<Widget>[for (final a in list) _appointmentRow(a)], col),
      ],
    );
    final List<Widget> rows = <Widget>[
      if (upcoming.isNotEmpty) group(SP.groupUpcoming, upcoming),
      if (past.isNotEmpty) group(SP.groupPast, shownPast),
      if (collapsed)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CuraTextButton(
            label: SP.showAll,
            flushStart: true,
            onPressed: () => setState(() => _showAllPast = true),
          ),
        ),
    ];
    return _card(
      section: _Section.appointments,
      heading: SP.appointmentsHeading,
      addLabel: SP.addAppointment,
      empty: SP.emptyAppointments,
      onAdd: () => _editAppointment(null),
      // Gruppen bringen ihre Trennlinien selbst mit.
      rows: rows.isEmpty ? const <Widget>[] : <Widget>[_Stack(rows)],
    );
  }
}

class _Stack extends StatelessWidget {
  const _Stack(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}
