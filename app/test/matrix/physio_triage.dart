// Einordnung der Matrix-Befunde des Physio-Bereichs (KONVENTIONEN 12: eng
// gefasst, mit Gegenprobe in `physio_triage_test.dart`). Freigegebene
// Ausnahmen vom Abstand 8 dp (E-V3-10a Nr. 1) werden zu Richtwerten, alles
// andere bleibt hart:
//  * Listenzeile: zwei ganzflächige Zeilen **derselben** Liste direkt
//    übereinander (Patienten, Patientenseite, Katalog, Plan-Zeilen).
//  * Seitenleiste: zwei Ziele der Seitenleiste direkt übereinander.
//  * Feldknopf: Umschalter im Rand seines eigenen Feldes.
//  * Scroll-Kante: ein Ziel des Scrollinhalts reicht bis an die feste Leiste
//    bzw. den festen Knopf darunter.
//  * Scrim: die Fläche hinter einem Panel („Schließen“) reicht an die Leiste.
//  * Kachel höher als Fenster (F2-8d): eine Kachel der Patientenübersicht ist
//    bei 320 dp Breite und 200 % Schrift höher als der Scrollbereich (Kachel 2
//    536 dp, mit vier Warngründen 664 dp bei 488 dp Sichthöhe). Ab 130 % ist
//    nichts gekürzt (UI-L7-18), die Kachel bleibt ein Ziel (UI-L7-6); sie ist
//    erreichbar und scrollt durch, nur nie ganz im Bild. Offen für den
//    `ui-designer`; Richtwert, bis er entschieden hat.
// Dazu ein Messfall, der kein Abstand ist: die Anmeldung bzw. der Dialog über
// der Shell (Szenario-Liste). Eine Zeile, die nie ganz ins Sichtfenster passt,
// und ein verdeckter Fußknopf sind keine Ausnahmen mehr (behoben in F2-7K).
import 'dart:ui';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';

import 'matrix_checks.dart';

/// Lauf, aus dem der Befund stammt.
class TriageCase {
  const TriageCase(this.scenario, this.size, this.scale);

  final String scenario;
  final Size size;
  final double scale;
}

const Set<String> _navLabels = <String>{
  'Patienten',
  'Übungen',
  'Chats',
  'Konto',
};

/// Feste Knöpfe am Fuß einer Seite (Brief 6.1, 7.1, 9.6).
const Set<String> _footerLabels = <String>{
  'Speichern',
  'Neuer Patient',
  'Anlegen',
};

const Set<String> _fieldToggles = <String>{
  'Passwort anzeigen',
  'Passwort verbergen',
  'Suche leeren',
};

const Set<String> _pageRows = <String>{
  'Plan',
  'Akte',
  'Hauptphysio',
  'Patientendaten',
};

/// Szenarien, in denen die Anmeldung bzw. ein Dialog über der Shell liegt. Die
/// Erreichbarkeitsprüfung scrollt dort den Bereich **unter** dem Overlay; dass
/// die Ziele treffen, belegt `test/dev/physio_scenarios_test.dart`.
const Map<String, Set<String>> _overlayTargets = <String, Set<String>>{
  'ph-login-expired': <String>{'Passwort anzeigen', 'anna@praxis.test', ''},
  'ph-plan-nav-dialog': <String>{'Verwerfen', 'Weiter bearbeiten'},
};

const double _touch = 47.9;
const double _same = 1.5;

/// Seitenleiste: höchstens 240 dp breit.
const double _sideNavRight = 241;

final Set<String> _patientNames = <String>{
  for (final p in PhysioFakeBackend.standard().patients.values)
    <String>[p.firstName, ?p.lastName].join(' '),
};

String _first(String label) => label.split(', ').first;

bool _isNav(String label) =>
    _navLabels.contains(label) ||
    (label.endsWith(', aktuell') && _navLabels.contains(_first(label)));

