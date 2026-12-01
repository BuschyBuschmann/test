// `AppointmentRow` (Design-Brief v3 4): Termin, 56 dp: Symbol in der
// Kategoriefarbe, Kategorie als Wort, Titel, Uhrzeit rechts (`bodyStrong`),
// „Beispiel“ als Meta, solange Beispieldaten. Kategorien nur mit Symbol und
// Wort, nie nur Farbe.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

enum AppointmentKind { physio, doctor, exercise, deadline }

class AppointmentRow extends StatelessWidget {
  const AppointmentRow({
    super.key,
    required this.kind,
    required this.kindLabel,
    required this.title,
    required this.time,
    this.exampleLabel,
  });

  final AppointmentKind kind;

  /// Kategorie als Wort („Physio“).
  final String kindLabel;
  final String title;

  /// Uhrzeit oder Frist („14:30“).
  final String time;

  /// „Beispiel“, solange Beispieldaten; sonst `null`.
  final String? exampleLabel;

  static CuraIconData iconFor(AppointmentKind k) => switch (k) {
    AppointmentKind.physio => CuraIcons.heartPulse,
    AppointmentKind.doctor => CuraIcons.stethoscope,
    AppointmentKind.exercise => CuraIcons.dumbbell,
    AppointmentKind.deadline => CuraIcons.hourglass,
  };

  static Color colorFor(CuraColors c, AppointmentKind k) => switch (k) {
    AppointmentKind.physio => c.catPhysio,
    AppointmentKind.doctor => c.catArzt,
    AppointmentKind.exercise => c.leadText,
    AppointmentKind.deadline => c.error,
  };

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Color cat = colorFor(c, kind);
    final String meta = exampleLabel == null
        ? kindLabel
        : S.labelWithMeta(kindLabel, exampleLabel!);
    return Semantics(
      container: true,
      label: S.appointmentRowLabel(kindLabel, title, time),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraSize.settingsRow),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
          child: Row(
            children: <Widget>[
              CuraIcon(iconFor(kind), color: cat, size: CuraDim.rowIcon),
              const SizedBox(width: CuraSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: t.bodyStrong.copyWith(color: c.text1)),
                    Text(meta, style: t.secondary.copyWith(color: c.text2)),
                  ],
                ),
              ),
              const SizedBox(width: CuraSpace.s3),
              Text(time, style: t.bodyStrong.copyWith(color: c.text1)),
            ],
          ),
        ),
      ),
    );
  }
}
