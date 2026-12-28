// Die endgültigen Konto-weg-Codes (F2-10h MINOR 2), wörtlich und unabhängig
// von den Konstanten: Wer einen Code ergänzt oder entfernt, ändert bewusst auch
// diesen Test (Löschzusage und Sitzungsverlust hängen daran).
import 'package:curaone/backend/auth_refresh_guard.dart';
import 'package:curaone/backend/supabase_errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Patient: genau diese vier Codes beenden die Sitzung', () {
    expect(kAccountGoneAuthCodes, <String>{
      'refresh_token_not_found',
      'session_not_found',
      'session_expired',
      'user_not_found',
    });
  });

  test('Physio: dieselben vier plus refresh_token_already_used und '
      'user_banned', () {
    expect(kPhysioSessionEndCodes, <String>{
      'refresh_token_not_found',
      'session_not_found',
      'session_expired',
      'user_not_found',
      'refresh_token_already_used',
      'user_banned',
    });
  });

  test('Patient: verbrauchtes Token und Sperre sind nicht endgültig', () {
    expect(
      kAccountGoneAuthCodes.contains('refresh_token_already_used'),
      isFalse,
    );
    expect(kAccountGoneAuthCodes.contains('user_banned'), isFalse);
  });
}
