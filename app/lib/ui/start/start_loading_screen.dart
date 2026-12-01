// Ladeansicht des Starts (Design-Brief v3 8, A-33; `StartGate`): statische Platzhalter in
// `raised` (Form der Inhalte: Titel, Karte, Zeilen), höchstens 300 ms ohne
// Bewegung; danach der Fortschrittskreis (die einzige Dauerschleife) und der
// Text „Wird geladen“ als Live-Region. Kein Shimmer, keine künstliche
// Verzögerung. Bei „Bewegung reduzieren“ steht der Kreis still (Text trägt).
import 'dart:async';

import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';
import '../../theme/cura_typography.dart';

class StartLoadingScreen extends StatefulWidget {
  const StartLoadingScreen({super.key});

  @override
  State<StartLoadingScreen> createState() => _StartLoadingScreenState();
}

class _StartLoadingScreenState extends State<StartLoadingScreen> {
  Timer? _timer;

  /// Der Kreis erscheint erst nach 300 ms.
  bool _ring = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(CuraMotion.busyDelay, () {
      if (mounted) setState(() => _ring = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _block(CuraColors c, double height, {double? widthFactor}) {
    final Widget box = SizedBox(
      height: height,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(CuraRadius.card),
        ),
      ),
    );
    return widthFactor == null
        ? box
        : Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(widthFactor: widthFactor, child: box),
          );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      liveRegion: true,
      label: S.loading,
      child: ExcludeSemantics(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              // Nur ein Platzhalterbild: bei wenig Höhe (Tastatur, Querformat)
              // wird abgeschnitten statt zu überlaufen.
              const double inset = CuraSpace.pageMargin;
              return SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(inset),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: box.maxHeight - (inset + inset),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _block(c, CuraSpace.s8, widthFactor: 0.4),
                      const SizedBox(height: CuraSpace.s4),
                      _block(c, CuraDim.loadingCardHeight),
                      const SizedBox(height: CuraSpace.s4),
                      _block(c, CuraDim.loadingRowHeight),
                      const SizedBox(height: CuraSpace.s2),
                      _block(c, CuraDim.loadingRowHeight),
                      const SizedBox(height: CuraSpace.s2),
                      _block(c, CuraDim.loadingRowHeight),
                      const SizedBox(height: CuraSpace.s6),
                      if (_ring)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            SizedBox.square(
                              dimension: CuraDim.progressSize,
                              child: CircularProgressIndicator(
                                strokeWidth: CuraDim.progressStroke,
                                color: c.text1,
                              ),
                            ),
                            const SizedBox(width: CuraSpace.s3),
                            Text(
                              S.loading,
                              style: t.body.copyWith(color: c.text2),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
