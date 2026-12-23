// Statische Code-Regeln 1–27 (Plan 12.3, Test C; seit V3-8 auf Design-Brief v3
// umgestellt) als prüfbare Funktionen.
// Jede Regel bekommt die Dateien als `Map<Pfad, Quelltext>` (Pfade relativ zum
// Paketstamm, mit `/`, z. B. `lib/ui/components/glass_card.dart`) und liefert
// die Verstöße. `code_rules_test.dart` wendet sie auf `lib/` an und prüft sie
// zusätzlich an Beispielcode (Selbsttest), damit sie auch gegen eine leere UI
// belastbar sind.
import 'code_scan.dart';

// ---------------------------------------------------------------------------
// Allowlists (Begründung je Eintrag; neue Einträge nur mit Begründung)
// ---------------------------------------------------------------------------

/// Regel 4: Dateien, in denen die Statusfarbe `error` stehen darf (Hinweise,
/// Zähler, Fristen, Fehlerzustände; Brief v3 3.1: `error` nie als
/// Handlungsfarbe).
const Set<String> kStatusTokenAllowlist = <String>{
  'lib/ui/components/notice_card.dart', // Fehlerkarte
  'lib/ui/components/field_hint.dart', // Hinweiszeile unter einem Feld
  'lib/ui/components/code_field.dart', // Rand bei Codefehler (Text im Fehlerblock)
  'lib/ui/components/info_chip.dart', // Warn-Chip
  'lib/ui/components/bottom_nav.dart', // Zähler der Chats
  'lib/ui/components/appointment_row.dart', // Frist
  'lib/ui/messages/contact_row.dart', // Ungelesen-Zähler
  'lib/ui/path/path_error_view.dart', // Fehleransicht Pfad
  'lib/ui/data_sheet/delete_error_notice.dart', // Löschfehler im Dialog
  // Plan-Editor (F2-7d1, Brief 9.2): Rand 2 dp einer Position mit Prüffehler;
  // der Fehler steht zusätzlich als Symbol und Text in der Zeile (nie nur Farbe).
  'lib/ui/components/plan_item_row.dart',
  // Übungs-Baukasten (F2-9b3, Brief E-V3-12 4.3): Warnsymbol der Bildzeile
  // „Hochladen fehlgeschlagen“; der Fehler steht zusätzlich als Wort.
  'lib/ui/components/image_draft_row.dart',
};

/// Regel 5: Dateien, die `lead`/`reward` (Füllfarben) als Textfarbe verwenden
/// dürfen (derzeit leer: Text nimmt `leadText`/`rewardText`).
const Set<String> kAccentTextAllowlist = <String>{};

/// Regel 10: `Sie` am Satzanfang ist mehrdeutig; erlaubte Texte mit Begründung
/// (derzeit leer).
/// Texte, die einen Begriff der Beobachtungsliste (Regel 10, Stufe 2) enthalten
/// dürfen, mit Begründung.
const Map<String, String> kToneWatchAllowlist = <String, String>{
  'Befund':
      'F2-4b3 R4: Art-Wort der Krankengeschichte (Datenwert `befund` aus '
      'history_entries, Seed). Nur Beschriftung der vom Physio angelegten '
      'Art, keine Bewertung durch die App; vom Nutzer im Plan freigegeben.',
};

const Map<String, String> kSieAllowlist = <String, String>{};

/// Regel 11: Dateien, in denen `maxLines` erlaubt ist (mit Tooltip-Alternative).
/// `CuraTextField` reicht die Zeilenzahl an das mehrzeilige Eingabefeld der
/// Frage an meinen Physio weiter (F2-6c2): das Feld wächst bis sechs Zeilen und
/// scrollt danach; es ist Eingabe, nirgends wird angezeigter Text abgeschnitten.
const Set<String> kMaxLinesAllowlist = <String>{
  'lib/ui/components/cura_text_field.dart',
};

/// Regel 2: Dateien, in denen Painter-Geometrie Zahlen enthalten darf (seit
/// Brief v2 keine: Manny kommt aus PNGs).
const Set<String> kNumberLiteralExempt = <String>{};

const String kStringsFile = 'lib/l10n/strings_de.dart';

/// Texte des Physio-Bereichs (Plan F2-7, 2 (e)).
const String kPhysioStringsFile = 'lib/l10n/strings_physio_de.dart';

/// Textdateien, in denen sichtbare Texte als Literale stehen dürfen (Regel 8).
const Set<String> kStringsFiles = <String>{kStringsFile, kPhysioStringsFile};

// ---------------------------------------------------------------------------
// Hilfen
// ---------------------------------------------------------------------------

bool _isTheme(String path) => inDir(path, 'lib/theme');

Map<String, String> _stripped(Map<String, String> files) => <String, String>{
  for (final MapEntry<String, String> e in files.entries)
    e.key: stripComments(e.value),
};

void _addMatches(
  List<Violation> out,
  int rule,
  String path,
  String code,
  RegExp pattern,
  String message,
) {
  for (final RegExpMatch m in pattern.allMatches(code)) {
    out.add(
      Violation(
        rule,
        path,
        lineOf(code, m.start),
        '$message (${m.group(0)!.trim()})',
      ),
    );
  }
}

/// Variablen, denen ein Treffer von [token] zugewiesen wird
/// (`final c = colors.accent;`). Ihre Verwendung zählt wie das Token selbst
/// (False Negatives wiegen schwerer als False Positives, Plan 12.3).
Set<String> _aliasesOf(String code, RegExp token) {
  final Set<String> out = <String>{};
  final RegExp decl = RegExp(
    r'\b(?:final|var|const|Color|TextStyle|WidgetStateProperty\w*)(?:<[^>]*>)?\s+([A-Za-z_]\w*)\s*=\s*([^;]*);',
  );
  for (final RegExpMatch m in decl.allMatches(code)) {
    if (token.hasMatch(m.group(2)!)) out.add(m.group(1)!);
  }
  return out;
}

// ---------------------------------------------------------------------------
// Regel 1: Farben und Schriftgrößen nur aus lib/theme/
// ---------------------------------------------------------------------------

final RegExp _r1Color = RegExp(r'\bColor\s*\(\s*0x');
final RegExp _r1ColorFrom = RegExp(r'\bColor\s*\.\s*from\w*\s*\(');
final RegExp _r1Colors = RegExp(r'\bColors\s*\.\s*(?!transparent\b)\w+');
final RegExp _r1FontSize = RegExp(r'\bfontSize\s*:');

