// Ladeansicht des Tabs Heute (Design-Brief v3 8, A-33): statische Platzhalter
// in `raised` in der Form der Inhalte (Tafel, Zeitwahl, Zeilen), höchstens
// 300 ms ohne Bewegung; danach der Fortschrittskreis (die einzige Dauerschleife)
// und „Wird geladen“ als Live-Region. Kein Shimmer, keine künstliche
// Verzögerung. Bei „Bewegung reduzieren“ steht der Kreis still (der Text trägt).
import 'dart:async';

import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';
import '../../theme/cura_typography.dart';

class TodayLoadingView extends StatefulWidget {
  const TodayLoadingView({super.key});

  @override
  State<TodayLoadingView> createState() => _TodayLoadingViewState();
}

class _TodayLoadingViewState extends State<TodayLoadingView> {
  Timer? _timer;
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

  Widget _block(
    CuraColors c,
    double height, {
    double radius = CuraRadius.card,
  }) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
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
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                height: CuraTodayDim.loadingBoard,
                child: ColoredBox(color: c.raised),
              ),
              Padding(
                padding: const EdgeInsets.all(CuraSpace.pageMargin),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _block(c, CuraDim.segmentVisible + CuraSpace.s2),
                    const SizedBox(height: CuraSpace.s4),
                    _block(c, CuraTodayDim.loadingRow),
                    const SizedBox(height: CuraSpace.s2),
                    _block(c, CuraTodayDim.loadingRow),
                    const SizedBox(height: CuraSpace.s2),
                    _block(c, CuraTodayDim.loadingRow),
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
            ],
          ),
        ),
      ),
    );
  }
}
