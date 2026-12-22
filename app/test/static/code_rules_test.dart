// Test C (Plan 12.3): statische Code-Regeln 1–27 gegen `lib/` (seit V3-8 auf
// Design-Brief v3 umgestellt). Ein Selbsttest je Regel prüft Beispielcode
// (Verstoß wird erkannt, erlaubte Form nicht), damit die Regeln auch dann
// belastbar sind, wenn `lib/` sauber ist.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'code_rules.dart';
import 'code_scan.dart';

/// Liest alle `.dart`-Dateien unter `lib/` (Pfade relativ zum Paketstamm).
Map<String, String> readLib() {
  final Map<String, String> files = <String, String>{};
  for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
    if (e is File && e.path.endsWith('.dart')) {
      files[normalizePath(e.path)] = e.readAsStringSync();
    }
  }
  return files;
}

void expectNoViolations(List<Violation> v) {
  expect(v, isEmpty, reason: v.join('\n'));
}

void main() {
  final Map<String, String> lib = readLib();

  test('Scanner sieht lib/ (mindestens die Theme-Dateien)', () {
    expect(lib.keys, contains('lib/theme/tokens.dart'));
    expect(lib.keys, contains('lib/main.dart'));
  });

  group('lib/ verletzt keine Regel', () {
    for (final MapEntry<int, List<Violation> Function(Map<String, String>)> r
        in kRules.entries) {
      if (r.key == 23) continue; // Regel 23 liest die pubspec.yaml (unten)
      test('Regel ${r.key}', () => expectNoViolations(r.value(lib)));
    }

    test('Regel 23: genau ein Eisberg-Asset in der pubspec.yaml', () {
      expectNoViolations(
        checkRule23(<String, String>{
          'pubspec.yaml': File('pubspec.yaml').readAsStringSync(),
        }),
      );
      final List<FileSystemEntity> files = Directory('assets/eisberg')
          .listSync()
          .whereType<File>()
          .toList();
      expect(files, hasLength(1), reason: 'genau eine Datei im Ordner');
    });
  });

  group('Scanner', () {
    test('Kommentare entfernen, Strings und Zeilen erhalten', () {
      const String src =
          "final a = 'http://x'; // Color(0xFF)\n/* Colors.red */ final b = \"//\";\n";
      final String out = stripComments(src);
      expect(out, contains("'http://x'"));
      expect(out, contains('"//"'));
      expect(out.contains('Color(0xFF)'), isFalse);
      expect(out.contains('Colors.red'), isFalse);
      expect(out.length, src.length);
      expect(out.split('\n').length, src.split('\n').length);
    });

    test('Interpolation und Triple-Quotes', () {
      const String src =
          "final a = 'x \${b ? 'y' : \"z\"} // kein Kommentar';\nfinal c = '''\n// auch keiner\n''';\n";
      final String out = stripComments(src);
      expect(out, src);
    });

    test('Aufrufe und Argumente (positional/benannt, verschachtelt)', () {
      const String code = "Foo(1, bar: Baz(2, 3), c: 'a,b)', d)";
      final List<Call> calls = findCalls(code, RegExp(r'\bFoo\s*\('));
      expect(calls.length, 1);
      final List<Arg> args = calls.single.args;
      expect(args.length, 4);
      expect(args[0].name, isNull);
      expect(args[1].name, 'bar');
      expect(args[1].value.trim(), 'Baz(2, 3)');
      expect(args[2].name, 'c');
      expect(args[3].value.trim(), 'd');
    });

    test('Zahl-Literale: Hex und Exponent zählen, Null nicht (MINOR-2)', () {
      expect(nonZeroNumbers('0xFF112233'), <String>['0xFF112233']);
      expect(nonZeroNumbers('0x10'), <String>['0x10']);
      expect(nonZeroNumbers('1e1'), <String>['1e1']);
      expect(nonZeroNumbers('2.5E-3'), <String>['2.5E-3']);
      expect(nonZeroNumbers('0x0'), isEmpty);
      expect(nonZeroNumbers('0e0'), isEmpty);
      expect(nonZeroNumbers('0'), isEmpty);
      expect(nonZeroNumbers('0.0'), isEmpty);
      expect(nonZeroNumbers('x2 + CuraSpace.s4 * 3'), <String>['3']);
      expect(nonZeroNumbers('12.5, 8'), <String>['12.5', '8']);
    });
  });

  group('Selbsttest je Regel', () {
    test('Regel 1: Farben und fontSize nur in lib/theme/', () {
      expect(
        checkRule1(<String, String>{
          'lib/ui/a.dart': 'final c = Color(0xFF000000);',
        }),
        hasLength(1),
      );
      expect(
        checkRule1(<String, String>{
          'lib/ui/a.dart': 'final c = Color.fromARGB(1, 2, 3, 4);',
        }),
        hasLength(1),
      );
      expect(
        checkRule1(<String, String>{'lib/ui/a.dart': 'final c = Colors.red;'}),
        hasLength(1),
      );
      expect(
        checkRule1(<String, String>{
          'lib/ui/a.dart': 'final s = TextStyle(fontSize: 12);',
        }),
        hasLength(1),
      );
      // erlaubt
      expect(
        checkRule1(<String, String>{
          'lib/ui/a.dart':
              'final c = Colors.transparent; final d = CuraColors.dark;',
        }),
        isEmpty,
      );
      expect(
        checkRule1(<String, String>{
          'lib/theme/t.dart': 'final c = Color(0xFF000000); fontSize: 12',
        }),
        isEmpty,
      );
      expect(
        checkRule1(<String, String>{
          'lib/ui/a.dart': '// Color(0xFF000000) und fontSize: 12 im Kommentar',
        }),
        isEmpty,
      );
    });

    test('Regel 2: Zahl-Literale in Layout-Konstruktoren', () {
      Map<String, String> f(String code) => <String, String>{
        'lib/ui/a.dart': code,
      };
      expect(checkRule2(f('final p = EdgeInsets.all(16);')), hasLength(1));
      expect(
        checkRule2(
          f(
            'final p = EdgeInsets.symmetric(horizontal: 8, vertical: CuraSpace.s2);',
          ),
        ),
        hasLength(1),
      );
      expect(
        checkRule2(f('final w = SizedBox(width: 12, child: x);')),
        hasLength(1),
      );
      expect(
        checkRule2(f('final r = BorderRadius.circular(24);')),
        hasLength(1),
      );
      expect(
        checkRule2(f('final d = Duration(milliseconds: 200);')),
        hasLength(1),
      );
      expect(checkRule2(f('Positioned(left: 4, child: x)')), hasLength(1));
      expect(checkRule2(f('Container(height: 40)')), hasLength(1));
      expect(checkRule2(f('BoxConstraints(maxWidth: 560)')), hasLength(1));
      expect(checkRule2(f('BoxShadow(blurRadius: 8)')), hasLength(1));
      expect(checkRule2(f('Border.all(width: 2)')), hasLength(1));
      expect(checkRule2(f('c.withValues(alpha: 0.5)')), hasLength(1));
      expect(checkRule2(f('c.withOpacity(0.5)')), hasLength(1));
      // erlaubt: Tokens, Null, EdgeInsets.zero, SizedBox.shrink, andere Argumente
      expect(checkRule2(f('EdgeInsets.all(CuraSpace.s4)')), isEmpty);
      expect(checkRule2(f('EdgeInsets.all(0)')), isEmpty);
      expect(checkRule2(f('EdgeInsets.zero')), isEmpty);
      expect(checkRule2(f('SizedBox.shrink()')), isEmpty);
      expect(
        checkRule2(
          f('SizedBox(key: Key(\'a1\'), width: CuraSize.touchTarget)'),
        ),
        isEmpty,
      );
      expect(checkRule2(f('Duration(seconds: 4)')), isEmpty);
      expect(
        checkRule2(
          f('Positioned(left: CuraSpace.s4, child: Opacity(opacity: 0.5))'),
        ),
        isEmpty,
      );
      // Ausnahme: lib/theme. manny.dart ist seit Brief v2 keine mehr (PNGs).
      expect(
        checkRule2(<String, String>{'lib/theme/x.dart': 'EdgeInsets.all(16)'}),
        isEmpty,
      );
      expect(
        checkRule2(<String, String>{
          'lib/ui/components/manny.dart': 'BoxConstraints(maxWidth: 560)',
        }),
        hasLength(1),
      );
    });

    test('Regel 3: kein BackdropFilter und kein Blur, an keiner Stelle', () {
      for (final String code in <String>[
        'BackdropFilter(filter: f)',
        'CuraBlur(child: x)',
        'ImageFiltered(imageFilter: f)',
        'ImageFilter.blur(sigmaX: s)',
        'BlurBudgetScope(child: x)',
      ]) {
        for (final String path in <String>[
          'lib/ui/a.dart',
          'lib/ui/components/bottom_nav.dart',
          'lib/ui/routes/cura_sheet_route.dart',
          'lib/theme/x.dart',
        ]) {
          expect(
            checkRule3(<String, String>{path: code}),
            hasLength(1),
            reason: '$path $code',
          );
        }
      }
      // Kommentare zählen nicht.
      expect(
        checkRule3(<String, String>{
          'lib/ui/a.dart': '// BackdropFilter ist weg',
        }),
        isEmpty,
      );
    });

    test('Regel 4: Statusfarbe error', () {
      const String notice = 'lib/ui/components/notice_card.dart';
      // nicht erlaubte Datei
      expect(
        checkRule4(<String, String>{'lib/ui/a.dart': 'Icon(color: c.error)'}),
        hasLength(1),
      );
      // in der Allowlist: erlaubt
      expect(
        checkRule4(<String, String>{notice: 'Icon(color: c.error)'}),
        isEmpty,
      );
      // nie in Knöpfen, Wahlkarten und Segmenten
      for (final String f in <String>[
        'lib/ui/components/cura_buttons.dart',
        'lib/ui/components/choice_card.dart',
        'lib/ui/components/segmented.dart',
      ]) {
        expect(
          checkRule4(<String, String>{f: 'final c2 = colors.error;'}),
          hasLength(greaterThanOrEqualTo(1)),
          reason: f,
        );
      }
      // Alias zählt wie das Token
      expect(
        checkRule4(<String, String>{
          'lib/ui/a.dart': 'final e = c.error; Icon(color: e);',
        }),
        hasLength(2),
      );
      // lib/theme ausgenommen (Definition der Rolle)
      expect(
        checkRule4(<String, String>{
          'lib/theme/cura_theme.dart': 'error: colors.error',
        }),
        isEmpty,
      );
      // `NoticeKind.error` ist keine Farbe
      expect(
        checkRule4(<String, String>{'lib/ui/a.dart': 'kind: NoticeKind.error'}),
        isEmpty,
      );
    });

    test('Regel 5: lead/reward nie als Textfarbe', () {
      Map<String, String> f(String code, [String p = 'lib/ui/a.dart']) =>
          <String, String>{p: code};
      expect(
        checkRule5(f('Text(x, style: TextStyle(color: c.lead))')),
        hasLength(1),
      );
      expect(
        checkRule5(f('final s = base.copyWith(color: colors.reward);')),
        hasLength(1),
      );
      expect(
        checkRule5(
          f(
            'TextButton.styleFrom(foregroundColor: colors.lead)',
            'lib/theme/cura_theme.dart',
          ),
        ),
        hasLength(1),
      );
      // erlaubt
      expect(checkRule5(f('TextStyle(color: c.leadText)')), isEmpty);
      expect(checkRule5(f('TextStyle(color: c.rewardText)')), isEmpty);
      expect(checkRule5(f('TextStyle(color: c.text1)')), isEmpty);
      expect(checkRule5(f('BoxDecoration(color: c.lead)')), isEmpty); // Fläche
      expect(
        checkRule5(f('CuraIcon(CuraIcons.flag, color: c.lead)')),
        isEmpty,
      ); // Symbol
      expect(
        checkRule5(f('TextButton.styleFrom(foregroundColor: colors.leadText)')),
        isEmpty,
      );
    });

    test('Regel 6: genau eine Klassendefinition der geteilten Widgets', () {
      expect(
        checkRule6(<String, String>{
          'lib/ui/components/choice_card.dart': 'class ChoiceCard {}',
        }),
        isEmpty,
      );
      expect(
        checkRule6(<String, String>{
          'lib/ui/components/choice_card.dart': 'class ChoiceCard {}',
          'lib/ui/data_sheet/x.dart': 'class _ChoiceCard {}',
        }),
        hasLength(1),
      );
      expect(
        checkRule6(<String, String>{
          'lib/ui/a.dart': 'class ChoiceCardState {}',
        }),
        isEmpty,
      );
      // beide Orte vorhanden: beide müssen die Klasse nutzen
      final Map<String, String> both = <String, String>{
        'lib/ui/components/input_field.dart': 'class DateField {}',
        'lib/ui/onboarding/step4.dart': 'DateField()',
        'lib/ui/data_sheet/sheet.dart': 'Text(x)',
      };
      expect(checkRule6(both), hasLength(1));
      both['lib/ui/data_sheet/sheet.dart'] = 'DateField()';
      expect(checkRule6(both), isEmpty);
    });

    test('Regel 7: lib/logic und lib/l10n ohne Flutter und dart:ui', () {
      expect(
        checkRule7(<String, String>{
          'lib/logic/a.dart': "import 'package:flutter/material.dart';",
        }),
        hasLength(1),
      );
      expect(
        checkRule7(<String, String>{'lib/logic/a.dart': "import 'dart:ui';"}),
        hasLength(1),
      );
      expect(
        checkRule7(<String, String>{
          'lib/l10n/strings_de.dart':
              "import 'package:flutter_localizations/x.dart';",
        }),
        hasLength(1),
      );
      expect(
        checkRule7(<String, String>{
          'lib/logic/a.dart': "export 'package:flutter/foundation.dart';",
        }),
        hasLength(1),
      );
      expect(
        checkRule7(<String, String>{
          'lib/logic/a.dart': "import 'dart:math'; import 'clock.dart';",
        }),
        isEmpty,
      );
      expect(
        checkRule7(<String, String>{
          'lib/ui/a.dart': "import 'package:flutter/material.dart';",
        }),
        isEmpty,
      );
      expect(
        checkRule7(<String, String>{
          'lib/logic/a.dart': "// import 'package:flutter/material.dart';",
        }),
        isEmpty,
      );
    });

    test('Regel 8: Texte nur aus strings_de.dart', () {
      Map<String, String> f(String code) => <String, String>{
        'lib/ui/a.dart': code,
      };
      expect(checkRule8(f("Text('Hallo')")), hasLength(1));
      expect(checkRule8(f('Text("Hallo")')), hasLength(1));
      expect(
        checkRule8(f("const Text('Hallo \$name', style: s)")),
        hasLength(1),
      );
      expect(
        checkRule8(f("Semantics(label: 'Zurück', child: x)")),
        hasLength(1),
      );
      expect(checkRule8(f("Tooltip(message: 'Info', child: x)")), hasLength(1));
      expect(checkRule8(f("InputDecoration(hintText: 'Name')")), hasLength(1));
      expect(checkRule8(f('InputDecoration(labelText: "Name")')), hasLength(1));
      expect(checkRule8(f("Image(semanticsLabel: 'Bild')")), hasLength(1));
      // erlaubt
      expect(checkRule8(f('Text(S.hello, key: Key(\'k\'))')), isEmpty);
      expect(checkRule8(f('Semantics(label: S.back, child: x)')), isEmpty);
      // Lücke 1 (MINOR-6): Satztext in einer Konstante, als Text benutzt.
      expect(
        checkRule8(
          f("const String _hidden = 'Versteckter Text';\nText(_hidden)"),
        ),
        hasLength(1),
      );
      expect(
        checkRule8(
          f("static const _t = 'Zwei Wörter';\nSemantics(label: _t, child: x)"),
        ),
        hasLength(1),
      );
      // Einzelwörter (Schlüssel, Namen) und nicht verwendete Konstanten sind
      // kein Text.
      expect(checkRule8(f("const String _key = 'abc';\nText(_key)")), isEmpty);
      expect(
        checkRule8(
          f("const String _hidden = 'Versteckter Text';\nfoo(_hidden)"),
        ),
        isEmpty,
      );
      expect(checkRule8(f('Tooltip(message: S.info, child: x)')), isEmpty);
      expect(checkRule8(f("Semantics(identifier: 'x', child: x)")), isEmpty);
      expect(checkRule8(f("SelectableText('x')")), isEmpty);
      expect(
        checkRule8(<String, String>{
          kStringsFile: "static const a = Text('x');",
        }),
        isEmpty,
      );
    });

    test('Regel 9: keine Animation in manny.dart', () {
      for (final String name in <String>['manny.dart']) {
        final String p = 'lib/ui/components/$name';
        expect(
          checkRule9(<String, String>{p: 'late AnimationController c;'}),
          hasLength(1),
        );
        expect(
          checkRule9(<String, String>{
            p: 'class X extends State with SingleTickerProviderStateMixin {}',
          }),
          hasLength(1),
        );
        expect(
          checkRule9(<String, String>{p: 'final t = Ticker(cb);'}),
          hasLength(1),
        );
        expect(
          checkRule9(<String, String>{p: 'CustomPaint(painter: p)'}),
          isEmpty,
        );
      }
      expect(
        checkRule9(<String, String>{
          'lib/ui/components/path_node.dart': 'AnimationController c;',
        }),
        isEmpty,
      );
    });

    test('Regel 10: Ton in strings_de.dart', () {
      Map<String, String> f(String code) => <String, String>{
        kStringsFile: code,
      };
      expect(
        checkRule10(f("static const a = 'Haben Sie Ihre Übung gemacht?';")),
        isNotEmpty,
      );
      expect(
        checkRule10(f("static const a = 'Das ist Ihr Pfad.';")),
        hasLength(1),
      );
      expect(
        checkRule10(f("static const a = 'Sag uns, ob Sie bereit sind.';")),
        hasLength(1),
      ); // mitten im Satz
      expect(
        checkRule10(f("static const a = 'Sie kommt gleich.';")),
        hasLength(1),
      ); // Satzanfang: Allowlist nötig
      expect(
        checkRule10(f("static const a = 'Das ist gut. Sie kommt gleich.';")),
        hasLength(1),
      );
      expect(
        checkRule10(f("static const a = 'Dein Patient wartet.';")),
        hasLength(1),
      );
      expect(
        checkRule10(f("static const a = 'Der Therapieplan steht.';")),
        hasLength(1),
      );
      expect(
        checkRule10(f("static const a = 'Compliance zählt.';")),
        hasLength(1),
      );
      // Stufe 1 (erweitert): verboten
      for (final String w in <String>[
        'Adhärenz',
        'Adhaerenz',
        'Kontraindikation',
        'Behandlungsplan',
        'Klient',
        'Rehabilitand',
        'Pathologie',
        'Anamnese',
      ]) {
        expect(
          checkRule10(f("static const a = 'Das $w zählt.';")),
          hasLength(1),
          reason: w,
        );
      }
      // Stufe 2: Beobachtungsliste, ohne Allowlist-Eintrag Fehler
      for (final String w in <String>[
        'Diagnose',
        'Symptom',
        'Befund',
        'Medikation',
        'Dosierung',
        'Läsion',
        'Ruptur',
      ]) {
        expect(
          checkRule10(f("static const a = 'Die $w zählt.';")),
          hasLength(1),
          reason: w,
        );
      }
      // „Therapie“ allein und Physiotherapie bleiben erlaubt
      expect(
        checkRule10(f("static const a = 'Physiotherapie, Praxis Müller';")),
        isEmpty,
      );
      expect(
        checkRule10(f("static const a = 'Die Therapie läuft.';")),
        isEmpty,
      );
      expect(
        checkRule10(f("static const a = 'Indikation und Proband.';")),
        hasLength(2),
      );
      // erlaubt
      expect(
        checkRule10(
          f(
            "static const a = 'Schön, dass du da bist. Wie geht es dir?'; // Ihre",
          ),
        ),
        isEmpty,
      );
      expect(
        checkRule10(f("static const a = 'Ich sehe sie gleich.';")),
        isEmpty,
      );
      expect(
        checkRule10(<String, String>{'lib/ui/a.dart': "Text('Ihr Patient')"}),
        isEmpty,
      ); // nur strings_de.dart
      expect(checkRule10(<String, String>{}), isEmpty); // Datei fehlt
    });

    test('Regel 11: kein Abschneiden', () {
      Map<String, String> f(String code) => <String, String>{
        'lib/ui/a.dart': code,
      };
      expect(
        checkRule11(f('Text(x, overflow: TextOverflow.ellipsis)')),
        hasLength(1),
      );
      expect(
        checkRule11(f('Text(x, overflow: TextOverflow.clip)')),
        hasLength(1),
      );
      expect(
        checkRule11(f('Text(x, overflow: TextOverflow.fade)')),
        hasLength(1),
      );
      expect(checkRule11(f('FittedBox(child: Text(x))')), hasLength(1));
      expect(checkRule11(f('FittedBox(child: Icon(Icons.add))')), isEmpty);
      expect(checkRule11(f('Text(x, maxLines: 2)')), hasLength(1));
      // Lücke 2 (MINOR-6): Text verkleinern.
      expect(
        checkRule11(
          f('MediaQuery(data: d.copyWith(textScaler: TextScaler.linear(0.8)))'),
        ),
        hasLength(1),
      );
      expect(
        checkRule11(
          f('MediaQuery(data: d.copyWith(textScaler: TextScaler.linear(1.3)))'),
        ),
        isEmpty,
      );
      expect(
        checkRule11(f('Transform.scale(scale: 0.5, child: Text(S.a))')),
        hasLength(1),
      );
      expect(
        checkRule11(f('Transform.scale(scale: 0.5, child: icon)')),
        isEmpty,
      );
      expect(
        checkRule11(f('Text(x, overflow: TextOverflow.visible)')),
        isEmpty,
      );
    });

    test('Regel 12: Manny-Chat ohne Mikrofon, Menü und „Neuer Chat“', () {
      Map<String, String> f(String path, String code) => <String, String>{
        path: code,
      };
      expect(
        checkRule12(
          f('lib/ui/chat/manny_chat_screen.dart', 'CuraIcon(CuraIcons.mic)'),
        ),
        hasLength(1),
      );
      expect(
        checkRule12(
          f('lib/ui/chat/manny_chat_screen.dart', 'CuraIcon(CuraIcons.menu)'),
        ),
        hasLength(1),
      );
      expect(
        checkRule12(
          f('lib/ui/chat/manny_chat_screen.dart', "final a = 'Neuer Chat';"),
        ),
        hasLength(1),
      );
      // Mikro im Onboarding bleibt erlaubt, außerhalb der Chat-Gruppe
      expect(
        checkRule12(
          f('lib/ui/onboarding/step1_name.dart', 'CuraIcon(CuraIcons.mic)'),
        ),
        isEmpty,
      );
      expect(
        checkRule12(f('lib/ui/chat/a.dart', 'CuraIcon(CuraIcons.chat)')),
        isEmpty,
      );
    });

    test('Regel 13: Kommentar in lib/ui/messages', () {
      const String p = 'lib/ui/messages/contact_row.dart';
      expect(
        checkRule13(<String, String>{
          p: '// Unverbindlicher Platzhalter, keine Spec\nclass A {}',
        }),
        isEmpty,
      );
      expect(
        checkRule13(<String, String>{
          p: '\n\n// Unverbindlicher Platzhalter, keine Spec (K10)\nclass A {}',
        }),
        isEmpty,
      );
      expect(checkRule13(<String, String>{p: 'class A {}'}), hasLength(1));
      expect(
        checkRule13(<String, String>{
          p: "import 'x.dart';\n// Unverbindlicher Platzhalter, keine Spec",
        }),
        hasLength(1),
      );
      expect(
        checkRule13(<String, String>{'lib/ui/chat/a.dart': 'class A {}'}),
        isEmpty,
      );
    });

    test('Regel 14: Nachrichten teilen kein Datenmodell mit dem Chat', () {
      const String p = 'lib/ui/messages/messages_screen.dart';
      expect(
        checkRule14(<String, String>{
          p: "import '../../logic/chat_model.dart';",
        }),
        hasLength(1),
      );
      expect(
        checkRule14(<String, String>{
          p: "import '../../data/manny_chat_source.dart';",
        }),
        hasLength(1),
      );
      expect(
        checkRule14(<String, String>{p: 'final m = ChatMessage();'}),
        hasLength(1),
      );
      expect(
        checkRule14(<String, String>{p: "import 'example_contacts.dart';"}),
        isEmpty,
      );
      expect(
        checkRule14(<String, String>{
          'lib/ui/chat/a.dart': "import '../../logic/chat_model.dart';",
        }),
        isEmpty,
      );
    });

    test('Regel 15: Chat/Nachrichten ohne Speicher und Mutationen', () {
      const String chat = 'lib/ui/chat/manny_chat_screen.dart';
      expect(
        checkRule15(<String, String>{chat: 'final s = StateStore();'}),
        hasLength(1),
      );
      expect(
        checkRule15(<String, String>{chat: 'SharedPreferencesAsync()'}),
        hasLength(1),
      );
      expect(
        checkRule15(<String, String>{chat: 'PrefsStateStore()'}),
        hasLength(1),
      );
      expect(
        checkRule15(<String, String>{chat: 'AppScope.of(context).deleteAll()'}),
        hasLength(1),
      );
      expect(
        checkRule15(<String, String>{
          'lib/ui/messages/a.dart': 'controller.logTraining(forDay: d)',
        }),
        hasLength(1),
      );
      expect(
        checkRule15(<String, String>{
          'lib/data/manny_chat_source.dart': 'c.setName("x")',
        }),
        hasLength(1),
      );
      expect(
        checkRule15(<String, String>{
          chat: 'final n = AppScope.of(context).state.name;',
        }),
        isEmpty,
      );
      expect(
        checkRule15(<String, String>{'lib/ui/path/a.dart': 'c.logTraining()'}),
        isEmpty,
      );
    });

    test('Regel 16: Eingabeleiste des Chats nur deaktiviert', () {
      const String p = 'lib/ui/chat/chat_frame.dart';
      expect(checkRule16(<String, String>{p: 'TextField()'}), hasLength(1));
      expect(checkRule16(<String, String>{p: 'EditableText()'}), hasLength(1));
      expect(
        checkRule16(<String, String>{p: 'final bool canSend;'}),
        hasLength(1),
      );
      expect(
        checkRule16(<String, String>{p: 'final VoidCallback onSend;'}),
        hasLength(1),
      );
      expect(
        checkRule16(<String, String>{p: 'final bool active;'}),
        hasLength(1),
      );
      expect(
        checkRule16(<String, String>{
          p: 'ExcludeFocus(child: Semantics(enabled: false))',
        }),
        isEmpty,
      );
      expect(
        checkRule16(<String, String>{'lib/ui/a.dart': 'TextField()'}),
        isEmpty,
      );
    });
  });
  group('Regel 17: Uhr nur über Clock', () {
    test('DateTime.now nur im Kompositions- und Himmelsuhr-Code', () {
      for (final String path in <String>[
        'lib/ui/components/screen_frame.dart',
        'lib/theme/sky_tokens.dart',
        'lib/state/sky_scope.dart',
        'lib/logic/streak.dart',
      ]) {
        expect(
          checkRule17(<String, String>{path: 'final t = DateTime.now();'}),
          hasLength(1),
          reason: path,
        );
      }
      for (final String path in <String>[
        'lib/logic/world_time.dart',
        'lib/logic/clock.dart',
        'lib/main.dart',
        'lib/dev/preview_app.dart',
      ]) {
        expect(
          checkRule17(<String, String>{path: 'final t = DateTime.now;'}),
          isEmpty,
          reason: path,
        );
      }
      // Kommentare zählen nicht.
      expect(
        checkRule17(<String, String>{
          'lib/ui/a.dart': '// DateTime.now ist verboten',
        }),
        isEmpty,
      );
    });
  });

  group('Regeln 19 bis 23 (v3, V3-8)', () {
    Map<String, String> f(String code, [String p = 'lib/ui/a.dart']) =>
        <String, String>{p: code};

    test('Regel 19: keine Altkomponente, kein Manny-Knopf, keine Welt', () {
      for (final String code in <String>[
        'MannyChatButton(onPressed: f)',
        'MannyButton()',
        "import 'manny_chat_button.dart';",
        'GlassCard(child: x)',
        'WorldBackground()',
        'WorldScope.paletteOf(context)',
        'BlurTokens.sigma',
        'FloatingNav(items: i)',
        'PillButton(label: l)',
        'OrbNode()',
        "import '../../logic/path_layout.dart';",
        'class ChatComposer {}',
      ]) {
        expect(checkRule19(f(code)), hasLength(1), reason: code);
      }
      // erlaubte Nachfolger und Kommentare
      for (final String code in <String>[
        'PrimaryButton(label: l)',
        'BottomNav(items: i)',
        'ChoiceCard()',
        'Avatar.manny()',
        '// früher: MannyChatButton und GlassCard',
        'final mannyChat = 1;',
      ]) {
        expect(checkRule19(f(code)), isEmpty, reason: code);
      }
    });

    test('Regel 20: Verläufe nur in sky_tokens und iceberg_painter', () {
      expect(checkRule20(f('LinearGradient(colors: c)')), hasLength(1));
      expect(checkRule20(f('RadialGradient(colors: c)')), hasLength(1));
      expect(
        checkRule20(
          f('LinearGradient(colors: c)', 'lib/theme/cura_colors.dart'),
        ),
        hasLength(1),
      );
      for (final String ok in kGradientAllowlist) {
        expect(
          checkRule20(f('LinearGradient(colors: c)', ok)),
          isEmpty,
          reason: ok,
        );
      }
      expect(checkRule20(f('// LinearGradient früher')), isEmpty);
    });

    test('Regel 21: keine Emojis im Code, in Kommentaren erlaubt', () {
      for (final String code in <String>[
        "final a = 'Geschafft 🎉';",
        "final a = '🔥';",
        "final a = '⭐';",
        "final a = '✓ erledigt';",
        "final a = '→ weiter';",
      ]) {
        expect(checkRule21(f(code)), hasLength(1), reason: code);
      }
      expect(checkRule21(f("final a = 'Geschafft';")), isEmpty);
      expect(checkRule21(f("final a = 'Wdh. · 3 × 12';")), isEmpty);
      expect(checkRule21(f('// 🔥 war früher ein Emoji')), isEmpty);
    });

    test('Regel 22: Schriftgewichte 400 bis 600, keine Kursive, ab 13 sp', () {
      expect(
        checkRule22(f('TextStyle(fontWeight: FontWeight.bold)')),
        hasLength(1),
      );
      expect(
        checkRule22(f('TextStyle(fontWeight: FontWeight.w700)')),
        hasLength(1),
      );
      expect(
        checkRule22(f('TextStyle(fontWeight: FontWeight.w300)')),
        hasLength(1),
      );
      expect(
        checkRule22(f('TextStyle(fontStyle: FontStyle.italic)')),
        hasLength(1),
      );
      expect(checkRule22(f('TextStyle(fontWeight: FontWeight.w500)')), isEmpty);
      expect(checkRule22(f('TextStyle(fontWeight: FontWeight.w600)')), isEmpty);
      const String t = 'lib/theme/tokens.dart';
      expect(
        checkRule22(
          f('static const TypeSpec a = TypeSpec(barlow, 12, 16, 500);', t),
        ),
        hasLength(1),
      );
      expect(
        checkRule22(
          f('static const TypeSpec a = TypeSpec(barlow, 16, 22, 700);', t),
        ),
        hasLength(1),
      );
      expect(
        checkRule22(
          f('static const TypeSpec a = TypeSpec(barlow, 16, 22, 300);', t),
        ),
        hasLength(1),
      );
      expect(
        checkRule22(
          f(
            'static const TypeSpec a = TypeSpec(\n  barlowCondensed,\n  96,\n  96,\n  600,\n);',
            t,
          ),
        ),
        isEmpty,
      );
      expect(
        checkRule22(
          f('static const TypeSpec a = TypeSpec(barlow, 13, 16, 400);', t),
        ),
        isEmpty,
      );
    });

    test('Regel 23: genau ein Eisberg-Asset', () {
      Map<String, String> y(String assets) => <String, String>{
        'pubspec.yaml': 'flutter:\n  assets:\n$assets',
      };
      expect(
        checkRule23(y('    - assets/eisberg/eisberg_szene.webp\n')),
        isEmpty,
      );
      expect(checkRule23(y('    - assets/manny/brille/\n')), hasLength(1));
      expect(
        checkRule23(
          y('    - assets/eisberg/a.webp\n    - assets/eisberg/b.webp\n'),
        ),
        hasLength(1),
      );
      expect(checkRule23(y('    - assets/eisberg/\n')), hasLength(1));
      expect(checkRule23(<String, String>{}), isEmpty);
    });
  });

  group('Selbsttest R-U1 MINOR-2: bisher übersehene Muster', () {
    const String u = 'lib/ui/today/a.dart';
    List<Violation> r(int rule, String code, [String path = u]) =>
        kRules[rule]!(<String, String>{path: code});

    test(
      'Regel 8: Text.rich/TextSpan, tooltip, announce, Semantics hint/value',
      () {
        expect(r(8, "Text.rich(TextSpan(text: 'Hallo'))"), isNotEmpty);
        expect(
          r(8, "RichText(text: TextSpan(children: [TextSpan(text: 'x')]))"),
          isNotEmpty,
        );
        expect(r(8, "IconButton(tooltip: 'Schließen')"), isNotEmpty);
        expect(r(8, "SemanticsService.announce('Gespeichert', d)"), isNotEmpty);
        expect(r(8, "Semantics(hint: 'Doppeltippen')"), isNotEmpty);
        expect(r(8, "Semantics(value: '3 von 4')"), isNotEmpty);
        expect(
          r(8, "InputDecoration(helperText: 'x', errorText: \"y\")"),
          hasLength(2),
        );
        // erlaubt
        expect(r(8, 'Text.rich(TextSpan(text: S.title))'), isEmpty);
        expect(r(8, 'IconButton(tooltip: S.close)'), isEmpty);
        expect(r(8, 'SemanticsService.announce(S.saved, d)'), isEmpty);
        expect(r(8, 'Semantics(hint: S.hint)'), isEmpty);
      },
    );

    test('Regel 2: BorderRadius.only, Radius, SizedBox.square, Size, Hex, Exponent', () {
      expect(
        r(2, 'BorderRadius.only(topLeft: Radius.circular(20))'),
        isNotEmpty,
      );
      expect(r(2, 'BorderRadius.all(Radius.circular(8))'), isNotEmpty);
      expect(r(2, 'SizedBox.square(dimension: 8)'), isNotEmpty);
      expect(r(2, 'Size(48, 48)'), isNotEmpty);
      expect(r(2, 'Size.fromHeight(56)'), isNotEmpty);
      expect(r(2, 'EdgeInsets.all(0x10)'), isNotEmpty);
      expect(r(2, 'EdgeInsets.all(1e1)'), isNotEmpty);
      expect(r(2, 'BorderRadius.only(topLeft: CuraRadius.card)'), isEmpty);
      expect(r(2, 'SizedBox.square(dimension: CuraSpace.s2)'), isEmpty);
      expect(r(2, 'Size.zero'), isEmpty);
    });

    test('Regel 5: apply(color:), ButtonStyle(foregroundColor:), Alias', () {
      expect(r(5, 'type.body.apply(color: colors.lead)'), isNotEmpty);
      expect(
        r(
          5,
          'ButtonStyle(foregroundColor: WidgetStatePropertyAll(colors.lead))',
        ),
        isNotEmpty,
      );
      expect(
        r(5, 'final c = colors.lead;\nfinal s = TextStyle(color: c);'),
        isNotEmpty,
      );
      expect(
        r(5, 'final c = colors.lead;\nfinal s = type.body.copyWith(color: c);'),
        isNotEmpty,
      );
      expect(r(5, 'type.body.apply(color: colors.leadText)'), isEmpty);
      expect(r(5, 'final c = colors.leadText;\nTextStyle(color: c)'), isEmpty);
      // accent als Fläche/Symbol bleibt erlaubt
      expect(r(5, 'Icon(CuraIcons.plus, color: colors.lead)'), isEmpty);
      expect(
        r(5, 'DecoratedBox(decoration: BoxDecoration(color: colors.lead))'),
        isEmpty,
      );
    });

    test('Regel 15: Tear-off und neue Methoden', () {
      const String p = 'lib/ui/chat/a.dart';
      expect(r(15, 'onPressed: c.markBubbleShown', p), isNotEmpty);
      expect(r(15, 'AppScope.of(context).completeDeletion()', p), isNotEmpty);
      expect(r(15, 'c.clearStartNotice();', p), isNotEmpty);
      expect(r(15, 'await c.load();', p), isNotEmpty);
      expect(r(15, 'c..setName(x)', p), isNotEmpty);
      // B2-6: Tauschen und Entfernen (Controller und Sitzung).
      expect(r(15, 'c.swapPlanItem(plan: p)', p), isNotEmpty);
      expect(r(15, 'c.removePlanItem(plan: p)', p), isNotEmpty);
      expect(r(15, 'c.undoRemovePlanItem(t)', p), isNotEmpty);
      expect(r(15, 'session.swapItem(id)', p), isNotEmpty);
      expect(r(15, 'session.removeItem(id)', p), isNotEmpty);
      expect(r(15, 'session.undoRemoveItem(t)', p), isNotEmpty);
      expect(r(15, 'session.submitSessionCheckup(draft)', p), isNotEmpty);
      expect(r(15, 'onTap: session.postponeCheckup', p), isNotEmpty);
      // B3-2: eigene Termine der Sitzung.
      expect(r(15, 'session.saveOwnAppointment(draft)', p), isNotEmpty);
      expect(r(15, 'session.deleteOwnAppointment(id)', p), isNotEmpty);
      expect(
        r(15, 'onPressed: () => s.saveOwnAppointment(d, id: x)', p),
        isNotEmpty,
      );
      // F2-5b1: geführte Session (Controller und Sitzung).
      expect(r(15, 'c.checkSessionItem(startDay: d)', p), isNotEmpty);
      expect(r(15, 'session.startSession()', p), isNotEmpty);
      expect(r(15, 'session.sessionEvent(SessionEvent.tick)', p), isNotEmpty);
      expect(r(15, 'session.finishSession()', p), isNotEmpty);
      expect(r(15, 'onPressed: session.endSession', p), isNotEmpty);
      expect(r(15, 'session.swapPackingItem(id)', p), isNotEmpty);
      expect(r(15, 'final n = c.state.onboarding.name;', p), isEmpty);
    });

    test('Regel 3: auch in Dateien mit „alten“ Namen und in lib/dev', () {
      expect(
        r(3, 'BackdropFilter(filter: f)', 'lib/ui/today/cura_blur.dart'),
        isNotEmpty,
      );
      expect(
        r(3, 'CuraBlur(child: x)', 'lib/ui/today/floating_nav.dart'),
        isNotEmpty,
      );
      expect(r(3, 'ImageFilter.blur(sigmaX: 1)', 'lib/ui/a.dart'), isNotEmpty);
      expect(
        r(3, 'ImageFiltered(imageFilter: f)', 'lib/ui/a.dart'),
        isNotEmpty,
      );
      expect(r(3, 'BackdropFilter(filter: f)', 'lib/dev/a.dart'), isNotEmpty);
    });

    test('Regel 18: Manny nur aus PNGs, kein Painter, kein Platzhalter', () {
      const String m = 'lib/ui/components/manny.dart';
      expect(
        r(18, 'class _MannyPainter extends CustomPainter {}', m),
        isNotEmpty,
      );
      expect(r(18, 'CustomPaint(painter: p)', m), isNotEmpty);
      expect(r(18, 'const MannyPlaceholder(height: 80)', u), isNotEmpty);
      expect(r(18, 'MannyGeometry.baseline', u), isNotEmpty);
      expect(
        r(18, "const t = 'Manny (Platzhalter)';", 'lib/l10n/strings_de.dart'),
        isNotEmpty,
      );
      expect(r(18, "Text('Manny: Platzhalter-Grafik');", u), isNotEmpty);
      // andere Platzhalter und gezeichnete Nicht-Manny-Dinge bleiben erlaubt
      expect(r(18, "const t = 'Platzhalter für Übungsbild';", u), isEmpty);
      expect(
        r(18, 'CustomPaint(painter: p)', 'lib/ui/components/cura_card.dart'),
        isEmpty,
      );
      expect(
        r(18, 'MannyIllustration(height: 88)', 'lib/ui/path/path_view.dart'),
        isEmpty,
      );
      // Kommentare zählen nicht
      expect(r(18, '// früher MannyPlaceholder', m), isEmpty);
    });

    test('Regel 4: Statusfarbe über Variable', () {
      expect(
        r(4, 'final c = colors.error;\nFoo(onPressed: x, color: c)'),
        isNotEmpty,
      );
      expect(r(4, 'final c = colors.text1;'), isEmpty);
    });

    test('Regel 7: transitiver Flutter-Import in lib/logic', () {
      final Map<String, String> files = <String, String>{
        'lib/logic/a.dart': "import '../theme/t.dart';",
        'lib/theme/t.dart': "import 'package:flutter/material.dart';",
      };
      final List<Violation> v = checkRule7(files);
      expect(v, hasLength(1));
      expect(
        v.single.message,
        contains('lib/logic/a.dart -> lib/theme/t.dart'),
      );
      // über zwei Stufen und per package:-Import
      expect(
        checkRule7(<String, String>{
          'lib/logic/a.dart': "import 'package:curaone/data/b.dart';",
          'lib/data/b.dart': "import 'c.dart';",
          'lib/data/c.dart': "import 'dart:ui';",
        }),
        hasLength(1),
      );
      // sauber, Zyklen enden
      expect(
        checkRule7(<String, String>{
          'lib/logic/a.dart': "import 'b.dart';",
          'lib/logic/b.dart': "import 'a.dart'; import 'dart:async';",
        }),
        isEmpty,
      );
    });
  });
  group('Selbsttest Physio-Bereich (F2-7, Regeln 24 bis 26, 8, 10, 17)', () {
    List<int> lines(List<Violation> v) =>
        v.map((Violation x) => x.line).toList();

    test(
      'Regel 24: lib/physio importiert aus lib/ui nur components/routes',
      () {
        final List<Violation> v = checkRule24(<String, String>{
          'lib/physio/a.dart':
              "import '../ui/components/notice_card.dart';\n"
              "import '../ui/routes/cura_sheet_route.dart';\n"
              "import '../ui/today/today_page.dart';\n"
              "import '../state/app_scope.dart';\n"
              "import '../l10n/strings_de.dart';\n"
              "import '../l10n/strings_physio_de.dart';\n",
        });
        expect(lines(v), <int>[3, 4, 5]);
      },
    );

    test('Regel 24: qr_flutter nur in der QR-Kachel', () {
      const String qr = "import 'package:qr_flutter/qr_flutter.dart';";
      final List<Violation> v = checkRule24(<String, String>{
        'lib/ui/components/access_tile.dart': qr,
        'lib/ui/components/anders.dart': qr,
        'lib/physio/invite/access_screen.dart': qr,
        'lib/ui/today/b.dart': "import 'package:qr/qr.dart';",
        'lib/ui/access_tile.dart': qr,
        'lib/logic/ok.dart': "// import 'package:qr_flutter/qr_flutter.dart';",
      });
      expect(v.map((Violation x) => x.path), <String>[
        'lib/ui/components/anders.dart',
        'lib/physio/invite/access_screen.dart',
        'lib/ui/today/b.dart',
        'lib/ui/access_tile.dart',
      ]);
    });

    test('Regel 24 (M4): aus routes/ nur die Routenbausteine', () {
      final List<Violation> v = checkRule24(<String, String>{
        'lib/physio/a.dart':
            "import '../ui/routes/cura_sheet_route.dart';\n"
            "import '../ui/routes/app_routes.dart';\n"
            "import '../ui/routes/cura_date_picker.dart';\n"
            "import '../ui/routes/neu_route.dart';\n",
      });
      expect(v.map((Violation x) => x.line), <int>[2, 4]);
    });

    test(
      'Regel 24: Patienten-App importiert nichts aus dem Physio-Bereich',
      () {
        final List<Violation> v = checkRule24(<String, String>{
          'lib/ui/x.dart': "import '../physio/state/physio_session.dart';",
          'lib/state/y.dart':
              "import 'package:curaone/backend/physio_backend.dart';",
          'lib/data/z.dart': "import '../l10n/strings_physio_de.dart';",
          'lib/logic/ok.dart': "import 'clock.dart';",
        });
        expect(v.map((Violation x) => x.path), <String>[
          'lib/ui/x.dart',
          'lib/state/y.dart',
          'lib/data/z.dart',
        ]);
      },
    );

    test('Regel 24: main.dart erreicht lib/physio auch nicht transitiv', () {
      final List<Violation> v = checkRule24(<String, String>{
        'lib/main.dart': "import 'app.dart';",
        'lib/app.dart': "import 'backend/b.dart';",
        'lib/backend/b.dart': "import '../physio/state/physio_session.dart';",
        'lib/physio/state/physio_session.dart': '',
      });
      expect(v, hasLength(1));
      expect(
        v.single.message,
        contains('lib/main.dart -> lib/app.dart -> lib/backend/b.dart'),
      );
      expect(
        checkRule24(<String, String>{
          'lib/main.dart': "import 'app.dart';",
          'lib/app.dart': "import 'dart:async';",
        }),
        isEmpty,
      );
    });

    test(
      'Regel 24: Physio-Bereich erreicht lib/dev nicht (auch transitiv)',
      () {
        final List<Violation> v = checkRule24(<String, String>{
          'lib/main_physio.dart': "import 'physio/x.dart';",
          'lib/physio/x.dart': "import '../backend/c.dart';",
          'lib/backend/c.dart': "import '../dev/physio_fake_backend.dart';",
          'lib/dev/physio_fake_backend.dart': '',
        });
        expect(v.map((Violation x) => x.path).toSet(), <String>{
          'lib/main_physio.dart',
          'lib/physio/x.dart',
        });
        // umgekehrt darf der Fake die Physio-Schicht kennen
        expect(
          checkRule24(<String, String>{
            'lib/dev/physio_fake_backend.dart':
                "import '../backend/physio_backend.dart';",
            'lib/backend/physio_backend.dart': '',
          }),
          isEmpty,
        );
      },
    );

    test(
      'Regel 24: Physio-Bereich erreicht Patienten-Zustand nicht (transitiv)',
      () {
        final List<Violation> v = checkRule24(<String, String>{
          'lib/physio/x.dart': "import '../ui/components/a.dart';",
          'lib/ui/components/a.dart': "import 'm.dart';",
          'lib/ui/components/m.dart': "import '../../state/app_scope.dart';",
          'lib/state/app_scope.dart': '',
        });
        expect(v, hasLength(1));
        expect(
          v.single.message,
          contains('lib/physio/x.dart -> lib/ui/components/a.dart'),
        );
        expect(
          checkRule24(<String, String>{
            'lib/main_physio.dart': "import 'backend/y.dart';",
            'lib/backend/y.dart': "import '../ui/chat/c.dart';",
            'lib/ui/chat/c.dart': '',
          }).single.path,
          'lib/main_physio.dart',
        );
        expect(
          checkRule24(<String, String>{
            'lib/physio/x.dart': "import '../ui/components/a.dart';",
            'lib/ui/components/a.dart': "import '../../theme/t.dart';",
            'lib/theme/t.dart': '',
          }),
          isEmpty,
        );
      },
    );

    test('Regel 25: Chat-Begriffe nur als freigegebene Texte', () {
      const String strings =
          "abstract final class SP {\n"
          "  static const String navChats = 'Chats';\n"
          "  static const String chatsTitle = 'Chats kommen später';\n"
          "  static const String chatBody = 'Kein Chat hier';\n"
          "}\n";
      final List<Violation> v = checkRule25(<String, String>{
        'lib/l10n/strings_physio_de.dart': strings,
        'lib/physio/shell/nav.dart':
            "final a = SP.navChats;\n"
            "final b = SP.chatsTitle;\n"
            "final c = CuraIcons.chat;\n"
            "// Chat im Kommentar ist erlaubt\n"
            "final d = ChatMessage();\n"
            "import '../../ui/chat/chat_model.dart';\n"
            "final e = OutboxKind.question;\n"
            "final f = RecordRepository();\n"
            "final g = MannyAvatar();\n"
            "enum Dest { patients, chats }\n",
        'lib/ui/chat/elsewhere.dart': 'final chat = 1;',
      });
      expect(
        v
            .where((Violation x) => x.path == 'lib/l10n/strings_physio_de.dart')
            .map((Violation x) => x.line),
        <int>[4, 4],
      );
      expect(
        lines(
          v
              .where((Violation x) => x.path == 'lib/physio/shell/nav.dart')
              .toList(),
        ).toSet(),
        <int>{5, 6, 7, 8, 9, 10},
      );
      expect(v.where((Violation x) => x.path.startsWith('lib/ui')), isEmpty);
    });

    test('Regel 26: keine Logs, keine Patienten-Schlüssel und -Speicher', () {
      final List<Violation> v = checkRule26(<String, String>{
        'lib/physio/a.dart':
            "void f(String pw) {\n"
            "  print(pw);\n"
            "  debugPrint('x');\n"
            "  log('y');\n"
            "  final k = 'curaone.theme';\n"
            "  SharedPreferences.getInstance();\n"
            "}\n"
            "import '../data/display_store.dart';\n"
            "import '../data/key_value_store.dart';\n"
            "final ok = _log; // print(\n",
        'lib/ui/b.dart': "print('erlaubt außerhalb');",
      });
      expect(lines(v), <int>[2, 3, 4, 6, 5, 8]);
    });

    test('Regel 27: .order( nur mit ausdrücklichem ascending:', () {
      final List<Violation> v = checkRule27(<String, String>{
        'lib/backend/a.dart':
            "final a = c.from('t').select().order('name');\n"
            "final b = c.from('t').select().order('name', ascending: true);\n"
            "final d = c.from('t').select()\n"
            "    .order(\n"
            "      'x',\n"
            "    );\n"
            "// .order('y') im Kommentar\n"
            "final e = q.order('z', ascending: false);\n",
      });
      expect(lines(v), <int>[1, 4]);
    });

    test('Regel 8: strings_physio_de.dart darf Literale enthalten', () {
      expect(
        checkRule8(<String, String>{
          'lib/l10n/strings_physio_de.dart': "final w = Text('Zwei Wörter');",
        }),
        isEmpty,
      );
      expect(
        checkRule8(<String, String>{
          'lib/physio/a.dart': "final w = Text('Zwei Wörter');",
        }),
        hasLength(1),
      );
    });

    test('Regel 10: Ton auch in strings_physio_de.dart, „Patient“ erlaubt', () {
      final List<Violation> v = checkRule10(<String, String>{
        'lib/l10n/strings_physio_de.dart':
            "const a = 'Neuer Patient';\n"
            "const b = 'Geben Sie Ihr Passwort ein';\n"
            "const c = 'Anamnese';\n"
            "const d = 'Diagnose';\n",
      });
      expect(lines(v), <int>[2, 2, 3, 4]);
      // in strings_de.dart bleibt „Patient“ verboten
      expect(
        checkRule10(<String, String>{
          'lib/l10n/strings_de.dart': "const a = 'Neuer Patient';",
        }),
        hasLength(1),
      );
    });

    test('Regel 17: DateTime.now auch in lib/physio verboten', () {
      expect(
        checkRule17(<String, String>{
          'lib/physio/state/a.dart': 'final t = DateTime.now();',
          'lib/main_physio.dart': 'final t = DateTime.now;',
        }).map((Violation x) => x.path),
        <String>['lib/physio/state/a.dart'],
      );
    });
  });
}
