// Prüfumgebung des Physio-Bereichs (F2-7e): ein Szenario `ph-*` startet den
// echten Einstieg `PhysioEntryApp` mit `PhysioHome` über dem Fake-Backend aus
// `physio_fake_backend.dart` (alle Daten erfunden) und führt danach ein
// kleines Skript aus, das wie der Nutzer tippt und eintippt. So laufen Matrix,
// Goldens und die Browser-Skripte durch denselben Code wie das Produkt.
//
// Warum eine eigene Registry statt `kScenarios`: Der Physio-Bereich hat eine
// eigene `MaterialApp` mit eigenem Scope (`PhysioScope`), eigene Viewports
// (Handy und Rechner) und liegt außerhalb der Patienten-App (Regel 24). Die
// Patienten-Szenarien, ihre Tests und `scenarios.json` bleiben dadurch
// unverändert; `main_physio_preview.dart` ist der eigene Einstieg.
//
// Nur Prüfumgebung: nichts aus `lib/dev/` gelangt in `main_physio.dart`.
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;

import '../main_physio.dart';
import '../physio/exercises/exercise_image_tools.dart';
import '../physio/exercises/file_selector_image_picker.dart';
import '../physio/shell/physio_home.dart';
import '../physio/state/physio_session.dart';
import '../physio/state/physio_theme_controller.dart';
import '../theme/cura_metrics.dart' show CuraSpace;
import 'physio_fake_backend.dart';
import 'preview_app.dart' show PreviewConfig, PreviewOverrides;

/// Fester Zeitpunkt der Physio-Szenarien: Montag, 21. Dezember 2026, 10:00 UTC
/// (Server und Gerät gleich, wie in den Physio-Tests).
final DateTime kPhysioPreviewNow = DateTime.utc(2026, 12, 21, 10);

/// Basis der Einladungslinks in den Szenarien (kein echter Dienst).
const String kPhysioPreviewInviteBase = 'https://app.example/i';

/// Womit das Szenario startet.
enum PhysioStart {
  /// Gespeicherte Sitzung eines Physios (Neuladen der Seite): Shell.
  signedIn,

  /// Keine Sitzung: Anmeldung.
  signedOut,

  /// Ohne Konfiguration: „Zugang nicht eingerichtet“.
  notConfigured,
}

/// Was ein Schritt des Skripts sieht und verändert.
class PhysioWorld {
  PhysioWorld({required this.fake, required this.session, required this.theme});

  final PhysioFakeBackend fake;
  final PhysioSession session;
  final PhysioThemeController theme;
}

/// Ein Schritt des Skripts (siehe die Fabriken in [PhysioStep]).
sealed class PhysioStep {
  const PhysioStep();

  /// Tippt den ersten sichtbaren Text bzw. das Bedienelement mit diesem Label
  /// (wie der Nutzer: erst in den Blick scrollen, dann tippen). [nth] zählt
  /// gleich beschriftete Treffer ab 0 (-1: der letzte), [contains] sucht
  /// Teiltext.
  ///
  /// Mit [optional] gilt ein fehlendes Ziel nach einiger Zeit als erledigt
  /// (Schritte, die nur in einer Bauform vorkommen, z. B. „Fertig“ im Panel
  /// am Handy, aber nicht in der Spalte am Rechner).
  const factory PhysioStep.tap(
    String label, {
    int nth,
    bool contains,
    bool optional,
  }) = _TapStep;

  /// Setzt [text] in das [index]-te bearbeitbare Feld (ab 0, sichtbare Felder;
  /// negativ zählt vom Ende: -1 = das letzte, z. B. das Feld eines Panels).
  const factory PhysioStep.type(int index, String text) = _TypeStep;

  /// Sendet die Eingabe des [index]-ten Feldes ab (wie Enter).
  const factory PhysioStep.submit(int index) = _SubmitStep;

  /// Führt Code gegen Fake, Sitzung oder Thema aus und wartet auf das Ende.
  const factory PhysioStep.run(Future<void> Function(PhysioWorld w) body) =
      _RunStep;

