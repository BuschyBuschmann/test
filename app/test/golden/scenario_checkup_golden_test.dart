// Goldens „Tages-Check-up, Hinweis, Kürzung, Frage an meinen Physio“ (F2-6d,
// Kandidaten zur Sichtung durch den `ui-designer` und Freigabe durch den
// Nutzer; Brief E-V3-9, UI-L5-41): die Karte auf Heute (angeboten, begonnen,
// wird gesendet, wartet, gesendet; A und D), die sechs Fragen des Sheets, der
// feste Hinweis, „Heute nicht“, die Kürzung auf Heute und im Detail, die
// Profil-Zeile und die Frage-Seite in allen Zuständen. Hell für jedes
// Szenario; dunkel, Hoher Kontrast, 320 dp und 200 % Schrift für die tragenden
// Zustände.
//
// Ausschnitt: Der Schnitt liegt zwischen Elementen und der gewählte Zustand
// steht im Bild. Heute zeigt bei großer Schrift und bei 320 dp die Gruppe aus
// hinweis, Kürzung und Karte (der erste vorhandene Marker, Lage knapp unter
// dem oberen Rand); das Sheet zeigt bei großer Schrift die Skala mit der
// gewählten Antwort (nicht nur den Fragetext) und, mit dem Zusatz `-bottom`,
// das Ende mit „Weiter“; die Frage-Seite zeigt die Liste (Überschrift „Deine
// Fragen“ oben) mit dem Zusatz `_list`.
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:flutter/widgets.dart' show Key, Size, SizedBox, ValueKey;
import 'package:flutter_test/flutter_test.dart';

import '../support/precache_images.dart';
import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

/// Marker der Gruppe oben auf Heute: Hinweis, Kürzung, Karte.
const ValueKey<String> _warning = ValueKey<String>('daily-warning');
const ValueKey<String> _shortened = ValueKey<String>('daily-shortened');
const ValueKey<String> _entry = ValueKey<String>('daily-checkup-entry');

/// Das oberste Element der Gruppe, das im Szenario vorkommt (Hinweis vor
/// Kürzung vor Karte).
Finder _topOfGroup() {
  for (final Key k in <Key>[_warning, _shortened, _entry]) {
    if (find.byKey(k).evaluate().isNotEmpty) return find.byKey(k);
  }
  return find.byKey(_entry);
}

/// Detailzeile der Kürzung im Übungsdetail.
Finder _shortDetail() => find.textContaining('Heute gekürzt');

/// Überschrift der Liste „Alle Übungen“ (Heute D).
Finder _allExercises() => find.text(S.allExercises);

/// Überschrift der Liste „Deine Fragen“.
Finder _listHeading() => find.text(S.askListTitle);

/// Heute: Szenarien, die oben eine Gruppe aus Hinweis, Kürzung und Karte
/// zeigen.
const Set<String> _today = <String>{
  'dc-entry',
  'dc-entry-d',
  'dc-begun',
  'dc-begun-d',
  'dc-sending',
  'dc-waiting',
  'dc-waiting-d',
  'dc-sent',
  'dc-sent-d',
  'dc-warn-pain',
  'dc-warn-pain-d',
  'dc-warn-swelling',
  'dc-warn-offline',
  'dc-mood-low',
  'dc-skip-undo',
  'dc-newday',
  'kz-today',
  'kz-today-d',
  'kz-today-plain',
  'kz-today-plain-d',
  'kz-pain5',
  'kz-offline',
};

/// Heute nach „Fertig“: die Snackbar „Gespeichert“ ist vor dem Bild abgelaufen
/// (sie deckte sonst die Übungen ab); der Zustand der Karte bleibt.
const Set<String> _saved = <String>{
  'dc-sending',
  'dc-waiting',
  'dc-waiting-d',
  'dc-sent',
  'dc-sent-d',
  'dc-warn-pain',
  'dc-warn-pain-d',
  'dc-warn-swelling',
  'dc-warn-offline',
  'dc-mood-low',
  'kz-today',
  'kz-today-d',
  'kz-today-plain',
  'kz-today-plain-d',
  'kz-pain5',
  'kz-offline',
  'kz-detail',
  'kz-detail-plain',
  'kz-detail-lighter',
};

/// Sheet des Tages-Check-ups.
bool _isQuestionSheet(String id) => id.startsWith('dc-q');

/// Detail mit Kürzung.
bool _isDetail(String id) => id.startsWith('kz-detail');

