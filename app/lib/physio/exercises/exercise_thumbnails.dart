// Naht für das Titelbild in der Physio-Übungsliste und im Plan-Katalog
// (Brief E-V3-12, 2 und 6; Nutzerentscheid: Titelbild laden). Die Oberfläche
// kennt nur einen [ImageProvider] je Übung; woher er kommt (Cache der
// Physio-Sitzung, Abruf aus dem privaten Bucket), liefert der Aufrufer über
// [ExerciseThumbnailScope]. Ohne Lieferant, ohne Titelbild und solange es lädt,
// steht in der Kachel der Rückfall (Hantel).
//
// Geladen wird nur, was zu sehen ist: [ThumbnailSight] meldet seine Zeile über
// [ExerciseThumbnailScope.onVisible], sobald sie im Sichtbereich des
// umgebenden Scrollbereichs steht (mit kleinem Vorlauf).
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Liefert das Titelbild der Übung [exerciseId] als Provider; `null` = keins
/// oder (noch) nicht geladen.
typedef ExerciseThumbnailLookup = ImageProvider? Function(String exerciseId);

/// Meldung „Zeile der Übung [exerciseId] ist (nicht mehr) sichtbar“.
typedef ExerciseThumbnailVisible = void Function(
  String exerciseId,
  bool visible,
);

/// Vorlauf über den Rand des Sichtbereichs hinaus, in dp (etwa eine Zeile).
const double kThumbnailLead = 96;

class ExerciseThumbnailScope extends InheritedWidget {
  const ExerciseThumbnailScope({
    super.key,
    required this.lookup,
    this.onVisible,
    required super.child,
  });

  /// Liefert nur, was schon geladen ist.
  final ExerciseThumbnailLookup lookup;

  /// Fordert das Bild der sichtbaren Zeile an; ohne Lieferant `null`.
  final ExerciseThumbnailVisible? onVisible;

  /// Das Titelbild der Übung [exerciseId]; `null` ohne Lieferant oder Bild.
  static ImageProvider? imageOf(BuildContext context, String exerciseId) =>
      context
          .dependOnInheritedWidgetOfExactType<ExerciseThumbnailScope>()
          ?.lookup(exerciseId);

  @override
  bool updateShouldNotify(ExerciseThumbnailScope oldWidget) =>
      lookup != oldWidget.lookup;
}

/// Meldet, ob die Zeile der Übung [exerciseId] im Sichtbereich steht. Ohne
/// umgebenden Scrollbereich gilt sie als sichtbar; auf einer verdeckten Seite
/// (Ticker aus) nicht.
class ThumbnailSight extends StatefulWidget {
  const ThumbnailSight({
    super.key,
    required this.exerciseId,
    required this.child,
  });

  final String exerciseId;
  final Widget child;

  @override
  State<ThumbnailSight> createState() => _ThumbnailSightState();
}

class _ThumbnailSightState extends State<ThumbnailSight> {
  ScrollPosition? _position;
  ExerciseThumbnailVisible? _report;
  bool _visible = false;
  bool _checkQueued = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _report = context
        .getInheritedWidgetOfExactType<ExerciseThumbnailScope>()
        ?.onVisible;
    final ScrollPosition? next = Scrollable.maybeOf(context)?.position;
    if (!identical(next, _position)) {
      _position?.removeListener(_check);
      _position = next?..addListener(_check);
    }
    _queue();
  }

  @override
  void didUpdateWidget(ThumbnailSight old) {
    super.didUpdateWidget(old);
    if (old.exerciseId != widget.exerciseId && _visible) {
      _report?.call(old.exerciseId, false);
      _visible = false;
    }
    _queue();
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    if (_visible) _report?.call(widget.exerciseId, false);
    super.dispose();
  }

  /// Prüft nach dem Layout (Größe und Lage sind erst dann bekannt).
  void _queue() {
    if (_checkQueued) return;
    _checkQueued = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _checkQueued = false;
      if (mounted) _check();
    });
  }

  void _check() {
    if (!mounted) return;
    final bool now = _isVisible();
    if (now == _visible) return;
    _visible = now;
    _report?.call(widget.exerciseId, now);
  }

  bool _isVisible() {
    if (!TickerMode.of(context)) return false;
    final RenderObject? ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return false;
    final RenderObject? viewport = RenderAbstractViewport.maybeOf(ro);
    if (viewport is! RenderBox || !viewport.hasSize) return true;
    final Rect mine = ro.localToGlobal(Offset.zero) & ro.size;
    final Rect port = viewport.localToGlobal(Offset.zero) & viewport.size;
    return mine.overlaps(port.inflate(kThumbnailLead));
  }

  @override
  Widget build(BuildContext context) {
    // Lage und Größe können sich ohne Scrollen ändern (Neuaufbau, Fenster).
    _queue();
    return widget.child;
  }
}
