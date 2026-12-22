// Panel „Notizen“ (Brief E-V3-11, 4.7): oben das Feld „Neue Notiz“ mit dem
// Hinweis, wer sie sieht, darunter die bisherigen Notizen; „Notiz speichern“
// steht fest im Fuß (ab 130 % Schrift am Ende des Inhalts). Die Logik liegt im
// `NoteController`; das Panel zeigt nur seinen Zustand.
//
// Anfangsfokus ist die Überschrift des Panels, nicht das Feld (am Handy soll
// die Tastatur beim Lesen nicht aufspringen). Beim Speichern ist das Feld
// schreibgeschützt und das Panel nicht schließbar; bei einem Fehler bleibt der
// Text stehen (Karte im Panel, „Nochmal versuchen“ mit derselben Notiz-ID).
// Mit Text fragt das Schließen nach („Änderungen verwerfen?“). Das Panel
// meldet sich bei `PhysioUnsavedGuard` an, damit auch Zielwechsel und Abmelden
// fragen bzw. während des Speicherns gesperrt sind.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/note_form.dart';
import '../../logic/physio_error_kind.dart';
import '../../logic/patient_board.dart' show PracticeNote;
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/notice_card.dart';
import '../shell/physio_chrome.dart';
import '../state/note_controller.dart';
import '../state/patient_board_controller.dart';
import 'overview_details.dart';
import 'overview_tiles.dart';

/// „Notiz speichern“; schließt das Panel (Ergebnis `true`), sobald die Notiz
/// angekommen ist. Wirkungslos, solange ein Aufruf läuft.
Future<void> submitNote(BuildContext context, NoteController note) async {
  final NavigatorState navigator = Navigator.of(context);
  final bool saved = await note.submit();
  if (saved && navigator.mounted) navigator.pop(true);
}

/// Fester Knopf im Fuß des Panels.
class NoteSaveButton extends StatelessWidget {
  const NoteSaveButton({super.key, required this.note});

  final NoteController note;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: note,
    builder: (BuildContext context, _) => PrimaryButton(
      label: SP.noteSave,
      busy: note.isSaving,
      busyStatus: SP.saving,
      semanticHint: note.form.isValid ? null : SP.noteEmptyHint,
      onPressed: note.canSubmit || note.isSaving
          ? () => submitNote(context, note)
          : null,
    ),
  );
}

class NotesPanelBody extends StatefulWidget {
  const NotesPanelBody({
    super.key,
    required this.board,
    required this.env,
    required this.note,
    this.guard,
    this.saveInBody = false,
  });

  final PatientBoardController board;
  final OverviewEnv env;
  final NoteController note;
  final PhysioUnsavedGuard? guard;

  /// Ab 130 % Schrift steht der Knopf am Ende des Inhalts statt im Fuß.
  final bool saveInBody;

  @override
  State<NotesPanelBody> createState() => _NotesPanelBodyState();
}

class _NotesPanelBodyState extends State<NotesPanelBody> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _errorCard = FocusNode(
    debugLabel: 'Fehler beim Speichern der Notiz',
    skipTraversal: true,
  );
  NoteState _last = NoteState.editing;

  NoteController get note => widget.note;

  bool _dirty() => note.hasUnsavedInput;
  bool _busy() => note.isBusy;

  @override
  void initState() {
    super.initState();
    widget.guard?.register(_dirty, message: SP.discardFormBody, isBusy: _busy);
    note.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.guard?.unregister(_dirty);
    note.removeListener(_onChanged);
    note.dispose();
    _text.dispose();
    _errorCard.dispose();
    super.dispose();
  }

  /// Hält Feld und Controller gleich (Abmelden leert den Entwurf) und setzt
  /// den Fokus auf die Fehlerkarte, wenn das Speichern scheitert.
  void _onChanged() {
    if (_text.text != note.form.text) _text.text = note.form.text;
    final NoteState now = note.state;
    if (now == _last) return;
    _last = now;
    if (now == NoteState.failed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _errorCard.requestFocus();
      });
    }
  }

  Future<void> _onPop(bool didPop) async {
    if (didPop || note.isBusy) return;
    final NavigatorState navigator = Navigator.of(context);
    final bool discard = await askPhysioDiscard(
      context,
      message: SP.discardFormBody,
    );
    if (!discard || !mounted || note.isBusy) return;
    note.reset();
    navigator.pop();
  }

  Widget _error() {
    final bool offline = note.error == PhysioErrorKind.offline;
    return Focus(
      focusNode: _errorCard,
      child: NoticeCard(
        kind: NoticeKind.error,
        icon: offline ? CuraIcons.wifiOff : null,
        title: offline ? SP.offlineTitle : SP.noteSaveFailed,
        message: SP.inputsKept,
        action: SecondaryButton(
          label: SP.retry,
          onPressed: () => submitNote(context, note),
        ),
      ),
    );
  }

  /// Zähler ab 1800 Zeichen, darüber „Zu lang: 12 Zeichen zu viel“.
  Widget _counter(CuraColors c, CuraTypography t) {
    final String text = note.form.text;
    if (!noteShowsCounter(text)) return const SizedBox.shrink();
    final int left = noteCharsLeft(text);
    if (left < 0) return FieldHint(text: SP.noteTooLong(-left));
    return Padding(
      padding: const EdgeInsets.only(top: CuraSpace.s2),
      child: Text(
        SP.noteCharsLeft(left),
        style: t.secondary.copyWith(color: c.text2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[note, widget.board]),
      builder: (BuildContext context, _) {
        final bool busy = note.isSaving;
        final List<PracticeNote>? notes = widget.board.notes.value;
        return PopScope<Object?>(
          canPop: !busy && !note.hasUnsavedInput,
          onPopInvokedWithResult: (bool didPop, Object? _) => _onPop(didPop),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (note.state == NoteState.failed) ...<Widget>[
                _error(),
                const SizedBox(height: CuraSpace.s3),
              ],
              CuraTextField(
                label: SP.noteNew,
                controller: _text,
                readOnly: busy,
                minHeight: CuraOverviewDim.noteFieldMinHeight,
                startLines: CuraOverviewDim.noteFieldStartLines,
                growLines: CuraOverviewDim.noteFieldMaxLines,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                onChanged: note.setText,
              ),
              _counter(c, t),
              const SizedBox(height: CuraSpace.s2),
              Text(
                SP.noteVisibleHint,
                style: t.secondary.copyWith(color: c.text2),
              ),
              if (widget.saveInBody) ...<Widget>[
                const SizedBox(height: CuraSpace.s4),
                NoteSaveButton(note: note),
              ],
              const DetailHeading(SP.previousNotes),
              if (notes == null)
                Text(
                  widget.board.notes.hasError
                      ? SP.tileFailed
                      : SP.detailLoading,
                  style: t.secondary.copyWith(color: c.text2),
                )
              else if (notes.isEmpty)
                Text(SP.noNoteYet, style: t.body.copyWith(color: c.text1))
              else
                for (int i = 0; i < notes.length; i++)
                  DetailRow(
                    last: i == notes.length - 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          notes[i].text,
                          style: t.body.copyWith(color: c.text1),
                        ),
                        Text(
                          noteMetaOf(notes[i], widget.env),
                          style: t.secondary.copyWith(color: c.text2),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: CuraSpace.s4),
            ],
          ),
        );
      },
    );
  }
}
