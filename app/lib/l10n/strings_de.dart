// Alle sichtbaren und vorgelesenen Texte (KONVENTIONEN Regel 4, Plan A-26).
//
// Diese Datei hat bewusst **keinen Flutter-Import** (und kein `dart:ui`),
// damit `lib/logic/` die Texte nutzen darf (Konvention 3, Regel 7).
// Ton: Deutsch, „du“, kurz, direkt, nie klinisch (UI-36, UI-69, Regel 10).
//
// Hinweis: Inhalte, die als „Platzhalter“ gekennzeichnet sind, ersetzt später
// das Physio-Framework bzw. die KI-Anbindung (Plan N-4).

abstract final class S {
  // -------------------------------------------------------------------------
  // Plural (B-5)
  // -------------------------------------------------------------------------
  static const String dayOne = '1 Tag';
  static String dayMany(int n) => '$n Tage';

  /// Dativ („Dein Streak von 12 Tagen …“, Brief 6.2).
  static String dayManyDative(int n) => '$n Tagen';

  // -------------------------------------------------------------------------
  // Datum (Plan 6.4): „Mittwoch, 7. Oktober“, „3. September 2026“
  // -------------------------------------------------------------------------
  /// Index 0 = Montag … 6 = Sonntag (wie `DateTime.weekday - 1`).
  static const List<String> weekdays = <String>[
    'Montag',
    'Dienstag',
    'Mittwoch',
    'Donnerstag',
    'Freitag',
    'Samstag',
    'Sonntag',
  ];

  /// Index 0 = Januar … 11 = Dezember.
  static const List<String> months = <String>[
    'Januar',
    'Februar',
    'März',
    'April',
    'Mai',
    'Juni',
    'Juli',
    'August',
    'September',
    'Oktober',
    'November',
    'Dezember',
  ];

  // -------------------------------------------------------------------------
  // Manny, Onboarding (Brief 6.1) und Mikrofon-Hinweis
  // -------------------------------------------------------------------------
  static const String onboardingStep1 =
      'Moin, ich bin Manny und begleite dich durch deine Reha. Wie heißt du?';
  static String onboardingStep2(String name) =>
      'Kurz und ehrlich, $name: Das passiert mit deinen Daten.';
  static String onboardingStep3(String name) => "Was hat's erwischt, $name?";
  static const String onboardingStep4 = 'Wann war die Verletzung oder OP?';
  static const String micHint = 'Das kann ich bald, heute noch nicht.';

  // Titel der Kopf-Karte im Onboarding (Ergänzung 1, 6a): fünf Schritte. Die
  // Titel der Schritte 2 bis 5 sind die Fragen aus Mannys Blasen in Kurzform.
  static const String onboardingTitleLook = 'Wie soll Manny aussehen?';
  static const String onboardingTitleName = 'Wie heißt du?';
  static const String onboardingTitleConsent = 'Datenschutz';
  static const String onboardingTitleInjury = "Was hat's erwischt?";
  static const String onboardingTitleDate = 'Wann war es?';

  // -------------------------------------------------------------------------
  // Manny, Blasen auf dem Pfad (Brief 6.2, Platzhalter bis zur KI)
  // -------------------------------------------------------------------------
  static String bubbleGreeting(String name) =>
      "Moin $name, los geht's. Dein Weg beginnt hier.";
  static String bubbleStreakDanger(String daysText) =>
      'Dein Streak von $daysText wartet auf dich. Heute noch eine Runde?';
  static String bubbleCelebration(String name, int day) =>
      'Stark, $name. Das war Tag $day.';

  /// Feier ohne Namen (Backend-Modus: kein Vorname im Gerät) [Vorschlag].
  static String bubbleCelebrationNoName(int day) => 'Stark. Das war Tag $day.';
  static String bubbleRestart(String name) =>
      'Neuer Anlauf, $name. Dein Pfad bleibt, der Streak startet heute neu.';
  static const String factTissueId = 'fact-gewebe-umbau';
  static const String factTissueText =
      'Dein Gewebe baut sich gerade aktiv um. Heute zählt.';

  // -------------------------------------------------------------------------
  // Pfad (Plan 7.2)
  // -------------------------------------------------------------------------
  static const String samplePathLabel = 'Beispielpfad';
  static String weekTitle(int week) => 'Woche $week';
  static String phaseLine(int phase, String shortName) =>
      'Phase $phase · $shortName';

  /// Kurznamen der Verletzungstypen für die Kopfzeile (A-13).
  static const String injuryShortAcl = 'Kreuzband';
  static const String injuryShortAnkle = 'Sprunggelenk';
  static const String injuryShortMuscle = 'Muskelfaserriss';
  static const String injuryShortOther = 'Reha';

  /// Bezeichnungen der Units (Screenreader, Hinweise).
  static String unitTrainingDay(int day) => 'Trainingstag $day';
  static const String unitWeekGoal = 'Wochenziel';
  static const String unitPhaseEnd = 'Phasen-Abschluss';
  static const String unitBoss = 'Return to Sport';

  static const String hintDone = 'Erledigt. Das hast du geschafft.';

  /// Boss in der laufenden Woche 12 (Nutzerentscheidung).
  static const String hintBossGoal = 'Dein Ziel: zurück in deinen Sport.';
  static const String hintThisWeek = 'Kommt noch diese Woche';
  static String hintComesInWeek(int week) => 'Kommt in Woche $week';
  static String hintPhaseEndComesInWeek(int week) =>
      'Phasen-Abschluss kommt in Woche $week';
  static String hintBossComesInWeek(int week) =>
      'Return to Sport kommt in Woche $week';

  /// Ausblick hinter dem Boss (Ergänzung 3, Abschnitt 3). PLATZHALTER: die volle
  /// Phase folgt mit eigener Spec. Keine Zahl, Übung oder Zeitangabe.
  static const String outlookTitle = 'Prävention & Gesundheitssport';
  static const String outlookHint =
      'Nach Return to Sport geht es hier weiter. Die Details folgen noch.';
  static const String outlookLabel =
      'Prävention und Gesundheitssport, gesperrt.';

  static const String statusCurrent = 'aktuell';
  static const String statusLocked = 'gesperrt';
  static const String statusDone = 'erledigt';
  static const String opensToday = 'Öffnet heute';

  /// „Woche 5, Trainingstag 3, aktuell.“
  static String unitLabel(String weekText, String kindText, String status) =>
      '$weekText, $kindText, $status.';

  /// „Return to Sport, gesperrt.“
  static String bossLabel(String status) => '$unitBoss, $status.';

  // -------------------------------------------------------------------------
  // Kopfzeile Pfad (Brief 5.9, 8; Ergänzung 1, 3.1)
  // -------------------------------------------------------------------------
  /// Zusatzlabel an der Streak-Pill (Text, nicht nur Farbe, UI-18, UI-22).
  static const String streakFrozenWord = 'eingefroren';

  /// „Streak: 12 Tage“ (Screenreader); [daysText] kommt aus `tage(n)`.
  static String streakLabel(String daysText) => 'Streak: $daysText';
  static String streakFrozenLabel(String daysText) =>
      'Streak: $daysText, $streakFrozenWord';

  /// „Streak-Freezes: 2“
  static String freezesLabel(int n) => 'Streak-Freezes: $n';

  /// Einstieg ins Sheet „Deine Daten“ (Tooltip und Label des Icons).
  static const String dataSheetOpen = 'Deine Daten';

  // -------------------------------------------------------------------------
  // Deine Daten (Ergänzung 1, 3.2; U4)
  // -------------------------------------------------------------------------
  /// Titel und Routenname des Sheets.
  static const String dataSheetTitle = 'Deine Daten';
  static const String dataSheetSubtitle =
      'Alles bleibt auf diesem Gerät. Hier kannst du es ändern oder löschen.';
  static const String dataProfileLabel = 'Dein Profil';
  static const String dataInjuryLabel = 'Verletzung';
  static const String dataDateLabel = 'Verletzung oder OP';
  static const String dataRecomputeNote =
      'Ändern sich Verletzung oder Datum, werden Woche, Phase und Pfad neu '
      'berechnet. Dein Streak bleibt.';

  /// Hinweis bei Verletzungen ohne eigenen Pfad (Onboarding Schritt 3 und
  /// „Deine Daten“): die App zeigt vorerst den Beispielpfad.
  static const String injuryNoOwnPath =
      'Für diese Verletzung gibt es noch keinen eigenen Pfad. Du siehst '
      'einen Beispielpfad.';

  /// Eintrag zur Datenschutzerklärung in „Deine Daten“.
  static const String dataPrivacyEntry = 'Datenschutzerklärung';
  static const String dataDeleteLabel = 'Daten löschen';
  static const String dataDeleteText =
      'Löscht alles auf diesem Gerät und nimmt deine Einwilligung zurück. '
      'Danach startest du neu.';
  static const String dataDeleteButton = 'Alle Daten löschen und neu starten';
  static const String dataSave = 'Speichern';

  /// „Deine Daten“ im Backend-Modus (A11): nur lesbar, Angaben vom Physio.
  static const String dataSheetSubtitleBackend =
      'Deine Angaben liegen bei deinem Physio-Zugang. Hier kannst du sie '
      'ansehen oder alles löschen.';
  static const String dataDeleteTextBackend =
      'Löscht dein Konto und deinen Verlauf auf diesem Gerät und bei deinem '
      'Physio-Zugang. Was dein Physio selbst eingetragen hat, bleibt in der '
      'Praxis, ohne Verbindung zu dir. Danach startest du neu.';
  static const String dataValueMissing = 'Noch nicht eingetragen';

  /// Ansagen nach dem Speichern (kein Snackbar auf dem Pfad, K2).
  static const String dataSaved = 'Gespeichert';
  static const String dataSavedRecomputed = 'Gespeichert. Pfad neu berechnet.';

  /// Dialog „Änderungen verwerfen?“.
  static const String discardTitle = 'Änderungen verwerfen?';
  static const String discardText =
      'Du hast Änderungen noch nicht gespeichert.';
  static const String discardKeep = 'Weiter bearbeiten';
  static const String discardConfirm = 'Verwerfen';

  /// Dialog „Alles löschen?“.
  static const String deleteTitle = 'Alles löschen?';
  static const String deleteText =
      'Name, Verletzung, Pfad, Streak und deine Einwilligung werden von '
      'diesem Gerät gelöscht. Das lässt sich nicht rückgängig machen. Danach '
      'startest du wieder bei Schritt 1.';
  static const String deleteConfirm = 'Ja, alles löschen';
  static const String deleteError =
      'Das Löschen hat nicht geklappt. Versuch es nochmal.';

  // -------------------------------------------------------------------------
  // Heute (Plan 7.4, 7.5)
  // -------------------------------------------------------------------------
  static const String exercisesHeadingEmpty = 'Übungen';
  static String exercisesHeading(int minutes) => 'Übungen · ca. $minutes Min';

  /// Vorgaben im Dialog „Eigene Übung“ (N-16).
  static const String customDefaultReps = '3 × 10';
  static const int customDefaultMinutes = 5;

