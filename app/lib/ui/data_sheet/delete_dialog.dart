// `DeleteDialog` „Alles löschen?“ (Design-Brief v3 7.12; Ergänzung 1, 3.2, Plan
// 6.3, UI-49 bis 52).
//
// - Aufbau: Titel, Text; neutral (Brief 7.12): „Ja, alles löschen“ als
//   Primärknopf (`ink`), „Abbrechen“ (Anfangsfokus) als `CuraTextButton`.
//   Opak (`card`), kein Blur; weder Kupfer noch `lead`, `error` nur im
//   Fehlerhinweis.
// - Abbrechen, Zurück, Escape und Scrim brechen ab; es wird nichts gelöscht.
// - Ablauf: `await controller.deleteAll()`; bei Erfolg ersetzt
//   `AppRoutes.restartOnboarding` den gesamten Navigationsstapel (der
//   `OnboardingFlow` ruft `completeDeletion()` nach seinem ersten Frame, Plan
//   6.3). Ein Doppeltipp startet nur einen Vorgang (und der Controller reicht
//   einen laufenden Vorgang ohnehin weiter).
// - Laden: Solange der Vorgang läuft, sind Zurück, Escape, Scrim und „Abbrechen“
//   wirkungslos (`PopScope`, Barriere ignoriert) und „Ja, alles löschen“ ist
//   gesperrt. Erst nach mehr als 300 ms zeigt der Knopf den Fortschrittskreis
//   samt Statusansage „Wird gelöscht“ (`PrimaryButton(busy)`, Erratum E-3).
// - Fehler: `DeleteErrorNotice` über den Knöpfen, der Knopf heißt „Nochmal
//   versuchen“; der Zustand im Speicher blieb unverändert (Controller).
import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/strings_de.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../../data/account_deleter.dart' show DeletionOutcome;
import '../../theme/cura_motion.dart';
import '../components/cura_dialog.dart';
import '../components/cura_buttons.dart';
import '../routes/app_routes.dart';
import '../routes/cura_dialog_route.dart';
import 'delete_error_notice.dart';

class DeleteDialog extends StatefulWidget {
  const DeleteDialog({super.key});

  static CuraDialogRoute<void> route(BuildContext context) {
    return CuraDialogRoute<void>(
      context: context,
      builder: (BuildContext context) => const DeleteDialog(),
    );
  }

