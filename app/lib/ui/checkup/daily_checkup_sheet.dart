// Sheet „Wie geht’s dir heute?“ (Ergänzung 5, Abschnitt 3): der Tages-Check-up
// mit sechs Fragen nacheinander. Kopf (Titel, „Frage N von 6“, `SegmentBar`)
// bleibt beim Fragewechsel stehen, nur Fragetext und Skala tauschen. Wohlbefinden,
// Motivation und Stimmung zeigen die `RatingScale`, Schmerz den `PainSlider`,
// Schwellung und Einschränkung die `StepScale` (keine · leicht · deutlich ·
// stark). Alle sechs Antworten sind Pflicht; „Weiter“ ist ohne Antwort
// deaktiviert (fokussierbar, mit Hinweis), bei Frage 6 heißt er „Fertig“.
//
// Der Entwurf liegt in einer [DailyCheckupBox] des Aufrufers (Heute): X,
// Wegziehen, Zurück-Taste und Escape schließen nur das Sheet, die Antworten
// bleiben im Speicher (nicht auf dem Gerät, nach einem Neustart beginnt die
// Karte wieder bei Frage 1). „Fertig“ reiht genau einen `daily_checkup_submit`
// ein (`BackendSession.submitDailyCheckup`); das Sheet zeigt nie einen Fehler
// und keine Auswertung, und nach der Frage 6 sieht die Oberfläche für keinen
// Wert der Stimmung anders aus (Spec C-3, O-21).
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/clock.dart' show LocalDay;
import '../../logic/daily_checkup_draft.dart';
import '../../state/backend_session.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/pain_slider.dart';
import '../components/rating_scale.dart';
import '../components/segment_bar.dart';
import '../components/sheet_title_bar.dart';
import '../routes/cura_sheet_route.dart';

/// Wie das Sheet endete (Schließen ohne Speichern liefert `null`).
enum DailyCheckupExit {
  /// „Fertig“: der Check-up ist eingereiht.
  saved,
}

/// Hält Entwurf und aktuelle Frage, solange die App läuft (nicht gespeichert,
/// Ergänzung 5, 3.5). Gehört dem Aufrufer; ein anderer Tag verwirft ihn.
class DailyCheckupBox {
  DailyCheckupDraft? draft;

  /// 0-basierte Frage, bei der es weitergeht.
  int index = 0;

  /// Der Entwurf ist begonnen (mindestens eine Antwort) und gehört zu [day].
  bool isStartedFor(LocalDay day) {
    final DailyCheckupDraft? d = draft;
    return d != null && d.localDay == day && d.isStarted;
  }

  /// Nummer der Frage für „Frage N von 6“ (1 bis 6).
  int get questionNumber => index.clamp(0, kDailyCheckupQuestionCount - 1) + 1;

  void clear() {
    draft = null;
    index = 0;
  }
}

class DailyCheckupSheet extends StatefulWidget {
  const DailyCheckupSheet({
    super.key,
    required this.session,
    required this.box,
    required this.day,
  });

  final BackendSession session;
  final DailyCheckupBox box;

  /// Der Tag, an dem das Sheet geöffnet wurde: der Check-up trägt ihn auch
  /// dann, wenn der Tag vor dem Senden wechselt.
  final LocalDay day;

  static CuraSheetRoute<DailyCheckupExit> route(
    BuildContext context, {
    required BackendSession session,
    required DailyCheckupBox box,
    required LocalDay day,
  }) => CuraSheetRoute<DailyCheckupExit>(
    context: context,
    routeLabel: S.dcRouteLabel,
    builder: (BuildContext sheetContext) =>
        DailyCheckupSheet(session: session, box: box, day: day),
  );

  @override
  State<DailyCheckupSheet> createState() => _DailyCheckupSheetState();
}

class _DailyCheckupSheetState extends State<DailyCheckupSheet> {
  late DailyCheckupDraft _draft;
  late int _index;
  bool _busy = false;
  final FocusNode _questionFocus = FocusNode(debugLabel: 'Fragetext');

  @override
  void initState() {
    super.initState();
    final DailyCheckupDraft? kept = widget.box.draft;
    if (kept == null || kept.localDay != widget.day) {
      widget.box.draft = DailyCheckupDraft.start(widget.day);
      widget.box.index = 0;
    }
    _draft = widget.box.draft!;
    _index = widget.box.index.clamp(0, kDailyCheckupQuestionCount - 1);
  }