  // Übungspool (Platzhalter, keine medizinische Aussage).
  static const String exSquatName = 'Kniebeuge am Stuhl';
  static const String exSquatAlt1 = 'Aufstehen vom Stuhl';
  static const String exSquatAlt2 = 'Mini-Kniebeuge an der Wand';
  static const String exCalfName = 'Wadenheben im Stand';
  static const String exCalfAlt1 = 'Zehenspitzenstand am Stuhl';
  static const String exCalfAlt2 = 'Fersengang auf der Stelle';
  static const String exBridgeName = 'Brücke mit Fersendruck';
  static const String exBridgeAlt1 = 'Brücke mit Kissen';
  static const String exBridgeAlt2 = 'Beckenheben im Liegen';
  static const String exLegRaiseName = 'Seitliches Beinheben';
  static const String exLegRaiseAlt1 = 'Beinheben nach hinten';
  static const String exLegRaiseAlt2 = 'Beinkreisen im Liegen';
  static const String exLungeName = 'Ausfallschritt mit Halt';
  static const String exLungeAlt1 = 'Schrittwechsel auf der Stelle';
  static const String exLungeAlt2 = 'Aufsteigen auf eine Stufe';
  static const String exStretchName = 'Dehnung Oberschenkelvorderseite';
  static const String exStretchAlt1 = 'Dehnung Wade an der Wand';
  static const String exStretchAlt2 = 'Dehnung Oberschenkelrückseite';

  static const String repsThreeTwelve = '3 × 12 Wdh.';
  static const String repsThreeFifteen = '3 × 15 Wdh.';
  static const String repsThreeTen = '3 × 10 Wdh.';
  static const String repsThreeEight = '3 × 8 Wdh.';
  static const String repsTwoTwelve = '2 × 12 Wdh.';
  static const String repsThirtySeconds = '3 × 30 Sek.';

  // Beispieltermine (N-14, Platzhalter; Ort des Arzttermins offen, F-18).
  static const String apptPhysioTitle = 'Physiotherapie, Praxis Müller';
  static const String apptPhysioMeta = 'Köln-Ehrenfeld · Beispiel';
  static const String apptDoctorTitle = 'Kontrolltermin Orthopädie';
  static const String apptDoctorMeta = 'Köln-Nippes · Beispiel';
  static const String categoryPhysio = 'Physio';
  static const String categoryDoctor = 'Arzt';

  /// „Beispieltermin, Physio, Physiotherapie, Praxis Müller, 17:00 Uhr“
  static String appointmentLabel(String category, String title, String time) =>
      'Beispieltermin, $category, $title, $time Uhr';

  // -------------------------------------------------------------------------
  // Manny-Chat: Beispielverlauf (Ergänzung 2, 3.2, Platzhalter)
  // -------------------------------------------------------------------------
  static String chatExampleManny1(String name) =>
      'Moin $name. Wie läuft dein Tag?';
  static const String chatExampleUser1 = 'Ich hab heute keine Zeit.';
  static const String chatExampleManny2 =
      'Dann machen wir die 10-Minuten-Variante. Das schaffst du. '
      'Sag mir kurz Bescheid, wenn du durch bist.';

  // -------------------------------------------------------------------------
  // Manny-Chat: Kopf, Hinweise, Eingabeleiste (Ergänzung 2, 3.2, 3.5)
  // -------------------------------------------------------------------------
  static const String chatRouteName = 'Manny, Chat';
  static const String chatTitle = 'Manny';
  static const String chatSubtitle = 'Dein Reha-Begleiter';
  static const String chatNoticeLabel = 'Beispielverlauf';
  static const String chatNoticeText = 'So sieht dein Chat bald aus.';
  static const String chatHint = 'Schreiben kann ich bald, heute noch nicht.';
  static const String chatComposerPlaceholder = 'Schreib Manny';

  /// Disclaimer, wörtlich Spec 7.
  static const String chatDisclaimer =
      'Manny ersetzt keine medizinische Beratung';
  static const String chatComposerSemantics =
      'Nachricht an Manny, noch nicht verfügbar';
  static const String chatSendSemantics = 'Senden, noch nicht verfügbar';

  /// Screenreader-Präfixe der Nachrichten („Manny: …“, „Du: …“).
  static String chatFromManny(String text) => 'Manny: $text';
  static String chatFromYou(String text) => 'Du: $text';
  static String chatFromPerson(String name, String text) => '$name: $text';

  // -------------------------------------------------------------------------
  // Nachrichten und Beispiel-Chats (Ergänzung 2, 3.3, 3.4; unverbindlicher
  // Platzhalter ohne Spec, K10)
  // -------------------------------------------------------------------------
  static const String messagesNotice = 'Beispiel-Ansicht. Echte Chats folgen.';
  static const String sectionPhysio = 'Physio';
  static const String sectionFamily = 'Familie';
  static const String sectionFriends = 'Freunde';
  static const String sectionDoctors = 'Ärzte';
  static const String exampleChatNotice = 'Beispiel-Chat. Nur zum Ansehen.';
  static const String exampleChatHint = 'Schreiben in Chats folgt bald.';
  static const String exampleChatPlaceholder = 'Nachricht';

  /// Rollen im Kopf des Beispiel-Chats.
  static const String rolePhysio = 'Physio';
  static const String roleFamily = 'Familie';
  static const String roleFriends = 'Freunde';
  static const String roleDoctor = 'Arzt';
  static String roleExample(String role) => '$role · Beispiel';

  static String exampleChatRouteName(String name) => 'Beispiel-Chat $name';
  static String exampleChatComposerSemantics(String name) =>
      'Nachricht an $name, noch nicht verfügbar';

  /// „Beispielkontakt Praxis Müller, Physio. Letzte Nachricht: …, Montag.
  /// Öffnet Beispiel-Chat.“
  static String contactRowLabel(
    String name,
    String section,
    String lastMessage,
    String day, {
    int unread = 0,
  }) =>
      'Beispielkontakt $name, $section${unread > 0 ? ', $unread ungelesen' : ''}. '
      'Letzte Nachricht: $lastMessage, $day. Öffnet Beispiel-Chat.';

  /// Wochentage kurz (0 = Montag), für die Zeitangabe in der Übersicht.
  static const List<String> weekdaysShort = <String>[
    'Mo',
    'Di',
    'Mi',
    'Do',
    'Fr',
    'Sa',
    'So',
  ];

  // Beispielkontakte und -chats (erfundene Platzhalter, rein organisatorisch).
  static const String contactPhysioName = 'Praxis Müller';
  static const String contactPhysioInitials = 'PM';
  static String examplePhysioLine1(String vorname) =>
      'Moin $vorname, dein Termin ist am Donnerstag um 17:00 Uhr.';
  static const String examplePhysioLine2 = 'Perfekt, ich bin pünktlich da.';
  static const String examplePhysioLine3 = 'Bring bitte Sportschuhe mit.';

  static const String contactMamaName = 'Mama';
  static const String contactMamaInitials = 'M';
  static const String exampleMamaLine1 = 'Heute Training geschafft.';
  static const String exampleMamaLine2 = 'Schön, dass du dranbleibst';

  static const String contactTimName = 'Tim (Bruder)';
  static const String contactTimInitials = 'T';
  static const String exampleTimLine1 = 'Samstag habe ich noch nichts vor.';
  static const String exampleTimLine2 = 'Soll ich dich am Samstag abholen?';

  static const String contactLenaName = 'Lena';
  static const String contactLenaInitials = 'L';
  static const String exampleLenaLine1 = 'Bin zu Hause.';
  static const String exampleLenaLine2 = 'Wie lief dein Tag?';

  static const String contactBastiName = 'Basti';
  static const String contactBastiInitials = 'B';
  static const String exampleBastiLine1 = 'Bin bald wieder fit.';
  static const String exampleBastiLine2 = 'Kaffee, wenn du wieder darfst?';

  static const String contactWeberName = 'Dr. Weber, Orthopädie';
  static const String contactWeberInitials = 'DW';
  static const String exampleWeberLine1 =
      'Ich möchte den Termin gern bestätigen.';
  static const String exampleWeberLine2 = 'Termin am 14. um 9:30 bestätigt.';

  // -------------------------------------------------------------------------
  // Bausteine (U2a): feste Beschriftungen, Tooltips, Screenreader-Labels
  // -------------------------------------------------------------------------
  static const String mannyImageLabel = 'Manny, dein Begleiter';

  // Manny-Look-Auswahl (Brief-Ergänzung 1, 6a/6b): Radio-Gruppe mit zwei Karten.
  static const String mannyLookGroup = 'Manny-Look';
  static const String mannyLookWith = 'Mit Brille';
  static const String mannyLookWithout = 'Ohne Brille';
  static const String mannyLookSelected = 'Ausgewählt';

  /// Hinweiskarte unter den Karten im Onboarding-Schritt 1 (6a).
  static const String mannyLookHint =
      'Du kannst das jederzeit im Profil ändern.';

  /// Echo für den Screenreader bei der Wahl: „Manny-Look: Ohne Brille“.
  static String mannyLookEcho(String name) => '$mannyLookGroup: $name';

  /// Leiste (Brief 4.1): Zähler im Badge, „Chats, 2 ungelesen“.
  static String navUnread(String label, int count) =>
      '$label, $count ungelesen';
  static const String micUnavailable = 'Spracheingabe, noch nicht verfügbar';
  static const String bubbleClose = 'Nachricht schließen';
  static const String datePlaceholder = 'Datum wählen';

  /// „Schritt 3 von 5“ (Brief 5.8, Screenreader liest nur den Text).
  static String stepOf(int step, int total) => 'Schritt $step von $total';

  /// „Kreuzbandriss (ACL), Auswahl, ausgewählt“ (Brief 8).
  static String choiceLabel(String title, bool selected) =>
      '$title, Auswahl, ${selected ? 'ausgewählt' : 'nicht ausgewählt'}';

  /// Snackbar mit Aktion: „Eingetragen. Rückgängig, Schaltfläche“
  /// (Ergänzung 1, 3.3).
  static String snackbarWithAction(String text, String action) =>
      '$text $action, Schaltfläche';

  // -------------------------------------------------------------------------
  // Statusansage laufender Vorgänge (Erratum E-3, Knopf im Zustand `busy`)
  // -------------------------------------------------------------------------
  /// Standard, wenn der Besitzer keinen eigenen Status nennt.
  static const String busyStatusDefault = 'Wird ausgeführt';

  /// Löschen-Dialog (Ergänzung 1, 3.2).
  static const String busyStatusDeleting = 'Wird gelöscht';

  /// „Ja, alles löschen, Wird gelöscht“ (Label plus Status, Live-Region).
  static String busyLabel(String label, String status) => '$label, $status';

  // -------------------------------------------------------------------------
  // Navigation, Start, Fehlerzustand (U2b)
  // -------------------------------------------------------------------------
  /// Name der App (Fenstertitel im Web).
  static const String appTitle = 'CuraOne';
  static const String navPath = 'Pfad';
  static const String navToday = 'Heute';
  static const String back = 'Zurück';
  static const String close = 'Schließen';

  /// Ladeansicht des Starts (Screenreader, Live-Region).
  static const String loading = 'Wird geladen';

  /// Fehlerzustand des Pfad-Tabs (Brief 6.2).
  static const String pathLoadError = 'Dein Pfad konnte nicht geladen werden';

