// Raster der Patientenübersicht (Brief E-V3-11, 2.1 bis 2.4, 3.1, 6, 7): ab
// 1024 dp Fensterbreite und unter 130 % Schrift drei Spalten (Reihe 1: Kachel
// 2 und 3, Reihe 2: Kachel 4, 5, 6, Reihe 3: Kachel 7 und 8), sonst eine
// Spalte in der Reihenfolge 2 bis 8. Nicht verbundene Patienten sehen eine
// Hinweiskarte statt der Kacheln 2, 3, 4, 5 und 7, Patienten ohne aktive
// Verletzung eine statt der Kacheln 2 bis 6. Fallen alle Kacheln aus, steht
// eine Fehlerkarte statt des Rasters.
import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/patient_board.dart';
import '../../logic/physio_error_kind.dart';
import '../../theme/cura_component_metrics.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/equal_height_row.dart';
import '../../ui/components/notice_card.dart';
import '../state/patient_board_controller.dart';
import 'overview_tiles.dart';

/// Welche Kacheln der Patient hat.
enum OverviewMode {
  /// Verbunden mit aktiver Verletzung: alle Kacheln.
  full,

  /// Eingeladen, Code abgelaufen: Hinweiskarte, Kachel 6 und 8.
  notConnected,

  /// Zugang gelöscht oder wird gelöscht: Hinweiskarte, Kachel 6 und 8.
  noPatientData,

  /// Verbunden, aber ohne aktive Verletzung: Hinweiskarte, Kachel 7 und 8.
  noInjury,
}

class OverviewGrid extends StatelessWidget {
  const OverviewGrid({
    super.key,
    required this.board,
    required this.env,
    required this.mode,
    required this.firstName,
    required this.nodes,
    required this.onOpen,
    required this.onRetryTile,
    required this.onRetryAll,
    required this.onOpenHistory,
  });

  final PatientBoardController board;
  final OverviewEnv env;
  final OverviewMode mode;
  final String firstName;
  final Map<BoardTile, FocusNode> nodes;
  final void Function(BoardTile tile) onOpen;
  final void Function(BoardTile tile) onRetryTile;
  final VoidCallback onRetryAll;
  final VoidCallback onOpenHistory;

  double get _gap =>
      env.multiColumn && env.padding < CuraOverviewDim.tilePadding
      ? CuraOverviewDim.gapTight
      : (env.multiColumn ? CuraOverviewDim.gap : CuraOverviewDim.gapTight);

  Widget _tile(BoardTile t) {
    VoidCallback open() =>
        () => onOpen(t);
    VoidCallback retry() =>
        () => onRetryTile(t);
    switch (t) {
      case BoardTile.wellbeing:
        return BoardTileView<WellbeingTileData>(
          tile: board.wellbeing,
          fallbackTitle: SP.tileWellbeing,
          env: env,
          onOpen: open(),
          onRetry: retry(),
          focusNode: nodes[t],
          spec: (BuildContext c, WellbeingTileData d) =>
              wellbeingSpec(c, d, env),
        );
      case BoardTile.trend:
        return BoardTileView<List<CheckupDay>>(
          tile: board.trend,
          fallbackTitle: SP.tilePain,
          env: env,
          onOpen: open(),
          onRetry: retry(),
          focusNode: nodes[t],
          spec: (BuildContext c, List<CheckupDay> d) => painSpec(
            c,
            d,
            env,
            olderCheckupKnown:
                board.wellbeing.value?.snapshot.hasCheckup ?? false,
          ),
        );
      case BoardTile.training:
        return BoardTileView<TrainingTileData>(
          tile: board.training,
          fallbackTitle: SP.tileTrainingAppointment,
          env: env,
          onOpen: open(),
          onRetry: retry(),
          focusNode: nodes[t],
          spec: (BuildContext c, TrainingTileData d) => trainingSpec(c, d, env),
        );
      case BoardTile.exercises:
        return BoardTileView<List<ExerciseFeedback>>(
          tile: board.exercises,
          fallbackTitle: SP.tileExercises,
          env: env,
          onOpen: open(),
          onRetry: retry(),
          focusNode: nodes[t],
          spec: (BuildContext c, List<ExerciseFeedback> d) =>
              exercisesSpec(c, d, env),
        );
      case BoardTile.plan:
        return BoardTileView<PlanTileData>(
          tile: board.plan,
          fallbackTitle: SP.tilePhase,
          env: env,
          onOpen: open(),
          onRetry: retry(),
          focusNode: nodes[t],
          spec: (BuildContext c, PlanTileData d) => phaseSpec(c, d, env),
        );
      case BoardTile.questions:
        return BoardTileView<List<PracticeQuestion>>(
          tile: board.questions,
          fallbackTitle: SP.tileQuestions,
          env: env,
          onOpen: open(),
          onRetry: retry(),
          focusNode: nodes[t],
          spec: (BuildContext c, List<PracticeQuestion> d) =>
              questionsSpec(c, d, env),
        );
      case BoardTile.notes:
        return BoardTileView<List<PracticeNote>>(
          tile: board.notes,
          fallbackTitle: SP.tileNote,
          env: env,
          onOpen: open(),
          onRetry: retry(),
          focusNode: nodes[t],
          spec: (BuildContext c, List<PracticeNote> d) => noteSpec(c, d, env),
        );
    }
  }

