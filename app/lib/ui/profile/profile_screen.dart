// `ProfileScreen` (Design-Brief v3 7.11; Plan 3.4): das Ziel „Profil“ der
// Leiste.
//
// - Kopf: Avatar 56 dp mit der Initiale, Name (`titleXL`), darunter
//   „Verletzung · Phase · Woche“ aus dem lokalen Zustand.
// - Drei `StatCell` auf `card`: Streak, Trainingstage (erledigte Trainingstage
//   im Pfad) und Freezes, Zahl in `leadText`. Alles wird aus dem Zustand
//   abgeleitet, nichts neu gespeichert.
// - Liste (`SettingsRow`, 56 dp, Pfeil): Deine Daten (bestehendes Sheet),
//   Manny-Look, Darstellung, Hilfe und Datenschutz. Im Backend-Modus steht
//   „Mein Plan und meine Verletzung“ (Akte, F2-4b3) als erste Zeile; im
//   Demo-Modus gibt es sie nicht. Danach, ebenfalls nur im Backend-Modus,
//   „Frage an meinen Physio“ mit der Zahl offener Fragen als Text (F2-6c2);
//   „Erinnerungen“ entfällt, bis es eine Spezifikation gibt (Plan 3.4, O-23).
//
// Die Sheets „Manny-Look“ und „Darstellung“ öffnen über der Home-Route; der
// Fokus kehrt auf die Zeile zurück.
import 'package:flutter/material.dart';

import '../../l10n/strings_de.dart';
import '../../logic/framework.dart';
import '../../logic/manny_look.dart';
import '../../logic/path_derivation.dart';
import '../../logic/path_view_model.dart';
import '../../logic/path_generator.dart';
import '../../logic/profile_summary.dart';
import '../../logic/streak.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/avatar.dart';
import '../components/cura_card.dart';
import '../components/page_header.dart';
import '../components/scoreboard.dart';
import '../components/settings_row.dart';
import '../components/tab_page.dart';
import '../home/home_shell.dart';
import '../routes/app_routes.dart';
import '../routes/route_focus.dart';
import 'display_sheet.dart';
import 'manny_look_sheet.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FocusNode _recordFocus = FocusNode(debugLabel: 'Profil: Akte');
  final FocusNode _questionFocus = FocusNode(
    debugLabel: 'Profil: Frage an meinen Physio',
  );
  final FocusNode _dataFocus = FocusNode(debugLabel: 'Profil: Deine Daten');
  final FocusNode _lookFocus = FocusNode(debugLabel: 'Profil: Manny-Look');
  final FocusNode _displayFocus = FocusNode(debugLabel: 'Profil: Darstellung');
  final FocusNode _helpFocus = FocusNode(debugLabel: 'Profil: Hilfe');

  @override
  void dispose() {
    _recordFocus.dispose();
    _questionFocus.dispose();
    _dataFocus.dispose();
    _lookFocus.dispose();
    _displayFocus.dispose();
    _helpFocus.dispose();
    super.dispose();
  }

  Future<void> _open(Route<void> route, FocusNode trigger) =>
      pushReturningFocus<void>(Navigator.of(context), route, trigger: trigger);

  @override
  Widget build(BuildContext context) {
    final AppController controller = AppScope.of(context);
    final state = controller.state;
    final BackendSession? session = SessionScope.maybeOf(context);
    final StreakView streak = StreakEngine.view(state.streak);
    final String name;
    final String? subtitle;
    final int trainingDays;
    if (session == null) {
      final progress = computePathProgress(
        injuryDate: state.onboarding.injuryDate,
        today: controller.today,
        completedUnitIds: state.path.completedUnitIds,
      );
      name = state.onboarding.firstName.trim();
      subtitle = S.profileSubtitle(
        injuryShortName(state.onboarding.injuryType),
        progress.phase,
        progress.week,
      );
      trainingDays = trainingDaysDone(progress);
    } else {
      // Backend-Modus (F2-4b1-6): Name und Verletzung vom Physio, Phase und
      // Woche aus dem Plan; nie Beispieldaten.
      final DerivedPath derived = session.derivedPath();
      final Framework? framework = session.framework;
      name = framework?.patient.firstName.trim() ?? '';
      final String label = framework?.injury?.label.trim() ?? '';
      final bool hasPlan = derived.available && !derived.isEmpty;
      subtitle = hasPlan
          ? (label.isEmpty
                ? S.profileSubtitleNoInjury(derived.phase, derived.week)
                : S.profileSubtitle(label, derived.phase, derived.week))
          : (label.isEmpty ? null : label);
      trainingDays = derived.model.weeks.fold<int>(
        0,
        (int n, WeekView w) =>
            n + w.days.where((UnitView u) => u.state == UnitState.done).length,
      );
    }
    final String initial = nameInitial(name);
    final MannyLook look = state.mannyLook;
    final String lookName = look == MannyLook.brille
        ? S.mannyLookWith
        : S.mannyLookWithout;
    final CuraColors colors = CuraColors.of(context);
    final Widget header = PageHeader(
      title: name.isEmpty ? S.navProfile : name,
      subtitle: subtitle,
    );
    final List<SettingsRow> rows = <SettingsRow>[
      // Akte „Mein Plan und meine Verletzung“: nur im Backend-Modus (F2-4b3);
      // die Demo-Liste bleibt unverändert.
      if (session != null)
        SettingsRow(
          title: S.recordTitle,
          focusNode: _recordFocus,
          onPressed: () => _open(AppRoutes.record(context), _recordFocus),
        ),
      // „Frage an meinen Physio“ (F2-6c2): nur im Backend-Modus, Wert als Text
      // („2 offen“, kein Badge), nach der Akte (Ergänzung 5, 7.1).
      if (session != null)
        SettingsRow(
          title: S.askTitle,
          value: session.openQuestionCount == 0
              ? S.askNoneOpen
              : S.askOpenCount(session.openQuestionCount),
          focusNode: _questionFocus,
          onPressed: () => _open(AppRoutes.questions(context), _questionFocus),
        ),
      SettingsRow(
        title: S.profileRowData,
        focusNode: _dataFocus,
        onPressed: () =>
            HomeShellScope.of(context).openDataSheet(trigger: _dataFocus),
      ),
      SettingsRow(
        title: S.profileRowLook,
        value: lookName,
        focusNode: _lookFocus,
        onPressed: () => _open(MannyLookSheet.route(context), _lookFocus),
      ),
      SettingsRow(
        title: S.profileRowDisplay,
        focusNode: _displayFocus,
        onPressed: () => _open(DisplaySheet.route(context), _displayFocus),
      ),
      SettingsRow(
        title: S.profileRowHelp,
        focusNode: _helpFocus,
        onPressed: () => _open(AppRoutes.privacy(context), _helpFocus),
      ),
    ];
    return TabPage(
      header: initial.isEmpty
          ? header
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Avatar(initials: initial, size: CuraDim.profileAvatar),
                const SizedBox(width: CuraSpace.s4),
                Expanded(child: header),
              ],
            ),
      children: <Widget>[
        _ProfileStats(
          streak: streak.count,
          trainingDays: trainingDays,
          freezes: streak.freezes,
        ),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: S.profileListLabel,
          child: CuraCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < rows.length; i++) ...<Widget>[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CuraSpace.s4,
                      ),
                      child: SizedBox(
                        height: CuraSize.hairline,
                        child: ColoredBox(color: colors.hair),
                      ),
                    ),
                  // 4 dp um jede Zeile plus Haarlinie: mindestens 8 dp zwischen
                  // zwei Zielen (Brief 3.3).
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: CuraSpace.s1),
                    child: rows[i],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Die drei Zellen auf einer `card`. Passt das längste Label