  /// Fehlerzustand beim Start, solange unklar ist, ob das Onboarding
  /// abgeschlossen war (Erratum E-4, Brief v1 Abschnitt 14).
  static const String startLoadError =
      'Deine Daten konnten nicht geladen werden.';
  static const String retry = 'Nochmal versuchen';

  // --- Übungsbilder beim Patienten (Brief E-V3-12, 7; F2-9c2) ---------------

  /// Label eines Bildes im Detail: „Bild 1 von 2: Ausgangsposition“ bzw. mit
  /// dem Namen der Übung, wenn es keine Bildbeschreibung gibt.
  static String exerciseImageLabel(int n, int total, String text) =>
      'Bild $n von $total: $text';
  static const String exerciseImageFailed = 'Bild konnte nicht geladen werden';
  static const String exerciseImageOffline = 'Bilder brauchen eine Verbindung.';
  static const String exerciseImagesFailed =
      'Bilder konnten nicht geladen werden';

  /// Überschriften im Übungsdetail, damit Beschreibung und Kurzanleitung nicht
  /// ineinanderlaufen.
  static const String exerciseDescriptionTitle = 'Beschreibung';
  static const String exerciseInstructionTitle = 'Kurzanleitung';

  /// Überschrift des Belastungshinweises im Übungsdetail (Angabe des Physios
  /// zur Position im Plan).
  static const String exerciseLoadNoteTitle = 'Belastungshinweis';

  /// Start im Backend-Modus, solange eine Löschung nicht abgeschlossen ist
  /// (Plan 8.10): Die Daten des Geräts werden nicht angezeigt.
  static const String startDeletionPending =
      'Das Löschen deiner Daten ist noch nicht abgeschlossen.';

  /// Fehlerzustand, wenn der Plan nicht geladen werden kann und es keinen
  /// Zwischenspeicher gibt (Plan 8.2).
  static const String planLoadError = 'Dein Plan konnte nicht geladen werden.';

  /// Hinweis, wenn der Plan aus dem Zwischenspeicher stammt (Plan 8.2).
  static const String planStale =
      'Nicht aktuell: Dein Plan stammt vom letzten erfolgreichen Laden.';

  // -------------------------------------------------------------------------
  // Pfad aus dem Plan (F2-4b1-5; Ergänzung 2, A5, A8)
  // -------------------------------------------------------------------------
  /// Kopfzeile ohne Verletzung: „Phase 2“ (die Verletzung fehlt in der Akte).
  static String phaseLineNoInjury(int phase) => 'Phase $phase';

  /// Leerzustand „kein Plan“ (A5): Karte mit Manny und „Aktualisieren“.
  static const String planPendingTitle =
      'Dein Physio stellt deinen Plan noch zusammen';
  static const String planPendingBody =
      'Sobald er fertig ist, siehst du hier deinen Pfad. Schau später noch '
      'einmal vorbei.';

  /// Dasselbe auf Heute (A5) [Vorschlag].
  static const String planPendingBodyToday =
      'Sobald er fertig ist, siehst du hier deine Übungen für heute. Schau '
      'später noch einmal vorbei.';
  static const String planLoadingAnnouncement = 'Plan wird geladen';
  static const String planNoneAnnouncement = 'Noch kein Plan';

  /// „Aktualisieren“ (A5, A8): Knopf, Vorgang und Ansage.
  static const String refresh = 'Aktualisieren';
  static const String refreshing = 'Wird aktualisiert';
  static const String refreshedAnnouncement = 'Aktualisiert.';

  /// Hinweis „Nicht aktuell“ (A8): Zeitangabe nach „Stand:“.
  static String staleTitle(String stamp) => 'Nicht aktuell. Stand: $stamp.';
  static const String staleBody = 'Dein Physio hat vielleicht etwas geändert.';
  static String stampToday(String time) => 'heute, $time';
  static String stampYesterday(String time) => 'gestern, $time';
  static String stampOther(
    String weekday,
    int day,
    String month,
    String time,
  ) => '$weekday, $day. $month, $time';

  /// Monate kurz (0 = Januar), für die Zeitangabe „Mo, 12. Okt., 09:12“.
  static const List<String> monthsShort = <String>[
    'Jan.',
    'Feb.',
    'März',
    'Apr.',
    'Mai',
    'Juni',
    'Juli',
    'Aug.',
    'Sept.',
    'Okt.',
    'Nov.',
    'Dez.',
  ];

  // -------------------------------------------------------------------------
  // Heute aus dem Plan (F2-4b2; Ergänzung 2 A5, A10; Erratum F2-D3 6)
  // -------------------------------------------------------------------------
  /// Hinweis „Ein Eintrag konnte nicht gesendet werden“ (A10): keine Details,
  /// keine Werte, kein Schuldton. [count] = zurückgestellte plus gehaltene
  /// Einträge. Die Pluralfassung der Zusatzzeile ist ein [Vorschlag].
  static String syncNoticeTitle(int count) => count == 1
      ? 'Ein Eintrag konnte nicht gesendet werden.'
      : '$count Einträge konnten nicht gesendet werden.';
  static String syncNoticeBody(int count) => count == 1
      ? 'Er bleibt auf diesem Gerät. Die App versucht es weiter.'
      : 'Die Einträge bleiben auf diesem Gerät. Die App versucht es weiter.';
  static const String syncRetry = 'Nochmal senden';

  /// Ansage, wenn der neue Versuch gelingt und die Karte verschwindet (A10).
  static const String syncSentAnnouncement = 'Gesendet.';

  /// Beschriftung des X der Karte (nur lokal ausblenden) [Vorschlag].
  static const String syncDismiss = 'Hinweis ausblenden';

  /// Kategorie eines Termins aus der Akte, den kein Physio angelegt hat
  /// [Vorschlag] (Heute, N8; die Akte kennt keine Kategorien).
  static const String categoryAppointment = 'Termin';

  /// Plan ohne Freigegebenes für heute (A5, Plan 8.4); ohne „Eigene Übung“.
  /// Der Demo-Text `emptyExercises` (ohne Punkt) bleibt unverändert.
  static const String todayNothingPlanned = 'Heute noch nichts geplant.';

  /// Alle offenen Übungen von heute wurden entfernt [Vorschlag]; „Rückgängig“
  /// steht in der Snackbar.
  static const String todayAllRemoved =
      'Du hast alle Übungen für heute entfernt.';

  /// Kästchen einer Übung (B2-A16): „Übung Kniebeuge am Stuhl, erledigt“.
  static String exerciseCheckLabel(String name, bool checked) =>
      '$categoryExercise $name, ${checked ? statusDone : statusOpen}';

  /// Hinweis des Kästchens beim Aktivieren [Vorschlag].
  static const String exerciseCheckHintOn = 'Doppeltippen zum Abhaken';
  static const String exerciseCheckHintOff = 'Doppeltippen zum Zurücknehmen';

  /// Umfang einer Plan-Position (`formatItemAmount`): „3 × 12 Wdh.“,
  /// „3 × 30 Sek.“, „2 Min“, „3 Sätze“.
  static String amountReps(int reps) => '$reps Wdh.';
  static String amountSeconds(int seconds) => '$seconds Sek.';
  static String amountMinutes(int minutes) => '$minutes Min';
  static String amountSets(int sets) => sets == 1 ? '1 Satz' : '$sets Sätze';
  static String amountTimes(int sets, String per) => '$sets × $per';

  /// Sekundärknopf am Listenende, Vorlesetext mit offenen Übungen (Erratum 6)
  /// [Vorschlag]: „Fertig für heute, 2 Übungen offen“.
  static String finishedTodayEarlyLabel(int open) =>
      '$finishedToday, ${openExercises(open)}';

  /// Hinweis der beiden „Fertig für heute“-Knöpfe [Vorschlag].
  static const String finishedTodayHint = 'Öffnet die Zusammenfassung';

  /// Zusammenfassung nach „Fertig für heute“ (F1: minimal; Titel ist
  /// `trainingDone`). Zählzeile, Streak-Zeile und „Fertig“ sind aus Plan und
  /// Tafel abgeleitet.
  static String summaryDone(int done, int total) =>
      '$done von $total Übungen erledigt';
  static String summaryStreak(int n) =>
      streakLabel(n == 1 ? dayOne : dayMany(n));
  static const String summaryClose = done;

  // -------------------------------------------------------------------------
  // Code-Start (F2-4a2; Ergänzung 2, Teil A, in der Optik von Brief v3 7.1)
  // -------------------------------------------------------------------------
  static const String csTitleAccess = 'Zugang über deinen Physio';
  static const String csTitleConsent = 'Was dein Physio sieht';
  static const String csBubble = 'Moin, den Code bekommst du von deinem Physio';
  static const String csCodeLabel = 'Dein Code';
  static const String csExplain =
      'Dein Physio legt dich an und gibt dir einen Code oder QR-Code. Ohne '
      'Code geht es nicht weiter.';
  static const String csChecking = 'Wird geprüft';
  static const String csNeedCode = 'Weiter, gib zuerst deinen Code ein';
  static const String csNext = 'Weiter';

  /// Fehlerblock unter dem Feld (A2).
  static const String csErrInvalid =
      'Dieser Code passt nicht. Prüfe ihn noch einmal oder frag deinen Physio.';
  static const String csErrAlreadyUsed =
      'Dieser Code wurde schon benutzt. Bitte deinen Physio um einen neuen '
      'Code.';
  static const String csErrExpired =
      'Dieser Code ist abgelaufen. Bitte deinen Physio um einen neuen Code.';
  static const String csErrTooMany =
      'Zu viele Versuche. Warte etwa 15 Minuten und versuche es dann noch '
      'einmal.';
  static const String csErrNotAllowed =
      'Das geht auf diesem Gerät gerade nicht. Starte die App neu und '
      'versuche es noch einmal.';
  static const String csErrBadChars =
      'Im Code steckt ein Zeichen, das es in Codes nicht gibt. Prüfe ihn noch '
      'einmal.';
  static const String csErrUnexpected =
      'Das hat nicht geklappt. Versuche es später noch einmal.';
  static const String csErrNetwork =
      'Keine Verbindung oder der Server antwortet nicht. Prüfe dein Internet '
      'und versuche es noch einmal.';

  /// Neuanmeldung, neues Gerät (A4).
  static const String csReboundTitle = 'Du bist neu angemeldet';
  static const String csReboundLine1 =
      'Dein Plan, dein Verlauf und deine Check-ups sind noch da.';
  static const String csReboundLine2 =
      'Dein Chat mit Manny bleibt auf dem alten Gerät und wird dort gelöscht.';
  static String csReboundLook(String look) =>
      'Manny sieht so aus wie bei dir zuvor: $look. Du kannst das im Profil '
      'ändern.';
  static const String csUnderstood = 'Verstanden';

  /// Neuanmeldung, altes Gerät (A4).
  static const String csLostOtherTitle =
      'Du bist auf einem anderen Gerät angemeldet';

  /// Der Satz zu nicht gesendeten Einträgen: vom Nutzer freigegeben 2026-12-28.
  static const String csLostOtherText =
      'Die Daten auf diesem Gerät wurden gelöscht, auch dein Chat mit Manny. '
      'Einträge, die du hier ohne Verbindung gemacht hast und die noch nicht '
      'gesendet waren, wurden nicht übertragen. '
      'Um hier weiterzumachen, brauchst du einen neuen Code von deinem Physio.';