  @override
  State<DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<DeleteDialog> {
  /// Ein Vorgang läuft (ab dem Tipp).
  bool _pending = false;

  /// Der Fortschrittskreis ist sichtbar (ab 300 ms).
  bool _busyVisible = false;
  bool _failed = false;

  /// Ausgang des letzten Versuchs im Backend-Modus (nur bei Fehler).
  DeletionOutcome? _outcome;

  /// Nach einem Fehler heißt der Button „Nochmal versuchen“, auch während des
  /// nächsten Versuchs.
  bool _everFailed = false;
  Timer? _busyTimer;

  @override
  void dispose() {
    _busyTimer?.cancel();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_pending) return;
    final NavigatorState navigator = Navigator.of(context);
    final AppController controller = context
        .getInheritedWidgetOfExactType<AppScope>()!
        .notifier!;
    final bool backend = SessionScope.read(context) != null;
    setState(() {
      _pending = true;
      _failed = false;
    });
    _busyTimer = Timer(CuraMotion.busyDelay, () {
      if (mounted && _pending) setState(() => _busyVisible = true);
    });
    try {
      await controller.deleteAll();
    } catch (e) {
      debugPrint('Löschen fehlgeschlagen: $e');
      _busyTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _pending = false;
        _busyVisible = false;
        _failed = true;
        _everFailed = true;
        // Im Backend-Modus nennt der Ausgang, was geschah (A11, V2-100).
        // Bricht ein neuer Versuch ohne Ergebnis ab, gilt nach `dataGone` der
        // vorige Ausgang weiter: Er weiß, ob der Server gelöscht hat.
        _outcome = e is DeletionIncompleteException
            ? e.outcome
            : (controller.isDataGone ? _outcome : null);
      });
      return;
    }
    _busyTimer?.cancel();
    // Der Stapel wird ersetzt; was danach noch auf diesem Dialog steht, geht
    // mit der Route unter. Fehlt der Navigator, gibt es nichts zu ersetzen.
    if (!navigator.mounted) return;
    // Backend-Modus: der Code-Start beginnt bei Schritt 1 (er hebt die
    // Schreibsperre und zeigt „Alle Daten sind gelöscht“ bzw. „Löschen nicht
    // bestätigt“); Demo: Onboarding.
    if (backend) {
      AppRoutes.restartToCodeStart(navigator);
    } else {
      AppRoutes.restartOnboarding(navigator);
    }
  }

  /// Das Konto ist gelöscht, das lokale Aufräumen steht aus
  /// ([DeletionOutcome.localFailure], ohne Bestätigung
  /// [DeletionOutcome.detachedLocalFailure]): der Controller sperrt das Schreiben. Es
  /// gibt keinen Weg zurück in den normalen Betrieb: „Schließen“ führt zur
  /// Startsperre (`StartGate`: „Löschen noch nicht abgeschlossen“), die das
  /// Aufräumen abschließt.
  ///
  /// Das gilt auch, wenn ein Wiederholversuch ohne Ergebnis abbricht (kein
  /// [_outcome]): Solange der Controller `isDataGone` meldet, ist das Konto
  /// weg und der Dialog kennt keinen Weg zurück.
  bool get _dataGone =>
      _failed &&
      (_outcome == DeletionOutcome.localFailure ||
          _outcome == DeletionOutcome.detachedLocalFailure ||
          (context
                  .getInheritedWidgetOfExactType<AppScope>()
                  ?.notifier
                  ?.isDataGone ??
              false));

  void _cancel() {
    if (_pending) return;
    final NavigatorState navigator = Navigator.of(context);
    if (_dataGone) {
      AppRoutes.restartToStartGate(navigator);
      return;
    }
    navigator.pop();
  }

  String _errorText() => switch (_outcome) {
    DeletionOutcome.unclear => S.deleteErrorUnclear,
    DeletionOutcome.localFailure => S.deleteErrorLocal,
    DeletionOutcome.detachedLocalFailure => S.deleteErrorDetachedLocal,
    null when _dataGone => S.deleteErrorLocal,
    DeletionOutcome.notDeleted => S.deleteErrorOffline,
    _ => S.deleteError,
  };

  @override
  Widget build(BuildContext context) {
    final bool backend = SessionScope.maybeOf(context) != null;
    return PopScope(
      // Nach `dataGone` führt Zurück wie „Schließen“ zur Startsperre.
      canPop: !_pending && !_dataGone,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop && _dataGone) _cancel();
      },
      child: DeleteDialogView(
        backend: backend,
        errorText: _failed ? _errorText() : null,
        closeOnly:
            _failed && (_outcome == DeletionOutcome.unclear || _dataGone),
        everFailed: _everFailed,
        busy: _busyVisible,
        onDelete: _delete,
        onCancel: _busyVisible ? null : _cancel,
      ),
    );
  }
}

/// Darstellung des Dialogs ohne Zustandsquelle (auch für die Szenarien der
/// Prüfumgebung): [errorText] gesetzt = Fehlerhinweis, [closeOnly] = der
/// untere Knopf heißt „Schließen“ statt „Abbrechen“.
class DeleteDialogView extends StatelessWidget {
  const DeleteDialogView({
    super.key,
    required this.backend,
    required this.onDelete,
    required this.onCancel,
    this.errorText,
    this.closeOnly = false,
    this.everFailed = false,
    this.busy = false,
  });

  final bool backend;
  final String? errorText;
  final bool closeOnly;
  final bool everFailed;
  final bool busy;
  final VoidCallback onDelete;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final String? error = errorText;
    return CuraDialog(
      title: S.deleteTitle,
      message: backend ? S.deleteTextBackend : S.deleteText,
      extra: error != null ? DeleteErrorNotice(message: error) : null,
      actions: <Widget>[
        PrimaryButton(
          label: everFailed ? S.retry : S.deleteConfirm,
          busy: busy,
          busyStatus: S.busyStatusDeleting,
          onPressed: onDelete,
        ),
        CuraTextButton(
          label: closeOnly ? S.deleteClose : S.cancel,
          autofocus: true,
          // Vor dem sichtbaren Fortschrittskreis bleibt die Fläche unverändert
          // (kein Flackern); die Handler ignorieren den Tipp während des
          // Vorgangs.
          onPressed: onCancel,
        ),
      ],
    );
  }
}
