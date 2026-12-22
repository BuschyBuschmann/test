// Gemeinsame Hüllen der Physio-Seiten (Ergänzung 6, 1.4, 2.3): Zustand der
// Shell für die Seiten ([PhysioShellScope]), Seitenrahmen mit Seitenrand und
// Inhaltsbreite ([PhysioPageFrame]), Überschrift Ebene 1 mit Fokus
// ([PhysioHeading]), Ladeansicht ([PhysioLoadingView]) und die Rückfrage
// „Änderungen verwerfen?“.
import 'dart:async';

import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../theme/tokens.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_dialog.dart';
import '../../ui/components/cura_snackbar.dart';
import '../../ui/routes/cura_dialog_route.dart';

/// Meldestelle für ungespeicherte Änderungen (Plan-Editor F2-7d1, Akte F2-7d2):
/// Seiten tragen eine Abfrage ein, Zielwechsel und Abmelden fragen sie ab.
/// Liegt in der UI-Schicht, weil die Session dafür keinen Zugriff bietet.
///
/// Läuft gerade ein Schreibvorgang ([isBusy]), ist Verlassen gesperrt: Der
/// Server arbeitet weiter, „Verwerfen“ verspräche etwas Falsches, und die
/// Antwort (neuer Code, neuer Patient) ginge verloren.
class PhysioUnsavedGuard {
  final Map<bool Function(), _GuardEntry> _checks =
      <bool Function(), _GuardEntry>{};

  /// [message] ersetzt in der Rückfrage der Shell den Planwortlaut (Akte);
  /// [isBusy] meldet einen laufenden Schreibvorgang.
  void register(
    bool Function() isDirty, {
    String? message,
    bool Function()? isBusy,
  }) => _checks[isDirty] = (message: message, isBusy: isBusy);
  void unregister(bool Function() isDirty) => _checks.remove(isDirty);

  bool get hasUnsavedChanges => _checks.keys.any((bool Function() c) => c());

  /// Ein Schreibvorgang läuft: nicht verlassen, nicht verwerfen.
  bool get isBusy =>
      _checks.values.any((_GuardEntry e) => e.isBusy?.call() ?? false);

  /// Text der Rückfrage zur ersten Meldestelle mit Änderungen.
  String get unsavedMessage {
    for (final MapEntry<bool Function(), _GuardEntry> e in _checks.entries) {
      if (e.key()) return e.value.message ?? SP.discardPlanBody;
    }
    return SP.discardPlanBody;
  }
}

typedef _GuardEntry = ({String? message, bool Function()? isBusy});

/// Höhe des festen Fußknopfs der obersten Seite (0 = keiner). Die Snackbar der
/// Shell steht darüber statt darauf.
class PhysioFooterHeight extends ChangeNotifier {
  final Map<Object, double> _heights = <Object, double>{};
  bool _disposed = false;

  double get value {
    double most = 0;
    for (final double h in _heights.values) {
      if (h > most) most = h;
    }
    return most;
  }

  void _set(Object owner, double? height) {
    final double before = value;
    if (height == null || height <= 0) {
      _heights.remove(owner);
    } else {
      _heights[owner] = height;
    }
    if (value != before && !_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Fester Fußknopf einer Seite; meldet seine Höhe der Shell, solange die Seite
/// oben liegt.
class PhysioFixedFooter extends StatefulWidget {
  const PhysioFixedFooter({super.key, required this.child});

  final Widget child;

  @override
  State<PhysioFixedFooter> createState() => _PhysioFixedFooterState();
}

class _PhysioFixedFooterState extends State<PhysioFixedFooter> {
  PhysioFooterHeight? _target;

  void _report() {
    final PhysioFooterHeight? target = _target;
    if (target == null) return;
    final bool current = ModalRoute.isCurrentOf(context) ?? true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(target, _target)) return;
      target._set(this, current ? context.size?.height : null);
    });
  }