  /// „Alles löschen“, aber die Sitzung war schon verloren: Der Server hat die
  /// Löschung nicht bestätigt; Titel und Text vom Nutzer freigegeben 2026-12-28.
  static const String csDetachedTitle = 'Löschen nicht bestätigt';
  static const String csDetachedText =
      'Dieses Gerät ist nicht mehr verbunden, die Daten hier wurden entfernt. '
      'Ob beim Physio-Zugang alles gelöscht ist, konnten wir nicht bestätigen.';
  static const String csLostEndedTitle = 'Dein Zugang wurde beendet';
  static const String csLostEndedText =
      'Die Daten auf diesem Gerät wurden gelöscht. Brauchst du wieder Zugang, '
      'frag deinen Physio nach einem neuen Code.';

  /// Einwilligung `physio_sharing-2` (A3, Wortlaut vom Nutzer freigegeben,
  /// O-3).
  static const String csConsentSees =
      'Damit dein Physio dich begleiten kann, sieht er:';
  static const String csConsent1Head = 'Deinen Verlauf:';
  static const String csConsent1 =
      'erledigte und übersprungene Übungen, bei übersprungenen mit Grund';
  static const String csConsent2Head = 'Deine Check-ups:';
  static const String csConsent2 =
      'Schmerz, Schwellung, Einschränkungen, Wohlbefinden, Motivation und '
      'Stimmung';
  static const String csConsent3Head = 'Deine Fragen';
  static const String csConsent3 = 'an deinen Physio';
  static const String csConsent4Head = 'Warnzeichen,';
  static const String csConsent4 =
      'zum Beispiel bei hohem Schmerz oder starker Schwellung. Auch '
      'Warnzeichen aus deinem Chat mit Manny, bis hin zu Hinweisen auf eine '
      'Krise. Dazu sieht er nur Stufe und Zeitpunkt, keinen Text aus dem Chat.';
  static const String csConsent5Head = 'Eine Meldung zur Stimmung:';
  static const String csConsent5 =
      'War sie an 5 Tagen mit Check-up hintereinander sehr schlecht (die zwei '
      'schlechtesten Smileys), bekommt er eine Meldung, an jedem weiteren Tag '
      'wieder. Details sieht er nicht. Ein Tag ohne Check-up beendet die '
      'Zählung; bei einer neuen Verletzung beginnt sie neu. Die App zeigt dir '
      'diese Meldung nicht an.';
  static const String csConsentNeverHead = 'Das sieht er nie';
  static const String csConsentNever =
      'Deinen Chat mit Manny. Er bleibt privat.';
  static const String csConsentRightHead = 'Dein Recht auf Löschung';
  static const String csConsentRight =
      'Du kannst alles jederzeit löschen (Profil, Deine Daten). Dann nimmst '
      'du auch deine Einwilligung zurück.';
  static const String csConsentAgree = 'Ich bin einverstanden';
  static const String csConsentDecline = 'Nicht einverstanden';
  static const String csConsentSending = 'Wird gesendet';
  static const String csConsentError =
      'Das hat nicht geklappt. Versuch es noch einmal.';
  static const String csConsentOffline =
      'Ohne Verbindung geht das nicht. Verbinde dich und versuche es noch '
      'einmal.';
  static const String csDeclineTitle = 'Ohne Einwilligung geht es nicht weiter';
  static const String csDeclineText =
      'Ohne deine Einwilligung kann die App nicht genutzt werden. Du kannst '
      'deinen Zugang löschen oder zur Einwilligung zurückgehen.';
  static const String csDeclineDelete = 'Zugang löschen';
  static const String csDeclineBack = 'Zurück';

  /// Löschen mit Backend (A11, V2-99, V2-100).
  static const String deleteTextBackend =
      'Dein Konto, dein Verlauf, deine Check-ups, deine Fragen und deine '
      'eigenen Termine werden gelöscht, auf diesem Gerät und bei deinem '
      'Physio-Zugang. Was dein Physio selbst eingetragen hat (Plan, Akte, '
      'Notizen), bleibt in der Praxis, ohne Verbindung zu dir. Das lässt sich '
      'nicht rückgängig machen. Danach startest du neu.';
  static const String deleteErrorUnclear =
      'Wir konnten nicht bestätigen, ob alles gelöscht wurde. Prüfe deine '
      'Verbindung und versuche es noch einmal.';
  static const String deleteErrorLocal =
      'Auf dem Server ist alles gelöscht. Auf diesem Gerät konnte nicht alles '
      'entfernt werden. Versuch es nochmal.';

  /// Wie [deleteErrorLocal], aber ohne Bestätigung des Servers; vom Nutzer
  /// freigegeben 2026-12-28.
  static const String deleteErrorDetachedLocal =
      'Dieses Gerät ist nicht mehr verbunden, aber es konnte nicht alles '
      'entfernt werden. Versuch es nochmal.';
  static const String deleteErrorOffline =
      'Ohne Verbindung kannst du nichts löschen. Verbinde dich und versuche '
      'es noch einmal.';
  static const String deleteClose = 'Schließen';

  /// Status-Chips (Ergänzung 2, 1.4): immer Symbol und Wort.
  static const String statusSending = 'Wird gesendet';
  static const String statusWaiting = 'Wartet auf Verbindung';
  static const String statusSent = 'Gesendet';
  static const String statusNotSent = 'Nicht gesendet';
  static const String statusOpen = 'offen';
  static const String statusDiscussed = 'besprochen';

  /// Hinweise nach dem Neustart des Onboardings (Snackbar, 4 s, A-34).
  static const String dataDeleted = 'Alle Daten sind gelöscht';
  static const String dataUnreadable =
      'Deine gespeicherten Daten waren nicht lesbar. Du startest neu.';

  /// Tageswechsel auf Heute (Ergänzung 1, 3.4): Snackbar und Ansage.
  static const String newDaySnackbar = 'Neuer Tag, neues Programm';
  static const String newDayAnnouncement =
      'Neuer Tag. Dein Programm für heute ist neu.';

  // -------------------------------------------------------------------------
  // Heute (Brief 6.3, Ergänzung 1 und 2, U3b)
  // -------------------------------------------------------------------------
  /// Titel von Heute ohne Namen; das Datum steht im Untertitel (Brief v3 12.1).
  static const String todayTitle = 'Heute';

  /// Fehlerzustand des Tabs Heute (Brief 6.3: „Text plus Nochmal versuchen“;
  /// Wortlaut analog zum Pfad, Annahme bis zur Klärung mit dem ui-designer).
  static const String todayLoadError =
      'Dein Programm konnte nicht geladen werden.';

  static const String cancel = 'Abbrechen';

  /// Zeitwahl (Spec 2): sichtbar „20 Min“, vorgelesen „20 Minuten“.
  static const String timeChoiceGroup = 'Trainingszeit';
  static String timeChoiceText(int minutes) => '$minutes Min';

  static const String appointmentsHeading = 'Termine';
  static const String noAppointments = 'Heute keine Termine';

  static const String categoryExercise = 'Übung';
  static const String exerciseSwap = 'Tauschen';
  static const String exerciseRemove = 'Entfernen';

  /// Hinweis im Detail einer abgehakten Übung (weder Tauschen noch Entfernen)
  /// [Vorschlag].
  static const String exerciseCheckedHint =
      'Zum Tauschen oder Entfernen erst den Haken zurücknehmen';
  static String exerciseSwapLabel(String name) => '$name tauschen';
  static String exerciseRemoveLabel(String name) => '$name entfernen';

  /// „3 × 12 Wdh. · 6 Min“
  static String exerciseMeta(String reps, int minutes) =>
      '$reps · $minutes\u00A0Min';

  /// Vorlesetext der Wiederholungen: „3 × 12 Wdh.“ wird „3 mal 12
  /// Wiederholungen“, „3 × 30 Sek.“ wird „3 mal 30 Sekunden“.
  static String repsSpoken(String reps) => reps
      .replaceAll(' × ', ' mal ')
      .replaceAll('Wdh.', 'Wiederholungen')
      .replaceAll('Sek.', 'Sekunden');

  /// „Übung, Kniebeuge am Stuhl, 3 mal 12 Wiederholungen, 6 Minuten“
  static String exerciseLabel(String name, String reps, int minutes) =>
      '$categoryExercise, $name, ${repsSpoken(reps)}, '
      '${minutes == 1 ? '1 Minute' : '$minutes Minuten'}';

  static const String emptyExercises = 'Heute noch nichts geplant';
  static const String customAdd = 'Eigene Übung';
  static const String customAddLabel = 'Eigene Übung hinzufügen';

  static const String trainingDone = 'Heute erledigt';

  /// Trainings-Sheet „Wie willst du trainieren?“ (Brief 6.3, Spec 2).
  static const String trainingSheetTitle = 'Wie willst du trainieren?';
  static const String modeManual = 'Manuell';
  static const String modeManualHint = 'Ich trainiere selbst und trage es ein';
  static const String modePassive = 'Passiv';
  static const String modeActive = 'Aktiv';
  static const String modeSoon = 'Folgt';
  static String modeDisabledLabel(String title) =>
      '$title, folgt, noch nicht verfügbar';

  /// Hauptbutton auf Heute. Solange nur der Modus „Manuell“ geht, heißt er, was
  /// er tut: das Training eintragen (öffnet das Sheet zur Bestätigung).
  static const String trainingLog = 'Training eintragen';

  /// Bestätigung im Sheet (anderer Wortlaut als der Hauptbutton, damit beide
  /// nicht dasselbe heißen).
  static const String trainingSheetConfirm = 'Eintragen';

  /// Snackbars mit Rückgängig (Ergänzung 1, 3.3; Brief 6.3).
  static const String loggedSnackbar = 'Eingetragen';
  static const String removedSnackbar = 'Entfernt';
  static const String undo = 'Rückgängig';
  static const String undoLoggedLabel = 'Eintrag rückgängig machen';
  static const String undoRemovedLabel = 'Entfernen rückgängig machen';
  static const String loggedUndoneAnnouncement = 'Eintrag zurückgenommen.';

  /// Dialog „Eigene Übung“ (Brief 6.3, Plan 9 B-4).
  static const String customDialogTitle = 'Eigene Übung';
  static const String customNameLabel = 'Name';
  static const String customRepsLabel = 'Wiederholungen';
  static const String customMinutesLabel = 'Dauer in Minuten';
  static const String customAddButton = 'Hinzufügen';

  // -------------------------------------------------------------------------
  // Onboarding (Brief 6.1)
  // -------------------------------------------------------------------------
  static const String moreToAdd = 'Noch etwas hinzufügen?';
  static const String next = 'Weiter';
  static const String consentAccept = 'Verstanden, weiter';
  static const String nameLabel = 'Dein Name';