/// („Trainingstage“) in die Spalte, stehen sie nebeneinander (Haarlinien
/// dazwischen); sonst, und ab 160 % Schrift (Brief 9), untereinander. Das Label
/// bricht nie mitten im Wort um.
class _ProfileStats extends StatelessWidget {
  const _ProfileStats({
    required this.streak,
    required this.trainingDays,
    required this.freezes,
  });

  final int streak;
  final int trainingDays;
  final int freezes;

  @override
  Widget build(BuildContext context) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography type = CuraTypography.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final bool compact =
        MediaQuery.sizeOf(context).width < kBoardCompactBelowWidth;
    final List<Widget> cells = <Widget>[
      StatCell(
        label: S.profileTileStreak,
        value: streak.toString(),
        unit: S.unitDays,
        semanticLabel: S.profileStreakLabel(streak),
        onCard: true,
        compact: compact,
      ),
      StatCell(
        label: S.profileTileDays,
        value: trainingDays.toString(),
        semanticLabel: S.profileTileLabel(S.profileTileDays, trainingDays),
        onCard: true,
        compact: compact,
      ),
      StatCell(
        label: S.profileTileFreezes,
        value: freezes.toString(),
        semanticLabel: S.profileTileLabel(S.profileTileFreezes, freezes),
        onCard: true,
        compact: compact,
      ),
    ];
    final Widget divider = ColoredBox(color: colors.hair);
    return CuraCard(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final TextPainter painter = TextPainter(
            text: TextSpan(text: S.profileTileDays, style: type.meta),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout();
          final double labelWidth = painter.width.ceilToDouble();
          painter.dispose();
          final double cell =
              (box.maxWidth - 2 * (2 * CuraSpace.s3 + CuraSize.hairline)) /
              cells.length;
          final bool stackedScale =
              scaler.scale(CuraSpace.s4) / CuraSpace.s4 >= kBoardStackFromScale;
          final bool side =
              !stackedScale && labelWidth + CuraSize.measureSlack <= cell;
          if (side) {
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < cells.length; i++) ...<Widget>[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: CuraSpace.s3,
                        ),
                        child: SizedBox(
                          width: CuraSize.hairline,
                          child: divider,
                        ),
                      ),
                    Expanded(child: cells[i]),
                  ],
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < cells.length; i++) ...<Widget>[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: CuraSpace.s3),
                    child: SizedBox(height: CuraSize.hairline, child: divider),
                  ),
                cells[i],
              ],
            ],
          );
        },
      ),
    );
  }
}
