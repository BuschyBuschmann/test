// Skript für Szenarien, die einen Tipp brauchen (z. B. `ob-mic-hint`): wartet
// Frame für Frame, bis ein tippbarer Baustein mit dem gesuchten Screenreader-
// Label im Baum steht, und löst dessen Aktion aus. Danach kann es das erste
// Textfeld fokussieren (Tastatur-Szenarien: das Feld ist fokussiert und, wie in
// der echten App, in den Blick gescrollt). Nur Prüfumgebung.
import 'package:flutter/material.dart';

import '../ui/components/choice_card.dart';
import '../ui/components/cura_pressable.dart';
import '../ui/components/probe_keys.dart';
import '../ui/components/cura_dialog.dart' show CuraDialog;
import '../ui/home/home_shell.dart';
import '../ui/routes/cura_sheet_route.dart' show CuraSheetFrame;
import '../ui/session/session_screen.dart' show SessionScreen;
import '../ui/today/components/detail_timer_section.dart'
    show DetailTimerSection;

/// Höchstens so viele Frames lang wird auf den Baustein gewartet.
const int _maxFrames = 600;

/// Eintrag in [PreviewScript.taps]: scrollt den Hauptscrollbereich des
/// **sichtbaren** Tabs an dieser Stelle der Abfolge ans Ende (z. B. nach dem
/// Wechsel auf Heute, `today-cluster`).
const String kPreviewScrollEnd = 'preview:scroll-end';

/// Eintrag in [PreviewScript.taps]: scrollt den Hauptscrollbereich des
/// sichtbaren Tabs ganz nach oben (Pfad: der Ausblick `PathOutlook` über dem
/// Boss, `path-outlook`).
const String kPreviewScrollStart = 'preview:scroll-start';

/// Eintrag in [PreviewScript.taps]: scrollt den Inhalt des offenen Sheets
/// („Deine Daten“) ans Ende (`data-sheet-bottom`: der Löschen-Abschnitt ist
/// sichtbar).
const String kPreviewScrollSheetEnd = 'preview:scroll-sheet-end';

/// Eintrag in [PreviewScript.taps]: scrollt den offenen Dialog ans Ende
/// (`data-delete-dialog-bottom`: Buttons bei großer Schrift sichtbar).
const String kPreviewScrollDialogEnd = 'preview:scroll-dialog-end';

/// Präfix eines Eintrags in [PreviewScript.taps]: der Rest ist der Text, der
/// wie getippt in das erste sichtbare Textfeld kommt (ersetzt dessen Inhalt;
/// `ak-appt-sheet-invalid`, `ak-appt-discard-dialog`).
const String kPreviewTypePrefix = 'preview:type:';

/// Eintrag in [PreviewScript.taps]: fokussiert das erste sichtbare Textfeld
/// (Titel im Termin-Sheet).
const String kPreviewFocusField = 'preview:focus-field';

/// Eintrag in [PreviewScript.taps]: der Fokus geht zum nächsten Feld, wie mit
/// der Tabulatortaste (das verlassene Feld gilt dann als berührt und
/// verlassen: `ak-appt-sheet-invalid`).
const String kPreviewFocusNext = 'preview:focus-next';

/// Eintrag in [PreviewScript.taps]: nimmt den Fokus weg (kein Cursor mehr: ein
/// blinkender Cursor wäre unter „Bewegung reduzieren“ eine laufende Animation).
const String kPreviewBlur = 'preview:blur';

/// Eintrag für [PreviewScript.taps]: [text] in das erste sichtbare Textfeld.
String previewType(String text) => '$kPreviewTypePrefix$text';

/// Präfix eines Eintrags in [PreviewScript.taps]: der Rest ist eine Zahl von
/// Sekunden, um die die Uhr des Szenarios weiterläuft (`se-time-run`: die
/// Szenario-Uhr steht sonst still, damit jedes Bild deterministisch bleibt).
const String kPreviewAdvancePrefix = 'preview:advance:';

/// Eintrag für [PreviewScript.taps]: die Uhr des Szenarios um [seconds]
/// Sekunden weiter; die Session rechnet mit der neuen Zeit.
String previewAdvance(int seconds) => '$kPreviewAdvancePrefix$seconds';

