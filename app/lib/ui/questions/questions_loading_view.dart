// Ladeansicht der Fragenliste (Ergänzung 5, 7.3): statische Platzhalter in
// Zeilenform (`raised`), höchstens 300 ms ohne Bewegung; danach der
// Fortschrittskreis und „Deine Fragen werden geladen“ als Live-Region. Die
// Eingabe darüber bleibt nutzbar. Kein Shimmer.
import 'dart:async';

import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';
import '../../theme/cura_typography.dart';

class QuestionsLoadingView extends StatefulWidget {
  const QuestionsLoadingView({super.key});

  @override
  State<QuestionsLoadingView> createState() => _QuestionsLoadingViewState();
}

class _QuestionsLoadingViewState extends State<QuestionsLoadingView> {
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

  Widget _block(CuraColors c) => SizedBox(
    height: CuraQuestionDim.entryMinHeight,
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
      label: S.askLoading,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _block(c),
            const SizedBox(height: CuraSpace.s3),
            _block(c),
            if (_ring) ...<Widget>[
              const SizedBox(height: CuraSpace.s4),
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
                  Flexible(
                    child: Text(
                      S.askLoading,
                      style: t.body.copyWith(color: c.text2),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
