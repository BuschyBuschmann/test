// Texte des Physio-Bereichs (Plan F2-7, Brief E-V3-10, 11; Regel 4 der
// KONVENTIONEN gilt sinngemäß: alle sichtbaren und vorgelesenen Texte des
// Physio-Bereichs stehen hier). Ohne Flutter-Import (Regel 7). Ton wie in der
// Patienten-App: „du“, kurz, ohne „!“ und ohne Emoji.
//
// F2-7b2 legte die Texte des minimalen Einstiegs an; F2-7c1 ergänzt Shell,
// Anmeldung, Konto, Platzhalter, Liste und Patientenseite (Wortlaute aus
// Brief E-V3-10, 11). Mit [Vorschlag] gekennzeichnete Texte stehen nicht im
// Brief und brauchen Freigabe.

import '../logic/physio_warnings.dart' show WarningReason;

abstract final class SP {
  /// Titel im Browser (Brief 2.3).
  static const String appTitle = 'CuraOne Physio';

  /// Dokumenttitel: „Patienten · CuraOne Physio“, „Plan · Jonas Keller ·
  /// CuraOne Physio“ (Brief 2.3 [Vorschlag]).
  static String docTitle(String page, [String? detail]) =>
      detail == null ? '$page · $appTitle' : '$page · $detail · $appTitle';

  // -------------------------------------------------------------------------
  // Ohne Konfiguration (Plan A8, L6-A1) [Vorschlag]
  // -------------------------------------------------------------------------
  static const String notConfiguredTitle = 'Zugang nicht eingerichtet';
  static const String notConfiguredBody =
      'Dieser Bereich ist noch nicht eingerichtet. Wende dich an deine Praxis.';

  /// Screenreader während die gespeicherte Sitzung geprüft wird [Vorschlag].
  static const String restoring = 'Anmeldung wird geprüft';

  // -------------------------------------------------------------------------
  // Navigation (Brief 2, 11)
  // -------------------------------------------------------------------------
  static const String navPatients = 'Patienten';
  static const String navExercises = 'Übungen';
  static const String navChats = 'Chats';
  static const String navAccount = 'Konto';
  static const String navGroupLabel = 'Hauptnavigation';

  /// Zielwechsel, während der Server noch speichert (Snackbar und Ansage).
  static const String navBusy =
      'Es wird gerade gespeichert. Danach kannst du wechseln.';
  static const String skipToContent = 'Zum Inhalt springen';
  static String navCurrent(String label) => '$label, aktuell';

  /// Kopf der Seitenleiste.
  static const String brandName = 'CuraOne';
  static const String brandRole = 'Physio';

  // -------------------------------------------------------------------------
  // Anmeldung (Brief 3)
  // -------------------------------------------------------------------------
  static const String signInTitle = 'Anmelden';
  static const String email = 'E-Mail';
  static const String password = 'Passwort';
  static const String showPassword = 'Passwort anzeigen';
  static const String hidePassword = 'Passwort verbergen';
  static const String signInBusy = 'Anmeldung läuft';

  /// Zusatz für den Screenreader bei laufenden Vorgängen [Vorschlag].
  static const String busyWait = 'bitte warten';
  static const String signInNoRegistration =
      'Dein Konto legt deine Praxis an. Eine Registrierung gibt es hier nicht.';
  static const String emailRequired = 'Gib deine E-Mail-Adresse ein';
  static const String emailInvalid = 'Prüfe die E-Mail-Adresse';
  static const String passwordRequired = 'Gib dein Passwort ein';
  static const String signInInvalidTitle = 'Anmeldung nicht möglich';
  static const String signInInvalidBody =
      'E-Mail oder Passwort stimmen nicht. Prüfe deine Eingaben.';
  static const String signInRateTitle = 'Zu viele Versuche';
  static const String signInRateBody =
      'Warte einen Moment und versuche es dann noch einmal.';
  static const String offlineTitle = 'Keine Verbindung';
  static const String signInOfflineBody =
      'Zum Anmelden brauchst du eine Internetverbindung.';
  static const String sessionExpiredTitle = 'Sitzung abgelaufen';
  static const String sessionExpiredBody = 'Melde dich bitte noch einmal an.';
  static const String notPhysioTitle = 'Kein Physio-Zugang';
  static const String notPhysioBody =
      'Dieses Konto hat keinen Zugang zum Physio-Bereich. '
      'Wende dich an deine Praxis.';

  /// Server, Zeitüberschreitung oder Unbekanntes bei der Anmeldung
  /// [Vorschlag, nicht im Brief].
  static const String signInFailedBody =
      'Die Anmeldung hat nicht geklappt. Versuche es noch einmal.';

  // -------------------------------------------------------------------------
  // Konto (Brief 4)
  // -------------------------------------------------------------------------
  static const String accountTitle = 'Konto';
  static const String name = 'Name';
  static const String practice = 'Praxis';
  static const String signOut = 'Abmelden';
  static const String accountLoadFailed = 'Konto konnte nicht geladen werden';
  static const String accountLoading = 'Konto wird geladen';

  /// Themenumschalter im Konto (Nutzerentscheidung 3) [Vorschlag].
  static const String themeLabel = 'Darstellung';
  static const String themeSystem = 'System';
  static const String themeLight = 'Hell';
  static const String themeDark = 'Dunkel';

  /// Abmelden mit ungespeicherten Änderungen (E-V3-10a Nr. 5).
  static const String signOutUnsavedTitle =
      'Abmelden mit ungespeicherten Änderungen?';
  static const String signOutUnsavedBody =
      'Deine Änderungen sind noch nicht gespeichert. '
      'Beim Abmelden gehen sie verloren.';

  /// „Name, Anna Meyer“ für den Screenreader.
  static String labelWithValue(String label, String value) => '$label, $value';

  // -------------------------------------------------------------------------
  // Verwerfen-Dialog (Brief 9.5, 2.2)
  // -------------------------------------------------------------------------
  static const String discardTitle = 'Änderungen verwerfen?';
  static const String discardPlanBody =
      'Der Plan hat Änderungen, die noch nicht gespeichert sind.';
  static const String discardConfirm = 'Verwerfen';
  static const String keepEditing = 'Weiter bearbeiten';

  // -------------------------------------------------------------------------
  // Platzhalter (Brief 5)
  // -------------------------------------------------------------------------
  static const String chatsPlaceholderTitle = 'Chats kommen später';
  static const String messagesPlaceholderBody =
      'Nachrichten an Patienten sind in dieser Version noch nicht möglich.';
  static const String exercisesPlaceholderTitle =
      'Der Übungs-Baukasten kommt später';
  static const String exercisesPlaceholderBody =
      'Beim Bearbeiten eines Plans kannst du schon Übungen aus dem Katalog '
      'und aus deiner Praxis hinzufügen.';

  // -------------------------------------------------------------------------
  // Liste (Brief 6)
  // -------------------------------------------------------------------------
  static const String listTitle = 'Patienten';
  static const String tabMine = 'Meine Patienten';
  static const String tabPractice = 'Praxis';
  static const String listTabsLabel = 'Liste wählen';
  static const String searchLabel = 'Patient suchen';
  static const String searchHint = 'Name eingeben';
  static const String searchClear = 'Suche leeren';
  static const String refresh = 'Liste aktualisieren';
  static const String newPatient = 'Neuer Patient';
  static const String retry = 'Nochmal versuchen';

  static String patientsWord(int n) => n == 1 ? 'Patient' : 'Patienten';
  static const String withWarningsSuffix = 'mit Warnzeichen';

