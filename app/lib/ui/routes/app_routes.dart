// Routen der App (Plan 4.1) als Fabrikfunktionen. Die Seiten selbst liegen
// in `lib/ui/onboarding/` und `lib/ui/home/`.
import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../state/app_controller.dart' show StartNotice;
import '../chat/manny_chat_screen.dart';
import '../home/home_shell.dart';
import '../messages/example_chat_screen.dart';
import '../messages/example_contacts.dart';
import '../onboarding/onboarding_flow.dart';
import '../onboarding/privacy_placeholder_page.dart';
import '../questions/question_screen.dart';
import '../record/record_screen.dart';
import '../start/bound_start_gate.dart';
import '../start/code_start_flow.dart';
import '../start/start_gate.dart';
import 'cura_page_route.dart';

abstract final class AppRoutes {
  /// Onboarding bei [step] (0 … 3) mit einem Hinweis nach Löschen bzw.
  /// unlesbaren Daten. Ohne [step] gilt der gespeicherte Schritt.
  static Route<void> onboarding(
    BuildContext context, {
    int? step,
    StartNotice notice = StartNotice.none,
  }) => curaPageRoute<void>(
    context,
    (BuildContext context) => OnboardingFlow(initialStep: step, notice: notice),
  );

  /// Home mit den Zielen Pfad, Heute, Chats und Profil; öffnet auf Heute
  /// (Brief v3 5.1).
  static Route<void> home(BuildContext context) =>
      curaPageRoute<void>(context, (BuildContext context) => const HomeShell());

  /// Backend-Modus, nicht gebunden (oder gebunden ohne Einwilligung): Code-Start.
  static Route<void> codeStart(BuildContext context) => curaPageRoute<void>(
    context,
    (BuildContext context) => const CodeStartFlow(),
  );

  /// Backend-Modus, gebunden: Plan laden, dann Home.
  static Route<void> boundStart(BuildContext context) => curaPageRoute<void>(
    context,
    (BuildContext context) => const BoundStartGate(),
  );

  /// Ersetzt den Navigationsstapel durch den Code-Start (gelöste Bindung,
  /// Löschen im Backend-Modus).
  static void restartToCodeStart(NavigatorState navigator) {
    unawaited(
      navigator.pushAndRemoveUntil<void>(
        codeStart(navigator.context),
        (Route<dynamic> r) => false,
      ),
    );
  }

  /// Ersetzt den Navigationsstapel durch den `StartGate` (er lädt neu und
  /// zeigt bei unvollständiger Löschung die Startsperre „Löschen noch nicht
  /// abgeschlossen“).
  static void restartToStartGate(NavigatorState navigator) {
    unawaited(
      navigator.pushAndRemoveUntil<void>(
        curaPageRoute<void>(
          navigator.context,
          (BuildContext context) => const StartGate(),
        ),
        (Route<dynamic> r) => false,
      ),
    );
  }

  /// Platzhalterseite „Datenschutzerklärung“ (aus Onboarding Schritt 2).
  static Route<void> privacy(BuildContext context) => curaPageRoute<void>(
    context,
    (BuildContext context) => const PrivacyPlaceholderPage(),
  );

  /// Akte „Mein Plan und meine Verletzung“ (F2-4b3, R2): Vollbild über Home,
  /// ohne Leiste, mit Zurück. Nur im Backend-Modus (Profil → Zeile); die Seite
  /// braucht die Sitzung.
  static Route<void> record(BuildContext context) => curaPageRoute<void>(
    context,
    (BuildContext context) => const RecordScreen(),
  );

  /// „Frage an meinen Physio“ (F2-6c2, Ergänzung 5, 7): Vollbild über Home,
  /// ohne Leiste, mit Zurück. Nur im Backend-Modus (Profil → Zeile); die Seite
  /// braucht die Sitzung.
  static Route<void> questions(BuildContext context) => curaPageRoute<void>(
    context,
    (BuildContext context) => const QuestionScreen(),
  );

  /// Vollbild-Route Manny-Chat (Ergänzung 2, 3.2): Beispielverlauf, ohne
  /// Nav und ohne Button-Gruppe.
  static Route<void> mannyChat(BuildContext context) =>
      MannyChatScreen.route(context);

  /// Vollbild-Route Beispiel-Chat eines Kontakts (Ergänzung 2, 3.4); wird
  /// über die Home-Route gelegt (Ziel Chats).
  static Route<void> exampleChat(
    BuildContext context,
    ExampleContact contact,
  ) => ExampleChatScreen.route(context, contact);

  /// Löschen bestätigt (Ergänzung 1, 3.2; U4): ersetzt den gesamten
  /// Navigationsstapel durch das Onboarding bei Schritt 1. Ablauf des
  /// Aufrufers: erst `await controller.deleteAll()` (bei Fehler im Dialog
  /// bleiben), dann diese Methode; der `OnboardingFlow` ruft nach seinem ersten
  /// Frame `controller.completeDeletion()` und zeigt den Hinweis.
  ///
  /// Kein Rückgabewert: Das Future von `pushAndRemoveUntil` endet erst mit der
  /// neuen Route und darf nicht abgewartet werden.
  static void restartOnboarding(
    NavigatorState navigator, {
    StartNotice notice = StartNotice.deleted,
  }) {
    final Route<void> route = onboarding(
      navigator.context,
      step: 0,
      notice: notice,
    );
    unawaited(
      navigator.pushAndRemoveUntil<void>(route, (Route<dynamic> r) => false),
    );
  }
}