List<Violation> checkRule1(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (_isTheme(path)) return;
    const String m = 'Farbe/Schriftgröße außerhalb von lib/theme/';
    _addMatches(out, 1, path, code, _r1Color, m);
    _addMatches(out, 1, path, code, _r1ColorFrom, m);
    _addMatches(out, 1, path, code, _r1Colors, m);
    _addMatches(out, 1, path, code, _r1FontSize, m);
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 2: keine Zahl-Literale in Layout-Konstruktoren außerhalb lib/theme/
// ---------------------------------------------------------------------------

class _NumRule {
  const _NumRule(this.pattern, [this.named]);

  final String pattern;

  /// Nur diese benannten Argumente prüfen; `null` = alle Argumente.
  final Set<String>? named;
}

const List<_NumRule> _r2Rules = <_NumRule>[
  _NumRule(r'\bEdgeInsets(?:Directional)?\s*\.\s*\w+\s*\('),
  _NumRule(r'\bSizedBox\s*\(', <String>{'width', 'height'}),
  _NumRule(
    r'\bBorderRadius(?:Directional)?\s*\.\s*(?:circular|only|all|vertical|horizontal)\s*\(',
  ),
  _NumRule(r'\bRadius\s*\.\s*(?:circular|elliptical)\s*\('),
  _NumRule(r'\bSizedBox\s*\.\s*(?:square|fromSize)\s*\('),
  _NumRule(r'\bSize\s*(?:\.\s*\w+)?\s*\('),
  _NumRule(r'\bDuration\s*\(', <String>{'milliseconds'}),
  _NumRule(r'\bPositioned\s*\(', <String>{
    'left',
    'top',
    'right',
    'bottom',
    'width',
    'height',
  }),
  _NumRule(r'\bContainer\s*\(', <String>{'width', 'height'}),
  _NumRule(r'\bBoxConstraints\s*\('),
  _NumRule(r'\bBoxShadow\s*\('),
  _NumRule(r'\bBorder\s*\.\s*all\s*\(', <String>{'width'}),
  _NumRule(r'\.\s*withValues\s*\(', <String>{'alpha'}),
  _NumRule(r'\.\s*withOpacity\s*\('),
];

List<Violation> checkRule2(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (_isTheme(path) || kNumberLiteralExempt.contains(path)) return;
    for (final _NumRule rule in _r2Rules) {
      for (final Call call in findCalls(code, RegExp(rule.pattern))) {
        for (final Arg arg in call.args) {
          if (rule.named != null && !rule.named!.contains(arg.name)) continue;
          for (final String n in nonZeroNumbers(arg.value)) {
            out.add(
              Violation(
                2,
                path,
                lineOf(code, arg.offset),
                'Zahl-Literal $n in ${call.name}(${arg.name ?? ''}…): Token aus lib/theme/ verwenden',
              ),
            );
          }
        }
      }
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 3: kein Blur (Konvention 2, UI-V3-4)
// ---------------------------------------------------------------------------

final RegExp _r3Backdrop = RegExp(
  r'\b(?:BackdropFilter|ImageFiltered|CuraBlur|BlurBudgetScope)\b|\bImageFilter\s*\.\s*blur\b',
);

List<Violation> checkRule3(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    _addMatches(
      out,
      3,
      path,
      code,
      _r3Backdrop,
      'kein BackdropFilter, kein Blur, an keiner Stelle (UI-V3-4)',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 4: Statusfarbe `error` nur in Hinweis-/Status-Bausteinen
// ---------------------------------------------------------------------------

final RegExp _r4Token = RegExp(r'\b(?:c|colors)\s*\.\s*error\b');
const Set<String> _r4ActionFiles = <String>{
  'cura_buttons.dart',
  'cura_icon_button.dart',
  'choice_card.dart',
  'segmented.dart',
};

List<Violation> checkRule4(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (_isTheme(path)) return;
    final List<RegExpMatch> hits = _r4Token.allMatches(code).toList();
    for (final String alias in _aliasesOf(code, _r4Token)) {
      // Erste Fundstelle ist die Zuweisung selbst; sie ist schon ein Treffer.
      hits.addAll(RegExp('\\b$alias\\b').allMatches(code).skip(1));
    }
    for (final RegExpMatch m in hits) {
      if (_r4ActionFiles.contains(baseName(path))) {
        out.add(
          Violation(
            4,
            path,
            lineOf(code, m.start),
            'Statusfarbe in Handlungselement (${m.group(0)}): Knöpfe, Wahlkarten und Segmente sind nie rot',
          ),
        );
      } else if (!kStatusTokenAllowlist.contains(path)) {
        out.add(
          Violation(
            4,
            path,
            lineOf(code, m.start),
            'Statusfarbe ${m.group(0)} nur in Hinweis-/Status-Bausteinen (Allowlist)',
          ),
        );
      }
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 5: Füllfarben `lead`/`reward` nie als Textfarbe (UI-V3-6)
// ---------------------------------------------------------------------------

final RegExp _r5Accent = RegExp(r'\.\s*(?:lead|reward)\b');
final RegExp _r5Calls = RegExp(
  r'\b(?:TextStyle|ButtonStyle|DefaultTextStyle)\s*\(|\.\s*(?:copyWith|apply|merge|styleFrom)\s*\(',
);
const Set<String> _r5Args = <String>{
  'color',
  'foregroundColor',
  'textColor',
  'labelColor',
  'unselectedLabelColor',
};

List<Violation> checkRule5(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (kAccentTextAllowlist.contains(path)) return;
    final Set<String> aliases = _aliasesOf(code, _r5Accent);
    final RegExp? aliasUse = aliases.isEmpty
        ? null
        : RegExp('\\b(?:${aliases.join('|')})\\b');
    for (final Call call in findCalls(code, _r5Calls)) {
      for (final Arg arg in call.args) {
        if (arg.name == null || !_r5Args.contains(arg.name)) continue;
        if (_r5Accent.hasMatch(arg.value) ||
            (aliasUse != null && aliasUse.hasMatch(arg.value))) {
          out.add(
            Violation(
              5,
              path,
              lineOf(code, arg.offset),
              'lead/reward als Textfarbe in ${call.name}(${arg.name}: …): leadText, rewardText oder text1 verwenden',
            ),
          );
        }
      }
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 6: ChoiceCard, InputField, DateField genau einmal definiert
// ---------------------------------------------------------------------------

/// Die gemeinsamen Eingabebausteine von Onboarding und „Deine Daten“
/// (Brief v3 4): genau eine Klasse je Name, beide Orte verwenden sie.
const List<String> kSharedWidgetClasses = <String>[
  'ChoiceCard',
  'InputField',
  'DateField',
];

List<Violation> checkRule6(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  final Map<String, String> code = _stripped(files);
  final bool onboarding = code.keys.any(
    (String p) => inDir(p, 'lib/ui/onboarding'),
  );
  final bool dataSheet = code.keys.any(
    (String p) => inDir(p, 'lib/ui/data_sheet'),
  );
  for (final String cls in kSharedWidgetClasses) {
    final RegExp def = RegExp('\\bclass\\s+_?$cls\\b');
    final RegExp use = RegExp('\\b$cls\\b');
    final List<String> defining = <String>[];
    int count = 0;
    code.forEach((String path, String src) {
      final int n = def.allMatches(src).length;
      if (n > 0) defining.add(path);
      count += n;
    });
    if (count > 1) {
      out.add(
        Violation(
          6,
          defining.join(', '),
          1,
          '$cls hat $count Klassendefinitionen (genau eine erlaubt)',
        ),
      );
    }
    // Sobald beide Orte existieren, müssen beide die eine Klasse nutzen.
    if (count == 1 && onboarding && dataSheet) {
      for (final String dir in <String>[
        'lib/ui/onboarding',
        'lib/ui/data_sheet',
      ]) {
        final bool used = code.entries.any(
          (MapEntry<String, String> e) =>
              inDir(e.key, dir) &&
              !defining.contains(e.key) &&
              use.hasMatch(e.value),
        );
        if (!used) {
          out.add(
            Violation(
              6,
              dir,
              1,
              '$cls wird hier nicht verwendet (eine Implementierung für Onboarding und Sheet)',
            ),
          );
        }
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Regel 7: lib/logic und lib/l10n ohne Flutter und dart:ui
// ---------------------------------------------------------------------------

final RegExp _r7Import = RegExp(
  r'''\b(?:import|export)\s+['"](?:package:flutter[^'"]*|dart:ui)['"]''',
);

final RegExp _importUri = RegExp(r'''\b(?:import|export)\s+['"]([^'"]+)['"]''');

/// Löst einen Import-URI auf einen Pfad `lib/…` auf; `null` für fremde Pakete
/// und `dart:`-Bibliotheken.
String? _resolveImport(String from, String uri) {
  if (uri.startsWith('package:curaone/')) {
    return 'lib/${uri.substring('package:curaone/'.length)}';
  }
  if (uri.contains(':')) return null;
  final List<String> parts = from.split('/')..removeLast();
  for (final String seg in uri.split('/')) {
    if (seg == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else if (seg != '.') {
      parts.add(seg);
    }
  }
  return parts.join('/');
}

List<Violation> checkRule7(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  final Map<String, String> code = _stripped(files);
  code.forEach((String path, String src) {
    if (!inDir(path, 'lib/logic') && !inDir(path, 'lib/l10n')) return;
    _addMatches(
      out,
      7,
      path,
      src,
      _r7Import,
      'Flutter-/dart:ui-Import in reiner Logik',
    );
    // Transitiv: kein Import (innerhalb lib/) führt zu einer Datei mit
    // Flutter-/dart:ui-Import.
    final Set<String> seen = <String>{path};
    final List<List<String>> queue = <List<String>>[
      <String>[path],
    ];
    while (queue.isNotEmpty) {
      final List<String> chain = queue.removeAt(0);
      final String current = chain.last;
      for (final RegExpMatch m in _importUri.allMatches(code[current] ?? '')) {
        final String? target = _resolveImport(current, m.group(1)!);
        if (target == null || !seen.add(target)) continue;
        final String? targetSrc = code[target];
        if (targetSrc == null) continue;
        final List<String> next = <String>[...chain, target];
        if (_r7Import.hasMatch(targetSrc)) {
          out.add(
            Violation(
              7,
              path,
              1,
              'importiert transitiv Flutter/dart:ui: ${next.join(' -> ')}',
            ),
          );
        } else {
          queue.add(next);
        }
      }
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 8: sichtbare Texte nur aus strings_de.dart
// ---------------------------------------------------------------------------

final RegExp _r8Text = RegExp(r'\bText\s*\(');
final RegExp _r8Semantics = RegExp(r'\bSemantics\s*\(');
final RegExp _r8Tooltip = RegExp(r'\bTooltip\s*\(');
final RegExp _r8Named = RegExp(
  r'\b(hintText|labelText|semanticsLabel|semanticLabel|tooltip|helperText|errorText|counterText|prefixText|suffixText|onTapHint|onLongPressHint|increasedValue|decreasedValue)\s*:\s*',
);
final RegExp _r8TextSpan = RegExp(r'\bTextSpan\s*\(');
final RegExp _r8Announce = RegExp(r'\bSemanticsService\s*\.\s*\w+\s*\(');

/// Namen von String-Konstanten, deren Wert Satztext ist (Buchstaben und
/// ein Leerzeichen, ohne Interpolation). `null`, wenn es keine gibt.
RegExp? _hiddenTextNames(String code) {
  final List<String> names = <String>[];
  final RegExp decl = RegExp(
    r'\b(?:const|final)\s+(?:String\s+)?(\w+)\s*=\s*(?=[rR]?[\x27"])',
  );
  for (final RegExpMatch m in decl.allMatches(code)) {
    final String expr = code.substring(m.end, expressionEnd(code, m.end));
    for (final (String lit, int _) in extractStringLiterals(expr)) {
      if (!lit.contains(r'$') &&
          RegExp(r'\p{L}+\s+\p{L}+', unicode: true).hasMatch(lit)) {
        names.add(m.group(1)!);
        break;
      }
    }
  }
  if (names.isEmpty) return null;
  return RegExp('\\b(?:${names.join('|')})\\b');
}

List<Violation> checkRule8(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (kStringsFiles.contains(path)) return;
    // Lücke 1 (MINOR-6): Konstanten mit Satztext außerhalb von
    // strings_de.dart, die als Text benutzt werden (`const _t = 'Zwei Wörter';
    // Text(_t)`), gelten wie ein Literal an der Stelle der Verwendung.
    final RegExp? hiddenUse = _hiddenTextNames(code);
    bool bad(String expr) =>
        hasStringLiteral(expr) ||
        (hiddenUse != null && hiddenUse.hasMatch(expr));
    for (final Call c in findCalls(code, _r8Text)) {
      final Arg? a = c.firstPositional;
      if (a != null && bad(a.value)) {
        out.add(
          Violation(
            8,
            path,
            lineOf(code, a.offset),
            'String-Literal in Text(…): Text aus strings_de.dart',
          ),
        );
      }
    }
    for (final Call c in findCalls(code, _r8Semantics)) {
      for (final String name in <String>['label', 'hint', 'value']) {
        final Arg? a = c.named(name);
        if (a != null && bad(a.value)) {
          out.add(
            Violation(
              8,
              path,
              lineOf(code, a.offset),
              'String-Literal in Semantics($name:): Text aus strings_de.dart',
            ),
          );
        }
      }
    }
    for (final Call c in findCalls(code, _r8TextSpan)) {
      final Arg? a = c.named('text') ?? c.firstPositional;
      if (a != null && bad(a.value)) {
        out.add(
          Violation(
            8,
            path,
            lineOf(code, a.offset),
            'String-Literal in TextSpan(text:): Text aus strings_de.dart',
          ),
        );
      }
    }
    for (final Call c in findCalls(code, _r8Announce)) {
      final Arg? a = c.firstPositional;
      if (a != null && bad(a.value)) {
        out.add(
          Violation(
            8,
            path,
            lineOf(code, a.offset),
            'String-Literal in SemanticsService: Text aus strings_de.dart',
          ),
        );
      }
    }
    for (final Call c in findCalls(code, _r8Tooltip)) {
      final Arg? a = c.named('message');
      if (a != null && bad(a.value)) {
        out.add(
          Violation(
            8,
            path,
            lineOf(code, a.offset),
            'String-Literal in Tooltip(message:): Text aus strings_de.dart',
          ),
        );
      }
    }
    for (final RegExpMatch m in _r8Named.allMatches(code)) {
      final String expr = code.substring(m.end, expressionEnd(code, m.end));
      if (bad(expr)) {
        out.add(
          Violation(
            8,
            path,
            lineOf(code, m.start),
            'String-Literal in ${m.group(1)}: Text aus strings_de.dart',
          ),
        );
      }
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 9: keine Animation in manny.dart
// ---------------------------------------------------------------------------

final RegExp _r9Anim = RegExp(
  r'\b(?:Ticker\w*|AnimationController|\w*TickerProviderStateMixin)\b',
);

List<Violation> checkRule9(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (baseName(path) != 'manny.dart') return;
    _addMatches(
      out,
      9,
      path,
      code,
      _r9Anim,
      'Ticker/AnimationController in statischem Baustein',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 10: Ton in strings_de.dart (Sie-Form, klinische Begriffe)
// ---------------------------------------------------------------------------

final RegExp _r10Ihr = RegExp(
  r'\b(?:Ihr|Ihre|Ihren|Ihrem|Ihrer|Ihres|Ihnen)\b',
);
final RegExp _r10Sie = RegExp(r'\bSie\b');
// Stufe 1: verboten (Nutzerentscheidung 2026-10-08; „therapie“ allein bewusst
// nicht, wegen „Physiotherapie“).
final RegExp _r10Clinical = RegExp(
  r'\b(?:patient|indikation|therapieplan|compliance|proband|adh[äa]e?renz|'
  r'kontraindikation|behandlungsplan|klient|rehabilitand|pathologi|anamnes)',
  caseSensitive: false,
);

// Stufe 2: Beobachtungsliste. Treffer sind nur mit begründetem Eintrag in
// [kToneWatchAllowlist] erlaubt (Schlüssel: kompletter Text), sonst Fehler.
final RegExp _r10Watch = RegExp(
  r'\b(?:diagnos|symptom|befund|medikation|dosierung|läsion|ruptur)',
  caseSensitive: false,
);

// Physio-Bereich (Plan F2-7, 2 (e)): gleiche Prüfung, nur „Patient“ ist dort
// Fachwort der Oberfläche („Meine Patienten“, „Neuer Patient“; Brief
// E-V3-10, 11) und deshalb nicht in Stufe 1.
final RegExp _r10ClinicalPhysio = RegExp(
  r'\b(?:indikation|therapieplan|compliance|proband|adh[äa]e?renz|'
  r'kontraindikation|behandlungsplan|klient|rehabilitand|pathologi|anamnes)',
  caseSensitive: false,
);

List<Violation> checkRule10(Map<String, String> files) => <Violation>[
  ..._checkTone(files, kStringsFile, _r10Clinical),
  ..._checkTone(files, kPhysioStringsFile, _r10ClinicalPhysio),
];

List<Violation> _checkTone(
  Map<String, String> files,
  String file,
  RegExp clinical,
) {
  final List<Violation> out = <Violation>[];
  final String? raw = files[file];
  if (raw == null) return out;
  final String code = stripComments(raw);
  for (final (String text, int offset) in extractStringLiterals(code)) {
    final int line = lineOf(code, offset);
    for (final RegExpMatch m in _r10Ihr.allMatches(text)) {
      out.add(Violation(10, file, line, 'Sie-Form „${m.group(0)}“ in „$text“'));
    }
    for (final RegExpMatch m in _r10Sie.allMatches(text)) {
      final String before = text.substring(0, m.start).trimRight();
      final bool sentenceStart =
          before.isEmpty || '.!?\n„"»('.contains(before[before.length - 1]);
      if (!sentenceStart) {
        out.add(Violation(10, file, line, '„Sie“ mitten im Satz in „$text“'));
      } else if (!kSieAllowlist.containsKey(text)) {
        out.add(
          Violation(
            10,
            file,
            line,
            '„Sie“ am Satzanfang in „$text“ (mehrdeutig, Allowlist mit Begründung nötig)',
          ),
        );
      }
    }
    for (final RegExpMatch m in clinical.allMatches(text)) {
      out.add(
        Violation(
          10,
          file,
          line,
          'klinischer Begriff „${m.group(0)}“ in „$text“',
        ),
      );
    }
    if (!kToneWatchAllowlist.containsKey(text)) {
      for (final RegExpMatch m in _r10Watch.allMatches(text)) {
        out.add(
          Violation(
            10,
            file,
            line,
            'Beobachtungsbegriff „${m.group(0)}“ in „$text“ (nur mit '
            'begründetem Allowlist-Eintrag erlaubt)',
          ),
        );
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Regel 11: kein Abschneiden (B-9)
// ---------------------------------------------------------------------------

final RegExp _r11Overflow = RegExp(
  r'\bTextOverflow\s*\.\s*(?:ellipsis|clip|fade)\b',
);
final RegExp _r11FittedBox = RegExp(r'\bFittedBox\s*\(');
final RegExp _r11TextInside = RegExp(r'\b(?:Text|RichText|CuraLabel)\b\s*[.(]');
final RegExp _r11MaxLines = RegExp(r'\bmaxLines\s*:');

/// Lücke 2 (MINOR-6): Text verkleinern statt umbrechen. `TextScaler.linear`
/// mit einem Literal unter 1 und `Transform.scale` um Text (wie `FittedBox`).
final RegExp _r11Scaler = RegExp(
  r'\bTextScaler\s*\.\s*linear\s*\(\s*(\d*\.?\d+)',
);
final RegExp _r11Transform = RegExp(r'\bTransform\s*\.\s*scale\s*\(');

List<Violation> checkRule11(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    _addMatches(
      out,
      11,
      path,
      code,
      _r11Overflow,
      'Text wird abgeschnitten (B-9: umbrechen)',
    );
    for (final Call c in findCalls(code, _r11FittedBox)) {
      if (_r11TextInside.hasMatch(code.substring(c.open, c.close))) {
        out.add(
          Violation(11, path, lineOf(code, c.start), 'FittedBox um Text (B-9)'),
        );
      }
    }
    for (final RegExpMatch m in _r11Scaler.allMatches(code)) {
      final double v = double.tryParse(m.group(1)!) ?? 1;
      if (v < 1) {
        out.add(
          Violation(
            11,
            path,
            lineOf(code, m.start),
            'TextScaler.linear($v): Text wird verkleinert (B-9)',
          ),
        );
      }
    }
    for (final Call c in findCalls(code, _r11Transform)) {
      if (_r11TextInside.hasMatch(code.substring(c.open, c.close))) {
        out.add(
          Violation(
            11,
            path,
            lineOf(code, c.start),
            'Transform.scale um Text (B-9)',
          ),
        );
      }
    }
    if (!kMaxLinesAllowlist.contains(path)) {
      _addMatches(
        out,
        11,
        path,
        code,
        _r11MaxLines,
        'maxLines nur in der Allowlist',
      );
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 12: Manny-Chat und Chats (Ergänzung 2, UI-72, UI-78, UI-85; v3)
// ---------------------------------------------------------------------------

final RegExp _r12Mic = RegExp(r'\bCuraIcons\s*\.\s*mic\w*');
final RegExp _r12Menu = RegExp(r'\bCuraIcons\s*\.\s*(?:menu|more)\w*');
final RegExp _r12NewChat = RegExp(
  r'Neuer\s+Chat|neuerChat|newChat',
  caseSensitive: false,
);

List<Violation> checkRule12(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (!inDir(path, 'lib/ui/chat')) return;
    _addMatches(out, 12, path, code, _r12Mic, 'kein Mikrofon im Manny-Chat');
    _addMatches(out, 12, path, code, _r12Menu, 'kein Menü-Icon im Manny-Chat');
    _addMatches(
      out,
      12,
      path,
      code,
      _r12NewChat,
      'kein „Neuer Chat“ im Manny-Chat',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 13: Kommentar „Unverbindlicher Platzhalter, keine Spec“ (UI-84)
// ---------------------------------------------------------------------------

const String kPlaceholderComment = 'Unverbindlicher Platzhalter, keine Spec';

List<Violation> checkRule13(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  files.forEach((String path, String raw) {
    if (!inDir(path, 'lib/ui/messages')) return;
    final String first = raw.trimLeft().split('\n').first;
    if (!first.startsWith('//') || !first.contains(kPlaceholderComment)) {
      out.add(
        Violation(
          13,
          path,
          1,
          'Datei beginnt nicht mit dem Kommentar „$kPlaceholderComment“',
        ),
      );
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 14: Nachrichten teilen kein Datenmodell mit dem Manny-Chat (UI-83)
// ---------------------------------------------------------------------------

final RegExp _r14 = RegExp(
  r'chat_model\.dart|manny_chat_source\.dart|\b(?:ChatMessage|MannyChatSource|ExampleMannyChatSource)\b',
);

List<Violation> checkRule14(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (!inDir(path, 'lib/ui/messages')) return;
    _addMatches(
      out,
      14,
      path,
      code,
      _r14,
      'Nachrichten-Platzhalter teilen kein Datenmodell mit dem Manny-Chat',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 15: Chat und Nachrichten ohne Speicher und ohne mutierende Controller-Methoden
// ---------------------------------------------------------------------------

const List<String> kMutatingControllerMethods = <String>[
  'setName',
  'setStep',
  'acceptConsent',
  'selectInjury',
  'setInjuryOther',
  'setInjuryDate',
  'completeOnboarding',
  'selectTime',
  'swapExercise',
  'removeExercise',
  'undoRemove',
  'addCustomExercise',
  'logTraining',
  'undoTraining',
  'checkDayChange',
  'endStaleSession',
  'onPathVisible',
  'markBubbleShown',
  'consumeCelebration',
  'updateProfile',
  'deleteAll',
  'retryLoad',
  'load',
  'completeDeletion',
  'clearStartNotice',
  'checkPlanItem',
  'uncheckPlanItem',
  'finishToday',
  // Tauschen und Entfernen im Backend-Modus (F2-4b2 B2-6).
  'swapPlanItem',
  'removePlanItem',
  'undoRemovePlanItem',
  // Abhak-Schritte der Sitzung (BackendSession, F2-4b2).
  'checkItem',
  'uncheckItem',
  // Tauschen und Entfernen der Sitzung (BackendSession, B2-6).
  'swapItem',
  'removeItem',
  'undoRemoveItem',
  // Eigene Termine der Sitzung (BackendSession, F2-4b3 B3-2).
  'saveOwnAppointment',
  'deleteOwnAppointment',
  // Geführte Session (F2-5b1): Controller und Sitzung.
  'checkSessionItem',
  'startSession',
  'sessionEvent',
  'finishSession',
  'endSession',
  'swapPackingItem',
  // Abschluss und Check-up (F2-5c1).
  'submitSessionCheckup',
  'postponeCheckup',
  // Tages-Check-up und Frage an meinen Physio (F2-6b2).
  'submitDailyCheckup',
  'dismissDailyCheckup',
  'reopenDailyCheckup',
  'acknowledgeDailyWarning',
  'askPhysio',
  'saveQuestionDraft',
];
final RegExp _r15Storage = RegExp(
  r'\b(?:StateStore|PrefsStateStore|SharedPreferences\w*|DataEraser)\b',
);
final RegExp _r15Mutator = RegExp(
  '\\.\\s*(?:${kMutatingControllerMethods.join('|')})\\b',
);

List<Violation> checkRule15(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    final bool inScope =
        inDir(path, 'lib/ui/chat') ||
        inDir(path, 'lib/ui/messages') ||
        path == 'lib/data/manny_chat_source.dart';
    if (!inScope) return;
    _addMatches(
      out,
      15,
      path,
      code,
      _r15Storage,
      'Chat/Nachrichten speichern nichts',
    );
    _addMatches(
      out,
      15,
      path,
      code,
      _r15Mutator,
      'mutierende AppController-Methode im Chat/in Nachrichten',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 16: Eingabeleiste des Chats nur deaktiviert
// ---------------------------------------------------------------------------

final RegExp _r16 = RegExp(
  r'\b(?:TextField|TextFormField|CupertinoTextField|EditableText|TextEditingController|canSend|onSend|onSubmitted|onChanged|isActive|active|variant)\b',
);

List<Violation> checkRule16(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (path != 'lib/ui/chat/chat_frame.dart') return;
    _addMatches(
      out,
      16,
      path,
      code,
      _r16,
      'Die Eingabeleiste des Chats ist nur deaktiviert: keine Eingabe, keine aktive Variante',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 17: Uhr nur über Clock (Brief v3 3.7; Plan 3.6)
// ---------------------------------------------------------------------------

final RegExp _r17Now = RegExp(r'\bDateTime\s*\.\s*now\b');

/// Dateien in `lib/logic`, die eine Systemuhr nennen dürfen: `clock.dart`
/// (Typ `Clock`) und `world_time.dart` (`WorldClock`, die Uhr des Himmels).
const Set<String> kSystemClockFiles = <String>{
  'lib/logic/clock.dart',
  'lib/logic/world_time.dart',
};

List<Violation> checkRule17(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String src) {
    final bool uiSide =
        inDir(path, 'lib/ui') ||
        inDir(path, 'lib/theme') ||
        inDir(path, 'lib/state') ||
        inDir(path, 'lib/physio');
    final bool logic =
        inDir(path, 'lib/logic') && !kSystemClockFiles.contains(path);
    if (!uiSide && !logic) return;
    _addMatches(
      out,
      17,
      path,
      src,
      _r17Now,
      'Uhr nur über Clock bzw. lib/logic/world_time.dart, nie DateTime.now',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 18: Manny nur aus den PNGs (Ergänzung 1, V2-56)
// ---------------------------------------------------------------------------

final RegExp _r18Old = RegExp(
  r'\bMannyPlaceholder\b|\b_?MannyPainter\b|\bMannyGeometry\b|\bMannyWing\b',
);
final RegExp _r18Painter = RegExp(r'\bCustomPainter\b|\bCustomPaint\b');

/// Dateien des Manny-Bildes selbst (die Blase malt nur ihren Pfeil).
const Set<String> kMannyFiles = <String>{'manny.dart'};

final RegExp _r18Hint = RegExp(r'Platzhalter', caseSensitive: false);
final RegExp _r18Manny = RegExp(r'Manny', caseSensitive: false);

/// Kein gezeichneter Manny: kein Platzhalter-Widget, kein `CustomPainter` in
/// den Manny-Dateien und kein Text, der Manny als „Platzhalter“ kennzeichnet.
List<Violation> checkRule18(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (!inDir(path, 'lib')) return;
    _addMatches(
      out,
      18,
      path,
      code,
      _r18Old,
      'gezeichneter Manny-Platzhalter ist entfallen (Ergänzung 1)',
    );
    if (kMannyFiles.contains(baseName(path))) {
      _addMatches(
        out,
        18,
        path,
        code,
        _r18Painter,
        'kein CustomPainter für Manny (PNG-Grafiken)',
      );
    }
    if (inDir(path, 'lib/ui') || path == kStringsFile) {
      final List<String> lines = code.split('\n');
      for (int i = 0; i < lines.length; i++) {
        if (_r18Manny.hasMatch(lines[i]) && _r18Hint.hasMatch(lines[i])) {
          out.add(
            Violation(
              18,
              path,
              i + 1,
              'Manny als „Platzhalter“ gekennzeichnet (V2-56)',
            ),
          );
        }
      }
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 19: keine Altkomponente, kein Manny-Knopf, keine Welt (UI-V3-13, Plan
// 6.3; V3-8 hat sie gelöscht)
// ---------------------------------------------------------------------------

/// Namen der gelöschten v2-Komponenten, -Hüllen und -Tokens. Sie dürfen nirgends
/// mehr vorkommen (Klasse, Verwendung oder Import).
const List<String> kRemovedNames = <String>[
  // Manny-Knopf (Brief v3 0.2 Nr. 9, UI-V3-13)
  'MannyChatButton',
  'MannyButton',
  'manny_chat_button',
  // Glas, Welt, Blur
  'GlassCard',
  'GlassPill',
  'OpaqueSurface',
  'WorldBackground',
  'WorldHost',
  'WorldScope',
  'WorldPalette',
  'WorldPainter',
  'WorldMix',
  'BlurTokens',
  'world_background',
  'world_tokens',
  'world_painter',
  'world_scope',
  'path_layout',
  'cura_blur',
  'glass_card',
  'glass_pill',
  'opaque_surface',
  // Kopf-Karte, Leiste, Pfad-Kugeln, Hinweise
  'HeaderCard',
  'FloatingNav',
  'OrbNode',
  'NodeHint',
  'PathOutlook',
  'WorldLabelChip',
  // Knöpfe, Segmente, Wahlkarten
  'PrimaryPill',
  'PillButton',
  'TimeSegment',
  'OptionChips',
  'CategoryCard',
  'CategoryIconTile',
  'MannyLookPicker',
  'StepProgress',
  'DateCard',
  'MicButton',
  'ListRow',
  'InfoNote',
  'DashedAction',
  'CuraChip',
  // `StatusChip` ist seit F2-4a2 wieder eine v3-Komponente (Brief v3 4,
  // Ergänzung 2, 1.4: Symbol und Wort); der v2-Baustein gleichen Namens war Glas.
  'CuraLabel',
  'HeaderIconButton',
  // Chat-Bausteine von v2
  'ChatHeader',
  'ChatComposer',
  'ChatMessageList',
  'ChatAvatar',
  'ChatScreenScaffold',
  'ExampleNotice',
  'AvatarOrb',
  'MannyAvatar',
];

final RegExp _r19 = RegExp('\\b(?:${kRemovedNames.join('|')})\\b');

List<Violation> checkRule19(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (!inDir(path, 'lib')) return;
    _addMatches(
      out,
      19,
      path,
      code,
      _r19,
      'gelöschte Altkomponente bzw. Welt/Blur/Manny-Knopf (V3-8, UI-V3-13)',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 20: keine Verläufe außer Himmel und Eisberg (UI-V3-5, UI-V3-80)
// ---------------------------------------------------------------------------

/// Dateien, die Verläufe malen dürfen: der Himmel über dem Eisberg und der
/// Code-Eisberg (Brief v3 3.7, 7.6).
const Set<String> kGradientAllowlist = <String>{
  'lib/theme/sky_tokens.dart',
  'lib/theme/iceberg_painter.dart',
};

final RegExp _r20 = RegExp(
  r'\b(?:LinearGradient|RadialGradient|SweepGradient|Gradient)\b',
);

List<Violation> checkRule20(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (!inDir(path, 'lib') || kGradientAllowlist.contains(path)) return;
    _addMatches(
      out,
      20,
      path,
      code,
      _r20,
      'Verlauf nur in sky_tokens.dart und iceberg_painter.dart (UI-V3-5)',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 21: keine Emojis in lib/ (UI-V3-81); in Kommentaren erlaubt
// ---------------------------------------------------------------------------

/// Emoji und Piktogramme (Symbole, Dingbats, Pfeile mit Emoji-Darstellung,
/// Flaggen, Variationsselektor 16 und Zero-Width-Joiner).
final RegExp _r21 = RegExp(
  '[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}'
  '\u{FE0F}\u{200D}\u{2190}-\u{21FF}\u{2300}-\u{23FF}]',
  unicode: true,
);

List<Violation> checkRule21(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (!inDir(path, 'lib')) return;
    _addMatches(
      out,
      21,
      path,
      code,
      _r21,
      'Emoji/Piktogramm im Code (UI-V3-81): Symbole kommen aus CuraIcons',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 22: Schriften (UI-V3-9): Gewichte 400 bis 600, keine Kursive, ab 13 sp
// ---------------------------------------------------------------------------

final RegExp _r22Weight = RegExp(
  r'\bFontWeight\s*\.\s*(?:bold|w[1237]00|w800|w900)\b',
);
final RegExp _r22Italic = RegExp(r'\bFontStyle\s*\.\s*italic\b');
final RegExp _r22Spec = RegExp(
  r'\bTypeSpec\s*\(\s*\w+\s*,\s*([0-9.]+)\s*,\s*[0-9.]+\s*,\s*(\d+)',
);

List<Violation> checkRule22(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String code) {
    if (!inDir(path, 'lib')) return;
    _addMatches(
      out,
      22,
      path,
      code,
      _r22Weight,
      'Schriftgewicht außerhalb 400 bis 600',
    );
    _addMatches(out, 22, path, code, _r22Italic, 'keine Kursive');
    if (path == 'lib/theme/tokens.dart') {
      for (final RegExpMatch m in _r22Spec.allMatches(code)) {
        final double size = double.parse(m.group(1)!);
        final int weight = int.parse(m.group(2)!);
        if (size < 13 || weight < 400 || weight > 600) {
          out.add(
            Violation(
              22,
              path,
              lineOf(code, m.start),
              'TypeSpec $size sp, Gewicht $weight: erlaubt sind ab 13 sp und 400 bis 600',
            ),
          );
        }
      }
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 23: genau ein Eisberg-Asset (UI-V3-47b)
// ---------------------------------------------------------------------------

/// Zählt die Eisberg-Bilder, die `pubspec.yaml` einträgt. Der Test reicht den
/// Text unter dem Schlüssel `pubspec.yaml` ein.
List<Violation> checkRule23(Map<String, String> files) {
  final String? yaml = files['pubspec.yaml'];
  if (yaml == null) return const <Violation>[];
  final List<String> entries = RegExp(
    r'^\s*-\s*(assets/eisberg/\S+)\s*$',
    multiLine: true,
  ).allMatches(yaml).map((RegExpMatch m) => m.group(1)!).toList();
  if (entries.length == 1 && !entries.single.endsWith('/')) {
    return const <Violation>[];
  }
  return <Violation>[
    Violation(
      23,
      'pubspec.yaml',
      1,
      'genau ein Eisberg-Asset als Datei erwartet, gefunden: $entries',
    ),
  ];
}

// ---------------------------------------------------------------------------
// Physio-Bereich (Plan F2-7, 2 „Statische Regeln“; L6-A13)
// ---------------------------------------------------------------------------

/// Dateien der Physio-Schicht außerhalb von `lib/physio/**`.
const Set<String> kPhysioLayerFiles = <String>{
  'lib/main_physio.dart',
  kPhysioStringsFile,
  'lib/backend/physio_backend.dart',
  'lib/backend/physio_bootstrap.dart',
  'lib/backend/physio_row_mapping.dart',
  'lib/backend/supabase_physio_backend.dart',
};

/// Routenbausteine aus `lib/ui/routes/`, die `lib/physio/**` importieren darf
/// (Plan F2-7, E9). Nicht dabei: `app_routes.dart` (Ziele der Patienten-App).
const Set<String> kPhysioRouteFiles = <String>{
  'lib/ui/routes/cura_date_picker.dart',
  'lib/ui/routes/cura_dialog_route.dart',
  'lib/ui/routes/cura_fullscreen_route.dart',
  'lib/ui/routes/cura_page_route.dart',
  'lib/ui/routes/cura_sheet_route.dart',
  'lib/ui/routes/cura_time_picker.dart',
  'lib/ui/routes/route_focus.dart',
};

/// Verzeichnisse nur der Patienten-App; der Physio-Bereich erreicht sie auch
/// transitiv nicht.
const List<String> kPatientAppOnly = <String>[
  'lib/state',
  'lib/ui/chat',
  'lib/ui/home',
  'lib/ui/messages',
  'lib/ui/record',
  'lib/ui/start',
];

/// Gehört [path] zum Physio-Bereich (ohne den Fake in `lib/dev/`)?
bool isPhysioFile(String path) =>
    inDir(path, 'lib/physio') || kPhysioLayerFiles.contains(path);

/// Direkte Importe einer Datei innerhalb von `lib/` mit Zeile.
List<(String, int)> _libImports(String path, String code) => <(String, int)>[
  for (final RegExpMatch m in _importUri.allMatches(code))
    if (_resolveImport(path, m.group(1)!) case final String t)
      (t, lineOf(code, m.start)),
];

/// Erste Importkette von [from] zu einer Datei, für die [hit] gilt (Suche in
/// der Breite über `lib/`), sonst `null`.
List<String>? _reach(
  Map<String, String> code,
  String from,
  bool Function(String) hit,
) {
  final Set<String> seen = <String>{from};
  final List<List<String>> queue = <List<String>>[
    <String>[from],
  ];
  while (queue.isNotEmpty) {
    final List<String> chain = queue.removeAt(0);
    final String current = chain.last;
    for (final (String target, int _) in _libImports(
      current,
      code[current] ?? '',
    )) {
      if (!seen.add(target)) continue;
      final List<String> next = <String>[...chain, target];
      if (hit(target)) return next;
      if (code.containsKey(target)) queue.add(next);
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
// Regel 24: Importgrenzen Physio/Patienten-App (Plan F2-7, 2 (a), (b), (d));
// dazu `qr_flutter` nur in der QR-Kachel (UI-L6-73, E-V3-10a Nr. 11)
// ---------------------------------------------------------------------------

/// Einzige Datei, die das QR-Paket importieren darf.
const String kQrTileFile = 'lib/ui/components/access_tile.dart';

final RegExp _qrImport = RegExp(
  r'''\b(?:import|export)\s+['"]package:qr(?:_flutter)?/[^'"]*['"]''',
);

List<Violation> checkRule24(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  final Map<String, String> code = _stripped(files);
  code.forEach((String path, String src) {
    if (path != kQrTileFile) {
      for (final RegExpMatch m in _qrImport.allMatches(src)) {
        out.add(
          Violation(
            24,
            path,
            lineOf(src, m.start),
            'QR-Paket nur in $kQrTileFile (AccessTile)',
          ),
        );
      }
    }
    final bool physio = inDir(path, 'lib/physio');
    final bool patientSide =
        inDir(path, 'lib/ui') ||
        inDir(path, 'lib/state') ||
        inDir(path, 'lib/data');
    for (final (String target, int line) in _libImports(path, src)) {
      if (physio) {
        if (inDir(target, 'lib/ui') &&
            !inDir(target, 'lib/ui/components') &&
            !kPhysioRouteFiles.contains(target)) {
          out.add(
            Violation(
              24,
              path,
              line,
              'lib/physio importiert aus lib/ui nur components/ und die '
              'Routenbausteine aus routes/ ($target)',
            ),
          );
        }
        if (inDir(target, 'lib/state')) {
          out.add(
            Violation(
              24,
              path,
              line,
              'lib/physio importiert keinen Zustand der Patienten-App ($target)',
            ),
          );
        }
      }
      if ((physio || kPhysioLayerFiles.contains(path)) &&
          target == kStringsFile) {
        out.add(
          Violation(
            24,
            path,
            line,
            'Physio-Texte nur aus $kPhysioStringsFile, nicht aus $kStringsFile',
          ),
        );
      }
      if (patientSide && isPhysioFile(target)) {
        out.add(
          Violation(
            24,
            path,
            line,
            'Patienten-App importiert nichts aus dem Physio-Bereich ($target)',
          ),
        );
      }
    }
  });
  // Transitiv: die Patienten-App erreicht den Physio-Bereich nicht, der
  // Physio-Bereich erreicht `lib/dev/` nicht (kein Fake im Produkt).
  if (code.containsKey('lib/main.dart')) {
    final List<String>? chain = _reach(code, 'lib/main.dart', isPhysioFile);
    if (chain != null) {
      out.add(
        Violation(
          24,
          'lib/main.dart',
          1,
          'main.dart erreicht den Physio-Bereich: ${chain.join(' -> ')}',
        ),
      );
    }
  }
  // Transitiv: der Physio-Bereich und `main_physio.dart` erreichen weder den
  // Zustand der Patienten-App (`lib/state/`) noch deren Oberflächen (Chat,
  // Start, Heute, Akte …), damit Manny und Patientendaten draußen bleiben.
  for (final String path in code.keys) {
    if (!isPhysioFile(path) && path != 'lib/main_physio.dart') continue;
    final List<String>? chain = _reach(
      code,
      path,
      (String t) => kPatientAppOnly.any((String d) => inDir(t, d)),
    );
    // Direkte Importe meldet schon der Zeilenvergleich oben.
    if (chain != null && chain.length > 2) {
      out.add(
        Violation(
          24,
          path,
          1,
          'Physio-Bereich erreicht die Patienten-App: ${chain.join(' -> ')}',
        ),
      );
    }
  }
  for (final String path in code.keys) {
    if (!isPhysioFile(path)) continue;
    final List<String>? chain = _reach(
      code,
      path,
      (String t) => inDir(t, 'lib/dev'),
    );
    if (chain != null) {
      out.add(
        Violation(
          24,
          path,
          1,
          'Physio-Bereich erreicht lib/dev/: ${chain.join(' -> ')}',
        ),
      );
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Regel 25: keine Chat-Begriffe im Physio-Bereich (Plan F2-7, 2 (c); O-27)
// ---------------------------------------------------------------------------

/// Präzisierung (Nutzerentscheid zu Brief E-V3-10, 2026-12-21): ausgenommen
/// sind genau diese Texte in `strings_physio_de.dart` (Zielname und Titel des
/// Platzhalters), die Namen der Konstanten mit diesen Werten und das Symbol
/// `CuraIcons.chat` des Ziels (Brief E-V3-10, 3). Gemeint sind Chat-Modelle
/// und -Logik.
const Set<String> kPhysioChatTexts = <String>{'Chats', 'Chats kommen später'};

final RegExp _r25Term = RegExp(
  r'chat|manny|outbox|recordrepository',
  caseSensitive: false,
);
final RegExp _r25Icon = RegExp(r'\bCuraIcons\s*\.\s*chat\b');

/// Namen der Konstanten in [strings], deren Wert ein ausgenommener Text ist.
Set<String> _exemptChatConstants(String strings) => <String>{
  for (final RegExpMatch m in RegExp(
    r'''\bconst\s+(?:String\s+)?(\w+)\s*=\s*(['"])([^'"]*)\2\s*;''',
  ).allMatches(strings))
    if (kPhysioChatTexts.contains(m.group(3))) m.group(1)!,
};

String _blank(String s) => s.replaceAll(RegExp(r'[^\n]'), ' ');

List<Violation> checkRule25(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  final Map<String, String> code = _stripped(files);
  final Set<String> names = _exemptChatConstants(
    code[kPhysioStringsFile] ?? '',
  );
  final RegExp? exemptNames = names.isEmpty
      ? null
      : RegExp('\\b(?:${names.join('|')})\\b');
  code.forEach((String path, String src) {
    if (!isPhysioFile(path)) return;
    String scan = src.replaceAllMapped(_r25Icon, (Match m) => _blank(m[0]!));
    if (exemptNames != null) {
      scan = scan.replaceAllMapped(exemptNames, (Match m) => _blank(m[0]!));
    }
    if (path == kPhysioStringsFile) {
      for (final String text in kPhysioChatTexts) {
        scan = scan.replaceAllMapped(
          RegExp('([\'"])${RegExp.escape(text)}\\1'),
          (Match m) => _blank(m[0]!),
        );
      }
    }
    _addMatches(
      out,
      25,
      path,
      scan,
      _r25Term,
      'kein Chat-Begriff und kein Chat-Modell im Physio-Bereich (Ausnahme: '
      '„Chats“/„Chats kommen später“ in $kPhysioStringsFile)',
    );
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 26: Physio-Bereich ohne Logausgaben und ohne Patientenspeicher
// (KONVENTIONEN: keine Werte, Passwörter oder Namen in Logs; L6-A14)
// ---------------------------------------------------------------------------

final RegExp _r26Log = RegExp(
  r'\b(?:print|debugPrint|log)\s*\(|dart:developer|\bSharedPreferences\b',
);
final RegExp _r26Key = RegExp(r'''['"]curaone\.''');

List<Violation> checkRule26(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String src) {
    if (!isPhysioFile(path)) return;
    _addMatches(
      out,
      26,
      path,
      src,
      _r26Log,
      'keine Ausgaben in Logs und kein direkter Gerätespeicher',
    );
    _addMatches(
      out,
      26,
      path,
      src,
      _r26Key,
      'keine Speicherschlüssel der Patienten-App (curaone.*)',
    );
    for (final (String target, int line) in _libImports(path, src)) {
      if (inDir(target, 'lib/data') &&
          target != 'lib/data/key_value_store.dart') {
        out.add(
          Violation(
            26,
            path,
            line,
            'kein Speicher der Patienten-App im Physio-Bereich ($target)',
          ),
        );
      }
    }
  });
  return out;
}

// ---------------------------------------------------------------------------
// Regel 27: `.order(` nennt die Richtung (`ascending:`) ausdrücklich; der
// Standard von postgrest-dart ist absteigend (Review F2-8K, Befund 13)
// ---------------------------------------------------------------------------

final RegExp _r27Order = RegExp(r'\.order\s*\(');

List<Violation> checkRule27(Map<String, String> files) {
  final List<Violation> out = <Violation>[];
  _stripped(files).forEach((String path, String src) {
    for (final Call call in findCalls(src, _r27Order)) {
      if (call.named('ascending') == null) {
        out.add(
          Violation(
            27,
            path,
            lineOf(src, call.start),
            '.order(…) ohne ausdrückliches ascending: (Standard ist absteigend)',
          ),
        );
      }
    }
  });
  return out;
}

/// Alle Regeln in Reihenfolge.
final Map<int, List<Violation> Function(Map<String, String>)> kRules =
    <int, List<Violation> Function(Map<String, String>)>{
      1: checkRule1,
      2: checkRule2,
      3: checkRule3,
      4: checkRule4,
      5: checkRule5,
      6: checkRule6,
      7: checkRule7,
      8: checkRule8,
      9: checkRule9,
      10: checkRule10,
      11: checkRule11,
      12: checkRule12,
      13: checkRule13,
      14: checkRule14,
      15: checkRule15,
      16: checkRule16,
      17: checkRule17,
      18: checkRule18,
      19: checkRule19,
      20: checkRule20,
      21: checkRule21,
      22: checkRule22,
      23: checkRule23,
      24: checkRule24,
      25: checkRule25,
      26: checkRule26,
      27: checkRule27,
    };