  // Teile des Untertitels (Zahlen stehen in eigener Schrift).
  static String number(int n) => '$n';
  static String countUnit(int n) => ' ${patientsWord(n)}';
  static const String subtitleSeparator = ' · ';
  static const String warningTail = ' $withWarningsSuffix';

  /// Untertitel als Satz für den Screenreader.
  static String patientCountLabel(int n, int warned) => warned > 0
      ? '$n ${patientsWord(n)} · $warned $withWarningsSuffix'
      : '$n ${patientsWord(n)}';

  static const String noAppointment = 'Noch kein Termin';
  static String lastAppointmentShort(int days) => switch (days) {
    0 => 'heute',
    1 => 'gestern',
    _ => 'vor $days Tagen',
  };
  static String lastAppointmentLine(int days) =>
      'Letzter Termin ${lastAppointmentShort(days)}';

  static String injuryPhase(String injury, int? phase) =>
      phase == null ? '$injury · ohne Phase' : '$injury · Phase $phase';
  static const String noInjury = 'Keine aktive Verletzung';

  static const String mainPhysioYou = 'du';
  static const String noMainPhysio = 'Kein Hauptphysio';

  /// Ersatzwort der Zeile „Hauptphysio“, wenn der Name nicht lädt [Vorschlag].
  static const String mainPhysioUnknown = 'Name nicht verfügbar';
  static String mainPhysioLine(String name) => 'Hauptphysio: $name';

  static const String warningPrefix = 'Warnzeichen: ';
  static const String warningBare = 'Warnzeichen';
  static String warningReason(WarningReason r) => switch (r) {
    WarningReason.painHigh => 'Schmerz hoch',
    WarningReason.painRise => 'Schmerz gestiegen',
    WarningReason.swellingSevere => 'Schwellung stark',
    WarningReason.moodLowStreak => 'Stimmung niedrig',
  };

  /// Gründe, durch Komma getrennt (Marker der Tabelle ohne Präfix).
  static String warningReasons(List<WarningReason> reasons) =>
      reasons.map(warningReason).join(', ');

  /// Marker mit Präfix; ohne bekannten Grund nur das Wort.
  static String warningText(List<WarningReason> reasons) => reasons.isEmpty
      ? warningBare
      : '$warningPrefix${warningReasons(reasons)}';

  static const String statusInvited = 'Eingeladen';
  static const String statusCodeExpired = 'Code abgelaufen';
  static const String statusConnected = 'Verbunden';
  static const String statusAccessDeleted = 'Zugang gelöscht';

  /// Patient wird gelöscht (`deleting`) [Vorschlag].
  static const String statusDeleting = 'Wird gelöscht';

  // Spaltenköpfe (Tabelle ab 1024 dp)
  static const String colPatient = 'Patient';
  static const String colInjuryPhase = 'Verletzung · Phase';
  static const String colLastAppointment = 'Letzter Termin';
  static const String colWarning = 'Warnzeichen';
  static const String colMainPhysio = 'Hauptphysio';

  // Zustände
  static const String listLoading = 'Patienten werden geladen';
  static const String emptyMineTitle = 'Noch keine eigenen Patienten';
  static const String emptyMineBody =
      'Hier stehen die Patienten, bei denen du Hauptphysio bist.';
  static const String viewPractice = 'Praxis ansehen';
  static const String emptyPracticeTitle = 'Noch keine Patienten';
  static const String emptyPracticeBody = 'Lege den ersten Patienten an.';
  static const String noMatchTitle = 'Keine Treffer';
  static String noMatchBody(String query) =>
      'Zu „$query“ gibt es hier keinen Patienten.';
  static String otherTabMatches(int n) =>
      'Im anderen Reiter gibt es $n Treffer.';
  static const String searchInPractice = 'In Praxis suchen';
  static const String searchInMine = 'In Meine Patienten suchen';
  static const String listErrorTitle = 'Patienten konnten nicht geladen werden';
  static const String listOfflineBody = 'Prüfe deine Internetverbindung.';
  static String resultCount(int n) => n == 0 ? noMatchTitle : '$n Treffer';

  // -------------------------------------------------------------------------
  // Neuer Patient (Brief 7.1, 7.2) und Zugangsanzeige (Brief 7.3)
  // -------------------------------------------------------------------------
  static const String newPatientTitle = 'Neuer Patient';
  static const String firstNameLabel = 'Vorname';
  static const String injuryHint = 'z. B. Kreuzband';
  static const String injuryFromTemplate = 'Aus der Vorlage übernommen';
  static const String templateLabel = 'Plan-Vorlage';
  static const String templateNone = 'Keine';
  static const String templateWithout = 'Ohne Vorlage';
  static const String templateEmptyPlan = 'Leerer Plan';
  static const String templateGroupExamples = 'Beispiele von CuraOne';
  static const String templateGroupPractice = 'Deine Praxis';
  static const String exampleChip = 'Beispiel';
  static const String templatesLoading = 'Vorlagen werden geladen';
  static const String templatesFailed = 'Vorlagen konnten nicht geladen werden';

  /// „Kreuzband · 3 Phasen · 14 Übungen“ (ohne Verletzung nur der Rest).
  static String templateSummary(String? injury, int phases, int items) {
    final String counts =
        '$phases\u00A0${phasesWord(phases)}$_sep'
        '$items\u00A0${exercisesWord(items)}';
    final String label = (injury ?? '').trim();
    return label.isEmpty ? counts : '$label$_sep$counts';
  }

  /// Auswahl „n von m“ für den Screenreader.
  static String choicePosition(
    String name,
    String detail,
    int index,
    int total,
  ) => '$name, $detail, ${index + 1} von $total';

  static const String newPatientHint =
      'Gib einen Vornamen und eine Verletzung ein oder wähle eine Vorlage.';
  static const String create = 'Anlegen';
  static const String creating = 'Wird angelegt';
  static const String newPatientFailed = 'Patient konnte nicht angelegt werden';
  static const String inputsKept = 'Deine Eingaben bleiben erhalten.';

  /// Fehlertexte der Felder, wenn „Anlegen“ mit Enter bei ungültiger Eingabe
  /// gesendet wird [Vorschlag, nicht im Brief].
  static const String firstNameRequired = 'Gib einen Vornamen ein';
  static const String injuryOrTemplateRequired =
      'Gib eine Verletzung ein oder wähle eine Vorlage';

  /// „Mehr Angaben“ (Nachname, Datum der Verletzung oder OP; E-V3-10a Nr. 2).
  static const String moreDetails = 'Mehr Angaben';
  static const String referenceDateToday = 'Heute';

  /// „Datum entfernen“: Datum der Verletzung und Datum eines Eintrags der
  /// Krankengeschichte.
  static const String dateClear = 'Datum entfernen';

  static String accessFor(String firstName) => 'Zugang für $firstName';
  static String newCodeFor(String firstName) => 'Neuer Code für $firstName';
  static String accessIntro(String firstName) =>
      '$firstName scannt den QR-Code mit der CuraOne-App oder öffnet den Link.';
  static String qrLabel(String firstName) =>
      'QR-Code für den Zugang von $firstName';
  static const String codeLabel = 'Code';
  static const String linkLabel = 'Link';

  /// Code für den Screenreader: „K 7 M 2 Q Strich 9 X H 4 T“.
  static String codeSpoken(String code) =>
      code.split('').map((String c) => c == '-' ? 'Strich' : c).join(' ');
  static String validUntil(String date) =>
      'Gültig bis $date, einmal einlösbar.';
  static const String share = 'Teilen';
  static const String copyLink = 'Link kopieren';
  static const String linkCopied = 'Link kopiert';

