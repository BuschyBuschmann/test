// Löschfehler im Dialog „Alles löschen?“ (Design-Brief v3 7.12, 8; UI-52):
// `NoticeCard error` (Rand und Symbol in `error`, Text in `text1`, Live-Region).
// Hier ist `error` Status, nie Handlungsfarbe: die Datei trägt kein Element mit
// Aktion (Code-Regel 4, Allowlist).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../components/notice_card.dart';

class DeleteErrorNotice extends StatelessWidget {
  const DeleteErrorNotice({super.key, this.message = S.deleteError});

  final String message;

  @override
  Widget build(BuildContext context) {
    return NoticeCard(kind: NoticeKind.error, message: message);
  }
}
