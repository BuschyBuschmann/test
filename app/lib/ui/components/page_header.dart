// `PageHeader` (Design-Brief v3 3.2, 9): Screentitel `titleXL` als
// Überschrift Ebene 1, darunter optional ein Untertitel (`secondary`), rechts
// optional Chips. Der Titel benennt den Ort, nie eine Begrüßung.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;

  /// Chips rechts (Streak, Freeze); brechen bei großer Schrift unter den Titel.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Widget text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          container: true,
          header: true,
          child: Text(title, style: t.titleXL.copyWith(color: c.text1)),
        ),
        if (subtitle != null)
          Text(subtitle!, style: t.secondary.copyWith(color: c.text2)),
      ],
    );
    if (trailing == null) return text;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.start,
      spacing: CuraSpace.s3,
      runSpacing: CuraSpace.s2,
      children: <Widget>[text, trailing!],
    );
  }
}
