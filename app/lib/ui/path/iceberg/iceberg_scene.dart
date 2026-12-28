// `IcebergScene` (Design-Brief v3 4, 7.6; E-V3-1, E-V3-3, E-V3-4): der Eisberg
// einer Phase. Ebenen von hinten nach vorn: Meer (Code), `IcebergArt` (Bild
// mit Tönung der Tageszeit oder Code-Rückfall; gerade Phasen mit
// `Transform.flip` gespiegelt), `RouteLayer` (Route, `RouteNode`, Gipfelfahne
// `CampFlag`), `MapLabel` mit Leitlinie, Manny (nur im Reiter der aktuellen
// Phase). Der Himmel liegt dahinter in der Ansicht (`SkyLayer`).
//
// - Geometrie aus `lib/logic/iceberg_layout.dart` (Stationen, Spiegelung,
//   Label, Manny, Scroll-Ziel).
// - Tipp: Die Hit-Areas der Knoten (48 dp) dürfen sich überlappen; ein Tipp
//   gilt dem nächstgelegenen Mittelpunkt (E-V3-3). Tastatur und Screenreader
//   erreichen jeden Knoten einzeln in Wochenreihenfolge, danach die Fahne.
// - Das Bild wird **einmal** dekodiert ([IcebergImageSource]) und von allen
//   Seiten geteilt; Hoher Kontrast zeigt immer den Code-Eisberg (3.6), ebenso
//   ein fehlendes oder fehlerhaftes Bild (8), ohne Meldung.
// - Ab 130 % Schrift ersetzt eine Liste der Meilensteine unter der Szene die
//   Labels (Brief 9).
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Theme, ThemeData, ThemeExtension;
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, ScrollDirection;
import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/iceberg_layout.dart';
import '../../../logic/path_view_model.dart';
import '../../../logic/world_time.dart' show WorldPhase;
import '../../../state/app_scope.dart';
import '../../../state/sky_scope.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../../theme/iceberg_painter.dart';
import '../../../theme/iceberg_route.dart';
import '../../../theme/sky_tokens.dart';
import '../../components/cura_pressable.dart';
import '../../components/manny.dart';
import '../path_host.dart';

// ---------------------------------------------------------------------------
// Bild: einmal dekodiert, geteilt
// ---------------------------------------------------------------------------

/// Zustand des Eisberg-Bildes.
enum IcebergImageState { loading, ready, failed }

/// Das Eisberg-Bild (`assets/eisberg/eisberg_szene.webp`, E-V3-1) für alle
/// Seiten: **ein** `ImageProvider`, einmal aufgelöst; die Seiten zeichnen
/// dasselbe `ui.Image` (Plan 6.3 „Mehrere Eisberge“, Brief 10.3).
class IcebergImageSource extends ChangeNotifier {
  IcebergImageSource(this.provider) {
    _live.add(this);
  }

  static final Set<IcebergImageSource> _live = <IcebergImageSource>{};

  /// Für Tests und Goldens: wartet, bis alle lebenden Quellen geladen oder
  /// fehlgeschlagen sind (in `tester.runAsync` aufrufen).
  /// Für Tests: Zahl der lebenden Quellen (eine je Ansicht, Bild geteilt).
  @visibleForTesting
  static int get debugLiveCount => _live.length;

  @visibleForTesting
  static Future<void> debugAllSettled() => Future.wait<void>(<Future<void>>[
    for (final IcebergImageSource s in _live) s.settled,
  ]);

  /// Pfad des einzigen Eisberg-Assets.
  static const String asset = 'assets/eisberg/eisberg_szene.webp';

  /// Für Tests und Vorschau: ersetzt das Asset (z. B. ein fehlendes Bild).
  static ImageProvider? debugProviderOverride;

  /// Provider für die Breite [cacheWidth] in Pixeln.
  static ImageProvider providerFor(int cacheWidth) =>
      debugProviderOverride ??
      ResizeImage(const AssetImage(asset), width: cacheWidth);

  final ImageProvider provider;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? _info;
  IcebergImageState _state = IcebergImageState.loading;
  final Completer<void> _settled = Completer<void>();

  IcebergImageState get state => _state;
  ui.Image? get image => _info?.image;

  /// Erfüllt, sobald das Bild geladen oder fehlgeschlagen ist (Tests).
  Future<void> get settled => _settled.future;

