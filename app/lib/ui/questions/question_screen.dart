// `QuestionScreen` „Frage an meinen Physio“ (F2-6c2; Plan 8.8; Design-Brief
// v3-Ergänzung 5 / E-V3-9, Abschnitt 7): eine Vollbild-Seite **ohne Leiste**
// mit Zurück (48 dp, Anfangsfokus). Sie wird nur mit Sitzung gebaut (Profil →
// Zeile); im Demo-Modus gibt es sie nicht.
//
// Inhalt: Titel und Untertitel, die Eingabekarte (Feld ab 92 dp, wächst bis
// sechs Zeilen; Hinweis, Zähler, „Frage senden“), die Überschrift „Deine
// Fragen“ mit „Aktualisieren“ und die Liste (neueste zuerst, Haarlinien).
// Kein Chat: keine Blasen, keine Antworten, kein Manny, kein Bearbeiten, kein
// Löschen. Die Notfall-Zeile (`S.askEmergency`) wird **nicht** angezeigt
// (Nutzerentscheid 2026-12-19).
//
// Senden: Text getrimmt; „Frage senden“ ist bei leerem, nur aus Leerraum
// bestehendem oder zu langem Text deaktiviert (fokussierbar, mit Hinweis). Der
// Doppeltipp-Schutz leert das Feld sofort und sperrt das Senden bis die Sitzung
// geantwortet hat; der Fokus bleibt im Feld, die Ansage „Frage wird gesendet“
// folgt. Nimmt die Sitzung die Frage nicht an (Tor zu), steht der Text wieder
// im Feld.
//
// Entwurf: der ungesendete Text liegt in der Sitzung (`saveQuestionDraft`,
// eigener Schlüssel `curaone.questiondraft.v1`) und kehrt nach dem Verlassen
// und nach einem Neustart zurück; Senden und „Alles löschen“ entfernen ihn.
//
// Zustände der Liste: Laden (Platzhalter, dann Ring), leer, Fehler ohne
// Zwischenspeicher („Nochmal versuchen“, die Eingabe bleibt nutzbar), „Nicht
// aktuell“ (Zwischenspeicher, `StaleNotice`), Wird gesendet, Wartet auf
// Verbindung, offen, besprochen.
//
// Datenschutz: Fragetexte stehen nur in Feld und Zeilen, nie in Logs oder
// Fehlermeldungen.
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/framework.dart';
import '../../logic/question_view.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';
import '../components/cura_icon_button.dart';
import '../components/cura_text_field.dart';
import '../components/notice_card.dart';
import '../components/page_header.dart';
import '../components/plan_refresh.dart';
import '../components/probe_keys.dart';
import '../components/screen_frame.dart';
import '../components/stale_notice.dart';
import 'question_row.dart';
import 'questions_loading_view.dart';

class QuestionScreen extends StatefulWidget {
  const QuestionScreen({super.key});

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _fieldFocus = FocusNode(debugLabel: 'Frage: Feld');
  final FocusNode _refreshFocus = FocusNode(debugLabel: 'Frage: Aktualisieren');
  final GlobalKey _fieldKey = GlobalKey(debugLabel: 'Frage: Feldbereich');
  bool _sending = false;
  bool _refreshing = false;
  double _lastInset = 0;

  /// Zuletzt gesehene besprochene Fragen (nach dem ersten geladenen Stand);
  /// ein neuer Eintrag darin wird höflich angesagt.
  Set<String>? _discussed;

  @override
  void initState() {
    super.initState();
    // Nach dem ersten Bau: das Laden meldet der Sitzung Zustandswechsel, die
    // nie mitten im Bauen auftreten dürfen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
    _fieldFocus.addListener(_revealField);
  }