/// Art der Listenzeile, `null` = keine Zeile.
String? _rowKind(String label) {
  if (_pageRows.contains(_first(label)) &&
      (label.contains(', ') || label == 'Patientendaten')) {
    return 'Patientenseite';
  }
  if (label.contains(', ') && _patientNames.contains(_first(label))) {
    return 'Patient';
  }
  if (label.endsWith(', hinzufügen')) return 'Katalog';
  if (!label.contains('verschieben') &&
      RegExp(r', Position \d+ von \d+$').hasMatch(label)) {
    return 'Planzeile';
  }
  return null;
}

final RegExp _pair = RegExp(
  r'zwischen "([^"]*)" Rect\.fromLTRB\(([-\d., ]+)\)'
  r'.* und "([^"]*)" Rect\.fromLTRB\(([-\d., ]+)\)',
);

Rect _rect(String s) {
  final List<double> v = s.split(', ').map(double.parse).toList();
  return Rect.fromLTRB(v[0], v[1], v[2], v[3]);
}

Finding _advisory(Finding f, String cls) =>
    Finding(f.check, '[$cls] ${f.message}', advisory: true);

final RegExp _oversize = RegExp(
  r'^"(.*)" ist höher als sein Scrollbereich und passt nie ganz ins '
  r'Sichtfenster$',
  dotAll: true,
);

/// Titel der Kacheln 2 bis 8 (Kachel 4 in ihren drei Fassungen).
const List<String> _tileTitles = <String>[
  SP.tileWellbeing,
  SP.tilePain,
  SP.tileTrainingAppointment,
  SP.tileTrainingBinding,
  SP.tileTrainingInjury,
  SP.tileExercises,
  SP.tilePhase,
  SP.tileQuestions,
  SP.tileNote,
];

/// Das Label einer Kachel: ihr Titel am Anfang, „Details öffnen“ am Ende.
bool _isTileLabel(String label) =>
    label.endsWith('. ${SP.openDetails}') && _tileTitles.any(label.startsWith);

/// Ordnet [f] ein; ohne passende freigegebene Klasse bleibt er hart.
Finding triagePhysio(Finding f, TriageCase k) {
  final RegExpMatch? big = f.check == 'Ziel nicht vollständig sichtbar'
      ? _oversize.firstMatch(f.message)
      : null;
  if (big != null &&
      _isTileLabel(big.group(1)!) &&
      k.scale >= 2 &&
      k.size.width <= 320) {
    return _advisory(f, 'Kachel höher als Fenster');
  }
  final Set<String> overlay = _overlayTargets[k.scenario] ?? const <String>{};
  if (overlay.any((String l) => f.message.startsWith('"$l" Rect')) &&
      ((f.check == 'Inhalt erreichbar' &&
              RegExp(r'Hit-Test in Lage \d+ trifft den Inhalt nicht')
                  .hasMatch(f.message)) ||
          (f.check == 'Tap-Ziel ≥ 48 dp' &&
              f.message.contains('im Scrollweg')))) {
    return _advisory(f, 'Overlay über Shell');
  }
  // Beim Scrollen unter dem Overlay stammen die Rechtecke eines Paars aus
  // verschiedenen Lagen und überlappen; im echten Formular (dieselben Felder in
  // `ph-login-empty`, dort hart geprüft) tun sie das nie.
  final RegExpMatch? m = f.check == 'Abstand ≥ 8 dp'
      ? _pair.firstMatch(f.message)
      : null;
  if (m != null &&
      k.scale == 2 &&
      overlay.contains(m.group(1)) &&
      overlay.contains(m.group(3)) &&
      _rect(m.group(2)!).overlaps(_rect(m.group(4)!))) {
    return _advisory(f, 'Overlay über Shell');
  }
  if (m == null) return f;
  final String? cls = _gapClass(
    m.group(1)!,
    _rect(m.group(2)!),
    m.group(3)!,
    _rect(m.group(4)!),
    k,
  );
  return cls == null ? f : _advisory(f, cls);
}