  /// Wartet, bis der Text sichtbar steht.
  const factory PhysioStep.waitFor(String label, {bool contains}) = _WaitStep;

  /// Scrollt die [index]-te scrollbare Fläche (ab 0, sichtbar, vertikal) ans
  /// Ende ([end] `true`) oder an den Anfang.
  const factory PhysioStep.scroll({bool end, int index}) = _ScrollStep;

  /// Lässt [frames] Frames vergehen.
  const factory PhysioStep.pause([int frames]) = _PauseStep;

  /// Scrollt den ersten sichtbaren Text bzw. das Bedienelement mit diesem
  /// Label in den Blick, ohne zu tippen: [alignment] 0 = oberer Rand der
  /// Fläche, 0,5 = Mitte (für Goldens und Browserbilder von Abschnitten
  /// unterhalb der Falz).
  const factory PhysioStep.reveal(
    String label, {
    double alignment,
    int nth,
    bool contains,
  }) = _RevealStep;

  /// Nimmt den Fokus weg (kein blinkender Cursor).
  const factory PhysioStep.blur() = _BlurStep;
}

class _TapStep extends PhysioStep {
  const _TapStep(
    this.label, {
    this.nth = 0,
    this.contains = false,
    this.optional = false,
  });

  final String label;
  final int nth;
  final bool contains;
  final bool optional;
}

class _SubmitStep extends PhysioStep {
  const _SubmitStep(this.index);

  final int index;
}

class _TypeStep extends PhysioStep {
  const _TypeStep(this.index, this.text);

  final int index;
  final String text;
}

class _RunStep extends PhysioStep {
  const _RunStep(this.body);

  final Future<void> Function(PhysioWorld w) body;
}

class _WaitStep extends PhysioStep {
  const _WaitStep(this.label, {this.contains = false});

  final String label;
  final bool contains;
}

class _ScrollStep extends PhysioStep {
  const _ScrollStep({this.end = true, this.index = 0});

  final bool end;
  final int index;
}

class _RevealStep extends PhysioStep {
  const _RevealStep(
    this.label, {
    this.alignment = 0,
    this.nth = 0,
    this.contains = false,
  });

  final String label;
  final double alignment;
  final int nth;
  final bool contains;
}

class _PauseStep extends PhysioStep {
  const _PauseStep([this.frames = 10]);

  final int frames;
}

class _BlurStep extends PhysioStep {
  const _BlurStep();
}

/// Ein Szenario des Physio-Bereichs (`ph-*`).
class PhysioScenario {
  PhysioScenario(
    this.id, {
    this.start = PhysioStart.signedIn,
    this.userId = 'ph-anna',
    this.prepare,
    this.steps = const <PhysioStep>[],
    this.loops = false,
    this.quickSteps = false,
    this.sizes = PhysioSizes.both,
    this.picks,
  });

  /// Kennung für URL (`?scenario=`), Tests und Dateien.
  final String id;

  final PhysioStart start;

  /// Konto der gespeicherten Sitzung (nur [PhysioStart.signedIn]).
  final String userId;

  /// Bereitet den Fake vor, bevor die Sitzung wiederhergestellt wird
  /// (Fehler und Hänger der nächsten Aufrufe, geänderte Daten).
  final void Function(PhysioFakeBackend fake)? prepare;

  /// Tipps und Eingaben nach dem Start.
  final List<PhysioStep> steps;

  /// Dauer-Animation (Ladering): Matrix und Goldens warten feste Zeit.
  final bool loops;

  /// Mit [loops]: Schritte warten nicht auf einen ruhigen Frame (die Dauer-
  /// Animation käme nie zur Ruhe). Nur für die Übungs-Szenarien.
  final bool quickSteps;

  /// Für welche Viewports das Szenario in Matrix und Goldens gilt.
  final PhysioSizes sizes;

