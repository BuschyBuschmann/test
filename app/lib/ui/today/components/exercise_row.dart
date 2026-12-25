// `ExerciseRow` (Design-Brief v3 4, 7.2, 7.3, 9): Übungszeile, mindestens
// 64 dp. Nummer (`rowNumber`), Name (`bodyStrong`), Meta („3 × 12 Wdh. · 6 Min“,
// bei erledigt mit „erledigt“, Name dann `text2`) und rechts ein Abhakfeld
// ([trailing], `DayBox`). Das Abhaken gibt es erst mit F2-4b (RF-B3 a): bis
// dahin fehlt das Feld, die Zeile zeigt ein Chevron und öffnet beim Tippen das
// Übungsdetail. Im Backend-Modus (F2-4b2) trägt die Zeile ein Abhakfeld
// ([check]): `DayBox` (Treffer 48 dp) mit eigenem Label „Übung …, erledigt“;
// die Zeile selbst öffnet dann nur noch, wenn ein [onPressed] gesetzt ist.
// [next] markiert die Übung „als Nächstes“ (Heute D) mit einem
// Balken in `leadText` am Rand und im Label für den Screenreader.
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../../logic/path_view_model.dart' show UnitState;
import '../../components/cura_pressable.dart';
import '../../path/schedule/day_box.dart';

/// Abhakfeld einer Zeile (Backend-Modus).
class ExerciseCheck {
  const ExerciseCheck({
    required this.checked,
    required this.onToggle,
    required this.label,
    required this.hint,
    this.focusNode,
  });

  final bool checked;
  final VoidCallback onToggle;

  /// Screenreader-Label („Übung …, erledigt“, `S.exerciseCheckLabel`).
  final String label;

  /// Screenreader-Hinweis („Doppeltippen zum Abhaken“).
  final String hint;
  final FocusNode? focusNode;
}

class ExerciseRow extends StatelessWidget {
  const ExerciseRow({
    super.key,
    required this.number,
    required this.name,
    required this.meta,
    required this.semanticLabel,
    required this.onPressed,
    this.check,
    this.done = false,
    this.next = false,
    this.trailing,
    this.focusNode,
    this.tag,
    this.imageTile,
  });

  final int number;
  final String name;

  /// Umfang und Dauer („3 × 12 Wdh. · 6 Min“); „erledigt“ ergänzt die Zeile.
  final String meta;

  /// Screenreader-Label (ohne „erledigt“ und „als Nächstes“, die ergänzt die
  /// Zeile selbst).
  final String semanticLabel;

  /// Tipp auf die Zeile (Detail bzw. Auswahl); `null` = Zeile ohne Tipp (nur
  /// mit [check]).
  final VoidCallback? onPressed;

  /// Abhakfeld statt Chevron; die Zeile besteht dann aus Text (links) und dem
  /// Feld (rechts) als getrennten Bedienzielen.
  final ExerciseCheck? check;
  final bool done;
  final bool next;

  /// Abhakfeld (`DayBox`); ohne Wert ein Chevron.
  final Widget? trailing;
  final FocusNode? focusNode;

  /// Chip in der Meta-Zeile („gekürzt“, „Leichtere Variante“); bricht unter
  /// den Umfang, wenn die Breite nicht reicht.
  final Widget? tag;

  /// Bildkachel 48 dp statt der Nummer (Brief E-V3-12, 7.1). Der Aufrufer setzt
  /// sie bei **allen** Zeilen einer Liste oder bei keiner, damit die Spalte
  /// nicht springt; die Kachel ist für den Screenreader ausgeblendet, das
  /// Label der Zeile bleibt.
  final Widget? imageTile;

  /// Spalte links: Kachel oder Nummer.
  Widget _leading(CuraTypography t, CuraColors c) =>
      imageTile ??
      SizedBox(
        width: CuraTodayDim.rowNumberWidth,
        child: Text(
          S.countLabel(number),
          style: t.rowNumber.copyWith(color: done ? c.text2 : c.text1),
        ),
      );

  static const double _gap = CuraSpace.s1;

