// Schritt 4: Verletzungstyp (Design-Brief v3 7.1, UI-14). Vier `CuraChoiceCard`s
// (Radio-Gruppe), Einfachauswahl; bei „Anderes“ erscheint ein optionales
// Textfeld („Was ist passiert?“), „Weiter“ ist trotzdem aktiv. Auswahl und
// Freitext werden sofort gespeichert. Bei allen Typen außer Kreuzband erscheint
// direkt unter der gewählten Karte der Hinweis, dass es noch keinen eigenen
// Pfad gibt (Beispielpfad), als `NoticeCard info`.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/injury_type.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';
import '../../theme/tokens.dart';
import '../components/cura_choice_card.dart';
import '../components/input_field.dart';
import '../components/notice_card.dart';

class Step3Injury extends StatefulWidget {
  const Step3Injury({super.key, required this.prompt});

  final Widget prompt;

  @override
  State<Step3Injury> createState() => _Step3InjuryState();
}

class _Step3InjuryState extends State<Step3Injury> {
  late final TextEditingController _other;

  static const List<(InjuryType, String)> _types = <(InjuryType, String)>[
    (InjuryType.acl, S.injuryAcl),
    (InjuryType.ankle, S.injuryAnkle),
    (InjuryType.muscle, S.injuryMuscle),
    (InjuryType.other, S.injuryOther),
  ];

  @override
  void initState() {
    super.initState();
    final String saved =
        context
            .getInheritedWidgetOfExactType<AppScope>()
            ?.notifier
            ?.state
            .onboarding
            .injuryOther ??
        '';
    _other = TextEditingController(text: saved);
  }

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final InjuryType? selected = c.state.onboarding.injuryType;
    Widget card(int i) {
      final (InjuryType type, String title) = _types[i];
      return Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s3),
        child: Builder(
          builder: (BuildContext cardContext) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CuraChoiceCard(
                title: title,
                selected: selected == type,
                index: i + 1,
                total: _types.length,
                onSelected: () => c.selectInjury(type),
              ),
              // Nur der Kreuzband-Pfad ist ausgearbeitet. Der Hinweis steht
              // direkt unter der gewählten Karte: Sie liegt nach dem Tippen im
              // Sichtfeld, also auch der Hinweis, ohne Scrollen und Animation.
              if (selected == type && type != InjuryType.acl) ...<Widget>[
                const SizedBox(height: CuraSpace.s2),
                _RevealNote(target: cardContext),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        widget.prompt,
        const SizedBox(height: CuraSpace.s6),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: S.onboardingTitleInjury,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[for (int i = 0; i < _types.length; i++) card(i)],
          ),
        ),
        if (selected == InjuryType.other)
          InputField(
            label: S.injuryOtherLabel,
            controller: _other,
            textInputAction: TextInputAction.done,
            onChanged: c.setInjuryOther,
          ),
      ],
    );
  }
}

/// Hinweis „noch keinen eigenen Pfad“: Beim Erscheinen wird die gewählte Karte
/// samt Hinweis in den sichtbaren Bereich gescrollt, falls sie (bei großer
/// Schrift oder kleinem Fenster) am unteren Rand sitzt. Bei reduzierter
/// Bewegung ohne Animation.
class _RevealNote extends StatefulWidget {
  const _RevealNote({required this.target});

  /// Kontext der Karte samt Hinweis; dieser Bereich wird sichtbar gemacht.
  final BuildContext target;

  @override
  State<_RevealNote> createState() => _RevealNoteState();
}

class _RevealNoteState extends State<_RevealNote> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bool reduced = CuraMotion.of(context).reduced;
      Scrollable.ensureVisible(
        widget.target,
        duration: reduced ? Duration.zero : MotionTokens.fast,
        curve: CuraMotion.easing,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Neuer Hinweis: Live-Region, der Screenreader sagt ihn an.
    return Semantics(
      container: true,
      label: S.injuryNoOwnPath,
      excludeSemantics: true,
      liveRegion: true,
      child: const NoticeCard(
        kind: NoticeKind.info,
        message: S.injuryNoOwnPath,
      ),
    );
  }
}
