// `StatusChip` (Ergänzung 2, 1.4, Brief v3 4): Status mit Symbol **und** Wort,
// nie nur Farbe. Dünner Aufruf von `InfoChip`: „Wird gesendet“, „Wartet auf
// Verbindung“ (neutral mit Rand), „Gesendet“, „offen“, „besprochen“.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_icons.dart';
import 'info_chip.dart';

enum StatusKind { sending, waiting, sent, notSent, open, discussed }

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.kind});

  final StatusKind kind;

  static String labelFor(StatusKind kind) => switch (kind) {
    StatusKind.sending => S.statusSending,
    StatusKind.waiting => S.statusWaiting,
    StatusKind.sent => S.statusSent,
    StatusKind.notSent => S.statusNotSent,
    StatusKind.open => S.statusOpen,
    StatusKind.discussed => S.statusDiscussed,
  };

  static CuraIconData iconFor(StatusKind kind) => switch (kind) {
    StatusKind.sending => CuraIcons.sync,
    StatusKind.waiting => CuraIcons.pause,
    StatusKind.sent => CuraIcons.check,
    StatusKind.notSent => CuraIcons.alertTriangle,
    StatusKind.open => CuraIcons.clock,
    StatusKind.discussed => CuraIcons.checkCircle,
  };

  @override
  Widget build(BuildContext context) => InfoChip(
    icon: iconFor(kind),
    label: labelFor(kind),
    tone: kind == StatusKind.waiting || kind == StatusKind.notSent
        ? InfoChipTone.waiting
        : InfoChipTone.neutral,
  );
}
