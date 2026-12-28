// Statische Regel für das Android-Manifest (F2-10e M3, N1): Release-Builds
// dürfen ins Netz, lokale Gesundheitsdaten verlassen das Gerät weder über das
// Backup noch über den Gerätetransfer, kein Klartext-Verkehr.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _res = 'android/app/src/main/res/xml';

String _withoutComments(String xml) =>
    xml.replaceAll(RegExp('<!--.*?-->', dotAll: true), '');

List<String> manifestViolations(String xml) {
  final String m = _withoutComments(xml);
  return <String>[
    if (!RegExp(
      r'<uses-permission\s+android:name="android\.permission\.INTERNET"\s*/>',
    ).hasMatch(m))
      'INTERNET fehlt',
    if (!m.contains('android:allowBackup="false"')) 'allowBackup nicht false',
    if (!m.contains('android:fullBackupContent="@xml/backup_rules"'))
      'fullBackupContent fehlt',
    if (!m.contains('android:dataExtractionRules="@xml/data_extraction_rules"'))
      'dataExtractionRules fehlt',
    if (m.contains('usesCleartextTraffic')) 'usesCleartextTraffic gesetzt',
    if (m.contains('networkSecurityConfig')) 'networkSecurityConfig gesetzt',
  ];
}

const List<String> _domains = <String>[
  'root',
  'file',
  'database',
  'sharedpref',
  'external',
  'device_root',
  'device_file',
  'device_database',
  'device_sharedpref',
];

/// Bereiche, die [section] nicht vollständig ausschließt.
List<String> notExcluded(String xml, String section) {
  final String x = _withoutComments(xml);
  final String body =
      RegExp('<$section>(.*?)</$section>', dotAll: true).firstMatch(x)?[1] ??
      '';
  return <String>[
    for (final String d in _domains)
      if (!body.contains('<exclude domain="$d" path="."/>')) d,
    if (body.contains('<include')) 'include',
  ];
}

void main() {
  test('Haupt-Manifest: INTERNET, kein Backup, kein Klartext', () {
    expect(
      manifestViolations(
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
      ),
      isEmpty,
    );
  });

  test('kein Build-Typ erlaubt Klartext-Verkehr', () {
    for (final String type in <String>['debug', 'profile']) {
      expect(
        File('android/app/src/$type/AndroidManifest.xml').readAsStringSync(),
        isNot(contains('usesCleartextTraffic')),
        reason: type,
      );
    }
  });

  test('Backup und Gerätetransfer schließen jeden Bereich aus', () {
    final String legacy = File('$_res/backup_rules.xml').readAsStringSync();
    expect(notExcluded(legacy, 'full-backup-content'), isEmpty);
    final String rules = File('$_res/data_extraction_rules.xml')
        .readAsStringSync();
    expect(notExcluded(rules, 'cloud-backup'), isEmpty);
    expect(notExcluded(rules, 'device-transfer'), isEmpty);
  });

  test('Selbsttest: die Regeln erkennen Verstöße', () {
    expect(
      manifestViolations(
        '<!-- <uses-permission android:name="android.permission.INTERNET"/> '
        'android:allowBackup="false" -->'
        '<application android:usesCleartextTraffic="true"/>',
      ),
      <String>[
        'INTERNET fehlt',
        'allowBackup nicht false',
        'fullBackupContent fehlt',
        'dataExtractionRules fehlt',
        'usesCleartextTraffic gesetzt',
      ],
    );
    expect(
      notExcluded('<cloud-backup></cloud-backup>', 'cloud-backup'),
      _domains,
    );
  });
}
