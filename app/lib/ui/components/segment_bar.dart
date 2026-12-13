// `SegmentBar` (Design-Brief v3 4): die Signatur der App. n Segmente, Höhe 4
// bis 6 dp, Abstand 4 dp, Radius halbe Höhe. Erledigt gefüllt, offen als
// Fläche, „heute offen“ als Rahmen 1,5 dp. Der Wert steht immer zusätzlich als
// Text (Aufrufer); die Leiste selbst ist für den Screenreader ausgeblendet.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';

/// Grund der Leiste: `card` (Segment `leadText`, offen `raised`), `board`
/// (Tafel: `boardNum`) oder `lead` (Moosfläche: `onLead`).
enum SegmentBarTone { card, board, lead }

class SegmentBar extends StatelessWidget {
  const SegmentBar({
    super.key,
    required this.count,
    required this.filled,
    this.todayIndex,
    this.starIndex,
    this.tone = SegmentBarTone.card,
    this.height = CuraSize.segmentBarMax,
  }) : assert(count > 0),
       assert(filled >= 0 && filled <= count);

  /// Anzahl der Segmente.
  final int count;

  /// Erledigte Segmente (die ersten [filled]).
  final int filled;

  /// „Heute offen“: dieses Segment trägt einen Rahmen.
  final int? todayIndex;

  /// Dieses Segment trägt darunter einen Stern (Ziel-Training, 12 dp).
  final int? starIndex;
  final SegmentBarTone tone;
  final double height;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraMotion motion = CuraMotion.of(context);
    final (Color fill, Color open, Color frame, Color star) = switch (tone) {
      SegmentBarTone.card => (c.leadText, c.raised, c.leadText, c.text3),
      SegmentBarTone.board => (
        c.boardNum,
        c.isDark
            ? c.raised
            : c.onLead.withValues(alpha: CuraDim.openOnLeadAlpha),
        c.boardNum,
        c.boardText2,
      ),
      SegmentBarTone.lead => (
        c.onLead,
        c.onLead.withValues(alpha: CuraDim.openOnLeadAlpha),
        c.onLead,
        c.onLead2,
      ),
    };
    // Ein leeres Segment trägt immer eine Kontur von 1 dp (`segmentOpenEdge`,
    // Brief E-V3-8 Abschnitt 11): `control` auf `card` und dunkler Tafel,
    // `onLead2` auf Moos (`lead`, helle Tafel).
    final bool onMoss =
        tone == SegmentBarTone.lead ||
        (tone == SegmentBarTone.board && !c.isDark);
    final Color edge = c.segmentOpenEdge(onMoss: onMoss);
    return ExcludeSemantics(
      child: Row(
        children: <Widget>[
          for (int i = 0; i < count; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: CuraSize.segmentGapV3),
            Expanded(
              child: Column(
                children: <Widget>[
                  AnimatedContainer(
                    duration: motion.duration(CuraMotion.slowDuration),
                    curve: CuraMotion.easing,
                    height: height,
                    decoration: BoxDecoration(
                      color: i < filled ? fill : open,
                      borderRadius: BorderRadius.circular(
                        height * CuraDim.half,
                      ),
                      border: i == todayIndex && i >= filled
                          ? Border.all(
                              color: frame,
                              width: CuraSize.controlBorder,
                            )
                          : (i >= filled
                                ? Border.all(
                                    color: edge,
                                    width: CuraSize.hairline,
                                  )
                                : null),
                    ),
                  ),
                  if (starIndex != null)
                    SizedBox(
                      height: CuraDim.starUnderSegment + CuraSpace.s1,
                      child: i == starIndex
                          ? Padding(
                              padding: const EdgeInsets.only(top: CuraSpace.s1),
                              child: CuraIcon(
                                CuraIcons.star,
                                color: star,
                                size: CuraDim.starUnderSegment,
                              ),
                            )
                          : null,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
