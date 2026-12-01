// Szenarien von Onboarding, Shell, Chats, Profil und Deine Daten (V3-2: aus
// `scenarios.dart` herausgelöst; V3-3 und V3-4 schreiben diese Datei).

import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/day_program.dart';
import '../logic/manny_look.dart';
import '../logic/manny_state.dart';
import '../logic/streak.dart';
import '../logic/injury_type.dart';
import '../ui/messages/example_contacts.dart';
import 'preview_script.dart'
    show kPreviewScrollDialogEnd, kPreviewScrollSheetEnd;
import 'preview_texts.dart';
import 'scenario_core.dart';
import 'scenario_support.dart';

AppSeed _obEmpty(ScenarioEnv env) => const AppSeed();

/// Look-Schritt (Schritt 1 von 5) mit der Vorbelegung „Mit Brille“.
AppSeed _obLook(ScenarioEnv env) =>
    AppSeed(state: onboardingState(env, step: 0));

/// Look-Schritt mit gewähltem „Ohne Brille“.
AppSeed _obLookWithout(ScenarioEnv env) =>
    AppSeed(state: onboardingState(env, step: 0, look: MannyLook.ohne));

/// Name-Schritt in der Variante „Ohne Brille“ (V2-67).
AppSeed _obNameWithout(ScenarioEnv env) => AppSeed(
  state: onboardingState(
    env,
    name: PreviewTexts.nameValue,
    look: MannyLook.ohne,
  ),
);
AppSeed _obName(ScenarioEnv env) =>
    AppSeed(state: onboardingState(env, name: PreviewTexts.nameValue));
AppSeed _obNameKeyboard(ScenarioEnv env) => AppSeed(
  state: onboardingState(env, name: PreviewTexts.nameValue),
  focusField: true,
);
AppSeed _obConsent(ScenarioEnv env) =>
    AppSeed(state: onboardingState(env, step: 2, name: PreviewTexts.nameValue));
AppSeed _obInjuryNone(ScenarioEnv env) => AppSeed(
  state: onboardingState(
    env,
    step: 3,
    name: PreviewTexts.nameValue,
    consent: true,
  ),
);
AppSeed _obInjuryAcl(ScenarioEnv env) => AppSeed(
  state: onboardingState(
    env,
    step: 3,
    name: PreviewTexts.nameValue,
    type: InjuryType.acl,
    consent: true,
  ),
);

/// Muskelfaserriss gewählt: der Hinweis „noch keinen eigenen Pfad“ (SK-1).
AppSeed _obInjuryMuscle(ScenarioEnv env) => AppSeed(
  state: onboardingState(
    env,
    step: 3,
    name: PreviewTexts.nameValue,
    type: InjuryType.muscle,
    consent: true,
  ),
);
AppState _otherInjury(ScenarioEnv env) => onboardingState(
  env,
  step: 3,
  name: PreviewTexts.nameValue,
  type: InjuryType.other,
  other: PreviewTexts.injuryOtherValue,
  consent: true,
);
AppSeed _obInjuryOther(ScenarioEnv env) => AppSeed(state: _otherInjury(env));
AppSeed _obInjuryOtherKeyboard(ScenarioEnv env) =>
    AppSeed(state: _otherInjury(env), focusField: true);
AppSeed _obDateEmpty(ScenarioEnv env) => AppSeed(
  state: onboardingState(
    env,
    step: 4,
    name: PreviewTexts.nameValue,
    type: InjuryType.acl,
    consent: true,
  ),
);
AppSeed _obDate(ScenarioEnv env) => AppSeed(
  state: onboardingState(
    env,
    step: 4,
    name: PreviewTexts.nameValue,
    type: InjuryType.acl,
    date: exampleInjuryDay,
    consent: true,
  ),
);

/// Echter Löschweg: gespeicherter Zustand, dann `deleteAll()`.
AppSeed _obDeleted(ScenarioEnv env) =>
    AppSeed(state: completedState(env), deleteFirst: true);