  /// Datenschutz, Schritt 2 (Platzhalter, vor Echtbetrieb juristisch
  /// zu ersetzen, Brief 6.0).
  static const String consentStoredLabel = 'Was gespeichert wird';
  static const String consentStoredText =
      'Dein Name, deine Verletzung, das Datum und dein Fortschritt. '
      'Alles bleibt auf diesem Gerät.';
  static const String consentDurationLabel = 'Wie lange';
  static const String consentDurationText =
      'Bis du es löschst oder die App entfernst.';
  static const String consentRightLabel = 'Dein Recht auf Löschung';
  static const String consentRightText =
      'Du kannst alles jederzeit löschen. Dann nimmst du auch deine '
      'Einwilligung zurück.';
  static const String consentPlaceholderNote =
      'Platzhaltertext. Er wird vor dem echten Einsatz ersetzt.';
  static const String privacyLink = 'Datenschutzerklärung lesen';
  static const String privacyTitle = 'Datenschutzerklärung';
  static const String privacyPlaceholderBody =
      'Platzhalter. Hier steht später die Datenschutzerklärung.';

  // Verletzungstyp, Schritt 3.
  static const String injuryAcl = 'Kreuzbandriss (ACL)';
  static const String injuryAnkle = 'Bänderriss Sprunggelenk';
  static const String injuryMuscle = 'Muskelfaserriss';
  static const String injuryOther = 'Anderes / selbst eingeben';
  static const String injuryOtherLabel = 'Was ist passiert?';

  // -------------------------------------------------------------------------
  // L1 / F2-R3: Leiste mit vier Zielen, Pfad-Kopf, Chats, Profil, Darstellung
  // -------------------------------------------------------------------------
  static const String navChats = 'Chats';
  static const String navProfile = 'Profil';

  // Chats (Brief 7.7). Alle weiteren Zeilen sind Beispieldaten.
  static const String chatsTitle = 'Chats';
  static const String chatsExampleLabel = 'Beispieldaten';
  static const String chatsPinned = 'Angeheftet';

  /// Manny-Zeile: „Manny, dein Reha-Begleiter, angeheftet. Öffnet den Chat.“
  static const String chatsMannyRowLabel =
      'Manny, dein Reha-Begleiter, angeheftet. Öffnet den Chat.';

  // Profil (Brief 7.6).
  static String profileSubtitle(String injury, int phase, int week) =>
      '$injury · Phase $phase · Woche $week';
  static String profileSubtitleNoInjury(int phase, int week) =>
      'Phase $phase · Woche $week';
  static const String profileTileStreak = 'Streak';
  static const String profileTileDays = 'Trainingstage';
  static const String profileTileFreezes = 'Freezes';

  /// Screenreader der Streak-Zelle: „Streak, 12 Tage“ (Brief 4).
  static String profileStreakLabel(int n) =>
      n == 1 ? 'Streak, 1 Tag' : 'Streak, $n Tage';

  /// Screenreader-Label einer Kachel: „Streak: 12“.
  static String profileTileLabel(String title, int value) => '$title: $value';
  static const String profileListLabel = 'Einstellungen';
  static const String profileRowData = 'Deine Daten';
  static const String profileRowLook = 'Manny-Look';
  static const String profileRowDisplay = 'Darstellung';
  static const String profileRowHelp = 'Hilfe und Datenschutz';

  /// Zeile mit Wert: „Manny-Look, Mit Brille“.
  static String profileRowLabel(String title, String? value) =>
      value == null ? title : '$title, $value';

  // Sheet „Manny-Look“ (Ergänzung 1, 6b).
  static const String lookSheetTitle = 'Manny-Look';
  static const String lookSheetHint = 'Gilt für die ganze App';
  static const String done = 'Fertig';

  // Darstellung (Brief 3.1, 3.2, 3.5, 7.6).
  static const String displayTitle = 'Darstellung';
  static const String displayWorldLabel = 'Himmel';
  static const String displayWorldHint =
      'Automatisch folgt der Tageszeit. Du kannst auch einen festen Himmel wählen.';
  static const String worldAutomatic = 'Automatisch';
  static const String worldMorning = 'Morgen';
  static const String worldMidday = 'Mittag';
  static const String worldEvening = 'Abend';
  static const String worldNight = 'Nacht';
  static const String displayThemeLabel = 'Thema';
  static const String displayThemeHint = 'Folgt deinem Gerät oder deiner Wahl';
  static const String themeSystem = 'System';
  static const String themeLight = 'Hell';
  static const String themeDark = 'Dunkel';
  static const String displaySound = 'Ton';
  static const String displaySoundHint =
      'Gilt für Timer und Pausen im Training. Alles steht auch auf dem Bildschirm.';
  static const String displayVibration = 'Vibration';
  static const String displayVibrationHint =
      'Gilt für Timer und Pausen im Training.';
  static const String switchOn = 'An';
  static const String switchOff = 'Aus';

  static String displaySwitchLabel(String title, bool on) =>
      '$title, ${on ? switchOn : switchOff}';

  // -------------------------------------------------------------------------
  // Redesign v3 (Brief v3 12.3, E-V3-2, E-V3-4): neue Texte. Verwendung folgt
  // in den Screen-Paketen V3-2 bis V3-7 und in L3 bis L5.
  // -------------------------------------------------------------------------

  // Darstellung (5.2)
  static const String displayThemeSection = 'Thema';
  static const String displayTodayView = 'Heute-Ansicht';
  static const String todayViewBoard = 'Anzeigetafel';
  static const String todayViewCards = 'Kartenstapel';
  static const String displayPathView = 'Pfad-Ansicht';
  static const String pathViewIceberg = 'Eisberg';
  static const String pathViewSchedule = 'Spielplan';
  static const String displaySkySection = 'Himmel im Eisberg';
  static const String displaySoundVibration = 'Ton und Vibration';
  static const String selected = 'Ausgewählt';

  /// Beispielzahl in der Mini-Vorschau der Anzeigetafel (Dekoration, vom
  /// Screenreader ausgeblendet).
  static const String displayPreviewBoard = '12 · 2';

  /// Auswahl-Sheet „Himmel“: Gruppenlabel für den Screenreader.
  static const String skySheetGroup = 'Himmel im Eisberg';

  // Anzeigetafel (7.2, E-V3-2)
  static const String statStreak = 'Streak';
  static const String unitDays = 'Tage';
  static const String statWeekGoal = 'Wochenziel';
  static String ofN(int n) => 'von $n';
  static const String statRts = 'Return to Sport';
  static const String unitWeeks = 'Wochen';
  static const String rtsThisWeek = 'diese Woche';

  /// Screenreader der Tafel: „Streak, 12 Tage. Wochenziel, 2 von 4 Trainings.
  /// Heute Trainingstag 3, danach das Ziel-Training. Return to Sport in 7
  /// Wochen.“
  static String boardLabel(
    int streak,
    int done,
    int total,
    String unit,
    String next,
    int weeks,
  ) =>
      'Streak, $streak Tage. Wochenziel, $done von $total Trainings. '
      'Heute $unit, danach $next. Return to Sport in $weeks Wochen.';

  /// Name der heutigen Einheit (`unitTrainingDay`, `unitPhaseEnd` und
  /// `unitBoss` stehen oben).
  static const String unitGoalTraining = 'Ziel-Training';

  /// „Wochenziel · 2 von 4 Trainings“
  static String weekGoalCount(int done, int total) =>
      'Wochenziel · $done von $total Trainings';

  /// Einheit in der Tafelzelle („von 4“ steht darüber).
  static const String unitsWord = 'Trainings';

  /// „Als Nächstes: Ziel-Training“
  static String nextUnit(String unit) => 'Als Nächstes: $unit';
  static const String goalTrainingHint =
      'Das Ziel-Training ist das vierte Training der Woche. '
      'Danach ist das Wochenziel geschafft.';
  static const String bossDone = 'Return to Sport geschafft';

  // Eisberg je Phase (7.6, E-V3-4)
  static String icebergPhaseTab(int n) => 'Phase $n';
  static const String icebergGoalTab = 'Ziel';

  /// „Phase 2, aktuell, Reiter 2 von 4“; [status]: geschafft, aktuell,
  /// gesperrt.
  static String phaseTabLabel(int n, String status, int i, int total) =>
      'Phase $n, $status, Reiter $i von $total';
  static const String phaseTabDone = 'geschafft';

  /// Zustandswörter eines Reiters vor der aktiven Phase (E-V3-7, Abschnitt 5).
  static const String phaseTabSkipped = 'ausgelassen';
  static const String phaseTabPartial = 'teilweise erledigt';

  /// Ergebnis einer Phase vor der aktiven (Karte, Label, Phasenzeile).
  static String phaseSkipped(int n) => 'Phase $n ausgelassen';
  static String phasePartial(int n) => 'Phase $n teilweise erledigt';

  /// Zustand des Phasen-Abschlusses in der Phasenzeile (Spielplan, 3.6).
  static const String phaseEndDone = 'Abschluss erledigt';
  static const String phaseEndSkipped = 'Abschluss ausgelassen';

  /// Zeile der Karte unten bei ausgelassener oder teilweiser Phase.
  static const String skippedCardLine =
      'Das ist okay. Mach mit der aktuellen Einheit weiter.';

  /// Hinweisblasen auf Ausgelassenes (E-V3-7, Abschnitt 5).
  static const String hintSkippedDay =
      'Diesen Tag hast du ausgelassen. Das ist okay. '
      'Mach mit der aktuellen Einheit weiter.';
  static const String hintSkippedWeek =
      'Diese Woche hast du ausgelassen. Das ist okay. '
      'Mach mit der aktuellen Einheit weiter.';
  static const String hintSkippedPhase =
      'Diese Phase hast du ausgelassen. Das ist okay. '
      'Mach mit der aktuellen Einheit weiter.';
  static const String hintPartialPhase =
      'Diese Phase hast du nur teilweise erledigt. Das ist okay. '
      'Mach mit der aktuellen Einheit weiter.';

  /// „2 von 3 Phasen geschafft“ (Ziel-Karte, wenn nicht alle Phasen geschafft
  /// sind).
  static String phasesDoneOf(int n, int m) => '$n von $m Phasen geschafft';
  static String phaseEndAfterWeek(int n) => 'nach Woche $n';
  static const String toCurrentPhase = 'Zur aktuellen Phase';
  static String phaseDoneWeeks(int n, int w) =>
      'Phase $n geschafft · $w Wochen';
  static String phaseComesInWeek(int n, int w) =>
      'Phase $n · kommt in Woche $w';
  static const String rtsLastTraining = 'Heute · dein letztes Training im Plan';
  static String allPhasesDone(int n) => 'Alle $n Phasen geschafft';
  static String phaseTooLongHint(int w) =>
      'Diese Phase hat $w Wochen. Du siehst sie als Spielplan.';

  /// „Woche 5, aktuell, 2 von 4 Trainings“
  static String nodeWeekProgress(int week, int done, int total) =>
      'Woche $week, aktuell, $done von $total Trainings';

  // Check-up (7.2, L5)
  static const String checkupCount = '6 kurze Fragen';
  static const String checkupSkip = 'Heute nicht';
  static const String checkupGo = 'Los';
  static const String checkupDone = 'Check-up erledigt';

