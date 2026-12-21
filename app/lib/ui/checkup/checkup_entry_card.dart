// Variante **Tag** (Ergänzung 5, Abschnitt 2): „Wie geht’s dir heute?“ mit
// „6 kurze Fragen“, „Heute nicht“ und „Los“ (begonnen: „Frage N von 6“ und
// „Weiter“); nach dem Speichern dieselbe Zeile „Check-up erledigt“ mit dem
// `StatusChip`, offline mit der Zeile „Wird gesendet, sobald du wieder online
// bist.“.
//
// `CheckupEntry` als Variante für die Einheit (Ergänzung 4, Abschnitt 7): Karte
// mit „Wie lief dein Training?“, „Eine Frage zur Einheit“ und „Los“ (kein
// „Heute nicht“), nach dem Speichern die Zeile „Check-up erledigt“ mit dem
// `StatusChip` (Wird gesendet, Wartet auf Verbindung, Gesendet). Unter 360 dp
// oder ab 130 % Schrift steht „Los“ voll breit unter dem Text.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/session_checkup_draft.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';
import '../components/status_chip.dart';
import '../components/rating_scale.dart' show scaleAsRows;
import '../components/word_fit.dart' show longestWordWidth;

/// Zustand der Karte „Tag“ (Ergänzung 5, 2.3).
enum DailyEntryStatus {
  /// Angeboten: „6 kurze Fragen“, „Los“, „Heute nicht“.
  offered,

  /// Begonnen, Sheet geschlossen: „Frage N von 6“, „Weiter“, „Heute nicht“.
  begun,

  /// Gespeichert, wird gesendet.
  sending,

  /// Gespeichert, wartet auf Verbindung.
  waiting,

  /// Gesendet.
  sent,
}

/// Was die Karte „Tag“ zeigt.
class DailyEntry {
  const DailyEntry(this.status, {this.questionNumber = 1});

  final DailyEntryStatus status;

  /// Nur bei [DailyEntryStatus.begun]: die Frage, bei der es weitergeht.
  final int questionNumber;

  bool get canOpen =>
      status == DailyEntryStatus.offered || status == DailyEntryStatus.begun;

  StatusKind? get chip => switch (status) {
    DailyEntryStatus.sending => StatusKind.sending,
    DailyEntryStatus.waiting => StatusKind.waiting,
    DailyEntryStatus.sent => StatusKind.sent,
    _ => null,
  };
}

class CheckupEntryCard extends StatelessWidget {
  /// Variante Einheit („Wie lief dein Training?“).
  const CheckupEntryCard({
    super.key,
    required CheckupEntry this.entry,
    required this.onOpen,
    this.focusNode,
  }) : day = null,
       onSkip = null;

  /// Variante Tag („Wie geht’s dir heute?“). [onSkip] ist „Heute nicht“.
  const CheckupEntryCard.day({
    super.key,
    required DailyEntry this.day,
    required this.onOpen,
    required VoidCallback this.onSkip,
    this.focusNode,
  }) : entry = null;

  final CheckupEntry? entry;
  final DailyEntry? day;
  final VoidCallback onOpen;
  final VoidCallback? onSkip;
  final FocusNode? focusNode;

