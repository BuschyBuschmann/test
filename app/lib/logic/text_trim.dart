// Unicode-Leerraum selbst trimmen (F2-7b1, Auflage aus Plan F2-6: der Server
// prüft `btrim(...) <> ''` und trimmt nur das Leerzeichen; Text aus NBSP oder
// `\v` gälte dort als nicht leer). Die App entscheidet deshalb vor dem Senden,
// was „leer“ ist. Reine Dart-Logik.

/// Zeichen, die als Leerraum gelten: Leerzeichen, Steuerzeichen 9 bis 13
/// (Tab, LF, `\v`, FF, CR), NEL, NBSP, die Unicode-Leerzeichen, Zeilen- und
/// Absatztrenner sowie die unsichtbaren Zeichen ZWSP, ZWNJ, ZWJ, Word Joiner
/// und BOM.
const Set<int> kBlankCodeUnits = <int>{
  0x0009, 0x000A, 0x000B, 0x000C, 0x000D, 0x0020, 0x0085, 0x00A0, //
  0x1680, 0x180E, 0x2000, 0x2001, 0x2002, 0x2003, 0x2004, 0x2005, //
  0x2006, 0x2007, 0x2008, 0x2009, 0x200A, 0x200B, 0x200C, 0x200D, //
  0x2028, 0x2029, 0x202F, 0x205F, 0x2060, 0x3000, 0xFEFF,
};

/// Entfernt Leerraum ([kBlankCodeUnits]) am Anfang und Ende.
String trimUnicode(String text) {
  int start = 0;
  int end = text.length;
  while (start < end && kBlankCodeUnits.contains(text.codeUnitAt(start))) {
    start++;
  }
  while (end > start && kBlankCodeUnits.contains(text.codeUnitAt(end - 1))) {
    end--;
  }
  return text.substring(start, end);
}

/// Getrimmter Text oder `null`, wenn nichts übrig bleibt.
String? trimmedOrNull(String? text) {
  if (text == null) return null;
  final String t = trimUnicode(text);
  return t.isEmpty ? null : t;
}

/// `true`, wenn der Text nur aus Leerraum besteht (oder leer ist).
bool isBlankText(String? text) => trimmedOrNull(text) == null;
