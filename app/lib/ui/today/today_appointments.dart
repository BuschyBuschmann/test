// Termine auf Heute im Backend-Modus (F2-4b2, N8): lesend aus
// `framework.appointments`, die am angezeigten Tag (Ortszeit) beginnen, nach
// Beginn sortiert. Ohne Chip, ohne Bearbeiten (kommt mit b3). Die Akte kennt
// keine Kategorien: vom Physio angelegte Termine heißen „Physio“, alle
// übrigen „Termin“.
import '../../l10n/strings_de.dart';
import '../../logic/clock.dart';
import '../../logic/framework.dart' as fw;
import '../components/appointment_row.dart';
import 'components/today_sections.dart';

List<AppointmentLine> appointmentLinesFor(
  Iterable<fw.Appointment> appointments,
  LocalDay day,
) {
  final List<fw.Appointment> onDay =
      <fw.Appointment>[
        for (final fw.Appointment a in appointments)
          if (LocalDay.from(a.startsAt.toLocal()) == day) a,
      ]..sort(
        (fw.Appointment a, fw.Appointment b) =>
            a.startsAt.compareTo(b.startsAt),
      );
  String two(int n) => n.toString().padLeft(2, '0');
  return <AppointmentLine>[
    for (final fw.Appointment a in onDay)
      AppointmentLine(
        kind: AppointmentKind.physio,
        kindLabel: a.author == fw.AppointmentAuthor.physio
            ? S.categoryPhysio
            : S.categoryAppointment,
        title: a.title,
        time:
            '${two(a.startsAt.toLocal().hour)}:${two(a.startsAt.toLocal().minute)}',
      ),
  ];
}