/// Echter Neustart-Weg: der Speicher liefert unlesbaren Inhalt.
AppSeed _obCorrupt(ScenarioEnv env) => const AppSeed(unreadable: true);

/// Datenschutz-Platzhalterseite: Tipp auf den Link in Schritt 2.
AppSeed _obPrivacy(ScenarioEnv env) => AppSeed(
  state: onboardingState(env, step: 2, name: PreviewTexts.nameValue),
  taps: const <String>[S.privacyLink],
);

/// StartGate-Fehler: der Speicher wirft beim Lesen einen Plattformfehler.
AppSeed _startError(ScenarioEnv env) => const AppSeed(loadError: true);

/// Mikrofon-Hinweis: Tipp auf den Mikrofon-Button.
AppSeed _obMicHint(ScenarioEnv env) => AppSeed(
  state: onboardingState(env, name: PreviewTexts.nameValue),
  taps: const <String>[S.micUnavailable],
);
AppSeed _shellPath(ScenarioEnv env) => AppSeed(state: completedState(env));

/// Start wie in der Produktion: Ziel Heute (Brief 5.1), ohne Tipp.
AppSeed _shellToday(ScenarioEnv env) =>
    AppSeed(state: completedState(env), realStart: true);

// ---------------------------------------------------------------------------
// App-Szenarien (U2c, F2-R3): Manny-Chat, Chats, Beispiel-Chats, Profil
// ---------------------------------------------------------------------------
// Sie öffnen die Ansichten über die echten Wege (Ziele der Leiste, Zeilen der
// Listen), nicht über eine Abkürzung.
// „Deine Daten“ liegt in der Profil-Liste (Brief 7.11): erst das Ziel Profil,
// dann die Zeile. Die Szenarien starten wie in der Produktion auf Heute.
const List<String> _openData = <String>[S.navProfile, S.dataSheetOpen];

/// Ein anderer Typ als der gespeicherte (ACL) ist gewählt: Entwurf geändert.
final String _otherTypeCard = S.choiceLabel(S.injuryMuscle, false);
AppSeed _dataSheet(ScenarioEnv env) =>
    AppSeed(state: completedState(env), taps: _openData, realStart: true);

/// Sheet ans Ende gescrollt: der Abschnitt „Daten löschen“ ist sichtbar (F-8).
AppSeed _dataSheetBottom(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: <String>[..._openData, kPreviewScrollSheetEnd],
  realStart: true,
);

/// Gruppe unter dem Scrim: Pfad im aktiven Zustand mit offenem Sheet.
AppSeed _pathSheetOpen(ScenarioEnv env) => AppSeed(
  state: pathState(env, streak: streakActive(env)),
  taps: _openData,
  realStart: true,
);

/// „Anderes“ mit gespeichertem Freitext (Feld „Was ist passiert?“).
AppSeed _dataSheetOther(ScenarioEnv env) => AppSeed(
  state: completedState(env).copyWith(
    onboarding: completedState(env).onboarding.copyWith(
      injuryType: InjuryType.other,
      injuryOther: PreviewTexts.injuryOtherValue,
    ),
  ),
  taps: _openData,
  realStart: true,
);

/// Gespeichert: Muskelfaserriss. Der Hinweis „noch keinen eigenen Pfad“ steht
/// unter den Karten, die Kopfzeile darunter zeigt den vollen Kurznamen (SK-1).
AppSeed _dataSheetMuscle(ScenarioEnv env) => AppSeed(
  state: completedState(env).copyWith(
    onboarding: completedState(env).onboarding
        .copyWith(injuryType: InjuryType.muscle),
  ),
  taps: <String>[..._openData, kPreviewScrollSheetEnd],
  realStart: true,
);

/// Link „Datenschutzerklärung“ ganz unten im Sheet: öffnet die
/// Platzhalterseite (SK-1).
AppSeed _dataPrivacy(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: <String>[..._openData, kPreviewScrollSheetEnd, S.dataPrivacyEntry],
  realStart: true,
);