  Widget _hint() => switch (mode) {
    OverviewMode.notConnected => NoticeCard(
      kind: NoticeKind.info,
      title: SP.noDataYetTitle(firstName),
      message: SP.noDataYetBody(firstName),
    ),
    OverviewMode.noPatientData => const NoticeCard(
      kind: NoticeKind.info,
      title: SP.noPatientDataTitle,
      message: SP.noPatientDataBody,
    ),
    OverviewMode.noInjury => NoticeCard(
      kind: NoticeKind.info,
      title: SP.noInjury,
      message: SP.noActiveInjuryBody,
      action: SecondaryButton(label: SP.openHistory, onPressed: onOpenHistory),
    ),
    OverviewMode.full => const SizedBox.shrink(),
  };

  Widget _column(List<Widget> items) {
    final List<Widget> out = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      if (i > 0) out.add(SizedBox(height: _gap));
      out.add(items[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: out,
    );
  }

  Widget _allFailed() {
    final PhysioErrorKind? kind = board.wellbeing.error;
    final bool offline = kind == PhysioErrorKind.offline;
    return NoticeCard(
      kind: NoticeKind.error,
      title: offline ? SP.offlineTitle : SP.overviewFailedTitle,
      message: offline ? SP.listOfflineBody : '',
      action: SecondaryButton(label: SP.retry, onPressed: onRetryAll),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (board.allFailed) return _allFailed();
    final List<BoardTile> order = switch (mode) {
      OverviewMode.full => BoardTile.values,
      OverviewMode.notConnected || OverviewMode.noPatientData => <BoardTile>[
        BoardTile.plan,
        BoardTile.notes,
      ],
      OverviewMode.noInjury => <BoardTile>[
        BoardTile.questions,
        BoardTile.notes,
      ],
    };
    final Widget body;
    if (env.multiColumn) {
      if (mode == OverviewMode.full) {
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            EqualHeightRow(
              flex: const <int>[1, 2],
              gap: _gap,
              children: <Widget>[
                _tile(BoardTile.wellbeing),
                _tile(BoardTile.trend),
              ],
            ),
            SizedBox(height: _gap),
            EqualHeightRow(
              flex: const <int>[1, 1, 1],
              gap: _gap,
              children: <Widget>[
                _tile(BoardTile.training),
                _tile(BoardTile.exercises),
                _tile(BoardTile.plan),
              ],
            ),
            SizedBox(height: _gap),
            EqualHeightRow(
              flex: const <int>[2, 1],
              gap: _gap,
              children: <Widget>[
                _tile(BoardTile.questions),
                _tile(BoardTile.notes),
              ],
            ),
          ],
        );
      } else {
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _hint(),
            SizedBox(height: _gap),
            EqualHeightRow(
              flex: const <int>[1, 1, 1],
              gap: _gap,
              children: <Widget>[
                _tile(order[0]),
                _tile(order[1]),
                const SizedBox.shrink(),
              ],
            ),
          ],
        );
      }
    } else {
      body = _column(<Widget>[
        if (mode != OverviewMode.full) _hint(),
        for (final BoardTile t in order) _tile(t),
      ]);
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.list,
      label: SP.overviewList,
      child: body,
    );
  }
}
