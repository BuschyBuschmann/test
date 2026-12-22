// Unicode-Leerraum (Auflage aus Plan F2-6: NBSP und \v gelten serverseitig als
// nicht leer, die App trimmt selbst).
import 'package:curaone/logic/text_trim.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('trimmt NBSP und \\v an beiden Enden', () {
    expect(trimUnicode('\u00A0Anna\u00A0'), 'Anna');
    expect(trimUnicode('\vAnna\v'), 'Anna');
    expect(
      trimUnicode(' \t\n\v\f\r\u00A0\u2003Anna Berg\u3000\uFEFF'),
      'Anna Berg',
    );
  });

  test('innerer Leerraum bleibt', () {
    expect(trimUnicode('Anna\u00A0Berg'), 'Anna\u00A0Berg');
  });

  test('Text nur aus Unicode-Leerraum ist leer', () {
    expect(trimmedOrNull('\u00A0\u00A0'), isNull);
    expect(trimmedOrNull('\v'), isNull);
    expect(trimmedOrNull('\u200B\u2060'), isNull);
    expect(trimmedOrNull(''), isNull);
    expect(trimmedOrNull(null), isNull);
    expect(isBlankText('\u00A0\v '), isTrue);
    expect(isBlankText('x'), isFalse);
  });

  test('trimmedOrNull liefert den getrimmten Text', () {
    expect(trimmedOrNull('\u00A0Knie\v'), 'Knie');
  });
}