  /// Löst das Bild einmal auf (weitere Aufrufe ändern nichts).
  void resolve(ImageConfiguration config) {
    if (_stream != null) return;
    final ImageStream stream = provider.resolve(config);
    final ImageStreamListener l = ImageStreamListener(
      (ImageInfo info, bool _) {
        _info?.dispose();
        _info = info;
        _state = IcebergImageState.ready;
        if (!_settled.isCompleted) _settled.complete();
        notifyListeners();
      },
      onError: (Object _, StackTrace? _) {
        _state = IcebergImageState.failed;
        if (!_settled.isCompleted) _settled.complete();
        notifyListeners();
      },
    );
    _stream = stream;
    _listener = l;
    stream.addListener(l);
  }

  @override
  void dispose() {
    _live.remove(this);
    final ImageStreamListener? l = _listener;
    if (l != null) _stream?.removeListener(l);
    _info?.dispose();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Gemeinsame Bausteine über dem Himmel
// ---------------------------------------------------------------------------

/// Farben „hell“ für Plaketten über dem Himmel (Brief 3.7: immer weiße
/// Plakette mit Text `text1` hell, unabhängig vom Thema); im Hohen Kontrast
/// die helle HC-Variante.
Widget plaqueTheme(BuildContext context, Widget child) {
  final ThemeData theme = Theme.of(context);
  final CuraColors c = CuraColors.of(context);
  final CuraColors light = CuraColors.variant(
    Brightness.light,
    highContrast: c.highContrast,
  );
  return Theme(
    data: theme.copyWith(
      extensions: theme.extensions.values
          .where((Object e) => e is! CuraColors)
          .followedBy(<ThemeExtension<dynamic>>[light]),
    ),
    child: child,
  );
}

/// Weiße Plakette (Label, Ausblick) mit Schatten im hellen Thema und Rand im
/// Hohen Kontrast.
BoxDecoration plaqueDecoration(
  CuraColors c, {
  double radius = CuraRadius.control,
}) => BoxDecoration(
  color: IcebergColors.plaque,
  borderRadius: BorderRadius.circular(radius),
  border: c.highContrast
      ? Border.all(color: IcebergColors.hcEdge, width: CuraDim.hcEdge)
      : null,
  boxShadow: c.highContrast ? null : CuraShadow.floatingSmall(dark: c.isDark),
);

/// `MapLabel` (Brief 4): Plakette weiß, Titel 15/20, Zeile 13/16. Mit
/// [skipped] (E-V3-7, 3.3) steht ↷ 16 dp in `text1` vor dem Titel; die
/// Plakette ist dann höchstens `CuraDim.mapLabelMaxWidth` breit (mindestens so
/// breit, dass der Titel in zwei Zeilen passt) und der Titel bricht um.
class MapLabel extends StatelessWidget {
  const MapLabel({
    super.key,
    required this.title,
    this.line,
    this.skipped = false,
  });

  final String title;
  final String? line;
  final bool skipped;

  /// Breite und Innenabstand um den Text eines Labels mit ↷.
  static const double _skippedChrome =
      CuraDim.mapLabelPadH +
      CuraDim.mapLabelPadH +
      CuraDim.mapLabelIcon +
      CuraDim.mapLabelIconGap +
      CuraSize.measureSlack;

  /// Größe eines Labels mit ↷ bei [scaler] (für die Platzierung) und Höhe
  /// desselben Labels in einer Zeile (`oneLine`; daran bleibt die Oberkante,
  /// E-V3-7: das umgebrochene Label wächst nach unten).
  static ({Size size, double oneLine}) measureSkipped(
    BuildContext context,
    String title,
    String? line,
    TextScaler scaler,
  ) {
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle base = DefaultTextStyle.of(context).style;
    final TextStyle titleStyle = base.merge(t.mapLabelTitle);
    TextPainter painter(String text, TextStyle style, [double? maxWidth]) =>
        TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout(maxWidth: maxWidth ?? double.infinity);
    double widthOf(String text) {
      final TextPainter tp = painter(text, titleStyle);
      final double w = tp.width;
      tp.dispose();
      return w;
    }

    final TextPainter single = painter(title, titleStyle);
    final double natural = single.width;
    final double oneLineTitle = single.height;
    single.dispose();
    // Schmalste Breite, in der der Titel in zwei Zeilen passt (Umbruch an
    // einem Leerzeichen).
    double twoLines = natural;
    final List<String> words = title.split(' ');
    for (int i = 1; i < words.length; i++) {
      final double w = math.max(
        widthOf(words.sublist(0, i).join(' ')),
        widthOf(words.sublist(i).join(' ')),
      );
      if (w < twoLines) twoLines = w;
    }
    final double cap = CuraDim.mapLabelMaxWidth - _skippedChrome;
    final double textWidth = natural <= cap ? natural : math.max(cap, twoLines);
    final double maxText = textWidth + CuraSize.measureSlack;
    final TextPainter wrapped = painter(title, titleStyle, maxText);
    double h = wrapped.height;
    double oneLine = oneLineTitle;
    wrapped.dispose();
    double lineWidth = 0;
    final String? l = line;
    if (l != null) {
      final TextPainter tp = painter(l, base.merge(t.mapLabelLine), maxText);
      h += tp.height;
      oneLine += tp.height;
      lineWidth = tp.width;
      tp.dispose();
    }
    final double w = math.max(textWidth, lineWidth);
    const double padV = CuraDim.mapLabelPadV + CuraDim.mapLabelPadV;
    return (size: Size(w + _skippedChrome, h + padV), oneLine: oneLine + padV);
  }

  /// Größe bei [scaler] (für die Platzierung vor dem Bauen).
  static Size measure(
    BuildContext context,
    String title,
    String? line,
    TextScaler scaler,
  ) {
    final CuraTypography t = CuraTypography.of(context);
    double w = 0;
    double h = 0;
    for (final (String, TextStyle) s in <(String, TextStyle)>[
      (title, t.mapLabelTitle),
      if (line != null) (line, t.mapLabelLine),
    ]) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: s.$1,
          style: DefaultTextStyle.of(context).style.merge(s.$2),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      w = w > tp.width ? w : tp.width;
      h += tp.height;
      tp.dispose();
    }
    return Size(
      w + CuraDim.mapLabelPadH + CuraDim.mapLabelPadH + CuraSize.measureSlack,
      h + CuraDim.mapLabelPadV + CuraDim.mapLabelPadV,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (skipped) return _buildSkipped(context);
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return DecoratedBox(
      decoration: plaqueDecoration(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraDim.mapLabelPadH,
          vertical: CuraDim.mapLabelPadV,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: t.mapLabelTitle.copyWith(color: IcebergColors.plaqueText),
            ),
            if (line != null)
              Text(
                line!,
                style: t.mapLabelLine.copyWith(
                  color: IcebergColors.plaqueText2,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Label mit ↷ vor dem Titel; das Symbol steht mittig zur ersten Zeile.
extension on MapLabel {
  Widget _buildSkipped(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle titleStyle = t.mapLabelTitle;
    final double firstLine =
        MediaQuery.textScalerOf(context).scale(titleStyle.fontSize!) *
        titleStyle.height!;
    return DecoratedBox(
      decoration: plaqueDecoration(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraDim.mapLabelPadH,
          vertical: CuraDim.mapLabelPadV,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              height: firstLine,
              child: Center(
                child: CuraIcon(
                  CuraIcons.skip,
                  size: CuraDim.mapLabelIcon,
                  scaleWithText: false,
                  color: IcebergColors.plaqueText,
                ),
              ),
            ),
            const SizedBox(width: CuraDim.mapLabelIconGap),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: titleStyle.copyWith(color: IcebergColors.plaqueText),
                  ),
                  if (line != null)
                    Text(
                      line!,
                      style: t.mapLabelLine.copyWith(
                        color: IcebergColors.plaqueText2,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeaderPainter extends CustomPainter {
  const _LeaderPainter(this.from, this.to, this.color);

  final Offset from;
  final Offset to;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      from,
      to,
      Paint()
        ..strokeWidth = CuraSize.hairline
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_LeaderPainter old) =>
      old.from != from || old.to != to || old.color != color;
}

/// Tönung der Tageszeit über der Illustration (3.7, E-V3-1): Morgen und Abend
/// eine Farbe über dem Bild, Nacht abdunkeln um 28 %; im Hohen Kontrast keine.
Widget tinted(WorldPhase phase, bool highContrast, Widget child) {
  if (highContrast) return child;
  final SkyPhaseTokens s = SkyTokens.of(phase);
  if (s.darken) {
    return ColorFiltered(
      colorFilter: const ColorFilter.mode(
        SkyTokens.nightModulate,
        BlendMode.modulate,
      ),
      child: child,
    );
  }
  final Color? tint = s.tint;
  if (tint == null) return child;
  return ColorFiltered(
    colorFilter: ColorFilter.mode(
      tint.withValues(alpha: s.tintAlpha),
      BlendMode.srcATop,
    ),
    child: child,
  );
}

/// Zusätzlicher Scrollweg unter der Szene, solange ein Hinweis oder eine
/// Manny-Blase steht: Der Inhalt lässt sich dann unter dem schwebenden
/// Element wegscrollen (Scrollen schließt beide; wie `extraBottom` im
/// Spielplan). Sonst scrollt die Szene nur, wenn sie höher ist als der Platz.
double sceneExtra(BuildContext context, PathHost host) {
  final bool bubble =
      context
          .getInheritedWidgetOfExactType<AppScope>()
          ?.notifier
          ?.transient
          .visibleBubble !=
      null;
  final double b = bubble ? CuraDim.hintReserve : 0;
  return host.extraBottom > b ? host.extraBottom : b;
}

/// Größe Mannys im Eisberg (54 dp breit) und auf der Scholle (76 dp).
MannyBox mannyBoxFor(double width) {
  final double h = width * CuraSize.mannyBodyHeight / CuraSize.mannyBodyWidth;
  final Size size = MannyIllustration.sizeFor(MannyCrop.full, h);
  final EdgeInsets insets = MannyIllustration.tapInsets(size);
  return MannyBox(
    width: size.width,
    height: size.height,
    feetFromTop: MannyIllustration.feetFromTop(h),
    insetX: insets.left,
    insetTop: insets.top,
  );
}

/// Ohne Bildquelle (Hoher Kontrast): nichts zu hören.
final Listenable _noImage = ValueNotifier<int>(0);

// ---------------------------------------------------------------------------
// Szene einer Phase
// ---------------------------------------------------------------------------

/// Darstellung eines Knotens nach Reiterzustand (E-V3-4, E-V3-7, 3.2): im
/// Reiter `done` alles erledigt, im Reiter `skipped` jede nicht erledigte
/// Woche ausgelassen (nie offen), im Reiter `locked` alles offen, im aktuellen
/// Reiter Wochen vor der heutigen mit ausgelassenem Ziel-Training ausgelassen.
NodeLook nodeLookOf(PathTabState tab, WeekView w) => switch (tab) {
  PathTabState.done => NodeLook.done,
  PathTabState.skipped =>
    w.nodeState == UnitState.done ? NodeLook.done : NodeLook.skipped,
  PathTabState.locked => NodeLook.open,
  PathTabState.current => switch (w.nodeState) {
    UnitState.done => NodeLook.done,
    UnitState.today => NodeLook.current,
    UnitState.skipped => NodeLook.skipped,
    UnitState.open => NodeLook.open,
  },
};

/// Aussehen der Fahne: folgt dem Zustand des Phasen-Abschlusses (E-V3-7, 3.3).
FlagLook flagLookOf(PathTabState tab, PhaseView p) => switch (tab) {
  PathTabState.done => FlagLook.done,
  PathTabState.skipped =>
    p.end.state == UnitState.done ? FlagLook.done : FlagLook.skipped,
  PathTabState.locked => FlagLook.open,
  PathTabState.current => switch (p.end.state) {
    UnitState.done => FlagLook.done,
    UnitState.today => FlagLook.today,
    UnitState.skipped => FlagLook.skipped,
    UnitState.open => FlagLook.open,
  },
};

/// Screenreader-Label eines Knotens (Brief 9, 7.1a, E-V3-7).
String nodeSemantics(NodeLook look, WeekView w) => switch (look) {
  NodeLook.done => S.nodeLabel(w.week, S.statusDone),
  NodeLook.current => S.nodeWeekProgress(w.week, w.doneCount, kWeekGoalTotal),
  NodeLook.open => S.nodeLabel(w.week, S.statusLocked),
  NodeLook.skipped => S.nodeLabel(w.week, S.statusSkipped),
};

/// Titel der Phase nach ihrem Ergebnis, wenn der Abschluss erledigt oder
/// ausgelassen ist: „Phase N geschafft“, „… teilweise erledigt“, „… ausgelassen“.
String _phaseResultTitle(PhaseView p) => switch (p.outcome) {
  PhaseOutcome.done => S.phaseDone(p.number),
  PhaseOutcome.partial => S.phasePartial(p.number),
  PhaseOutcome.skipped => S.phaseSkipped(p.number),
  // Abschluss erledigt, Ergebnis noch offen: kann nicht vorkommen; sicher
  // formuliert.
  PhaseOutcome.open => S.phaseDone(p.number),
};

/// Label der Gipfelfahne: Titel und Zeile (E-V3-4, E-V3-7). Ein ausgelassener
/// Abschluss nennt das Ergebnis der Phase, nie „geschafft“.
(String, String?) summitLabelText(FlagLook look, PhaseView p) => switch (look) {
  FlagLook.done => (_phaseResultTitle(p), null),
  FlagLook.skipped => (
    p.outcome == PhaseOutcome.partial
        ? S.phasePartial(p.number)
        : S.phaseSkipped(p.number),
    null,
  ),
  FlagLook.today => (S.unitPhaseEnd, S.todayWord),
  FlagLook.open => (S.unitPhaseEnd, S.phaseEndAfterWeek(p.endAfterWeek)),
};

/// Das Label nennt eine ausgelassene oder teilweise erledigte Phase und
/// trägt deshalb ↷ (E-V3-7, 3.3); auch bei erledigtem Abschluss einer nur
/// teilweise erledigten Phase.
bool summitLabelSkipped(FlagLook look, PhaseView p) =>
    (look == FlagLook.done || look == FlagLook.skipped) &&
    (p.outcome == PhaseOutcome.partial || p.outcome == PhaseOutcome.skipped);

/// Screenreader-Label der Fahne.
String flagSemantics(FlagLook look, PhaseView p) => switch (look) {
  FlagLook.done => _phaseResultTitle(p),
  FlagLook.skipped =>
    p.outcome == PhaseOutcome.partial
        ? S.phasePartial(p.number)
        : S.phaseSkipped(p.number),
  FlagLook.today => S.labelWithValue(S.unitPhaseEnd, S.todayWord),
  FlagLook.open => S.hintPhaseEndComesInWeek(p.endAfterWeek),
};

class IcebergScene extends StatefulWidget {
  const IcebergScene({
    super.key,
    required this.phase,
    required this.tabState,
    required this.image,
    required this.host,
    required this.topInset,
    required this.bottomReserve,
    required this.showManny,
    required this.keyManny,
    this.scrollKey,
    this.embeddedHeight,
  });

  /// Große Schrift (ab 150 %): Die Szene steht ohne eigenen Scrollbereich im
  /// Scrollinhalt der Ansicht; ihre Mindesthöhe ist dieser Wert.
  final double? embeddedHeight;

  final PhaseView phase;
  final PathTabState tabState;
  final IcebergImageSource? image;
  final PathHost host;

  /// Oberkante der Szene in der Ansicht (Kopf plus Reiter).
  final double topInset;

  /// Platz unten für Karte und Leiste.
  final double bottomReserve;

  /// Manny steht in diesem Reiter (aktuelle Phase).
  final bool showManny;

  /// Der Schlüssel `host.mannyKey` hängt an diesem Manny.
  final bool keyManny;

  /// Marker des Hauptscrollbereichs (nur auf der gewählten Seite).
  final Key? scrollKey;

  /// Gerade Phasen gespiegelt (E-V3-4).
  bool get mirrored => phase.number.isEven;

  @override
  State<IcebergScene> createState() => _IcebergSceneState();
}

class _IcebergSceneState extends State<IcebergScene> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _contentKey = GlobalKey();
  Object? _anchor;
  Offset? _down;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Rect _global(IceRect r) {
    final RenderObject? ro = _contentKey.currentContext?.findRenderObject();
    if (ro is! RenderBox || !ro.attached) return Rect.zero;
    return ro.localToGlobal(Offset(r.left, r.top)) & Size(r.width, r.height);
  }

  void _activate(IcebergSceneLayout l, int index) {
    // Tipp mit Finger: nächstgelegener Mittelpunkt (E-V3-3); Tastatur und
    // Screenreader: genau dieses Ziel.
    final Offset? down = _down;
    _down = null;
    final int target = down == null
        ? index
        : l.targetAt(IcePoint(down.dx, down.dy)) ?? index;
    final PhaseView p = widget.phase;
    final PathHost h = widget.host;
    if (target >= p.weeks.length) {
      if (p.end.state == UnitState.today) {
        h.onOpenToday();
      } else {
        h.onHint(p.end.id, _global(l.flag.hit));
      }
      return;
    }
    final WeekView w = p.weeks[target];
    if (widget.tabState == PathTabState.current && w.hasToday) {
      h.onOpenToday();
      return;
    }
    // Ein ausgelassener Knoten nennt die Woche (Ziel-Training), nicht den
    // ersten Tag der Woche.
    final String id =
        nodeLookOf(widget.tabState, w) == NodeLook.skipped || w.days.isEmpty
        ? w.goal.id
        : w.days.first.id;
    h.onHint(id, _global(l.nodeHits[target]));
  }

  Widget _target({
    required IcebergSceneLayout l,
    required int index,
    required IceRect rect,
    required String label,
  }) {
    return Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: Semantics(
        container: true,
        sortKey: OrdinalSortKey(index.toDouble()),
        child: CuraPressable(
          onPressed: () => _activate(l, index),
          semanticLabel: label,
          ringRadius: CuraRadius.pill,
          builder: (BuildContext context, bool pressed) =>
              const SizedBox.expand(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final WorldPhase sky = SkyScope.of(context);
    final PhaseView p = widget.phase;
    final PathHost host = widget.host;
    final bool hc = c.highContrast;
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final bool list =
        scaler.scale(CuraSize.textScaleUnit) > CuraDim.mapLabelMaxScale + 1e-6;
    final List<NodeLook> looks = <NodeLook>[
      for (final WeekView w in p.weeks) nodeLookOf(widget.tabState, w),
    ];
    final FlagLook flag = flagLookOf(widget.tabState, p);
    final int current = looks.indexOf(NodeLook.current);
    final (String title, String? line) = summitLabelText(flag, p);
    final bool skippedLabel = summitLabelSkipped(flag, p);
    final ({Size size, double oneLine})? skippedSize = skippedLabel && !list
        ? MapLabel.measureSkipped(context, title, line, scaler)
        : null;
    final Size labelSize =
        skippedSize?.size ?? MapLabel.measure(context, title, line, scaler);
    final double listHeight = list
        ? _MilestoneList.measure(
            context,
            line == null ? title : S.labelWithMeta(title, line),
            MediaQuery.sizeOf(context).width,
            scaler,
          )
        : 0;
    final MannyBox mannyBox = mannyBoxFor(CuraDim.icebergMannyWidth);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double width = box.maxWidth;
        final IcebergSceneLayout l = layoutIcebergScene(
          IcebergSceneSpec(
            width: width,
            topInset: widget.topInset,
            pageHeight: widget.embeddedHeight ?? box.maxHeight,
            bottomReserve: widget.bottomReserve,
            weeks: p.weekCount,
            mirrored: widget.mirrored,
            currentNode: current < 0 ? null : current,
            summitCurrent: flag == FlagLook.today,
            labelWidth: list ? null : labelSize.width,
            labelHeight: list ? null : labelSize.height,
            labelAnchorHeight: skippedSize?.oneLine,
            manny: widget.showManny ? mannyBox : null,
            listHeight: listHeight,
          ),
        );
        final double content = l.contentHeight + sceneExtra(context, host);
        final Object anchor = (
          p.number,
          width,
          widget.embeddedHeight ?? box.maxHeight,
          widget.bottomReserve,
          widget.topInset,
          current,
          flag,
          sceneExtra(context, host) > 0,
        );
        if (anchor != _anchor) {
          _anchor = anchor;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_scroll.hasClients) return;
            final ScrollPosition pos = _scroll.position;
            // Steht beim Öffnen eine Manny-Blase, bleibt die Szene oben: Die
            // Blase steht über Manny und soll die Reiter nicht verdecken.
            final double target = sceneExtra(context, host) > 0
                ? 0
                : l.scrollOffset;
            pos.jumpTo(target.clamp(pos.minScrollExtent, pos.maxScrollExtent));
          });
        }

        final IcebergImageSource? src = widget.image;
        final Widget art = ListenableBuilder(
          listenable: src ?? _noImage,
          builder: (BuildContext context, _) {
            final ui.Image? img = src?.image;
            final bool code =
                hc || src == null || src.state == IcebergImageState.failed;
            final Widget inner;
            if (!code && img != null) {
              final IceRect r = l.image;
              inner = Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Positioned(
                    left: r.left,
                    top: r.top,
                    width: r.width,
                    height: r.height,
                    child: RawImage(
                      key: const ValueKey<String>('iceberg-image'),
                      image: img,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ],
              );
            } else if (code) {
              inner = CustomPaint(
                key: const ValueKey<String>('iceberg-code'),
                painter: CodeIcebergPainter(
                  waterline: l.waterline,
                  highContrast: hc,
                ),
              );
            } else {
              inner = const SizedBox.shrink();
            }
            return Transform.flip(
              key: const ValueKey<String>('iceberg-flip'),
              flipX: widget.mirrored,
              child: tinted(sky, hc, inner),
            );
          },
        );

        final LabelPlacement? label = l.label;
        final MannyPlacement? manny = widget.showManny ? l.manny : null;
        final Widget scene = SizedBox(
          key: _contentKey,
          width: width,
          height: content,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (PointerDownEvent e) => _down = e.localPosition,
            // Der Zeigerpunkt gilt nur für den Tipp dieses Zeigers: Nach dem
            // Loslassen (der Tipp feuert erst nach diesem Ereignis) und beim
            // Abbruch ist er weg, damit eine spätere Aktivierung per Tastatur
            // oder Screenreader nicht über einen alten Punkt umgeleitet wird.
            onPointerUp: (PointerUpEvent _) =>
                scheduleMicrotask(() => _down = null),
            onPointerCancel: (PointerCancelEvent _) => _down = null,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: <Widget>[
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: SeaPainter(
                          top: l.waterline - IcebergRoute.seaAboveWaterline,
                          phase: sky,
                          highContrast: hc,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ExcludeSemantics(child: RepaintBoundary(child: art)),
                ),
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        key: const ValueKey<String>('iceberg-route'),
                        painter: RoutePainter(
                          nodes: <Offset>[
                            for (final IcePoint n in l.nodes) Offset(n.x, n.y),
                          ],
                          looks: looks,
                          numbers: <String>[
                            for (final WeekView w in p.weeks)
                              S.countLabel(w.week),
                          ],
                          summit: Offset(l.flag.foot.x, l.flag.foot.y),
                          flag: flag,
                          onImage:
                              !hc &&
                              src != null &&
                              src.state != IcebergImageState.failed,
                          highContrast: hc,
                          mastColor: IcebergColors.mastOn(sky),
                          numberStyle: t.meta.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (label != null)
                  // Ganz sichtbar oder gar nicht: Der Scrollbereich schneidet
                  // unter dem festen Kopf ab. Liegt das Label (teilweise) über
                  // seinem oberen Rand (auf die aktuelle Woche gescrollt,
                  // 320 × 568), bliebe nur ein weißer Reststreifen unter den
                  // Reitern; dann entfallen Label und Leitlinie.
                  Positioned.fill(
                    child: ListenableBuilder(
                      // Eingebettet (320 × 568, ab 150 %) hat die Szene keinen
                      // eigenen Scroller: Neu bewertet wird beim Scrollen des
                      // äußeren Bereichs.
                      listenable: _coverSignal(context),
                      builder: (BuildContext context, _) {
                        final bool covered = _labelCovered(context, l, label);
                        if (covered) return const SizedBox.shrink();
                        return Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            Positioned.fill(
                              child: ExcludeSemantics(
                                child: CustomPaint(
                                  painter: _LeaderPainter(
                                    Offset(
                                      label.leaderFrom.x,
                                      label.leaderFrom.y,
                                    ),
                                    Offset(label.leaderTo.x, label.leaderTo.y),
                                    IcebergColors.leaderOn(sky),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: label.rect.left,
                              top: label.rect.top,
                              width: label.rect.width,
                              child: ExcludeSemantics(
                                child: MediaQuery(
                                  data: MediaQuery.of(context).copyWith(
                                    textScaler: scaler.clamp(
                                      maxScaleFactor: CuraDim.mapLabelMaxScale,
                                    ),
                                  ),
                                  child: MapLabel(
                                    key: const ValueKey<String>(
                                      'iceberg-label',
                                    ),
                                    title: title,
                                    line: line,
                                    skipped: skippedLabel,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                for (int i = 0; i < l.nodes.length; i++)
                  _target(
                    l: l,
                    index: i,
                    rect: l.nodeHits[i],
                    label: nodeSemantics(looks[i], p.weeks[i]),
                  ),
                _target(
                  l: l,
                  index: l.nodes.length,
                  rect: l.flag.hit,
                  label: flagSemantics(flag, p),
                ),
                if (manny != null)
                  Positioned(
                    left: manny.hit.left,
                    top: manny.hit.top,
                    child: Semantics(
                      container: true,
                      sortKey: OrdinalSortKey(l.nodes.length + 1.0),
                      child: _maybeKeyed(
                        MannyIllustration(
                          key: const ValueKey<String>('path-manny'),
                          height: mannyBox.height,
                          pose: host.mannyPose,
                          onTap: host.onMannyTap,
                        ),
                      ),
                    ),
                  ),
                if (list)
                  Positioned(
                    left: CuraSpace.pageMargin,
                    right: CuraSpace.pageMargin,
                    top: l.listTop,
                    child: _MilestoneList(
                      title: title,
                      line: line,
                      done: flag == FlagLook.done,
                      skipped: skippedLabel,
                    ),
                  ),
              ],
            ),
          ),
        );
        if (widget.embeddedHeight != null) return scene;
        return NotificationListener<ScrollNotification>(
          onNotification: (ScrollNotification n) {
            if (n is UserScrollNotification &&
                n.direction != ScrollDirection.idle) {
              host.onUserScroll();
            }
            return false;
          },
          child: KeyedSubtree(
            key: widget.scrollKey ?? const ValueKey<String>('iceberg-page'),
            child: SingleChildScrollView(controller: _scroll, child: scene),
          ),
        );
      },
    );
  }

  /// Quelle der Neubewertung von [_labelCovered]: der eigene Scroller, im
  /// eingebetteten Modus die Position des umgebenden Scrollbereichs.
  Listenable _coverSignal(BuildContext context) {
    if (widget.embeddedHeight == null) return _scroll;
    return Scrollable.maybeOf(context)?.position ?? _scroll;
  }

  /// Das Label liegt ganz oder teilweise über dem oberen Rand des
  /// umgebenden Scrollbereichs (eigener Scroller oder der gemeinsame der
  /// großen Schrift).
  bool _labelCovered(
    BuildContext context,
    IcebergSceneLayout l,
    LabelPlacement label,
  ) {
    final ScrollableState? sc = Scrollable.maybeOf(context);
    final RenderObject? scene = _contentKey.currentContext?.findRenderObject();
    final RenderAbstractViewport? vp = scene == null
        ? null
        : RenderAbstractViewport.maybeOf(scene);
    if (sc == null || !sc.position.hasPixels) return false;
    if (scene == null || vp == null) {
      // Erster Bau: Geometrie noch unbekannt, nach dem Layout neu bewerten.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return false;
    }
    double sceneTop;
    try {
      sceneTop = vp.getOffsetToReveal(scene, 0).offset;
    } catch (_) {
      // Noch nicht gelayoutet (Geometrie veraltet): nach dem Layout neu bewerten.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return false;
    }
    return sceneTop + label.rect.top < sc.position.pixels - 0.5;
  }

  Widget _maybeKeyed(Widget manny) => widget.keyManny
      ? KeyedSubtree(key: widget.host.mannyKey, child: manny)
      : manny;
}

/// Liste der Meilensteine unter der Szene (ab 130 % Schrift, Brief 9): in
/// der Phase der Phasen-Abschluss auf dem Gipfel. Eine ausgelassene oder
/// teilweise erledigte Phase führt ↷ in `text2` (wie die Phasenzeile im
/// Spielplan, E-V3-7, 3.6) und das Wort im Titel (UI-V3-91).
class _MilestoneList extends StatelessWidget {
  const _MilestoneList({
    required this.title,
    required this.line,
    required this.done,
    this.skipped = false,
  });

  final String title;
  final String? line;
  final bool done;
  final bool skipped;

  /// Höhe der Liste bei Szenenbreite [width] (Text bricht um).
  static double measure(
    BuildContext context,
    String text,
    double width,
    TextScaler scaler,
  ) {
    final CuraTypography t = CuraTypography.of(context);
    final double textWidth =
        width -
        CuraSpace.pageMargin -
        CuraSpace.pageMargin -
        CuraSpace.s3 -
        CuraSpace.s3 -
        CuraIconSize.row -
        CuraSpace.s3;
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(t.body),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: textWidth > 0 ? textWidth : 1);
    final double h = tp.height;
    tp.dispose();
    return h +
        CuraSpace.s3 +
        CuraSpace.s3 +
        CuraSize.hairline +
        CuraSize.hairline;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      child: DecoratedBox(
        key: const ValueKey<String>('iceberg-milestones'),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(CuraRadius.card),
          border: Border.all(
            color: c.cardBorder,
            width: c.highContrast ? CuraSize.controlBorder : CuraSize.hairline,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(CuraSpace.s3),
          child: Row(
            children: <Widget>[
              if (skipped)
                CuraIcon(CuraIcons.skip, color: c.text2)
              else
                CuraIcon(
                  done ? CuraIcons.trophy : CuraIcons.flag,
                  color: c.leadText,
                ),
              const SizedBox(width: CuraSpace.s3),
              Expanded(
                child: Text(
                  line == null ? title : S.labelWithMeta(title, line!),
                  style: t.body.copyWith(color: c.text1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
