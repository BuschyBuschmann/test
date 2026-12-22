// `AccessTile` (Ergänzung 6, 7.3; E-V3-10a Nr. 11): die weiße QR-Kachel der
// Zugangsanzeige. Einzige Stelle der App, die `qr_flutter` nutzt (Regel 24).
import 'package:flutter/widgets.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/tokens.dart';

/// Weiße Kachel mit dem QR-Code: Schwarz auf Weiß in jedem Thema, Ruhezone von
/// vier Modulen ringsum, kein Logo und kein Rahmen aus Farbe. Der Code füllt
/// die Kachel abzüglich der Ruhezone und ist nie kleiner als 200 dp.
class AccessTile extends StatelessWidget {
  const AccessTile({super.key, required this.data, required this.label});

  /// Inhalt des Codes (der Link).
  final String data;

  /// Screenreader-Label (ohne Code und Link).
  final String label;

  /// Seitenlänge eines Moduls in dp, sodass [moduleCount] Module plus vier
  /// Module Ruhezone je Seite genau in die Kachel passen.
  static double moduleSize(int moduleCount) {
    final int span = moduleCount + CuraPhysioDim.qrQuietModules * 2;
    return CuraPhysioDim.qrTile / span;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    QrCode? qr;
    try {
      qr = QrCode.fromData(
        data: data,
        errorCorrectLevel: QrErrorCorrectLevel.M,
      );
    } on Object {
      qr = null;
    }
    final Widget? code = qr == null
        ? null
        : QrImageView.withQr(
            qr: qr,
            size: moduleSize(qr.moduleCount) * qr.moduleCount,
            padding: EdgeInsets.zero,
            backgroundColor: Moss.qrTile,
            gapless: true,
            semanticsLabel: label,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: Moss.qrModule,
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: Moss.qrModule,
            ),
          );
    return Semantics(
      container: true,
      image: true,
      label: label,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: CuraPhysioDim.qrTile,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Moss.qrTile,
            borderRadius: BorderRadius.circular(CuraRadius.card),
            border: Border.all(color: c.cardBorder, width: CuraSize.hairline),
          ),
          child: Center(child: code),
        ),
      ),
    );
  }
}
