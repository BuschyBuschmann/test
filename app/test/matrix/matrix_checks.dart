// Prüffunktionen der gestuften Matrix (Plan 12.2, M-Layout, M-Modus,
// M-Kontrast). Jede Funktion liefert Befunde statt zu werfen; die Tests
// sammeln sie je Fall und schlagen mit einer lesbaren Liste fehl. Befunde mit
// `advisory` sind Richtwerte (Plan 12.2): sie werden gemeldet, lassen den Test
// aber nicht scheitern („Befund an den ui-designer, nicht still umgestalten“).
import 'dart:async' show FutureOr;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:curaone/dev/scenarios.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/dev/text_probe.dart';
import 'package:curaone/theme/contrast.dart';
import 'package:curaone/theme/cura_metrics.dart';
import 'package:curaone/theme/cura_motion.dart';
import 'package:curaone/ui/components/cura_card.dart';
import 'package:curaone/ui/components/cura_text_field.dart';
import 'package:curaone/ui/components/input_field.dart';
import 'package:curaone/ui/path/iceberg/iceberg_scene.dart' show IcebergScene;
import 'package:curaone/ui/path/iceberg/phase_tabs.dart' show PhaseTabs;
import 'package:curaone/ui/components/cura_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/backdrops.dart';

class Finding {
  const Finding(this.check, this.message, {this.advisory = false});

  final String check;
  final String message;

  /// Richtwert: melden, nicht scheitern.
  final bool advisory;

  @override
  String toString() => '${advisory ? '[Richtwert] ' : ''}$check: $message';
}

// ---------------------------------------------------------------------------
// Gemeinsame Messwerkzeuge
// ---------------------------------------------------------------------------

Size viewSize(WidgetTester tester) =>
    tester.view.physicalSize / tester.view.devicePixelRatio;

/// Ein Tap-Ziel aus dem Semantik-Baum (globale Rechtecke in dp).
class TapTarget {
  const TapTarget(
    this.label,
    this.rect,
    this.isTextField,
    this.hidden,
    this.inScroll, {
    this.inOverlay = false,
    this.inHeader = false,
    this.isRouteNode = false,
  });

  final String label;
  final Rect rect;
  final bool isTextField;

  /// Außerhalb der sichtbaren Fläche (Scroll) oder verdeckt markiert.
  final bool hidden;

  /// Liegt in einem scrollenden Bereich (darf unter Overlays durchlaufen).
  final bool inScroll;

  /// Gehört im **Element-Baum** zu einem markierten Overlay (Marker
  /// `overlay:*` oder die Leiste eines `SnackbarHost`), nicht nur geometrisch
  /// (R-U3 MAJOR-2): ein Ziel unter einem Overlay ist kein Teil davon.
  final bool inOverlay;

  /// Gehört im Element-Baum zum festen Kopf (Marker `header`).
  final bool inHeader;

  /// Routenknoten der Eisberg-Szene (Hit-Area 48 dp, E-V3-3): Zwei Routenknoten
  /// dürfen sich überlappen, weil der Tipp zum nächsten Mittelpunkt geht
  /// ([kMinNodeCenterDistance]). Nur Ziele **in** der `IcebergScene`, deren
  /// Label mit „Woche N“ beginnt.
  final bool isRouteNode;

  @override
  String toString() => '"$label" $rect';
}

Rect _globalRect(SemanticsNode node, double dpr) {
  Rect r = node.rect;
  SemanticsNode? cur = node;
  while (cur != null) {
    final Matrix4? t = cur.transform;
    if (t != null) r = MatrixUtils.transformRect(t, r);
    cur = cur.parent;
  }
  return Rect.fromLTRB(
    r.left / dpr,
    r.top / dpr,
    r.right / dpr,
    r.bottom / dpr,
  );
}

/// Semantik-Knoten, der die Semantik von [r] trägt: das Render-Objekt selbst
/// oder der nächste Vorfahr mit eigenem, nicht in den Vater verschmolzenen
/// Knoten (wie `WidgetTester.getSemantics`).
SemanticsNode? _semanticsOf(RenderObject? r) {
  RenderObject? cur = r;
  SemanticsNode? n = cur?.debugSemantics;
  while (cur != null && (n == null || n.isMergedIntoParent)) {
    cur = cur.parent;
    n = cur?.debugSemantics;
  }
  return n;
}

bool _hasTap(RenderObject r) {
  if (r is RenderSemanticsAnnotations) return r.properties.onTap != null;
  if (r is RenderSemanticsGestureHandler) return r.onTap != null;
  return false;
}

/// Ids der Semantik-Knoten aller Tap-Elemente **unterhalb** der markierten
/// Elemente im Element-Baum (nur sichtbare Teilbäume wie bei
/// [probeKeyedRects]). [isMarker] wählt die Elemente aus. So hängt die
/// Zugehörigkeit zu Overlay bzw. Kopf an der Baumstruktur und nicht an der
/// Lage auf dem Bildschirm (R-U3 MAJOR-2).
Set<int> tapNodeIdsUnder(bool Function(Element e) isMarker) {
  final Set<int> ids = <int>{};
  void collect(RenderObject r) {
    if (_hasTap(r)) {
      final SemanticsNode? n = _semanticsOf(r);
      if (n != null) ids.add(n.id);
    }
    r.visitChildren(collect);
  }

  void walk(Element e) {
    if (isMarker(e)) {
      final RenderObject? r = e.renderObject;
      if (r != null && r.attached) collect(r);
    }
    e.debugVisitOnstageChildren(walk);
  }

  final Element? root = WidgetsBinding.instance.rootElement;
  if (root != null) walk(root);
  return ids;
}

bool _isKeyedWith(Element e, bool Function(String key) test) {
  final Key? key = e.widget.key;
  return key is ValueKey<String> && test(key.value);
}

/// Tap-Ziele im markierten Overlay-Teilbaum (`overlay:*`), in der Leiste eines
/// `SnackbarHost` und im Scrim (`ModalBarrier`).
Set<int> overlayTapNodeIds() => tapNodeIdsUnder(
  (Element e) =>
      _isKeyedWith(e, (String k) => k.startsWith('overlay:')) ||
      // Der Scrim hinter Sheet und Dialog („Schließen“, ganzer Bildschirm) ist
      // kein Inhalt, sondern eine Ebene unter der Route.
      e.widget is ModalBarrier ||
      (e.widget is CuraSnackbar && _insideSnackbarHost(e)),
);

