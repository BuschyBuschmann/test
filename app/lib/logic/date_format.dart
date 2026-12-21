// Deutsche Datumsformate (Plan 6.4), ohne `intl`.
import '../l10n/strings_de.dart';
import 'clock.dart';

/// „Mittwoch, 7. Oktober“
String formatDateLong(LocalDay d) =>
    '${S.weekdays[d.weekday - 1]}, ${d.day}. ${S.months[d.month - 1]}';

/// „3. September 2026“
String formatDateFull(LocalDay d) =>
    '${d.day}. ${S.months[d.month - 1]} ${d.year}';

/// „3. Sept. 2026“ (Monatskurzform mit Jahr): Tag, Monat und Jahr durch
/// geschützte Leerzeichen verbunden, damit das Datum nie auseinanderbricht.
String formatDateShortYear(LocalDay d) =>
    '${d.day}.\u00A0${S.monthsShort[d.month - 1]}\u00A0${d.year}';

/// „9. Okt.“ (Kurzform der Fragenliste, Ergänzung 5, Datumsform): Tag und
/// Monat durch ein geschütztes Leerzeichen verbunden; liegt der Tag nicht im
/// Jahr [currentYear], folgt die Jahreszahl („9. Okt. 2025“).
String formatDateShort(LocalDay d, {required int currentYear}) {
  final String base = '${d.day}.\u00A0${S.monthsShort[d.month - 1]}';
  return d.year == currentYear ? base : '$base\u00A0${d.year}';
}

/// „9. Oktober“ (Vorlesetext der Fragenliste), mit Jahr wie [formatDateShort].
String formatDateSpoken(LocalDay d, {required int currentYear}) {
  final String base = '${d.day}. ${S.months[d.month - 1]}';
  return d.year == currentYear ? base : '$base ${d.year}';
}

/// Zeitangabe für „Nicht aktuell. Stand: …“ (Ergänzung 2, A8): „heute, 09:12“,
/// „gestern, 09:12“, sonst „Mo, 12. Okt., 09:12“. [at] wird in Ortszeit
/// gelesen, [now] ist die Ortszeit der Uhr.
String formatStamp(DateTime at, DateTime now) {
  final DateTime t = at.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  final String time = '${two(t.hour)}:${two(t.minute)}';
  final int days = LocalDay.from(t).daysUntil(LocalDay.from(now));
  if (days == 0) return S.stampToday(time);
  if (days == 1) return S.stampYesterday(time);
  return S.stampOther(
    S.weekdaysShort[t.weekday - 1],
    t.day,
    S.monthsShort[t.month - 1],
    time,
  );
}
