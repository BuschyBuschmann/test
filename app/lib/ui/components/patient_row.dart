// `PatientRow` und `PatientTable*` (Ergänzung 6, 1.1, 6.1, 6.2): Zeile der
// Patientenliste. Handy: Avatar 40 dp (eine Farbe für alle), Name `bodyStrong`
// (Umbruch statt Kürzen), „Verletzung · Phase“ `secondary`, letzter Termin
// `meta`, optional Hauptphysio, Statuschip statt Phase und Termin bei
// Eingeladenen, Warnmarker; rechts Chevron. Die ganze Zeile ist **ein** Ziel
// (mindestens 64 dp hoch), ihr Label fasst alles zusammen. Tabellenform
// (Rechner): feste Spalten, Köpfe `meta` `text2`, Hover und Fokus `raised`
// bzw. Ring. Alle Texte und Widgets kommen vom Aufrufer (Regel 8).
import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'initials_avatar.dart';
import 'cura_pressable.dart';

/// Mindestbreite des Inhalts, ab der die Tabelle passt (ohne Seitenränder):
/// feste Spalten plus Mindestbreite der flexiblen Spalte; [withMainPhysio] für
/// den Reiter „Praxis“.
double patientTableMinWidth({required bool withMainPhysio}) =>
    CuraPhysioDim.colPatient +
    CuraPhysioDim.colInjuryMin +
    CuraPhysioDim.colLastAppointment +
    CuraPhysioDim.colWarning +
    (withMainPhysio ? CuraPhysioDim.colMainPhysio : 0) +
    CuraPhysioDim.colChevron +
    CuraPhysioDim.colGap * (withMainPhysio ? 5 : 4);

/// Zeile mit Hover und Hairline; gemeinsame Hülle von Karten- und
/// Tabellenzeile.
class _RowShell extends StatefulWidget {
  const _RowShell({
    required this.semanticLabel,
    required this.onPressed,
    required this.child,
    this.focusNode,
  });

  final String semanticLabel;
  final VoidCallback onPressed;
  final FocusNode? focusNode;
  final Widget child;

  @override
  State<_RowShell> createState() => _RowShellState();
}

class _RowShellState extends State<_RowShell> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: CuraPressable(
        onPressed: widget.onPressed,
        focusNode: widget.focusNode,
        ringRadius: CuraRadius.control,
        semanticLabel: widget.semanticLabel,
        builder: (BuildContext context, bool pressed) => DecoratedBox(
          decoration: BoxDecoration(
            color: pressed || _hover ? c.raised : null,
            borderRadius: BorderRadius.circular(CuraRadius.control),
            border: Border(
              bottom: BorderSide(
                color: c.hair,
                width: c.highContrast
                    ? CuraSize.controlBorder
                    : CuraSize.hairline,
              ),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CuraPhysioDim.patientRowMin,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class PatientRow extends StatelessWidget {
  const PatientRow({
    super.key,
    required this.initials,
    required this.name,
    required this.semanticLabel,
    required this.onPressed,
    this.injuryPhase,
    this.statusChip,
    this.lastAppointment,
    this.mainPhysio,
    this.warnMarker,
    this.focusNode,
  });

  final String initials;
  final String name;

  /// „Kreuzband · Phase 2“ (entfällt bei Eingeladenen).
  final String? injuryPhase;

  /// Statuschip in Zeile 2 (Eingeladene).
  final Widget? statusChip;
  final String? lastAppointment;
  final String? mainPhysio;
  final Widget? warnMarker;
  final String semanticLabel;
  final VoidCallback onPressed;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return _RowShell(
      semanticLabel: semanticLabel,
      onPressed: onPressed,
      focusNode: focusNode,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraSpace.s2,
          vertical: CuraSpace.s3,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            InitialsAvatar(initials: initials),
            const SizedBox(width: CuraSpace.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(name, style: t.bodyStrong.copyWith(color: c.text1)),
                  if (statusChip != null) ...<Widget>[
                    const SizedBox(height: CuraSpace.s1),
                    Align(alignment: Alignment.centerLeft, child: statusChip),
                  ] else if (injuryPhase != null)
                    Text(
                      injuryPhase!,
                      style: t.secondary.copyWith(color: c.text1),
                    ),
                  if (lastAppointment != null && statusChip == null)
                    Text(
                      lastAppointment!,
                      style: t.meta.copyWith(color: c.text2),
                    ),
                  if (mainPhysio != null)
                    Text(mainPhysio!, style: t.meta.copyWith(color: c.text2)),
                  if (warnMarker != null) ...<Widget>[
                    const SizedBox(height: CuraSpace.s2),
                    Align(alignment: Alignment.centerLeft, child: warnMarker),
                  ],
                ],
              ),
            ),
            const SizedBox(width: CuraSpace.s2),
            Padding(
              padding: const EdgeInsets.only(top: CuraSpace.s2),
              child: CuraIcon(
                CuraIcons.chevronRight,
                color: c.text2,
                size: CuraIconSize.row,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kopfzeile der Tabelle; [withMainPhysio] für den Reiter „Praxis“.
class PatientTableHead extends StatelessWidget {
  const PatientTableHead({
    super.key,
    required this.patient,
    required this.injuryPhase,
    required this.lastAppointment,
    required this.warning,
    this.mainPhysio,
  });

  final String patient;
  final String injuryPhase;
  final String lastAppointment;
  final String warning;
  final String? mainPhysio;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    Widget head(String text, {double? width}) {
      final Widget w = Text(text, style: t.meta.copyWith(color: c.text2));
      return width == null
          ? Expanded(child: w)
          : SizedBox(width: width, child: w);
    }

    return ExcludeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CuraPhysioDim.tableHeadHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              head(patient, width: CuraPhysioDim.colPatient),
              const SizedBox(width: CuraPhysioDim.colGap),
              head(injuryPhase),
              const SizedBox(width: CuraPhysioDim.colGap),
              head(lastAppointment, width: CuraPhysioDim.colLastAppointment),
              const SizedBox(width: CuraPhysioDim.colGap),
              head(warning, width: CuraPhysioDim.colWarning),
              if (mainPhysio != null) ...<Widget>[
                const SizedBox(width: CuraPhysioDim.colGap),
                head(mainPhysio!, width: CuraPhysioDim.colMainPhysio),
              ],
              const SizedBox(width: CuraPhysioDim.colChevron),
            ],
          ),
        ),
      ),
    );
  }
}

