// Text-Sonde der Prüfumgebung (Plan 12.5 `dumpText`): geht durch den
// Element-Baum und liefert zu jedem `RenderParagraph` das Text-Rechteck
// (globale Koordinaten), die Textfarbe, Schriftgröße und -gewicht und den
// **exakten Untergrund**. Seit V3-8 ist jede Fläche der App deckend (Brief v3
// 3.1, 3.4): Die Sonde führt beim Abstieg die Farbe des nächsten
// Vorfahren-`DecoratedBox`/`ColoredBox` mit (halbtransparente Füllungen werden
// über den Untergrund darunter komponiert) und hält sie als [groundColor] am
// Text fest. Die Matrix rechnet daraus das echte Paar (Textfarbe gegen
// Untergrund). Steht ein Text auf einem Bild oder Verlauf (Eisberg-Szene, Himmel)
// ohne eigene deckende Fläche, ist der Untergrund [TextGround.image]: dort
// gilt das Paar aus den Tokens (`test/path/iceberg_contrast_test.dart`) bzw. die
// Pixelmessung im Browser (`shoot.mjs`). Dieselbe Sonde läuft in der Matrix und
// im Release-Build der Preview (Browser), darum arbeitet sie über Elemente und
// nicht über `debugCreator`.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/contrast.dart' show compose;
import '../theme/cura_colors.dart';
import '../theme/cura_icons.dart' show CuraIcon;
import '../ui/components/cura_pressable.dart';
import '../ui/path/iceberg/iceberg_path_view.dart';
import '../ui/path/iceberg/iceberg_scene.dart';

/// Untergrund eines Textes.
enum TextGround {
  /// Deckende Fläche mit bekannter Farbe ([ProbedText.groundColor]): Seite,
  /// Karte, Tafel, Knopf, Blase, Leiste, Sheet, Dialog, Snackbar.
  opaque,

  /// Bild oder Verlauf (Eisberg-Szene, Himmel) ohne eigene deckende Fläche:
  /// die Farbe lässt sich nicht aus dem Baum lesen.
  image,
}

class ProbedText {
  const ProbedText({
    required this.text,
    required this.rect,
    required this.color,
    required this.sizeSp,
    required this.weight,
    required this.ground,
    required this.groundColor,
    required this.onScreen,
    required this.isIcon,
    this.inOverlay = false,
    this.inactive = false,
    this.opacity = 1,
  });

  final String text;

  /// Rechteck der Textzeilen in globalen Koordinaten (dp).
  final Rect rect;

  /// Textfarbe inklusive Alpha (z. B. Disabled 38 %).
  final Color color;

  /// Kleinste Schriftgröße (sp, vor Skalierung) und kleinstes Gewicht
  /// (100 … 900) aller Teilspannen.
  final double sizeSp;
  final int weight;
  final TextGround ground;

  /// Deckende Untergrundfarbe (nur bei [TextGround.opaque], sonst `null`).
  final Color? groundColor;

  /// Das Rechteck schneidet die sichtbare Fläche.
  final bool onScreen;

  /// Symbol (Icon-Font, Zeichen im privaten Bereich), kein Text: gilt für
  /// Kontrast als Symbol (3:1), nicht für Schriftregeln.
  final bool isIcon;

  /// Der Text gehört zu einem markierten Overlay (`overlay:*`: Nav,
  /// Button-Gruppe, Reihe, Blase). Alle anderen Texte können unter einem
  /// Overlay verschwinden (scrollender Inhalt); die Pixelmessung im Browser
  /// lässt sie dann aus.
  final bool inOverlay;

  /// Der Text gehört zu einem **inaktiven** Bedienelement (ein `CuraPressable`
  /// ohne `onPressed`, z. B. „Speichern“ vor der ersten Änderung). WCAG 1.4.3
  /// nimmt inaktive Bedienelemente aus; die Matrix verlangt hier 3:1.
  final bool inactive;

  /// Produkt der `Opacity`-Vorfahren (1 = deckend). Die Matrix komponiert die
  /// Schrift mit Farb-Alpha und [opacity] über den Untergrund.
  final double opacity;