  @override
  void dispose() {
    _questionFocus.dispose();
    super.dispose();
  }

  DailyCheckupQuestion get _question => DailyCheckupQuestion.values[_index];

  void _set(DailyCheckupDraft next) {
    widget.box.draft = next;
    setState(() => _draft = next);
  }

  void _goTo(int index) {
    widget.box.index = index;
    setState(() => _index = index);
    // Der Screenreader-Fokus springt auf den neuen Fragetext; die Ansage
    // „Frage N von 6. …“ ist sein Label.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (_questionFocus.context?.mounted ?? false)) {
        _questionFocus.requestFocus();
      }
    });
  }

  Future<void> _finish() async {
    if (_busy || !_draft.isComplete) return;
    setState(() => _busy = true);
    PlanWrite result = PlanWrite.unavailable;
    try {
      result = await widget.session.submitDailyCheckup(_draft);
    } on Object catch (e) {
      debugPrint('Tages-Check-up nicht gespeichert: ${e.runtimeType}');
    }
    if (!mounted) return;
    if (result == PlanWrite.applied) {
      widget.box.clear();
      Navigator.of(context).pop(DailyCheckupExit.saved);
      return;
    }
    if (result == PlanWrite.unchanged &&
        (widget.session.dailyCheckup?.stage.isAnswered ?? false)) {
      // Heute schon beantwortet (zweiter Versuch): nichts zeigen, schließen.
      widget.box.clear();
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _busy = false);
  }

  void _next() {
    if (_index >= kDailyCheckupQuestionCount - 1) {
      unawaited(_finish());
    } else {
      _goTo(_index + 1);
    }
  }

  String _questionText(DailyCheckupQuestion q) => switch (q) {
    DailyCheckupQuestion.wellbeing => S.dcQuestion1,
    DailyCheckupQuestion.pain => S.dcQuestion2,
    DailyCheckupQuestion.swelling => S.dcQuestion3,
    DailyCheckupQuestion.motivation => S.dcQuestion4,
    DailyCheckupQuestion.limitations => S.dcQuestion5,
    DailyCheckupQuestion.mood => S.dcQuestion6,
  };

  static const List<String> _levels = <String>[
    S.dcLevelNone,
    S.dcLevelMild,
    S.dcLevelMarked,
    S.dcLevelSevere,
  ];

  Widget _scale(DailyCheckupQuestion q, String label) {
    final DailyCheckupDraft d = _draft;
    switch (q) {
      case DailyCheckupQuestion.wellbeing:
        return RatingScale(
          value: d.wellbeing,
          groupLabel: label,
          onChanged: (int v) => _set(d.withWellbeing(v)),
        );
      case DailyCheckupQuestion.motivation:
        return RatingScale(
          value: d.motivation,
          groupLabel: label,
          onChanged: (int v) => _set(d.withMotivation(v)),
        );
      case DailyCheckupQuestion.mood:
        return RatingScale(
          value: d.mood,
          groupLabel: label,
          onChanged: (int v) => _set(d.withMood(v)),
        );
      case DailyCheckupQuestion.pain:
        return PainSlider(
          value: d.pain,
          onChanged: (int v) => _set(d.withPain(v)),
        );
      case DailyCheckupQuestion.swelling:
        return _steps(label, d.swelling, (int k) => _set(d.withSwelling(k)));
      case DailyCheckupQuestion.limitations:
        return _steps(
          label,
          d.limitations?.index,
          (int k) => _set(d.withLimitations(DailyLimitation.values[k])),
        );
    }
  }

  /// Vierfachwahl mit der Zeile „Ausgewählt: …“ (hält ihre Höhe).
  Widget _steps(String label, int? selected, ValueChanged<int> onSelected) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        StepScale(
          labels: _levels,
          groupLabel: label,
          selected: selected,
          onSelected: onSelected,
        ),
        const SizedBox(height: CuraSpace.s2),
        Visibility(
          visible: selected != null,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: ExcludeSemantics(
            child: Text(
              S.selectedValue(_levels[selected ?? 0]),
              style: t.secondary.copyWith(color: c.text2),
            ),
          ),
        ),
      ],
    );
  }

  int get _filled {
    int n = 0;
    for (final DailyCheckupQuestion q in DailyCheckupQuestion.values) {
      if (!_draft.isAnswered(q)) break;
      n++;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final CuraMotion motion = CuraMotion.of(context);
    final Size size = MediaQuery.sizeOf(context);
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);
    final bool large = scale >= CuraCheckupDim.stackFromScale;
    final bool fixedFooter =
        size.height >= CuraCheckupDim.footerFixedMinHeight && !large;
    final DailyCheckupQuestion q = _question;
    final int number = q.number;
    final String text = _questionText(q);
    final bool answered = _draft.isAnswered(q);
    final bool last = _index >= kDailyCheckupQuestionCount - 1;

    final Widget next = PrimaryButton(
      label: last ? S.dcFinish : S.dcNext,
      semanticHint: answered ? null : S.dcNeedAnswer,
      onPressed: answered && !_busy ? _next : null,
    );
    final Widget? back = _index == 0
        ? null
        : CuraTextButton(
            label: S.dcBack,
            onPressed: _busy ? null : () => _goTo(_index - 1),
          );
    final Widget footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Die Zeile behält ihre Höhe, damit nichts springt, sobald eine
        // Antwort steht; nur der Text verschwindet.
        Visibility(
          visible: !answered,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          // Für den Screenreader trägt der Hinweis am Knopf (`semanticHint`)
          // dieselbe Aussage; ein eigener Textknoten würde sich mit dem
          // Fragetext zu einem Sammelknoten über das ganze Sheet verbinden.
          child: ExcludeSemantics(
            child: Text(
              S.dcNeedAnswer,
              style: t.secondary.copyWith(color: c.text2),
            ),
          ),
        ),
        const SizedBox(height: CuraSpace.s2),
        if (large) ...<Widget>[
          next,
          if (back != null) ...<Widget>[
            const SizedBox(height: CuraSpace.s2),
            back,
          ],
        ] else
          Row(
            children: <Widget>[
              ?back,
              if (back != null) const SizedBox(width: CuraSpace.s2),
              Expanded(child: next),
            ],
          ),
      ],
    );

    final Widget questionText = Focus(
      focusNode: _questionFocus,
      child: Semantics(
        header: true,
        label: S.dcQuestionAnnounce(number, text),
        excludeSemantics: true,
        child: TweenAnimationBuilder<double>(
          key: ValueKey<int>(_index),
          tween: Tween<double>(begin: motion.reduced ? 1 : 0, end: 1),
          duration: motion.duration(CuraMotion.fastDuration),
          curve: CuraMotion.easing,
          builder: (BuildContext context, double o, Widget? child) =>
              Opacity(opacity: o, child: child),
          child: Text(text, style: t.title.copyWith(color: c.text1)),
        ),
      ),
    );

    final Widget scaleArea = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: fixedFooter ? CuraCheckupDim.dailyScaleAreaMinHeight : 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          questionText,
          const SizedBox(height: CuraSpace.s4),
          _scale(q, text),
        ],
      ),
    );

    final Widget body = Padding(
      padding: const EdgeInsets.only(top: CuraSpace.s2, bottom: CuraSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          scaleArea,
          if (!fixedFooter) ...<Widget>[
            const SizedBox(height: CuraSpace.s3),
            footer,
          ],
        ],
      ),
    );

    final Widget header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SheetTitleBar(title: S.dcEntryTitle),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CuraSpace.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Der Wert steht auch als Text; die Leiste selbst ist für den
              // Screenreader ausgeblendet, die Ansage trägt der Fragetext.
              ExcludeSemantics(
                child: Text(
                  S.dcEntryProgress(number),
                  style: t.secondary.copyWith(color: c.text2),
                ),
              ),
              const SizedBox(height: CuraSpace.s2),
              SegmentBar(
                count: kDailyCheckupQuestionCount,
                filled: _filled,
                todayIndex: _index,
                height: CuraSize.segmentBarMax,
              ),
              const SizedBox(height: CuraSpace.s2),
            ],
          ),
        ),
      ],
    );

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (DismissIntent _) {
              Navigator.of(context).maybePop();
              return null;
            },
          ),
        },
        child: CuraSheetFrame(
          header: header,
          body: body,
          footer: fixedFooter ? footer : null,
        ),
      ),
    );
  }
}
