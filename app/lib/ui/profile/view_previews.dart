// Mini-Vorschauen der Ansichtswahl in „Darstellung“ (Design-Brief v3 5.2,
// Mockup `v4d-profil-darstellung`): Anzeigetafel und Kartenstapel (Heute),
// Eisberg und Spielplan (Pfad). Reine Dekoration: vom Screenreader
// ausgeblendet, feste Größe unabhängig von der Schriftskalierung, nur Farben
// aus den Tokens. Der Eisberg-Entwurf nutzt die Himmels- und Meerfarben aus
// `sky_tokens` (kein Verlauf, kein Bild).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../theme/sky_tokens.dart';

class _PreviewFrame extends StatelessWidget {
  const _PreviewFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: SizedBox(
          height: CuraDim.previewHeight,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(CuraRadius.tile),
            child: ColoredBox(color: c.raised, child: child),
          ),
        ),
      ),
    );
  }
}

/// Anzeigetafel: Moosband mit der Beispielzahl, darunter die Seitenfläche.
class BoardPreview extends StatelessWidget {
  const BoardPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return _PreviewFrame(
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          height: CuraDim.previewBoardBand,
          width: double.infinity,
          child: ColoredBox(
            color: c.board,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s3),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  S.displayPreviewBoard,
                  softWrap: false,
                  style: t.rowLabel.copyWith(color: c.boardNum),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartenstapel: eine Moos-Karte auf der Seitenfläche.
class CardsPreview extends StatelessWidget {
  const CardsPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return _PreviewFrame(
      child: Padding(
        padding: const EdgeInsets.all(CuraSpace.s3),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.lead,
            borderRadius: BorderRadius.circular(CuraRadius.control),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Spielplan: drei Zeilenbalken.
class SchedulePreview extends StatelessWidget {
  const SchedulePreview({super.key});

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return _PreviewFrame(
      child: Padding(
        padding: const EdgeInsets.all(CuraSpace.s3),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (
              int i = 0;
              i < CuraDim.previewBarWidths.length;
              i++
            ) ...<Widget>[
              if (i > 0) const SizedBox(height: CuraDim.previewBarGap),
              FractionallySizedBox(
                widthFactor: CuraDim.previewBarWidths[i],
                child: SizedBox(
                  height: CuraDim.previewBar,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.control,
                      borderRadius: BorderRadius.circular(CuraRadius.tile),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Eisberg: Himmel, weißes Dreieck mit Kontur, Wasserband.
class IcebergPreview extends StatelessWidget {
  const IcebergPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return _PreviewFrame(
      child: CustomPaint(
        painter: _IcebergPreviewPainter(),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _IcebergPreviewPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = SkyTokens.midday.top);
    final double water = size.height - CuraDim.previewSea;
    final Path peak = Path()
      ..moveTo(size.width * CuraDim.half, size.height * CuraDim.previewPeakTop)
      ..lineTo(size.width * CuraDim.previewBaseRight, water)
      ..lineTo(size.width * CuraDim.previewBaseLeft, water)
      ..close();
    canvas.drawPath(peak, Paint()..color = SkyTokens.underlay);
    canvas.drawPath(
      peak,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = CuraDim.previewStroke
        ..color = SkyTokens.routeUpcomingCode,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, water, size.width, CuraDim.previewSea),
      Paint()..color = SkyTokens.seaTop,
    );
  }

  @override
  bool shouldRepaint(_IcebergPreviewPainter oldDelegate) => false;
}
