// Abschnitte von Heute (Design-Brief v3 7.2, 7.3, 8): Abschnittskopf, Karte mit
// den Übungszeilen, Termine und der Leerzustand der Übungen. Heute A und
// Heute D benutzen dieselben Bausteine.
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/placeholder_pools.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/appointment_row.dart';
import '../../components/cura_buttons.dart';
import '../../components/cura_card.dart';
import '../../components/notice_card.dart';

/// Kopfzeile eines Abschnitts: links der Titel (`bodyStrong`, Überschrift für
/// den Screenreader), rechts ein Zähler (`secondary`).
class TodaySectionHeader extends StatelessWidget {
  const TodaySectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: t.bodyStrong.copyWith(color: c.text1)),
          ),
        ),
        if (trailing != null) ...<Widget>[
          const SizedBox(width: CuraSpace.s3),
          Text(trailing!, style: t.secondary.copyWith(color: c.text2)),
        ],
      ],
    );
  }
}

/// Karte mit den Übungszeilen, getrennt durch Haarlinien.
class ExerciseListCard extends StatelessWidget {
  const ExerciseListCard({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: S.exerciseListGroup,
      child: CuraCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < rows.length; i++) ...<Widget>[
              if (i > 0)
                SizedBox(
                  height: CuraSize.hairline,
                  child: ColoredBox(color: c.hair),
                ),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Eine Terminzeile von Heute (Demo: Beispieltermin, Backend: Termin aus der
/// Akte).
class AppointmentLine {
  const AppointmentLine({
    required this.kind,
    required this.kindLabel,
    required this.title,
    required this.time,
    this.exampleLabel,
  });

  final AppointmentKind kind;
  final String kindLabel;
  final String title;
  final String time;

  /// „Beispiel“ nur im Demo-Modus.
  final String? exampleLabel;
}

/// Abschnitt „Termine“ (Beispieltermine, `AppointmentRow`) oder „Heute keine
/// Termine“.
class AppointmentsSection extends StatelessWidget {
  AppointmentsSection({super.key, required List<Appointment> appointments})
    : lines = <AppointmentLine>[
        for (final Appointment a in appointments)
          AppointmentLine(
            kind: a.category == AppointmentCategory.physio
                ? AppointmentKind.physio
                : AppointmentKind.doctor,
            kindLabel: a.categoryText,
            title: a.title,
            time: a.timeText,
            exampleLabel: a.meta,
          ),
      ];

  /// Termine aus der Akte (Backend-Modus, nur lesend).
  const AppointmentsSection.lines({super.key, required this.lines});

  final List<AppointmentLine> lines;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const TodaySectionHeader(title: S.appointmentsHeading),
        const SizedBox(height: CuraSpace.s2),
        if (lines.isEmpty)
          Text(S.noAppointments, style: t.secondary.copyWith(color: c.text2))
        else
          CuraCard(
            padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < lines.length; i++) ...<Widget>[
                  if (i > 0)
                    SizedBox(
                      height: CuraSize.hairline,
                      child: ColoredBox(color: c.hair),
                    ),
                  AppointmentRow(
                    kind: lines[i].kind,
                    kindLabel: lines[i].kindLabel,
                    title: lines[i].title,
                    time: lines[i].time,
                    exampleLabel: lines[i].exampleLabel,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Leerzustand der Übungen: „Heute noch nichts geplant“ mit „Eigene Übung“.
class EmptyExercises extends StatelessWidget {
  const EmptyExercises({super.key, required this.onCustom, this.focusNode});

  final VoidCallback onCustom;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return NoticeCard(
      kind: NoticeKind.info,
      message: S.emptyExercises,
      action: SecondaryButton(
        label: S.customAdd,
        semanticLabel: S.customAddLabel,
        onPressed: onCustom,
        focusNode: focusNode,
      ),
    );
  }
}
