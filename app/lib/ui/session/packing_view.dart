// Packliste der Session (Brief E-V3-8, Abschnitt 4): „Du brauchst heute“.
// Haken sind eine Gedächtnisstütze, keine Bedingung: „Los geht’s“ ist immer
// aktiv. Fehlt Material, tauscht „Übung tauschen“ die betroffene Übung.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/path_view_model.dart' show UnitState;
import '../../logic/packing_list.dart';
import '../../logic/session_machine.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_icon_button.dart';
import '../components/manny.dart';
import '../components/notice_card.dart';
import '../components/cura_pressable.dart';
import '../components/sheet_title_bar.dart';
import '../path/schedule/day_box.dart';
import '../../theme/cura_icons.dart';
import '../routes/cura_sheet_route.dart';
import 'exercise_view.dart' show sessionStacked;
import 'session_format.dart';

/// Umfang einer Übung der Session („3 × 12 Wdh.“).
String sessionAmount(SessionItem i) {
  final int? reps = i.reps;
  final int? dur = i.durationSec;
  if (dur != null) return S.amountTimes(i.sets, formatClock(dur));
  if (reps != null) return S.amountTimes(i.sets, S.amountReps(reps));
  return S.amountSets(i.sets);
}

/// Höhe der festen Leiste mit „Los geht’s“ (Knopf plus Abstände); die
/// Snackbar steht darüber.
const double kPackingBarHeight =
    CuraSize.primaryButton + CuraSpace.s2 + CuraSpace.s4;

/// „Los geht’s“ steht fest unten (UI-L4-28); ab 130 % Schrift oder bei
/// Höhe unter 600 dp am Ende des Scrollinhalts.
bool packingButtonFixed(BuildContext context) {
  final double height = MediaQuery.sizeOf(context).height;
  final double scale = MediaQuery.textScalerOf(context)
      .scale(CuraSize.textScaleUnit);
  return height >= CuraSessionDim.imageSmallBelowHeight &&
      scale < CuraSessionDim.stackFromScale;
}

class PackingView extends StatelessWidget {
  const PackingView({
    super.key,
    required this.state,
    required this.entries,
    required this.nameOf,
    required this.hasCandidate,
    required this.titleFocus,
    required this.onToggle,
    required this.onSwap,
    required this.onStart,
    required this.onClose,
  });

  final SessionState state;
  final List<PackingEntry> entries;

  /// Name der Übung zur Plan-Position.
  final String Function(String itemId) nameOf;

  /// Gibt es für die Plan-Position einen Tausch-Kandidaten?
  final bool Function(String itemId) hasCandidate;
  final FocusNode titleFocus;
  final void Function(PackingEntry entry) onToggle;
  final void Function(PackingEntry entry) onSwap;
  final VoidCallback onStart;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool stacked = sessionStacked(context);
    final Widget title = Focus(
      focusNode: titleFocus,
      child: Semantics(
        header: true,
        child: Text(S.packTitle, style: t.titleXL.copyWith(color: c.text1)),
      ),
    );
    final Widget list = entries.isEmpty
        ? NoticeCard(
            kind: NoticeKind.info,
            title: S.packEmptyTitle,
            message: S.packEmptyLine,
            leading: const MannyIllustration(
              height: CuraSessionDim.mannyPackEmpty,
              pose: MannyPose.training,
              excludeSemantics: true,
            ),
          )
        : DecoratedBox(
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
            child: Column(
              children: <Widget>[
                for (int i = 0; i < entries.length; i++) ...<Widget>[
                  if (i > 0)
                    SizedBox(
                      height: CuraSize.hairline,
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: c.hair),
                      ),
                    ),
                  _PackRow(
                    entry: entries[i],
                    checked: state.packed.contains(entries[i].key),
                    forNames: S.packFor(
                      <String>[
                        for (final String id in entries[i].itemIds) nameOf(id),
                      ].join(', '),
                    ),
                    anyCandidate: entries[i].itemIds.any(hasCandidate),
                    stacked: stacked,
                    onToggle: () => onToggle(entries[i]),
                    onSwap: () => onSwap(entries[i]),
                  ),
                ],
              ],
            ),
          );
    final bool fixed = packingButtonFixed(context);
    final Widget go = PrimaryButton(label: S.packGo, onPressed: onStart);
    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Align(
          alignment: Alignment.centerLeft,
          child: CuraIconButton(
            icon: CuraIcons.close,
            tooltip: S.close,
            onPressed: onClose,
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: title),
            // Bei leerer Liste bleibt nur der Manny in der Karte.
            if (!stacked && entries.isNotEmpty) ...<Widget>[
              const SizedBox(width: CuraSpace.s3),
              const MannyIllustration(
                height: CuraSessionDim.mannyPack,
                pose: MannyPose.training,
                excludeSemantics: true,
              ),
            ],
          ],
        ),
        const SizedBox(height: CuraSpace.s2),
        Text(S.packHint, style: t.secondary.copyWith(color: c.text2)),
        const SizedBox(height: CuraSpace.s4),
        list,
        const SizedBox(height: CuraSpace.s4),
        if (!fixed) ...<Widget>[go, const SizedBox(height: CuraSpace.s4)],
      ],
    );
    if (!fixed) return content;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: CuraSpace.pageMargin,
            ),
            child: content,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CuraSpace.pageMargin,
            CuraSpace.s2,
            CuraSpace.pageMargin,
            CuraSpace.s4,
          ),
          child: go,
        ),
      ],
    );
  }
}