  /// Fehler beim Kopieren [Vorschlag, nicht im Brief].
  static const String linkCopyFailed = 'Link konnte nicht kopiert werden';
  static String shareText(String link) => 'Dein Zugang zu CuraOne: $link';
  static const String done = 'Fertig';
  static const String codeShownOnce =
      'Der Code wird nur jetzt angezeigt. Später kannst du einen neuen Code '
      'erzeugen.';

  // -------------------------------------------------------------------------
  // Patientenseite (Brief 8)
  // -------------------------------------------------------------------------
  static const String rowPlan = 'Plan';
  static const String rowRecord = 'Akte';
  static const String rowMainPhysio = 'Hauptphysio';
  static const String accessHeading = 'Zugang';
  static String backTo(String page) => 'Zurück zu $page';
  static String weekOf(int week) => 'Woche\u00A0$week';

  /// Trenner „·“ hängt per geschütztem Leerzeichen am Vorgänger: Er steht am
  /// Zeilenende, nie am Anfang der nächsten Zeile; Zahl und Wort bleiben
  /// beisammen.
  static const String _sep = '\u00A0· ';

  /// „Kreuzband · Woche 5 · Phase 2“.
  static String injuryWeekPhase(String injury, int? week, int? phase) {
    final StringBuffer b = StringBuffer(injury);
    if (week != null) b.write('$_sep${weekOf(week)}');
    b.write(phase == null ? '${_sep}ohne Phase' : '${_sep}Phase\u00A0$phase');
    return b.toString();
  }

  static String phasesWord(int n) => n == 1 ? 'Phase' : 'Phasen';
  static String exercisesWord(int n) => n == 1 ? 'Übung' : 'Übungen';
  static const String noExercisesYet = 'Noch keine Übungen';
  static String planSummary(int phases, int items) => items == 0
      ? noExercisesYet
      : '$phases ${phasesWord(phases)} · $items ${exercisesWord(items)}';

  static const String nothingEntered = 'Noch nichts eingetragen';
  static String recordSummary(int treaters, int appointments, int entries) =>
      treaters + appointments + entries == 0
      ? nothingEntered
      : '$treaters\u00A0Behandler$_sep'
            '$appointments\u00A0${appointments == 1 ? 'Termin' : 'Termine'}'
            '$_sep$entries\u00A0${entries == 1 ? 'Eintrag' : 'Einträge'}';

  /// Kurze Monatsnamen enden schon auf einen Punkt („31. Dez.“): kein zweiter
  /// Satzpunkt dahinter.
  static String _sentenceEnd(String date) =>
      date.endsWith('.') ? date : '$date.';

  static String accessInvited(String date) =>
      'Eingeladen. Der Code gilt bis ${_sentenceEnd(date)}';
  static String accessExpired(String date) =>
      'Der Code ist am $date abgelaufen.';
  static String accessConnected(String date) =>
      'Verbunden seit ${_sentenceEnd(date)}';
  static const String accessDeleted = 'Der Patient hat seinen Zugang gelöscht.';

  /// Ohne offenen Code und ohne Ablaufdatum bzw. beim Löschen [Vorschlag].
  static const String accessInvitedNoCode =
      'Eingeladen. Es gibt keinen gültigen Code.';
  static const String accessDeleting = 'Der Zugang wird gelöscht.';

  static const String regenerate = 'Neuen Code erzeugen';
  static const String regenerateTitle = 'Neuen Code erzeugen?';
  static const String regenerateBodyInvited =
      'Der bisherige Code wird ungültig. Du bekommst einen neuen Code zum '
      'Weitergeben.';
  static const String regenerateBodyConnected =
      'Der bisherige Code wird ungültig und das bisherige Gerät verliert den '
      'Zugang. Der Patient meldet sich mit dem neuen Code neu an.';
  static const String regenerateBusy = 'Wird erzeugt';
  static const String cancel = 'Abbrechen';

  /// Fehler im Dialog [Vorschlag].
  static const String regenerateFailed =
      'Neuer Code konnte nicht erzeugt werden';

  static const String mainPhysioTitle = 'Hauptphysio ändern';
  static const String mainPhysioHint =
      'Alle Physios deiner Praxis sehen den Patienten weiter.';
  static const String currentMark = 'Aktuell';
  static const String mainPhysioChanged = 'Hauptphysio geändert';
  static const String mainPhysioFailed =
      'Hauptphysio konnte nicht geändert werden';
  static const String undo = 'Rückgängig';
  static const String save = 'Speichern';
  static const String saving = 'Wird gespeichert';
  static const String physiosLoading = 'Physios werden geladen';
  static const String physiosFailed =
      'Physios konnten nicht geladen werden'; // [Vorschlag]

  /// Du in der Liste der Physios.
  static String physioChoice(String name, bool isMe) =>
      isMe ? '$name ($mainPhysioYou)' : name;

  // Patientendaten (fünfte Zeile; Nutzerentscheidung 9) [Vorschlag]
  static const String rowPatientData = 'Patientendaten';
  static const String patientDataTitle = 'Patientendaten';
  static const String lastNameLabel = 'Nachname';
  static const String injuryLabel = 'Verletzung';
  static const String referenceDateLabel = 'Datum der Verletzung oder OP';

  /// Hilfszeile unter dem Datum (E-V3-10a Nr. 10).
  static const String referenceDateHint = 'Ab diesem Datum zählt Woche 1.';
  static const String injuryRequired = 'Gib eine Verletzung ein';
  static const String dateRequired = 'Wähle ein Datum';
  static const String patientDataFailed =
      'Patientendaten konnten nicht gespeichert werden';
  static const String patientDataSaved = 'Gespeichert';

  // Zustände der Seite
  static const String patientLoading = 'Patient wird geladen';
  static const String patientLoadFailed = 'Patient konnte nicht geladen werden';
  static const String patientNotFoundTitle = 'Patient nicht gefunden';
  static const String patientNotFoundBody =
      'Der Patient gehört nicht zu deiner Praxis oder wurde entfernt.';
  static const String toList = 'Zur Liste';

  /// Schließen eines Panels bzw. Sheets (Tooltip des Kreuzes).
  static const String close = 'Schließen';

  // -------------------------------------------------------------------------
  // Plan-Editor (Brief 9, 11; F2-7d1). Wortlaute aus Brief 11, soweit nicht
  // mit [Vorschlag] gekennzeichnet.
  // -------------------------------------------------------------------------
  static const String planUnsaved = 'Nicht gespeichert';
  static const String planSaved = 'Gespeichert';
  static const String planSavingLive = 'Plan wird gespeichert';
  static const String planLoading = 'Plan wird geladen';
  static const String planLoadFailed = 'Plan konnte nicht geladen werden';

  /// Auswahlzeile für den Screenreader: „1 · Aufbau, Aktuell, 1 von 3“.
  static String optionLabel(String name, bool selected, int index, int total) =>
      '$name${selected ? ', $currentMark' : ''}, ${index + 1} von $total';

  /// Kein Plan (keine aktive Verletzung) [Vorschlag].
  static const String noPlanTitle = 'Kein Plan vorhanden';
  static const String noPlanBody =
      'Für diesen Patienten gibt es keine aktive Verletzung mit Plan.';

  static String planSubtitle(String name, String? injury) =>
      injury == null || injury.trim().isEmpty ? name : '$name · $injury';

  /// Teile der Zusammenfassung „3 Phasen · 14 Übungen“ (Zahlen in eigener
  /// Schrift) und der Satz dazu für den Screenreader.
  static String phasesUnit(int n) => ' ${phasesWord(n)}';
  static String exercisesUnit(int n) => ' ${exercisesWord(n)}';
  static String planCountsLabel(int phases, int items) =>
      '$phases ${phasesWord(phases)} · $items ${exercisesWord(items)}';