  // Übungen (7.2, 7.3)
  static String openExercises(int n) =>
      n == 1 ? '1\u00A0Übung\u00A0offen' : '$n\u00A0Übungen\u00A0offen';
  static const String finishedToday = 'Fertig für heute';
  static const String allExercises = 'Alle Übungen';
  static String exerciseOfN(int i, int n) => 'Übung\u00A0$i\u00A0von\u00A0$n';
  static const String nextUp = 'als Nächstes';
  static const String prevExercise = 'Vorige';
  static const String nextExercise = 'Nächste';
  static const String prevExerciseOff = 'Vorige, nicht verfügbar';
  static const String nextExerciseOff = 'Nächste, nicht verfügbar';

  // Spielplan (7.5)
  static const String tableWeek = 'Woche';
  static String tableDay(int n) => 'Tag $n';
  static const String tableGoal = 'Ziel';
  static String dayToday(int n) => 'Tag $n heute';
  static String phaseDone(int n) => 'Phase $n geschafft';

  /// Wort „heute“ am Start-Dreieck (Phasen-Abschluss, Return to Sport) und
  /// Kennzeichnung des heutigen Ziel-Trainings (7.1a, V3-5).
  static const String todayWord = 'heute';
  static const String goalToday = 'Ziel heute';

  /// Status einer ausgelassenen Einheit (Phasenpfad, Brief 4 `DayBox`).
  static const String statusSkipped = 'ausgelassen';

  /// Status einer Woche mit erledigten und ausgelassenen Einheiten (E-V3-7,
  /// 3.6).
  static const String statusPartial = 'teilweise';

  /// „Woche 5, erledigt“; [status] kommt aus `statusDone` und Verwandten.
  static String nodeLabel(int week, String status) => 'Woche $week, $status';

  // Abschluss und Session (7.7, 7.8)
  static const String start = 'Starten';
  static const String doneTitle = 'Geschafft';
  static const String weekGoalDone = 'Wochenziel geschafft';
  static const String toCheckup = 'Weiter zum Check-up';
  static const String later = 'Später';
  static const String repUndo = 'Eine Wiederholung zurück';

  // Bewertung mit Linien-Gesichtern (4)
  static const String rating1 = 'sehr schlecht';
  static const String rating2 = 'schlecht';
  static const String rating3 = 'okay';
  static const String rating4 = 'gut';
  static const String rating5 = 'sehr gut';

  /// „gut, 4 von 5, nicht ausgewählt“ bzw. „… ausgewählt“.
  static String ratingLabel(String word, int i, bool selected) =>
      '$word, $i von 5, ${selected ? 'ausgewählt' : 'nicht ausgewählt'}';

  /// „Ausgewählt: gut“
  static String selectedValue(String word) => 'Ausgewählt: $word';

  /// Zusammensetzungen der v3-Basiskomponenten (V3-2): „Titel, Wert“,
  /// „Kategorie · Beispiel“, Termin und Zähler.
  static String labelWithValue(String title, String value) => '$title, $value';
  static String labelWithMeta(String title, String meta) => '$title · $meta';
  static String appointmentRowLabel(String kind, String title, String time) =>
      '$kind, $title, $time';
  static String countLabel(int n) => '$n';

  /// Screenreader von Wahlkarten und Segmenten (V3-2, UI-V3-16): „Anzeigetafel,
  /// ausgewählt, 1 von 2“.
  static String choiceCardLabel(
    String title,
    bool selected,
    int index,
    int total,
  ) =>
      '$title, ${selected ? 'ausgewählt' : 'nicht ausgewählt'}, '
      '$index von $total';

  /// Angeheftet (Chats); vorhanden unter `chatsPinned`.
  static const String pinned = chatsPinned;
  // -------------------------------------------------------------------------
  // Heute (V3-7, Brief 7.1a, 7.2, 7.3, 9)
  // -------------------------------------------------------------------------

  /// Wort in der Tafelzelle Wochenziel nach 4 von 4 (mit Kupferstern).
  static const String goalReachedWord = 'geschafft';

  /// Einheit der Streak-Zelle bei genau einem Tag.
  static const String unitDay = 'Tag';

  /// „2 von 3“ (Zähler über der Übungsliste).
  static String countOfTotal(int a, int b) => '$a von $b';

  /// Teilsätze der Tafel für den Screenreader (Brief 9, E-V3-2).
  static String boardSentenceStreak(int n, bool frozen) =>
      frozen ? 'Streak, $n Tage, $streakFrozenWord.' : 'Streak, $n Tage.';
  static String boardSentenceGoal(int done, int total) =>
      'Wochenziel, $done von $total Trainings.';
  static String boardSentenceToday(String unit, String? next) =>
      next == null ? 'Heute $unit.' : 'Heute $unit, danach $next.';
  static String boardSentenceRts(int weeks) =>
      'Return to Sport in $weeks Wochen.';
  static const String boardSentenceRtsNow = 'Return to Sport diese Woche.';

  /// „Woche 5 von 12.“; [total] sind im Backend-Modus die Gesamtwochen des
  /// Plans (N7), im Demo-Modus gilt 12.
  static String boardSentenceWeek(int week, [int total = 12]) =>
      'Woche $week von $total.';

  /// Teile mit geschütztem Leerzeichen verbinden: Ein Umbruch fällt nur an
  /// „ · “, nie mitten in „7. Oktober“, „Woche 5“ oder „Übung 1 von 4“.
  static String noBreak(String part) => part.replaceAll(' ', '\u00A0');

  /// Untertitel der Anzeigetafel: „Mittwoch, 7. Oktober · Woche 5 · Trainingstag 3“.
  /// Mit [unitOwnLine] (unter 360 dp oder ab 130 % Schrift) steht die Einheit in
  /// einer eigenen Zeile.
  static String todayBoardSubtitle(
    String date,
    int week,
    String? unit, {
    bool unitOwnLine = false,
  }) {
    final String head = labelWithMeta(noBreak(date), noBreak(weekTitle(week)));
    if (unit == null) return head;
    return unitOwnLine
        ? '$head\n${noBreak(unit)}'
        : labelWithMeta(head, noBreak(unit));
  }

  /// Zeile über dem Namen der Übungskarte: „Trainingstag 3 · Übung 2 von 3“;
  /// mit [unitOwnLine] steht die Einheit in einer eigenen Zeile.
  static String cardKicker(
    String? unit,
    int i,
    int n, {
    bool unitOwnLine = false,
  }) {
    final String of = noBreak(exerciseOfN(i, n));
    if (unit == null) return of;
    return unitOwnLine
        ? '${noBreak(unit)}\n$of'
        : labelWithMeta(noBreak(unit), of);
  }

  /// „ca. 20 Min“ auf der Übungskarte.
  static String approxMinutes(int minutes) => 'ca. $minutes Min';

  /// Screenreader der Übungszeile mit Zusatz „als Nächstes“.
  static String exerciseRowLabel(
    String base, {
    bool done = false,
    bool next = false,
  }) {
    String out = base;
    if (done) out = labelWithValue(out, statusDone);
    if (next) out = labelWithValue(out, nextUp);
    return out;
  }

  /// Manny auf Heute: Tipp öffnet den Chat (Brief 6).
  static const String mannyOpensChat = 'Manny, dein Begleiter. Öffnet den Chat';

  /// Hinweis für den Screenreader an Zeile und Karte (Übungsdetail).
  static const String exerciseOpensDetail = 'Öffnet die Details';

  /// Gruppenlabel der Übungsliste für den Screenreader.
  static const String exerciseListGroup = 'Übungen von heute';

  // -------------------------------------------------------------------------
  // V3-6 Eisberg je Phase (Brief 7.6, E-V3-4): Zusammensetzungen, die die
  // Texte aus 12.3 nicht abdecken.
  // -------------------------------------------------------------------------

  /// Reiter „Ziel“ für den Screenreader: „Ziel, gesperrt, Reiter 4 von 4“
  /// (Gegenstück zu `phaseTabLabel`).
  static String goalTabLabel(String status, int i, int total) =>
      '$icebergGoalTab, $status, Reiter $i von $total';

  /// Karte unten im aktuellen Reiter: „Woche 5 · Wochenziel 2 von 4“.
  static String icebergWeekLine(int week, int done, int total) =>
      'Woche $week · Wochenziel $done von $total';

  /// Untertitel der Karte Return to Sport im Reiter „Ziel“, solange gesperrt:
  /// „Nach Phase 3“ (E-V3-4).
  static String rtsAfterPhase(int n) => 'Nach Phase $n';

  // -------------------------------------------------------------------------
  // Akte „Mein Plan und meine Verletzung“ (F2-4b3, Plan A7/A8/A9, Brief v3
  // 7.12); alle Wörter [Vorschlag] bis zur Freigabe durch den Nutzer.
  // -------------------------------------------------------------------------
  /// Titel der Seite und Beschriftung der Profil-Zeile [Vorschlag].
  static const String recordTitle = 'Mein Plan und meine Verletzung';

  /// Kartenüberschriften (Ebene 2) [Vorschlag].
  static const String recordCardPlan = 'Verletzung und Plan';
  static const String recordCardTreaters = 'Behandler';
  static const String recordCardAppointments = 'Termine';
  static const String recordCardHistory = 'Krankengeschichte';

  /// Marke der aktuellen Phase im Plan-Überblick (neben dem Symbol) [Vorschlag].
  static const String recordCurrent = 'aktuell';

  /// „Zuletzt von deinem Physio geändert: 3. September 2026“ [Vorschlag].
  static String recordPlanUpdated(String date) =>
      'Zuletzt von deinem Physio geändert: $date';

  /// Plan-Überblick: „1 Woche“ / „4 Wochen“, „1 Übung“ / „6 Übungen“
  /// [Vorschlag].
  static String recordWeeks(int n) => n == 1 ? '1 Woche' : '$n Wochen';
  static String recordExercises(int n) => n == 1 ? '1 Übung' : '$n Übungen';

  /// Leerzustände der Karten [Vorschlag].
  static const String recordNoInjury = 'Noch keine Verletzung eingetragen.';
  static const String recordPlanPendingBody =
      'Sobald dein Physio den Plan fertig hat, steht er hier.';
  static const String recordNoTreaters = 'Noch kein Behandler eingetragen.';
  static const String recordNoAppointments = 'Noch keine Termine.';
  static const String recordNoHistory =
      'Dein Physio hat noch nichts eingetragen.';

  /// Fehlerzustand ohne Zwischenspeicher [Vorschlag].
  static const String recordLoadError =
      'Deine Akte konnte nicht geladen werden.';

  /// Herkunft von Einträgen [Vorschlag].
  static const String recordReadOnlyFromPhysio = 'Von deinem Physio, nur lesen';
  static const String recordFromYou = 'Von dir';

  /// Gruppen der Terminliste (Ebene 3) [Vorschlag].
  static const String recordUpcoming = 'Kommende';
  static const String recordPast = 'Vergangene';

  /// Krankengeschichte: Art als Wort, sonst der gespeicherte Text [Vorschlag].
  static const String historyKindOp = 'OP';
  static const String historyKindFinding = 'Befund';
  static const String historyKindAccident = 'Unfall';
  static const String historyNoDate = 'ohne Datum';

  /// Termin hinzufügen, Sheet, Felder und Fehlerhinweise [Vorschlag].
  static const String appointmentAdd = 'Termin hinzufügen';
  static const String appointmentSheetNew = 'Neuer Termin';
  static const String appointmentSheetEdit = 'Termin bearbeiten';
  static const String appointmentFieldTitle = 'Titel';
  static const String appointmentFieldDate = 'Datum';
  static const String appointmentFieldTime = 'Uhrzeit';
  static const String appointmentFieldLocation = 'Ort (freiwillig)';

