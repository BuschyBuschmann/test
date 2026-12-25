// Übungsbilder der Patienten-App (Brief E-V3-12, 7; Plan F2-9, 5): die Anbindung
// von `ExerciseImageTile`/`ExerciseImageView` an den Bildspeicher
// ([ExerciseImageStore], nur Arbeitsspeicher, mit der Sitzung geladen).
//
// - [PatientImageTile]: Kachel 48 dp in der Liste „Heute“. Laden, Fehler und
//   offline: Rückfall `dumbbell`, kein Ring, kein Text; das Bild blendet nach
//   dem Laden ein (200 ms, bei „Bewegung reduzieren“ sofort).
// - [PatientImageView]: ein Bild im Übungsdetail. Laden: Fläche 180 dp, nach
//   300 ms ein Ring. Fehler: `alertTriangle`, „Bild konnte nicht geladen
//   werden“ und „Nochmal versuchen“, **ohne Rot**. Offline: `wifiOff` und
//   „Bilder brauchen eine Verbindung.“.
// - [PatientSessionImage]: Bildbereich der Session. Mit geladenem Titelbild
//   das Bild (`contain` auf `card`), sonst der Rückfall des Bestands; nie ein
//   Hinweis, nie Warten. Mit Bildbeschreibung liest der Screenreader sie einmal
//   beim Wechsel zur Übung.
//
// Das Laden beginnt, wenn das Widget erscheint (nicht beim Bau des Plans); ein
// früher gescheitertes Bild wird beim nächsten Erscheinen erneut versucht.
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' show CircularProgressIndicator;

import '../../l10n/strings_de.dart';
import '../../logic/framework.dart';
import '../../state/exercise_image_store.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';
import '../../theme/cura_typography.dart';
import '../components/cover_sized.dart';
import '../components/cura_buttons.dart';
import '../components/exercise_image_tile.dart';
import '../components/exercise_image_view.dart';
import '../components/fade_in.dart';

/// Größte Breite, auf die ein Bild dekodiert wird (Pixel): nur die
/// Anzeigegröße, nie das volle Foto.
const int _kMaxDecodePixels = 1200;

/// Für `contain` über die Breite; die Kachel (`cover`) nutzt [coverSized].
ImageProvider _resized(
  ImageProvider provider,
  BuildContext context,
  double logicalWidth,
) {
  final double dpr = MediaQuery.devicePixelRatioOf(context);
  final int px = (logicalWidth * dpr).ceil().clamp(1, _kMaxDecodePixels);
  return ResizeImage(provider, width: px);
}

/// Gemeinsames Verhalten: Bild anfordern, beim Wechsel der ID neu anfordern.
mixin _RequestsImage<T extends StatefulWidget> on State<T> {
  ExerciseImageRef? get requested;

  @override
  void initState() {
    super.initState();
    _request();
  }

  void _request() {
    final ExerciseImageRef? image = requested;
    if (image == null) return;
    ExerciseImageScope.read(context)?.request(image);
  }

  void requestAgainIfChanged(ExerciseImageRef? before) {
    if (before?.id != requested?.id) _request();
  }
}

// ---------------------------------------------------------------------------
// Kachel (Liste)
// ---------------------------------------------------------------------------

class PatientImageTile extends StatefulWidget {
  const PatientImageTile({super.key, required this.image});

  /// `null`: die Übung hat kein Bild (Rückfall `dumbbell`).
  final ExerciseImageRef? image;

  @override
  State<PatientImageTile> createState() => _PatientImageTileState();
}