  // Phasen
  static const String phaseLabel = 'Phase';
  static const String currentPhaseMark = 'aktuelle Phase';
  static const String currentPhaseLabel = 'Aktuelle Phase';
  static const String keepOtherCurrent = 'Wähle eine andere Phase als aktuell';
  static const String phaseTitleLabel = 'Titel';
  static const String plannedWeeksLabel = 'Geplante Wochen';
  static const String editPhase = 'Phase bearbeiten';
  static const String addPhase = 'Phase hinzufügen';
  static const String deletePhase = 'Phase löschen';
  static const String deletePhaseTitle = 'Phase löschen?';
  static const String moveUp = 'Nach oben';
  static const String moveDown = 'Nach unten';
  static const String addExercise = 'Übung hinzufügen';
  static const String phaseEmpty = 'Noch keine Übungen in dieser Phase';
  static const String planEmptyTitle = 'Der Plan hat noch keine Phase';
  static const String planEmptyBody =
      'Lege eine Phase an und füge Übungen hinzu.';

  /// Titel einer Phase ohne Titel [Vorschlag].
  static const String phaseUntitled = 'Ohne Titel';
  static String weeksWord(int n) => n == 1 ? 'Woche' : 'Wochen';
  static String phaseMeta(int weeks, int items) =>
      '$weeks ${weeksWord(weeks)} · $items ${exercisesWord(items)}';
  static String phaseSemantics(
    int number,
    String title,
    int weeks,
    bool current,
  ) =>
      'Phase $number, $title, $weeks ${weeksWord(weeks)}'
      '${current ? ', $currentPhaseMark' : ''}';

  /// „Phase 1 bearbeiten“ für den Screenreader [Vorschlag].
  static String editPhaseOf(int number) => 'Phase $number bearbeiten';
  static String addExerciseTo(int number) =>
      'Übung zu Phase $number hinzufügen';
  static String phaseValue(int number, String title) =>
      '$number · ${title.trim().isEmpty ? phaseUntitled : title}';

  static String deletePhaseBody(int items) => items == 0
      ? 'Die Phase wird aus dem Plan entfernt. '
            'Bisherige Ergebnisse des Patienten bleiben erhalten.'
      : (items == 1
            ? 'Die Übung dieser Phase wird aus dem Plan entfernt. '
                  'Bisherige Ergebnisse des Patienten bleiben erhalten.'
            : 'Die $items Übungen dieser Phase werden aus dem Plan entfernt. '
                  'Bisherige Ergebnisse des Patienten bleiben erhalten.');

  /// Die aktuelle Phase rückt vor und lässt Phasen aus [Vorschlag].
  static String skipWarning(List<String> titles) => titles.length == 1
      ? 'Die Phase „${titles.first}“ wird übersprungen. Beim Patienten '
            'erscheint sie als ausgelassen, wenn dort keine Einheit erledigt '
            'wurde.'
      : 'Die Phasen ${titles.map((String t) => '„$t“').join(', ')} werden '
            'übersprungen. Beim Patienten erscheinen sie als ausgelassen, wenn '
            'dort keine Einheit erledigt wurde.';

  // Positionen: Zeile
  static const String itemPanelTitle = 'Übung im Plan';
  static const String unknownExercise = 'Unbekannte Übung';
  static const String valueSeparator = ' · ';
  static String setsTimesReps(int sets, int reps) => '$sets × $reps Wdh.';
  static String setsTimesSeconds(int sets, int seconds) => '$sets × $seconds s';
  static String setsOnly(int sets) => sets == 1 ? '1 Satz' : '$sets Sätze';
  static String repsOnly(int reps) => '$reps Wdh.';
  static String secondsEach(int seconds) => '$seconds s je Satz';
  static String pauseSeconds(int seconds) => 'Pause $seconds s';
  static String approxMinutes(int minutes) => 'ca. $minutes Min';