class _PackRow extends StatelessWidget {
  const _PackRow({
    required this.entry,
    required this.checked,
    required this.forNames,
    required this.anyCandidate,
    required this.stacked,
    required this.onToggle,
    required this.onSwap,
  });

  final PackingEntry entry;
  final bool checked;
  final String forNames;
  final bool anyCandidate;
  final bool stacked;
  final VoidCallback onToggle;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CuraSessionDim.packRowMin),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraSpace.s3,
          vertical: CuraSpace.s1,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DayBox(
              state: checked ? UnitState.done : UnitState.open,
              onPressed: onToggle,
              semanticLabel: S.packRowLabel(entry.label, forNames, checked),
            ),
            const SizedBox(width: CuraSpace.s2),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: CuraSpace.s3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Text(
                        entry.label,
                        style: t.bodyStrong.copyWith(
                          color: checked ? c.text2 : c.text1,
                        ),
                      ),
                    ),
                    ExcludeSemantics(
                      child: Text(
                        forNames,
                        style: t.secondary.copyWith(color: c.text2),
                      ),
                    ),
                    if (!checked && anyCandidate)
                      Align(
                        alignment: stacked
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: CuraTextButton(
                          label: S.packSwap,
                          semanticLabel: S.packSwapLabel(entry.label),
                          flushStart: stacked,
                          onPressed: onSwap,
                        ),
                      )
                    else if (!checked)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: CuraSpace.s2,
                        ),
                        child: Text(
                          S.packNoSwap,
                          style: t.secondary.copyWith(color: c.text2),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sheet „Welche Übung tauschen?“: liefert die gewählte Plan-Position.
CuraSheetRoute<String> swapChoiceRoute(
  BuildContext context, {
  required SessionState state,
  required List<String> itemIds,
  required String Function(String itemId) nameOf,
  required bool Function(String itemId) hasCandidate,
}) {
  return CuraSheetRoute<String>(
    context: context,
    routeLabel: S.packSwapWhich,
    builder: (BuildContext sheetContext) {
      final CuraColors c = CuraColors.of(sheetContext);
      final CuraTypography t = CuraTypography.of(sheetContext);
      return CuraSheetFrame(
        header: const SheetTitleBar(title: S.packSwapWhich),
        body: Padding(
          padding: const EdgeInsets.only(bottom: CuraSpace.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < itemIds.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: CuraSpace.s2),
                _swapRow(
                  sheetContext,
                  c,
                  t,
                  state,
                  itemIds[i],
                  nameOf(itemIds[i]),
                  hasCandidate(itemIds[i]),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

Widget _swapRow(
  BuildContext context,
  CuraColors c,
  CuraTypography t,
  SessionState state,
  String id,
  String name,
  bool enabled,
) {
  final SessionItem item = state.items.firstWhere(
    (SessionItem i) => i.itemId == id,
  );
  final String amount = sessionAmount(item);
  return CuraPressable(
    onPressed: enabled ? () => Navigator.of(context).pop(id) : null,
    enabled: enabled,
    ringRadius: CuraRadius.control,
    semanticLabel: S.swapRowLabel(name, amount, enabled),
    builder: (BuildContext context, bool pressed) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CuraSessionDim.swapRowMin),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                name,
                style: t.bodyStrong.copyWith(
                  color: enabled ? c.text1 : c.text3,
                ),
              ),
              Text(
                enabled ? amount : S.packNoSwap,
                style: t.secondary.copyWith(color: enabled ? c.text2 : c.text3),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
