// Platzhalterseiten (Ergänzung 6, 5): „Übungen“ und „Chats“ mit je einer
// `NoticeCard info`, ohne Aktion und ohne Manny, mit Überschrift Ebene 1. Dazu
// die Rückzeile der Unterseiten.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/notice_card.dart';
import 'physio_chrome.dart';

/// Rückzeile oben auf Unterseiten (48 dp, Label = Name der Vorseite).
class PhysioBackRow extends StatelessWidget {
  const PhysioBackRow({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: CuraTextButton(
      label: label,
      semanticLabel: SP.backTo(label),
      icon: CuraIcons.arrowLeft,
      flushStart: true,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    ),
  );
}

class _InfoPage extends StatelessWidget {
  const _InfoPage({
    required this.title,
    required this.noticeTitle,
    required this.noticeBody,
    required this.icon,
  });

  final String title;
  final String noticeTitle;
  final String noticeBody;
  final CuraIconData icon;

  @override
  Widget build(BuildContext context) => PhysioPageFrame(
    docTitle: SP.docTitle(title),
    builder: (BuildContext context, double width) => SingleChildScrollView(
      padding: const EdgeInsets.only(top: CuraSpace.s6, bottom: CuraSpace.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PhysioHeading(title: title),
          const SizedBox(height: CuraSpace.s4),
          NoticeCard(
            kind: NoticeKind.info,
            icon: icon,
            title: noticeTitle,
            message: noticeBody,
          ),
        ],
      ),
    ),
  );
}

class ExercisesPage extends StatelessWidget {
  const ExercisesPage({super.key});

  @override
  Widget build(BuildContext context) => _InfoPage(
    title: SP.navExercises,
    noticeTitle: SP.exercisesPlaceholderTitle,
    noticeBody: SP.exercisesPlaceholderBody,
    icon: CuraIcons.dumbbell,
  );
}

/// Seite „Chats“ (Zielname); ohne Chat-Funktion (O-27).
class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});

  @override
  Widget build(BuildContext context) => _InfoPage(
    title: SP.navChats,
    noticeTitle: SP.chatsPlaceholderTitle,
    noticeBody: SP.messagesPlaceholderBody,
    icon: CuraIcons.chat,
  );
}
