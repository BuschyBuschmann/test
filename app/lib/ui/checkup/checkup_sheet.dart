// Sheet „Wie lief’s?“ (Ergänzung 4, Abschnitt 6): Pflichtfrage mit fünf
// Gesichtern, aufklappbare Details je Übung (Vierfachwahl, „Gewicht erhöht“,
// Gründe bei übersprungenen Übungen), Fußbereich „Speichern“ und „Später“.
// Der Entwurf liegt in einer [CheckupDraftBox] des Aufrufers: Schließen (X)
// oder Wegziehen kehrt zum Abschluss zurück, der Entwurf bleibt erhalten.
// Es entsteht höchstens ein `session_checkup_submit`: „Speichern“ sperrt sich
// während des Sendens selbst, und die Sitzung weist einen zweiten Aufruf ab.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/strings_de.dart';
import '../../logic/abschluss_view.dart';
import '../../logic/session_checkup_draft.dart';
import '../../logic/session_machine.dart' show SessionItem;
import '../../state/backend_session.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/rating_scale.dart';
import '../components/sheet_title_bar.dart';
import '../components/switch_row.dart';
import '../components/cura_pressable.dart';
import '../routes/cura_sheet_route.dart';

/// Umfang einer Übung im Blatt im Format von „Heute“ (`formatItemAmount`):
/// „2 × 10 Sek.“, „3 × 12 Wdh.“, „2 Min“, „3 Sätze“.
String checkupAmount(SessionItem i) {
  final int? sets = i.sets > 0 ? i.sets : null;
  final int? reps = (i.reps ?? 0) > 0 ? i.reps : null;
  final int? sec = (i.durationSec ?? 0) > 0 ? i.durationSec : null;
  if (sec != null) {
    final String per = (sec >= 60 && sec % 60 == 0)
        ? S.amountMinutes(sec ~/ 60)
        : S.amountSeconds(sec);
    return sets == null ? per : S.amountTimes(sets, per);
  }
  if (reps != null) {
    final String per = S.amountReps(reps);
    return sets == null ? per : S.amountTimes(sets, per);
  }
  return sets == null ? '' : S.amountSets(sets);
}

/// Wie das Sheet endete.
enum CheckupExit {
  /// „Speichern“: der Check-up ist eingereiht.
  saved,

  /// „Später“: der Eintrag steht bis Tagesende auf Heute.
  later,
}

/// Hält den Entwurf, solange der Aufrufer (Abschluss, Heute) ihn braucht.
class CheckupDraftBox {
  CheckupDraft? draft;
}

class CheckupSheet extends StatefulWidget {
  const CheckupSheet({
    super.key,
    required this.session,
    required this.box,
    required this.view,
    required this.nameOf,
  });

  final BackendSession session;
  final CheckupDraftBox box;

  /// Einheit und Woche für die Zeile unter dem Titel.
  final AbschlussView? view;

  /// Name zu einer Position des Entwurfs.
  final String Function(CheckupBlock block) nameOf;

  static CuraSheetRoute<CheckupExit> route(
    BuildContext context, {
    required BackendSession session,
    required CheckupDraftBox box,
    required AbschlussView? view,
    required String Function(CheckupBlock block) nameOf,
  }) => CuraSheetRoute<CheckupExit>(
    context: context,
    routeLabel: S.checkupRouteLabel,
    builder: (BuildContext sheetContext) =>
        CheckupSheet(session: session, box: box, view: view, nameOf: nameOf),
  );

  @override
  State<CheckupSheet> createState() => _CheckupSheetState();
}