/// Entwurf geändert: „Speichern“ ist aktiv.
AppSeed _dataSheetDirty(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: <String>[...(_openData), _otherTypeCard],
  realStart: true,
);

/// Geändert, dann Schließen: „Änderungen verwerfen?“.
AppSeed _dataDiscardDialog(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: <String>[..._openData, _otherTypeCard, S.close],
  realStart: true,
);

/// Löschdialog ans Ende gescrollt: die Buttons sind sichtbar (R-1; bei 2,0 ohne
/// Symbol und ohne Wortbruch).
AppSeed _dataDeleteDialogBottom(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: <String>[..._openData, S.dataDeleteButton, kPreviewScrollDialogEnd],
  realStart: true,
);
AppSeed _dataDeleteDialog(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: <String>[..._openData, S.dataDeleteButton],
  realStart: true,
);

/// Löschen läuft (der Speicher antwortet nie): nach 300 ms Fortschrittskreis.
AppSeed _dataDeleteBusy(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: <String>[..._openData, S.dataDeleteButton, S.deleteConfirm],
  deleteMode: DeleteSeedMode.slow,
  realStart: true,
);

/// Löschen schlägt fehl: Fehlerhinweis und „Nochmal versuchen“.
AppSeed _dataDeleteError(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: <String>[..._openData, S.dataDeleteButton, S.deleteConfirm],
  deleteMode: DeleteSeedMode.failing,
  realStart: true,
);

/// Tastatur im Sheet: das Namensfeld hat den Fokus.
AppSeed _dataSheetKeyboard(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: _openData,
  focusField: true,
  realStart: true,
);

/// Manny-Chat über den angehefteten Eintrag in Chats (der schwebende Knopf ist
/// entfallen, Brief v3 5.1).
AppSeed _chatManny(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: const <String>[S.navChats, S.chatsMannyRowLabel],
  realStart: true,
);
AppSeed _chats(ScenarioEnv env) => AppSeed(
  state: completedState(env),
  taps: const <String>[S.navChats],
  realStart: true,
);
AppSeed _exampleChat(ScenarioEnv env, String contactId) {
  final ExampleContact contact = kExampleContacts.firstWhere(
    (ExampleContact c) => c.id == contactId,
  );
  return AppSeed(
    state: completedState(env),
    taps: <String>[
      S.navChats,
      exampleContactLabel(contact, PreviewTexts.nameValue),
    ],
    realStart: true,
  );
}

AppSeed _exampleChatPhysio(ScenarioEnv env) =>
    _exampleChat(env, 'physio-mueller');
AppSeed _exampleChatFamily(ScenarioEnv env) =>
    _exampleChat(env, 'familie-mama');
AppSeed _exampleChatDoctor(ScenarioEnv env) =>
    _exampleChat(env, 'aerzte-weber');

/// Profil mit Streak 12 und erledigten Trainingstagen (Kacheln mit Werten).
AppState _profileState(ScenarioEnv env) {
  final LocalDay today = scenarioToday(env);
  return completedState(env).copyWith(
    onboarding: OnboardingState(
      completed: true,
      step: kLastOnboardingStep,
      name: PreviewTexts.nameValue,
      injuryType: InjuryType.acl,
      injuryDate: today.addDays(-30),
    ),
    streak: StreakState(
      count: 12,
      freezes: 1,
      lastTrainingDay: today.addDays(-1),
      evaluatedThrough: today.addDays(-1),
    ),
    manny: MannyState(
      lastShown: <MannyOccasion, LocalDay>{MannyOccasion.fact: today},
    ),
    day: DayProgramState(dayKey: today),
  );
}

AppSeed _profile(ScenarioEnv env) =>
    AppSeed(state: _profileState(env), taps: const <String>[S.navProfile]);

