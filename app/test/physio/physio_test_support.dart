// Hilfen der Physio-Tests: fester Tag, Fake mit Standardbestand, angemeldete
// Sitzung. Nur Daten aus `PhysioFakeBackend.standard` (alle Namen erfunden).
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/physio/state/physio_session.dart';

/// Montag, 21. Dezember 2026, 10:00 UTC (Server und Gerät gleich).
final DateTime kNow = DateTime.utc(2026, 12, 21, 10);

DateTime fixedClock() => kNow;

PhysioFakeBackend standardFake() =>
    PhysioFakeBackend.standard(serverNow: fixedClock);

/// Lässt Mikrotasks und `Future.delayed(Duration.zero)` des Fakes laufen.
Future<void> settle([int rounds = 20]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Sitzung, angemeldet als [email] (Standard: Anna, Praxis 1).
Future<PhysioSession> signedInSession(
  PhysioFakeBackend fake, {
  String email = PhysioFakeBackend.annaEmail,
  String? inviteLinkBase,
}) async {
  final PhysioSession s = PhysioSession(
    backend: fake,
    clock: fixedClock,
    inviteLinkBase: inviteLinkBase,
  );
  await s.restore();
  await s.signIn(email, PhysioFakeBackend.demoPassword);
  await settle();
  return s;
}