  @override
  void deactivate() {
    final PhysioFooterHeight? target = _target;
    _target = null;
    if (target != null) {
      // Nicht mitten im Abbau benachrichtigen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        target._set(this, null);
      });
    }
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    _target = PhysioShellScope.maybeOf(context)?.footerHeight;
    _report();
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (SizeChangedLayoutNotification _) {
        _report();
        return false;
      },
      child: SizeChangedLayoutNotifier(child: widget.child),
    );
  }
}

/// Was die Shell ihren Seiten gibt: Breite (Seitenleiste ja oder nein) und die
/// Snackbar (eine für den ganzen Inhalt).
class PhysioShellScope extends InheritedWidget {
  const PhysioShellScope({
    super.key,
    required this.wide,
    required this.snackbars,
    required super.child,
    this.keyboardVisible = false,
    this.guard,
    this.footerHeight,
    this.snackbarHeight,
  });

  final PhysioUnsavedGuard? guard;
  final PhysioFooterHeight? footerHeight;

  /// Gemessene Höhe der sichtbaren Snackbar (0: keine).
  final ValueListenable<double>? snackbarHeight;

  /// Ab 840 dp: Seitenleiste statt Leiste (Ergänzung 6, 2).
  final bool wide;
  final SnackbarController snackbars;

  /// Die Tastatur ist eingeblendet (feste Knöpfe verschwinden dann).
  final bool keyboardVisible;

  static PhysioShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PhysioShellScope>();

  /// Ohne Shell (Tests einzelner Seiten) gilt die Breite des Fensters.
  static bool wideOf(BuildContext context) =>
      maybeOf(context)?.wide ??
      MediaQuery.sizeOf(context).width >= CuraSize.sideNavBreakpoint;

  static bool keyboardOf(BuildContext context) =>
      maybeOf(context)?.keyboardVisible ??
      MediaQuery.viewInsetsOf(context).bottom > 0;

  @override
  bool updateShouldNotify(PhysioShellScope oldWidget) =>
      wide != oldWidget.wide ||
      snackbars != oldWidget.snackbars ||
      keyboardVisible != oldWidget.keyboardVisible;
}

/// Ist die Schrift groß genug, dass nur eine Spalte bleibt (ab 130 %)?
bool physioLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
    CuraPhysioDim.wideMaxTextScale;

/// Seitenrahmen: Hintergrund `page`, Seitenrand 16 dp (ab Seitenleiste 24 dp),
/// Inhalt mittig, höchstens 1200 dp (ab Seitenleiste) bzw. 640 dp (zwischen
/// 600 und 839 dp). [docTitle] setzt den Dokumenttitel im Browser.
class PhysioPageFrame extends StatelessWidget {
  const PhysioPageFrame({
    super.key,
    required this.docTitle,
    required this.builder,
    this.maxWidth,
  });

  final String docTitle;

  /// Baut den Inhalt mit der Breite innerhalb der Seitenränder.
  final Widget Function(BuildContext context, double width) builder;

  /// Engere Grenze als die der Shell (Konto, Anmeldung).
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final bool wide = PhysioShellScope.wideOf(context);
    final double margin = wide
        ? CuraPhysioDim.pageMarginWide
        : CuraSpace.pageMargin;
    return Title(
      title: docTitle,
      color: c.page,
      child: ColoredBox(
        color: c.page,
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              double limit = wide
                  ? CuraSize.physioContentMaxWidth
                  : (box.maxWidth >= CuraPhysioDim.singleColumnMax
                        ? CuraPhysioDim.singleColumnMax
                        : box.maxWidth);
              if (maxWidth != null && maxWidth! < limit) limit = maxWidth!;
              final double room = box.maxWidth - margin - margin;
              final double inner = room < limit ? room : limit;
              return Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: inner + margin + margin,
                  height: box.maxHeight,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: margin),
                    child: builder(context, inner),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Überschrift Ebene 1 der Seite (`titleXL`); nimmt beim Öffnen den Fokus
/// (Ergänzung 6, 2.3: nach einem Zielwechsel liegt der Fokus auf ihr).
class PhysioHeading extends StatelessWidget {
  const PhysioHeading({
    super.key,
    required this.title,
    this.autofocus = true,
    this.focusNode,
  });

  final String title;
  final bool autofocus;

  /// Fokus von außen (nach „Neue Verletzung“ liegt er auf dem Namen).
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Focus(
      focusNode: focusNode,
      autofocus: autofocus,
      skipTraversal: true,
      child: Semantics(
        container: true,
        header: true,
        child: Text(title, style: t.titleXL.copyWith(color: c.text1)),
      ),
    );
  }
}

/// Ladeansicht: fünf statische Platzhalter in `raised`; der Ring mit dem Text
/// kommt erst nach 300 ms (Ergänzung 6, 6.4).
class PhysioLoadingView extends StatefulWidget {
  const PhysioLoadingView({super.key, required this.label, this.rows});