  /// Dateien, die die Dateiauswahl nacheinander liefert (je Aufruf eine
  /// Liste; danach „abgebrochen“). `null`: die echte Dateiauswahl des Systems
  /// (Browserläufe setzen Dateien über den Dateidialog). Bytes kommen aus
  /// `preview_images.dart` (synthetisch, deterministisch).
  final List<List<PickedImageFile>>? picks;
}

/// Dateiauswahl eines Szenarios mit festen Antworten (F2-9d).
class _ScriptedImagePicker implements ExerciseImagePicker {
  _ScriptedImagePicker(List<List<PickedImageFile>> queue)
    : _queue = List<List<PickedImageFile>>.of(queue);

  final List<List<PickedImageFile>> _queue;

  @override
  Future<List<PickedImageFile>> pick({required bool multiple}) async =>
      _queue.isEmpty ? <PickedImageFile>[] : _queue.removeAt(0);
}

/// Viewport-Gruppen (Brief E-V3-10, 1.4): Handy 390 × 844 und 320 × 568,
/// Rechner 1024 × 768 und 1280 × 800.
enum PhysioSizes { both, phoneOnly, desktopOnly }

/// Stand des Skripts, für Tests und `main_physio_preview`.
class PhysioPreviewStatus extends ChangeNotifier {
  bool _done = false;
  String? _error;

  /// Alle Schritte sind abgelaufen (auch bei Fehler).
  bool get done => _done;

  /// Erster Fehler (Schritt nicht ausführbar), sonst `null`.
  String? get error => _error;

  void finish([String? error]) {
    _done = true;
    _error ??= error;
    notifyListeners();
  }
}

/// Die Preview-App eines Physio-Szenarios. [config] nutzt dieselben Overrides
/// wie die Patienten-Preview (`scale`, `hc`, `rm`, `theme`).
class PhysioPreviewApp extends StatefulWidget {
  const PhysioPreviewApp({
    super.key,
    required this.config,
    required this.scenario,
    this.status,
  });

  final PreviewConfig config;
  final PhysioScenario scenario;
  final PhysioPreviewStatus? status;

  @override
  State<PhysioPreviewApp> createState() => _PhysioPreviewAppState();
}

class _PhysioPreviewAppState extends State<PhysioPreviewApp> {
  late final PhysioFakeBackend _fake;
  late final PhysioSession _session;
  late final PhysioThemeController _theme;
  late final PhysioWorld _world;
  late final PhysioPreviewStatus _status;
  late final ExerciseImagePicker _picker;

  @override
  void initState() {
    super.initState();
    final PhysioScenario s = widget.scenario;
    _status = widget.status ?? PhysioPreviewStatus();
    _fake = PhysioFakeBackend.standard(serverNow: () => kPhysioPreviewNow);
    s.prepare?.call(_fake);
    _picker = s.picks == null
        ? const FileSelectorImagePicker()
        : _ScriptedImagePicker(s.picks!);
    _theme = PhysioThemeController();
    unawaited(_theme.set(widget.config.theme));
    if (s.start == PhysioStart.notConfigured) {
      _session = PhysioSession.notConfigured(clock: () => kPhysioPreviewNow);
    } else {
      if (s.start == PhysioStart.signedIn) _fake.signInAs(s.userId);
      _session = PhysioSession(
        backend: _fake,
        clock: () => kPhysioPreviewNow,
        inviteLinkBase: kPhysioPreviewInviteBase,
      );
      unawaited(_session.restore());
    }
    _world = PhysioWorld(fake: _fake, session: _session, theme: _theme);
  }

  @override
  void dispose() {
    _session.dispose();
    _theme.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PhysioEntryApp(
      session: _session,
      theme: _theme,
      home: (BuildContext context) => const PhysioHome(),
      // Echte Dateiauswahl (die Browser-Skripte setzen Dateien über den
      // Dateidialog); gespeichert wird im Fake.
      imagePicker: _picker,
      wrapper: (BuildContext context, Widget child) => _PhysioScript(
        steps: widget.scenario.steps,
        loops: widget.scenario.loops && widget.scenario.quickSteps,
        world: _world,
        status: _status,
        child: PreviewOverrides(config: widget.config, child: child),
      ),
    );
  }
}

