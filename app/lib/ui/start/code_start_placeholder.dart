// Platzhalter des Zweigs „nicht gebunden“ im Backend-Modus (F2-4a1). Die
// Code-Start-Oberfläche (CodeField, A1 bis A5, Look-Schritt) folgt in F2-4a2
// und ersetzt diese Seite.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_metrics.dart';
import '../components/notice_card.dart';
import '../components/screen_frame.dart';

// TODO(F2-4a2): durch den Code-Start ersetzen.
class CodeStartPlaceholder extends StatelessWidget {
  const CodeStartPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const ScreenFrame(
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(CuraSpace.pageMargin),
          child: NoticeCard(
            kind: NoticeKind.info,
            message: S.codeStartPlaceholder,
          ),
        ),
      ),
    );
  }
}