  /// „7,5 kg“: Dezimalkomma, ohne überflüssige Nullen.
  static String weightKg(double kg) => '${weightText(kg)} kg';
  static String weightText(double kg) {
    String t = kg.toStringAsFixed(2);
    if (t.contains('.')) {
      t = t.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return t.replaceAll('.', ',');
  }

  static String releaseFrom(String date) => 'Ab $date';
  static String releaseWithChip(int phaseNumber) => 'Mit Phase $phaseNumber';
  static String variantOfChip(String name) => 'Leichtere Variante von $name';
  static String hasVariantChip(String name) => 'Leichtere Variante: $name';
  static String positionOf(int position, int total) =>
      'Position $position von $total';
  static String rowIssue(String field, String message) => '$field: $message';

  // Griff und Verschieben
  static String moveHandleLabel(String name, int position, int total) =>
      '$name verschieben, ${positionOf(position, total)}';
  static const String moveHandleHint =
      'Leertaste greift die Übung, Pfeil hoch und runter verschiebt, '
      'Leertaste setzt sie ab, Escape bricht ab.';
  static const String moveGrabbed = 'gegriffen';
  static const String moveCancelled = 'Verschieben abgebrochen';
  static String moveAnnounce(
    String name,
    int position,
    int total,
    int phaseNumber,
  ) => '$name, ${positionOf(position, total)} in Phase $phaseNumber';
  static const String moveUpAtStart =
      'Nach oben, nicht möglich, steht schon am Anfang';
  static const String moveDownAtEnd =
      'Nach unten, nicht möglich, steht schon am Ende';

  // Positionen: Panel
  static const String orderLabel = 'Reihenfolge';
  static const String setsLabel = 'Sätze';
  static const String repsLabel = 'Wiederholungen';
  static const String durationLabel = 'Dauer je Satz (Sekunden)';
  static const String weightLabel = 'Gewicht (kg)';
  static const String pauseLabel = 'Pause (Sekunden)';
  static const String leaveEmptyHint =
      'Leer lassen, wenn nichts vorgegeben ist';
  static String durationApprox(int minutes) =>
      'Dauer: ${approxMinutes(minutes)}';
  static const String loadNoteLabel = 'Belastungshinweis';
  static const String releaseLabel = 'Freischaltung';
  static const String releaseNow = 'Ab sofort';
  static const String releaseOnDate = 'Ab Datum';
  static const String releaseWithPhase = 'Mit Phase';
  static const String dateLabel = 'Datum';
  static const String releaseExplain =
      'Ab sofort sieht der Patient die Übung sofort. Bei Datum oder Phase ist '
      'sie vorbereitet und erscheint später.';
  static const String roleLabel = 'Rolle';
  static const String roleNormal = 'Normale Übung';
  static const String roleVariant = 'Leichtere Variante von …';
  static const String baseLabel = 'Basisübung';
  static const String variantExplain =
      'Leichtere Varianten stehen nicht auf Heute. Der Patient sieht sie nur, '
      'wenn er in der Session Schmerz meldet.';

  /// Noch keine Basisübung gewählt bzw. keine zur Wahl [Vorschlag].
  static const String baseChoose =
      'Wähle die normale Übung, zu der diese eine leichtere Variante ist';
  static const String baseNone =
      'In dieser Phase gibt es keine andere normale Übung';
  static const String removeExercise = 'Übung entfernen';
  static const String removeExerciseTitle = 'Übung entfernen?';
  static const String removeExerciseBody =
      'Die Übung wird aus dem Plan genommen. '
      'Bisherige Ergebnisse des Patienten bleiben erhalten.';
  static String removeVariantNote(List<String> names) => names.length == 1
      ? 'Die leichtere Variante „${names.first}“ wird zu einer normalen Übung '
            'und erscheint dann auf Heute.'
      : 'Die leichteren Varianten ${names.map((String n) => '„$n“').join(', ')} '
            'werden zu normalen Übungen und erscheinen dann auf Heute.';
  static String exerciseRemoved(String name) => '$name entfernt';
  static String rowSemantics(List<String> parts) => parts.join(listJoin);
  static const String phaseAddedSemantics = 'Phase hinzugefügt';

  // Katalog
  static const String catalogTitle = 'Übungen';
  static const String searchExercise = 'Übung suchen';
  static const String addTo = 'Hinzufügen zu';
  static const String addAction = 'Hinzufügen';
  static String addNamed(String name) => '$name hinzufügen';
  static const String listJoin = ', ';
  static String addNamedLong(String spoken) => '$spoken, hinzufügen';
  static String exerciseAdded(String name) => '$name hinzugefügt';
  static String exerciseAddedAnnounce(String name, int phase, int position) =>
      '$name zu Phase $phase hinzugefügt, Position $position';
  static const String backToCatalog = 'Zurück zu Übungen';

  /// Katalog ohne Phase im Plan [Vorschlag].
  static const String catalogNeedPhase = 'Lege zuerst eine Phase an';
  static const String catalogEmptyTitle = 'Noch keine Übungen';
  static const String catalogEmptyBody =
      'Im Katalog und in deiner Praxis gibt es noch keine Übungen.';
  static String exerciseNoMatchBody(String query) =>
      'Zu „$query“ gibt es hier keine Übung.';
  static String locationLabel(String code) => switch (code) {
    'home' => 'Zuhause',
    'practice' => 'Praxis',
    'gym' => 'Fitnessstudio',
    _ => code,
  };

  /// „Material · Ort“ (soweit vorhanden).
  static String exerciseDetail(List<String> materials, List<String> places) =>
      <String>[
        if (materials.isNotEmpty) materials.join(', '),
        if (places.isNotEmpty) places.map(locationLabel).join(', '),
      ].join(valueSeparator);

  // Vorlage (nur bei leerem Plan, Entscheidung E8) [Vorschlag]
  static const String applyTemplate = 'Vorlage übernehmen';
  static const String applyTemplateHint =
      'Eine Vorlage füllt den leeren Plan mit Phasen und Übungen.';
  static const String templateNoneAvailable = 'Keine Vorlagen vorhanden';
  static const String templateApplyFailed =
      'Vorlage konnte nicht übernommen werden';

  // Zustände
  static const String conflictTitle = 'Der Plan wurde inzwischen geändert';
  static const String conflictBody =
      'Ein anderer Physio oder ein anderes Fenster hat den Plan gespeichert. '
      'Lade ihn neu, um weiterzuarbeiten. Deine Änderungen gehen dabei '
      'verloren.';
  static const String reload = 'Neu laden';

  /// Rückfrage vor „Neu laden“ [Vorschlag].
  static const String reloadDiscardBody =
      'Der Plan wird neu geladen. Deine Änderungen am Plan gehen dabei '
      'verloren.';
  static const String closedTitle = 'Dieser Plan ist abgeschlossen';
  static const String closedBody =
      'Die Verletzung ist abgeschlossen. Du kannst den Plan nur ansehen.';
  static const String planSaveFailed = 'Plan konnte nicht gespeichert werden';
  static const String changesKept = 'Deine Änderungen bleiben erhalten.';

  /// Antwort ausgeblieben: unklar, ob gespeichert wurde [Vorschlag].
  static const String planSaveUnclearBody =
      'Es ist unklar, ob der Plan gespeichert wurde. Deine Änderungen bleiben '
      'erhalten. Versuche es noch einmal.';

  /// Sitzung abgelaufen beim Speichern [Vorschlag].
  static const String planSaveSessionBody =
      'Deine Sitzung ist abgelaufen. Melde dich an und speichere dann noch '
      'einmal. Deine Änderungen bleiben erhalten.';

  // Hinweise nach einer Änderung (Folgen der Entwurf-Operationen) [Vorschlag]
  static const String noticeCurrentReset =
      'Die aktuelle Phase wurde gelöscht. Jetzt gilt die erste Phase als '
      'aktuell.';
  static const String noticeReleasesCleared =
      'Übungen, die mit der gelöschten Phase freigeschaltet werden sollten, '
      'brauchen eine neue Freischaltung.';
  static const String noticeVariantsDetached =
      'Leichtere Varianten ohne Basisübung sind jetzt normale Übungen.';
  static const String noticeItemsRemoved =
      'Mit der Phase wurden auch ihre Übungen aus dem Plan genommen.';
  static const String reloadTitle = 'Plan neu laden?';
  static const String noticeVariantRejected =
      'Diese Übung kann keine leichtere Variante dieser Basisübung sein.';

  // Prüfung beim Speichern (Brief 9.5)
  static const String validationTitle =
      'Der Plan lässt sich noch nicht speichern';
  static const String needCurrentPhase = 'Wähle eine aktuelle Phase';
  static const String issueMissing = 'fehlt';
  static const String issueWeeks = 'Zahl von 1 bis 52';
  static const String issueNumber = 'Zahl größer als 0';
  static const String issueWeight = 'Zahl größer als 0, höchstens 9999,99';
  static const String issueDateMissing = 'Datum fehlt';
  static const String issuePhaseMissing = 'Phase fehlt';
  static const String issueDateOrPhaseMissing = 'Datum oder Phase fehlt';
  static const String issueActiveWithFields =
      'Ab sofort verträgt kein Datum und keine Phase';
  static const String issueBaseMissing = 'Basisübung fehlt';
  static const String issueBaseIsVariant =
      'Basisübung ist selbst eine Variante';
  static const String issueDuplicate = 'kommt doppelt vor';
  static const String fieldTitle = 'Titel';
  static const String fieldWeeks = 'Geplante Wochen';
  static const String fieldSets = 'Sätze';
  static const String fieldReps = 'Wiederholungen';
  static const String fieldDuration = 'Dauer je Satz';
  static const String fieldWeight = 'Gewicht';
  static const String fieldPause = 'Pause';
  static const String fieldExercise = 'Übung';
  static const String fieldRelease = 'Freischaltung';
  static const String fieldRole = 'Rolle';
  static const String fieldPhase = 'Phase';

  /// „Phase 2, Titel: fehlt“.
  static String issueLine(String where, String field, String message) =>
      '$where, ${rowIssue(field, message)}';
  static String issueWhereItem(String name, int phaseNumber) =>
      '$name in Phase $phaseNumber';
  static String issueWherePhase(int phaseNumber) => 'Phase $phaseNumber';

  // -------------------------------------------------------------------------
  // Akte (Brief E-V3-10, 10 und 11; F2-7d2). Wortlaute aus dem Brief, mit
  // [Vorschlag] gekennzeichnet, was dort nicht steht.
  // -------------------------------------------------------------------------
  static const String recordTitle = 'Akte';
  static const String treatersHeading = 'Behandler';
  static const String appointmentsHeading = 'Termine';
  static const String historyHeading = 'Krankengeschichte';
  static const String addTreater = 'Behandler hinzufügen';
  static const String addAppointment = 'Termin hinzufügen';
  static const String addHistory = 'Eintrag hinzufügen';

  // Titel der Panels.
  static const String treaterPanelTitle = 'Behandler';
  static const String appointmentPanelTitle = 'Termin';
  static const String historyPanelTitle = 'Eintrag';

  // Felder.
  static const String recRole = 'Rolle';
  static const String recName = 'Name';
  static const String recPhone = 'Telefon';
  static const String recEmail = 'E-Mail';
  static const String recAddress = 'Adresse';
  static const String recNote = 'Notiz';
  static const String recTitleField = 'Titel';
  static const String recDate = 'Datum';
  static const String recTime = 'Uhrzeit';
  static const String recLocation = 'Ort';
  static const String recKind = 'Art';
  static const String recTreater = 'Behandler';
  static const String recNoTreater = 'Keiner';

  /// Vorschlags-Chips (Entscheidung 12): Rolle und Art bleiben Freitext.
  static const String suggestionsLabel = 'Vorschläge'; // [Vorschlag]
  static const String roleSuggestionPhysio = 'Physio';
  static const String roleSuggestionDoctor = 'Arzt';
  static const String roleSuggestionOrtho = 'Orthopäde';
  static const String kindSuggestionFinding = 'Befund';
  static const String kindSuggestionOp = 'OP';
  static const String kindSuggestionAccident = 'Unfall';

  /// Zeit statt Datum: nur Datum und Uhrzeit zusammen ergeben einen Termin.
  static const String timeRequired = 'Wähle eine Uhrzeit'; // [Vorschlag]
  static const String treaterRoleRequired = 'Gib eine Rolle ein';
  static const String treaterNameRequired = 'Gib einen Namen ein';
  static const String recTitleRequired = 'Gib einen Titel ein';

  /// Fehlertext bei leerer „Art“ eines Eintrags der Krankengeschichte
  /// [Vorschlag, nicht im Brief].
  static const String recordKindRequired = 'Gib eine Art ein';

  /// Datum der Krankengeschichte ist freiwillig ([dateClear] entfernt es).
  static const String recDateNone = 'Kein Datum'; // [Vorschlag]

  // Termine: Gruppen, Herkunft.
  static const String groupUpcoming = 'Kommend';
  static const String groupPast = 'Vergangen';
  static const String showAll = 'Alle anzeigen';
  static const String originPractice = 'Von deiner Praxis';

  /// Termin eines anderen Physios derselben Praxis [Vorschlag].
  static const String originPracticeReadOnly = 'Von deiner Praxis, nur lesen';
  static const String originPatientReadOnly = 'Vom Patienten, nur lesen';
  static const String noDate = 'ohne Datum';

  // Leer, Laden, Fehler.
  static const String emptyTreaters = 'Noch kein Behandler eingetragen';
  static const String emptyAppointments = 'Noch keine Termine';
  static const String emptyHistory = 'Noch nichts eingetragen';
  static const String recordLoading = 'Akte wird geladen';
  static const String recordLoadFailed = 'Akte konnte nicht geladen werden';

  // Schreiben.
  static const String recordSaved = 'Gespeichert';
  static const String recordDeleted = 'Gelöscht';

  /// Speichern oder Löschen scheiterte [Vorschlag].
  static const String recordWriteFailed =
      'Eintrag konnte nicht gespeichert werden';
  static const String recordDeleteFailed =
      'Eintrag konnte nicht gelöscht werden';
  static const String recordUnclearBody =
      'Es ist unklar, ob gespeichert wurde. Deine Eingaben bleiben erhalten. '
      'Versuche es noch einmal, es entsteht kein doppelter Eintrag.';
  static const String recordNotAllowedBody =
      'Dieser Eintrag lässt sich nicht ändern.';
  static const String recordDeleteBusy = 'Wird gelöscht';

  /// Rückfrage beim Schließen eines Formulars mit Eingaben [Vorschlag].
  static const String discardFormBody =
      'Deine Eingaben sind noch nicht '
      'gespeichert.';

  // Löschen (Brief 10.2 bis 10.4); Bestätigungsknopf [Vorschlag].
  static const String deleteConfirm = 'Löschen';
  static const String deleteTreater = 'Behandler löschen';
  static const String deleteTreaterTitle = 'Behandler löschen?';
  static const String deleteTreaterBody =
      'Termine mit diesem Behandler bleiben erhalten, ohne Behandler.';
  static const String deleteAppointment = 'Termin löschen';
  static const String deleteAppointmentTitle = 'Termin löschen?';
  static const String deleteAppointmentBody =
      'Der Termin ist danach auch beim Patienten nicht mehr zu sehen.';
  static const String deleteHistory = 'Eintrag löschen';
  static const String deleteHistoryTitle = 'Eintrag löschen?';
  static const String deleteHistoryBody =
      'Der Eintrag ist danach auch beim Patienten nicht mehr zu sehen.';

  // Zeilen: Label des Bearbeiten-Knopfs und der Zeile für den Screenreader
  // [Vorschlag].
  static String editOf(String what) => 'Bearbeiten: $what';
  static String treaterSemantics(String name, String role, String contact) =>
      '$name, $role${contact.isEmpty ? '' : ', $contact'}';
  static String appointmentSemantics(
    String title,
    String when,
    String? meta,
    String origin,
  ) => '$title, $when${meta == null ? '' : ', $meta'}, $origin';
  static String historySemantics(
    String kind,
    String title,
    String date,
    String? note,
  ) => '$kind, $title, $date${note == null ? '' : ', $note'}';

  /// Zeile 3 eines Termins: Ort und Behandler.
  static String appointmentMeta(String? location, String? treater) =>
      <String?>[location, treater].whereType<String>().join(subtitleSeparator);

  static const List<String> weekdaysShort = <String>[
    'Mo',
    'Di',
    'Mi',
    'Do',
    'Fr',
    'Sa',
    'So',
  ];

  /// „Do, 7. Jan. · 10:30“ (Ortszeit); Jahr nur, wenn nicht das laufende.
  static String appointmentWhen(DateTime local, int currentYear) {
    final String hh = local.hour.toString().padLeft(2, '0');
    final String mm = local.minute.toString().padLeft(2, '0');
    final String day = dateShort(
      local.year,
      local.month,
      local.day,
      currentYear,
    );
    return '${weekdaysShort[local.weekday - 1]}, $day$subtitleSeparator$hh:$mm';
  }

  /// „10:30“ für die Zeile „Uhrzeit“.
  static String clock(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  // -------------------------------------------------------------------------
  // Patientenübersicht (Brief E-V3-11, Abschnitte 2 bis 9). Alle Wortlaute sind
  // [Vorschlag], sofern der Brief sie nennt; sie stehen dort im Wortlaut.
  // -------------------------------------------------------------------------
  static const String overviewList = 'Übersicht';
  static const String openDetails = 'Details öffnen';
  static const String refreshOverview = 'Übersicht aktualisieren';
  static const String overviewRefreshed = 'Übersicht aktualisiert';
  static const String overviewLoading = 'Übersicht wird geladen';
  static const String overviewFailedTitle =
      'Übersicht konnte nicht geladen werden';
  static const String historyTitle = 'Historie';
  static const String editPlan = 'Plan bearbeiten';
  static const String managementHeading = 'Verwaltung';
  static const String noActiveInjuryBody =
      'Frühere Verletzungen stehen in der Historie.';
  static const String openHistory = 'Historie öffnen';

  /// „Nicht aktuell. Stand: 10:42“.
  static String staleTitle(int hour, int minute) =>
      'Nicht aktuell. Stand: ${clock(hour, minute)}';
  static const String staleBody =
      'Die Übersicht konnte nicht aktualisiert werden.';
  static const String tileFailed = 'Konnte nicht geladen werden';
  static String tileFailedLabel(String title) => '$title. $tileFailed. $retry';

  /// Nicht verbunden (3.1).
  static String noDataYetTitle(String firstName) =>
      'Noch keine Daten von $firstName';
  static String noDataYetBody(String firstName) =>
      'Check-ups, Trainings und Fragen erscheinen hier, sobald $firstName '
      'verbunden ist.';
  static const String noPatientDataTitle = 'Keine Daten vom Patienten';
  static const String noPatientDataBody =
      'Der Patient hat seinen Zugang gelöscht. Plan, Akte und Notizen '
      'bleiben in der Praxis.';

  // Kacheltitel.
  static const String tileWellbeing = 'Befinden, Motivation, Warnzeichen';
  static const String tilePain = 'Schmerz, letzte 30 Tage';
  static const String tileTrainingAppointment =
      'Training seit dem letzten Termin';
  static const String tileTrainingBinding = 'Training seit der Verbindung';
  static const String tileTrainingInjury =
      'Training seit Beginn der Verletzung';
  static const String tileExercises = 'Übungen gut/schlecht';
  static const String tilePhase = 'Phase und nächstes Ziel';
  static const String tileQuestions = 'Fragen des Patienten';
  static const String tileNote = 'Letzte Notiz';
  static const String notesTitle = 'Notizen';

  // Kachel 2.
  static const String noNewWarnings = 'Keine neuen Warnzeichen';
  static const String noCheckupYet = 'Noch kein Check-up';
  static const String lineWellbeing = 'Befinden';
  static const String lineMotivation = 'Motivation';
  static const String lineMood = 'Stimmung';
  static const String lineSwelling = 'Schwellung';
  static const String lineLimitation = 'Einschränkung';

  /// Wörter der Skalen: dieselben wie im Check-up der Patienten-App
  /// (`strings_de.dart`, `rating1` bis `rating5`, `dcLevel…`); ein Test
  /// vergleicht beide Quellen.
  static const List<String> ratingWords = <String>[
    'sehr schlecht',
    'schlecht',
    'okay',
    'gut',
    'sehr gut',
  ];
  static const List<String> levelWords = <String>[
    'keine',
    'leicht',
    'deutlich',
    'stark',
  ];
  static String ratingWord(int n) =>
      ratingWords[(n < 1
              ? 1
              : n > 5
              ? 5
              : n) -
          1];
  static String levelWord(int n) =>
      levelWords[n < 0
          ? 0
          : n > 3
          ? 3
          : n];

  static String _checkupOf(int daysAgo, String date) => switch (daysAgo) {
    0 => 'Check-up von heute',
    1 => 'Check-up von gestern',
    _ => 'Check-up vom $date',
  };

  /// „Check-up vom 20. Nov.“ (Anzeige).
  static String checkupOf(
    int daysAgo,
    int year,
    int month,
    int day,
    int currentYear,
  ) => _checkupOf(daysAgo, dateShort(year, month, day, currentYear));

  /// „Check-up vom 20. November“ (Kachellabel für den Screenreader).
  static String checkupOfSpoken(
    int daysAgo,
    int year,
    int month,
    int day,
    int currentYear,
  ) => _checkupOf(daysAgo, dateSpoken(year, month, day, currentYear));

  // Kachel 3.
  static const String noCheckupIn30 = 'Kein Check-up in den letzten 30 Tagen';
  static const String painOfTenToday = ' von 10 heute';
  static String painOfTenOn(String date) => ' von 10 am $date';
  static String painBefore(int pain, String date) => 'Davor $pain am $date';
  static String painHighest(int pain, String date) =>
      'Höchster Wert $pain am $date';
  static const String today = 'heute';
  static String painTodaySpoken(int pain) => '$pain von 10 heute';
  static String painOnSpoken(int pain, String date) => '$pain von 10 am $date';

  // Kachel 4.
  static String trainingRatio(int done, int days) => '$done${ofDays(days)}';
  static String dotJoin(List<String> parts) => parts.join(subtitleSeparator);
  static String ofDays(int n) => ' von $n ${n == 1 ? 'Tag' : 'Tagen'}';
  static const String appointmentWasToday = 'Letzter Termin war heute';
  static const String noTrainingYet = 'Noch kein Training';
  static String streakDays(int n) => 'Streak $n ${n == 1 ? 'Tag' : 'Tage'}';
  static String streakStale(int n, String date) =>
      '${streakDays(n)}, Stand $date';
  static String skippedCount(int n, List<String> reasons) =>
      '$n übersprungen: ${reasons.join(', ')}';
  static const List<String> skipReasonWords = <String>[
    'Zeit',
    'Schmerz',
    'Material fehlte',
    'Anderes',
  ];
  static const String skipNoReason = 'ohne Angabe';

  // Kachel 5.
  static const String noRatingYet = 'Noch keine Bewertung';
  static String andMore(int n) => 'und $n weitere';
  static const String ratingPain = 'Schmerz';
  static const String ratingHard = 'schwer';
  static const String ratingRight = 'passend';
  static const String ratingEasy = 'leicht';
  static String ratingCount(int n, String word) => '$n× $word';
  static String weightIncreased(int n) => 'Gewicht erhöht: $n×';

  // Kachel 6.
  static const String noPhaseInPlan = 'Noch keine Phase im Plan';
  static const String noCurrentPhase = 'Keine aktuelle Phase';
  static const String phasePrefix = 'Phase ';
  static String phaseOf(int total) => ' von $total';
  static String weekPlanned(int? week, int? planned) {
    if (week != null && planned != null) {
      return 'Woche $week, geplant bis Woche $planned';
    }
    if (week != null) return 'Woche $week';
    return 'Geplant bis Woche $planned';
  }

  static String nextGoal(String title) => 'Nächstes Ziel: $title';
  static const String lastPhaseInPlan = 'Letzte Phase im Plan';

  // Kachel 7 und 8.
  static const String noOpenQuestions = 'Keine offenen Fragen';
  static const String openSuffix = ' offen';
  static const String noNoteYet = 'Noch keine Notiz';
  static const String unknownAuthor = 'Physio der Praxis';
  static String noteMeta(String author, String date, String? injury) =>
      injury == null
      ? '$author$subtitleSeparator$date'
      : '$author$subtitleSeparator$date$subtitleSeparator$injury';

  // Details.
  static const String groupNew = 'Neu';
  static const String groupSeen = 'Schon gesehen';
  static const String noWarnings = 'Keine Warnzeichen';
  static const String groupHistoryOfDays = 'Verlauf';
  static const String patientDoesNotSee =
      'Der Patient sieht diese Meldung nicht.';
  static String painValueOfTen(int pain) => '$pain von 10';
  static String painRise(int from, int to) => 'von $from auf $to zum Vortag';
  static const String moodDaysInRow = 'mindestens 5 Tage in Folge';
  static String joinDays(List<String> days) => days.length < 2
      ? days.join()
      : '${days.sublist(0, days.length - 1).join(', ')} und ${days.last}';
  static String wellbeingLine(
    String wellbeing,
    String motivation,
    String mood,
  ) => 'Befinden $wellbeing · Motivation $motivation · Stimmung $mood';
  static String bodyLine(String swelling, String limitation) =>
      'Schwellung $swelling · Einschränkung $limitation';
  static String daysWithCheckup(int n, int total) =>
      '$n von $total Tagen mit Check-up. Leere Plätze sind Tage ohne '
      'Check-up.';
  static const String zeroIsLine = 'Ein kurzer Strich bedeutet Schmerz 0.';
  static const String allValues = 'Alle Werte';

  /// Zeile der Wochensicht in „Alle Werte“ („ab 24. Feb.“).
  static String weekFrom(String date) => 'ab $date';
  static const String skippedHeading = 'Übersprungen';
  static const String trainingDaysHeading = 'Trainingstage';
  static String skippedMeta(String reason, String date) =>
      '$reason$subtitleSeparator$date';
  static String trainingDayMeta(int done, int? planned, String? rating) {
    final String base = planned == null
        ? '$done ${done == 1 ? 'Übung' : 'Übungen'}'
        : '$done von $planned ${planned == 1 ? 'Übung' : 'Übungen'}';
    return rating == null ? base : '$base$subtitleSeparator$rating';
  }

  static const String last30Days = 'Letzte 30 Tage';
  static const String questionsHint =
      'Der Patient sieht, wenn eine Frage besprochen ist. Antworten kannst '
      'du hier nicht.';
  static const String groupOpen = 'Offen';
  static const String groupDiscussed = 'Besprochen';
  static String askedOn(String date) => 'Gestellt am $date';
  static String discussedOn(String date, String? by) =>
      by == null ? 'Besprochen am $date' : 'Besprochen am $date von $by';
  static const String markDiscussed = 'Als besprochen markieren';
  static const String reopen = 'Wieder öffnen';
  static const String questionSaveFailed = 'Konnte nicht gespeichert werden';
  static const String markedDiscussedAnnounce = 'Als besprochen markiert';
  static const String reopenedAnnounce = 'Wieder offen';
  static const String noQuestions = 'Keine Fragen';
  static const String noteVisibleHint =
      'Alle Physios deiner Praxis sehen die Notiz, der Patient nicht. Nach '
      'dem Speichern lässt sie sich nicht ändern.';
  static const String previousNotes = 'Bisherige Notizen';
  static const String detailLoading = 'Wird geladen';

  // -------------------------------------------------------------------------
  // Notiz (Brief E-V3-11, 4.7); Wortlaute [Vorschlag], soweit der Brief sie
  // nicht nennt.
  // -------------------------------------------------------------------------
  static const String noteNew = 'Neue Notiz';
  static const String noteSave = 'Notiz speichern';
  static const String noteSaved = 'Notiz gespeichert';
  static const String noteEmptyHint = 'Schreib zuerst eine Notiz';
  static const String noteSaveFailed = 'Notiz konnte nicht gespeichert werden';
  static String noteCharsLeft(int n) =>
      n == 1 ? 'Noch 1 Zeichen' : 'Noch $n Zeichen';
  static String noteTooLong(int over) => 'Zu lang: $over Zeichen zu viel';

  // -------------------------------------------------------------------------
  // Historie (Brief E-V3-11, 5)
  // -------------------------------------------------------------------------
  static const String historyLoading = 'Historie wird geladen';
  static const String historyLoadFailed =
      'Historie konnte nicht geladen werden';
  static const String historyEmpty = 'Noch keine Verletzung';
  static const String historyDataDeleted =
      'Trainings und Check-ups hat der Patient gelöscht.';
  static const String injuryActive = 'aktiv';
  static const String histTraining = 'Trainingstreue';
  static const String histPain = 'Schmerz';
  static const String histPhases = 'Phasen';
  static const String histNotes = 'Notizen';
  static const String noTrainings = 'keine Trainings';
  static const String noCheckupShort = 'kein Check-up';
  static const String noPlanShort = 'kein Plan';
  static const String noneShort = 'keine';

  /// „1 Tag“, „47 Tage“.
  static String daysCount(int n) => '$n ${n == 1 ? 'Tag' : 'Tage'}';

  /// „seit 3. Nov. · 50 Tage“ (laufend) bzw. „3. Nov. bis 19. Dez. · 47 Tage“.
  static String injurySince(String from, int days) =>
      'seit $from$subtitleSeparator${daysCount(days)}';
  static String injuryRange(String from, String to, int days) =>
      '$from bis $to$subtitleSeparator${daysCount(days)}';

  /// „31 von 50 Tagen (62 %)“.
  static String trainingShare(int done, int days, int percent) =>
      '$done${ofDays(days)} ($percent %)';
  static String painFirstLast(int first, int last) =>
      'zuerst $first, zuletzt $last';
  static String phasesOfCount(int number, int total) => '$number von $total';
  static String phasesCount(int n) => '$n ${phasesWord(n)}';
  static String injuryCardLabel(String label, String status, String period) =>
      '$label. $status. $period';

  // Detail einer Verletzung.
  static String injuryReference(String date) => 'Verletzung oder OP am $date';
  static const String painCourse = 'Schmerzverlauf';
  static String painCourseSummary(int first, int last, int high, String date) =>
      'Zuerst $first, zuletzt $last, höchster Wert $high am $date';
  static const String painCourseWeekly =
      'Bei mehr als 60 Tagen zeigt jede Säule den höchsten Wert einer Woche.';
  static const String phasesHeading = 'Phasen';
  static const String notesHeading = 'Notizen';
  static const String noNotesShort = 'Noch keine Notizen';

  // -------------------------------------------------------------------------
  // Neue Verletzung (Brief E-V3-11, 6)
  // -------------------------------------------------------------------------
  static const String newInjuryTitle = 'Neue Verletzung';
  static const String newInjuryCreate = 'Neue Verletzung anlegen';
  static const String newInjuryCreated = 'Neue Verletzung angelegt';
  static const String newInjuryFailed =
      'Neue Verletzung konnte nicht angelegt werden';
  static const String newInjuryClockBody =
      'Prüfe Datum und Uhrzeit deines Geräts. Deine Eingaben bleiben '
      'erhalten.';
  static String newInjuryCloses(String label) =>
      '$label wird heute abgeschlossen.';
  static String closeInjuryTitle(String label) => '$label abschließen?';
  static const String closeInjuryTitleBlank = 'Verletzung abschließen?';
  static const String closeInjuryBody =
      'Der bisherige Plan bleibt in der Historie und lässt sich nicht mehr '
      'ändern. Der Patient sieht ab jetzt den neuen Plan. Ein Check-up von '
      'heute zählt zur neuen Verletzung.';
  static const String injurySwitchedTitle =
      'Die Verletzung wurde inzwischen gewechselt';
  static const String injurySwitchedBody =
      'Lade die Historie neu, bevor du eine weitere anlegst.';

  /// Datum mit Wochentag („Mo, 21. Dez.“).
  static String weekdayDate(int year, int month, int day, int currentYear) =>
      '${weekdaysShort[DateTime(year, month, day).weekday - 1]}, '
      '${dateShort(year, month, day, currentYear)}';

  static const List<String> monthsLong = <String>[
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

  /// Datum für den Screenreader mit ausgeschriebenem Monat („20. Dezember“).
  static String dateSpoken(int year, int month, int day, int currentYear) {
    final String base = '$day. ${monthsLong[month - 1]}';
    return year == currentYear ? base : '$base $year';
  }

  /// Sätze eines Kachellabels, durch Punkt getrennt. Endet ein Teil schon auf
  /// „.“, „?“ oder „!“ (Abkürzung, Frage des Patienten), kommt kein zweiter
  /// Punkt dazu.
  static String sentences(List<String> parts) {
    final StringBuffer b = StringBuffer();
    for (int i = 0; i < parts.length; i++) {
      final String p = parts[i];
      if (i > 0) b.write(' ');
      b.write(p);
      if (i < parts.length - 1 && !_endsSentence(p)) b.write('.');
    }
    return b.toString();
  }

  static bool _endsSentence(String p) =>
      p.endsWith('.') || p.endsWith('?') || p.endsWith('!');

  /// Wörter einer Zeile, durch Komma getrennt.
  static String commaList(List<String> parts) => parts.join(listJoin);

  /// „Wort, Wert“ in einem Satz des Kachellabels.
  static String pairWords(String a, String b) => '$a $b';

  // -------------------------------------------------------------------------
  // Datum (Brief 11: „12. Jan.“ im laufenden Jahr, sonst „12. Jan. 2027“)
  // -------------------------------------------------------------------------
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

  static String dateShort(int year, int month, int day, int currentYear) {
    final String base = '$day. ${monthsShort[month - 1]}';
    return year == currentYear ? base : '$base $year';
  }
}
