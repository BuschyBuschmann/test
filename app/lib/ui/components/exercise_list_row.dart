// `ExerciseListRow`, `ExerciseTableRow`, `ExerciseTableHead` und
// `ExerciseRowList` (Brief E-V3-12, 2.1 und 2.2): Zeile der Übungsliste.
// Handy: Bildkachel 48 dp, Name `bodyStrong` (bricht um, wird nie gekürzt),
// darunter `secondary` der Umfang („3 × 12 Wdh. · Stuhl · Zuhause“), rechts der
// Chip „Beispiel“ und `chevronRight`; mindestens 72 dp. Tabelle (Rechner ab
// 1024 dp): Übung (flex, mit Kachel), Umfang (140), Material (höchstens 180),
// Ort (140), Chevron; mindestens 64 dp, die Zeile wächst bei langem Namen. Die
// ganze Zeile ist **ein** Ziel, ihr Label fasst alles zusammen. Alle Texte und
// Widgets kommen vom Aufrufer.
import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';
import 'exercise_image_tile.dart';

class _RowShell extends StatefulWidget {
  const _RowShell({
    required this.semanticLabel,
    required this.onPressed,
    required this.minHeight,
    required this.child,
    this.focusNode,
  });

  final String semanticLabel;
  final VoidCallback onPressed;
  final double minHeight;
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
            constraints: BoxConstraints(minHeight: widget.minHeight),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class ExerciseListRow extends StatelessWidget {
  const ExerciseListRow({
    super.key,
    required this.name,
    required this.meta,
    required this.semanticLabel,
    required this.onPressed,
    this.image,
    this.exampleChip,
    this.focusNode,
  });

  final String name;

  /// „3 × 12 Wdh. · Stuhl · Zuhause“ bzw. „Keine Vorgaben“.
  final String meta;
  final String semanticLabel;
  final VoidCallback onPressed;
  final ImageProvider? image;

  /// `InfoChip` „Beispiel“; `null` = kein Beispiel.
  final Widget? exampleChip;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool stack =
        exampleChip != null &&
        (MediaQuery.sizeOf(context).width < CuraPhysioDim.choiceStackBelow ||
            MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
                CuraPhysioDim.wideMaxTextScale);
    return _RowShell(
      semanticLabel: semanticLabel,
      onPressed: onPressed,
      focusNode: focusNode,
      minHeight: CuraPhysioDim.exerciseRowMin,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraSpace.s2,
          vertical: CuraSpace.s3,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            ExerciseImageTile(image: image),
            const SizedBox(width: CuraPhysioDim.exerciseTileGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(name, style: t.bodyStrong.copyWith(color: c.text1)),
                  Text(meta, style: t.secondary.copyWith(color: c.text2)),
                  if (stack) ...<Widget>[
                    const SizedBox(height: CuraSpace.s1),
                    exampleChip!,
                  ],
                ],
              ),
            ),
            if (exampleChip != null && !stack) ...<Widget>[
              const SizedBox(width: CuraSpace.s2),
              exampleChip!,
            ],
            const SizedBox(width: CuraSpace.s2),
            CuraIcon(
              CuraIcons.chevronRight,
              color: c.text2,
              size: CuraIconSize.row,
            ),
          ],
        ),
      ),
    );
  }
}

/// Kopfzeile der Tabelle (Satzschreibung, `meta` `text2`).
class ExerciseTableHead extends StatelessWidget {
  const ExerciseTableHead({
    super.key,
    required this.exercise,
    required this.scope,
    required this.material,
    required this.place,
  });

  final String exercise;
  final String scope;
  final String material;
  final String place;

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
              head(exercise),
              const SizedBox(width: CuraPhysioDim.colGap),
              head(scope, width: CuraPhysioDim.colExerciseScope),
              const SizedBox(width: CuraPhysioDim.colGap),
              head(material, width: CuraPhysioDim.colExerciseMaterialMax),
              const SizedBox(width: CuraPhysioDim.colGap),
              head(place, width: CuraPhysioDim.colExercisePlace),
              const SizedBox(width: CuraPhysioDim.colChevron),
            ],
          ),
        ),
      ),
    );
  }
}

class ExerciseTableRow extends StatelessWidget {
  const ExerciseTableRow({
    super.key,
    required this.name,
    required this.scope,
    required this.material,
    required this.place,
    required this.semanticLabel,
    required this.onPressed,
    this.image,
    this.exampleChip,
    this.focusNode,
  });

  final String name;
  final String scope;
  final String material;
  final String place;
  final String semanticLabel;
  final VoidCallback onPressed;
  final ImageProvider? image;
  final Widget? exampleChip;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    Widget cell(String text, double width) => SizedBox(
      width: width,
      child: Text(text, style: t.secondary.copyWith(color: c.text1)),
    );
    return _RowShell(
      semanticLabel: semanticLabel,
      onPressed: onPressed,
      focusNode: focusNode,
      minHeight: CuraPhysioDim.exerciseTableRowMin,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraSpace.s2,
          vertical: CuraSpace.s2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  ExerciseImageTile(image: image),
                  const SizedBox(width: CuraPhysioDim.exerciseTileGap),
                  Expanded(
                    child: Wrap(
                      spacing: CuraSpace.s2,
                      runSpacing: CuraSpace.s1,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          name,
                          style: t.bodyStrong.copyWith(color: c.text1),
                        ),
                        ?exampleChip,
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: CuraPhysioDim.colGap),
            cell(scope, CuraPhysioDim.colExerciseScope),
            const SizedBox(width: CuraPhysioDim.colGap),
            cell(material, CuraPhysioDim.colExerciseMaterialMax),
            const SizedBox(width: CuraPhysioDim.colGap),
            cell(place, CuraPhysioDim.colExercisePlace),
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
class ExerciseRowList extends StatelessWidget {
  const ExerciseRowList({super.key, required this.children, this.label});

  final List<Widget> children;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.list,
    label: label,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}