/// Frage-Seite.
bool _isPage(String id) =>
    id.startsWith('fq-') && !id.startsWith('fq-profile-row');

/// Ein Golden dieses Bereichs. [name] ist die Bilddatei ohne Endung.
/// [reveal] erzwingt den Ausschnitt auch bei Größe 1 und 390 dp (Heute D).
void _golden(
  String id, {
  String suffix = '',
  Size size = Viewports.phone,
  double scale = 1,
  ThemeChoice theme = ThemeChoice.light,
  bool hc = false,
  GoldenScroll? scroll,
  bool listView = false,
  bool bottom = false,
}) {
  final bool tight = scale > 1 || size != Viewports.phone;
  Finder Function()? target;
  double? alignment;
  GoldenScroll? sc = scroll;
  if (_today.contains(id)) {
    // Heute D steht auch bei 390 dp unter der Sichtfläche, Heute A erst bei
    // großer Schrift oder 320 dp: das oberste Element der Gruppe kommt nach
    // oben.
    if (listView) {
      // Heute D: die Liste „Alle Übungen“ mit den gekürzten Zeilen.
      target = _allExercises;
      alignment = 0.04;
    } else if (tight ||
        id.endsWith('-d') ||
        id.startsWith('kz-') ||
        id.startsWith('dc-warn')) {
      // Mit Hinweis und Kürzung rutschen die Übungszeilen sonst unter die
      // Leiste: die Gruppe kommt nach oben, die Zeilen stehen darunter.
      target = _topOfGroup;
      alignment = 0.04;
    }
  } else if (_isQuestionSheet(id)) {
    if (bottom) {
      sc = GoldenScroll.sheetBottom;
    } else {
      sc = GoldenScroll.sheetTop;
    }
  } else if (_isDetail(id)) {
    if (tight) {
      target = _shortDetail;
      alignment = 0.3;
    } else {
      sc = GoldenScroll.sheetTop;
    }
  } else if (_isPage(id)) {
    if (listView) {
      target = _listHeading;
      alignment = 0.02;
    } else if (bottom) {
      sc = GoldenScroll.pageBottom;
    }
  }
  scenarioGolden(
    '$id$suffix',
    PreviewConfig(
      scenarioId: id,
      theme: theme,
      highContrast: hc,
      textScale: scale,
    ),
    size: size,
    reveal: target,
    revealAlignment: alignment,
    scroll: sc,
    snackbarGone: _saved.contains(id),
  );
}