class PatientTableRow extends StatelessWidget {
  const PatientTableRow({
    super.key,
    required this.initials,
    required this.name,
    required this.semanticLabel,
    required this.onPressed,
    this.injuryPhase,
    this.statusChip,
    this.lastAppointment,
    this.mainPhysio,
    this.showMainPhysio = false,
    this.warnMarker,
    this.focusNode,
  });

  final String initials;
  final String name;
  final String? injuryPhase;
  final Widget? statusChip;
  final String? lastAppointment;
  final String? mainPhysio;

  /// Spalte „Hauptphysio“ vorhanden (Reiter „Praxis“).
  final bool showMainPhysio;
  final Widget? warnMarker;
  final String semanticLabel;
  final VoidCallback onPressed;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return _RowShell(
      semanticLabel: semanticLabel,
      onPressed: onPressed,
      focusNode: focusNode,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraSpace.s2,
          vertical: CuraSpace.s3,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: CuraPhysioDim.colPatient,
              child: Row(
                children: <Widget>[
                  InitialsAvatar(initials: initials),
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(
                    child: Text(
                      name,
                      style: t.bodyStrong.copyWith(color: c.text1),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: CuraPhysioDim.colGap),
            Expanded(
              child: statusChip != null
                  ? Align(alignment: Alignment.centerLeft, child: statusChip)
                  : (injuryPhase == null
                        ? const SizedBox.shrink()
                        : Text(
                            injuryPhase!,
                            style: t.secondary.copyWith(color: c.text1),
                          )),
            ),
            const SizedBox(width: CuraPhysioDim.colGap),
            SizedBox(
              width: CuraPhysioDim.colLastAppointment,
              child: statusChip != null || lastAppointment == null
                  ? null
                  : Text(
                      lastAppointment!,
                      style: t.secondary.copyWith(color: c.text2),
                    ),
            ),
            const SizedBox(width: CuraPhysioDim.colGap),
            SizedBox(
              width: CuraPhysioDim.colWarning,
              child: warnMarker == null
                  ? null
                  : Align(alignment: Alignment.centerLeft, child: warnMarker),
            ),
            if (showMainPhysio) ...<Widget>[
              const SizedBox(width: CuraPhysioDim.colGap),
              SizedBox(
                width: CuraPhysioDim.colMainPhysio,
                child: mainPhysio == null
                    ? null
                    : Text(
                        mainPhysio!,
                        style: t.secondary.copyWith(color: c.text2),
                      ),
              ),
            ],
            SizedBox(
              width: CuraPhysioDim.colChevron,
              child: Align(
                alignment: Alignment.centerRight,
                child: CuraIcon(
                  CuraIcons.chevronRight,
                  color: c.text2,
                  size: CuraIconSize.row,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Liste mit Listen-Semantik um die Zeilen.
class PatientRowList extends StatelessWidget {
  const PatientRowList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.list,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}
