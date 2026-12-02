// Himmel über dem Eisberg (Design-Brief v3 3.7; Plan Redesign v3, V3-6,
// ersetzt `world_scope.dart` für den Pfad): [SkyHost] bestimmt die
// Himmelsphase aus der Einstellung „Himmel“ (fester Himmel oder Tageszeit über
// `DisplayController.skyNow`, ohne Überblendung) und stellt sie als
// [SkyScope] bereit.
//
// Neu gerechnet wird beim Öffnen (Aufbau), bei Änderung der Einstellung, bei
// Rückkehr in den Vordergrund und bei „Automatisch“ per Minuten-Timer. Der
// Timer läuft auch bei „Bewegung reduzieren“ (Plan AN-5: der Wechsel ist ohnehin
// sofort). **Nie während einer Eingabe:** Liegt ein Finger auf dem Bildschirm,
// wartet der Wechsel, bis er losgelassen wird.
import 'dart:async';

import 'package:flutter/widgets.dart';

import '../logic/world_time.dart';
import '../theme/tokens.dart' show MotionTokens;
import 'display_controller.dart';
import 'display_scope.dart';

class SkyScope extends InheritedWidget {
  const SkyScope({super.key, required this.phase, required super.child});

  final WorldPhase phase;

  static SkyScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SkyScope>();

  /// Phase ohne Scope: Mittag (Bausteine, Tests).
  static WorldPhase of(BuildContext context) =>
      maybeOf(context)?.phase ?? WorldPhase.midday;

  @override
  bool updateShouldNotify(SkyScope oldWidget) => oldWidget.phase != phase;
}

class SkyHost extends StatefulWidget {
  const SkyHost({
    super.key,
    required this.child,
    this.fixed,
    this.tick = MotionTokens.worldTick,
  });

  final Widget child;

  /// Fester Himmel ohne Einstellung (Vorschau-Bausteine); sonst gilt die
  /// Einstellung bzw. Mittag ohne `DisplayScope`.
  final WorldPhase? fixed;

  /// Takt des Timers bei „Automatisch“ (eine Minute).
  final Duration tick;

  @override
  State<SkyHost> createState() => _SkyHostState();
}

class _SkyHostState extends State<SkyHost> with WidgetsBindingObserver {
  DisplayController? _display;
  Timer? _timer;
  WorldPhase _phase = WorldPhase.midday;
  int _pointers = 0;
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final DisplayController? next = DisplayScope.maybeOf(context);
    if (next != _display) {
      _display?.removeListener(_onSettings);
      _display = next;
      _display?.addListener(_onSettings);
    }
    _phase = _current();
    _syncTimer();
  }

  @override
  void didUpdateWidget(SkyHost old) {
    super.didUpdateWidget(old);
    if (old.fixed != widget.fixed || old.tick != widget.tick) {
      _timer?.cancel();
      _timer = null;
      _phase = _current();
      _syncTimer();
    }
  }

  WorldPhase _current() =>
      widget.fixed ?? _display?.skyNow() ?? WorldPhase.midday;

  void _onSettings() {
    _refresh();
    _syncTimer();
  }

  /// Rechnet neu; während einer Eingabe wartet der Wechsel.
  void _refresh() {
    if (!mounted) return;
    if (_pointers > 0) {
      _pending = true;
      return;
    }
    _pending = false;
    final WorldPhase next = _current();
    if (next != _phase) setState(() => _phase = next);
  }

  void _syncTimer() {
    final bool needed =
        widget.fixed == null &&
        _display != null &&
        _display!.settings.world == WorldChoice.automatic;
    if (!needed) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(widget.tick, (_) => _refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _up() {
    if (_pointers > 0) _pointers--;
    if (_pointers == 0 && _pending) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _display?.removeListener(_onSettings);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _pointers++,
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _up(),
      child: SkyScope(phase: _phase, child: widget.child),
    );
  }
}