String? _gapClass(String la, Rect a, String lb, Rect b, TriageCase k) {
  // Oben/unten sortieren.
  final bool aFirst = a.top <= b.top;
  final Rect top = aFirst ? a : b;
  final Rect bottom = aFirst ? b : a;
  final String topLabel = aFirst ? la : lb;
  final String bottomLabel = aFirst ? lb : la;
  final bool stacked =
      top.bottom <= bottom.top + 0.5 &&
      (a.left - b.left).abs() < _same &&
      (a.right - b.right).abs() < _same;
  final bool full = a.height >= _touch && b.height >= _touch;

  if (stacked && full) {
    if (_isNav(la) && _isNav(lb) && a.right < _sideNavRight) {
      return 'Seitenleiste';
    }
    final String? ka = _rowKind(la);
    if (ka != null && ka == _rowKind(lb)) return 'Listenzeile';
  }
  // Plan-Zeilen: Variante eingerückt, rechts bündig.
  if (full &&
      _rowKind(la) == 'Planzeile' &&
      _rowKind(lb) == 'Planzeile' &&
      top.bottom <= bottom.top + 0.5 &&
      (a.right - b.right).abs() < _same) {
    return 'Listenzeile';
  }
  for (final (String toggle, Rect t, String other, Rect field)
      in <(String, Rect, String, Rect)>[(la, a, lb, b), (lb, b, la, a)]) {
    // Das Feld endet links am Umschalter, auf gleicher Höhe.
    if (_fieldToggles.contains(toggle) &&
        !_isNav(other) &&
        _rowKind(other) == null &&
        (field.right - t.left).abs() < _same &&
        ((field.center.dy - t.center.dy).abs() < _same ||
            // Beide unten an der Scroll-Kante angeschnitten.
            (t.height < _touch && (field.bottom - t.bottom).abs() < 0.5))) {
      return 'Feldknopf';
    }
  }
  final double h = k.size.height;
  final bool nav = _isNav(bottomLabel) && bottom.top > h / 2;
  if (nav &&
      topLabel == 'Schließen' &&
      top.top < _same &&
      top.left < _same &&
      top.width > k.size.width - _same) {
    return 'Scrim';
  }
  // Leiste unten, darüber ein Ziel des Scrollinhalts bis an ihre Kante.
  if (nav &&
      !_isNav(topLabel) &&
      (top.bottom - bottom.top).abs() < 0.5 &&
      (!_footerLabels.contains(topLabel) || _scrollsWithContent(topLabel, k))) {
    return 'Scroll-Kante';
  }
  // Fester Fußknopf: sitzt 12 dp über dem unteren Rand bzw. über der Leiste.
  // Der Inhalt läuft bis an seine Oberkante oder darunter hindurch.
  for (final (String foot, Rect fr, String other, Rect o)
      in <(String, Rect, String, Rect)>[(la, a, lb, b), (lb, b, la, a)]) {
    final bool fixed =
        _footerLabels.contains(foot) &&
        ((h - _footerGap - fr.bottom).abs() < 0.5 ||
            (h - _navHeight - _footerGap - fr.bottom).abs() < 0.5);
    if (fixed &&
        !_isNav(other) &&
        !_footerLabels.contains(other) &&
        o.bottom >= fr.top - 0.5) {
      return 'Scroll-Kante';
    }
  }
  return null;
}

const double _footerGap = 12;
const double _navHeight = 80;

/// „Neuer Patient“ steht ab 130 % im Scrollinhalt der Liste (E-V3-10a Nr. 11),
/// „Speichern“ am Ende des Panels „Patientendaten“; sonst sind diese Knöpfe
/// fest und halten Abstand zur Leiste.
bool _scrollsWithContent(String label, TriageCase k) =>
    (label == 'Neuer Patient' &&
        k.scale >= 1.3 &&
        k.scenario.startsWith('ph-list')) ||
    (label == 'Speichern' && k.scenario.startsWith('ph-patient-data'));
