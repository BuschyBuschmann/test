// Patientenliste (Ergänzung 6, 6): Reiter „Meine Patienten“ · „Praxis“, Suche,
// Zeilen mit Warnmarker und Einladungschips, Aktualisieren, alle Zustände.
// Ab 1024 dp (und genug Inhaltsbreite, Schrift unter 130 %) als Tabelle, sonst
// als Zeilen. „Neuer Patient“ öffnet die Seite aus `invite/`.
import 'dart:async';

import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show PracticePhysio;
import '../../l10n/strings_physio_de.dart';
import '../../logic/physio_error_kind.dart';
import '../../logic/physio_patient_list.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_icon_button.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/patient_row.dart';
import '../../ui/components/segmented.dart';
import '../../ui/components/warn_marker.dart';
import '../invite/new_patient_page.dart';
import '../shell/physio_chrome.dart';
import '../shell/physio_routes.dart';
import '../state/patient_list_controller.dart';
import '../state/physio_scope.dart';
import '../state/physio_session.dart';
import 'patient_page.dart';
import 'patient_status_chip.dart';

class PatientListPage extends StatefulWidget {
  const PatientListPage({super.key});

  @override
  State<PatientListPage> createState() => _PatientListPageState();
}

class _PatientListPageState extends State<PatientListPage> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchNode = FocusNode(debugLabel: 'Patientensuche');
  Timer? _announce;
  Map<String, String> _physios = const <String, String>{};
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final PhysioSession session = PhysioScope.of(context);
    final PatientListController list = session.patients;
    _search.text = list.query;
    if (list.state == ListLoadState.initial) list.load();
    _loadPhysios(session);
  }

  Future<void> _loadPhysios(PhysioSession session) async {
    try {
      final List<PracticePhysio> all = await session.run(
        (b) => b.loadPracticePhysios(),
      );
      if (!mounted) return;
      setState(
        () => _physios = <String, String>{
          for (final PracticePhysio p in all) p.id: p.displayName,
        },
      );
    } on Object {
      // Ohne Namen entfällt nur die Zeile „Hauptphysio“ (kein eigener Fehler).
    }
  }

  @override
  void dispose() {
    _announce?.cancel();
    _search.dispose();
    _searchNode.dispose();
    super.dispose();
  }

  void _onQuery(PatientListController list, String q) {
    list.setQuery(q);
    _announce?.cancel();
    _announce = Timer(CuraPhysioDim.searchAnnounceDelay, () {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        SP.resultCount(list.visibleRows.length),
        Directionality.of(context),
      );
    });
  }

  void _clearSearch(PatientListController list) {
    _search.clear();
    list.setQuery('');
    _searchNode.requestFocus();
  }

  void _open(PatientListRow row) {
    Navigator.of(context).push<void>(
      physioRoute<void>(
        context,
        PhysioRoutes.patient(row.patientId),
        (BuildContext context) => PatientPage(patientId: row.patientId),
      ),
    );
  }

  void _newPatient() {
    Navigator.of(context).push<void>(
      physioRoute<void>(
        context,
        PhysioRoutes.newPatient,
        (BuildContext context) => const NewPatientPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PhysioSession session = PhysioScope.of(context);
    final PatientListController list = session.patients;
    return ListenableBuilder(
      listenable: list,
      builder: (BuildContext context, _) {
        final bool wide = PhysioShellScope.wideOf(context);
        final bool keyboard = PhysioShellScope.keyboardOf(context);
        // Ab 130 % Schrift am Ende des Inhalts, sonst engt der Knopf die Liste
        // ein (UI-L6-17).
        final bool large = physioLargeText(context);
        final bool fixedButton = !wide && !keyboard && !large;
        return PhysioPageFrame(
          docTitle: SP.docTitle(SP.listTitle),
          builder: (BuildContext context, double width) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.only(
                      top: CuraSpace.s6,
                      bottom: fixedButton ? CuraSpace.s4 : CuraSpace.s6,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _body(context, session, list, width, wide),
                        if (!wide && large) ...<Widget>[
                          const SizedBox(height: CuraSpace.s4),
                          _newButton(),
                        ],
                      ],
                    ),
                  ),
                ),
                if (fixedButton)
                  PhysioFixedFooter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: CuraSpace.s3),
                      child: _newButton(),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _newButton() => PrimaryButton(
    label: SP.newPatient,
    icon: CuraIcons.plus,
    onPressed: _newPatient,
  );

  Widget _body(
    BuildContext context,
    PhysioSession session,
    PatientListController list,
    double width,
    bool wide,
  ) {
    final CuraColors c = CuraColors.of(context);
    final bool ready = list.hasData;
    final int n = list.tabRows.length;
    final int warned = list.warningCountInTab;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Expanded(child: PhysioHeading(title: SP.listTitle)),
            if (wide) ...<Widget>[
              const SizedBox(width: CuraSpace.s4),
              PrimaryButton(
                label: SP.newPatient,
                icon: CuraIcons.plus,
                expand: false,
                onPressed: _newPatient,
              ),
            ],
          ],
        ),
        if (ready) ...<Widget>[
          const SizedBox(height: CuraSpace.s1),
          Semantics(
            container: true,
            label: SP.patientCountLabel(n, warned),
            excludeSemantics: true,
            child: _Subtitle(count: n, warned: warned),
          ),
        ],
        const SizedBox(height: CuraSpace.s4),
        Segmented<PatientListTab>(
          groupLabel: SP.listTabsLabel,
          value: list.tab,
          onChanged: list.setTab,
          options: const <SegmentedOption<PatientListTab>>[
            SegmentedOption<PatientListTab>(
              value: PatientListTab.mine,
              label: SP.tabMine,
            ),
            SegmentedOption<PatientListTab>(
              value: PatientListTab.practice,
              label: SP.tabPractice,
            ),
          ],
        ),
        const SizedBox(height: CuraSpace.s3),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: CallbackShortcuts(
                bindings: <ShortcutActivator, VoidCallback>{
                  const SingleActivator(LogicalKeyboardKey.escape): () =>
                      _clearSearch(list),
                },
                child: CuraTextField(
                  label: SP.searchLabel,
                  showLabel: false,
                  hintText: SP.searchHint,
                  controller: _search,
                  focusNode: _searchNode,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.search,
                  textCapitalization: TextCapitalization.words,
                  minHeight: CuraPhysioDim.searchHeight,
                  leading: CuraIcon(CuraIcons.search, color: c.text2),
                  trailing: _search.text.isEmpty
                      ? null
                      : CuraIconButton(
                          icon: CuraIcons.close,
                          tooltip: SP.searchClear,
                          onPressed: () => _clearSearch(list),
                        ),
                  onChanged: (String q) {
                    setState(() {});
                    _onQuery(list, q);
                  },
                ),
              ),
            ),
            const SizedBox(width: CuraSpace.s2),
            CuraIconButton(
              icon: CuraIcons.sync,
              tooltip: SP.refresh,
              onPressed: list.isLoading ? null : list.load,
            ),
          ],
        ),
        const SizedBox(height: CuraSpace.s4),
        _content(context, session, list, width),
      ],
    );
  }

  Widget _content(
    BuildContext context,
    PhysioSession session,
    PatientListController list,
    double width,
  ) {
    if (list.state == ListLoadState.initial ||
        (list.state == ListLoadState.loading && !list.hasData)) {
      return const PhysioLoadingView(label: SP.listLoading);
    }
    if (list.state == ListLoadState.error && !list.hasData) {
      final bool offline = list.error == PhysioErrorKind.offline;
      return NoticeCard(
        kind: NoticeKind.error,
        icon: offline ? CuraIcons.wifiOff : null,
        title: SP.listErrorTitle,
        message: offline ? SP.listOfflineBody : '',
        action: SecondaryButton(label: SP.retry, onPressed: list.load),
      );
    }
    final List<Widget> out = <Widget>[];
    if (list.error != null) {
      out
        ..add(
          NoticeCard(
            kind: NoticeKind.error,
            title: SP.listErrorTitle,
            message: '',
            action: SecondaryButton(label: SP.retry, onPressed: list.load),
          ),
        )
        ..add(const SizedBox(height: CuraSpace.s3));
    }
    final List<PatientListRow> rows = list.visibleRows;
    if (rows.isEmpty) {
      out.add(_empty(context, list));
    } else {
      out.add(_rows(context, session, list, rows, width));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: out,
    );
  }

  Widget _empty(BuildContext context, PatientListController list) {
    final String q = list.query.trim();
    final bool mine = list.tab == PatientListTab.mine;
    if (q.isNotEmpty) {
      final int other = list.otherTabMatchCount;
      return NoticeCard(
        kind: NoticeKind.info,
        title: SP.noMatchTitle,
        message: other > 0
            ? '${SP.noMatchBody(q)} ${SP.otherTabMatches(other)}'
            : SP.noMatchBody(q),
        action: other > 0
            ? SecondaryButton(
                label: mine ? SP.searchInPractice : SP.searchInMine,
                onPressed: () => list.setTab(
                  mine ? PatientListTab.practice : PatientListTab.mine,
                ),
              )
            : null,
      );
    }
    final bool practiceHas = list.counts.practice > 0;
    return NoticeCard(
      kind: NoticeKind.info,
      title: mine ? SP.emptyMineTitle : SP.emptyPracticeTitle,
      message: mine ? SP.emptyMineBody : SP.emptyPracticeBody,
      action: mine && practiceHas
          ? SecondaryButton(
              label: SP.viewPractice,
              onPressed: () => list.setTab(PatientListTab.practice),
            )
          : (mine
                ? null
                : PrimaryButton(label: SP.newPatient, onPressed: _newPatient)),
    );
  }

  Widget _rows(
    BuildContext context,
    PhysioSession session,
    PatientListController list,
    List<PatientListRow> rows,
    double width,
  ) {
    final DateTime now = session.clock();
    final String me = session.profile?.id ?? '';
    final bool practiceTab = list.tab == PatientListTab.practice;
    final double viewport = MediaQuery.sizeOf(context).width;
    final bool table =
        viewport >= CuraPhysioDim.tableFromWidth &&
        !physioLargeText(context) &&
        width >= patientTableMinWidth(withMainPhysio: practiceTab);
    final List<Widget> items = <Widget>[];
    for (final PatientListRow r in rows) {
      final PatientListStatus st = statusOf(r, now);
      final bool active = st == PatientListStatus.active;
      final String? injury = active
          ? (r.injuryLabel == null
                ? SP.noInjury
                : SP.injuryPhase(r.injuryLabel!, r.phasePosition))
          : null;
      final int? days = daysSinceLastAppointment(r, now);
      final String? last = active
          ? (days == null ? SP.noAppointment : SP.lastAppointmentShort(days))
          : null;
      final String? mainName = practiceTab
          ? (r.mainPhysioId == null
                ? SP.noMainPhysio
                : (r.mainPhysioId == me
                      ? SP.mainPhysioYou
                      : _physios[r.mainPhysioId]))
          : null;
      final String warnText = SP.warningText(r.warnings.reasons);
      final Widget? marker = r.hasWarning
          ? WarnMarker(
              label: table ? SP.warningReasons(r.warnings.reasons) : warnText,
              semanticLabel: warnText,
              excludeSemantics: true,
            )
          : null;
      final Widget? chip = active ? null : PatientStatusChip(status: st);
      final String label = <String>[
        r.displayName,
        ?injury,
        if (chip != null) patientStatusText(st),
        if (days != null && active) SP.lastAppointmentLine(days),
        if (mainName != null && practiceTab) _mainLine(r, mainName, me),
        if (r.hasWarning) warnText,
      ].join(', ');
      final String initials = physioInitials(r.firstName, r.lastName);
      if (table) {
        items.add(
          PatientTableRow(
            initials: initials,
            name: r.displayName,
            injuryPhase: injury,
            statusChip: chip,
            lastAppointment: last,
            mainPhysio: mainName,
            showMainPhysio: practiceTab,
            warnMarker: marker,
            semanticLabel: label,
            onPressed: () => _open(r),
          ),
        );
      } else {
        items.add(
          PatientRow(
            initials: initials,
            name: r.displayName,
            injuryPhase: injury,
            statusChip: chip,
            lastAppointment: last == null || days == null
                ? last
                : SP.lastAppointmentLine(days),
            mainPhysio: mainName == null ? null : _mainLine(r, mainName, me),
            warnMarker: marker,
            semanticLabel: label,
            onPressed: () => _open(r),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (table)
          PatientTableHead(
            patient: SP.colPatient,
            injuryPhase: SP.colInjuryPhase,
            lastAppointment: SP.colLastAppointment,
            warning: SP.colWarning,
            mainPhysio: practiceTab ? SP.colMainPhysio : null,
          ),
        PatientRowList(children: items),
      ],
    );
  }

  String _mainLine(PatientListRow r, String name, String me) =>
      r.mainPhysioId == null || r.mainPhysioId == me
      ? (r.mainPhysioId == null ? name : SP.mainPhysioLine(SP.mainPhysioYou))
      : SP.mainPhysioLine(name);
}

/// „23 Patienten · 3 mit Warnzeichen“: die Zahlen in Condensed.
class _Subtitle extends StatelessWidget {
  const _Subtitle({required this.count, required this.warned});

  final int count;
  final int warned;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle base = t.secondary.copyWith(color: c.text2);
    final TextStyle num = t.statUnit.copyWith(color: c.text1);
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(text: SP.number(count), style: num),
          TextSpan(text: SP.countUnit(count), style: base),
          if (warned > 0) ...<InlineSpan>[
            TextSpan(text: SP.subtitleSeparator, style: base),
            TextSpan(text: SP.number(warned), style: num),
            TextSpan(text: SP.warningTail, style: base),
          ],
        ],
      ),
    );
  }
}
