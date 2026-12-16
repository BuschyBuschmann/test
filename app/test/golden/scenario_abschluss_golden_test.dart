// Goldens „Abschluss und Check-up nach der Einheit“ (F2-5c3, Kandidaten zur
// Sichtung durch den `ui-designer` und Freigabe durch den Nutzer): der
// Abschluss als Vollbild (mit und ohne Zeit, „1 von 3“, Streak 1, Wochenziel,
// Phasen-Abschluss, Return to Sport), das Sheet „Wie lief’s?“ (leer, Gesicht
// gewählt, Details zu und offen, Gewicht erhöht, Gründe, Schmerz-Vorbelegung)
// und der Eintrag auf Heute (angeboten, wird gesendet, wartet, gesendet; A und
// D). Hell für jedes Szenario; dunkel, Hoher Kontrast, 320 dp und 200 % Schrift
// für die tragenden Zustände (Querschnitt-Tabelle des Briefs
// `design-brief-v3-ergaenzung-4.md`, 1.2).
//
// Ausschnitt: Startausschnitt, wie ihn das Skript hinterlässt. Das Sheet steht
// über dem Abschluss.
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

/// Sheet-Szenarien: das Bild zeigt den Anfang des Sheets (die Tipps des
/// Skripts lassen den Inhalt sonst bei der zuletzt getippten Stelle stehen).
const Set<String> _sheets = <String>{
  'cn-empty',
  'cn-rating',
  'cn-details',
  'cn-details-set',
  'cn-skipped',
  'cn-pain-prefill',
  'cn-today-details',
};

/// Sheet-Szenarien, deren Bild auf eine Stelle der Details scrollt (die
/// Antworten stehen sonst unter dem Sichtfenster): Text des Ankers. Das
/// Sheet-Szenario `cn-pain-prefill` bleibt dagegen stehen, wie das Sheet beim
/// Aufklappen die vorbelegte Wahl selbst in den Blick holt.
final Map<String, String> _anchors = <String, String>{
  'cn-details': 'Kniebeuge am Stuhl',
  'cn-details-set': 'Kniebeuge am Stuhl',
  'cn-today-details': 'Kniebeuge am Stuhl',
  'cn-skipped': S.cuWhySkipped,
};

/// Szenarien, deren Scrollstand das Sheet selbst setzt.
const Set<String> _keepScroll = <String>{'cn-pain-prefill'};

/// Heute-Szenarien mit dem Eintrag zur Einheit: Titel des Eintrags.
final Map<String, String> _entries = <String, String>{
  'cn-saved': S.checkupDone,
  'cn-saved-d': S.checkupDone,
  'cn-entry-sending': S.checkupDone,
  'cn-entry-waiting': S.checkupDone,
  'cn-entry-offered': S.cuEntryTitle,
  'cn-entry-offered-d': S.cuEntryTitle,
};

/// Ein Golden dieses Bereichs. [name] ist die Bilddatei ohne Endung.
void _golden(
  String id, {
  String suffix = '',
  Size size = Viewports.phone,
  double scale = 1,
  ThemeChoice theme = ThemeChoice.light,
  bool hc = false,
  GoldenScroll? scroll,
}) {
  final String? entry = _entries[id];
  // Heute D steht auch bei 390 dp unter der Sichtfläche: der Eintrag wird
  // immer in den Blick gescrollt.
  final bool reveal =
      entry != null &&
      (scale > 1 || size != Viewports.phone || id.endsWith('-d'));
  final String? anchor = scroll == null ? _anchors[id] : null;
  scenarioGolden(
    '$id$suffix',
    PreviewConfig(
      scenarioId: id,
      theme: theme,
      highContrast: hc,
      textScale: scale,
    ),
    size: size,
    reveal: reveal
        ? () => find.text(entry)
        : (anchor == null ? null : () => find.text(anchor).first),
    revealAlignment: reveal ? 0.3 : (anchor == null ? null : 0.0),
    scroll:
        scroll ??
        (anchor != null || _keepScroll.contains(id)
            ? null
            : (_sheets.contains(id) ? GoldenScroll.sheetTop : null)),
  );
}

