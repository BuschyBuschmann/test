// Darstellungs-Einstellungen (Plan 3.4 und 1.4, Brief v3 5.2): Standardwerte,
// JSON, tolerantes Lesen, Übergang `reduceTransparency` (wird ignoriert).
import 'dart:convert';

import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/logic/world_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Standard: Himmel Automatisch, Thema System, Tafel, Eisberg, Ton an',
    () {
      const DisplaySettings s = DisplaySettings();
      expect(s.world, WorldChoice.automatic);
      expect(s.theme, ThemeChoice.system);
      expect(s.todayView, TodayView.board);
      expect(s.pathView, PathView.iceberg);
      expect(s.sound, isTrue);
      expect(s.vibration, isTrue);
    },
  );

  test(
    'Roundtrip aller Felder; reduceTransparency wird nicht mehr geschrieben',
    () {
      const DisplaySettings s = DisplaySettings(
        world: WorldChoice.night,
        theme: ThemeChoice.light,
        todayView: TodayView.cards,
        pathView: PathView.schedule,
        sound: false,
        vibration: false,
      );
      expect(DisplaySettings.fromJsonString(s.toJsonString()), s);
      expect(s.toJson().keys.toSet(), <String>{
        'world',
        'theme',
        'todayView',
        'pathView',
        'sound',
        'vibration',
      });
      expect(s.toJsonString(), isNot(contains('reduceTransparency')));
    },
  );

  test('alle Himmel-, Thema- und Ansichtswerte überleben das Speichern', () {
    for (final WorldChoice w in WorldChoice.values) {
      for (final ThemeChoice t in ThemeChoice.values) {
        for (final TodayView v in TodayView.values) {
          for (final PathView p in PathView.values) {
            final DisplaySettings s = DisplaySettings(
              world: w,
              theme: t,
              todayView: v,
              pathView: p,
            );
            expect(DisplaySettings.fromJsonString(s.toJsonString()), s);
          }
        }
      }
    }
  });

  test('JSON-Namen der Ansichten (Brief 5.2)', () {
    expect(TodayView.board.name, 'board');
    expect(TodayView.cards.name, 'cards');
    expect(PathView.iceberg.name, 'iceberg');
    expect(PathView.schedule.name, 'schedule');
    final Map<String, Object?> json = const DisplaySettings(
      todayView: TodayView.cards,
      pathView: PathView.schedule,
    ).toJson();
    expect(json['todayView'], 'cards');
    expect(json['pathView'], 'schedule');
    // `world` bleibt der Schlüssel für den Himmel, gleiche Werte.
    expect(
      const DisplaySettings(world: WorldChoice.evening).toJson()['world'],
      'evening',
    );
  });

  test('tolerant: Unbrauchbares ergibt den Standard, nie eine Ausnahme', () {
    const DisplaySettings d = DisplaySettings();
    expect(DisplaySettings.fromJsonString(null), d);
    expect(DisplaySettings.fromJsonString(''), d);
    expect(DisplaySettings.fromJsonString('{kaputt'), d);
    expect(DisplaySettings.fromJsonString('[1,2]'), d);
    expect(DisplaySettings.fromJsonString('42'), d);
    expect(DisplaySettings.fromJsonString('{}'), d);
    expect(
      DisplaySettings.fromJsonString(
        jsonEncode(<String, Object?>{
          'world': 'mondschein',
          'theme': 7,
          'todayView': 'x',
          'pathView': 3,
          'sound': null,
          'vibration': 1,
        }),
      ),
      d,
    );
  });

  test(
    'ein unbekannter Ansichtswert ergibt je Feld den Standard (UI-V3-15)',
    () {
      final DisplaySettings s = DisplaySettings.fromJsonString(
        jsonEncode(<String, Object?>{'todayView': 'x', 'pathView': 'y'}),
      );
      expect(s.todayView, TodayView.board);
      expect(s.pathView, PathView.iceberg);
    },
  );

  test('einzelne gültige Felder bleiben trotz kaputter Nachbarn', () {
    final DisplaySettings s = DisplaySettings.fromJsonString(
      jsonEncode(<String, Object?>{
        'world': 'evening',
        'theme': 'unbekannt',
        'todayView': 'cards',
        'pathView': 'unbekannt',
        'sound': false,
      }),
    );
    expect(s.world, WorldChoice.evening);
    expect(s.theme, ThemeChoice.system);
    expect(s.todayView, TodayView.cards);
    expect(s.pathView, PathView.iceberg);
    expect(s.sound, isFalse);
    expect(s.vibration, isTrue);
  });

  group('Altdokument vor v3 (Plan 1.4, Übergang reduceTransparency)', () {
    const String legacy =
        '{"world":"night","theme":"dark","reduceTransparency":true,'
        '"sound":false,"vibration":true}';

    test('Himmel Nacht, Thema dunkel, Ton aus, Ansichten Standard', () {
      final DisplaySettings s = DisplaySettings.fromJsonString(legacy);
      expect(s.world, WorldChoice.night);
      expect(s.theme, ThemeChoice.dark);
      expect(s.sound, isFalse);
      expect(s.vibration, isTrue);
      expect(s.todayView, TodayView.board);
      expect(s.pathView, PathView.iceberg);
    });

    test(
      'der alte Schlüssel wird ignoriert und verschwindet beim Speichern',
      () {
        final DisplaySettings s = DisplaySettings.fromJsonString(legacy);
        final Map<String, Object?> saved =
            jsonDecode(s.toJsonString()) as Map<String, Object?>;
        expect(saved.containsKey('reduceTransparency'), isFalse);
        expect(DisplaySettings.fromJsonString(s.toJsonString()), s);
      },
    );

    test('mit und ohne reduceTransparency ist das Ergebnis dasselbe', () {
      final DisplaySettings with_ = DisplaySettings.fromJsonString(legacy);
      final DisplaySettings without = DisplaySettings.fromJsonString(
        '{"world":"night","theme":"dark","sound":false,"vibration":true}',
      );
      expect(with_, without);
      // Auch ein unsinniger Wert ist kein Fehler.
      expect(
        DisplaySettings.fromJsonString(
          '{"reduceTransparency":"ja","theme":"light"}',
        ).theme,
        ThemeChoice.light,
      );
    });
  });

  test('copyWith, Gleichheit', () {
    const DisplaySettings a = DisplaySettings();
    final DisplaySettings b = a.copyWith(world: WorldChoice.midday);
    expect(b.world, WorldChoice.midday);
    expect(b.theme, a.theme);
    expect(b, isNot(a));
    expect(b.copyWith(world: WorldChoice.automatic), a);
    expect(a.copyWith(todayView: TodayView.cards).todayView, TodayView.cards);
    expect(a.copyWith(pathView: PathView.schedule).pathView, PathView.schedule);
    expect(a.copyWith(todayView: TodayView.cards), isNot(a));
    expect(a.copyWith(pathView: PathView.schedule), isNot(a));
    expect(a.hashCode, const DisplaySettings().hashCode);
  });
}
