// Warnzeichen auf der Patientenliste des Physios (Plan F2-7, 6.9, N-16).
// Der Server liefert Anzahl und Gründe (`v_patient_list`); hier steht, wie die
// Gründe in Schlüssel für die Anzeige übersetzt werden, und die Gegenprobe zur
// Zählung (ein Eingang mit Stimmungs-Warnzeichen ist **eine** Meldung). Keine
// Texte, keine Messwerte, keine Check-up-Daten. Reine Dart-Logik.

/// Anzeige-Schlüssel der Gründe (`warning_signs.reason_code`). Der Text liegt
/// später in `strings_physio_de.dart`.
enum WarningReason {
  painHigh('pain_high'),
  painRise('pain_rise'),
  swellingSevere('swelling_severe'),
  moodLowStreak('mood_low_streak');

  const WarningReason(this.code);

  /// Wert der Datenbankspalte.
  final String code;

  static WarningReason? fromCode(String? code) {
    for (final WarningReason r in WarningReason.values) {
      if (r.code == code) return r;
    }
    return null;
  }
}

/// Zusammenfassung der ungesehenen Meldungen einer Patientenzeile.
class WarningSummary {
  const WarningSummary({
    required this.count,
    required this.reasons,
    this.hasUnknownReason = false,
  });

  static const WarningSummary none = WarningSummary(
    count: 0,
    reasons: <WarningReason>[],
  );

  /// Anzahl Meldungen (ein Eingang mit Stimmungs-Warnzeichen zählt einmal).
  final int count;

  /// Bekannte Gründe, in fester Reihenfolge der Enum, ohne Doppelte.
  final List<WarningReason> reasons;

  /// Der Server nannte einen Grund, den diese App-Version nicht kennt: die
  /// Meldung zeigt sich trotzdem (nie verschweigen), ohne Grundtext.
  final bool hasUnknownReason;

  bool get hasWarning => count > 0;
}

/// Baut die Zusammenfassung aus Anzahl und Grund-Codes der Sicht. Eine
/// negative Anzahl gilt als 0; Gründe ohne Anzahl (> 0) zeigen keine Meldung.
WarningSummary summarizeWarnings(int count, Iterable<String> reasonCodes) {
  final int c = count < 0 ? 0 : count;
  if (c == 0) return WarningSummary.none;
  final Set<WarningReason> known = <WarningReason>{};
  bool unknown = false;
  for (final String code in reasonCodes) {
    final WarningReason? r = WarningReason.fromCode(code);
    if (r == null) {
      unknown = true;
    } else {
      known.add(r);
    }
  }
  return WarningSummary(
    count: c,
    reasons: <WarningReason>[
      for (final WarningReason r in WarningReason.values)
        if (known.contains(r)) r,
    ],
    hasUnknownReason: unknown,
  );
}

/// Ein ungesehenes Warnzeichen (nur die Felder, die für die Zählung nötig sind).
class WarningSignRef {
  const WarningSignRef({
    required this.id,
    required this.reasonCode,
    this.triggerCheckupId,
    this.seen = false,
  });

  final String id;
  final String reasonCode;
  final String? triggerCheckupId;
  final bool seen;
}

/// Zählung wie die Sicht (6.9, N-16): nur ungesehene Zeichen; Stimmungs-
/// Warnzeichen desselben auslösenden Check-ups zählen einmal, alle anderen je
/// Zeichen. Ein Stimmungszeichen ohne Check-up-ID zählt als eigene Meldung.
int countWarningNotices(Iterable<WarningSignRef> signs) {
  final Set<String> keys = <String>{};
  for (final WarningSignRef s in signs) {
    if (s.seen) continue;
    final bool mood = s.reasonCode == WarningReason.moodLowStreak.code;
    final String? trigger = s.triggerCheckupId;
    keys.add(mood && trigger != null ? 'mood:$trigger' : 'id:${s.id}');
  }
  return keys.length;
}
