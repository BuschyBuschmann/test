// Tor des Physio-Bereichs (Ergänzung 6, 3): ohne Profil die Anmeldung, mit
// Profil die Shell. Nach abgelaufener Sitzung bleibt die Shell stehen und die
// Anmeldung liegt darüber (Entscheidung 6); die Shell ist dann für Fokus und
// Screenreader ausgeblendet. Meldet sich danach ein **anderes** Konto an, beginnt
// eine neue Shell (Schlüssel = Generation der Sitzung): Seitenstapel, Panels und
// Felder des alten Kontos verschwinden mit ihr. Ohne Konfiguration hält das Tor in
// `main_physio.dart` den Hinweis, bevor dieses Widget gebaut wird.
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../theme/cura_colors.dart';
import '../login/login_page.dart';
import '../state/physio_scope.dart';
import '../state/physio_session.dart';
import 'physio_chrome.dart';
import 'physio_shell.dart';

class PhysioHome extends StatelessWidget {
  const PhysioHome({super.key});

  @override
  Widget build(BuildContext context) {
    final PhysioSession session = PhysioScope.of(context);
    // Textfelder brauchen eine Material-Fläche über sich (ohne Scaffold).
    return Material(
      type: MaterialType.transparency,
      child: ListenableBuilder(
        listenable: session,
        builder: (BuildContext context, _) {
          final CuraColors c = CuraColors.of(context);
          final bool hasProfile = session.profile != null;
          final PhysioSessionStatus s = session.status;
          if (s == PhysioSessionStatus.restoring) {
            return ColoredBox(
              color: c.page,
              child: const PhysioLoadingView(label: SP.restoring, rows: 0),
            );
          }
          if (!hasProfile) {
            return Title(
              title: SP.docTitle(SP.signInTitle),
              color: c.page,
              child: const LoginPage(),
            );
          }
          final bool overlay =
              s == PhysioSessionStatus.expired ||
              s == PhysioSessionStatus.signingIn;
          return Stack(
            children: <Widget>[
              Positioned.fill(
                child: ExcludeFocus(
                  excluding: overlay,
                  child: ExcludeSemantics(
                    excluding: overlay,
                    child: PhysioShell(
                      key: ValueKey<int>(session.generation),
                      covered: overlay,
                    ),
                  ),
                ),
              ),
              if (overlay)
                const Positioned.fill(child: LoginPage(overlay: true)),
            ],
          );
        },
      ),
    );
  }
}