class _CheckupSheetState extends State<CheckupSheet> {
  late CheckupDraft? _draft;
  late bool _open;
  bool _busy = false;
  final GlobalKey _revealKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _draft = widget.box.draft ??= widget.session.checkupDraft();
    _open = _draft?.opensDetails ?? false;
    if (_open) {
      // Klappen die Details von selbst auf (Schmerz-Vorbelegung), bleibt die
      // vorbelegte Wahl im sichtbaren Bereich.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final BuildContext? target = _revealKey.currentContext;
        if (!mounted || target == null || !target.mounted) return;
        unawaited(
          Scrollable.ensureVisible(
            target,
            duration: Duration.zero,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ),
        );
      });
    }
  }

  void _set(CheckupDraft next) {
    widget.box.draft = next;
    setState(() => _draft = next);
  }

  Future<void> _save() async {
    final CheckupDraft? d = _draft;
    if (d == null || !d.canSave || _busy) return;
    setState(() => _busy = true);
    PlanWrite result = PlanWrite.unavailable;
    try {
      result = await widget.session.submitSessionCheckup(d);
    } on Object catch (e) {
      debugPrint('Check-up nicht gespeichert: ${e.runtimeType}');
    }
    if (!mounted) return;
    if (result == PlanWrite.applied) {
      Navigator.of(context).pop(CheckupExit.saved);
      return;
    }
    setState(() => _busy = false);
  }

  Future<void> _later() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.session.postponeCheckup();
    } on Object catch (e) {
      debugPrint('Später nicht gesetzt: ${e.runtimeType}');
    }
    if (!mounted) return;
    Navigator.of(context).pop(CheckupExit.later);
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final CheckupDraft? d = _draft;
    final AbschlussView? v = widget.view;
    final Size size = MediaQuery.sizeOf(context);
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);
    final bool fixedFooter =
        size.height >= CuraCheckupDim.footerFixedMinHeight &&
        scale < CuraCheckupDim.stackFromScale;
    final bool canSave = d != null && d.canSave && !_busy;

    final Widget footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Die Zeile behält ihre Höhe, damit nichts springt, sobald eine
        // Bewertung steht; nur der Text verschwindet.
        Visibility(
          visible: d == null || !d.canSave,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Text(
            S.cuNeedRating,
            style: t.secondary.copyWith(color: c.text2),
          ),
        ),
        const SizedBox(height: CuraSpace.s2),
        PrimaryButton(
          label: S.cuSave,
          semanticHint: d == null || !d.canSave ? S.cuNeedRating : null,
          onPressed: canSave ? () => unawaited(_save()) : null,
        ),
        const SizedBox(height: CuraSpace.s2),
        CuraTextButton(
          label: S.later,
          onPressed: _busy ? null : () => unawaited(_later()),
        ),
      ],
    );

    // Den seitlichen Rand setzt der Rahmen des Sheets (kein zweiter Rand).
    final Widget body = Padding(
      padding: const EdgeInsets.only(bottom: CuraSpace.s4),
      child: d == null
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                RatingScale(
                  value: d.rating,
                  groupLabel: S.checkupQuestion,
                  onChanged: (int r) => _set(d.withRating(r)),
                ),
                if (d.hasDetails) ...<Widget>[
                  const SizedBox(height: CuraSpace.s2),
                  _DetailsRow(
                    open: _open,
                    onToggle: () => setState(() => _open = !_open),
                  ),
                  if (_open) ...<Widget>[
                    const SizedBox(height: CuraSpace.s3),
                    _Details(
                      draft: d,
                      nameOf: widget.nameOf,
                      onChanged: _set,
                      revealKey: _revealKey,
                    ),
                  ],
                ],
                const SizedBox(height: CuraSpace.s3),
                if (!fixedFooter) footer,
              ],
            ),
    );

    return CuraSheetFrame(
      header: SheetTitleBar(
        title: S.checkupQuestion,
        subtitle: v == null ? null : S.cuSubtitle(v.unitName, v.week),
      ),
      body: body,
      // Rand und Safe Area setzt der Rahmen.
      footer: fixedFooter ? footer : null,
    );
  }
}