  /// Platzhalter des Uhrzeit-Feldes [Vorschlag].
  static const String appointmentTimePlaceholder = 'Uhrzeit wählen';
  static const String appointmentErrorTitle = 'Titel fehlt';
  static const String appointmentErrorDate = 'Datum fehlt';
  static const String appointmentErrorTime = 'Uhrzeit fehlt';
  static const String appointmentSave = 'Speichern';

  /// Löschen: Knopf im Sheet, Titel und Text des Dialogs [Vorschlag].
  static const String appointmentDelete = 'Termin löschen';
  static const String appointmentDeleteTitle = 'Termin löschen?';
  static const String appointmentDeleteBody =
      'Der Termin wird aus deiner Akte entfernt. Das lässt sich nicht '
      'rückgängig machen.';

  /// Rückmeldungen: Snackbar ohne Punkt (Brief 8), Ansage mit Punkt
  /// [Vorschlag].
  static const String appointmentSavedSnackbar = 'Termin gespeichert';
  static const String appointmentDeletedSnackbar = 'Termin gelöscht';
  static const String appointmentSavedAnnouncement = 'Termin gespeichert.';
  static const String appointmentDeletedAnnouncement = 'Termin gelöscht.';

  /// Label des Bearbeiten-Knopfs: „Bearbeiten: Kontrolle“ [Vorschlag].
  static String appointmentEditLabel(String title) => 'Bearbeiten: $title';

  /// Datum eines Termins: „Mi, 14. Okt.“; mit Uhrzeit „Mi, 14. Okt., 14:30“
  /// [Vorschlag].
  static String appointmentDate(String weekday, int day, String month) =>
      '$weekday, $day. $month';

  /// Screenreader-Label einer Termin-Zeile: „Termin, Physio, Kontrolle,
  /// Mi, 14. Okt., 14:30 Uhr, von deinem Physio, nur lesen“; eigene: „Termin,
  /// Zahnarzt, Fr, 9. Okt., 14:30 Uhr, von dir“ (bei Wartenden „…, Wartet auf
  /// Verbindung“) [Vorschlag].
  static String recordAppointmentLabel({
    required String category,
    required String title,
    required String date,
    required String time,
    required bool fromPhysio,
    String? status,
  }) {
    final String origin = fromPhysio
        ? 'von deinem Physio, nur lesen'
        : 'von dir';
    // Eigene Termine tragen die Kategorie „Termin“: nicht doppelt ansagen.
    final String head = category == categoryAppointment
        ? 'Termin, $title'
        : 'Termin, $category, $title';
    return '$head, $date, $time Uhr, $origin'
        '${status == null ? '' : ', $status'}';
  }

  /// Screenreader-Label einer Phase im Plan-Überblick: „Phase, Aufbau,
  /// 4 Wochen, 6 Übungen, aktuell“ [Vorschlag].
  static String recordPhaseLabel({
    required String title,
    required int weeks,
    required int exercises,
    required bool current,
  }) =>
      'Phase, $title, ${recordWeeks(weeks)}, ${recordExercises(exercises)}'
      '${current ? ', $recordCurrent' : ''}';

  /// Screenreader-Label eines Behandlers: „Behandler, Dr. Muster, Physio,
  /// 0711 123456“ [Vorschlag].
  static String recordTreaterLabel({
    required String name,
    required String role,
    required List<String> contact,
  }) => 'Behandler, $name, $role${contact.map((String c) => ', $c').join()}';

  /// Screenreader-Label eines Eintrags der Krankengeschichte: „Krankengeschichte,
  /// Befund, Kniegelenk, 8. September 2026, Notiz, von deinem Physio, nur
  /// lesen“ [Vorschlag].
  static String recordHistoryLabel({
    required String kind,
    required String title,
    required String date,
    String? note,
  }) =>
      '$recordCardHistory, $kind, $title, $date'
      '${note == null ? '' : ', $note'}, von deinem Physio, nur lesen';

  // -------------------------------------------------------------------------
  // Training / geführte Session (Brief E-V3-8, Abschnitt 12)
  // -------------------------------------------------------------------------
  static const String trainingStart = 'Training starten';
  static const String resumeTraining = 'Training fortsetzen';
  static String resumeTrainingLabel(String meta) =>
      '$resumeTraining, $meta, pausiert';
  static const String sessionRouteLabel = 'Training';
  static const String sessionTotalTime = 'Gesamtzeit';
  static String sessionTotalLabel(int minutes) =>
      minutes == 1 ? 'Gesamtzeit, 1 Minute' : 'Gesamtzeit, $minutes Minuten';
  static String exerciseHeading(int i, int n, String name) =>
      'Übung $i von $n, $name';
  static String setOfN(int n, int m) => 'Satz\u00A0$n\u00A0von\u00A0$m';
  static const String counterKind = 'Wiederholungen';
  static const String timeKind = 'Zeit';
  static const String setsKind = 'Sätze';
  static const String counterFirstHint = 'Tippe auf die Zahl, um zu zählen';
  static const String counterGoal = 'Ziel erreicht';
  static String counterValue(int x, int y) =>
      '$x von $y Wiederholungen, tippen zum Zählen';
  static const String counterUndo = '−1';
  static const String counterUndoLabel = 'Eine Wiederholung zurück';
  static const String setDone = 'Satz fertig';
  static const String setDoneNeedsRep =
      'Zähle zuerst mindestens eine Wiederholung';
  static const String timerStart = 'Start';
  static const String timerReady = 'Bereit';
  static const String timerRunning = 'Läuft';
  static const String timerTenLeft = 'noch 10 Sekunden';
  static const String timerEnded = 'Zeit abgelaufen';
  static const String timerRunningAnn = 'Zeit läuft';
  static const String timerTenLeftAnn = 'Noch 10 Sekunden';
  static String holdRepsPerSet(int n) => '$n Wiederholungen je Satz';
  static const String setsOnlyHint =
      'Wenn der Satz geschafft ist, tippe auf Satz fertig';
  static const String restTitle = 'Satzpause';
  static String restSetDone(int n, int m) => 'Satz $n von $m geschafft';
  static String restNext(int n, int m) => 'Als Nächstes: Satz $n von $m';
  static const String restSkip = 'Satzpause überspringen';
  static String restAnn(int seconds) => 'Satzpause, $seconds Sekunden';
  static const String exerciseDoneTitle = 'Übung geschafft';
  static const String continueNext = 'Weiter';
  static const String pausedTitle = 'Pausiert';
  static const String resume = 'Fortsetzen';
  static const String pausedLine = 'Das Training wartet an dieser Stelle';
  static const String pause = 'Pause';
  static const String skipExercise = 'Überspringen';
  static const String skipExerciseLabel = 'Übung überspringen';
  static const String reportPain = 'Schmerz melden';
  static const String skippedSnack = 'Übung übersprungen';
  static const String abortedSnack = 'Übung abgebrochen';
  static const String endedSnack = 'Training beendet';
  static const String variantChip = 'Leichtere Variante';
  static const String packTitle = 'Du brauchst heute';
  static const String packHint = 'Hake ab, was bereitliegt';
  static String packFor(String names) => 'für $names';
  static const String packGo = 'Los geht’s';
  static const String packSwap = 'Übung tauschen';
  static String packSwapLabel(String material) =>
      'Übung tauschen, weil $material fehlt';
  static const String packNoSwap = 'Keine andere Übung zum Tauschen';
  static String swapRowLabel(String name, String amount, bool enabled) =>
      enabled ? '$name, $amount' : '$name, $amount, $packNoSwap';

  /// Anzeige eines Ortscodes (`kExerciseLocations`) in den Chips der Session.
  static String locationLabel(String code) => switch (code) {
    'home' => 'Zuhause',
    'practice' => 'Praxis',
    'gym' => 'Fitnessstudio',
    _ => code,
  };
  static const String packSwapWhich = 'Welche Übung tauschen?';
  static String packSwapped(String neu, String alt) =>
      'Getauscht: $neu statt $alt';
  static const String packEmptyTitle = 'Kein Material nötig';
  static const String packEmptyLine =
      'Für die Übungen von heute brauchst du nichts.';
  static String packRowLabel(String name, String forNames, bool checked) =>
      '$name, $forNames, ${checked ? 'abgehakt' : 'nicht abgehakt'}';
  static const String endTitle = 'Training beenden?';
  static const String endBodyDone =
      'Was du erledigt hast, bleibt gespeichert. Der Tag bleibt offen und '
      'zählt noch nicht fürs Wochenziel. Du kannst später neu starten oder '
      '„Fertig für heute“ wählen.';
  static const String endBodyNone =
      'Du hast in diesem Training noch nichts erledigt. Der Tag bleibt offen.';
  static const String endConfirm = 'Beenden';
  static const String endContinue = 'Weitermachen';
  static const String painBodyVariant =
      'Du kannst mit einer leichteren Variante weitermachen oder die Übung '
      'abbrechen.';
  static const String painBodyNone = 'Du kannst die Übung abbrechen.';
  static const String painVariant = 'Leichtere Variante';
  static const String painAbort = 'Übung abbrechen';
  static const String painBack = 'Zurück';
  static const String annResumed = 'Weiter geht’s';
  static String annRestEnd(int n, int m) => 'Satzpause vorbei, Satz $n von $m';
  static String annNextExercise(int i, int n, String name) =>
      'Übung $i von $n, $name';
  static String annVariant(String name) => 'Leichtere Variante: $name';
  static const String annGoal = 'Ziel erreicht';
  static const String annPaused = 'Pausiert';
  static const String annDone = 'Übung geschafft';
  // Timer und Zähler im Übungsdetail (F2-5d; Ergänzung 4, Abschnitt 10)
  static const String detailTimer = 'Timer';
  static const String detailCount = 'Mitzählen';
  static const String detailReset = 'Zurücksetzen';
  static const String detailAgain = 'Nochmal';
  static const String detailNotSaved =
      'Nur zum Mitzählen. Gespeichert wird erst, wenn du die Übung abhakst.';
  // -------------------------------------------------------------------------
  // Abschluss und Check-up nach der Einheit (F2-5c2; Ergänzung 4, 6 bis 8)
  // -------------------------------------------------------------------------
  static const String abschlussRouteLabel = 'Abschluss';
  static const String checkupRouteLabel = 'Check-up';
  static const String statTime = 'Zeit';
  static const String unitMin = 'Min';
  static const String statExercises = 'Übungen';

  /// „Trainingstag 3 · Woche 5“; ohne bekannte Einheit nur „Woche 5“.
  static String cuSubtitle(String? unit, int week) =>
      unit == null ? 'Woche $week' : '$unit · Woche $week';

  /// Screenreader der Zellen: „Zeit, 19 Minuten“, „Übungen, 1 von 3“.
  static String statTimeLabel(int minutes) =>
      'Zeit, $minutes ${minutes == 1 ? 'Minute' : 'Minuten'}';
  static String statExercisesLabel(int done, int total) =>
      'Übungen, $done von $total';
  static String abschlussAnnouncement(String subtitle) =>
      '$doneTitle, $subtitle';