/// Führt die Schritte Frame für Frame aus (wie `PreviewScript` der
/// Patienten-Preview): Ein Schritt wartet, bis sein Ziel einige Frames lang
/// ruhig steht.
class _PhysioScript extends StatefulWidget {
  const _PhysioScript({
    required this.steps,
    required this.loops,
    required this.world,
    required this.status,
    required this.child,
  });

  final List<PhysioStep> steps;
  final bool loops;
  final PhysioWorld world;
  final PhysioPreviewStatus status;
  final Widget child;

  @override
  State<_PhysioScript> createState() => _PhysioScriptState();
}

class _PhysioScriptState extends State<_PhysioScript> {
  late final List<PhysioStep> _pending = List<PhysioStep>.of(widget.steps);
  int _frames = 0;
  int _stable = 0;
  int _pauseLeft = -1;
  bool _runBusy = false;
  bool _finished = false;
  int _pointer = 1000;

  /// Höchstens so viele Frames lang wird auf ein Ziel gewartet.
  static const int _maxFrames = 1500;
  static const int _stableFrames = 5;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    if (_finished) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _step());
    WidgetsBinding.instance.scheduleFrame();
  }

  void _finish([String? error]) {
    _finished = true;
    widget.status.finish(error);
  }

  void _step() {
    if (!mounted || _finished) return;
    _frames++;
    if (_frames > _maxFrames) {
      _finish(
        'Skript abgebrochen bei Schritt: '
        '${_pending.isEmpty ? '-' : _describe(_pending.first)}',
      );
      return;
    }
    if (_pending.isEmpty) {
      // Nach dem letzten Schritt noch einige Frames, dann „fertig“.
      if (++_stable >= _stableFrames) {
        _finish();
        return;
      }
      _schedule();
      return;
    }
    final PhysioStep s = _pending.first;
    final bool done = switch (s) {
      _TapStep() => _tap(s),
      _TypeStep() => _type(s),
      _SubmitStep() => _submit(s),
      _RunStep() => _run(s),
      _WaitStep() => _wait(s),
      _ScrollStep() => _scroll(s),
      _PauseStep() => _pause(s),
      _RevealStep() => _reveal(s),
      _BlurStep() => _blur(),
    };
    if (done) {
      _pending.removeAt(0);
      _stable = 0;
    }
    _schedule();
  }

  String _describe(PhysioStep s) => switch (s) {
    _TapStep() => 'tap "${s.label}"',
    _TypeStep() => 'type #${s.index}',
    _SubmitStep() => 'submit #${s.index}',
    _RunStep() => 'run',
    _WaitStep() => 'waitFor "${s.label}"',
    _ScrollStep() => 'scroll',
    _PauseStep() => 'pause',
    _RevealStep() => 'reveal "${s.label}"',
    _BlurStep() => 'blur',
  };

  // --- Schritte -------------------------------------------------------------

  int _calmWait = 0;

  /// Läuft keine Animation (Seitenwechsel, Sheet)? Ein Ziel mitten in der
  /// Bewegung wäre beim Tippen schon weitergewandert. Eine Dauer-Animation
  /// (Ladering) hält die Prüfung nicht ewig auf.
  bool _calm() {
    // Eine Dauer-Animation ist im Szenario angekündigt (`loops`): nicht darauf
    // warten (sonst kostet jeder Schritt hunderte Frames).
    if (widget.loops) return true;
    if (SchedulerBinding.instance.transientCallbackCount == 0) {
      _calmWait = 0;
      return true;
    }
    if (++_calmWait > 240) {
      _calmWait = 0;
      return true;
    }
    return false;
  }

  bool _pause(_PauseStep s) {
    if (_pauseLeft < 0) _pauseLeft = s.frames;
    if (--_pauseLeft > 0) return false;
    _pauseLeft = -1;
    return true;
  }

  bool _reveal(_RevealStep s) {
    final Element? e = _locate(s.label, s.nth, s.contains);
    if (e == null) {
      _stable = 0;
      return false;
    }
    if (_stable == 0) {
      Scrollable.ensureVisible(
        e,
        duration: Duration.zero,
        alignment: s.alignment,
      );
    }
    return _calm() && ++_stable >= _stableFrames;
  }

  bool _blur() {
    FocusManager.instance.primaryFocus?.unfocus();
    return true;
  }

  bool _run(_RunStep s) {
    if (_runBusy) return false;
    _runBusy = true;
    unawaited(
      s.body(widget.world).whenComplete(() {
        _runBusy = false;
        if (_pending.isNotEmpty && _pending.first == s) {
          _pending.removeAt(0);
          _stable = 0;
        }
        if (mounted) _schedule();
      }),
    );
    // Der Abschluss entfernt den Schritt selbst (nicht doppelt hier).
    return false;
  }

  bool _wait(_WaitStep s) {
    final Element? e = _locate(s.label, 0, s.contains);
    if (e == null) {
      _stable = 0;
      return false;
    }
    return _calm() && ++_stable >= _stableFrames;
  }

  bool _scroll(_ScrollStep s) {
    final List<ScrollableState> list = _scrollables();
    if (list.length <= s.index) {
      _stable = 0;
      return false;
    }
    final ScrollPosition p = list[s.index].position;
    if (!p.hasContentDimensions) return false;
    p.jumpTo(s.end ? p.maxScrollExtent : p.minScrollExtent);
    return ++_stable >= 3;
  }

  bool _type(_TypeStep s) {
    final List<EditableTextState> fields = _fields();
    final int at = s.index < 0 ? fields.length + s.index : s.index;
    if (at < 0 || fields.length <= at) {
      _stable = 0;
      return false;
    }
    if (!_calm() || ++_stable < _stableFrames) return false;
    final EditableTextState f = fields[at];
    f.userUpdateTextEditingValue(
      TextEditingValue(
        text: s.text,
        selection: TextSelection.collapsed(offset: s.text.length),
      ),
      SelectionChangedCause.keyboard,
    );
    return true;
  }

  bool _submit(_SubmitStep s) {
    final List<EditableTextState> fields = _fields();
    if (fields.length <= s.index) {
      _stable = 0;
      return false;
    }
    if (!_calm() || ++_stable < _stableFrames) return false;
    fields[s.index].performAction(TextInputAction.done);
    return true;
  }

  int _miss = 0;

  bool _tap(_TapStep s) {
    final Element? e = _locate(s.label, s.nth, s.contains);
    if (e == null) {
      _stable = 0;
      if (s.optional && ++_miss > 40) {
        _miss = 0;
        return true;
      }
      _scrollForward();
      return false;
    }
    _miss = 0;
    final RenderObject? ro = e.renderObject;
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) {
      _stable = 0;
      return false;
    }
    final Rect rect = ro.localToGlobal(Offset.zero) & ro.size;
    final Size view = _viewSize();
    final ScrollableState? scroll = Scrollable.maybeOf(e);
    bool inside = (Offset.zero & view).contains(rect.center);
    if (scroll != null) {
      final RenderObject? sro = scroll.context.findRenderObject();
      if (sro is RenderBox && sro.hasSize) {
        final Rect sr = sro.localToGlobal(Offset.zero) & sro.size;
        inside = inside && sr.contains(rect.center);
      }
    }
    if (!inside) {
      Scrollable.ensureVisible(e, duration: Duration.zero, alignment: 0.5);
      _stable = 0;
      return false;
    }
    if (!_calm() || ++_stable < _stableFrames) return false;
    _dispatchTap(rect.center);
    return true;
  }

  Size _viewSize() {
    final FlutterView v = View.of(context);
    return v.physicalSize / v.devicePixelRatio;
  }

  void _dispatchTap(Offset position) {
    final int viewId = View.of(context).viewId;
    final int pointer = _pointer++;
    // Maus statt Touch: Der Physio-Bereich läuft im Browser am Rechner; ein
    // Touch-Tipp in ein Feld ließe die Auswahlgriffe der Plattform stehen.
    const PointerDeviceKind kind = PointerDeviceKind.mouse;
    GestureBinding.instance.handlePointerEvent(
      PointerAddedEvent(position: position, kind: kind, viewId: viewId),
    );
    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(
        pointer: pointer,
        position: position,
        kind: kind,
        viewId: viewId,
      ),
    );
    GestureBinding.instance.handlePointerEvent(
      PointerUpEvent(
        pointer: pointer,
        position: position,
        kind: kind,
        viewId: viewId,
      ),
    );
    GestureBinding.instance.handlePointerEvent(
      PointerRemovedEvent(position: position, kind: kind, viewId: viewId),
    );
  }

  // --- Suchen im Baum -------------------------------------------------------

  /// Sichtbare Teilbäume (nicht ausgeblendet, nicht unter einer Route, die
  /// verdeckt ist).
  void _walk(void Function(Element e) visit) {
    void go(Element e) {
      final Widget w = e.widget;
      if (w is Offstage && w.offstage) return;
      visit(e);
      e.debugVisitOnstageChildren(go);
    }

    context.visitChildElements(go);
  }

  Element? _locate(String label, int nth, bool contains) {
    int seen = 0;
    Element? found;
    Element? last;
    bool matches(String? text) =>
        text != null && (contains ? text.contains(label) : text == label);
    _walk((Element e) {
      if (found != null) return;
      final Widget w = e.widget;
      String? text;
      if (w is Text) {
        text = w.data ?? w.textSpan?.toPlainText();
      } else if (w is Semantics) {
        text = w.properties.label;
      } else if (w is Tooltip) {
        text = w.message;
      }
      if (!matches(text)) return;
      // nth < 0: der letzte Treffer (z. B. der Knopf eines Dialogs, dessen
      // Titel genauso heißt wie der Auslöser).
      if (nth < 0) {
        last = e;
      } else if (seen++ == nth) {
        found = e;
      }
    });
    return nth < 0 ? last : found;
  }

  List<EditableTextState> _fields() {
    final List<EditableTextState> out = <EditableTextState>[];
    _walk((Element e) {
      if (e is StatefulElement && e.state is EditableTextState) {
        final EditableTextState st = e.state as EditableTextState;
        if (!st.widget.readOnly) out.add(st);
      }
    });
    return out;
  }

  List<ScrollableState> _scrollables() {
    final List<ScrollableState> out = <ScrollableState>[];
    _walk((Element e) {
      if (e is StatefulElement && e.state is ScrollableState) {
        final ScrollableState st = e.state as ScrollableState;
        if (st.position.axis == Axis.vertical &&
            st.position.hasContentDimensions &&
            st.position.maxScrollExtent > 0.5) {
          out.add(st);
        }
      }
    });
    return out;
  }

  /// Das gesuchte Element steht nicht im Baum (lazy Liste): ein halbes
  /// Fenster weiter scrollen, wie es der Nutzer täte.
  void _scrollForward() {
    final List<ScrollableState> list = _scrollables();
    for (final ScrollableState st in list) {
      final ScrollPosition p = st.position;
      if (p.pixels < p.maxScrollExtent - 0.5 && _stable == 0) {
        // Nur selten: jeder 8. Frame, damit das Ziel Zeit hat zu erscheinen.
        if (_frames % 8 == 0) {
          p.jumpTo(
            (p.pixels + p.viewportDimension / 2).clamp(0, p.maxScrollExtent),
          );
        }
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Liste der Szenario-Kennungen (ohne oder bei unbekanntem `scenario`).
class PhysioScenarioIndex extends StatelessWidget {
  const PhysioScenarioIndex({super.key, required this.ids});

  final List<String> ids;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Material(
        child: ListView(
          padding: const EdgeInsets.all(CuraSpace.s4),
          children: <Widget>[for (final String id in ids) Text(id)],
        ),
      ),
    );
  }
}
