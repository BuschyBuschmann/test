// Physio-Szenarien: Anmeldung (alle Zustände), Shell, Konto und Platzhalter
// (F2-7e, Brief E-V3-10, 3 bis 5). Nur Prüfumgebung.
import '../l10n/strings_physio_de.dart';
import '../logic/backend_failure.dart';
import 'physio_fake_backend.dart';
import 'physio_preview.dart';

const String _anna = PhysioFakeBackend.annaEmail;
const String _pw = PhysioFakeBackend.demoPassword;

/// Tippt E-Mail und Passwort ein.
List<PhysioStep> _typeCredentials(String email, String password) =>
    <PhysioStep>[PhysioStep.type(0, email), PhysioStep.type(1, password)];

final List<PhysioScenario> kPhysioLoginScenarios = <PhysioScenario>[
  PhysioScenario('ph-login-empty', start: PhysioStart.signedOut),
  PhysioScenario(
    'ph-login-filled',
    start: PhysioStart.signedOut,
    steps: <PhysioStep>[
      ..._typeCredentials(_anna, _pw),
      const PhysioStep.blur(),
    ],
  ),
  PhysioScenario(
    'ph-login-password-shown',
    start: PhysioStart.signedOut,
    steps: <PhysioStep>[
      ..._typeCredentials(_anna, _pw),
      const PhysioStep.tap(SP.showPassword),
      const PhysioStep.blur(),
    ],
  ),
  PhysioScenario(
    'ph-login-issues',
    start: PhysioStart.signedOut,
    steps: <PhysioStep>[
      const PhysioStep.type(0, 'anna'),
      const PhysioStep.tap(SP.signInTitle, nth: 1),
    ],
  ),
  PhysioScenario(
    'ph-login-invalid',
    start: PhysioStart.signedOut,
    steps: <PhysioStep>[
      ..._typeCredentials(_anna, 'falsch'),
      const PhysioStep.tap(SP.signInTitle, nth: 1),
    ],
  ),
  PhysioScenario(
    'ph-login-busy',
    start: PhysioStart.signedOut,
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('signIn'),
    steps: <PhysioStep>[
      ..._typeCredentials(_anna, _pw),
      const PhysioStep.tap(SP.signInTitle, nth: 1),
    ],
  ),
  PhysioScenario(
    'ph-login-offline',
    start: PhysioStart.signedOut,
    prepare: (PhysioFakeBackend f) =>
        f.failNext('signIn', PhysioFakeBackend.offline),
    steps: <PhysioStep>[
      ..._typeCredentials(_anna, _pw),
      const PhysioStep.tap(SP.signInTitle, nth: 1),
    ],
  ),
  PhysioScenario(
    'ph-login-rate-limited',
    start: PhysioStart.signedOut,
    prepare: (PhysioFakeBackend f) =>
        f.failNext('signIn', PhysioFakeBackend.rateLimited),
    steps: <PhysioStep>[
      ..._typeCredentials(_anna, _pw),
      const PhysioStep.tap(SP.signInTitle, nth: 1),
    ],
  ),
  PhysioScenario(
    'ph-login-not-physio',
    start: PhysioStart.signedOut,
    steps: <PhysioStep>[
      ..._typeCredentials(PhysioFakeBackend.noPhysioEmail, _pw),
      const PhysioStep.tap(SP.signInTitle, nth: 1),
    ],
  ),
  PhysioScenario(
    'ph-login-failed',
    start: PhysioStart.signedOut,
    prepare: (PhysioFakeBackend f) => f.failNext(
      'signIn',
      const BackendFailure(FailureKind.server, httpStatus: 500),
    ),
    steps: <PhysioStep>[
      ..._typeCredentials(_anna, _pw),
      const PhysioStep.tap(SP.signInTitle, nth: 1),
    ],
  ),
  PhysioScenario(
    'ph-login-expired',
    steps: <PhysioStep>[
      const PhysioStep.waitFor(kPhysioListMarker),
      PhysioStep.run((PhysioWorld w) async {
        w.fake.expireSession();
        try {
          await w.session.run((b) => b.loadPatientList());
        } on Object {
          // erwartet: Sitzung abgelaufen
        }
      }),
      // Ohne Cursor und Auswahlgriff: Das Bild bleibt stabil.
      const PhysioStep.pause(20),
      const PhysioStep.blur(),
    ],
  ),
  PhysioScenario('ph-login-not-configured', start: PhysioStart.notConfigured),
  PhysioScenario(
    'ph-login-restoring',
    start: PhysioStart.signedOut,
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('restoreSession'),
  ),
  PhysioScenario(
    'ph-account',
    steps: <PhysioStep>[const PhysioStep.tap(SP.navAccount)],
  ),
  PhysioScenario(
    'ph-account-other-physio',
    userId: 'ph-ben',
    steps: <PhysioStep>[const PhysioStep.tap(SP.navAccount)],
  ),
  PhysioScenario(
    'ph-exercises',
    steps: <PhysioStep>[const PhysioStep.tap(SP.navExercises)],
  ),
  PhysioScenario(
    'ph-chats',
    steps: <PhysioStep>[const PhysioStep.tap(SP.navChats)],
  ),
];

/// Text, der erst steht, wenn die Liste der Shell geladen ist.
const String kPhysioListMarker = SP.newPatient;
