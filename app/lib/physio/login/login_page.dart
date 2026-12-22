// Anmeldung (Ergänzung 6, 3): E-Mail und Passwort, kein „Passwort vergessen“
// und kein „Registrieren“. „Anmelden“ ist immer aktiv (Browser-Autofill löst in
// Flutter-Web kein Änderungsereignis aus); geprüft wird beim Senden. Hinweise
// als `NoticeCard` über den Feldern, Live-Region höflich. Nach „Sitzung
// abgelaufen“ steht die Seite **über** der Shell ([overlay]); die E-Mail ist
// aus dem Arbeitsspeicher vorbelegt, nichts liegt dauerhaft im Speicher.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_card.dart';
import '../../ui/components/cura_pressable.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/notice_card.dart';
import '../state/physio_scope.dart';
import '../state/physio_session.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.overlay = false});

  /// Über der Shell nach abgelaufener Sitzung (Brief 3, offene Entscheidung 6).
  final bool overlay;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final FocusNode _emailNode = FocusNode(debugLabel: 'Anmeldung E-Mail');
  final FocusNode _passwordNode = FocusNode(debugLabel: 'Anmeldung Passwort');
  bool _obscure = true;
  List<SignInIssue> _issues = const <SignInIssue>[];
  bool _prefilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_prefilled) {
      _prefilled = true;
      _email.text = PhysioScope.of(context).lastEmail ?? '';
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailNode.dispose();
    _passwordNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final PhysioSession session = PhysioScope.of(context);
    if (session.status == PhysioSessionStatus.signingIn) return;
    setState(() {
      _obscure = true;
      _issues = const <SignInIssue>[];
    });
    final List<SignInIssue> issues = await session.signIn(
      _email.text,
      _password.text,
    );
    if (session.status == PhysioSessionStatus.signedIn) {
      TextInput.finishAutofillContext();
    }
    if (!mounted) return;
    if (issues.isNotEmpty) {
      setState(() => _issues = issues);
      final bool emailBad =
          issues.contains(SignInIssue.emailRequired) ||
          issues.contains(SignInIssue.emailInvalid);
      (emailBad ? _emailNode : _passwordNode).requestFocus();
      return;
    }
    switch (session.notice) {
      case SignInNotice.invalidCredentials:
        _password.clear();
        _passwordNode.requestFocus();
      case SignInNotice.notPhysio:
        _password.clear();
      case SignInNotice.none:
      case SignInNotice.rateLimited:
      case SignInNotice.offline:
      case SignInNotice.sessionExpired:
      case SignInNotice.failed:
        break;
    }
  }

  Widget? _noticeCard(PhysioSession session) {
    if (session.status == PhysioSessionStatus.signingIn) return null;
    switch (session.notice) {
      case SignInNotice.none:
        return null;
      case SignInNotice.invalidCredentials:
        return const NoticeCard(
          kind: NoticeKind.error,
          title: SP.signInInvalidTitle,
          message: SP.signInInvalidBody,
        );
      case SignInNotice.rateLimited:
        return const NoticeCard(
          kind: NoticeKind.error,
          title: SP.signInRateTitle,
          message: SP.signInRateBody,
        );
      case SignInNotice.offline:
        return NoticeCard(
          kind: NoticeKind.error,
          icon: CuraIcons.wifiOff,
          title: SP.offlineTitle,
          message: SP.signInOfflineBody,
          action: SecondaryButton(label: SP.retry, onPressed: _submit),
        );
      case SignInNotice.sessionExpired:
        return const NoticeCard(
          kind: NoticeKind.info,
          title: SP.sessionExpiredTitle,
          message: SP.sessionExpiredBody,
        );
      case SignInNotice.notPhysio:
        return const NoticeCard(
          kind: NoticeKind.info,
          title: SP.notPhysioTitle,
          message: SP.notPhysioBody,
        );
      case SignInNotice.failed:
        return const NoticeCard(
          kind: NoticeKind.error,
          title: SP.signInInvalidTitle,
          message: SP.signInFailedBody,
        );
    }
  }

  String? _emailIssue() {
    if (_issues.contains(SignInIssue.emailRequired)) return SP.emailRequired;
    if (_issues.contains(SignInIssue.emailInvalid)) return SP.emailInvalid;
    return null;
  }

  Widget _form(BuildContext context, PhysioSession session) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool busy = session.status == PhysioSessionStatus.signingIn;
    final Widget? notice = _noticeCard(session);
    final String? emailIssue = _emailIssue();
    final bool passwordIssue = _issues.contains(SignInIssue.passwordRequired);
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(SP.brandName, style: t.titleXL.copyWith(color: c.text1)),
          Text(SP.brandRole, style: t.meta.copyWith(color: c.text2)),
          const SizedBox(height: CuraSpace.s6),
          Semantics(
            header: true,
            child: Text(
              SP.signInTitle,
              style: t.title.copyWith(color: c.text1),
            ),
          ),
          const SizedBox(height: CuraSpace.s4),
          if (notice != null) ...<Widget>[
            notice,
            const SizedBox(height: CuraSpace.s4),
          ],
          CuraTextField(
            label: SP.email,
            controller: _email,
            focusNode: _emailNode,
            autofocus: true,
            readOnly: busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.none,
            autofillHints: const <String>[AutofillHints.username],
            onSubmitted: (_) => _passwordNode.requestFocus(),
          ),
          if (emailIssue != null) FieldHint(text: emailIssue),
          const SizedBox(height: CuraSpace.s3),
          CuraTextField(
            label: SP.password,
            controller: _password,
            focusNode: _passwordNode,
            readOnly: busy,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.none,
            keyboardType: TextInputType.visiblePassword,
            autofillHints: const <String>[AutofillHints.password],
            onSubmitted: (_) => _submit(),
            trailing: _EyeToggle(
              obscured: _obscure,
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          if (passwordIssue) const FieldHint(text: SP.passwordRequired),
          const SizedBox(height: CuraSpace.s6),
          PrimaryButton(
            label: busy ? SP.signInBusy : SP.signInTitle,
            busy: busy,
            busyStatus: SP.busyWait,
            onPressed: _submit,
          ),
          const SizedBox(height: CuraSpace.s4),
          Text(
            SP.signInNoRegistration,
            style: t.secondary.copyWith(color: c.text2),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PhysioSession session = PhysioScope.of(context);
    final CuraColors c = CuraColors.of(context);
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final bool desktop = box.maxWidth >= CuraSize.sideNavBreakpoint;
        final Widget form = _form(context, session);
        final Widget body = desktop
            ? Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: box.maxHeight * CuraPhysioDim.loginTopShare,
                    bottom: CuraSpace.s6,
                  ),
                  child: SizedBox(
                    width: CuraPhysioDim.loginCardWidth,
                    child: CuraCard(
                      padding: const EdgeInsets.all(CuraSpace.s6),
                      child: form,
                    ),
                  ),
                ),
              )
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: CuraPhysioDim.singleColumnMax,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(CuraSpace.pageMargin),
                    child: form,
                  ),
                ),
              );
        final Widget scroll = SingleChildScrollView(
          padding: EdgeInsets.only(bottom: keyboard),
          child: SizedBox(
            width: box.maxWidth,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: box.maxHeight - keyboard > 0
                    ? box.maxHeight - keyboard
                    : 0,
              ),
              child: body,
            ),
          ),
        );
        // Über der Shell am Rechner: Scrim und Karte, sonst deckend.
        final bool floating = widget.overlay && desktop;
        return Semantics(
          container: true,
          explicitChildNodes: true,
          scopesRoute: widget.overlay,
          namesRoute: widget.overlay,
          label: widget.overlay ? SP.signInTitle : null,
          child: ColoredBox(
            color: floating ? c.scrim : c.page,
            child: SafeArea(
              child: FocusScope(autofocus: widget.overlay, child: scroll),
            ),
          ),
        );
      },
    );
  }
}

/// Umschalter „Passwort anzeigen“ bzw. „verbergen“ (48 dp, Zustand als
/// Schalter angesagt).
class _EyeToggle extends StatelessWidget {
  const _EyeToggle({required this.obscured, required this.onPressed});

  final bool obscured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return CuraPressable(
      onPressed: onPressed,
      toggled: !obscured,
      semanticLabel: obscured ? SP.showPassword : SP.hidePassword,
      tooltip: obscured ? SP.showPassword : SP.hidePassword,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) => SizedBox.square(
        dimension: CuraSize.touchTarget,
        child: Center(
          child: CuraIcon(
            obscured ? CuraIcons.eye : CuraIcons.eyeOff,
            color: c.text1,
            size: CuraIconSize.row,
          ),
        ),
      ),
    );
  }
}
