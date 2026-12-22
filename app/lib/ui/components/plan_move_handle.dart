// `PlanMoveHandle` (Ergänzung 6, 9.2): der Ziehgriff einer Position im
// Plan-Editor, 48 × 48 dp. Er dient dem Ziehen (Touch und Maus, über den
// `ReorderableDragStartListener` der Zeile) **und** der Tastatur: Fokus auf
// den Griff, Leertaste greift, Pfeil hoch/runter verschiebt, Leertaste setzt
// ab, Escape bricht ab. Ein gegriffener Griff steht nie nur in Farbe (Fläche
// `ink` mit Symbol in `onInk`, dazu „gegriffen“ im Zustand für den
// Screenreader). Kein Wackeln, keine Bewegung.
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import 'focus_ring.dart';

class PlanMoveHandle extends StatefulWidget {
  const PlanMoveHandle({
    super.key,
    required this.label,
    required this.hint,
    required this.grabbedLabel,
    required this.focusNode,
    required this.grabbed,
    required this.onToggleGrab,
    required this.onMoveBy,
    required this.onCancel,
    required this.onBlur,
    this.customActions,
  });

  /// „Kniebeuge verschieben, Position 2 von 5“.
  final String label;

  /// Tastenhinweis für den Screenreader.
  final String hint;

  /// Zustandswort („gegriffen“) für den Screenreader.
  final String grabbedLabel;
  final FocusNode focusNode;
  final bool grabbed;

  /// Leertaste (und Aktivieren per Screenreader): greifen bzw. absetzen.
  final VoidCallback onToggleGrab;

  /// Pfeil hoch (-1) und runter (+1) bei gegriffenem Griff.
  final ValueChanged<int> onMoveBy;

  /// Escape bei gegriffenem Griff.
  final VoidCallback onCancel;

  /// Der Fokus verlässt den Griff (ein gegriffener Griff wird abgesetzt).
  final VoidCallback onBlur;

  /// Aktionen „Nach oben“/„Nach unten“ für den Screenreader.
  final Map<CustomSemanticsAction, VoidCallback>? customActions;

  @override
  State<PlanMoveHandle> createState() => _PlanMoveHandleState();
}

class _PlanMoveHandleState extends State<PlanMoveHandle> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(PlanMoveHandle old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      old.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    final bool has = widget.focusNode.hasFocus;
    if (has == _focused) return;
    if (mounted) setState(() => _focused = has);
    if (!has && widget.grabbed) widget.onBlur();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent) widget.onToggleGrab();
      return KeyEventResult.handled;
    }
    if (!widget.grabbed) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.arrowUp) {
      widget.onMoveBy(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      widget.onMoveBy(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      widget.onCancel();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final bool ring =
        _focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Semantics(
      container: true,
      button: true,
      focusable: true,
      focused: _focused,
      label: widget.label,
      hint: widget.hint,
      value: widget.grabbed ? widget.grabbedLabel : null,
      onTap: widget.onToggleGrab,
      customSemanticsActions: widget.customActions,
      excludeSemantics: true,
      child: Focus(
        focusNode: widget.focusNode,
        onKeyEvent: _onKey,
        child: MouseRegion(
          cursor: widget.grabbed
              ? SystemMouseCursors.grabbing
              : SystemMouseCursors.grab,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Mit Zeiger nur fokussieren (Ziehen übernimmt die Zeile); greifen
            // per Tastatur und Screenreader.
            onTap: widget.focusNode.requestFocus,
            child: FocusRing(
              focused: ring,
              radius: CuraRadius.control,
              child: SizedBox.square(
                dimension: CuraPhysioDim.planGrip,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.grabbed ? c.ink : null,
                    borderRadius: BorderRadius.circular(CuraRadius.control),
                  ),
                  child: Center(
                    child: CuraIcon(
                      CuraIcons.grip,
                      color: widget.grabbed ? c.onInk : c.text2,
                      size: CuraDim.rowIcon,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