void main() {
  group('Szenario-Goldens Abschluss und Check-up (F2-5c3, Kandidaten)', () {
    const List<String> all = <String>[
      'ab-guided',
      'ab-guided-partial',
      'ab-today-all',
      'ab-today-early',
      'ab-streak-one',
      'ab-week-goal',
      'ab-phase-done',
      'ab-rts',
      'cn-empty',
      'cn-rating',
      'cn-details',
      'cn-details-set',
      'cn-skipped',
      'cn-pain-prefill',
      'cn-saved',
      'cn-saved-d',
      'cn-entry-sending',
      'cn-entry-waiting',
      'cn-entry-offered',
      'cn-entry-offered-d',
      'cn-today-details',
    ];
    for (final String id in all) {
      _golden(id);
    }

    const List<String> dark = <String>[
      'ab-guided',
      'ab-today-early',
      'ab-week-goal',
      'ab-phase-done',
      'cn-empty',
      'cn-rating',
      'cn-details',
      'cn-pain-prefill',
      'cn-saved',
      'cn-entry-offered',
      'cn-entry-offered-d',
    ];
    for (final String id in dark) {
      _golden(id, suffix: '_dark', theme: ThemeChoice.dark);
    }

    const List<String> hc = <String>[
      'ab-guided',
      'ab-week-goal',
      'cn-empty',
      'cn-details',
      'cn-entry-offered',
      'cn-entry-waiting',
    ];
    for (final String id in hc) {
      _golden(id, suffix: '_hc', hc: true);
    }

    const List<String> small = <String>[
      'ab-guided',
      'ab-guided-partial',
      'ab-today-early',
      'ab-week-goal',
      'ab-phase-done',
      'ab-rts',
      'cn-empty',
      'cn-rating',
      'cn-details',
      'cn-skipped',
      'cn-pain-prefill',
      'cn-saved',
      'cn-entry-waiting',
      'cn-entry-offered',
      'cn-entry-offered-d',
    ];
    for (final String id in small) {
      _golden(id, suffix: '_320', size: Viewports.small);
    }

    const List<String> scale2 = <String>[
      'ab-guided',
      'ab-guided-partial',
      'ab-week-goal',
      'cn-empty',
      'cn-rating',
      'cn-details',
      'cn-skipped',
      'cn-saved',
      'cn-entry-offered',
    ];
    for (final String id in scale2) {
      _golden(id, suffix: '_scale2', scale: 2);
    }

    // Ende des Inhalts: bei 320 dp (Höhe unter 640 dp) und bei 200 % Schrift
    // stehen die Knöpfe am Ende des Scrollinhalts.
    for (final String id in <String>['ab-guided', 'ab-guided-partial']) {
      _golden(
        id,
        suffix: '_320-bottom',
        size: Viewports.small,
        scroll: GoldenScroll.pageBottom,
      );
      _golden(
        id,
        suffix: '_scale2-bottom',
        scale: 2,
        scroll: GoldenScroll.pageBottom,
      );
    }
    for (final String id in <String>['cn-empty', 'cn-details', 'cn-skipped']) {
      _golden(
        id,
        suffix: '_320-bottom',
        size: Viewports.small,
        scroll: GoldenScroll.sheetBottom,
      );
      _golden(
        id,
        suffix: '_scale2-bottom',
        scale: 2,
        scroll: GoldenScroll.sheetBottom,
      );
    }
    _golden('cn-details', suffix: '-bottom', scroll: GoldenScroll.sheetBottom);
    _golden(
      'cn-details-set',
      suffix: '-bottom',
      scroll: GoldenScroll.sheetBottom,
    );
  });
}