  /// Belohnungskarte: „4 von 4 Trainings“.
  static String weekGoalLine(int done, int total) =>
      '$done von $total Trainings';

  static const String checkupQuestion = 'Wie lief’s?';
  static const String cuDetails = 'Details je Übung?';
  static const String cuDetailsOptional = 'Freiwillig';
  static String cuDetailsLabel(bool open) =>
      'Details je Übung, ${open ? 'aufgeklappt' : 'zugeklappt'}, Schaltfläche';
  static const String cuNeedRating = 'Wähle zuerst, wie es lief';
  static const String cuSave = 'Speichern';
  static const String cuSaved = 'Gespeichert';
  static String cuDifficultyGroup(String name) => 'Wie war $name?';
  static const String cuSkipped = 'übersprungen';
  static const String cuWhySkipped = 'Warum übersprungen?';
  static String cuWhySkippedGroup(String name) => 'Warum übersprungen: $name';
  static const String diffEasy = 'leicht';
  static const String diffRight = 'passend';
  static const String diffHard = 'schwer';
  static const String diffPain = 'Schmerz';
  static const String skipTime = 'Zeit';
  static const String skipPain = 'Schmerz';
  static const String skipMaterial = 'Material fehlte';
  static const String skipOther = 'Anderes';
  static const String weightIncreased = 'Gewicht erhöht';

  /// „leicht, 1 von 4, nicht ausgewählt“.
  static String stepLabel(String word, int i, int total, bool selected) =>
      '$word, $i von $total, ${selected ? 'ausgewählt' : 'nicht ausgewählt'}';

  // Heute-Eintrag zur Einheit (Abschnitt 7)
  static const String cuEntryTitle = 'Wie lief dein Training?';
  static const String cuEntryLine = 'Eine Frage zur Einheit';
  static const String cuEntryLabel =
      'Wie lief dein Training? Eine Frage zur Einheit. Los, Schaltfläche';

  // -------------------------------------------------------------------------
  // Tages-Check-up, fester Hinweis, Kürzung bei Schmerz (L5, Ergänzung 5)
  // Herkunft: Brief E-V3-9, Abschnitt 8. „Vorschlag“ = nicht gesondert
  // freigegeben, vom Nutzer mit der Ergänzung übernommen.
  // -------------------------------------------------------------------------

  /// Karte auf Heute (Abschnitt 2).
  static const String dcEntryTitle = 'Wie geht’s dir heute?';
  static String dcEntryProgress(int n) => 'Frage $n von 6';
  static const String dcEntryContinue = 'Weiter';
  static const String dcSkippedSnack = 'Check-up übersprungen';

  /// Gruppe: „Wie geht’s dir heute? 6 kurze Fragen“ [Vorschlag].
  static const String dcEntryLabel = '$dcEntryTitle $checkupCount';
  static const String dcGoLabel = 'Los, Check-up starten';
  static const String dcSkipLabel = 'Heute nicht, Check-up überspringen';

  /// „Weiter, Check-up fortsetzen, Frage 3 von 6“ [Vorschlag].
  static String dcContinueLabel(int n) =>
      'Weiter, Check-up fortsetzen, ${dcEntryProgress(n)}';
  static const String dcUndoSkipLabel = 'Überspringen rückgängig machen';
  static const String dcOfflineLine =
      'Wird gesendet, sobald du wieder online bist.';

  /// Dauerhaft abgelehnte Frage (Nutzerentscheid F2-L5R): ohne
  /// Verbindungszusage.
  static const String askNotSentLine =
      'Diese Frage konnte nicht gesendet werden.';

  /// Sheet (Abschnitt 3).
  static const String dcRouteLabel = dcEntryTitle;
  static const String dcQuestion1 = 'Wie fühlst du dich heute insgesamt?';
  static const String dcQuestion2 = 'Wie stark ist dein Schmerz heute?';
  static const String dcQuestion3 =
      'Wie geschwollen ist die verletzte Stelle heute?';
  static const String dcQuestion4 = 'Wie motiviert bist du heute?';
  static const String dcQuestion5 =
      'Wie sehr schränkt dich die Verletzung heute im Alltag ein?';
  static const String dcQuestion6 = 'Wie ist deine Stimmung heute?';
  static const String dcNext = 'Weiter';
  static const String dcBack = 'Zurück';
  static const String dcFinish = 'Fertig';
  static const String dcNeedAnswer = 'Wähle zuerst eine Antwort';

  /// „Frage 3 von 6. Wie geschwollen ist die verletzte Stelle heute?“
  static String dcQuestionAnnounce(int n, String text) =>
      '${dcEntryProgress(n)}. $text';

  /// Die vier Stufen von Schwellung und Einschränkung (dieselben Wörter).
  static const String dcLevelNone = 'keine';
  static const String dcLevelMild = 'leicht';
  static const String dcLevelMarked = 'deutlich';
  static const String dcLevelSevere = 'stark';

  /// Schmerz-Regler (Abschnitt 3.3).
  static String dcPainValue(int n) => 'Schmerz: $n von 10';
  static const String dcPainNone = 'Schmerz: noch nicht gewählt';
  static const String dcPainLow = 'kein Schmerz';
  static const String dcPainHigh = 'stärkster Schmerz';
  static const String dcPainMinus = 'Schmerz eins weniger';
  static const String dcPainPlus = 'Schmerz eins mehr';

  /// Screenreader des Reglers: „Schmerz, 3 von 10“.
  static String dcPainSemantics(int? n) =>
      n == null ? 'Schmerz, noch nicht gewählt' : 'Schmerz, $n von 10';

  /// Regler für den Screenreader: Name (ohne Wert) und Wert getrennt, dazu
  /// der Wert nach einem Schritt nach oben bzw. unten.
  static const String dcPainName = 'Schmerz';
  static String dcPainValueSpoken(int n) => '$n von 10';

  /// Fester Hinweis (freigegeben 2026-10-14, v2-E2 B4).
  static const String warnTitle = 'Hinweis zu deinen Werten';
  static const String warnBody =
      'Deine Angaben zu Schmerz oder Schwellung sind heute auffällig. '
      'Dein Physio sieht sie in deinem Verlauf. Bist du unsicher oder wird es '
      'schlimmer, sprich ihn an oder such ärztliche Hilfe.';

  /// Ansage des festen Hinweises: Titel und Text, einmal.
  static const String warnAnnouncement = '$warnTitle. $warnBody';

  /// Kürzung (freigegeben 2026-10-14, v2-E2 B5).
  static const String shortTitle = 'Heute etwas kürzer';
  static String shortBody(int n, int m) => n >= m
      // Gerundet gleich: nie „ca. 5 statt 5 Min.“ (F2-L5R R-MINOR 1).
      ? 'Weil dein Schmerz heute höher ist, ist dein Programm kürzer.'
      : 'Weil dein Schmerz heute höher ist, ist dein Programm kürzer: '
            'ca. $n statt $m\u00A0Min.';
  static const String shortChip = 'gekürzt';

  /// „2 × 12 statt 3 × 12“ (Umfang einer gekürzten Übung).
  static String shortAmount(String a, String b) => '$a statt $b';

  /// „Heute gekürzt: 2 statt 3 Sätze. Dein Physio hat 3 geplant.“ Die Form für
  /// Dauer und Wiederholungen ist Vorschlag; ohne [unit] entfällt das Wort.
  static String shortDetail(String a, String b, String unit) {
    final String head =
        'Heute gekürzt: $a statt $b${unit.isEmpty ? '' : ' $unit'}';
    return '${head.endsWith('.') ? head : '$head.'} '
        'Dein Physio hat $b geplant.';
  }

  static const String shortUnitSets = 'Sätze';
  static const String shortUnitReps = 'Wdh.';
  static const String shortUnitSeconds = 'Sek.';
  static const String shortUnitMinutes = 'Min';

  /// Meta einer leichteren Variante [Vorschlag]: „Leichtere Variante statt X“.
  static String shortVariantMeta(String name) => '$variantChip statt $name';

  /// Vorlesetext: „Übung, Kniebeuge, gekürzt, 2 mal 12 statt 3 mal 12, 6
  /// Minuten“.
  static String exerciseLabelShortened(
    String name,
    String shortAmountText,
    int minutes,
  ) =>
      '$categoryExercise, $name, $shortChip, ${repsSpoken(shortAmountText)}, '
      '${minutes == 1 ? '1 Minute' : '$minutes Minuten'}';

  /// Vorlesetext einer leichteren Variante.
  static String exerciseLabelVariant(
    String name,
    String variantMeta,
    int min,
  ) =>
      '$categoryExercise, $name, $variantMeta, '
      '${min == 1 ? '1 Minute' : '$min Minuten'}';

  // -------------------------------------------------------------------------
  // Frage an meinen Physio (L5, Ergänzung 5, Abschnitte 7 und 8)
  // Herkunft: v2-E2 B2/B7; „Vorschlag“ = nicht gesondert freigegeben, mit der
  // Ergänzung übernommen.
  // -------------------------------------------------------------------------

  static const String askTitle = 'Frage an meinen Physio';
  static const String askSubtitle =
      'Kein Chat. Dein Physio liest sie und bespricht sie mit dir.';
  static String askOpenCount(int n) => '$n offen';
  static const String askNoneOpen = 'keine offen';
  static const String askLabel = 'Deine Frage';
  static const String askCannotEdit =
      'Gesendete Fragen lassen sich nicht ändern.';
  static const String askSend = 'Frage senden';

  /// Hinweis am deaktivierten Knopf [Vorschlag].
  static const String askNeedText = 'Schreib zuerst deine Frage';
  static String askCounter(int n, int max) => '$n / $max';
  static String askLeft(int n) => 'noch $n Zeichen';
  static String askTooLong(int n) => 'Zu lang: $n Zeichen zu viel';
  static const String askListTitle = 'Deine Fragen';
  static const String askRefresh = refresh;

  /// Datumszeilen; [d] ist die Kurzform „9. Okt.“.
  static String askSentOn(String d) => 'Gesendet am $d';
  static String askDiscussedOn(String d) => 'besprochen am $d';
  static const String askEmpty =
      'Noch keine Fragen. Schreib auf, was du deinen Physio beim nächsten '
      'Termin fragen möchtest.';
  static const String askLoadError =
      'Deine Fragen konnten nicht geladen werden.';
  static const String askRetry = retry;
  static const String askLoading = 'Deine Fragen werden geladen';

  /// Notfall-Zeile am Frage-Feld: **nicht freigegeben und nicht angezeigt**
  /// (Nutzerentscheid 2026-12-19; der Wortlaut braucht die Freigabe E-17).
  static const String askEmergency =
      'Bei Notfällen oder starken Beschwerden schreib nicht hier, sondern ruf '
      'deinen Physio an oder such ärztliche Hilfe.';
  static const String askSending = 'Frage wird gesendet';
  static const String askDiscussedAnn = 'Eine Frage ist besprochen';

  /// Vorlesetext einer Frage: „Text, Status, Datumszeile“.
  static String askEntryLabel(String text, String status, String? line) =>
      line == null ? '$text, $status' : '$text, $status, $line';
}
