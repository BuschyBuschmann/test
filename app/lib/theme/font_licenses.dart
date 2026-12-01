// Lizenzregistrierung der gebündelten Fonts (SIL OFL 1.1, Plan 8.6, A-24;
// Brief v3 10.2). Eine Lizenzdatei deckt beide Familien ab (Barlow und Barlow
// Condensed, gleiches Projekt). Der Lizenztext liegt unverändert unter
// `assets/fonts/` und erscheint in der Lizenzseite der App
// (`showLicensePage`).
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Asset-Pfade der Lizenztexte, je Schrift.
const Map<String, String> kFontLicenseAssets = <String, String>{
  'Barlow, Barlow Condensed': 'assets/fonts/OFL-Barlow.txt',
};

bool _registered = false;

/// Registriert die OFL-Texte beim `LicenseRegistry`. Mehrfachaufruf ist
/// wirkungslos.
void registerFontLicenses() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    for (final MapEntry<String, String> entry in kFontLicenseAssets.entries) {
      final String text = await rootBundle.loadString(entry.value);
      yield LicenseEntryWithLineBreaks(<String>[entry.key], text);
    }
  });
}
