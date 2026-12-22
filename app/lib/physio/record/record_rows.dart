// Zeilen der Akte-Pflege (Ergänzung 6, 10.2 bis 10.4; F2-7d2): Behandler,
// Termin und Eintrag der Krankengeschichte. Jede Zeile hat für den
// Screenreader ein zusammengesetztes Label; der Knopf „Bearbeiten“ (48 dp)
// steht daneben und ist ein eigenes Ziel. Kontakte stehen als Text ohne Anruf-
// oder Mail-Aktion.
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show PhysioAppointment;
import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart' show LocalDay;
import '../../logic/framework.dart'
    show AppointmentAuthor, HistoryEntry, Treater;
import '../../logic/record_view.dart' show historyKindLabel;
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_icon_button.dart';
import '../../ui/components/info_chip.dart';
import '../../ui/components/initials_avatar.dart';
import '../shell/physio_chrome.dart';

/// Eine Zeile: Inhalt links, Bearbeiten-Knopf rechts (falls erlaubt).
class _RowFrame extends StatelessWidget {
  const _RowFrame({
    required this.label,
    required this.body,
    this.leading,
    this.editLabel,
    this.onEdit,
    this.editNode,
  });

  final Widget? leading;
  final String label;
  final Widget body;
  final String? editLabel;
  final VoidCallback? onEdit;
  final FocusNode? editNode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (leading != null) ...<Widget>[
            leading!,
            const SizedBox(width: CuraSpace.s3),
          ],
          Expanded(
            child: Semantics(
              container: true,
              label: label,
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
                child: body,
              ),
            ),
          ),
          if (onEdit != null) ...<Widget>[
            const SizedBox(width: CuraSpace.s2),
            CuraIconButton(
              icon: CuraIcons.edit,
              tooltip: editLabel!,
              focusNode: editNode,
              onPressed: onEdit,
            ),
          ],
        ],
      ),
    );
  }
}

class TreaterRow extends StatelessWidget {
  const TreaterRow({
    super.key,
    required this.treater,
    required this.onEdit,
    this.editNode,
  });

  final Treater treater;
  final VoidCallback onEdit;
  final FocusNode? editNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<String> contact = <String>[
      for (final String? v in <String?>[treater.phone, treater.email])
        if (v != null && v.trim().isNotEmpty) v.trim(),
    ];
    return _RowFrame(
      leading: Padding(
        padding: const EdgeInsets.only(top: CuraSpace.s2),
        child: InitialsAvatar(initials: physioInitialsOfName(treater.name)),
      ),
      label: SP.treaterSemantics(
        treater.name,
        treater.role,
        contact.join(SP.subtitleSeparator),
      ),
      editLabel: SP.editOf(treater.name),
      onEdit: onEdit,
      editNode: editNode,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(treater.name, style: t.bodyStrong.copyWith(color: c.text1)),
          Text(treater.role, style: t.secondary.copyWith(color: c.text2)),
          for (final String line in contact)
            Text(line, style: t.meta.copyWith(color: c.text2)),
        ],
      ),
    );
  }
}

class AppointmentRow extends StatelessWidget {
  const AppointmentRow({
    super.key,
    required this.appointment,
    required this.editable,
    required this.today,
    this.treaterName,
    this.onEdit,
    this.editNode,
  });

  final PhysioAppointment appointment;

  /// Eigener Termin des angemeldeten Physios: Bearbeiten-Knopf.
  final bool editable;
  final String? treaterName;
  final LocalDay today;
  final VoidCallback? onEdit;
  final FocusNode? editNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final PhysioAppointment a = appointment;
    final String when = SP.appointmentWhen(a.startsAt.toLocal(), today.year);
    final String? location = a.location?.trim();
    final String meta = SP.appointmentMeta(
      location == null || location.isEmpty ? null : location,
      treaterName,
    );
    final bool example = a.author == AppointmentAuthor.seed;
    final bool patient = a.author == AppointmentAuthor.patient;
    final String origin = example
        ? SP.exampleChip
        : patient
        ? SP.originPatientReadOnly
        : (editable ? SP.originPractice : SP.originPracticeReadOnly);
    return _RowFrame(
      leading: Padding(
        padding: const EdgeInsets.only(top: CuraSpace.s3),
        child: CuraIcon(
          CuraIcons.calendar,
          color: c.text2,
          size: CuraDim.rowIcon,
        ),
      ),
      label: SP.appointmentSemantics(
        a.title,
        when,
        meta.isEmpty ? null : meta,
        origin,
      ),
      editLabel: SP.editOf(a.title),
      onEdit: editable ? onEdit : null,
      editNode: editNode,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(a.title, style: t.bodyStrong.copyWith(color: c.text1)),
          Text(when, style: t.secondary.copyWith(color: c.text2)),
          if (meta.isNotEmpty)
            Text(meta, style: t.meta.copyWith(color: c.text2)),
          const SizedBox(height: CuraSpace.s1),
          if (example)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: InfoChip(icon: CuraIcons.info, label: SP.exampleChip),
            )
          else if (editable)
            Text(origin, style: t.meta.copyWith(color: c.text2))
          else
            Row(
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
                  child: Text(origin, style: t.meta.copyWith(color: c.text2)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class HistoryRow extends StatelessWidget {
  const HistoryRow({
    super.key,
    required this.entry,
    required this.today,
    required this.onEdit,
    this.editNode,
  });

  final HistoryEntry entry;
  final LocalDay today;
  final VoidCallback onEdit;
  final FocusNode? editNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String kind = historyKindLabel(entry.kind);
    final LocalDay? on = entry.occurredOn;
    final String date = on == null
        ? SP.noDate
        : SP.dateShort(on.year, on.month, on.day, today.year);
    final String? note = entry.note?.trim();
    final String? shownNote = note == null || note.isEmpty ? null : note;
    return _RowFrame(
      label: SP.historySemantics(kind, entry.title, date, shownNote),
      editLabel: SP.editOf(entry.title),
      onEdit: onEdit,
      editNode: editNode,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          InfoChip(icon: CuraIcons.stethoscope, label: kind),
          const SizedBox(height: CuraSpace.s1),
          Text(entry.title, style: t.bodyStrong.copyWith(color: c.text1)),
          Text(date, style: t.secondary.copyWith(color: c.text2)),
          // Die Notiz bricht um und wird nie abgeschnitten (Regel 11, B-9).
          if (shownNote != null)
            Padding(
              padding: const EdgeInsets.only(top: CuraSpace.s1),
              child: Text(shownNote, style: t.body.copyWith(color: c.text1)),
            ),
        ],
      ),
    );
  }
}
