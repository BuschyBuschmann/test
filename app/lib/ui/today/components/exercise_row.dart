// `ExerciseRow` (Design-Brief v3 4, 7.2, 7.3, 9): Übungszeile, mindestens
// 64 dp. Nummer (`rowNumber`), Name (`bodyStrong`), Meta („3 × 12 Wdh. · 6 Min“,
// bei erledigt mit „erledigt“, Name dann `text2`) und rechts ein Abhakfeld
// ([trailing], `DayBox`). Das Abhaken gibt es erst mit F2-4b (RF-B3 a): bis
// dahin fehlt das Feld, die Zeile zeigt ein Chevron und öffnet beim Tippen das
// Übungsdetail. [next] markiert die Übung „als Nächstes“ (Heute D) mit einem
// Balken in `leadText` am Rand und im Label für den Screenreader.
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/cura_pressable.dart';

class ExerciseRow extends StatelessWidget {
  const ExerciseRow({
    super.key,
    required this.number,
    required this.name,
    required this.meta,
    required this.semanticLabel,
    required this.onPressed,
    this.done = false,
    this.next = false,
    this.trailing,
    this.focusNode,
  });

  final int number;
  final String name;

  /// Umfang und Dauer („3 × 12 Wdh. · 6 Min“); „erledigt“ ergänzt die Zeile.
  final String meta;

  /// Screenreader-Label (ohne „erledigt“ und „als Nächstes“, die ergänzt die
  /// Zeile selbst).
  final String semanticLabel;
  final VoidCallback onPressed;
  final bool done;
  final bool next;

  /// Abhakfeld (`DayBox`); ohne Wert ein Chevron.
  final Widget? trailing;
  final FocusNode? focusNode;

  static const double _gap = CuraSpace.s1;

  @override
  Widget build(BuildContext context) {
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
                    SizedBox(
                      width: CuraTodayDim.rowNumberWidth,
                      child: Text(
                        S.countLabel(number),
                        style: t.rowNumber.copyWith(
                          color: done ? c.text2 : c.text1,
                        ),
                      ),
                    ),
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
                          Text(
                            shownMeta,
                            style: t.secondary.copyWith(color: c.text2),
                          ),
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
}