/// Sheet „Manny-Look“ über dem Profil (Mit Brille gewählt).
AppSeed _profileLook(ScenarioEnv env) => AppSeed(
  state: _profileState(env),
  taps: <String>[
    S.navProfile,
    S.profileRowLabel(S.profileRowLook, S.mannyLookWith),
  ],
);

/// Sheet „Darstellung“ über dem Profil.
final List<String> _openDisplay = <String>[
  S.navProfile,
  S.profileRowLabel(S.profileRowDisplay, null),
];
AppSeed _profileDisplay(ScenarioEnv env) =>
    AppSeed(state: _profileState(env), taps: _openDisplay);

/// Darstellung ans Ende gescrollt: Ton und Vibration sichtbar.
AppSeed _profileDisplayBottom(ScenarioEnv env) => AppSeed(
  state: _profileState(env),
  taps: <String>[..._openDisplay, kPreviewScrollSheetEnd],
);

/// Pfad-Ansicht Spielplan gewählt: die Zeile „Himmel“ entfällt.
AppSeed _profileDisplaySchedule(ScenarioEnv env) => AppSeed(
  state: _profileState(env),
  taps: <String>[..._openDisplay, S.pathViewSchedule],
);

/// Auswahl-Sheet „Himmel“ über der Darstellung.
AppSeed _profileSkySheet(ScenarioEnv env) => AppSeed(
  state: _profileState(env),
  taps: <String>[
    ..._openDisplay,
    S.profileRowLabel(S.displayWorldLabel, S.worldAutomatic),
  ],
);

// ---------------------------------------------------------------------------
// App-Szenarien (U3a): Pfad (Plan 12.4)
// ---------------------------------------------------------------------------
// Alle laufen durch die echte App (StartGate, HomeShell, PathScreen). Ohne
// Anlass der Manny-Blase markiert [pathState] den Beispielfakt des Tages als
// gezeigt, damit die Ruhelage ohne Blase geprüft wird; die Szenarien
// `path-bubble-*` und `path-cluster-bubble` zeigen eine.

