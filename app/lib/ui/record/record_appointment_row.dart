// `RecordAppointmentRow` (Plan 9 „Akte“, B3-A4, B3-A7, B3-A13; Design-Brief v3
// 4, 7.12): Termin-Zeile der Akte. Symbol in der Kategoriefarbe, Titel,
// Kategorie als Wort mit Datum und Uhrzeit, Ort (falls vorhanden), Herkunft:
// bei Terminen des Physios (`physio`, `seed`) mit Schloss „Von deinem Physio,
// nur lesen“ und ohne Aktion, bei eigenen „Von dir“ mit Bearbeiten-Knopf
// (48 dp, Label „Bearbeiten: <Titel>“) und, solange der Termin in der
// Warteschlange steht, dem `StatusChip` (erste Aufrufstelle; „Wird gesendet“,
// „Wartet auf Verbindung“, nie nur Farbe).
//
// Der Baustein kennt weder Sitzung noch Warteschlange: Stand und Aktion
// kommen als Parameter. Der Chip steht unter den Textzeilen und nicht neben
// dem Knopf: bei 320 dp und 200 % Schrift bleibt so die ganze Breite für den
// Text. Screenreader: ein Knoten mit dem vollständigen Label (Kategorie,
// Titel, Datum, Uhrzeit, Herkunft, Chip-Wort) und daneben der Bearbeiten-Knopf.
// Ist [onEdit] `null` (Tor zu), bleibt der Knopf sichtbar, aber deaktiviert.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/framework.dart';
import '../../logic/record_view.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/appointment_row.dart';
import '../components/cura_icon_button.dart';
import '../components/status_chip.dart';

class RecordAppointmentRow extends StatelessWidget {
  const RecordAppointmentRow({super.key, required this.entry, this.onEdit});

  final AppointmentEntry entry;

  /// Öffnet das Sheet zum Ändern; nur bei eigenen Terminen verwendet.
  final VoidCallback? onEdit;

  /// Chip-Zustand eines Eintrags; `null` = kein Chip. Nur eigene, ausstehende
  /// Termine tragen einen (B3-A7).
  static StatusKind? statusFor(AppointmentEntry e) {
    if (!e.appointment.isOwn) return null;
    return switch (e.sync) {
      AppointmentSync.none => null,
      AppointmentSync.sending => StatusKind.sending,
      AppointmentSync.waiting => StatusKind.waiting,
    };
  }

  /// Symbol je Herkunft: Physio wie `AppointmentRow`, eigene als Kalender.
  static CuraIconData iconFor(Appointment a) => a.isOwn
      ? CuraIcons.calendar
      : AppointmentRow.iconFor(AppointmentKind.physio);

  static Color colorFor(CuraColors c, Appointment a) => a.isOwn
      ? AppointmentRow.colorFor(c, AppointmentKind.exercise)
      : AppointmentRow.colorFor(c, AppointmentKind.physio);

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Appointment a = entry.appointment;
    final StatusKind? status = statusFor(entry);
    final String category = appointmentCategoryLabel(a);
    final String date = formatAppointmentDate(a.startsAt);
    final String time = formatAppointmentTime(a.startsAt);
    final String? location = a.location?.trim();
    final bool hasLocation = location != null && location.isNotEmpty;
    final String label = S.recordAppointmentLabel(
      category: category,
      title: a.title,
      date: date,
      time: time,
      fromPhysio: !a.isOwn,
      status: status == null ? null : StatusChip.labelFor(status),
    );
    final Widget content = Semantics(
      container: true,
      label: hasLocation ? S.labelWithValue(label, location) : label,
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: CuraSpace.s1),
            child: CuraIcon(
              iconFor(a),
              color: colorFor(c, a),
              size: CuraDim.rowIcon,
            ),
          ),
          const SizedBox(width: CuraSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(a.title, style: t.bodyStrong.copyWith(color: c.text1)),
                Text(
                  S.labelWithMeta(category, formatAppointmentWhen(a.startsAt)),
                  style: t.secondary.copyWith(color: c.text2),
                ),
                if (hasLocation)
                  Text(location, style: t.secondary.copyWith(color: c.text2)),
                const SizedBox(height: CuraSpace.s1),
                _Origin(own: a.isOwn),
                if (status != null) ...<Widget>[
                  const SizedBox(height: CuraSpace.s2),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: StatusChip(kind: status),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CuraSize.settingsRow),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: content),
            if (a.isOwn) ...<Widget>[
              const SizedBox(width: CuraSpace.s2),
              CuraIconButton(
                icon: CuraIcons.edit,
                tooltip: S.appointmentEditLabel(a.title),
                onPressed: onEdit,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Herkunftszeile: Physio mit Schloss („Von deinem Physio, nur lesen“), eigene
/// als Text „Von dir“.
class _Origin extends StatelessWidget {
  const _Origin({required this.own});

  final bool own;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    if (own) {
      return Text(S.recordFromYou, style: t.secondary.copyWith(color: c.text2));
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: CuraSpace.s1),
          child: CuraIcon(
            CuraIcons.lock,
            color: c.text2,
            size: CuraDim.inlineStartIcon,
          ),
        ),
        const SizedBox(width: CuraSpace.s1),
        Expanded(
          child: Text(
            S.recordReadOnlyFromPhysio,
            style: t.secondary.copyWith(color: c.text2),
          ),
        ),
      ],
    );
  }
}
