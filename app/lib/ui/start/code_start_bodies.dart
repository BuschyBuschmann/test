// Inhalte der Code-Start-Seiten (Ergänzung 2, Teil A): Zugang mit Code-Feld
// (A2), Neuanmeldung neues und altes Gerät (A4), Einwilligung
// `physio_sharing-2` (A3). Reine Darstellung ohne Zustandsquelle: der
// `CodeStartFlow` reicht Zustand und Handlungen herein, die Szenarien der
// Prüfumgebung bauen dieselben Widgets mit festen Werten.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../state/backend_session.dart' show BindingLostNotice;
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/code_field.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';
import '../components/cura_dialog.dart';
import '../components/notice_card.dart';
import '../onboarding/onboarding_manny.dart';

/// Fehler der Code-Eingabe (A2).
enum CodeError {
  invalid,
  badChars,
  alreadyUsed,
  expired,
  tooMany,
  notAllowed,
  network,
  unexpected,
}

String codeErrorText(CodeError e) => switch (e) {
  CodeError.invalid => S.csErrInvalid,
  CodeError.badChars => S.csErrBadChars,
  CodeError.alreadyUsed => S.csErrAlreadyUsed,
  CodeError.expired => S.csErrExpired,
  CodeError.tooMany => S.csErrTooMany,
  CodeError.notAllowed => S.csErrNotAllowed,
  CodeError.network => S.csErrNetwork,
  CodeError.unexpected => S.csErrUnexpected,
};

/// Zugang über den Physio: Manny mit Blase, Code-Feld mit Fehlerblock,
/// Erklärkarte.
class AccessBody extends StatelessWidget {
  const AccessBody({
    super.key,
    required this.controller,
    this.focusNode,
    this.error,
    this.checking = false,
    this.onChanged,
    this.onSubmitted,
    this.onRetry,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final CodeError? error;

  /// Prüfung läuft: Feld deaktiviert.
  final bool checking;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// „Nochmal versuchen“ im Fehlerblock bei Netzfehlern.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final CodeError? e = error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Ohne X (M-2): im Code-Schritt gibt es nichts zu schließen.
        const OnboardingManny(text: S.csBubble, bubbleVisible: true),
        const SizedBox(height: CuraSpace.s4),
        CuraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CodeField(
                label: S.csCodeLabel,
                controller: controller,
                focusNode: focusNode,
                hasError: e != null,
                enabled: !checking,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
              ),
              if (e != null) ...<Widget>[
                const SizedBox(height: CuraSpace.s3),
                NoticeCard(
                  kind: NoticeKind.error,
                  message: codeErrorText(e),
                  action: e == CodeError.network && onRetry != null
                      ? SecondaryButton(
                          label: S.retry,
                          onPressed: checking ? null : onRetry,
                        )
                      : null,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: CuraSpace.s3),
        CuraCard(
          child: Text(S.csExplain, style: t.body.copyWith(color: c.text1)),
        ),
      ],
    );
  }
}

/// Neuanmeldung auf dem neuen Gerät (A4): drei kurze Zeilen. [lookLine] nur,
/// wenn der Konto-Look vom zuletzt gewählten abweicht.
class ReboundBody extends StatelessWidget {
  const ReboundBody({super.key, this.lookLine});

  final String? lookLine;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(S.csReboundLine1, style: t.body.copyWith(color: c.text1)),
          const SizedBox(height: CuraSpace.s3),
          Text(S.csReboundLine2, style: t.body.copyWith(color: c.text1)),
          if (lookLine != null) ...<Widget>[
            const SizedBox(height: CuraSpace.s3),
            Text(lookLine!, style: t.body.copyWith(color: c.text1)),
          ],
        ],
      ),
    );
  }
}

/// Überschrift der Hinweisseite zu [notice].
String lostTitle(BindingLostNotice notice) => switch (notice) {
  BindingLostNotice.accessEnded => S.csLostEndedTitle,
  BindingLostNotice.deletionUnconfirmed => S.csDetachedTitle,
  _ => S.csLostOtherTitle,
};

/// Neuanmeldung auf dem alten Gerät, Zugang beendet (A4) bzw. Löschen ohne
/// Bestätigung des Servers (F2-10g).
class LostBody extends StatelessWidget {
  const LostBody({super.key, required this.notice});

  final BindingLostNotice notice;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraCard(
      child: Text(switch (notice) {
        BindingLostNotice.accessEnded => S.csLostEndedText,
        BindingLostNotice.deletionUnconfirmed => S.csDetachedText,
        _ => S.csLostOtherText,
      }, style: t.body.copyWith(color: c.text1)),
    );
  }
}

