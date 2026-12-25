// Lieferant für [ExerciseThumbnailScope]: die Titelbilder der Physio-Sitzung,
// für die Kachel (48 dp, `cover`) dekodiert. Ohne eigenes Layout.
import 'package:flutter/widgets.dart';

import '../../theme/cura_component_metrics.dart';
import '../../ui/components/cover_sized.dart';
import '../state/exercise_thumbnails.dart';
import 'exercise_thumbnails.dart';

class ExerciseThumbnailHost extends StatelessWidget {
  const ExerciseThumbnailHost({
    super.key,
    required this.thumbnails,
    required this.child,
  });

  final ExerciseThumbnails thumbnails;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    return ListenableBuilder(
      listenable: thumbnails,
      // Je Meldung eine neue Funktion: die abhängigen Zeilen bauen neu.
      builder: (BuildContext context, Widget? child) => ExerciseThumbnailScope(
        lookup: (String exerciseId) {
          final ImageProvider? full = thumbnails.peek(exerciseId);
          return full == null
              ? null
              : coverSized(
                  full,
                  logicalSize: CuraDim.imageTile,
                  devicePixelRatio: dpr,
                );
        },
        onVisible: thumbnails.setVisible,
        child: child!,
      ),
      child: child,
    );
  }
}