  /// Hält das fokussierte Feld über der Tastatur: beim Fokus und wenn die
  /// Tastatur erscheint, läuft der Inhalt so weit, dass das Feld ganz zu sehen
  /// ist (320 dp, 200 %: das Feld steht sonst hinter der Tastatur).
  void _revealField() {
    if (!_fieldFocus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? target = _fieldKey.currentContext;
      if (!mounted || !_fieldFocus.hasFocus || target == null) return;
      if (!target.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          duration: Duration.zero,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final BackendSession? session = SessionScope.maybeOf(context);
    if (session != null) _watchDiscussed(session);
    final double inset = MediaQuery.viewInsetsOf(context).bottom;
    if (inset > _lastInset) _revealField();
    _lastInset = inset;
  }

  @override
  void dispose() {
    _text.dispose();
    _fieldFocus
      ..removeListener(_revealField)
      ..dispose();
    _refreshFocus.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Öffnen: Entwurf zurückholen, Liste aktualisieren
  // -------------------------------------------------------------------------

  void _prepare() {
    if (!mounted) return;
    final BackendSession? session = SessionScope.read(context);
    if (session == null) return;
    unawaited(_restoreDraft(session));
    if (session.isFrameworkReady) {
      session.refreshInBackground();
    } else {
      unawaited(_retry(session));
    }
  }

  Future<void> _restoreDraft(BackendSession session) async {
    final String draft = await session.loadQuestionDraft();
    // Hat die Person schon getippt, gilt ihr Stand.
    if (!mounted || draft.isEmpty || _text.text.isNotEmpty) return;
    setState(() {
      _text.value = TextEditingValue(
        text: draft,
        selection: TextSelection.collapsed(offset: draft.length),
      );
    });
  }

  Future<void> _retry(BackendSession session) async {
    try {
      await session.retryFramework();
    } on Object catch (e) {
      // Ohne Inhalt der Antwort; der Zustand steht in der Sitzung.
      debugPrint('Fragen nicht geladen: ${e.runtimeType}');
    }
  }

  Future<void> _refresh(BackendSession session) async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await session.refreshFramework();
    } on Object catch (e) {
      debugPrint('Fragen nicht aktualisiert: ${e.runtimeType}');
    }
    if (!mounted) return;
    setState(() => _refreshing = false);
    // Der gesperrte Knopf verlor den Fokus: zurück auf den Knopf.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (_refreshFocus.context?.mounted ?? false)) {
        _refreshFocus.requestFocus();
      }
    });
  }

  /// Sagt höflich an, wenn nach einem Laden eine Frage neu „besprochen“ ist.
  /// Der erste geladene Stand ist die Grundlage, nicht schon eine Änderung.
  void _watchDiscussed(BackendSession session) {
    if (session.framework == null) return;
    final Set<String> now = <String>{
      for (final QuestionEntry e in session.questionEntries())
        if (e.status == QuestionEntryStatus.discussed) e.id,
    };
    final Set<String>? before = _discussed;
    _discussed = now;
    if (before == null || now.difference(before).isEmpty) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      S.askDiscussedAnn,
      Directionality.of(context),
    );
  }

  // -------------------------------------------------------------------------
  // Senden
  // -------------------------------------------------------------------------

  bool _canSend(BackendSession session) =>
      !_sending &&
      session.canWrite &&
      _text.text.trim().isNotEmpty &&
      questionLength(_text.text) <= kQuestionMaxLength;

  Future<void> _send(BackendSession session) async {
    // Doppeltipp-Schutz: gesperrt, bevor irgendetwas wartet.
    if (_sending || !_canSend(session)) return;
    _sending = true;
    final String raw = _text.text;
    final String text = raw.trim();
    _text.clear();
    setState(() {});
    SemanticsService.sendAnnouncement(
      View.of(context),
      S.askSending,
      Directionality.of(context),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (_fieldFocus.context?.mounted ?? false)) {
        _fieldFocus.requestFocus();
      }
    });
    QuestionWrite result;
    try {
      result = await session.askPhysio(text);
    } on Object catch (e) {
      debugPrint('Frage nicht gesendet: ${e.runtimeType}');
      result = const QuestionWrite(PlanWrite.unchanged);
    }
    _sending = false;
    if (!mounted) return;
    setState(() {
      // Nicht angenommen: der Text geht nicht verloren.
      if (result.write != PlanWrite.applied && _text.text.isEmpty) {
        _text.value = TextEditingValue(
          text: raw,
          selection: TextSelection.collapsed(offset: raw.length),
        );
      }
    });
  }

  void _onChanged(BackendSession session, String text) {
    session.saveQuestionDraft(text);
    setState(() {});
  }

  // -------------------------------------------------------------------------
  // Bau
  // -------------------------------------------------------------------------

  /// Zurück (48 dp, Anfangsfokus).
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

  /// Titel und Untertitel auf dem Seitenrand von 16 dp: im Scrollinhalt steht
  /// der Rand schon im Innenabstand, im festen Kopf kommt er hier dazu.
  Widget _title({required bool inScroll}) => Padding(
    padding: EdgeInsets.symmetric(
      horizontal: inScroll ? 0 : CuraSpace.pageMargin,
    ),
    child: const PageHeader(title: S.askTitle, subtitle: S.askSubtitle),
  );

  /// Ab dieser Schrift oder bei offener Tastatur läuft der Titel mit dem
  /// Inhalt (nur Zurück bleibt fest), damit Feld und Knopf Platz haben.
  static bool _along(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
          CuraSize.textScaleScrollAlong ||
      MediaQuery.viewInsetsOf(context).bottom > 0;

  static bool _stacked(BuildContext context) =>
      MediaQuery.sizeOf(context).width < CuraQuestionDim.stackBelowWidth ||
      MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
          CuraCheckupDim.stackFromScale;

  Widget _heading(BuildContext context, String text) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      header: true,
      headingLevel: 2,
      child: Text(text, style: t.heading.copyWith(color: c.text1)),
    );
  }

  /// Zähler „88 / 500“ und, ab 90 %, „noch 40 Zeichen“ bzw. über dem Limit
  /// „Zu lang: 12 Zeichen zu viel“ mit Symbol (nicht nur Farbe). Die
  /// Live-Region gilt nur für die zweite Zeile.
  Widget _counter(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final int length = questionLength(_text.text);
    final int left = kQuestionMaxLength - length;
    Widget? extra;
    if (left < 0) {
      extra = Semantics(
        liveRegion: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ExcludeSemantics(
              child: CuraIcon(CuraIcons.info, color: c.text1, size: 16),
            ),
            const SizedBox(width: CuraSpace.s1),
            Flexible(
              child: Text(
                S.askTooLong(-left),
                style: t.secondary.copyWith(color: c.text1),
              ),
            ),
          ],
        ),
      );
    } else if (length >= kQuestionHintFromLength) {
      extra = Semantics(
        liveRegion: true,
        child: Text(
          S.askLeft(left),
          style: t.secondary.copyWith(color: c.text2),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          S.askCounter(length, kQuestionMaxLength),
          style: t.secondary.copyWith(color: c.text2),
        ),
        ?extra,
      ],
    );
  }

  Widget _composer(BuildContext context, BackendSession session) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool stacked = _stacked(context);
    final Widget hint = Text(
      S.askCannotEdit,
      style: t.secondary.copyWith(color: c.text2),
    );
    final bool over = questionLength(_text.text) > kQuestionMaxLength;
    final bool enabled = _canSend(session);
    return CuraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          CuraTextField(
            key: _fieldKey,
            label: S.askLabel,
            controller: _text,
            focusNode: _fieldFocus,
            startLines: 3,
            growLines: CuraQuestionDim.fieldMaxLines,
            minHeight: CuraQuestionDim.fieldMinHeight,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            onChanged: (String v) => _onChanged(session, v),
          ),
          const SizedBox(height: CuraSpace.s2),
          if (stacked) ...<Widget>[
            hint,
            const SizedBox(height: CuraSpace.s1),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _counter(context),
            ),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: hint),
                const SizedBox(width: CuraSpace.s3),
                _counter(context),
              ],
            ),
          const SizedBox(height: CuraSpace.s4),
          PrimaryButton(
            label: S.askSend,
            semanticHint: enabled
                ? null
                : (over
                      ? S.askTooLong(
                          questionLength(_text.text) - kQuestionMaxLength,
                        )
                      : S.askNeedText),
            onPressed: enabled ? () => unawaited(_send(session)) : null,
          ),
          const SizedBox(height: CuraSpace.s2),
          // Sichtbarer Grund unter dem gesperrten Knopf (wie im Sheet); der
          // Platz bleibt reserviert, damit nichts springt. Für den
          // Screenreader trägt ihn der Hinweis am Knopf.
          Visibility(
            visible: _text.text.trim().isEmpty,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: ExcludeSemantics(
              child: Text(
                S.askNeedText,
                textAlign: TextAlign.center,
                style: t.secondary.copyWith(color: c.text2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _listHeader(BuildContext context, BackendSession session) {
    final Widget refresh = SecondaryButton(
      label: S.askRefresh,
      focusNode: _refreshFocus,
      busy: _refreshing,
      busyStatus: S.refreshing,
      expand: _stacked(context),
      onPressed: _refreshing ? null : () => unawaited(_refresh(session)),
    );
    if (_stacked(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _heading(context, S.askListTitle),
          const SizedBox(height: CuraSpace.s2),
          refresh,
        ],
      );
    }
    return Row(
      children: <Widget>[
        Expanded(child: _heading(context, S.askListTitle)),
        const SizedBox(width: CuraSpace.s3),
        refresh,
      ],
    );
  }

  Widget _list(
    BuildContext context,
    BackendSession session,
    List<QuestionEntry> entries,
  ) {
    final CuraColors c = CuraColors.of(context);
    final int year = session.clock().toLocal().year;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: S.askListTitle,
      child: CuraCard(
        padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < entries.length; i++) ...<Widget>[
              if (i > 0)
                SizedBox(
                  height: CuraSize.hairline,
                  child: ColoredBox(color: c.hair),
                ),
              QuestionRow(
                key: ValueKey<String>('question:${entries[i].id}'),
                entry: entries[i],
                currentYear: year,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Alles unter der Überschrift „Deine Fragen“.
  List<Widget> _listBlocks(BuildContext context, BackendSession session) {
    final Framework? fw = session.framework;
    final FrameworkStatus status = session.frameworkStatus;
    final List<QuestionEntry> entries = session.questionEntries();
    return <Widget>[
      if (fw != null && session.frameworkStale)
        StaleNotice(
          savedAt: session.frameworkLoadedAt ?? session.clock(),
          clock: session.clock,
          onRefresh: () => refreshPlan(session),
        ),
      if (fw == null && status == FrameworkStatus.error)
        NoticeCard(
          kind: NoticeKind.error,
          message: S.askLoadError,
          action: SecondaryButton(
            label: S.askRetry,
            onPressed: () => unawaited(_retry(session)),
          ),
        )
      else if (fw == null && entries.isEmpty)
        const QuestionsLoadingView(),
      if (entries.isNotEmpty)
        _list(context, session, entries)
      else if (fw != null)
        const NoticeCard(kind: NoticeKind.info, message: S.askEmpty),
    ];
  }

  Widget _content(BuildContext context, BackendSession session) {
    final bool along = _along(context);
    final List<Widget> blocks = <Widget>[
      _composer(context, session),
      _listHeader(context, session),
      ..._listBlocks(context, session),
    ];
    return SingleChildScrollView(
      key: ProbeKeys.scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
      padding: const EdgeInsets.fromLTRB(
        CuraSpace.pageMargin,
        CuraSpace.s2,
        CuraSpace.pageMargin,
        CuraSpace.pageMargin,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (along)
            KeyedSubtree(
              key: ProbeKeys.scrollHeader,
              child: _title(inScroll: true),
            ),
          if (along) const SizedBox(height: CuraSpace.s2),
          for (int i = 0; i < blocks.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: CuraSpace.s3),
            blocks[i],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Abhängigkeit vom Controller: „Alles löschen“ und `dataGone` schließen das
    // Schreibtor und werden hier sichtbar.
    AppScope.of(context);
    final BackendSession? session = SessionScope.maybeOf(context);
    final bool along = _along(context);
    final Widget body = session == null
        // Nie erreichbar (die Route gibt es nur im Backend-Modus).
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (along)
                _backRow(context)
              else
                KeyedSubtree(
                  key: ProbeKeys.header,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _backRow(context),
                      _title(inScroll: false),
                    ],
                  ),
                ),
              Expanded(child: _content(context, session)),
            ],
          );
    return ScreenFrame(child: SafeArea(child: body));
  }
}