  /// „Patienten werden geladen“; Live-Region.
  final String label;

  /// Zahl der Platzhalterzeilen (Standard 5, 0 = nur Ring).
  final int? rows;

  @override
  State<PhysioLoadingView> createState() => _PhysioLoadingViewState();
}

class _PhysioLoadingViewState extends State<PhysioLoadingView> {
  Timer? _timer;
  bool _ring = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(MotionTokens.busyDelay, () {
      if (mounted) setState(() => _ring = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final int rows = widget.rows ?? CuraPhysioDim.loadingRows;
    return Semantics(
      container: true,
      liveRegion: _ring,
      label: _ring ? widget.label : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ExcludeSemantics(
            child: Column(
              children: <Widget>[
                for (int i = 0; i < rows; i++) ...<Widget>[
                  SizedBox(
                    height: CuraPhysioDim.loadingRowHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.raised,
                        borderRadius: BorderRadius.circular(CuraRadius.control),
                      ),
                    ),
                  ),
                  const SizedBox(height: CuraSpace.s2),
                ],
              ],
            ),
          ),
          const SizedBox(height: CuraSpace.s4),
          if (_ring)
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  SizedBox.square(
                    dimension: CuraDim.progressSize,
                    child: CircularProgressIndicator(
                      strokeWidth: CuraDim.progressStroke,
                      color: c.text1,
                    ),
                  ),
                  const SizedBox(width: CuraSpace.s3),
                  Flexible(
                    child: Text(
                      widget.label,
                      style: t.body.copyWith(color: c.text2),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Rückfrage mit sicherer Aktion zuerst („Weiter bearbeiten“ hat den
/// Anfangsfokus). `true` = verwerfen bzw. fortfahren.
Future<bool> askPhysioDiscard(
  BuildContext context, {
  String title = SP.discardTitle,
  String message = SP.discardPlanBody,
  String confirmLabel = SP.discardConfirm,
}) async {
  final bool? result = await Navigator.of(context).push<bool>(
    CuraDialogRoute<bool>(
      context: context,
      builder: (BuildContext context) => CuraDialog(
        title: title,
        message: message,
        actions: <Widget>[
          PrimaryButton(
            label: confirmLabel,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          CuraTextButton(
            label: SP.keepEditing,
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}

/// Initialen für den Avatar: erster Buchstabe von Vor- und Nachname, bei nur
/// einem Namen ein Buchstabe.
String physioInitials(String first, [String? last]) {
  String letter(String? s) {
    final String t = (s ?? '').trim();
    return t.isEmpty ? '' : String.fromCharCode(t.runes.first).toUpperCase();
  }

  final String a = letter(first);
  final String b = letter(last);
  final String both = '$a$b';
  return both.isEmpty ? '?' : both;
}

/// Initialen aus einem ganzen Namen („Anna Meyer“ → „AM“).
String physioInitialsOfName(String fullName) {
  final List<String> parts = fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((String p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  return physioInitials(parts.first, parts.length > 1 ? parts.last : null);
}
