// Gegenprobe zur Einordnung der Physio-Matrix (KONVENTIONEN 12): Jede
// Ausnahme greift nur für ihren Fall; ein echter Verstoß bleibt hart.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'matrix_checks.dart';
import 'physio_triage.dart';

const Size _phone = Size(390, 844);
const Size _small = Size(320, 568);
const Size _desk = Size(1280, 800);

Finding _gap(
  String a,
  List<double> ra,
  String b,
  List<double> rb, {
  String scenario = 'ph-list',
  Size size = _phone,
  double scale = 1,
}) {
  Rect r(List<double> v) => Rect.fromLTRB(v[0], v[1], v[2], v[3]);
  return triagePhysio(
    Finding(
      'Abstand ≥ 8 dp',
      '0.0 dp zwischen "$a" ${r(ra)} und "$b" ${r(rb)}',
    ),
    TriageCase(scenario, size, scale),
  );
}

Matcher _class(String cls) => isA<Finding>()
    .having((Finding f) => f.advisory, 'Richtwert', isTrue)
    .having((Finding f) => f.message, 'Klasse', startsWith('[$cls]'));
final Matcher _hard = isA<Finding>().having(
  (Finding f) => f.advisory,
  'Richtwert',
  isFalse,
);

void main() {
  const String ida = 'Ida Lang, Keine aktive Verletzung';
  const String lea = 'Lea, Eingeladen';

  test('Listenzeile: nur zwei Zeilen derselben Liste', () {
    const List<double> up = <double>[16, 200, 374, 270];
    const List<double> down = <double>[16, 270, 374, 340];
    expect(_gap(ida, up, lea, down), _class('Listenzeile'));
    expect(
      _gap('Plan, 2 Phasen · 3 Übungen', up, 'Patientendaten', down),
      _class('Listenzeile'),
    );
    // Zwei Knöpfe, Dialogknöpfe, Zeile und Knopf, verschiedene Listen.
    expect(_gap('Verwerfen', up, 'Weiter bearbeiten', down), _hard);
    expect(_gap('Teilen', up, 'Link kopieren', down), _hard);
    expect(_gap(ida, up, 'Neuer Patient', down), _hard);
    expect(_gap(ida, up, 'Patientendaten', down), _hard);
    // Nebeneinander, versetzt, überlappend oder zu niedrig.
    expect(_gap(ida, up, lea, <double>[374, 200, 700, 270]), _hard);
    expect(_gap(ida, up, lea, <double>[40, 270, 374, 340]), _hard);
    expect(_gap(ida, up, lea, <double>[16, 250, 374, 320]), _hard);
    expect(_gap(ida, up, lea, <double>[16, 270, 374, 300]), _hard);
  });

  test('Übungszeile: nur zwei Übungen derselben Liste', () {
    const List<double> up = <double>[16, 200, 374, 272];
    const List<double> down = <double>[16, 272, 374, 344];
    const String a =
        'Beckenheben einbeinig, 3 Sätze zu 8 Wiederholungen, Material Matte, '
        'mit Bild';
    expect(
      _gap(a, up, 'Seitschritt mit Band', down, scenario: 'ph-ex-list'),
      _class('Listenzeile'),
    );
    expect(
      _gap(a, up, 'Brücke, Beispiel', down, scenario: 'ph-ex-list'),
      _class('Listenzeile'),
    );
    // Eine Übungszeile über einem Knopf oder einem unbekannten Namen, versetzt
    // oder überlappend.
    expect(_gap(a, up, 'Neue Übung', down, scenario: 'ph-ex-list'), _hard);
    expect(_gap(a, up, 'Entfernen', down, scenario: 'ph-ex-new'), _hard);
    expect(_gap(a, up, 'Unbekannte Übung', down), _hard);
    expect(
      _gap(a, up, 'Seitschritt mit Band', <double>[40, 272, 374, 344]),
      _hard,
    );
    expect(
      _gap(a, up, 'Seitschritt mit Band', <double>[16, 250, 374, 322]),
      _hard,
    );
    expect(
      _gap(a, up, 'Seitschritt mit Band', <double>[16, 272, 374, 300]),
      _hard,
    );
  });

  test('Bildzeile: nur zwei Bildzeilen übereinander', () {
    const List<double> up = <double>[16, 840, 374, 920];
    const List<double> down = <double>[16, 920, 374, 1000];
    const String one = 'Bild 1 von 2, Gespeichert. Doppeltippen zum Bearbeiten';
    const String two = 'Bild 2 von 2, Gespeichert. Doppeltippen zum Bearbeiten';
    expect(
      _gap(one, up, two, down, scenario: 'ph-ex-img-stored'),
      _class('Listenzeile'),
    );
    expect(
      _gap(one, up, 'Bild hinzufügen', down, scenario: 'ph-ex-img-stored'),
      _hard,
    );
    expect(_gap(one, up, two, <double>[16, 900, 374, 980]), _hard);
  });

  test('Datumswähler: nur Tageszellen in ph-ex-assign-date', () {
    const List<double> a = <double>[16, 500, 64, 548];
    const List<double> b = <double>[64, 500, 112, 548];
    const String d1 = '21, Montag, 21. Dezember 2026';
    const String d2 = '22, Dienstag, 22. Dezember 2026';
    expect(
      _gap(d1, a, d2, b, scenario: 'ph-ex-assign-date'),
      _class('Datumswähler'),
    );
    // Andere Szenarien und andere Ziele bleiben hart.
    expect(_gap(d1, a, d2, b, scenario: 'ph-ex-new'), _hard);
    expect(_gap('Abbrechen', a, 'OK', b, scenario: 'ph-ex-assign-date'), _hard);
  });

  test('Scroll-Kante: „Filter zurücksetzen“ bis 8 dp über der Leiste', () {
    const List<double> nav = <double>[4, 764, 93, 844];
    expect(
      _gap(
        'Filter zurücksetzen',
        <double>[28, 700, 362, 760],
        'Patienten',
        nav,
        scale: 2,
      ),
      _class('Scroll-Kante'),
    );
    // Jeder andere Knopf, ein Abstand ab 8 dp und ein überdeckter Knopf: hart.
    expect(
      _gap('Abmelden', <double>[28, 700, 362, 760], 'Patienten', nav),
      _hard,
    );
    expect(
      _gap(
        'Filter zurücksetzen',
        <double>[28, 700, 362, 770],
        'Patienten',
        nav,
      ),
      _hard,
    );
  });

  test('Hinweiskarte mit Gründen: nur die Karte der Zuweisung', () {
    Finding card(String label) => triagePhysio(
      Finding(
        'Semantik-Sammelknoten',
        '5 Labels verschmolzen auf 358×238 dp: "$label"',
      ),
      const TriageCase('ph-ex-assign-error', _phone, 1),
    );
    expect(
      card(
        'Übung gespeichert, Zuweisung nicht / Zuweisung nicht möglich. Bei keinem Patienten wurde etwas geändert. / Jonas Keller: Der Plan ist abgeschlossen',
      ),
      _class('Hinweiskarte mit Gründen'),
    );
    expect(card('Eine Karte / mit / drei Zeilen'), _hard);
  });

  test('Plan-Zeile: Griff und Pfeile brauchen 8 dp', () {
    const String row = 'Brücke, 3 × 30 s, Position 1 von 2';
    const List<double> text = <double>[76, 200, 362, 270];
    expect(
      _gap(
        row,
        text,
        'Kniebeuge am Stuhl, 3 × 12 Wdh., Position 2 von 2',
        <double>[92, 270, 362, 340],
      ),
      _class('Listenzeile'),
    );
    expect(
      _gap(
        'Brücke verschieben, Position 1 von 2',
        <double>[28, 211, 76, 259],
        row,
        text,
      ),
      _hard,
    );
    expect(
      _gap(
        'Nach oben',
        <double>[300, 211, 348, 259],
        'Nach unten',
        <double>[348, 211, 396, 259],
        size: _desk,
      ),
      _hard,
    );
    expect(
      _gap('Nach unten', <double>[28, 211, 76, 259], row, text, size: _desk),
      _hard,
    );
  });

  test('Seitenleiste: nur ihre Ziele, nicht die Leiste unten', () {
    expect(
      _gap(
        'Patienten, aktuell',
        <double>[16, 104, 224, 152],
        'Übungen',
        <double>[16, 152, 224, 200],
        size: _desk,
      ),
      _class('Seitenleiste'),
    );
    expect(
      _gap(
        'Übungen',
        <double>[16, 152, 224, 200],
        'Abmelden',
        <double>[16, 200, 224, 248],
        size: _desk,
      ),
      _hard,
    );
    expect(
      _gap(
        'Chats',
        <double>[199, 764, 288, 844],
        'Konto',
        <double>[288, 764, 386, 844],
      ),
      _hard,
    );
  });

  test('Feldknopf: nur der Umschalter im eigenen Feld', () {
    const List<double> toggle = <double>[326, 268, 374, 316];
    expect(
      _gap('', <double>[16, 265, 326, 319], 'Passwort anzeigen', toggle),
      _class('Feldknopf'),
    );
    expect(
      _gap(
        'Anmelden',
        <double>[16, 316, 374, 372],
        'Passwort anzeigen',
        toggle,
      ),
      _hard,
    );
    expect(
      _gap(
        'Liste aktualisieren',
        <double>[374, 268, 422, 316],
        'Suche leeren',
        toggle,
      ),
      _hard,
    );
  });

  test('Scroll-Kante: Leiste und fester Fußknopf, sonst nichts', () {
    const List<double> tab = <double>[4, 764, 94, 844];
    expect(
      _gap(
        'Plan, Noch keine Übungen',
        <double>[16, 700, 374, 764],
        'Patienten',
        tab,
      ),
      _class('Scroll-Kante'),
    );
    // Zu nah, aber nicht an der Kante: bleibt ein Befund.
    expect(
      _gap('Abmelden', <double>[16, 700, 374, 760], 'Patienten', tab),
      _hard,
    );
    // Der feste Knopf selbst muss Abstand zur Leiste halten.
    expect(
      _gap('Neuer Patient', <double>[16, 708, 374, 764], 'Patienten', tab),
      _hard,
    );
    expect(
      _gap(
        'Neuer Patient',
        <double>[16, 715, 374, 764],
        'Patienten',
        tab,
        scale: 2,
      ),
      _class('Scroll-Kante'),
    );
    // Inhalt über dem festen Fußknopf (12 dp über dem Rand).
    expect(
      _gap(
        'Plan-Vorlage, Keine',
        <double>[16, 458, 304, 500],
        'Anlegen',
        <double>[16, 500, 304, 556],
        scenario: 'ph-new-error',
        size: _small,
      ),
      _class('Scroll-Kante'),
    );
    // Derselbe Knopf im Fluss des Inhalts braucht Abstand.
    expect(
      _gap(
        'Plan-Vorlage, Keine',
        <double>[16, 258, 304, 300],
        'Anlegen',
        <double>[16, 300, 304, 356],
        scenario: 'ph-new-error',
        size: _small,
      ),
      _hard,
    );
  });

  test('Scrim: nur die ganze Fläche hinter dem Panel', () {
    const List<double> tab = <double>[4, 764, 94, 844];
    expect(
      _gap('Schließen', <double>[0, 0, 390, 764], 'Patienten', tab),
      _class('Scrim'),
    );
    expect(
      _gap(
        'Schließen',
        <double>[326, 716, 374, 764],
        'Konto',
        <double>[296, 764, 386, 844],
        scenario: 'ph-list',
      ),
      isNot(_class('Scrim')),
    );
  });

  test('Overlay über der Shell: nur in den beiden Szenarien', () {
    Finding f(String scenario, String label) => triagePhysio(
      Finding(
        'Inhalt erreichbar',
        '"$label" Rect.fromLTRB(1.0, 2.0, 3.0, 4.0): Hit-Test in Lage 0 '
            'trifft den Inhalt nicht',
      ),
      TriageCase(scenario, _phone, 2),
    );
    expect(f('ph-plan-nav-dialog', 'Verwerfen'), _class('Overlay über Shell'));
    expect(
      f('ph-login-expired', 'Passwort anzeigen'),
      _class('Overlay über Shell'),
    );
    expect(f('ph-login-expired', 'Anmelden'), _hard);
    expect(f('ph-login-empty', 'Passwort anzeigen'), _hard);
    expect(f('ph-plan', 'Verwerfen'), _hard);
  });

  test('verdeckter Fußknopf und Tippziele unter 48 dp bleiben hart', () {
    const TriageCase k = TriageCase('ph-plan-added', _phone, 1);
    for (final Finding f in const <Finding>[
      Finding(
        'Inhalt erreichbar',
        '"Speichern" Rect.fromLTRB(16.0, 776.0, 374.0, 832.0) ist in der '
            'Ruhelage verdeckt oder außerhalb',
      ),
      Finding(
        'Ziel nicht vollständig sichtbar',
        '"Kreuzband Basis, 2 von 3" ist höher als sein Scrollbereich',
      ),
      Finding('Tap-Ziel ≥ 48 dp', '"Speichern" ist 40 dp hoch'),
    ]) {
      expect(triagePhysio(f, k), _hard);
    }
  });

  test('Kachel höher als Fenster: nur eine Kachel bei 320 dp und 200 %', () {
    const String tile =
        'Befinden, Motivation, Warnzeichen. Warnzeichen: Schmerz hoch. '
        'Befinden gut. Check-up von heute. Details öffnen';
    Finding big(String label) => Finding(
      'Ziel nicht vollständig sichtbar',
      '"$label" ist höher als sein Scrollbereich und passt nie ganz ins '
          'Sichtfenster',
    );
    expect(
      triagePhysio(big(tile), const TriageCase('ph-ov-mood', _small, 2)),
      _class('Kachel höher als Fenster'),
    );
    expect(
      triagePhysio(
        big('Letzte Notiz. Text. Anna Meyer · 21. Dezember. Details öffnen'),
        const TriageCase('ph-ov-stress', _small, 2),
      ),
      _class('Kachel höher als Fenster'),
    );
    // Andere Größe, andere Schrift, andere Ziele: hart.
    expect(
      triagePhysio(big(tile), const TriageCase('ph-ov-mood', _small, 1)),
      _hard,
    );
    expect(
      triagePhysio(big(tile), const TriageCase('ph-ov-mood', _phone, 2)),
      _hard,
    );
    expect(
      triagePhysio(big(tile), const TriageCase('ph-ov-mood', _desk, 2)),
      _hard,
    );
    expect(
      triagePhysio(
        big('Kreuzband Basis, 2 von 3'),
        const TriageCase('ph-plan-added', _small, 2),
      ),
      _hard,
    );
    expect(
      triagePhysio(
        big('Befinden, Motivation, Warnzeichen. Warnzeichen'),
        const TriageCase('ph-ov-mood', _small, 2),
      ),
      _hard,
    );
    // Eine andere Prüfung zum selben Ziel bleibt hart.
    expect(
      triagePhysio(
        const Finding(
          'Tap-Ziel ≥ 48 dp',
          '"Befinden, Motivation, Warnzeichen. Details öffnen" ist 40 dp hoch',
        ),
        const TriageCase('ph-ov-mood', _small, 2),
      ),
      _hard,
    );
  });
}