  /// Die Zeile „Check-up erledigt“ mit Haken und Chip (beide Varianten).
  Widget _doneRow(BuildContext context, StatusKind kind, {String? belowLine}) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool stacked = scaleAsRows(context);
    return Focus(
      focusNode: focusNode,
      child: CuraCard(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraSpace.s3,
          vertical: CuraSpace.s2,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CuraCheckupDim.entryInnerHeight,
          ),
          // Inhalt in der Mindesthöhe vertikal mittig (F2-L5R D-NITPICK).
          child: Align(
            child: Semantics(
              container: true,
              label: S.labelWithValue(
                S.checkupDone,
                belowLine == null
                    ? StatusChip.labelFor(kind)
                    : S.labelWithValue(StatusChip.labelFor(kind), belowLine),
              ),
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // Der Chip steht in jedem Zustand am rechten Rand; gestapelt
                  // (schmal, große Schrift) läuft er unter dem Titel.
                  stacked
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: CuraSpace.s2,
                            runSpacing: CuraSpace.s2,
                            children: <Widget>[
                              CuraIcon(CuraIcons.check, color: c.leadText),
                              Text(
                                S.checkupDone,
                                style: t.heading.copyWith(color: c.text1),
                              ),
                              StatusChip(kind: kind),
                            ],
                          ),
                        )
                      : Row(
                          children: <Widget>[
                            CuraIcon(CuraIcons.check, color: c.leadText),
                            const SizedBox(width: CuraSpace.s2),
                            Expanded(
                              child: Text(
                                S.checkupDone,
                                style: t.heading.copyWith(color: c.text1),
                              ),
                            ),
                            const SizedBox(width: CuraSpace.s2),
                            StatusChip(kind: kind),
                          ],
                        ),
                  if (belowLine != null) ...<Widget>[
                    const SizedBox(height: CuraSpace.s1),
                    Text(
                      belowLine,
                      style: t.secondary.copyWith(color: c.text2),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DailyEntry? d = day;
    if (d != null) return _buildDay(context, d);
    final CheckupEntry entry = this.entry!;
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool stacked = scaleAsRows(context);
    if (!entry.canOpen) {
      final StatusKind kind = switch (entry.status) {
        CheckupEntryStatus.sending => StatusKind.sending,
        CheckupEntryStatus.waiting => StatusKind.waiting,
        _ => StatusKind.sent,
      };
      return _doneRow(context, kind);
    }
    final Widget text = ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(S.cuEntryTitle, style: t.heading.copyWith(color: c.text1)),
          Text(S.cuEntryLine, style: t.secondary.copyWith(color: c.text2)),
        ],
      ),
    );
    final Widget go = PrimaryButton(
      label: S.checkupGo,
      semanticLabel: S.cuEntryLabel,
      compact: true,
      expand: stacked,
      focusNode: focusNode,
      onPressed: onOpen,
    );
    return CuraCard(
      padding: const EdgeInsets.symmetric(
        horizontal: CuraSpace.s3,
        vertical: CuraSpace.s2,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CuraCheckupDim.entryInnerHeight,
        ),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  text,
                  const SizedBox(height: CuraSpace.s2),
                  go,
                ],
              )
            : Row(
                children: <Widget>[
                  Expanded(child: text),
                  const SizedBox(width: CuraSpace.s3),
                  go,
                ],
              ),
      ),
    );
  }

  Widget _buildDay(BuildContext context, DailyEntry d) {
    final StatusKind? kind = d.chip;
    if (kind != null) {
      return _doneRow(
        context,
        kind,
        belowLine: d.status == DailyEntryStatus.waiting
            ? S.dcOfflineLine
            : null,
      );
    }
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool begun = d.status == DailyEntryStatus.begun;
    final Widget text = ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(S.dcEntryTitle, style: t.heading.copyWith(color: c.text1)),
          Text(
            begun ? S.dcEntryProgress(d.questionNumber) : S.checkupCount,
            style: t.secondary.copyWith(color: c.text2),
          ),
        ],
      ),
    );
    final String goLabel = begun ? S.dcEntryContinue : S.checkupGo;
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        // Eine Reihe nur, wenn Titel (höchstens zwei Zeilen) und beide Knöpfe
        // nebeneinander passen: unter 360 dp, ab 130 % Schrift oder bei drei
        // Zeilen stehen die Knöpfe voll breit untereinander (zuerst „Los“,
        // dann „Heute nicht“; Fokus- und Anzeigereihenfolge gleich).
        bool stacked = scaleAsRows(context);
        if (!stacked && box.maxWidth.isFinite) {
          final double skipW =
              _textWidth(S.checkupSkip, t.bodyStrong, scaler) +
              2 * CuraSpace.s3;
          final double goW =
              _textWidth(goLabel, t.button, scaler) +
              2 * CuraDim.buttonPaddingH;
          final double room =
              box.maxWidth -
              2 * CuraSpace.s3 -
              math.max(skipW, CuraSize.touchTarget) -
              math.max(goW, CuraSize.touchTarget) -
              CuraSpace.s2 -
              CuraSpace.s1;
          stacked =
              room <= 0 ||
              _lineCount(S.dcEntryTitle, t.heading, scaler, room) > 2 ||
              _longestWord(S.dcEntryTitle, t.heading, scaler) > room;
        }
        final Widget go = PrimaryButton(
          label: goLabel,
          semanticLabel: begun
              ? S.dcContinueLabel(d.questionNumber)
              : S.dcGoLabel,
          compact: true,
          expand: stacked,
          focusNode: focusNode,
          onPressed: onOpen,
        );
        final Widget skip = CuraTextButton(
          label: S.checkupSkip,
          semanticLabel: S.dcSkipLabel,
          onPressed: onSkip,
        );
        return Semantics(
          container: true,
          explicitChildNodes: true,
          label: S.dcEntryLabel,
          child: CuraCard(
            padding: const EdgeInsets.symmetric(
              horizontal: CuraSpace.s3,
              vertical: CuraSpace.s2,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CuraCheckupDim.entryInnerHeight,
              ),
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        text,
                        const SizedBox(height: CuraSpace.s2),
                        go,
                        const SizedBox(height: CuraSpace.s2),
                        skip,
                      ],
                    )
                  : Row(
                      children: <Widget>[
                        Expanded(child: text),
                        const SizedBox(width: CuraSpace.s2),
                        skip,
                        const SizedBox(width: CuraSpace.s2),
                        go,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  static double _textWidth(String text, TextStyle style, TextScaler scaler) {
    final TextPainter p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final double w = p.width;
    p.dispose();
    return w;
  }

  static double _longestWord(String text, TextStyle style, TextScaler scaler) =>
      longestWordWidth(text, style, scaler);

  static int _lineCount(
    String text,
    TextStyle style,
    TextScaler scaler,
    double width,
  ) {
    final TextPainter p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: width);
    final int n = p.computeLineMetrics().length;
    p.dispose();
    return n;
  }
}