  @override
  Widget build(BuildContext context) {
    if (check != null) return _buildChecked(context, check!);
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String shownMeta = done ? S.labelWithMeta(meta, S.statusDone) : meta;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _gap),
      child: CuraPressable(
        onPressed: onPressed,
        focusNode: focusNode,
        ringRadius: CuraRadius.tile,
        semanticLabel: S.exerciseRowLabel(
          semanticLabel,
          done: done,
          next: next,
        ),
        builder: (BuildContext context, bool pressed) => ConstrainedBox(
          // 64 dp Zeile, die Trefferfläche 56 dp: zwischen zwei Zeilen bleiben
          // 8 dp Abstand der Bedienziele (Brief 3.3).
          constraints: const BoxConstraints(
            minHeight: CuraSize.exerciseRow - _gap - _gap,
          ),
          child: Stack(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CuraSpace.s4,
                  vertical: CuraSpace.s2,
                ),
                child: Row(
                  children: <Widget>[
                    _leading(t, c),
                    const SizedBox(width: CuraSpace.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            name,
                            style: t.bodyStrong.copyWith(
                              color: done ? c.text2 : c.text1,
                            ),
                          ),
                          _metaLine(shownMeta, t, c),
                        ],
                      ),
                    ),
                    const SizedBox(width: CuraSpace.s2),
                    trailing ??
                        CuraIcon(CuraIcons.chevronRight, color: c.text2),
                  ],
                ),
              ),
              if (next)
                Positioned(
                  left: 0,
                  top: CuraSpace.s2,
                  bottom: CuraSpace.s2,
                  width: CuraTodayDim.nextBar,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.leadText,
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(
                          CuraTodayDim.nextBar * CuraDim.half,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Meta-Zeile; mit [tag] steht der Chip daneben oder darunter.
  Widget _metaLine(String shownMeta, CuraTypography t, CuraColors c) {
    final Widget text = Text(
      shownMeta,
      style: t.secondary.copyWith(color: c.text2),
    );
    final Widget? chip = tag;
    if (chip == null) return text;
    return Padding(
      padding: const EdgeInsets.only(top: CuraSpace.s1),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: CuraSpace.s2,
        runSpacing: CuraSpace.s1,
        children: <Widget>[text, chip],
      ),
    );
  }

  /// Zeile mit Abhakfeld: Text links (tippbar nur mit [onPressed]), Feld rechts.
  Widget _buildChecked(BuildContext context, ExerciseCheck check) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String shownMeta = done ? S.labelWithMeta(meta, S.statusDone) : meta;
    final String label = S.exerciseRowLabel(semanticLabel, next: next);
    Widget text(bool pressed) => Padding(
      padding: const EdgeInsets.only(
        left: CuraSpace.s4,
        top: CuraSpace.s1,
        bottom: CuraSpace.s1,
      ),
      child: Row(
        children: <Widget>[
          _leading(t, c),
          const SizedBox(width: CuraSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  style: t.bodyStrong.copyWith(color: done ? c.text2 : c.text1),
                ),
                _metaLine(shownMeta, t, c),
              ],
            ),
          ),
        ],
      ),
    );
    final VoidCallback? tap = onPressed;
    final Widget left = tap == null
        ? Semantics(
            container: true,
            label: label,
            excludeSemantics: true,
            child: text(false),
          )
        : CuraPressable(
            onPressed: tap,
            focusNode: focusNode,
            ringRadius: CuraRadius.tile,
            semanticLabel: label,
            builder: (BuildContext context, bool pressed) => text(pressed),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _gap),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CuraSize.exerciseRow - _gap - _gap,
        ),
        child: Stack(
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: left),
                const SizedBox(width: CuraSpace.s2),
                Padding(
                  padding: const EdgeInsets.only(right: CuraSpace.s2),
                  child: DayBox(
                    state: check.checked ? UnitState.done : UnitState.open,
                    onPressed: check.onToggle,
                    semanticLabel: check.label,
                    semanticHint: check.hint,
                    focusNode: check.focusNode,
                  ),
                ),
              ],
            ),
            if (next)
              Positioned(
                left: 0,
                top: CuraSpace.s2,
                bottom: CuraSpace.s2,
                width: CuraTodayDim.nextBar,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.leadText,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(
                        CuraTodayDim.nextBar * CuraDim.half,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
