// Konto (Ergänzung 6, 4): Avatar, Name, Praxis, E-Mail als lesbare Zeilen,
// Themenumschalter System · Hell · Dunkel (Nutzerentscheidung 3) und
// „Abmelden“. Abmelden gelingt auch offline (lokal) und verwirft alle Daten im
// Speicher; nur bei ungespeichertem Plan fragt eine Warnung vorher (Plan E15).
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show PhysioProfile;
import '../../l10n/strings_physio_de.dart';
import '../../logic/display_settings.dart' show ThemeChoice;
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/initials_avatar.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_card.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/segmented.dart';
import '../state/physio_scope.dart';
import '../state/physio_session.dart';
import '../shell/physio_chrome.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  Future<void> _signOut(BuildContext context, PhysioSession session) async {
    if (PhysioShellScope.maybeOf(context)?.guard?.hasUnsavedChanges ?? false) {
      final bool ok = await askPhysioDiscard(
        context,
        title: SP.signOutUnsavedTitle,
        message: SP.signOutUnsavedBody,
        confirmLabel: SP.signOut,
      );
      if (!ok) return;
    }
    await session.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final PhysioSession session = PhysioScope.of(context);
    final PhysioProfile? profile = session.profile;
    final bool wide = PhysioShellScope.wideOf(context);
    return PhysioPageFrame(
      docTitle: SP.docTitle(SP.accountTitle),
      maxWidth: CuraPhysioDim.singleColumnMax,
      builder: (BuildContext context, double width) => SingleChildScrollView(
        padding: const EdgeInsets.only(top: CuraSpace.s6, bottom: CuraSpace.s6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const PhysioHeading(title: SP.accountTitle),
            const SizedBox(height: CuraSpace.s4),
            if (profile == null)
              NoticeCard(
                kind: NoticeKind.error,
                title: SP.accountLoadFailed,
                message: '',
                action: SecondaryButton(
                  label: SP.retry,
                  onPressed: session.restore,
                ),
              )
            else
              _ProfileCard(profile: profile),
            const SizedBox(height: CuraSpace.s6),
            const _ThemeChooser(),
            const SizedBox(height: CuraSpace.s6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SizedBox(
                width: wide ? CuraPhysioDim.signOutButtonWidth : null,
                child: SecondaryButton(
                  label: SP.signOut,
                  icon: CuraIcons.logOut,
                  onPressed: () => _signOut(context, session),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile});

  final PhysioProfile profile;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              InitialsAvatar(
                initials: physioInitialsOfName(profile.displayName),
                size: CuraDim.profileAvatar,
              ),
              const SizedBox(width: CuraSpace.s4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      profile.displayName,
                      style: t.title.copyWith(color: c.text1),
                    ),
                    Text(
                      profile.practiceName,
                      style: t.secondary.copyWith(color: c.text2),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: CuraSpace.s3),
          _InfoRow(label: SP.name, value: profile.displayName),
          _InfoRow(label: SP.practice, value: profile.practiceName),
          if (profile.email != null)
            _InfoRow(label: SP.email, value: profile.email!),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      label: SP.labelWithValue(label, value),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraSize.settingsRow),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(label, style: t.secondary.copyWith(color: c.text2)),
              Text(value, style: t.bodyStrong.copyWith(color: c.text1)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeChooser extends StatelessWidget {
  const _ThemeChooser();

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final theme = PhysioScope.themeOf(context);
    return ListenableBuilder(
      listenable: theme,
      builder: (BuildContext context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(SP.themeLabel, style: t.heading.copyWith(color: c.text1)),
          const SizedBox(height: CuraSpace.s2),
          Segmented<ThemeChoice>(
            groupLabel: SP.themeLabel,
            value: theme.choice,
            onChanged: theme.set,
            options: const <SegmentedOption<ThemeChoice>>[
              SegmentedOption<ThemeChoice>(
                value: ThemeChoice.system,
                label: SP.themeSystem,
              ),
              SegmentedOption<ThemeChoice>(
                value: ThemeChoice.light,
                label: SP.themeLight,
              ),
              SegmentedOption<ThemeChoice>(
                value: ThemeChoice.dark,
                label: SP.themeDark,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