class PreviewScript extends StatefulWidget {
  const PreviewScript({
    super.key,
    required this.taps,
    required this.child,
    this.focusField = false,
    this.afterTaps,
    this.onAdvance,
  });

  /// Schiebt die Uhr des Szenarios um die Sekunden eines Eintrags
  /// [previewAdvance].
  final void Function(int seconds)? onAdvance;

  /// Läuft einmal nach den Tipps (z. B. Zeitsprung der Uhr). Danach prüft das
  /// Skript den Tageswechsel wie ein Fortsetzen der App (`today-newday-snackbar`).
  final VoidCallback? afterTaps;

  /// Screenreader-Labels der Bausteine, die der Reihe nach „getippt“ werden.
  final List<String> taps;

  /// Nach den Tipps das erste sichtbare Textfeld fokussieren.
  final bool focusField;

  final Widget child;

  @override
  State<PreviewScript> createState() => _PreviewScriptState();
}

class _PreviewScriptState extends State<PreviewScript> {
  late final List<String> _pending = List<String>.of(widget.taps);
  int _frames = 0;
  late bool _focusPending = widget.focusField;
  late bool _afterPending = widget.afterTaps != null;
  int _endJumps = 0;
  int _found = 0;
  static const int _stableFrames = 6;
  static const int _endJumpFrames = 4;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    if ((_pending.isEmpty && !_focusPending && !_afterPending) ||
        _frames >= _maxFrames) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _step());
    WidgetsBinding.instance.scheduleFrame();
  }

  void _step() {
    if (!mounted) return;
    _frames++;
    if (_pending.isNotEmpty && _pending.first == kPreviewScrollStart) {
      if (_scrollPath(toEnd: false) && ++_endJumps >= _endJumpFrames) {
        _pending.removeAt(0);
        _endJumps = 0;
      }
    } else if (_pending.isNotEmpty &&
        (_pending.first == kPreviewScrollSheetEnd ||
            _pending.first == kPreviewScrollDialogEnd)) {
      if (_scrollSheetToEnd(
            dialog: _pending.first == kPreviewScrollDialogEnd,
          ) &&
          ++_endJumps >= _endJumpFrames) {
        _pending.removeAt(0);
        _endJumps = 0;
      }
    } else if (_pending.isNotEmpty && _pending.first == kPreviewFocusField) {
      final EditableText? field = _findField();
      if (field != null && ++_found >= _stableFrames) {
        _found = 0;
        _pending.removeAt(0);
        field.focusNode.requestFocus();
      } else if (field == null) {
        _found = 0;
      }
    } else if (_pending.isNotEmpty &&
        _pending.first.startsWith(kPreviewAdvancePrefix)) {
      final int seconds = int.parse(
        _pending.removeAt(0).substring(kPreviewAdvancePrefix.length),
      );
      widget.onAdvance?.call(seconds);
      _rebuildSession();
    } else if (_pending.isNotEmpty && _pending.first == kPreviewBlur) {
      _pending.removeAt(0);
      FocusManager.instance.primaryFocus?.unfocus();
    } else if (_pending.isNotEmpty && _pending.first == kPreviewFocusNext) {
      _pending.removeAt(0);
      FocusManager.instance.primaryFocus?.nextFocus();
    } else if (_pending.isNotEmpty &&
        _pending.first.startsWith(kPreviewTypePrefix)) {
      // Wie die Taps: erst, wenn das Feld einige Frames lang steht.
      final EditableTextState? field = _findFieldState();
      if (field != null) {
        if (++_found >= _stableFrames) {
          _found = 0;
          final String text = _pending
              .removeAt(0)
              .substring(kPreviewTypePrefix.length);
          field.userUpdateTextEditingValue(
            TextEditingValue(
              text: text,
              selection: TextSelection.collapsed(offset: text.length),
            ),
            SelectionChangedCause.keyboard,
          );
        }
      } else {
        _found = 0;
      }
    } else if (_pending.isNotEmpty && _pending.first == kPreviewScrollEnd) {
      // Mehrere Frames lang: Die Reserve am Listenende wächst nach der Messung
      // der Button-Gruppe, das Ende liegt dann etwas weiter unten.
      if (_scrollPathToEnd() && ++_endJumps >= _endJumpFrames) {
        _pending.removeAt(0);
        _endJumps = 0;
      }
    } else if (_pending.isNotEmpty) {
      final VoidCallback? action = _find(_pending.first);
      if (action != null) {
        // Erst tippen, wenn der Baustein einige Frames lang steht: die Mittenlage
        // des Pfads und die Messung der mitlaufenden Kopf-Karte verschieben ihn
        // in den ersten Frames noch.
        if (++_found >= _stableFrames) {
          _found = 0;
          _pending.removeAt(0);
          action();
        }
      } else {
        _found = 0;
        _scrollForward();
      }
    } else if (_afterPending) {
      _afterPending = false;
      widget.afterTaps?.call();
      _checkDayChange();
    } else if (_focusPending) {
      final EditableText? field = _findField();
      if (field != null) {
        _focusPending = false;
        field.focusNode.requestFocus();
      }
    }
    _schedule();
  }

  /// Die Session-Oberfläche rechnet mit der neuen Uhrzeit sofort (sonst erst
  /// mit dem nächsten Sekundentakt).
  void _rebuildSession() {
    void walk(Element e) {
      if (e.widget is SessionScreen || e.widget is DetailTimerSection) {
        e.markNeedsBuild();
        return;
      }
      e.visitChildren(walk);
    }

    context.visitChildElements(walk);
  }

  /// Sichtbarer (nicht ausgeblendeter) Baustein mit dem Label.
  VoidCallback? _find(String label) {
    VoidCallback? found;
    void walk(Element e) {
      if (found != null) return;
      final Widget w = e.widget;
      if (w is Offstage && w.offstage) return;
      if (w is CuraPressable && w.semanticLabel == label) {
        // Wie der Nutzer: erst in den Blick scrollen (Pfad-Kugeln außerhalb der
        // Sichtfläche), dann tippen.
        final VoidCallback? press = w.onPressed;
        found = press == null
            ? null
            : () {
                Scrollable.ensureVisible(
                  e,
                  duration: Duration.zero,
                  alignment: 0.5,
                );
                press();
              };
        return;
      }
      // Kacheln der Skalen (Gesichter, Vierfachwahl, Gründe): das Label steht
      // auf dem umgebenden Baustein der Wahlgruppe, nicht auf der Kachel.
      if (w is Semantics &&
          w.properties.inMutuallyExclusiveGroup == true &&
          w.properties.label == label &&
          w.properties.onTap != null) {
        final VoidCallback press = w.properties.onTap!;
        found = () {
          Scrollable.ensureVisible(e, duration: Duration.zero, alignment: 0.5);
          press();
        };
        return;
      }
      // Wahlkarten (Darstellung, Manny-Look) tragen ihren Titel.
      if (w is ChoiceCard && w.title == label) {
        found = w.onSelected;
        return;
      }
      // Nur sichtbare Teilbäume: der inaktive Tab im `IndexedStack` zählt nicht.
      e.debugVisitOnstageChildren(walk);
    }

    context.visitChildElements(walk);
    return found;
  }

  /// Der gesuchte Baustein steht nicht im Baum (lazy Liste, noch nicht
  /// gebaut): die sichtbare vertikale Liste ein halbes Fenster weiter
  /// scrollen, wie es der Nutzer täte.
  void _scrollForward() {
    ScrollableState? found;
    void walk(Element e) {
      if (found != null) return;
      final Widget w = e.widget;
      if (w is Offstage && w.offstage) return;
      if (e is StatefulElement && e.state is ScrollableState) {
        final ScrollableState st = e.state as ScrollableState;
        if (st.position.axis == Axis.vertical &&
            st.position.pixels < st.position.maxScrollExtent - 0.5) {
          found = st;
          return;
        }
      }
      e.debugVisitOnstageChildren(walk);
    }

    context.visitChildElements(walk);
    final ScrollableState? st = found;
    if (st == null) return;
    final ScrollPosition p = st.position;
    p.jumpTo((p.pixels + p.viewportDimension / 2).clamp(0, p.maxScrollExtent));
  }

  /// Scrollt den Inhalt des offenen Sheets ans Ende. `false`, solange es noch
  /// nicht im Baum steht oder nichts zu scrollen hat.
  bool _scrollSheetToEnd({bool dialog = false}) {
    ScrollableState? found;
    void walk(Element e) {
      if (found != null) return;
      if (dialog ? e.widget is CuraDialog : e.widget is CuraSheetFrame) {
        void inner(Element c) {
          if (found != null) return;
          if (c is StatefulElement && c.state is ScrollableState) {
            found = c.state as ScrollableState;
            return;
          }
          c.visitChildren(inner);
        }

        e.visitChildren(inner);
        return;
      }
      e.debugVisitOnstageChildren(walk);
    }

    context.visitChildElements(walk);
    final ScrollableState? st = found;
    if (st == null) return false;
    if (!st.position.hasContentDimensions) return false;
    // Ein Dialog, der ganz ins Bild passt (Skalierung 1,0), hat nichts zu
    // scrollen: der Schritt ist dann erledigt.
    if (st.position.maxScrollExtent < 1) return dialog;
    st.position.jumpTo(st.position.maxScrollExtent);
    return true;
  }

  /// Scrollt den Pfad (Bereich mit dem Marker `scroll`) ans Ende. `false`,
  /// solange er noch nicht im Baum steht.
  bool _scrollPathToEnd() => _scrollPath(toEnd: true);

  /// Scrollt den Pfad ans Ende bzw. (mit [toEnd] `false`) an den Anfang.
  bool _scrollPath({required bool toEnd}) {
    ScrollableState? found;
    void walk(Element e) {
      if (found != null) return;
      final Widget w = e.widget;
      if (w is Offstage && w.offstage) return;
      if (w.key == ProbeKeys.scroll) {
        void inner(Element c) {
          if (found != null) return;
          if (c is StatefulElement && c.state is ScrollableState) {
            found = c.state as ScrollableState;
            return;
          }
          c.visitChildren(inner);
        }

        e.visitChildren(inner);
        return;
      }
      // Nur sichtbare Teilbäume: der inaktive Tab im `IndexedStack` zählt nicht.
      e.debugVisitOnstageChildren(walk);
    }

    context.visitChildElements(walk);
    final ScrollableState? st = found;
    if (st == null) return false;
    // Erst scrollen, wenn die Fläche gelegt ist und etwas zu scrollen hat.
    if (!st.position.hasContentDimensions || st.position.maxScrollExtent < 1) {
      return false;
    }
    st.position.jumpTo(
      toEnd ? st.position.maxScrollExtent : st.position.minScrollExtent,
    );
    return true;
  }

  /// Prüft den Tageswechsel wie nach einem Fortsetzen der App: ein Tabwechsel
  /// auf den aktiven Tab ruft `checkDayChange` und die Folgen in der Shell.
  void _checkDayChange() {
    HomeShellState? shell;
    void walk(Element e) {
      if (shell != null) return;
      if (e is StatefulElement && e.state is HomeShellState) {
        shell = e.state as HomeShellState;
        return;
      }
      e.visitChildren(walk);
    }

    context.visitChildElements(walk);
    shell?.selectTab(shell!.activeTab);
  }

  /// Erstes sichtbares, bearbeitbares Textfeld.
  EditableText? _findField() {
    EditableText? found;
    void walk(Element e) {
      if (found != null) return;
      final Widget w = e.widget;
      if (w is Offstage && w.offstage) return;
      if (w is EditableText && !w.readOnly) {
        found = w;
        return;
      }
      e.debugVisitOnstageChildren(walk);
    }

    context.visitChildElements(walk);
    return found;
  }

  /// Zustand des ersten sichtbaren, bearbeitbaren Textfelds.
  EditableTextState? _findFieldState() {
    EditableTextState? found;
    void walk(Element e) {
      if (found != null) return;
      final Widget w = e.widget;
      if (w is Offstage && w.offstage) return;
      if (e is StatefulElement && e.state is EditableTextState) {
        final EditableTextState st = e.state as EditableTextState;
        if (!st.widget.readOnly) {
          found = st;
          return;
        }
      }
      e.debugVisitOnstageChildren(walk);
    }

    context.visitChildElements(walk);
    return found;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