  Map<String, Object?> toJson() => <String, Object?>{
    'text': text,
    'x': rect.left,
    'y': rect.top,
    'w': rect.width,
    'h': rect.height,
    'color': _hex(color),
    'colorAlpha': color.a,
    'fontSize': sizeSp,
    'weight': weight,
    'ground': ground.name,
    'groundColor': groundColor == null ? null : _hex(groundColor!),
    'onScreen': onScreen,
    'isIcon': isIcon,
    'inOverlay': inOverlay,
    'inactive': inactive,
    'opacity': opacity,
  };
}

String _hex(Color c) {
  String two(double v) =>
      (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${two(c.r)}${two(c.g)}${two(c.b)}'.toUpperCase();
}

/// Art einer Nicht-Text-Marke.
enum MarkKind { icon, border }

/// Symbol (`CuraIcon`) oder Bedienrand (Rahmen in der Farbe `control`): kein
/// Text, aber mit dem Untergrund gemessen (3:1, WCAG 1.4.11, UI-V3-7).
class ProbedMark {
  const ProbedMark({
    required this.kind,
    required this.rect,
    required this.color,
    required this.ground,
    required this.groundColor,
    required this.onScreen,
    this.inactive = false,
    this.opacity = 1,
  });

  final MarkKind kind;
  final Rect rect;

  /// Farbe inklusive Alpha (ohne [opacity] der Vorfahren).
  final Color color;
  final TextGround ground;
  final Color? groundColor;
  final bool onScreen;
  final bool inactive;

  /// Produkt der `Opacity`-Vorfahren.
  final double opacity;
}

/// Ergebnis einer Sonde.
class TextProbe {
  const TextProbe({
    required this.texts,
    required this.view,
    this.marks = const <ProbedMark>[],
  });

  final List<ProbedText> texts;
  final Size view;

  /// Symbole und Bedienränder (Matrix: 3:1).
  final List<ProbedMark> marks;
}

/// Untergrund beim Abstieg: deckende Farbe oder „Bild“ (`color == null`).
class _Ground {
  const _Ground(this.color);

  /// Wurzel: der Grund `page` liegt in jedem Screen; bis dahin unbekannt.
  static const _Ground unknown = _Ground(null);

  final Color? color;

  /// Legt die Füllung [fill] über diesen Untergrund. Deckend ersetzt sie ihn,
  /// halbtransparent wird sie über einem bekannten Untergrund komponiert; über
  /// einem unbekannten bleibt er unbekannt.
  _Ground under(Color fill) {
    if (fill.a >= 0.999) return _Ground(fill);
    final Color? below = color;
    return below == null ? this : _Ground(compose(fill, below));
  }
}

/// Sonde über den ganzen Baum ab [root] (Standard: Wurzel-Element).
TextProbe probeTexts({Element? root, required Size view}) {
  final Element? start = root ?? WidgetsBinding.instance.rootElement;
  if (start == null) {
    return TextProbe(texts: const <ProbedText>[], view: view);
  }
  final List<ProbedText> out = <ProbedText>[];
  final List<ProbedMark> marks = <ProbedMark>[];
  final Rect screen = Offset.zero & view;

  void walk(
    Element e,
    _Ground ground,
    bool covered,
    bool inOverlay,
    bool inactive,
    double opacity,
  ) {
    final Widget w = e.widget;
    if (w is Offstage && w.offstage) return;
    double op = opacity;
    if (w is Opacity) {
      op *= w.opacity;
    } else if (w is AnimatedOpacity) {
      op *= w.opacity;
    } else if (w is FadeTransition) {
      op *= w.opacity.value;
    }
    _Ground g = ground;
    if (w is IcebergPathView || w is IcebergScene) {
      // Himmel, Bild und Kopf darüber: Text direkt darauf hat keinen lesbaren
      // Untergrund (der Himmel liegt als Geschwister hinter dem Kopf).
      g = _Ground.unknown;
    } else if (w is ColoredBox) {
      g = ground.under(w.color);
    } else if (w is DecoratedBox &&
        w.position == DecorationPosition.background) {
      final Decoration d = w.decoration;
      if (d is BoxDecoration) {
        _probeBorder(e, d, ground, covered, inactive, op, screen, marks);
        if (d.gradient != null || d.image != null) {
          g = _Ground.unknown;
        } else if (d.color != null) {
          g = ground.under(d.color!);
        }
      }
    }
    // Texte unter einer anderen Route (Dialog, Sheet mit Scrim) oder in einer
    // verdeckten Route zählen nicht als sichtbar (R-U2 Punkt 12).
    final bool off = inactive || (w is CuraPressable && w.onPressed == null);
    bool c = covered;
    final Key? key = w.key;
    final bool o =
        inOverlay ||
        (key is ValueKey<String> && key.value.startsWith('overlay:'));
    if (w is CuraIcon) {
      if (!c && _isBuriedRoute(e)) c = true;
      final RenderObject? r = e.renderObject;
      if (r is RenderBox && r.attached && r.hasSize) {
        final Rect rect = r.localToGlobal(Offset.zero) & r.size;
        marks.add(
          ProbedMark(
            kind: MarkKind.icon,
            rect: rect,
            color: w.color,
            ground: g.color == null ? TextGround.image : TextGround.opaque,
            groundColor: g.color,
            onScreen: !c && rect.overlaps(screen),
            inactive: off,
            opacity: op,
          ),
        );
      }
    }
    if (w is RichText) {
      if (!c && _isBuriedRoute(e)) c = true;
      final RenderObject? r = e.renderObject;
      if (r is RenderParagraph && r.attached && r.hasSize) {
        out.addAll(_probe(r, g, screen, c, o, off, op));
      }
    }
    if (w is EditableText) {
      // Eingabewert (Textfeld): `RenderEditable`, kein `RenderParagraph`.
      if (!c && _isBuriedRoute(e)) c = true;
      final RenderObject? r = e.renderObject;
      final String value = w.controller.text;
      if (value.trim().isNotEmpty &&
          r is RenderBox &&
          r.attached &&
          r.hasSize) {
        final Rect rect = r.localToGlobal(Offset.zero) & r.size;
        out.add(
          ProbedText(
            text: value,
            rect: rect,
            color: w.style.color ?? Colors.transparent,
            sizeSp: w.style.fontSize ?? 14,
            weight: w.style.fontWeight?.value ?? 400,
            ground: g.color == null ? TextGround.image : TextGround.opaque,
            groundColor: g.color,
            onScreen: !c && rect.overlaps(screen),
            isIcon: false,
            inOverlay: o,
            inactive: off,
            opacity: op,
          ),
        );
      }
    }
    if (w is IndexedStack && w.index != null) {
      // Nur das angezeigte Kind ist sichtbar; die übrigen bleiben im Baum
      // (Zustand und Scroll-Position der Ziele der Leiste), werden aber nicht
      // gemalt und zählen nicht. Das Element des `IndexedStack` hat genau ein
      // Kind (den privaten `_RawIndexedStack`); erst dessen Kinder sind die
      // Ziele, in Reihenfolge des Index.
      final int shown = w.index!;
      e.visitChildren((Element raw) {
        int i = 0;
        raw.visitChildren((Element child) {
          if (i++ == shown) walk(child, g, c, o, off, op);
        });
      });
      return;
    }
    e.visitChildren((Element child) => walk(child, g, c, o, off, op));
  }

  walk(start, _Ground.unknown, false, false, false, 1);
  return TextProbe(texts: out, view: view, marks: marks);
}

/// Bedienrand eines `DecoratedBox` (gleichmäßiger Rahmen jeder Farbe außer den
/// Zierfarben `hair` und `cardBorder`): wird gegen den Untergrund **außerhalb**
/// gemessen (UI-V3-7, 3:1), Alpha und Deckkraft über den Untergrund komponiert.
/// Auch ein Rand in der Farbe der eigenen Füllung (Schalter „an“) wird so
/// gemessen: Dann zählt die Fläche gegen den Außengrund. `hair` und
/// `cardBorder` sind ausgenommen, weil der Brief sie als Zierfarben freigibt
/// (Kartenrand, Haarlinie, Zeitfelder mit nur `cardBorder`, 1,23:1; dort
/// identifiziert die Beschriftung das Element); das ist eine Ausnahme des
/// Briefs, keine Aussage, es seien keine Bedienränder. Einseitige Trennlinien
/// (Leiste, Chat-Kopf, Aktionszeile) sind kein gleichmäßiger Rahmen und fallen
/// ohnehin heraus.
void _probeBorder(
  Element e,
  BoxDecoration d,
  _Ground outside,
  bool covered,
  bool inactive,
  double opacity,
  Rect screen,
  List<ProbedMark> marks,
) {
  final BoxBorder? border = d.border;
  if (border is! Border || !border.isUniform) return;
  if (border.top.style == BorderStyle.none || border.top.width <= 0) return;
  final CuraColors? colors = _colorsOf(e);
  if (colors == null) return;
  final Color bc = border.top.color;
  if (bc.a <= 0 || bc == colors.hair || bc == colors.cardBorder) return;
  final RenderObject? r = e.renderObject;
  if (r is! RenderBox || !r.attached || !r.hasSize) return;
  final Rect rect = r.localToGlobal(Offset.zero) & r.size;
  marks.add(
    ProbedMark(
      kind: MarkKind.border,
      rect: rect,
      color: border.top.color,
      ground: outside.color == null ? TextGround.image : TextGround.opaque,
      groundColor: outside.color,
      onScreen: !covered && !_isBuriedRoute(e) && rect.overlaps(screen),
      inactive: inactive,
      opacity: opacity,
    ),
  );
}

CuraColors? _colorsOf(Element e) {
  try {
    return CuraColors.of(e);
  } catch (_) {
    return null;
  }
}

/// Je Textfarbe ein Eintrag: Mehrfarbige `TextSpan`s werden je Span
/// gemessen (R-V3 MINOR-3), alle übrigen wie bisher als ein Text.
List<ProbedText> _probe(
  RenderParagraph r,
  _Ground ground,
  Rect screen,
  bool covered,
  bool inOverlay,
  bool inactive,
  double opacity,
) {
  final String plain = r.text.toPlainText(includePlaceholders: false);
  if (plain.trim().isEmpty) return const <ProbedText>[];
  final List<TextBox> boxes = r.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: plain.length),
  );
  Rect local = Offset.zero & r.size;
  if (boxes.isNotEmpty) {
    local = boxes.first.toRect();
    for (final TextBox b in boxes.skip(1)) {
      local = local.expandToInclude(b.toRect());
    }
  }
  final Offset origin = r.localToGlobal(Offset.zero);
  Rect rect = local.shift(origin);
  // Ein scrollender Bereich schneidet seinen Inhalt ab: Text außerhalb des
  // Sichtfensters ist unsichtbar, teilweise sichtbarer Text zählt mit seinem
  // sichtbaren Teil (Pixel-Messung sonst über fremden Pixeln, etwa
  // unter der Mikrofon-Zeile).
  bool clipped = false;
  for (RenderObject? node = r.parent; node != null; node = node.parent) {
    if (node is! RenderAbstractViewport) continue;
    final RenderObject viewport = node;
    if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) {
      continue;
    }
    final Rect visible = rect.intersect(
      viewport.localToGlobal(Offset.zero) & viewport.size,
    );
    if (visible.width <= 0 || visible.height <= 0) {
      clipped = true;
      break;
    }
    rect = visible;
  }

  // Je Farbe: Text, kleinste Größe, kleinstes Gewicht (Reihenfolge erhalten).
  final List<Color?> colors = <Color?>[];
  final List<StringBuffer> texts = <StringBuffer>[];
  final List<double> sizes = <double>[];
  final List<int> weights = <int>[];
  void visit(InlineSpan span, TextStyle? inherited) {
    final TextStyle? style = span.style == null
        ? inherited
        : (inherited?.merge(span.style) ?? span.style);
    if (span is TextSpan && (span.text?.trim().isNotEmpty ?? false)) {
      final Color? col = style?.color;
      int i = colors.indexWhere((Color? x) => x == col);
      if (i < 0) {
        colors.add(col);
        texts.add(StringBuffer());
        sizes.add(double.infinity);
        weights.add(1000);
        i = colors.length - 1;
      }
      texts[i].write(span.text);
      final double fs = style?.fontSize ?? 14;
      if (fs < sizes[i]) sizes[i] = fs;
      final int wt = style?.fontWeight?.value ?? 400;
      if (wt < weights[i]) weights[i] = wt;
    }
    if (span is TextSpan) {
      for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
        visit(child, style);
      }
    }
  }

  visit(r.text, null);
  return <ProbedText>[
    for (int i = 0; i < colors.length; i++)
      ProbedText(
        // Ein Eintrag je Farbe; bei nur einer Farbe der ganze Text wie bisher.
        text: colors.length == 1 ? plain : texts[i].toString(),
        rect: rect,
        color: colors[i] ?? Colors.transparent,
        sizeSp: sizes[i],
        weight: weights[i],
        ground: ground.color == null ? TextGround.image : TextGround.opaque,
        groundColor: ground.color,
        onScreen: !covered && !clipped && rect.overlaps(screen),
        isIcon: _isIcon(plain),
        inOverlay: inOverlay,
        inactive: inactive,
        opacity: opacity,
      ),
  ];
}