bool _insideSnackbarHost(Element e) {
  bool inside = false;
  e.visitAncestorElements((Element a) {
    if (a.widget is SnackbarHost) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

/// Tap-Ziele im festen Kopf (Marker `header`).
Set<int> headerTapNodeIds() => tapNodeIdsUnder(
  (Element e) => _isKeyedWith(e, (String k) => k == 'header'),
);

/// Alle Knoten mit Tap-Aktion (nur gebaute; bei Scrollbereichen mit lazy
/// Listen ergänzt [scanScroll] den Rest). Zusammengeführte Knoten zählen nicht.
List<TapTarget> tapTargets(WidgetTester tester) {
  final RenderView view = tester.binding.renderViews.first;
  final SemanticsNode? root = view.owner!.semanticsOwner?.rootSemanticsNode;
  final List<TapTarget> out = <TapTarget>[];
  if (root == null) return out;
  final double dpr = tester.view.devicePixelRatio;
  final Set<int> overlayIds = overlayTapNodeIds();
  final Set<int> headerIds = headerTapNodeIds();
  final Set<int> sceneIds = tapNodeIdsUnder(
    (Element e) => e.widget is IcebergScene,
  );
  final RegExp nodeLabel = RegExp(r'^Woche \d+');
  void walk(SemanticsNode n, bool scrolling) {
    final SemanticsData d = n.getSemanticsData();
    final bool childScrolling =
        scrolling ||
        d.flagsCollection.hasImplicitScrolling ||
        d.hasAction(SemanticsAction.scrollUp) ||
        d.hasAction(SemanticsAction.scrollDown) ||
        d.hasAction(SemanticsAction.scrollLeft) ||
        d.hasAction(SemanticsAction.scrollRight);
    if (!n.isMergedIntoParent) {
      if (d.hasAction(SemanticsAction.tap) &&
          d.flagsCollection.isEnabled != ui.Tristate.isFalse) {
        out.add(
          TapTarget(
            d.label.isNotEmpty ? d.label : d.value,
            _globalRect(n, dpr),
            d.flagsCollection.isTextField,
            d.flagsCollection.isHidden,
            scrolling,
            inOverlay: overlayIds.contains(n.id),
            inHeader: headerIds.contains(n.id),
            isRouteNode: sceneIds.contains(n.id) && nodeLabel.hasMatch(d.label),
          ),
        );
      }
    }
    n.visitChildren((SemanticsNode c) {
      walk(c, childScrolling);
      return true;
    });
  }

  walk(root, false);
  return _refineToInnerTargets(tester, out);
}

/// Rechtecke aller Render-Objekte mit Tap-Semantik (`Semantics(onTap:)`,
/// `GestureDetector`), in dp. Nur **sichtbare** Teilbäume: Eine Route unter
/// einer opaken Route (Home unter dem Chat) hat ihre Render-Objekte noch, sie
/// gehören aber nicht zum Bildschirm (Element-Baum: `debugVisitOnstageChildren`,
/// wie bei [probeKeyedRects]). Sonst würden die Units des Pfads unter den
/// Kontaktzeilen als „innere Ziele“ der Zeilen gezählt.
List<Rect> _renderTapRects(WidgetTester tester) {
  final List<Rect> out = <Rect>[];
  final double dpr = tester.view.devicePixelRatio;
  void walk(Element e) {
    final RenderObject? r = e.renderObject;
    if (e is RenderObjectElement && r != null) {
      bool tap = false;
      if (r is RenderSemanticsAnnotations) tap = r.properties.onTap != null;
      if (r is RenderSemanticsGestureHandler) tap = r.onTap != null;
      // Nur Ziele in Scrollbereichen: Index-Zellen gibt es nur dort, und feste
      // Overlays dürfen nicht in die Zelle darunter hineingerechnet werden.
      // Nicht die Ziele einer überdeckten Route (Pfad unter dem Sheet „Deine
      // Daten“): sie liegen unter dem Scrim und gehören nicht zu den Zellen der
      // oberen Route, auch wenn ihr Rechteck zufällig darin liegt.
      if (tap &&
          r is RenderBox &&
          r.attached &&
          r.hasSize &&
          RenderAbstractViewport.maybeOf(r) != null &&
          !isBuriedRoute(e)) {
        final Rect g = r.localToGlobal(Offset.zero) & r.size;
        out.add(
          Rect.fromLTRB(
            g.left / dpr,
            g.top / dpr,
            g.right / dpr,
            g.bottom / dpr,
          ),
        );
      }
    }
    e.debugVisitOnstageChildren(walk);
  }

  final Element? root = WidgetsBinding.instance.rootElement;
  if (root != null) walk(root);
  return out;
}

/// Standard-Listen (`addSemanticIndexes`, in Produktivlisten Pflicht für die
/// Listenposition) hüllen jede Zelle in einen Index-Knoten, der Label und Tap
/// des Inhalts übernimmt; sein Rechteck ist die ganze Zelle samt Abstand
/// (R-U2-RR N3). Enthält ein Knoten kleinere Tap-Render-Objekte, werden deren
/// Rechtecke statt der Zelle gemeldet.
List<TapTarget> _refineToInnerTargets(
  WidgetTester tester,
  List<TapTarget> nodes,
) {
  final List<Rect> renders = _renderTapRects(tester);
  final List<TapTarget> out = <TapTarget>[];
  for (final TapTarget t in nodes) {
    if (!t.inScroll) {
      out.add(t);
      continue;
    }
    final double area = t.rect.width * t.rect.height;
    final List<Rect> inner = renders
        .where(
          (Rect r) =>
              _contains(t.rect, r) &&
              r.width * r.height < area - 1 &&
              r.width * r.height > 0,
        )
        .toList();
    if (inner.isEmpty) {
      out.add(t);
    } else {
      for (final Rect r in inner) {
        out.add(
          TapTarget(
            t.label,
            r,
            t.isTextField,
            t.hidden,
            t.inScroll,
            isRouteNode: t.isRouteNode,
          ),
        );
      }
    }
  }
  return out;
}

/// Kein Sammelknoten (UI-V3-69): Ein einzelner Semantik-Knoten verschluckt
/// Titel und Knöpfe darunter (Ursache war das `Focus` von `CallbackShortcuts`
/// mit `includeSemantics: true`). Drei Kriterien, je Knoten:
/// 1. Fläche > 50 % des Bildschirms mit mehrzeiligem Label oder Tipp-Aktion;
/// 2. Fläche > [collectorAreaShare] (25 %) mit einem Label aus mindestens drei
///    Zeilen, also drei oder mehr verschmolzenen Beschriftungen (die Schwelle
///    ist ein Richtwert: Karten mit Titel und Meta bleiben darunter);
/// 3. unabhängig von der Fläche: zwei oder mehr tippbare Kinder in einen
///    Knoten verschmolzen (die Knöpfe wären einzeln nicht mehr bedienbar).
/// Ausgenommen ist der Vorhang einer Route (`ModalBarrier`, Label
/// „Schließen“: sein Tipp schließt die Route, er verdeckt nichts).
///
/// Kriterium 1 und 2 (Fläche) laufen nur bei [scale] ≤ 1: Bei großer Schrift
/// füllt auch ein legitimer einzelner Knopf den Bildschirm. Kriterium 3
/// (verschmolzene tippbare Kinder) hängt nicht von Fläche und Schrift ab und
/// läuft bei jeder Skalierung.
const double collectorAreaShare = 0.25;

List<Finding> checkNoCollectorNode(WidgetTester tester, {double scale = 1}) {
  final bool byArea = scale <= 1;
  final RenderView view = tester.binding.renderViews.first;
  final SemanticsNode? root = view.owner!.semanticsOwner?.rootSemanticsNode;
  if (root == null) return const <Finding>[];
  final double dpr = tester.view.devicePixelRatio;
  final Size size = viewSize(tester);
  final double screenArea = size.width * size.height;
  final List<Finding> out = <Finding>[];

  /// Tippbare Kinder, die in [n] verschmolzen sind (ohne [n] selbst).
  int mergedTappable(SemanticsNode n) {
    int count = 0;
    n.visitChildren((SemanticsNode c) {
      if (c.isMergedIntoParent) {
        if (c.getSemanticsData().hasAction(SemanticsAction.tap)) count++;
        count += mergedTappable(c);
      }
      return true;
    });
    return count;
  }

  void walk(SemanticsNode n) {
    if (!n.isMergedIntoParent && !n.isInvisible) {
      final SemanticsData d = n.getSemanticsData();
      final Rect r = _globalRect(n, dpr);
      final double area = r.width * r.height;
      final bool tap = d.hasAction(SemanticsAction.tap);
      final int lines = d.label.isEmpty ? 0 : d.label.split('\n').length;
      final bool multi = lines > 1;
      final String what =
          '${r.width.round()}×${r.height.round()} dp: '
          '"${d.label.replaceAll('\n', ' / ')}"';
      if (d.label != S.close) {
        if (byArea &&
            area > screenArea * 0.5 &&
            (multi || (tap && d.label.isNotEmpty))) {
          out.add(
            Finding(
              'Semantik-Sammelknoten',
              '${multi ? 'mehrzeiliges Label' : 'Tipp-Aktion'} auf $what',
            ),
          );
        } else if (byArea &&
            area > screenArea * collectorAreaShare &&
            lines >= 3) {
          out.add(
            Finding(
              'Semantik-Sammelknoten',
              '$lines Labels verschmolzen auf $what',
            ),
          );
        } else if (mergedTappable(n) >= 2) {
          out.add(
            Finding(
              'Semantik-Sammelknoten',
              '${mergedTappable(n)} tippbare Kinder verschmolzen auf $what',
            ),
          );
        }
      }
    }
    n.visitChildren((SemanticsNode c) {
      walk(c);
      return true;
    });
  }

  walk(root);
  return out;
}

/// Beschriftete Semantik-Knoten (Label, globales Rechteck), egal ob tippbar.
List<(String, Rect)> labeledNodes(WidgetTester tester) {
  final RenderView view = tester.binding.renderViews.first;
  final SemanticsNode? root = view.owner!.semanticsOwner?.rootSemanticsNode;
  final List<(String, Rect)> out = <(String, Rect)>[];
  if (root == null) return out;
  final double dpr = tester.view.devicePixelRatio;
  void walk(SemanticsNode n) {
    if (!n.isMergedIntoParent) {
      final SemanticsData d = n.getSemanticsData();
      if (d.label.isNotEmpty) out.add((d.label, _globalRect(n, dpr)));
    }
    n.visitChildren((SemanticsNode c) {
      walk(c);
      return true;
    });
  }

  walk(root);
  return out;
}

/// Rechtecke der Overlays (Marker `overlay:*`), nach Namen ohne Präfix. Die
/// sichtbare Snackbar-Leiste (`CuraSnackbar`) zählt automatisch als
/// `snackbar`, auch ohne Marker (der Host füllt den ganzen Bildschirm).
Map<String, Rect> overlayRects() {
  // Ohne die Overlays einer überdeckten Route (Home unter Sheet oder Dialog):
  // Nav und Button-Gruppe sind dort abgedunkelt und nicht bedienbar.
  final Map<String, Rect> raw = probeKeyedRects(
    prefix: 'overlay:',
    skipBuried: true,
  );
  final Map<String, Rect> out = <String, Rect>{
    for (final MapEntry<String, Rect> e in raw.entries)
      e.key.substring('overlay:'.length): e.value,
  };
  // Nur die Leiste eines `SnackbarHost` (nicht eine Snackbar, die ein Szenario
  // als gewöhnlichen Inhalt zeigt).
  final Element? bar = find
      .descendant(
        of: find.byType(SnackbarHost),
        matching: find.byType(CuraSnackbar),
      )
      .evaluate()
      .firstOrNull;
  final RenderObject? r = bar?.renderObject;
  if (r is RenderBox && r.attached && r.hasSize) {
    out['snackbar'] = r.localToGlobal(Offset.zero) & r.size;
  }
  return out;
}

/// Fester Kopf der **obersten** Route: der Kopf einer überdeckten Route (Pfad
/// unter dem Sheet „Deine Daten“) liegt unter dem Scrim und begrenzt den
/// Inhalt der oberen Route nicht.
Rect? headerRect() =>
    probeKeyedRects(prefix: 'header', skipBuried: true)['header'];

/// Ergebnis von [scanAll] für **einen** Scrollbereich: Tap-Ziele in
/// **Inhaltskoordinaten** (Scrollstand 0), über den ganzen Scrollweg
/// eingesammelt, damit auch lazy gebaute Listen (`ListView.builder`,
/// Slivers) vollständig geprüft werden (R-U2 MAJOR-1).
class ScrollScan {
  const ScrollScan(
    this.position,
    this.renderObject,
    this.viewport,
    this.targets,
    this.complete,
    this.oversize,
    this.reachedMax,
  );

  final ScrollPosition position;
  final RenderObject? renderObject;

  /// Sichtfenster des Bereichs in globalen Koordinaten.
  final Rect viewport;
  final List<TapTarget> targets;

  /// `false`, wenn der Scrollweg nicht vollständig durchlaufen werden konnte
  /// (zu viele Schritte, z. B. endlose Liste).
  final bool complete;

  /// Ziele, die nie ganz ins Sichtfenster passen (höher als der Bereich).
  final List<String> oversize;

  /// Das beim Scan **tatsächlich erreichte** Scroll-Maximum. Bei lazy gebauten
  /// Listen ist `maxScrollExtent` in der Ruhelage nur geschätzt und erst am
  /// Ende des Weges exakt (R-U3 MINOR-1); Erreichbarkeit rechnet damit.
  final double reachedMax;

  Offset shiftFor(double pixels) =>
      position.axis == Axis.vertical ? Offset(0, pixels) : Offset(pixels, 0);
}

/// Ein Scrollbereich **in** einem Overlay (`overlay:*`) ist kein Inhaltsbereich:
/// Der Text einer begrenzten Blase scrollt innen (Plan 4.6, letzte Stufe), und
/// die Pfad-Units, die unter der Blase liegen, gehören nicht zu seinem
/// Scrollweg. Der markierte Hauptbereich ([PreviewKeys.scroll]) bleibt immer
/// dabei.
bool _insideOverlay(Element e) {
  bool inside = false;
  e.visitAncestorElements((Element a) {
    if (_isKeyedWith(a, (String k) => k.startsWith('overlay:'))) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

/// Liegt [e] unter einem `ExcludeSemantics(excluding: true)`? So steht die
/// verdeckte Seite hinter der Sitzungs-Anmeldung (`PhysioHome`): Sie trägt keine
/// Ziele, und ihr Scrollweg darf die Ziele des Overlays nicht verschieben.
bool semanticsExcluded(Element e) {
  bool excluded = false;
  e.visitAncestorElements((Element a) {
    final Widget w = a.widget;
    if (w is ExcludeSemantics && w.excluding) {
      excluded = true;
      return false;
    }
    return true;
  });
  return excluded;
}

/// Alle Scrollbereiche, die Tap-Ziele tragen können: der markierte
/// ([PreviewKeys.scroll]) und jeder weitere vertikale `Scrollable` mit
/// Scrollweg (Sheet über Liste, Chat-Nachrichtenliste, R-U2-RR N1). Ein
/// zweiter, nicht markierter Bereich fällt so nicht still heraus.
List<ScrollableState> _scrollables(WidgetTester tester) {
  // Nicht die Bereiche einer überdeckten Route (Liste von Heute unter einem
  // Sheet oder Dialog): ihr Scrollstand verschiebt die Ziele der oberen Route
  // nicht, und sie sind abgedunkelt und nicht bedienbar.
  final Finder keyed = find.byElementPredicate(
    (Element e) => e.widget.key == PreviewKeys.scroll && !isBuriedRoute(e),
  );
  final Set<ScrollableState> out = <ScrollableState>{};
  if (keyed.evaluate().isNotEmpty) {
    final Finder inner = find.descendant(
      of: keyed,
      matching: find.byType(Scrollable),
    );
    final Finder f = inner.evaluate().isNotEmpty
        ? inner
        : find.ancestor(of: keyed, matching: find.byType(Scrollable));
    if (f.evaluate().isNotEmpty) {
      out.add(tester.state<ScrollableState>(f.first));
    }
  }
  for (final Element e in find.byType(Scrollable).evaluate()) {
    final ScrollableState st = (e as StatefulElement).state as ScrollableState;
    if (st.position.axis == Axis.vertical &&
        st.position.maxScrollExtent > 0.5 &&
        !_insideOverlay(e) &&
        !isBuriedRoute(e) &&
        !semanticsExcluded(e)) {
      out.add(st);
    }
  }
  return out.toList();
}

/// Liegt im Rechteck [r] (global) ein Eingabefeld mit Zeilenobergrenze
/// (`EditableText.maxLines != null`)?
bool _isLineCappedField(WidgetTester tester, Rect r) {
  for (final Element e in find.byType(EditableText).evaluate()) {
    final RenderObject? ro = e.renderObject;
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) continue;
    final Rect box = ro.localToGlobal(Offset.zero) & ro.size;
    if (box.overlaps(r) && (e.widget as EditableText).maxLines != null) {
      return true;
    }
  }
  return false;
}

/// Durchläuft für jeden Scrollbereich den Scrollweg in Viertel-Viewport-
/// Schritten und sammelt alle Tap-Ziele. Stellt die Scrollstände wieder her.
/// Ziele, die höher sind als der Bereich, werden als `oversize` gemeldet
/// (R-U2-RR N2).
Future<List<ScrollScan>> scanAll(WidgetTester tester) async {
  final List<ScrollScan> scans = <ScrollScan>[];
  for (final ScrollableState st in _scrollables(tester)) {
    final ScrollPosition position = st.position;
    final RenderObject? ro = st.context.findRenderObject();
    final Rect viewport = ro is RenderBox
        ? ro.localToGlobal(Offset.zero) & ro.size
        : Offset.zero & viewSize(tester);
    final double start = position.pixels;
    final Map<String, TapTarget> seen = <String, TapTarget>{};
    final Set<String> oversize = <String>{};
    bool complete = true;
    position.jumpTo(0);
    await tester.pump();
    for (int guard = 0; ; guard++) {
      final Offset shift = position.axis == Axis.vertical
          ? Offset(0, position.pixels)
          : Offset(position.pixels, 0);
      // Nur vollständig sichtbare Knoten: Am Rand schneidet der Scrollbereich
      // das Rechteck ab, und Teilstücke würden als Nachbarn erscheinen. Am
      // Anfang/Ende des Scrollwegs darf ein Ziel den Rand berühren.
      final bool atStart = position.pixels <= 0.5;
      final bool atEnd = position.pixels >= position.maxScrollExtent - 0.5;
      // Feste Zeile im Scrollbereich (`pinned-head`): steht sie oben am
      // Rand, schneidet sie darunter wegscrollenden Inhalt an ihrer
      // Unterkante ab; das Sichtfenster beginnt dann dort.
      final Rect? pinned = probeKeyedRects(
        prefix: 'pinned-head',
      )['pinned-head'];
      final double pinnedBottom =
          pinned != null && pinned.top <= viewport.top + 0.5
          ? pinned.bottom
          : viewport.top;
      final Rect inner = Rect.fromLTRB(
        viewport.left - 0.5,
        math.max(viewport.top, pinnedBottom) + (atStart ? -0.5 : 0.5),
        viewport.right + 0.5,
        viewport.bottom + (atEnd ? 0.5 : -0.5),
      );
      for (final TapTarget t in tapTargets(
        tester,
      ).where((TapTarget t) => t.inScroll)) {
        final bool inside =
            t.rect.left >= inner.left &&
            t.rect.right <= inner.right &&
            t.rect.top >= inner.top &&
            t.rect.bottom <= inner.bottom;
        if (inside) {
          final Rect c = t.rect.shift(shift);
          final String key =
              '${t.label}|${c.left.round()}|${c.top.round()}|${c.width.round()}|${c.height.round()}';
          seen.putIfAbsent(
            key,
            () => TapTarget(
              t.label,
              c,
              t.isTextField,
              false,
              true,
              isRouteNode: t.isRouteNode,
            ),
          );
        } else if (t.rect.overlaps(viewport) &&
            t.rect.top <= math.max(viewport.top, pinnedBottom) + 0.5 &&
            t.rect.bottom >= viewport.bottom - 0.5) {
          // Angeschnitten und überdeckt den ganzen Bereich: höher als er.
          // Ausnahme (eng, Frage-Seite L5): ein Eingabefeld **mit Zeilenobergrenze**
          // (`maxLines` gesetzt, `growLines`, bis 6 Zeilen, danach scrollt der
          // Text im Feld). Sein Semantik-Rechteck trägt den ganzen Text, die
          // sichtbare Fläche ist aber begrenzt. Felder ohne Obergrenze
          // (`maxLines: null`) bleiben ein Befund, wenn sie höher als der
          // Bereich sind.
          if (!(t.isTextField && _isLineCappedField(tester, t.rect))) {
            oversize.add(t.label);
          }
        }
      }
      final double max = position.maxScrollExtent;
      if (position.pixels >= max - 0.5) break;
      if (guard > 400) {
        complete = false;
        break;
      }
      final double step = (position.viewportDimension * 0.25).clamp(1, 1e9);
      position.jumpTo((position.pixels + step).clamp(0, max));
      await tester.pump();
    }
    final double reachedMax = position.pixels;
    position.jumpTo(start);
    await tester.pump();
    scans.add(
      ScrollScan(
        position,
        ro,
        viewport,
        seen.values.toList(),
        complete,
        oversize.toList(),
        reachedMax,
      ),
    );
  }
  return scans;
}

/// Gehört das Ziel zu einem gescannten Bereich? Im Sichtfenster ja; ein
/// vorgebautes Ziel außerhalb davon (Cache-Bereich) über die Spalte des
/// Bereichs.
bool _inAnyViewport(TapTarget t, Iterable<ScrollScan> scans) => scans.any(
  (ScrollScan s) =>
      s.viewport.inflate(0.5).overlaps(t.rect) ||
      (t.rect.left < s.viewport.right + 0.5 &&
          t.rect.right > s.viewport.left - 0.5 &&
          (t.rect.top >= s.viewport.bottom || t.rect.bottom <= s.viewport.top)),
);

List<Finding> _scanProblems(Iterable<ScrollScan> scans) => <Finding>[
  for (final ScrollScan s in scans) ...<Finding>[
    if (!s.complete)
      const Finding(
        'Scrollweg vollständig',
        'Scrollbereich nicht vollständig durchlaufen (Endlosliste?)',
      ),
    for (final String l in s.oversize)
      Finding(
        'Ziel nicht vollständig sichtbar',
        '"$l" ist höher als sein Scrollbereich und passt nie ganz ins Sichtfenster',
      ),
  ],
];

bool _contains(Rect a, Rect b) =>
    a.inflate(0.5).contains(b.topLeft) &&
    a.inflate(0.5).contains(b.bottomRight);

double _rectDistance(Rect a, Rect b) {
  final double dx = <double>[
    a.left - b.right,
    b.left - a.right,
    0,
  ].reduce((double x, double y) => x > y ? x : y);
  final double dy = <double>[
    a.top - b.bottom,
    b.top - a.bottom,
    0,
  ].reduce((double x, double y) => x > y ? x : y);
  if (dx == 0) return dy;
  if (dy == 0) return dx;
  return Offset(dx, dy).distance;
}

// ---------------------------------------------------------------------------
// M-Layout
// ---------------------------------------------------------------------------

/// Layout-Exceptions (Overflow, Constraint-Fehler) seit dem letzten Aufruf.
List<Finding> takeLayoutExceptions(WidgetTester tester) {
  final List<Finding> out = <Finding>[];
  Object? e;
  while ((e = tester.takeException()) != null) {
    out.add(Finding('Exception', e.toString().split('\n').first));
  }
  return out;
}

/// Führt [body] mit allen vertikalen Scrollbereichen am Anfang (Scrollstand 0)
/// aus und stellt die Scrollstände danach wieder her. Ruhelage-Prüfungen
/// (Zielgröße, Abstand zu festen Elementen) gelten für den Anfangszustand: ein
/// Szenario mit fokussiertem Feld steht gescrollt, und Inhalt, der dabei unter
/// dem Kopf angeschnitten wird, ist kein Verstoß.
Future<T> atScrollStart<T>(
  WidgetTester tester,
  FutureOr<T> Function() body,
) async {
  final List<(ScrollPosition, double)> saved = <(ScrollPosition, double)>[
    for (final ScrollableState st in _scrollables(tester))
      (st.position, st.position.pixels),
  ];
  final bool moved = saved.any(((ScrollPosition, double) e) => e.$2 > 0.5);
  if (moved) {
    for (final (ScrollPosition p, double _) in saved) {
      p.jumpTo(0);
    }
    await tester.pump();
  }
  try {
    return await body();
  } finally {
    if (moved) {
      for (final (ScrollPosition p, double pixels) in saved) {
        p.jumpTo(pixels);
      }
      await tester.pump();
    }
  }
}

/// Tap-Ziele ≥ 48 × 48 dp: Flutter-Leitlinie `androidTapTargetGuideline` für
/// den Anfangszustand der Scrollbereiche ([atScrollStart]) **und** die
/// Rechtecke aller Ziele über den ganzen Scrollweg ([scanAll]), damit auch ein
/// zu kleines Ziel weit unten in einer langen Liste auffällt (R-U3-RR N1).
Future<List<Finding>> checkTapTargetSize(WidgetTester tester) async {
  final Evaluation e = await atScrollStart(
    tester,
    () => androidTapTargetGuideline.evaluate(tester),
  );
  // E-V3-4: Reiter am Rand einer **seitlich scrollenden** Reiterreihe sind
  // teilweise angeschnitten; ihre Meldungen entfallen, solange die Reiterreihe
  // wirklich einen Scrollweg hat. Jede andere Meldung bleibt.
  String reason = e.reason ?? '';
  if (!e.passed && _phaseTabsScroll()) {
    final List<String> blocks = reason.split(RegExp(r'\n(?=SemanticsNode#)'));
    reason = blocks
        .where(
          (String b) => !RegExp(r'label: "[^"]*Reiter \d+ von \d+').hasMatch(b),
        )
        .join('\n')
        .trim();
  }
  final bool failed = !e.passed && reason.contains('SemanticsNode#')
      ? true
      : (!e.passed && !_phaseTabsScroll());
  final List<Finding> out = <Finding>[
    if (failed) Finding('Tap-Ziel ≥ 48 dp', reason),
  ];
  const double min = CuraSize.touchTarget - 0.01;
  for (final ScrollScan scan in await scanAll(tester)) {
    for (final TapTarget t in scan.targets) {
      if (t.label.contains('Reiter ') && _phaseTabsScroll()) continue;
      if (t.rect.width < min || t.rect.height < min) {
        out.add(
          Finding(
            'Tap-Ziel ≥ 48 dp',
            '$t im Scrollweg ist kleiner als 48 × 48 dp '
                '(${t.rect.width.toStringAsFixed(1)} × ${t.rect.height.toStringAsFixed(1)})',
          ),
        );
      }
    }
  }
  return out;
}

/// Kleinster Mittelpunktabstand zweier Routenknoten (E-V3-3, UI-V3-43); ersetzt
/// für genau dieses Paar die Regel „Abstand ≥ 8 dp“.
const double kMinNodeCenterDistance = 32;

/// Befund, wenn zwei Routenknoten näher als [kMinNodeCenterDistance] beieinander
/// liegen (Mittelpunkte); sonst `null`.
Finding? routeNodeDistanceFinding(TapTarget a, TapTarget b) {
  final double d = (a.rect.center - b.rect.center).distance;
  return d < kMinNodeCenterDistance - 0.01
      ? Finding(
          'Knotenabstand ≥ 32 dp',
          '${d.toStringAsFixed(1)} dp zwischen den Mittelpunkten von $a und $b',
        )
      : null;
}

/// Abstand ≥ 8 dp zwischen Tap-Ziel-Rechtecken, paarweise ohne verschachtelte
/// (UI-32). Kategorien: scrollender Inhalt, Overlay, fester Rest. Nur das
/// Paar „scrollender Inhalt gegen Overlay“ entfällt (Inhalt darf darunter
/// laufen, das prüft [checkReachability]); feste Nicht-Overlay-Elemente
/// (Kopf-Buttons) werden gegen den Inhalt in der Ruhelage geprüft (Anfang der
/// Scrollbereiche, [atScrollStart]).
/// Scrollender Inhalt gegeneinander: über den ganzen Scrollweg.
Future<List<Finding>> checkTapTargetGaps(WidgetTester tester) =>
    atScrollStart(tester, () => _checkTapTargetGaps(tester));

/// Sichtfenster vertikaler Scrollbereiche ohne Scrollweg (nicht in Overlays,
/// nicht in überdeckten Routen).
List<Rect> _idleViewports(WidgetTester tester) => <Rect>[
  for (final Element e in find.byType(Scrollable).evaluate())
    if (((e as StatefulElement).state as ScrollableState).position.axis ==
            Axis.vertical &&
        (e.state as ScrollableState).position.maxScrollExtent <= 0.5 &&
        !_insideOverlay(e) &&
        !isBuriedRoute(e) &&
        e.renderObject is RenderBox)
      (e.renderObject! as RenderBox).localToGlobal(Offset.zero) &
          (e.renderObject! as RenderBox).size,
];

Future<List<Finding>> _checkTapTargetGaps(WidgetTester tester) async {
  final List<TapTarget> rest = tapTargets(tester);
  final List<ScrollScan> scans = await scanAll(tester);
  final List<Finding> out = <Finding>[..._scanProblems(scans)];
  void pair(TapTarget a, TapTarget b) {
    if (_contains(a.rect, b.rect) || _contains(b.rect, a.rect)) return;
    if (a.isRouteNode && b.isRouteNode) {
      // E-V3-3: Die Hit-Areas der Routenknoten dürfen sich überlappen, der Tipp
      // geht zum nächsten Mittelpunkt. Dafür gilt der Mittelpunktabstand.
      final Finding? f = routeNodeDistanceFinding(a, b);
      if (f != null) out.add(f);
      return;
    }
    final double gap = _rectDistance(a.rect, b.rect);
    if (gap < CuraSize.minTargetGap - 0.01) {
      out.add(
        Finding(
          'Abstand ≥ 8 dp',
          '${gap.toStringAsFixed(1)} dp zwischen $a und $b',
        ),
      );
    }
  }

  final List<TapTarget> overlay = <TapTarget>[];
  final List<TapTarget> fixed = <TapTarget>[];
  final List<TapTarget> scrollRest = <TapTarget>[];
  for (final TapTarget t in rest) {
    if (t.inScroll) {
      scrollRest.add(t);
    } else if (t.inOverlay) {
      overlay.add(t);
    } else {
      fixed.add(t);
    }
  }
  final List<TapTarget> nonScroll = <TapTarget>[...overlay, ...fixed];
  for (int i = 0; i < nonScroll.length; i++) {
    for (int j = i + 1; j < nonScroll.length; j++) {
      pair(nonScroll[i], nonScroll[j]);
    }
  }
  // Scrollender Inhalt, der nicht ganz im Sichtfenster seines Scrollbereichs
  // liegt, ist dort abgeschnitten oder nicht sichtbar (Dialog: Buttons fest
  // unter dem Scrollbereich; vorgebaute Zeilen außerhalb): kein Abstandsbefund.
  // Nur ganz sichtbarer Inhalt zählt.
  //
  // Ein zweiter Scrollbereich **ohne** Scrollweg (Inhalt kürzer als die
  // Fläche) hat kein Scan-Fenster, sein Inhalt ist aber voll sichtbar: Ein
  // Ziel darin ist nicht abgeschnitten, nur weil ein anderer Bereich Fenster
  // hat (R-AB-6).
  final List<Rect> idle = _idleViewports(tester);
  bool clipped(TapTarget c) =>
      scans.isNotEmpty &&
      !scans.any((ScrollScan sc) => _contains(sc.viewport, c.rect)) &&
      !idle.any((Rect v) => _contains(v, c.rect));
  // Ausnahme: Ein Ziel in einem vertikalen Scrollbereich **mit Restweg**
  // (erreichter Weg − Stand > 0), das eine feste Leiste **unter** ihm
  // (Leistenmitte unter der Zielmitte) anschneidet oder knapp berührt (Abstand < 8 dp), ist in der Ruhelage kein
  // Verstoß: Der Inhalt läuft dort planmäßig unter der Leiste weiter und
  // rückt beim Scrollen frei. Ob am Ende des Weges genug Luft bleibt, prüft
  // [checkScrollEndClearance]. Feste Elemente **über** dem Ziel (Kopf) und
  // Bereiche ohne Restweg bleiben streng: Dort scrollt nichts frei.
  bool freesOnScroll(TapTarget f, TapTarget c) =>
      f.rect.center.dy >= c.rect.center.dy &&
      scans.any(
        (ScrollScan sc) =>
            sc.position.axis == Axis.vertical &&
            _contains(sc.viewport, c.rect) &&
            sc.reachedMax - sc.position.pixels > 0.5,
      );
  for (final TapTarget f in fixed) {
    for (final TapTarget c in scrollRest) {
      if (clipped(c)) continue;
      if (freesOnScroll(f, c) &&
          _rectDistance(f.rect, c.rect) < CuraSize.minTargetGap - 0.01) {
        continue;
      }
      pair(f, c);
    }
  }
  // Jeder Scrollbereich über seinen ganzen Weg; scrollende Ziele außerhalb
  // aller Scan-Fenster (kein Scrollweg) in der Ruhelage.
  final List<List<TapTarget>> groups = <List<TapTarget>>[
    for (final ScrollScan sc in scans) sc.targets,
    scrollRest.where((TapTarget t) => !_inAnyViewport(t, scans)).toList(),
  ];
  for (final List<TapTarget> content in groups) {
    for (int i = 0; i < content.length; i++) {
      for (int j = i + 1; j < content.length; j++) {
        pair(content[i], content[j]);
      }
    }
  }
  return out;
}

/// Am Scrollende (`jumpTo(max)`) endet der unterste Inhalt eines vertikalen
/// Scrollbereichs mindestens [CuraSize.minTargetGap] (8 dp) über der festen
/// Leiste darunter. Inhalt = Tap-Ziele im Scrollbereich. Texte zählen nicht: Ihre
/// Rechtecke sind nicht am Scrollbereich beschnitten (lange Eingabetexte,
/// Kalenderraster) und lieferten Fehlalarme in Dialogen und Sheets. Die
/// Scrollstände werden danach wiederhergestellt.
Future<List<Finding>> checkScrollEndClearance(WidgetTester tester) async {
  final List<Finding> out = <Finding>[];
  for (final ScrollableState st in _scrollables(tester)) {
    final ScrollPosition position = st.position;
    if (position.axis != Axis.vertical) continue;
    final RenderObject? ro = st.context.findRenderObject();
    if (ro is! RenderBox) continue;
    final Rect viewport = ro.localToGlobal(Offset.zero) & ro.size;
    final double start = position.pixels;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    final List<TapTarget> all = tapTargets(tester);
    final List<TapTarget> bars = <TapTarget>[
      for (final TapTarget t in all)
        if (!t.inScroll &&
            !t.inOverlay &&
            !t.inHeader &&
            t.rect.top > viewport.center.dy)
          t,
    ];
    if (bars.isNotEmpty) {
      final List<(String, Rect)> content = <(String, Rect)>[
        for (final TapTarget t in all)
          if (t.inScroll && !t.hidden && _contains(viewport, t.rect))
            (t.label, t.rect),
      ];
      for (final TapTarget b in bars) {
        (String, Rect)? lowest;
        for (final (String, Rect) c in content) {
          final bool above = c.$2.top < b.rect.top;
          final bool sameColumn =
              c.$2.left < b.rect.right && c.$2.right > b.rect.left;
          if (!above || !sameColumn) continue;
          if (lowest == null || c.$2.bottom > lowest.$2.bottom) lowest = c;
        }
        if (lowest == null) continue;
        final double gap = b.rect.top - lowest.$2.bottom;
        if (gap < CuraSize.minTargetGap - 0.01) {
          out.add(
            Finding(
              'Scrollende ≥ 8 dp über der Leiste',
              '${gap.toStringAsFixed(1)} dp zwischen "${lowest.$1}" '
                  '(${lowest.$2}) und $b am Ende des Scrollwegs',
            ),
          );
        }
      }
    }
    position.jumpTo(start);
    await tester.pump();
  }
  return out;
}

/// Schrift ≥ 13 sp und Gewicht ≥ 400 aller Texte (Symbole ausgenommen).
List<Finding> checkTextStyles(TextProbe probe) {
  final List<Finding> out = <Finding>[];
  for (final ProbedText t in probe.texts) {
    if (t.isIcon) continue;
    if (t.sizeSp < 13 || t.weight < 400) {
      out.add(
        Finding(
          'Schrift ≥ 13 sp, Gewicht ≥ 400',
          '"${t.text}": ${t.sizeSp} sp, Gewicht ${t.weight}',
        ),
      );
    }
  }
  return out;
}

/// Primärbutton ([PreviewKeys.primary]) vollständig sichtbar und antippbar.
/// Es zählt nur der Primärbutton der **obersten** Route: unter einem Sheet oder
/// Dialog liegt „Training starten“ abgedunkelt unter dem Scrim.
///
/// Heute A: Bis `Scenario.primaryBarBelowScale` (130 %) steht der Knopf mit dem
/// Marker fest in der Startleiste und muss da, sichtbar und antippbar sein; ab
/// dieser Skalierung liegt er im Scrollinhalt, trägt den Marker nicht, und seine
/// Erreichbarkeit prüft [checkReachability] (UI-V3-23, Brief 9).
List<Finding> checkPrimary(
  WidgetTester tester,
  Scenario scenario, {
  double scale = 1,
}) {
  final Finder f = find.byElementPredicate(
    (Element e) => e.widget.key == PreviewKeys.primary && !isBuriedRoute(e),
  );
  final double? from = scenario.primaryBarBelowScale;
  final bool expected =
      scenario.expectsPrimary && (from == null || scale < from);
  if (f.evaluate().isEmpty) {
    return expected
        ? const <Finding>[Finding('Primärbutton', 'Marker fehlt im Baum')]
        : const <Finding>[];
  }
  final Rect r = tester.getRect(f.first);
  final Rect view = Offset.zero & viewSize(tester);
  final List<Finding> out = <Finding>[];
  if (!_contains(view, r)) {
    out.add(Finding('Primärbutton sichtbar', '$r liegt nicht ganz in $view'));
  }
  if (f.hitTestable().evaluate().isEmpty) {
    out.add(
      const Finding(
        'Primärbutton antippbar',
        'Hit-Test am Mittelpunkt trifft ihn nicht',
      ),
    );
  }
  return out;
}

/// Marker der Leiste: Setzt das Szenario `expectsNav`, ist ein fehlender Marker
/// `overlay:nav` ein harter Befund (kein stilles Überspringen, R-U2 MAJOR-3).
/// Seit V3-8 gibt es keinen Manny-Knopf und keine Button-Gruppe mehr; die Zonen
/// über der Leiste sind frei, und das Overlay der Leiste ist das einzige
/// Dauer-Overlay unten (Heute zusätzlich die Startleiste, siehe
/// [checkTodayRow]).
List<Finding> checkNavMarker(WidgetTester tester, Scenario scenario) {
  final Map<String, Rect> o = overlayRects();
  final List<Finding> out = <Finding>[];
  if (scenario.expectsNav && o['nav'] == null) {
    out.add(
      const Finding('Marker fehlt', 'overlay:nav (Szenario erwartet die Nav)'),
    );
  }
  final Rect? nav = o['nav'];
  if (nav != null) {
    final Rect screen = Offset.zero & viewSize(tester);
    if (!_contains(screen, nav)) {
      out.add(Finding('Leiste sichtbar', '$nav nicht ganz in $screen'));
    }
  }
  return out;
}

/// Startleiste auf Heute A (UI-V3-23, Brief 7.2, 9): Bis 130 % Schrift steht der
/// Knopf fest in der Leiste `overlay:primary-row` **bündig über der Leiste**
/// (Unterkante der Reihe = Oberkante der Nav); der Knopf füllt die Reihe bis auf
/// die Seitenränder (16 dp) und sitzt 8 dp über deren Unterkante; eine Snackbar
/// steht 12 dp über der Oberkante der Reihe. Ab 130 % gibt es die Reihe nicht
/// (der Knopf liegt im Scrollinhalt, ihn prüft [checkReachability]). Gilt nur,
/// wenn die Reihe im Baum steht.
List<Finding> checkTodayRow(WidgetTester tester, Scenario scenario) {
  final Map<String, Rect> o = overlayRects();
  final Rect? row = o['primary-row'];
  final Rect? nav = o['nav'];
  // Ohne Leiste ist es nicht die Startleiste von Heute (das Onboarding nutzt den
  // Marker für seine Fußleiste).
  if (row == null || nav == null) return const <Finding>[];
  final List<Finding> out = <Finding>[];
  const double tol = 0.6;
  if ((row.bottom - nav.top).abs() > tol) {
    out.add(
      Finding(
        'Startleiste bündig über der Leiste',
        'Unterkante der Reihe ${row.bottom.toStringAsFixed(1)} statt '
            'Oberkante der Leiste ${nav.top.toStringAsFixed(1)}',
      ),
    );
  }
  final Finder primary = find.byElementPredicate(
    (Element e) => e.widget.key == PreviewKeys.primary && !isBuriedRoute(e),
  );
  if (primary.evaluate().isNotEmpty) {
    final Rect p = tester.getRect(primary.first);
    if ((p.left - (row.left + CuraSpace.pageMargin)).abs() > tol ||
        (p.right - (row.right - CuraSpace.pageMargin)).abs() > tol) {
      out.add(
        Finding('Startknopf füllt die Reihe (Seitenrand 16 dp)', '$p in $row'),
      );
    }
    if ((row.bottom - CuraSpace.s2 - p.bottom).abs() > tol) {
      out.add(
        Finding(
          'Startknopf 8 dp über der Unterkante der Reihe',
          '${(row.bottom - p.bottom).toStringAsFixed(1)} dp',
        ),
      );
    }
  }
  final Rect? snackbar = o['snackbar'];
  if (snackbar != null && !isBuriedSnackbar(tester)) {
    final double above = row.top - snackbar.bottom;
    if ((above - CuraSpace.snackbarGap).abs() > tol) {
      out.add(
        Finding(
          'Snackbar 12 dp über der Reihe',
          '${above.toStringAsFixed(1)} dp zwischen $snackbar und der Reihe $row',
        ),
      );
    }
  }
  return out;
}

/// Die Snackbar-Leiste liegt in einer überdeckten Route (kein Befund-Fall).
bool isBuriedSnackbar(WidgetTester tester) {
  final Element? bar = find
      .descendant(
        of: find.byType(SnackbarHost),
        matching: find.byType(CuraSnackbar),
      )
      .evaluate()
      .firstOrNull;
  return bar != null && isBuriedRoute(bar);
}

/// Mindest-Sichtfläche zwischen Kopf und den Overlays über volle Breite
/// (Nav, Primärbutton-Reihe, Snackbar) ≥ 120 dp. **Richtwert** (Plan 12.2).
/// Fehlt der Kopf-Marker bei `expectsHeader`, ist das ein harter Befund.
List<Finding> checkVisibleArea(WidgetTester tester, Scenario scenario) {
  final Rect? header = headerRect();
  // Kopf in der Scrollfläche (Onboarding bei großer Schrift oder geringer
  // Höhe, Marker `scroll-header`): erfüllt die Erwartung; die Sichtfläche
  // beginnt dann am oberen Rand.
  final bool scrollHeader = probeKeyedRects(prefix: 'scroll-header').isNotEmpty;
  // Der Spielplan lässt die Tafel mitscrollen (`along`) und hält nur die
  // Spaltenköpfe fest (`pinned-head`). Nur wenn die Tafel weggescrollt ist
  // (Scrollstand > 0, Zeile oben am Scrollbereich festgehalten), steht kein
  // Kopf im Baum; die Sichtfläche beginnt dann an `pinned-head.bottom`. Ein
  // fehlender `header` ohne weggescrollte Tafel bleibt ein Befund.
  double? pinnedBottom;
  final Rect? pinned = probeKeyedRects(prefix: 'pinned-head')['pinned-head'];
  final Rect? scrollArea = probeKeyedRects(prefix: 'scroll')['scroll'];
  if (pinned != null && scrollArea != null) {
    final Finder sc = find.descendant(
      of: find.byKey(const ValueKey<String>('scroll')),
      matching: find.byType(Scrollable),
    );
    final bool scrolledAway =
        sc.evaluate().isNotEmpty &&
        (sc.evaluate().first as StatefulElement).state is ScrollableState &&
        ((sc.evaluate().first as StatefulElement).state as ScrollableState)
                .position
                .pixels >
            0.5;
    if (scrolledAway && pinned.top <= scrollArea.top + 0.5) {
      pinnedBottom = pinned.bottom;
    }
  }
  if (header == null && !scrollHeader && pinnedBottom == null) {
    return scenario.expectsHeader
        ? const <Finding>[
            Finding('Marker fehlt', 'header (Szenario erwartet den Kopf)'),
          ]
        : const <Finding>[];
  }
  final Size view = viewSize(tester);
  double top = view.height;
  for (final Rect r in overlayRects().values) {
    if (r.width >= view.width * 0.6 && r.top < top) top = r.top;
  }
  final double free = top - (header?.bottom ?? pinnedBottom ?? 0);
  return free >= 120
      ? const <Finding>[]
      : <Finding>[
          Finding(
            'Sichtfläche ≥ 120 dp (Richtwert)',
            '${free.toStringAsFixed(0)} dp zwischen Kopf und Overlays',
            advisory: true,
          ),
        ];
}

/// Das fokussierte Textfeld ist sichtbar (A-U3 B1): ganz auf dem Bildschirm,
/// unter dem festen Kopf, von keinem Overlay (Tastatur, Weiter-Leiste,
/// Snackbar) verdeckt. Ein Tastatur-Szenario ([Scenario.keyboard]) muss ein
/// fokussiertes Feld haben; sonst fiele die Prüfung still weg.
List<Finding> checkFocusedField(WidgetTester tester, Scenario scenario) {
  final BuildContext? focus = FocusManager.instance.primaryFocus?.context;
  Element? field;
  if (focus is Element) {
    if (focus.widget is EditableText) field = focus;
    focus.visitAncestorElements((Element a) {
      if (field == null && a.widget is EditableText) field = a;
      return field == null;
    });
  }
  final Element? editable = field;
  if (editable == null) {
    return scenario.keyboard
        ? const <Finding>[
            Finding(
              'Fokusfeld',
              'Tastatur-Szenario ohne fokussiertes Textfeld (Skript prüfen)',
            ),
          ]
        : const <Finding>[];
  }
  // Ganzes Feld (Rahmen) statt nur der Textzeile, soweit es ein `InputField`
  // bzw. `CuraTextField` gibt.
  Element target = editable;
  editable.visitAncestorElements((Element a) {
    if (a.widget is CuraTextField || a.widget is InputField) {
      target = a;
      return false;
    }
    return true;
  });
  final RenderObject? ro = target.renderObject;
  if (ro is! RenderBox || !ro.attached || !ro.hasSize) {
    return const <Finding>[
      Finding('Fokusfeld', 'Das fokussierte Feld hat keine Größe'),
    ];
  }
  final Rect r = ro.localToGlobal(Offset.zero) & ro.size;
  return FreeZone(tester).free(r)
      ? const <Finding>[]
      : <Finding>[
          Finding(
            'Fokusfeld sichtbar',
            'fokussiertes Feld $r ist verdeckt, abgeschnitten oder außerhalb '
                '(Kopf/Overlays/Tastatur)',
          ),
        ];
}

/// Freie Fläche des Bildschirms: ganz auf dem Bildschirm, unter dem festen
/// Kopf und von keinem Overlay verdeckt. Overlays werden in der Ruhelage
/// gelesen; ein Overlay-Marker **innerhalb** eines Scrollbereichs (läuft mit
/// dem Inhalt) wird je Scanposition nicht neu gelesen. Das ist eine bekannte
/// Grenze (R-U3 MINOR-2): sie betrifft Overlays in lazy Listen außerhalb des
/// Sichtfensters (z. B. künftige Knotenhinweise, U3a); dort braucht ein
/// Szenario sein Overlay als festes Overlay über der Liste.
class FreeZone {
  FreeZone(WidgetTester tester, {Set<String> ignoring = const <String>{}})
    : screen = Offset.zero & viewSize(tester),
      header = headerRect(),
      overlays = <Rect>[
        for (final MapEntry<String, Rect> e in overlayRects().entries)
          if (!ignoring.contains(e.key)) e.value,
      ];

  final Rect screen;
  final Rect? header;
  final List<Rect> overlays;

  bool _clearOfOverlays(Rect r) =>
      !overlays.any((Rect ov) => ov.overlaps(r.deflate(0.5)));

  bool free(Rect r) {
    if (!_contains(screen, r)) return false;
    final Rect? h = header;
    if (h != null && r.top < h.bottom - 0.5) return false;
    return _clearOfOverlays(r);
  }

  /// Feste Bedienelemente **im** Kopf (Zurück-Pfeil, „Deine Daten“) gehören
  /// zum Kopf selbst und liegen nicht „unter“ ihm: sie müssen auf dem
  /// Bildschirm liegen und dürfen von keinem Overlay überdeckt sein.
  bool freeInHeader(Rect r) => _contains(screen, r) && _clearOfOverlays(r);
}

/// Overlays, die der Pfad beim Scrollen durch den Nutzer schließt (Blase,
/// `NodeHint`; Marker `overlay:bubble`, `overlay:hint`).
const Set<String> kDismissedOnScroll = <String>{'bubble', 'hint'};

/// Vorübergehende Overlays: Die Snackbar schließt sich selbst (höchstens 8 s,
/// `SnackbarTokens.long`), sie lässt sich wegwischen, und sie ist nie das
/// einzige Mittel zum Weiterkommen. **Scrollender Inhalt** darf unter ihr
/// liegen: Er bleibt nach dem Schließen erreichbar, und die Prüfung rechnet
/// ihn ohne die Snackbar. Feste Bedienelemente (Startleiste, Leiste, Kopf) darf
/// sie nie überdecken: für sie zählt die Snackbar weiter. (V3-8: bei 200 % und
/// 320 × 568 ist die Snackbar „Gespeicherte Daten unlesbar“ 252 dp hoch und
/// lässt in der Look-Auswahl für die 240 dp hohe Wahlkarte keinen freien
/// Platz, solange sie steht; das war ein Messartefakt der Strenge, kein
/// Mangel.)
const Set<String> kTransientOverlays = <String>{'snackbar'};

/// Inhalt nach Scrollen erreichbar (UI-31 neu, UI-88): jedes Tap-Ziel des
/// Inhalts lässt sich in eine Lage scrollen, in der es vollständig sichtbar,
/// unter dem Kopf und von keinem Overlay verdeckt ist. Der Scrollweg wird
/// ganz durchlaufen ([scanAll]), damit auch lazy gebaute Listen zählen, und
/// mit dem dabei **erreichten** Maximum gerechnet. Feste Ziele außerhalb von
/// Overlays müssen in der Ruhelage frei liegen. Zugehörigkeit zu Overlay und
/// Kopf folgt dem Element-Baum ([TapTarget.inOverlay], [TapTarget.inHeader]):
/// ein Ziel, das nur geometrisch unter einem Overlay liegt, ist ein Befund.
/// Reiter der Eisberg-Reiterreihe außerhalb des Bildschirms (E-V3-4): Sie sind
/// durch seitliches Scrollen der Reiterreihe erreichbar (ab 5 Phasen). Das gilt
/// nur, wenn eine `PhaseTabs` wirklich einen Scrollweg hat; sonst bleibt der
/// Reiter ein Befund.
bool _offscreenTabReachableBySideScroll(
  WidgetTester tester,
  TapTarget t,
  bool tabsScroll,
) {
  if (!tabsScroll || !t.label.contains('Reiter ')) return false;
  final Size v = viewSize(tester);
  return t.rect.left < 0 || t.rect.right > v.width;
}

/// Hat eine `PhaseTabs` einen horizontalen Scrollweg?
bool _phaseTabsScroll() {
  for (final Element e in find.byType(Scrollable).evaluate()) {
    final Scrollable w = e.widget as Scrollable;
    if (w.axis != Axis.horizontal) continue;
    bool inTabs = false;
    e.visitAncestorElements((Element a) {
      if (a.widget is PhaseTabs) {
        inTabs = true;
        return false;
      }
      return true;
    });
    if (!inTabs) continue;
    final ScrollableState st = (e as StatefulElement).state as ScrollableState;
    if (st.position.maxScrollExtent > 0) return true;
  }
  return false;
}

Future<List<Finding>> checkReachability(WidgetTester tester) async {
  final bool tabsScroll = _phaseTabsScroll();
  final FreeZone zone = FreeZone(tester);
  final bool Function(Rect) free = zone.free;
  // Blase und `NodeHint` des Pfads schließen, sobald der **Nutzer** scrollt
  // (UI-23, UI-62; Test: `UserScrollNotification` schließt beide): in jeder
  // Lage **außer der Ruhelage** stehen sie beim Erreichen eines Ziels nicht
  // mehr im Weg. In der Ruhelage (dem Scrollstand des Szenarios) zählen sie
  // weiter, ebenso beim Hit-Test: ein Ziel, das dort dauerhaft unter ihnen
  // liegt, ist ein Befund (R-AB-3). Ohne die Ausnahme wäre eine 96 dp hohe
  // Marke (320 × 568) bei offener Blase nie „frei“ (Fenster zwischen Kopf,
  // Blase und Gruppe nur 71 und 79 dp).
  final FreeZone scrollingZone = FreeZone(
    tester,
    ignoring: <String>{...kDismissedOnScroll, ...kTransientOverlays},
  );
  final bool Function(Rect) freeWhileScrolling = scrollingZone.free;
  // Scrollender Inhalt in der Ruhelage: ohne die vorübergehenden Overlays.
  final bool Function(Rect) freeContentAtRest = FreeZone(
    tester,
    ignoring: kTransientOverlays,
  ).free;
  final List<Rect> dismissible = <Rect>[
    for (final MapEntry<String, Rect> e in overlayRects().entries)
      if (kDismissedOnScroll.contains(e.key)) e.value,
  ];
  final List<Rect> transient = <Rect>[
    for (final MapEntry<String, Rect> e in overlayRects().entries)
      if (kTransientOverlays.contains(e.key)) e.value,
  ];
  final List<Finding> out = <Finding>[];

  final List<TapTarget> rest = tapTargets(tester);
  for (final TapTarget t in rest.where(
    (TapTarget t) => !t.inScroll && !t.inOverlay,
  )) {
    if (!(t.inHeader ? zone.freeInHeader(t.rect) : free(t.rect))) {
      out.add(
        Finding(
          'Inhalt erreichbar',
          '$t ist in der Ruhelage verdeckt oder außerhalb',
        ),
      );
    }
  }

  final List<ScrollScan> scans = await scanAll(tester);
  out.addAll(_scanProblems(scans));
  // Scrollende Ziele ohne eigenes Scan-Fenster (kein Scrollweg): Ruhelage.
  for (final TapTarget t in rest.where(
    (TapTarget t) => t.inScroll && !_inAnyViewport(t, scans),
  )) {
    if (_offscreenTabReachableBySideScroll(tester, t, tabsScroll)) continue;
    if (!freeContentAtRest(t.rect)) {
      out.add(
        Finding(
          'Inhalt erreichbar',
          '$t ist in der Ruhelage verdeckt oder außerhalb',
        ),
      );
    }
  }

  for (final ScrollScan scan in scans) {
    final ScrollPosition position = scan.position;
    final double start = position.pixels;
    final double max = scan.reachedMax;
    final RenderObject? sr = scan.renderObject;
    for (final TapTarget t in scan.targets) {
      if (_offscreenTabReachableBySideScroll(tester, t, tabsScroll)) continue;
      // Frei von Kopf und Overlays **und** ganz im Sichtfenster des
      // Scrollbereichs: Ein Dialog hat feste Buttons unter seinem Scrollbereich,
      // die kein Overlay-Marker sind; Inhalt dahinter ist abgeschnitten.
      bool atRest(double offset) => (offset - start).abs() <= 0.5;
      bool reachable(double offset) {
        final Rect r = t.rect.shift(-scan.shiftFor(offset));
        // Ruhelage: Blase und Hinweis zählen; sonst sind sie weggescrollt.
        final bool clear = atRest(offset)
            ? freeContentAtRest(r)
            : freeWhileScrolling(r);
        return clear && _contains(scan.viewport, r);
      }

      double? hit;
      if (reachable(start)) hit = start;
      for (
        double offset = 0;
        hit == null && offset <= max + 0.001;
        offset += 2
      ) {
        if (reachable(offset)) {
          hit = offset;
        }
      }
      if (hit == null && max > 0 && reachable(max)) {
        hit = max;
      }
      if (hit == null) {
        out.add(
          Finding(
            'Inhalt erreichbar',
            '$t lässt sich nicht frei von Kopf/Overlays scrollen (Scrollweg 0 … ${max.toStringAsFixed(0)} dp)',
          ),
        );
        continue;
      }
      // Gegenprobe mit echtem Hit-Test an der gefundenen Lage.
      position.jumpTo(hit);
      await tester.pump();
      final Offset center = t.rect.center - scan.shiftFor(position.pixels);
      // Liegt das Ziel in einer gescrollten Lage unter Blase oder Hinweis, die
      // beim Nutzerscrollen schließen, trifft der Test nur das Overlay: das
      // Ziel selbst ist frei. In der Ruhelage gilt das nicht (R-AB-3).
      final bool underDismissible =
          (!atRest(hit) && dismissible.any((Rect r) => r.contains(center))) ||
          transient.any((Rect r) => r.contains(center));
      final HitTestResult result = tester.hitTestOnBinding(center);
      bool onContent = false;
      if (sr == null) {
        out.add(
          const Finding(
            'Inhalt erreichbar',
            'Hit-Test-Gegenprobe nicht möglich: Scrollbereich ohne RenderObject',
          ),
        );
      } else {
        for (final HitTestEntry e in result.path) {
          RenderObject? p = e.target is RenderObject
              ? e.target as RenderObject
              : null;
          while (p != null) {
            if (p == sr) {
              onContent = true;
              break;
            }
            p = p.parent;
          }
          if (onContent) break;
        }
        if (!onContent && !underDismissible) {
          out.add(
            Finding(
              'Inhalt erreichbar',
              '$t: Hit-Test in Lage ${hit.toStringAsFixed(0)} trifft den Inhalt nicht',
            ),
          );
        }
      }
    }
    position.jumpTo(start);
    await tester.pump();
  }
  return out;
}

/// Die Seite scrollt nie seitlich (UI-V3-47a, Brief 9: kein horizontales
/// Scrollen). Ausnahmen **nur** am Eisberg (E-V3-4): die Reiterreihe `PhaseTabs`
/// (scrollt ab fünf Phasen) und das `PageView` der Phasenseiten (Wischen
/// zwischen den Phasen, nie der einzige Weg) sowie der Scrollbereich einer
/// einzeiligen Texteingabe (`EditableText`). Jeder andere horizontale
/// Scrollbereich ist ein Befund.
List<Finding> checkNoPageHorizontalScroll(WidgetTester tester) {
  final List<Finding> out = <Finding>[];
  for (final Element e in find.byType(Scrollable).evaluate()) {
    if (isBuriedRoute(e)) continue;
    final Scrollable w = e.widget as Scrollable;
    if (w.axis != Axis.horizontal) continue;
    bool allowed = false;
    e.visitAncestorElements((Element a) {
      if (a.widget is PhaseTabs ||
          a.widget is PageView ||
          a.widget is EditableText) {
        allowed = true;
        return false;
      }
      return true;
    });
    if (!allowed) {
      out.add(
        const Finding(
          'kein seitliches Scrollen',
          'horizontaler Scrollbereich außerhalb der Reiterreihe (PhaseTabs) '
              'und der Phasenseiten (PageView)',
        ),
      );
    }
  }
  return out;
}

/// Kein `BackdropFilter` im Baum (UI-V3-4, Konvention 2).
List<Finding> checkNoBackdrop(WidgetTester tester) {
  final int n = activeBackdrops().evaluate().length;
  return n == 0
      ? const <Finding>[]
      : <Finding>[Finding('kein BackdropFilter', '$n im Baum')];
}

/// Der Chat-Fuß belegt höchstens diesen Anteil der Höhe (Ergänzung 2, 3.2).
const double kChatFooterMaxFraction = 0.4;

/// Chat-Fuß ≤ 40 % der Höhe (Ergänzung 2, 3.2). Fehlt der Marker bei
/// `expectsChatFooter`, ist das ein harter Befund.
List<Finding> checkChatFooter(WidgetTester tester, Scenario scenario) {
  final Rect? footer = overlayRects()['chat-footer'];
  if (footer == null) {
    return scenario.expectsChatFooter
        ? const <Finding>[
            Finding(
              'Marker fehlt',
              'overlay:chat-footer (Szenario erwartet den Chat-Fuß)',
            ),
          ]
        : const <Finding>[];
  }
  final double limit = viewSize(tester).height * kChatFooterMaxFraction;
  return footer.height <= limit + 0.5
      ? const <Finding>[]
      : <Finding>[
          Finding(
            'Chat-Fuß ≤ 40 %',
            '${footer.height.toStringAsFixed(0)} dp > ${limit.toStringAsFixed(0)} dp',
          ),
        ];
}

/// Der Text je Farbe eines `TextSpan`-Baums in der Reihenfolge des ersten
/// Auftretens, wie ihn `text_probe.dart` je Farbe bildet.
List<String> _colorTexts(InlineSpan root) {
  final List<Color?> colors = <Color?>[];
  final List<StringBuffer> texts = <StringBuffer>[];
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
        i = colors.length - 1;
      }
      texts[i].write(span.text);
    }
    if (span is TextSpan) {
      for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
        visit(child, style);
      }
    }
  }

  visit(root, null);
  return <String>[for (final StringBuffer b in texts) b.toString()];
}

/// Eine leere oder unvollständige Sonde ist nie grün (L1K). Gegenprobe mit einem
/// unabhängigen Zähler: Jeder auf der Bühne gebaute, nicht leere `RichText`
/// (`find.byType`, kennt Offstage und inaktive `IndexedStack`-Ziele) muss in der
/// Sonde stehen. Fängt eine Sonde, die (wie vor L1K im IndexedStack-Zweig) den
/// sichtbaren Teilbaum verfehlt und deshalb Texte nicht prüft. Szenarien ohne
/// jeden Text (reine Symbol-Tafeln) bestehen mit ihren Symbolen.
List<Finding> checkProbeNotEmpty(WidgetTester tester, TextProbe probe) {
  // Mengenabgleich (Multimenge): erwartet ⊆ gefunden. Gleiche Anzahl bei
  // anderen Texten fällt so auf.
  final Map<String, int> missing = <String, int>{};
  int expected = 0;
  for (final Element e in find.byType(RichText).evaluate()) {
    final RenderObject? r = e.renderObject;
    if (r is! RenderParagraph || !r.attached || !r.hasSize) continue;
    final String plain = r.text.toPlainText(includePlaceholders: false);
    if (plain.trim().isEmpty) continue;
    // Mehrfarbige `TextSpan`s liefert die Sonde je Farbe (R-V3 MINOR-3):
    // erwartet werden dann die Farbtexte, nicht der ganze Satz (F2-7e: Zahlen
    // in `text1`, Einheit in `text2`).
    final List<String> parts = _colorTexts(r.text);
    expected++;
    for (final String part in parts.length > 1 ? parts : <String>[plain]) {
      missing[part] = (missing[part] ?? 0) + 1;
    }
  }
  for (final ProbedText t in probe.texts) {
    final int? n = missing[t.text];
    if (n == null) continue;
    if (n <= 1) {
      missing.remove(t.text);
    } else {
      missing[t.text] = n - 1;
    }
  }
  final int found = probe.texts.length;
  final int missingCount = missing.values.fold(0, (int a, int b) => a + b);
  String quoted(String t) {
    final String one = t.replaceAll('\n', ' ');
    return '"${one.length > 40 ? '${one.substring(0, 40)}…' : one}"';
  }

  return <Finding>[
    if (found == 0 && expected > 0)
      Finding(
        'Sonde leer',
        'Kein Text gefunden, obwohl $expected im Baum stehen: Die '
            'Textprüfungen liefen leer.',
      ),
    if (missingCount > 0)
      Finding(
        'Sonde unvollständig',
        '${expected - missingCount} von $expected Texten im Baum in der '
            'Sonde; es fehlen: ${missing.keys.map(quoted).join(', ')}',
      ),
  ];
}

/// Mindestkontrast eines Textes (WCAG 2.x, Brief v3 3.1, UI-V3-2): 4,5:1;
/// „großer Text“ nach WCAG 1.4.3 (ab 24 sp, ab 18,66 sp mit Gewicht 700) und
/// Symbole 3:1. Gemessen wird mit der **unskalierten** Schriftgröße (strenger
/// als die gezeigte Größe).
double requiredContrast(ProbedText t) {
  // Inaktive Bedienelemente nimmt WCAG 1.4.3 aus; verlangt werden 3:1.
  if (t.isIcon || t.inactive) return 3;
  final bool large = t.sizeSp >= 24 || (t.sizeSp >= 18.66 && t.weight >= 700);
  return large ? 3 : 4.5;
}

/// Textkontrast aus exakten Paaren (V3-8): Für jeden Text liefert die Sonde die
/// **Textfarbe** und die **Farbe des deckenden Untergrunds** aus dem Baum
/// (nächste Fläche über dem Text; halbtransparente Füllungen sind über dem
/// Untergrund darunter komponiert). Der Kontrast ist das echte Paar, nicht der
/// Pixelwert aus einem Bild: `textContrastGuideline` zählt bei dünner Schrift
/// Kantenpixel als Farbe und meldet für Paare über 18:1 fälschlich 1,5:1 bis
/// 2,3:1; das ersetzt diese Prüfung (Messfehler der Leitlinie, V3-3 bis V3-6).
///
/// Halbtransparente Schrift (Farb-Alpha oder `Opacity`-Vorfahren) wird über den
/// Untergrund komponiert und dann gemessen (MINOR-3); mehrfarbige `TextSpan`s
/// misst die Sonde je Farbe. Zusätzlich gemessen werden **Symbole** (`CuraIcon`)
/// und **Bedienränder** (Rahmen in `control`) mit 3:1 (MINOR-1, UI-V3-7).
///
/// Inaktive Bedienelemente („Speichern“ vor der ersten Änderung: `CuraPressable`
/// ohne `onPressed`) nimmt WCAG 1.4.3 aus; für sie gelten 3:1 statt 4,5:1.
/// Ausgenommen sind Texte unter einer anderen Route oder außerhalb des
/// Bildschirms, Texte ohne bekannte Farbe (vollständig transparent) und Texte
/// direkt auf einem Bild oder Himmel ([TextGround.image], Eisberg-Szene): deren
/// Paare sichern die Token-Tests (`test/path/iceberg_contrast_test.dart`) und die
/// Pixelmessung von `shoot.mjs` im Browser.
List<Finding> checkTextContrast(TextProbe probe) {
  final List<Finding> out = <Finding>[];
  String hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  // Farbe mit Alpha und Vorfahren-Opacity über den Untergrund legen.
  Color shown(Color c, double opacity, Color ground) =>
      compose(c.withValues(alpha: c.a * opacity), ground);
  for (final ProbedText t in probe.texts) {
    if (!t.onScreen || t.ground != TextGround.opaque) continue;
    // Deckkraft 0: unsichtbar (z. B. Platzhalter, solange das Feld Text hat).
    if (t.color.a <= 0 || t.opacity <= 0) continue;
    final Color ground = t.groundColor!;
    final Color fg = shown(t.color, t.opacity, ground);
    final double ratio = contrastRatio(fg, ground);
    final double min = requiredContrast(t);
    if (ratio < min) {
      out.add(
        Finding(
          'Kontrast Text/Untergrund',
          '${t.isIcon ? 'Symbol' : '"${t.text}"'} ${ratio.toStringAsFixed(2)}:1 '
              '< $min:1 (${hex(fg)} auf ${hex(ground)}, '
              '${t.sizeSp} sp/${t.weight})',
        ),
      );
    }
  }
  for (final ProbedMark m in probe.marks) {
    if (!m.onScreen || m.ground != TextGround.opaque) continue;
    if (m.color.a <= 0 || m.opacity <= 0) continue;
    final Color ground = m.groundColor!;
    final Color fg = shown(m.color, m.opacity, ground);
    final double ratio = contrastRatio(fg, ground);
    if (ratio < 3) {
      out.add(
        Finding(
          'Kontrast Symbol/Rand',
          '${m.kind == MarkKind.icon ? 'Symbol' : 'Rand'} '
              '${ratio.toStringAsFixed(2)}:1 < 3:1 (${hex(fg)} auf '
              '${hex(ground)}) bei ${m.rect}',
        ),
      );
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// M-Modus
// ---------------------------------------------------------------------------

/// Hoher Kontrast (Brief v3 3.6): kein Blur, und jede Karte (`CuraCard`) trägt
/// den Rand 1,5 dp (`cardBorder` = `text1` 40 %), weil die Haarlinie allein dort
/// keine erkennbare Fläche ist. Der Eisberg läuft im HC als Code-Eisberg mit
/// einfarbigem Himmel; das prüfen die Widget-Tests der Eisberg-Ansicht
/// (UI-V3-50).
List<Finding> checkHighContrast(WidgetTester tester) {
  final List<Finding> out = <Finding>[];
  if (activeBackdrops().evaluate().isNotEmpty) {
    out.add(const Finding('HC kein Blur', 'BackdropFilter im Baum'));
  }
  for (final Element e in find.byType(CuraCard).evaluate()) {
    if (isBuriedRoute(e)) continue;
    final CuraCard card = e.widget as CuraCard;
    if (card.tone == CuraCardTone.lead || card.tone == CuraCardTone.board) {
      continue; // Moosflächen tragen im HC ihren Rand ohnehin über `lead`
    }
    final Iterable<BoxDecoration> decos = find
        .descendant(
          of: find.byWidget(card),
          matching: find.byType(DecoratedBox),
        )
        .evaluate()
        .map((Element d) => (d.widget as DecoratedBox).decoration)
        .whereType<BoxDecoration>();
    final BoxDecoration? first = decos.isEmpty ? null : decos.first;
    final Border? border = first?.border is Border
        ? first!.border! as Border
        : null;
    if (border == null || border.top.width < CuraSize.controlBorder - 0.01) {
      out.add(
        Finding(
          'HC Karten-Rand 1,5 dp',
          'CuraCard ohne Rand ≥ ${CuraSize.controlBorder} dp ($border)',
        ),
      );
    }
  }
  return out;
}

/// „Bewegung reduzieren“: nach [after] läuft keine Animation mehr (außer
/// Fortschrittsanzeigen, wenn [allowProgress]), und `CuraMotion` meldet
/// `reduced`.
List<Finding> checkReducedMotion(
  WidgetTester tester, {
  required bool allowProgress,
}) {
  final List<Finding> out = <Finding>[];
  final int progress =
      find.byType(CircularProgressIndicator).evaluate().length +
      find.byType(LinearProgressIndicator).evaluate().length;
  final int running = tester.binding.transientCallbackCount;
  final int allowed = allowProgress ? progress : 0;
  if (running > allowed) {
    out.add(
      Finding(
        'RM ohne laufende Animation',
        '$running laufende Animation(en), erlaubt $allowed (Fortschrittsanzeigen)',
      ),
    );
  }
  final Element anyElement = find.byType(Scaffold).evaluate().first;
  if (!CuraMotion.of(anyElement).reduced) {
    out.add(const Finding('RM erkannt', 'CuraMotion.reduced ist false'));
  }
  return out;
}

// ---------------------------------------------------------------------------
// M-Kontrast
// ---------------------------------------------------------------------------

Future<List<Finding>> checkLabeledTargets(WidgetTester tester) async {
  final Evaluation e = await labeledTapTargetGuideline.evaluate(tester);
  return e.passed
      ? const <Finding>[]
      : <Finding>[Finding('Tap-Ziele beschriftet', e.reason ?? '')];
}