void main() {
  group('Szenario-Goldens Check-up, Hinweis, Kürzung, Frage (F2-6d)', () {
    const List<String> all = <String>[
      'dc-entry',
      'dc-entry-d',
      'dc-begun',
      'dc-begun-d',
      'dc-q1-empty',
      'dc-q1',
      'dc-q2-empty',
      'dc-q2',
      'dc-q2-high',
      'dc-q3-empty',
      'dc-q3',
      'dc-q4',
      'dc-q5',
      'dc-q6',
      'dc-sending',
      'dc-waiting',
      'dc-waiting-d',
      'dc-sent',
      'dc-sent-d',
      'dc-warn-pain',
      'dc-warn-pain-d',
      'dc-warn-swelling',
      'dc-warn-offline',
      'dc-mood-low',
      'dc-skip',
      'dc-skip-d',
      'dc-skip-undo',
      'dc-newday',
      'kz-today',
      'kz-today-d',
      'kz-today-plain',
      'kz-today-plain-d',
      'kz-pain5',
      'kz-offline',
      'kz-detail',
      'kz-detail-plain',
      'kz-detail-lighter',
      'fq-profile-row',
      'fq-profile-row-count',
      'fq-empty',
      'fq-error',
      'fq-stale',
      'fq-offline',
      'fq-list',
      'fq-sent-open',
      'fq-discussed',
      'fq-text',
      'fq-near-limit',
      'fq-too-long',
      'fq-rejected',
      'fq-keyboard',
    ];
    for (final String id in all) {
      _golden(id);
    }

    // Laden: statische Platzhalter, danach der Fortschrittskreis (Dauerschleife
    // in fester Phase, kein Settle; das Skript braucht je Schritt einige
    // Frames).
    for (final (String, ThemeChoice) v in <(String, ThemeChoice)>[
      ('fq-loading', ThemeChoice.light),
      ('fq-loading_dark', ThemeChoice.dark),
    ]) {
      testWidgets('scenario_${v.$1}', (WidgetTester tester) async {
        setViewport(tester, Viewports.phone);
        await tester.pumpWidget(
          PreviewApp(
            config: PreviewConfig(scenarioId: 'fq-loading', theme: v.$2),
          ),
        );
        await tester.pump();
        for (int i = 0; i < 80; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        // Feste Phase des Rings: nach 600 ms mehr steht ein deutlicher Bogen.
        await tester.pump(const Duration(milliseconds: 600));
        await precacheImages(tester, loops: true);
        await expectLater(
          find.byType(PreviewApp),
          matchesGoldenFile('goldens/scenario_${v.$1}.png'),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    // Ende des Inhalts und Liste der Frage-Seite (bei 390 dp steht sie unter
    // der Eingabe).
    for (final String id in <String>['fq-stale', 'fq-offline', 'fq-list']) {
      _golden(id, suffix: '_list', listView: true);
    }

    // Heute D: die Liste mit den gekürzten Zeilen unter der Übungskarte.
    for (final String id in <String>['kz-today-d', 'kz-today-plain-d']) {
      _golden(id, suffix: '_list', listView: true);
    }

    // Dunkel.
    const List<String> dark = <String>[
      'dc-entry',
      'dc-begun-d',
      'dc-q1',
      'dc-q2',
      'dc-q3',
      'dc-q6',
      'dc-sent',
      'dc-warn-pain',
      'dc-skip',
      'kz-today',
      'kz-today-plain-d',
      'kz-detail',
      'fq-profile-row-count',
      'fq-empty',
      'fq-error',
      'fq-list',
      'fq-too-long',
    ];
    for (final String id in dark) {
      _golden(id, suffix: '_dark', theme: ThemeChoice.dark);
    }
    _golden(
      'fq-list',
      suffix: '_list_dark',
      theme: ThemeChoice.dark,
      listView: true,
    );

    // Hoher Kontrast (hell).
    const List<String> hc = <String>[
      'dc-entry',
      'dc-q2',
      'dc-q3',
      'dc-warn-pain',
      'kz-today',
      'kz-detail',
      'fq-profile-row-count',
      'fq-list',
      'fq-too-long',
    ];
    for (final String id in hc) {
      _golden(id, suffix: '_hc', hc: true);
    }
    _golden('fq-list', suffix: '_list_hc', hc: true, listView: true);

    // 320 dp.
    const List<String> small = <String>[
      'dc-entry',
      'dc-entry-d',
      'dc-begun',
      'dc-q1',
      'dc-q2',
      'dc-q3',
      'dc-q6',
      'dc-sent',
      'dc-warn-pain',
      'kz-today',
      'kz-today-plain',
      'kz-detail',
      'fq-profile-row-count',
      'fq-empty',
      'fq-error',
      'fq-list',
      'fq-too-long',
      'fq-keyboard',
    ];
    for (final String id in small) {
      _golden(id, suffix: '_320', size: Viewports.small);
    }
    _golden(
      'fq-list',
      suffix: '_list_320',
      size: Viewports.small,
      listView: true,
    );

    // Schrift 200 %.
    const List<String> scale2 = <String>[
      'dc-entry',
      'dc-begun',
      'dc-q1',
      'dc-q2',
      'dc-q3',
      'dc-q5',
      'dc-q6',
      'dc-waiting',
      'dc-warn-pain',
      'kz-today',
      'kz-detail',
      'fq-empty',
      'fq-list',
      'fq-too-long',
    ];
    for (final String id in scale2) {
      _golden(id, suffix: '_scale2', scale: 2);
    }
    _golden('fq-list', suffix: '_list_scale2', scale: 2, listView: true);
    // Die gehaltene Frage steht bei 200 % unter der Eingabe.
    _golden('fq-rejected', suffix: '_scale2', scale: 2, listView: true);

    // Ende des Sheets: „Weiter“ bzw. „Fertig“ und „Zurück“ (bei 320 dp und bei
    // 200 % am Ende des Scrollinhalts).
    for (final String id in <String>['dc-q2', 'dc-q6']) {
      _golden(id, suffix: '_320-bottom', size: Viewports.small, bottom: true);
      _golden(id, suffix: '_scale2-bottom', scale: 2, bottom: true);
    }
    _golden('fq-list', suffix: '_scale2-bottom', scale: 2, bottom: true);
  });
}