/// Rechtecke aller Widgets mit einem Marker-Schlüssel `ValueKey<String>` mit
/// dem Präfix [prefix] (z. B. `probe:`) in globalen Koordinaten. Mit
/// [skipBuried] zählen Elemente nicht, deren Route von einer weiteren Route
/// überdeckt wird (Home unter Sheet oder Dialog mit Scrim): ihre Nav und
/// Button-Gruppe sind dort abgedunkelt und nicht bedienbar, also kein Overlay
/// über dem Inhalt der oberen Route.
Map<String, Rect> probeKeyedRects({
  Element? root,
  required String prefix,
  bool skipBuried = false,
}) {
  final Map<String, Rect> out = <String, Rect>{};
  final Element? start = root ?? WidgetsBinding.instance.rootElement;
  if (start == null) return out;
  void walk(Element e) {
    final Key? key = e.widget.key;
    if (key is ValueKey<String> &&
        key.value.startsWith(prefix) &&
        !(skipBuried && _isBuriedRoute(e))) {
      final RenderObject? r = e.renderObject;
      if (r is RenderBox && r.attached && r.hasSize) {
        out[key.value] = r.localToGlobal(Offset.zero) & r.size;
      }
    }
    // Nur sichtbare Teilbäume: Routen unter einer opaken Route (Home unter
    // dem Chat) und inaktive Tabs (`Offstage`) behalten ihre alten Rechtecke,
    // zählen aber nicht (sonst stünde die Nav des verdeckten Home im Chat).
    e.debugVisitOnstageChildren(walk);
  }

  walk(start);
  return out;
}

/// Icon-Fonts legen ihre Glyphen in den privaten Unicode-Bereich.
bool _isIcon(String text) {
  final String t = text.trim();
  return t.isNotEmpty &&
      t.runes.every((int r) => r >= 0xE000 && r <= 0xF8FF || r >= 0xF0000);
}

/// Der Text liegt in einer Route, über der eine weitere Route liegt
/// (`ModalRoute.isCurrent == false`, z. B. unter Dialog oder Sheet mit
/// Scrim). Ohne Route (kein Navigator) gilt er als sichtbar.
// `ModalRoute.of` legt je Text eine Abhängigkeit an (nur ein Neubau des Textes
// bei Routenwechsel). Das ist hier bewusst hingenommen: Die Sonde läuft nur
// in Tests und der Preview, und der Scope-Typ ist privat (`_ModalScopeStatus`),
// ein Weg ohne Abhängigkeit existiert nicht öffentlich.
bool isBuriedRoute(Element e) => _isBuriedRoute(e);

bool _isBuriedRoute(Element e) {
  try {
    final ModalRoute<dynamic>? route = ModalRoute.of(e);
    return route != null && !route.isCurrent;
  } catch (_) {
    return false;
  }
}
