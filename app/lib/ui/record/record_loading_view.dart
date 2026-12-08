// Ladeansicht der Akte (Plan 9 „Akte“, A11-Abweichung wie b1/b2; Design-Brief
// v3 8): statische Platzhalter in `raised` in der Form der Karten, höchstens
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

class RecordLoadingView extends StatefulWidget {
  const RecordLoadingView({super.key});

  @override
  State<RecordLoadingView> createState() => _RecordLoadingViewState();
}

class _RecordLoadingViewState extends State<RecordLoadingView> {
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

  Widget _block(CuraColors c, double height) => SizedBox(
    height: height,
    width: double.infinity,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: BorderRadius.circular(CuraRadius.card),
      ),
    ),
  );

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
          padding: const EdgeInsets.all(CuraSpace.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _block(c, CuraTodayDim.loadingRow * 2),
              const SizedBox(height: CuraSpace.s3),
              _block(c, CuraTodayDim.loadingRow),
              const SizedBox(height: CuraSpace.s3),
              _block(c, CuraTodayDim.loadingRow * 2),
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
                    Text(S.loading, style: t.body.copyWith(color: c.text2)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
