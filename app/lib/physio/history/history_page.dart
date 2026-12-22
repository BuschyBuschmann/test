// Historie der Verletzungen (Brief E-V3-11, 5 und 6): eigene Seite, die die
// Übersicht über „Historie“ öffnet (ohne Leiste am Handy wie Akte und Plan).
// Kopf mit Zurück, „Historie“ (Ebene 1), Name und „Neue Verletzung“; darunter
// je Verletzung eine Karte, die laufende zuerst. Eine Karte öffnet das Detail
// (Schmerzverlauf, Phasen, Notizen), „Neue Verletzung“ das Panel mit Rückfrage.
//
// Die Liste lädt über den `InjuryHistoryController`; die Schmerzzeile jeder
// Karte braucht das Detail der Verletzung, es lädt deshalb nach der Liste für
// alle Karten. Nach „Neue Verletzung anlegen“ schließt die Seite mit `true`
// und die Übersicht lädt neu (Fokus auf den Namen, Snackbar).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart';
import '../../logic/injury_history.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/notice_card.dart';
import '../shell/physio_chrome.dart';
import '../shell/placeholder_pages.dart' show PhysioBackRow;
import '../state/board_tile.dart' show TileStatus;
import '../state/injury_history_controller.dart';
import '../state/new_injury_controller.dart';
import '../state/physio_scope.dart';
import '../state/physio_session.dart';
import 'history_card.dart';
import 'injury_detail.dart';
import 'new_injury_panel.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({
    super.key,
    required this.patientId,
    required this.patientName,
    this.dataDeleted = false,
  });

  final String patientId;
  final String patientName;

  /// Der Patient hat seinen Zugang gelöscht oder löscht ihn: Hinweis im Kopf
  /// der Liste, „Neue Verletzung“ fehlt (Annahme des Briefs).
  final bool dataDeleted;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  InjuryHistoryController? _h;
  final Map<String, FocusNode> _cards = <String, FocusNode>{};
  final FocusNode _newButton = FocusNode(debugLabel: 'Neue Verletzung');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_h != null) return;
    _h = InjuryHistoryController(PhysioScope.of(context), widget.patientId)
      ..addListener(_loadMissingDetails);
    _load();
  }

  @override
  void dispose() {
    _h?.removeListener(_loadMissingDetails);
    _h?.dispose();
    for (final FocusNode n in _cards.values) {
      n.dispose();
    }
    _newButton.dispose();
    super.dispose();
  }

  InjuryHistoryController get h => _h!;

  FocusNode _nodeOf(String id) =>
      _cards.putIfAbsent(id, () => FocusNode(debugLabel: 'Verletzung $id'));

  Future<void> _load() => h.load();

  /// Die Schmerzzeile jeder Karte braucht das Detail: nach der Liste für alle
  /// Verletzungen laden, die noch nie angefragt wurden.
  void _loadMissingDetails() {
    final List<InjuryRecord>? list = h.list.value;
    if (list == null) return;
    for (final InjuryRecord r in list) {
      if (h.detailOf(r.injuryId).status == TileStatus.initial) {
        h.loadDetail(r.injuryId);
      }
    }
  }

  LocalDay get _today => LocalDay.from(PhysioScope.of(context).clock());

  Future<void> _openDetail(InjurySummary s) async {
    final String id = s.record.injuryId;
    if (!h.detailOf(id).hasValue && !h.detailOf(id).isLoading) {
      h.loadDetail(id);
    }
    final LocalDay today = _today;
    await showFormPanel<void>(
      context: context,
      title: s.record.label,
      subtitle: widget.patientName,
      trigger: _nodeOf(id),
      bodyBuilder: (BuildContext _) =>
          InjuryDetailBody(history: h, injuryId: id, today: today),
    );
  }

  Future<void> _newInjury() async {
    final PhysioSession session = PhysioScope.of(context);
    final PhysioUnsavedGuard? guard = PhysioShellScope.maybeOf(context)?.guard;
    final NewInjuryController ctl = NewInjuryController(
      session,
      widget.patientId,
      expectedInjuryId: activeInjuryOf(h)?.injuryId,
    )..loadTemplates();
    final NewInjuryActions actions = NewInjuryActions(ctl, h);
    final LocalDay today = _today;
    final bool large = physioLargeText(context);
    final NavigatorState navigator = Navigator.of(context);
    final bool? created = await showFormPanel<bool>(
      context: context,
      title: SP.newInjuryTitle,
      subtitle: widget.patientName,
      trigger: _newButton,
      bodyBuilder: (BuildContext _) => NewInjuryPanelBody(
        actions: actions,
        today: today,
        guard: guard,
        createInBody: large,
      ),
      footerBuilder: large
          ? null
          : (BuildContext _) => NewInjuryButton(actions: actions),
    );
    if (created == true && navigator.mounted) {
      // Die Übersicht zeigt die neue Verletzung (Fokus auf den Namen).
      navigator.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) => PhysioPageFrame(
    docTitle: SP.docTitle(SP.historyTitle, widget.patientName),
    maxWidth: CuraPhysioDim.singleColumnMax,
    builder: (BuildContext context, double width) => ListenableBuilder(
      listenable: h,
      builder: (BuildContext context, _) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: CuraSpace.s6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PhysioBackRow(label: widget.patientName),
            _header(context),
            const SizedBox(height: CuraSpace.s4),
            ..._body(context),
          ],
        ),
      ),
    ),
  );

  Widget _header(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool row =
        PhysioShellScope.wideOf(context) && !physioLargeText(context);
    final Widget title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const PhysioHeading(title: SP.historyTitle),
        Text(widget.patientName, style: t.secondary.copyWith(color: c.text2)),
      ],
    );
    if (widget.dataDeleted) return title;
    final Widget button = SecondaryButton(
      label: SP.newInjuryTitle,
      focusNode: _newButton,
      expand: !row,
      // Ohne geladene Liste weiß die App nicht, welche Verletzung aktiv ist.
      onPressed: h.list.hasValue && !h.list.stale ? _newInjury : null,
    );
    if (row) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: title),
          const SizedBox(width: CuraSpace.s3),
          button,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        title,
        const SizedBox(height: CuraSpace.s3),
        button,
      ],
    );
  }

  List<Widget> _body(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    if (!h.list.hasValue) {
      if (h.list.hasError) {
        return <Widget>[
          NoticeCard(
            kind: NoticeKind.error,
            title: SP.historyLoadFailed,
            message: '',
            action: SecondaryButton(label: SP.retry, onPressed: _load),
          ),
        ];
      }
      return const <Widget>[
        PhysioLoadingView(label: SP.historyLoading, rows: 3),
      ];
    }
    final LocalDay today = _today;
    final List<InjurySummary> summaries = h.summaries;
    return <Widget>[
      if (h.list.stale) ...<Widget>[
        NoticeCard(
          kind: NoticeKind.error,
          title: SP.historyLoadFailed,
          message: '',
          action: SecondaryButton(label: SP.retry, onPressed: _load),
        ),
        const SizedBox(height: CuraSpace.s3),
      ],
      if (widget.dataDeleted) ...<Widget>[
        Text(
          SP.historyDataDeleted,
          style: t.secondary.copyWith(color: c.text2),
        ),
        const SizedBox(height: CuraSpace.s3),
      ],
      if (summaries.isEmpty)
        Text(SP.historyEmpty, style: t.body.copyWith(color: c.text1))
      else
        for (int i = 0; i < summaries.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: CuraSpace.s3),
          _card(summaries[i], today),
        ],
    ];
  }

  Widget _card(InjurySummary s, LocalDay today) {
    final String id = s.record.injuryId;
    final InjuryTexts texts = InjuryTexts(s, today);
    return HistoryCard(
      texts: texts,
      pain: texts.pain(h.detailOf(id), h.painSeriesOf(id)),
      focusNode: _nodeOf(id),
      onOpen: () => _openDetail(s),
    );
  }
}
