// `NoticeCard` (Design-Brief v3 4, 8): Hinweiskarte in den Varianten `info`,
// `stale` („Nicht aktuell“), `error`, `sync` und `fixedHint` (fester Hinweis,
// Warnkontext). Radius 12, Symbolfeld 32 dp, opak, ohne Glas. Der Warnkontext
// ist neutral: keine Moosfläche, kein Kupfer (UI-V3-61); nur `error` trägt
// einen Rand und ein Symbol in `error`. Aktionen sind Sekundärknöpfe.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_card.dart';
import 'cura_icon_button.dart';

enum NoticeKind { info, stale, error, sync, fixedHint }

class NoticeCard extends StatelessWidget {
  const NoticeCard({
    super.key,
    required this.kind,
    required this.message,
    this.title,
    this.action,
    this.leading,
    this.icon,
    this.onDismiss,
    this.dismissLabel,
  }) : assert(onDismiss == null || dismissLabel != null);

  final NoticeKind kind;
  final String? title;
  final String message;

  /// Höchstens eine Aktion, ein `SecondaryButton`.
  final Widget? action;

  /// Statt des Symbolfelds (z. B. Manny im Leerzustand).
  final Widget? leading;

  /// Anderes Symbol im Feld als das der Variante (z. B. `chevronDown` bei
  /// „Heute etwas kürzer“).
  final CuraIconData? icon;

  /// Schließen-Knopf (X, 48 dp) rechts oben; `null` = keiner. [dismissLabel]
  /// ist sein Tooltip und Screenreader-Label.
  final VoidCallback? onDismiss;
  final String? dismissLabel;

  static CuraIconData iconFor(NoticeKind kind) => switch (kind) {
    NoticeKind.info => CuraIcons.info,
    NoticeKind.stale => CuraIcons.clock,
    NoticeKind.error => CuraIcons.alertTriangle,
    NoticeKind.sync => CuraIcons.sync,
    NoticeKind.fixedHint => CuraIcons.info,
  };

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool error = kind == NoticeKind.error;
    final bool fixed = kind == NoticeKind.fixedHint;
    // Fester Hinweis: Rand 2 dp `text1` zu 70 % (Hoher Kontrast 100 %), ohne
    // Farbe der Warnung (Brief v3 7.13, E-V3-9 4); höflich angesagt, einmal.
    final Color? edge = error
        ? c.error
        : (fixed
              ? (c.highContrast
                    ? c.text1
                    : c.text1.withValues(
                        alpha: CuraCheckupDim.fixedHintBorderAlpha,
                      ))
              : null);
    return Semantics(
      container: true,
      liveRegion: error || fixed,
      child: CuraCard(
        radius: CuraRadius.notice,
        borderColor: edge,
        borderWidth: fixed ? CuraCheckupDim.fixedHintBorder : null,
        padding: const EdgeInsets.all(CuraSpace.s3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                leading ??
                    SizedBox.square(
                      dimension: CuraDim.noticeIconField,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.raised,
                          borderRadius: BorderRadius.circular(CuraRadius.tile),
                        ),
                        child: Center(
                          child: CuraIcon(
                            icon ?? iconFor(kind),
                            color: error ? c.error : c.text1,
                          ),
                        ),
                      ),
                    ),
                const SizedBox(width: CuraSpace.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (title != null)
                        Text(title!, style: t.heading.copyWith(color: c.text1)),
                      if (message.isNotEmpty)
                        Text(message, style: t.body.copyWith(color: c.text1)),
                    ],
                  ),
                ),
                if (onDismiss != null) ...<Widget>[
                  const SizedBox(width: CuraSpace.s1),
                  CuraIconButton(
                    icon: CuraIcons.close,
                    tooltip: dismissLabel!,
                    onPressed: onDismiss,
                  ),
                ],
              ],
            ),
            if (action != null) ...<Widget>[
              const SizedBox(height: CuraSpace.s3),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