/// Zeile „Details je Übung?“ (56 dp, Karte mit Haarlinie).
class _DetailsRow extends StatelessWidget {
  const _DetailsRow({required this.open, required this.onToggle});

  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraPressable(
      onPressed: onToggle,
      semanticLabel: S.cuDetailsLabel(open),
      ringRadius: CuraRadius.card,
      builder: (BuildContext context, bool pressed) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraSize.listRowMinHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(CuraRadius.card),
            border: Border.all(
              color: c.cardBorder,
              width: c.highContrast
                  ? CuraSize.controlBorder
                  : CuraSize.hairline,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CuraSpace.s3,
              vertical: CuraSpace.s2,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    S.cuDetails,
                    style: t.bodyStrong.copyWith(color: c.text1),
                  ),
                ),
                const SizedBox(width: CuraSpace.s2),
                Text(
                  S.cuDetailsOptional,
                  style: t.secondary.copyWith(color: c.text2),
                ),
                const SizedBox(width: CuraSpace.s2),
                CuraIcon(
                  open ? CuraIcons.chevronUp : CuraIcons.chevronDown,
                  color: c.text2,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Blöcke je Übung, durch Haarlinien getrennt.
class _Details extends StatelessWidget {
  const _Details({
    required this.draft,
    required this.nameOf,
    required this.onChanged,
    required this.revealKey,
  });

  /// Markiert den ersten Block mit vorbelegter Wahl (für das Sichtbarhalten).
  final GlobalKey revealKey;

  final CheckupDraft draft;
  final String Function(CheckupBlock block) nameOf;
  final ValueChanged<CheckupDraft> onChanged;

  static const List<String> _difficulty = <String>[
    S.diffEasy,
    S.diffRight,
    S.diffHard,
    S.diffPain,
  ];
  static const List<String> _reasons = <String>[
    S.skipTime,
    S.skipPain,
    S.skipMaterial,
    S.skipOther,
  ];

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<Widget> out = <Widget>[];
    final int revealAt = draft.blocks.indexWhere(
      (CheckupBlock b) => b.difficulty != null || b.skipReason != null,
    );
    for (int i = 0; i < draft.blocks.length; i++) {
      final CheckupBlock b = draft.blocks[i];
      final String name = nameOf(b);
      if (i > 0) {
        out.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: CuraSpace.s4),
            child: SizedBox(
              height: CuraSize.hairline,
              child: ColoredBox(color: c.hair),
            ),
          ),
        );
      }
      out.add(
        Semantics(
          key: i == revealAt ? revealKey : null,
          container: true,
          explicitChildNodes: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(name, style: t.bodyStrong.copyWith(color: c.text1)),
              if (!b.skipped)
                Text(
                  checkupAmount(b.item),
                  style: t.secondary.copyWith(color: c.text2),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: CuraSpace.s1),
                  child: Row(
                    children: <Widget>[
                      CuraIcon(
                        CuraIcons.skip,
                        color: c.text2,
                        size: CuraCheckupDim.skipGlyph,
                      ),
                      const SizedBox(width: CuraSpace.s1),
                      Text(
                        S.cuSkipped,
                        style: t.secondary.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: CuraSpace.s3),
              if (b.skipped) ...<Widget>[
                Text(S.cuWhySkipped, style: t.body.copyWith(color: c.text1)),
                const SizedBox(height: CuraSpace.s2),
                StepScale(
                  labels: _reasons,
                  alwaysRows: true,
                  groupLabel: S.cuWhySkippedGroup(name),
                  selected: b.skipReason?.index,
                  onSelected: (int k) => onChanged(
                    draft.toggleSkipReason(b.itemId, SkipReason.values[k]),
                  ),
                ),
              ] else ...<Widget>[
                StepScale(
                  labels: _difficulty,
                  groupLabel: S.cuDifficultyGroup(name),
                  selected: b.difficulty?.index,
                  onSelected: (int k) => onChanged(
                    draft.toggleDifficulty(
                      b.itemId,
                      CheckupDifficulty.values[k],
                    ),
                  ),
                ),
                if (b.hasWeight) ...<Widget>[
                  const SizedBox(height: CuraSpace.s2),
                  SwitchRow(
                    title: S.weightIncreased,
                    value: b.weightIncreased,
                    onChanged: (bool on) =>
                        onChanged(draft.setWeightIncreased(b.itemId, on)),
                  ),
                ],
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: out,
    );
  }
}
