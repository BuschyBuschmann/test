import 'package:curaone/logic/physio_warnings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('summarizeWarnings', () {
    test('ohne Meldung keine Warnung', () {
      expect(summarizeWarnings(0, <String>['pain_high']).hasWarning, isFalse);
      expect(summarizeWarnings(-3, <String>[]).count, 0);
    });

    test('Gründe in fester Reihenfolge, ohne Doppelte', () {
      final WarningSummary s = summarizeWarnings(3, <String>[
        'mood_low_streak',
        'pain_high',
        'pain_high',
        'swelling_severe',
        'pain_rise',
      ]);
      expect(s.count, 3);
      expect(s.reasons, <WarningReason>[
        WarningReason.painHigh,
        WarningReason.painRise,
        WarningReason.swellingSevere,
        WarningReason.moodLowStreak,
      ]);
      expect(s.hasUnknownReason, isFalse);
    });

    test('unbekannter Grund wird nicht verschwiegen', () {
      final WarningSummary s = summarizeWarnings(1, <String>['neu_2027']);
      expect(s.hasWarning, isTrue);
      expect(s.reasons, isEmpty);
      expect(s.hasUnknownReason, isTrue);
    });

    test('Schlüssel entsprechen den Datenbankwerten', () {
      expect(WarningReason.fromCode('pain_high'), WarningReason.painHigh);
      expect(WarningReason.fromCode('x'), isNull);
      expect(WarningReason.fromCode(null), isNull);
    });
  });

  group('countWarningNotices (Gegenprobe zur Sicht, 6.9/N-16)', () {
    test('drei Stimmungs-Warnzeichen eines Eingangs sind eine Meldung', () {
      expect(
        countWarningNotices(<WarningSignRef>[
          for (int i = 0; i < 3; i++)
            WarningSignRef(
              id: 'w$i',
              reasonCode: 'mood_low_streak',
              triggerCheckupId: 'c1',
            ),
        ]),
        1,
      );
    });

    test('andere Gründe zählen je Zeichen, gesehene nicht', () {
      expect(
        countWarningNotices(<WarningSignRef>[
          const WarningSignRef(id: 'a', reasonCode: 'pain_high'),
          const WarningSignRef(id: 'b', reasonCode: 'pain_high'),
          const WarningSignRef(
            id: 'c',
            reasonCode: 'swelling_severe',
            seen: true,
          ),
          const WarningSignRef(
            id: 'd',
            reasonCode: 'mood_low_streak',
            triggerCheckupId: 'c1',
          ),
          const WarningSignRef(
            id: 'e',
            reasonCode: 'mood_low_streak',
            triggerCheckupId: 'c2',
          ),
        ]),
        4,
      );
    });

    test('Stimmungszeichen ohne Check-up-ID zählt für sich', () {
      expect(
        countWarningNotices(<WarningSignRef>[
          const WarningSignRef(id: 'a', reasonCode: 'mood_low_streak'),
          const WarningSignRef(id: 'b', reasonCode: 'mood_low_streak'),
        ]),
        2,
      );
    });
  });
}