/// Onboarding, Start und Shell (`ob*`, `start-error`, `shell-*`).
final List<Scenario> kOnboardingScenarios = <Scenario>[
  Scenario(
    id: 'ob1-empty',
    app: _obEmpty,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob0-look',
    app: _obLook,
    expectsPrimary: true,
    expectsHeader: true,
    tablet: true,
  ),
  Scenario(
    id: 'ob0-look-ohne',
    app: _obLookWithout,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob1-name-ohne',
    app: _obNameWithout,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob1-name',
    app: _obName,
    expectsPrimary: true,
    expectsHeader: true,
    tablet: true,
  ),
  Scenario(
    id: 'ob1-keyboard',
    app: _obNameKeyboard,
    keyboard: true,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob2',
    app: _obConsent,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob3-none',
    app: _obInjuryNone,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob3-acl',
    app: _obInjuryAcl,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob3-other',
    app: _obInjuryOther,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob3-muscle',
    app: _obInjuryMuscle,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob3-other-keyboard',
    app: _obInjuryOtherKeyboard,
    keyboard: true,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob4-empty',
    app: _obDateEmpty,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob4-date',
    app: _obDate,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob1-deleted-snackbar',
    app: _obDeleted,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob1-corrupt-snackbar',
    app: _obCorrupt,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(
    id: 'ob-mic-hint',
    app: _obMicHint,
    expectsPrimary: true,
    expectsHeader: true,
  ),
  Scenario(id: 'ob2-privacy', app: _obPrivacy, expectsHeader: true),
  Scenario(id: 'start-error', app: _startError, expectsPrimary: true),
  Scenario(id: 'shell-tab-path', app: _shellPath, expectsNav: true),
  Scenario(id: 'shell-tab-today', app: _shellToday, expectsNav: true),
];

final List<Scenario> kShellScenarios = <Scenario>[
  // Deine Daten (U4): Sheet über dem Pfad (Nav und Button-Gruppe liegen unter
  // dem Scrim). Der Primärbutton des Sheets ist „Speichern“. Die Dialoge haben
  // keinen markierten Primärbutton.
  Scenario(
    id: 'data-sheet',
    app: _dataSheet,
    expectsPrimary: true,
    tablet: true,
  ),
  Scenario(
    id: 'data-sheet-bottom',
    app: _dataSheetBottom,
    expectsPrimary: true,
  ),
  Scenario(id: 'path-sheet-open', app: _pathSheetOpen, expectsPrimary: true),
  Scenario(id: 'data-sheet-other', app: _dataSheetOther, expectsPrimary: true),
  Scenario(
    id: 'data-sheet-muscle',
    app: _dataSheetMuscle,
    expectsPrimary: true,
  ),
  Scenario(id: 'data-privacy', app: _dataPrivacy, expectsHeader: true),
  Scenario(id: 'data-sheet-dirty', app: _dataSheetDirty, expectsPrimary: true),
  Scenario(id: 'data-discard-dialog', app: _dataDiscardDialog),
  Scenario(id: 'data-delete-dialog', app: _dataDeleteDialog),
  Scenario(id: 'data-delete-dialog-bottom', app: _dataDeleteDialogBottom),
  Scenario(id: 'data-delete-busy', app: _dataDeleteBusy, loops: true),
  Scenario(id: 'data-delete-error', app: _dataDeleteError),
  Scenario(
    id: 'data-sheet-keyboard',
    app: _dataSheetKeyboard,
    keyboard: true,
    expectsPrimary: true,
  ),
  Scenario(
    id: 'chat-manny',
    app: _chatManny,
    maxBackdrops: 0,
    expectsHeader: true,
    expectsChatFooter: true,
    tablet: true,
  ),
  Scenario(
    id: 'chat-manny-scale15',
    app: _chatManny,
    maxBackdrops: 0,
    expectsHeader: true,
    expectsChatFooter: true,
    fixedTextScale: 1.5,
  ),
  // Ziele der Leiste (F2-R3): Kopf-Karte, Leiste, Blur ≤ 3.
  Scenario(
    id: 'chats',
    app: _chats,
    expectsNav: true,
    expectsHeader: true,
    tablet: true,
  ),
  Scenario(
    id: 'chats-scale15',
    app: _chats,
    expectsNav: true,
    expectsHeader: true,
    fixedTextScale: 1.5,
  ),
  Scenario(
    id: 'profile',
    app: _profile,
    expectsNav: true,
    expectsHeader: true,
    tablet: true,
  ),
  // Sheets über dem Profil: opak, ohne Blur; Leiste und Kopf-Karte liegen
  // unter dem Scrim. Primärbutton ist „Fertig“.
  Scenario(id: 'profile-look-sheet', app: _profileLook, expectsPrimary: true),
  Scenario(
    id: 'profile-display-sheet',
    app: _profileDisplay,
    expectsPrimary: true,
  ),
  Scenario(
    id: 'profile-display-bottom',
    app: _profileDisplayBottom,
    expectsPrimary: true,
  ),
  Scenario(
    id: 'profile-display-schedule',
    app: _profileDisplaySchedule,
    expectsPrimary: true,
  ),
  Scenario(id: 'profile-sky-sheet', app: _profileSkySheet),
  Scenario(
    id: 'example-chat-physio',
    app: _exampleChatPhysio,
    maxBackdrops: 0,
    expectsHeader: true,
    expectsChatFooter: true,
  ),
  Scenario(
    id: 'example-chat-family',
    app: _exampleChatFamily,
    maxBackdrops: 0,
    expectsHeader: true,
    expectsChatFooter: true,
  ),
  Scenario(
    id: 'example-chat-doctor',
    app: _exampleChatDoctor,
    maxBackdrops: 0,
    expectsHeader: true,
    expectsChatFooter: true,
  ),
];
