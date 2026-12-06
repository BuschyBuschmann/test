// Inhalte der Code-Start-Seiten (Ergänzung 2, Teil A): Zugang mit Code-Feld
// (A2), Neuanmeldung neues und altes Gerät (A4), Einwilligung
// `physio_sharing-2` (A3). Reine Darstellung ohne Zustandsquelle: der
// `CodeStartFlow` reicht Zustand und Handlungen herein, die Szenarien der
// Prüfumgebung bauen dieselben Widgets mit festen Werten.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/code_field.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';
import '../components/notice_card.dart';
import '../onboarding/onboarding_manny.dart';

/// Fehler der Code-Eingabe (A2).
enum CodeError { invalid, alreadyUsed, expired, tooMany, notAllowed, network }

String codeErrorText(CodeError e) => switch (e) {
  CodeError.invalid => S.csErrInvalid,
  CodeError.alreadyUsed => S.csErrAlreadyUsed,
  CodeError.expired => S.csErrExpired,
  CodeError.tooMany => S.csErrTooMany,
  CodeError.notAllowed => S.csErrNotAllowed,
  CodeError.network => S.csErrNetwork,
};

/// Zugang über den Physio: Manny mit Blase, Code-Feld mit Fehlerblock,
/// Erklärkarte.
class AccessBody extends StatefulWidget {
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
  State<AccessBody> createState() => _AccessBodyState();
}

class _AccessBodyState extends State<AccessBody> {
  bool _bubbleOpen = true;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final CodeError? error = widget.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        OnboardingManny(
          text: S.csBubble,
          bubbleVisible: _bubbleOpen,
          onCloseBubble: () => setState(() => _bubbleOpen = false),
        ),
        const SizedBox(height: CuraSpace.s4),
        CuraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CodeField(
                label: S.csCodeLabel,
                controller: widget.controller,
                focusNode: widget.focusNode,
                hasError: error != null,
                enabled: !widget.checking,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
              ),
              if (error != null) ...<Widget>[
                const SizedBox(height: CuraSpace.s3),
                NoticeCard(
                  kind: NoticeKind.error,
                  message: codeErrorText(error),
                  action: error == CodeError.network && widget.onRetry != null
                      ? SecondaryButton(
                          label: S.retry,
                          onPressed: widget.checking ? null : widget.onRetry,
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

/// Neuanmeldung auf dem alten Gerät bzw. Zugang beendet (A4).
class LostBody extends StatelessWidget {
  const LostBody({super.key, required this.ended});

  final bool ended;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraCard(
      child: Text(
        ended ? S.csLostEndedText : S.csLostOtherText,
        style: t.body.copyWith(color: c.text1),
      ),
    );
  }
}

/// Fehler beim Senden der Einwilligung (A3).
enum ConsentError { failed, offline }

/// Einwilligung `physio_sharing-2`: drei Karten, alles vollständig sichtbar.
class ConsentBody extends StatelessWidget {
  const ConsentBody({
    super.key,
    required this.onOpenPrivacy,
    this.error,
    this.onRetry,
  });

  final VoidCallback onOpenPrivacy;
  final ConsentError? error;

  /// „Nochmal versuchen“ im Fehlerblock.
  final VoidCallback? onRetry;

  Widget _row(
    CuraColors c,
    CuraTypography t,
    CuraIconData icon,
    String head,
    String text,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        CuraIcon(icon, color: c.text1),
        const SizedBox(width: CuraSpace.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (head.isNotEmpty)
                Text(head, style: t.bodyStrong.copyWith(color: c.text1)),
              Text(text, style: t.body.copyWith(color: c.text1)),
            ],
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
    final ConsentError? err = error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (err != null) ...<Widget>[
          NoticeCard(
            kind: NoticeKind.error,
            message: err == ConsentError.offline
                ? S.csConsentOffline
                : S.csConsentError,
            action: onRetry == null
                ? null
                : SecondaryButton(label: S.retry, onPressed: onRetry),
          ),
          gap(),
        ],
        CuraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(S.csConsentSees, style: t.body.copyWith(color: c.text1)),
              gap(),
              _row(c, t, CuraIcons.check, S.csConsent1Head, S.csConsent1),
              gap(),
              _row(c, t, CuraIcons.check, S.csConsent2Head, S.csConsent2),
              gap(),
              _row(c, t, CuraIcons.check, S.csConsent3Head, S.csConsent3),
              gap(),
              _row(c, t, CuraIcons.check, S.csConsent4Head, S.csConsent4),
              gap(),
              _row(c, t, CuraIcons.check, S.csConsent5Head, S.csConsent5),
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
              _row(c, t, CuraIcons.close, '', S.csConsentNever),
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