/// Fehler beim Senden der Einwilligung (A3).
enum ConsentError { failed, offline }

/// Fehlerblock der Einwilligung: steht in der festen Handlungsleiste über
/// „Ich bin einverstanden“ (`CodeStartFrame.notice`), damit er auch bei ans
/// Ende gescrolltem Inhalt sichtbar ist (R-MINOR-5).
class ConsentErrorNotice extends StatelessWidget {
  const ConsentErrorNotice({super.key, required this.error, this.onRetry});

  final ConsentError error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return NoticeCard(
      kind: NoticeKind.error,
      message: error == ConsentError.offline
          ? S.csConsentOffline
          : S.csConsentError,
      action: onRetry == null
          ? null
          : SecondaryButton(label: S.retry, onPressed: onRetry),
    );
  }
}

/// Einwilligung `physio_sharing-2`: drei Karten, alles vollständig sichtbar.
class ConsentBody extends StatelessWidget {
  const ConsentBody({super.key, required this.onOpenPrivacy});

  final VoidCallback onOpenPrivacy;

  /// Eine Zeile als Fließtext mit fettem Anfang (M-3); das Symbol sitzt in der
  /// Höhe der ersten Textzeile, auch bei großer Schrift (M-4).
  Widget _row(
    BuildContext context,
    CuraColors c,
    CuraTypography t,
    CuraIconData icon,
    String head,
    String text,
  ) {
    final TextStyle body = t.body.copyWith(color: c.text1);
    final String lead = '$head ';
    final double line = MediaQuery.textScalerOf(context)
        .scale((body.fontSize ?? 0) * (body.height ?? 1));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: line < CuraIconSize.row ? CuraIconSize.row : line,
          child: Center(child: CuraIcon(icon, color: c.text1)),
        ),
        const SizedBox(width: CuraSpace.s3),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: body,
              children: <InlineSpan>[
                if (head.isNotEmpty)
                  TextSpan(
                    text: lead,
                    style: t.bodyStrong.copyWith(color: c.text1),
                  ),
                TextSpan(text: text),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    Widget gap() => const SizedBox(height: CuraSpace.s3);
    Widget heading(String text) => Semantics(
      header: true,
      child: Text(text, style: t.heading.copyWith(color: c.text1)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CuraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(S.csConsentSees, style: t.body.copyWith(color: c.text1)),
              gap(),
              _row(
                context,
                c,
                t,
                CuraIcons.check,
                S.csConsent1Head,
                S.csConsent1,
              ),
              gap(),
              _row(
                context,
                c,
                t,
                CuraIcons.check,
                S.csConsent2Head,
                S.csConsent2,
              ),
              gap(),
              _row(
                context,
                c,
                t,
                CuraIcons.check,
                S.csConsent3Head,
                S.csConsent3,
              ),
              gap(),
              _row(
                context,
                c,
                t,
                CuraIcons.check,
                S.csConsent4Head,
                S.csConsent4,
              ),
              gap(),
              _row(
                context,
                c,
                t,
                CuraIcons.check,
                S.csConsent5Head,
                S.csConsent5,
              ),
            ],
          ),
        ),
        gap(),
        CuraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              heading(S.csConsentNeverHead),
              const SizedBox(height: CuraSpace.s1),
              _row(context, c, t, CuraIcons.close, '', S.csConsentNever),
            ],
          ),
        ),
        gap(),
        CuraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              heading(S.csConsentRightHead),
              const SizedBox(height: CuraSpace.s1),
              Text(S.csConsentRight, style: t.body.copyWith(color: c.text1)),
              gap(),
              Text(
                S.consentPlaceholderNote,
                style: t.secondary.copyWith(color: c.text2),
              ),
              const SizedBox(height: CuraSpace.s2),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SecondaryButton(
                  label: S.privacyLink,
                  expand: false,
                  onPressed: onOpenPrivacy,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Dialog „Ohne Einwilligung geht es nicht weiter“ (A3): „Zugang löschen“ oder
/// „Zurück“ (Anfangsfokus, neutral).
class DeclineDialog extends StatelessWidget {
  const DeclineDialog({
    super.key,
    required this.onDelete,
    required this.onBack,
  });

  final VoidCallback onDelete;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return CuraDialog(
      title: S.csDeclineTitle,
      message: S.csDeclineText,
      actions: <Widget>[
        PrimaryButton(label: S.csDeclineDelete, onPressed: onDelete),
        CuraTextButton(
          label: S.csDeclineBack,
          autofocus: true,
          onPressed: onBack,
        ),
      ],
    );
  }
}