class _PatientImageTileState extends State<PatientImageTile>
    with _RequestsImage<PatientImageTile> {
  /// Das Bild war beim ersten Bau noch nicht da: es blendet ein.
  bool _sawFallback = false;

  @override
  ExerciseImageRef? get requested => widget.image;

  @override
  void didUpdateWidget(PatientImageTile old) {
    super.didUpdateWidget(old);
    requestAgainIfChanged(old.image);
    if (old.image?.id != widget.image?.id) _sawFallback = false;
  }

  @override
  Widget build(BuildContext context) {
    final ExerciseImageRef? ref = widget.image;
    final ImageProvider? provider = ref == null
        ? null
        : ExerciseImageScope.maybeOf(context)?.providerOf(ref.id);
    if (provider == null) {
      _sawFallback = true;
      return const ExerciseImageTile();
    }
    final Widget tile = ExerciseImageTile(
      image: coverSized(
        provider,
        logicalSize: CuraDim.imageTile,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
    );
    return _sawFallback ? FadeIn(child: tile) : tile;
  }
}

// ---------------------------------------------------------------------------
// Bild im Detail
// ---------------------------------------------------------------------------

class PatientImageView extends StatefulWidget {
  const PatientImageView({
    super.key,
    required this.image,
    required this.index,
    required this.total,
    required this.exerciseName,
  });

  final ExerciseImageRef image;

  /// Nummer des Bildes (ab 1) und Zahl der Bilder der Übung.
  final int index;
  final int total;
  final String exerciseName;

  @override
  State<PatientImageView> createState() => _PatientImageViewState();
}

class _PatientImageViewState extends State<PatientImageView>
    with _RequestsImage<PatientImageView> {
  @override
  ExerciseImageRef? get requested => widget.image;

  @override
  void didUpdateWidget(PatientImageView old) {
    super.didUpdateWidget(old);
    requestAgainIfChanged(old.image);
  }

  String get _label => S.exerciseImageLabel(
    widget.index,
    widget.total,
    (widget.image.altText?.trim().isNotEmpty ?? false)
        ? widget.image.altText!.trim()
        : widget.exerciseName,
  );

  @override
  Widget build(BuildContext context) {
    final ExerciseImageStore? store = ExerciseImageScope.maybeOf(context);
    final ExerciseImagePhase phase =
        store?.phaseOf(widget.image.id) ?? ExerciseImagePhase.idle;
    final ImageProvider? provider = store?.providerOf(widget.image.id);
    if (provider != null) {
      return ExerciseImageView(
        image: _resized(provider, context, MediaQuery.sizeOf(context).width),
        semanticLabel: _label,
      );
    }
    switch (phase) {
      case ExerciseImagePhase.failed:
        return _StateBox(
          icon: CuraIcons.alertTriangle,
          text: S.exerciseImageFailed,
          action: CuraTextButton(
            label: S.retry,
            flushStart: true,
            onPressed: () => store?.retry(widget.image),
          ),
        );
      case ExerciseImagePhase.offline:
        return _StateBox(icon: CuraIcons.wifiOff, text: S.exerciseImageOffline);
      case ExerciseImagePhase.idle:
      case ExerciseImagePhase.loading:
      case ExerciseImagePhase.ready:
        return const _LoadingBox();
    }
  }
}

BoxDecoration _boxDecoration(CuraColors c) => BoxDecoration(
  color: c.raised,
  borderRadius: BorderRadius.circular(CuraRadius.card),
  border: Border.all(
    color: c.highContrast
        ? c.text1.withValues(alpha: CuraPhysioDim.imageBorderHcAlpha)
        : c.cardBorder,
    width: c.highContrast ? CuraSize.controlBorder : CuraSize.hairline,
  ),
);

/// Fläche 180 dp, statisch; nach 300 ms ein Ring.
class _LoadingBox extends StatelessWidget {
  const _LoadingBox();

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: _boxDecoration(c),
        child: const SizedBox(
          width: double.infinity,
          height: CuraPhysioDim.imageLoadingHeight,
          child: Center(child: _DelayedRing()),
        ),
      ),
    );
  }
}

class _DelayedRing extends StatefulWidget {
  const _DelayedRing();

  @override
  State<_DelayedRing> createState() => _DelayedRingState();
}

class _DelayedRingState extends State<_DelayedRing> {
  Timer? _timer;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(CuraMotion.busyDelay, () {
      if (mounted) setState(() => _shown = true);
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
    return SizedBox.square(
      dimension: CuraDim.progressSize,
      child: _shown
          ? CircularProgressIndicator(
              strokeWidth: CuraDim.progressStroke,
              color: c.text1,
            )
          : null,
    );
  }
}

/// Fehler bzw. offline: `raised`, Symbol und Text in `text2`, **kein Rot**.
class _StateBox extends StatelessWidget {
  const _StateBox({required this.icon, required this.text, this.action});

  final CuraIconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: _boxDecoration(c),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: double.infinity,
            minHeight: CuraPhysioDim.imageLoadingHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.all(CuraSpace.s4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                ExcludeSemantics(
                  child: CuraIcon(icon, color: c.text2, size: CuraIconSize.row),
                ),
                const SizedBox(height: CuraSpace.s2),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: t.body.copyWith(color: c.text2),
                ),
                if (action != null) ...<Widget>[
                  const SizedBox(height: CuraSpace.s2),
                  action!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bildbereich der Session
// ---------------------------------------------------------------------------

/// Bildbereich der Session: [fallback] (der Bestand: Karte mit `dumbbell`),
/// solange kein Bild geladen ist. Mit Bild die Karte Radius 12 mit Haarlinie,
/// `contain` auf `card`, Höhe [height].
class PatientSessionImage extends StatefulWidget {
  const PatientSessionImage({
    super.key,
    required this.image,
    required this.height,
    required this.fallback,
  });

  final ExerciseImageRef? image;
  final double height;
  final Widget fallback;

  @override
  State<PatientSessionImage> createState() => _PatientSessionImageState();
}

class _PatientSessionImageState extends State<PatientSessionImage>
    with _RequestsImage<PatientSessionImage> {
  String? _announcedFor;

  @override
  ExerciseImageRef? get requested => widget.image;

  @override
  void didUpdateWidget(PatientSessionImage old) {
    super.didUpdateWidget(old);
    requestAgainIfChanged(old.image);
  }

  void _announceOnce(ExerciseImageRef ref) {
    final String? alt = ref.altText?.trim();
    if (alt == null || alt.isEmpty || _announcedFor == ref.id) return;
    _announcedFor = ref.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        alt,
        Directionality.of(context),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final ExerciseImageRef? ref = widget.image;
    final ImageProvider? provider = ref == null
        ? null
        : ExerciseImageScope.maybeOf(context)?.providerOf(ref.id);
    if (ref == null || provider == null) return widget.fallback;
    _announceOnce(ref);
    return ExcludeSemantics(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: ExerciseImageBox(
          image: _resized(provider, context, MediaQuery.sizeOf(context).width),
          fit: BoxFit.contain,
          radius: CuraRadius.card,
          iconSize: CuraSessionDim.imageIconSize,
        ),
      ),
    );
  }
}
