# Wortlaute mit [Vorschlag] zur Freigabe (Stand 2026-12-28)

Automatisch aus `app/lib/l10n/strings_de.dart` (Patienten-App) und `strings_physio_de.dart` (Physio) gezogen: je Block der Kommentar mit `[Vorschlag]` und die darauffolgenden Texte. Hinweis: Für die Patienten-Akte (`ak-*`) und Heute (`sh-*`) hat der Nutzer laut `docs/UEBERGABE.md` die Wörter schon mit den Goldens freigegeben; die Markierungen sind dort wohl nur nicht entfernt.


## Patienten-App (`strings_de.dart`)

**Zeile 79**
```dart
  /// Feier ohne Namen (Backend-Modus: kein Vorname im Gerät) [Vorschlag].
  static String bubbleCelebrationNoName(int day) => 'Stark. Das war Tag $day.';
  static String bubbleRestart(String name) =>
      'Neuer Anlauf, $name. Dein Pfad bleibt, der Streak startet heute neu.';
  static const String factTissueId = 'fact-gewebe-umbau';
  static const String factTissueText =
      'Dein Gewebe baut sich gerade aktiv um. Heute zählt.';
```

**Zeile 495**
```dart
  /// Dasselbe auf Heute (A5) [Vorschlag].
  static const String planPendingBodyToday =
      'Sobald er fertig ist, siehst du hier deine Übungen für heute. Schau '
      'später noch einmal vorbei.';
  static const String planLoadingAnnouncement = 'Plan wird geladen';
  static const String planNoneAnnouncement = 'Noch kein Plan';
```

**Zeile 538**
```dart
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
```

**Zeile 552**
```dart
  /// Beschriftung des X der Karte (nur lokal ausblenden) [Vorschlag].
  static const String syncDismiss = 'Hinweis ausblenden';
```

**Zeile 555**
```dart
  /// Kategorie eines Termins aus der Akte, den kein Physio angelegt hat
  /// [Vorschlag] (Heute, N8; die Akte kennt keine Kategorien).
  static const String categoryAppointment = 'Termin';
```

**Zeile 563**
```dart
  /// Alle offenen Übungen von heute wurden entfernt [Vorschlag]; „Rückgängig“
  /// steht in der Snackbar.
  static const String todayAllRemoved =
      'Du hast alle Übungen für heute entfernt.';
```

**Zeile 572**
```dart
  /// Hinweis des Kästchens beim Aktivieren [Vorschlag].
  static const String exerciseCheckHintOn = 'Doppeltippen zum Abhaken';
  static const String exerciseCheckHintOff = 'Doppeltippen zum Zurücknehmen';
```

**Zeile 584**
```dart
  /// Sekundärknopf am Listenende, Vorlesetext mit offenen Übungen (Erratum 6)
  /// [Vorschlag]: „Fertig für heute, 2 Übungen offen“.
  static String finishedTodayEarlyLabel(int open) =>
      '$finishedToday, ${openExercises(open)}';
```

**Zeile 589**
```dart
  /// Hinweis der beiden „Fertig für heute“-Knöpfe [Vorschlag].
  static const String finishedTodayHint = 'Öffnet die Zusammenfassung';
```

**Zeile 784**
```dart
  /// Hinweis im Detail einer abgehakten Übung (weder Tauschen noch Entfernen)
  /// [Vorschlag].
  static const String exerciseCheckedHint =
      'Zum Tauschen oder Entfernen erst den Haken zurücknehmen';
  static String exerciseSwapLabel(String name) => '$name tauschen';
  static String exerciseRemoveLabel(String name) => '$name entfernen';
```

**Zeile 1267**
```dart
  // 7.12); alle Wörter [Vorschlag] bis zur Freigabe durch den Nutzer.
  // -------------------------------------------------------------------------
  /// Titel der Seite und Beschriftung der Profil-Zeile [Vorschlag].
  static const String recordTitle = 'Mein Plan und meine Verletzung';
```

**Zeile 1272**
```dart
  /// Kartenüberschriften (Ebene 2) [Vorschlag].
  static const String recordCardPlan = 'Verletzung und Plan';
  static const String recordCardTreaters = 'Behandler';
  static const String recordCardAppointments = 'Termine';
  static const String recordCardHistory = 'Krankengeschichte';
```

**Zeile 1278**
```dart
  /// Marke der aktuellen Phase im Plan-Überblick (neben dem Symbol) [Vorschlag].
  static const String recordCurrent = 'aktuell';
```

**Zeile 1281**
```dart
  /// „Zuletzt von deinem Physio geändert: 3. September 2026“ [Vorschlag].
  static String recordPlanUpdated(String date) =>
      'Zuletzt von deinem Physio geändert: $date';
```

**Zeile 1285**
```dart
  /// Plan-Überblick: „1 Woche“ / „4 Wochen“, „1 Übung“ / „6 Übungen“
  /// [Vorschlag].
  static String recordWeeks(int n) => n == 1 ? '1 Woche' : '$n Wochen';
  static String recordExercises(int n) => n == 1 ? '1 Übung' : '$n Übungen';
```

**Zeile 1290**
```dart
  /// Leerzustände der Karten [Vorschlag].
  static const String recordNoInjury = 'Noch keine Verletzung eingetragen.';
  static const String recordPlanPendingBody =
      'Sobald dein Physio den Plan fertig hat, steht er hier.';
  static const String recordNoTreaters = 'Noch kein Behandler eingetragen.';
  static const String recordNoAppointments = 'Noch keine Termine.';
  static const String recordNoHistory =
      'Dein Physio hat noch nichts eingetragen.';
```

**Zeile 1299**
```dart
  /// Fehlerzustand ohne Zwischenspeicher [Vorschlag].
  static const String recordLoadError =
      'Deine Akte konnte nicht geladen werden.';
```

**Zeile 1303**
```dart
  /// Herkunft von Einträgen [Vorschlag].
  static const String recordReadOnlyFromPhysio = 'Von deinem Physio, nur lesen';
  static const String recordFromYou = 'Von dir';
```

**Zeile 1307**
```dart
  /// Gruppen der Terminliste (Ebene 3) [Vorschlag].
  static const String recordUpcoming = 'Kommende';
  static const String recordPast = 'Vergangene';
```

**Zeile 1311**
```dart
  /// Krankengeschichte: Art als Wort, sonst der gespeicherte Text [Vorschlag].
  static const String historyKindOp = 'OP';
  static const String historyKindFinding = 'Befund';
  static const String historyKindAccident = 'Unfall';
  static const String historyNoDate = 'ohne Datum';
```

**Zeile 1317**
```dart
  /// Termin hinzufügen, Sheet, Felder und Fehlerhinweise [Vorschlag].
  static const String appointmentAdd = 'Termin hinzufügen';
  static const String appointmentSheetNew = 'Neuer Termin';
  static const String appointmentSheetEdit = 'Termin bearbeiten';
  static const String appointmentFieldTitle = 'Titel';
  static const String appointmentFieldDate = 'Datum';
  static const String appointmentFieldTime = 'Uhrzeit';
  static const String appointmentFieldLocation = 'Ort (freiwillig)';
```

**Zeile 1326**
```dart
  /// Platzhalter des Uhrzeit-Feldes [Vorschlag].
  static const String appointmentTimePlaceholder = 'Uhrzeit wählen';
  static const String appointmentErrorTitle = 'Titel fehlt';
  static const String appointmentErrorDate = 'Datum fehlt';
  static const String appointmentErrorTime = 'Uhrzeit fehlt';
  static const String appointmentSave = 'Speichern';
```

**Zeile 1333**
```dart
  /// Löschen: Knopf im Sheet, Titel und Text des Dialogs [Vorschlag].
  static const String appointmentDelete = 'Termin löschen';
  static const String appointmentDeleteTitle = 'Termin löschen?';
  static const String appointmentDeleteBody =
      'Der Termin wird aus deiner Akte entfernt. Das lässt sich nicht '
      'rückgängig machen.';
```

**Zeile 1340**
```dart
  /// Rückmeldungen: Snackbar ohne Punkt (Brief 8), Ansage mit Punkt
  /// [Vorschlag].
  static const String appointmentSavedSnackbar = 'Termin gespeichert';
  static const String appointmentDeletedSnackbar = 'Termin gelöscht';
  static const String appointmentSavedAnnouncement = 'Termin gespeichert.';
  static const String appointmentDeletedAnnouncement = 'Termin gelöscht.';
```

**Zeile 1347**
```dart
  /// Label des Bearbeiten-Knopfs: „Bearbeiten: Kontrolle“ [Vorschlag].
  static String appointmentEditLabel(String title) => 'Bearbeiten: $title';
```

**Zeile 1350**
```dart
  /// Datum eines Termins: „Mi, 14. Okt.“; mit Uhrzeit „Mi, 14. Okt., 14:30“
  /// [Vorschlag].
  static String appointmentDate(String weekday, int day, String month) =>
      '$weekday, $day. $month';
```

**Zeile 1355**
```dart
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
```

**Zeile 1378**
```dart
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
```

**Zeile 1389**
```dart
  /// Screenreader-Label eines Behandlers: „Behandler, Dr. Muster, Physio,
  /// 0711 123456“ [Vorschlag].
  static String recordTreaterLabel({
    required String name,
    required String role,
    required List<String> contact,
  }) => 'Behandler, $name, $role${contact.map((String c) => ', $c').join()}';
```

**Zeile 1397**
```dart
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
```

**Zeile 1579**
```dart
  // Herkunft: Brief E-V3-9, Abschnitt 8. „Vorschlag“ = nicht gesondert
  // freigegeben, vom Nutzer mit der Ergänzung übernommen.
  // -------------------------------------------------------------------------
```

**Zeile 1589**
```dart
  /// Gruppe: „Wie geht’s dir heute? 6 kurze Fragen“ [Vorschlag].
  static const String dcEntryLabel = '$dcEntryTitle $checkupCount';
  static const String dcGoLabel = 'Los, Check-up starten';
  static const String dcSkipLabel = 'Heute nicht, Check-up überspringen';
```

**Zeile 1594**
```dart
  /// „Weiter, Check-up fortsetzen, Frage 3 von 6“ [Vorschlag].
  static String dcContinueLabel(int n) =>
      'Weiter, Check-up fortsetzen, ${dcEntryProgress(n)}';
  static const String dcUndoSkipLabel = 'Überspringen rückgängig machen';
  static const String dcOfflineLine =
      'Wird gesendet, sobald du wieder online bist.';
```

**Zeile 1670**
```dart
  /// „Heute gekürzt: 2 statt 3 Sätze. Dein Physio hat 3 geplant.“ Die Form für
  /// Dauer und Wiederholungen ist Vorschlag; ohne [unit] entfällt das Wort.
  static String shortDetail(String a, String b, String unit) {
    final String head =
        'Heute gekürzt: $a statt $b${unit.isEmpty ? '' : ' $unit'}';
    return '${head.endsWith('.') ? head : '$head.'} '
        'Dein Physio hat $b geplant.';
  }
```

**Zeile 1684**
```dart
  /// Meta einer leichteren Variante [Vorschlag]: „Leichtere Variante statt X“.
  static String shortVariantMeta(String name) => '$variantChip statt $name';
```

**Zeile 1708**
```dart
  // Herkunft: v2-E2 B2/B7; „Vorschlag“ = nicht gesondert freigegeben, mit der
  // Ergänzung übernommen.
  // -------------------------------------------------------------------------
```

**Zeile 1722**
```dart
  /// Hinweis am deaktivierten Knopf [Vorschlag].
  static const String askNeedText = 'Schreib zuerst deine Frage';
  static String askCounter(int n, int max) => '$n / $max';
  static String askLeft(int n) => 'noch $n Zeichen';
  static String askTooLong(int n) => 'Zu lang: $n Zeichen zu viel';
  static const String askListTitle = 'Deine Fragen';
  static const String askRefresh = refresh;
```


## Physio (`strings_physio_de.dart`)

**Zeile 8**
```dart
// Brief E-V3-10, 11). Mit [Vorschlag] gekennzeichnete Texte stehen nicht im
// Brief und brauchen Freigabe.
```

**Zeile 17**
```dart
  /// Dokumenttitel: „Patienten · CuraOne Physio“, „Plan · Jonas Keller ·
  /// CuraOne Physio“ (Brief 2.3 [Vorschlag]).
  static String docTitle(String page, [String? detail]) =>
      detail == null ? '$page · $appTitle' : '$page · $detail · $appTitle';
```

**Zeile 23**
```dart
  // Ohne Konfiguration (Plan A8, L6-A1) [Vorschlag]
  // -------------------------------------------------------------------------
  static const String notConfiguredTitle = 'Zugang nicht eingerichtet';
  static const String notConfiguredBody =
      'Dieser Bereich ist noch nicht eingerichtet. Wende dich an deine Praxis.';
```

**Zeile 29**
```dart
  /// Screenreader während die gespeicherte Sitzung geprüft wird [Vorschlag].
  static const String restoring = 'Anmeldung wird geprüft';
```

**Zeile 61**
```dart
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
```

**Zeile 84**
```dart
  /// Server, Zeitüberschreitung oder Unbekanntes bei der Anmeldung
  /// [Vorschlag, nicht im Brief].
  static const String signInFailedBody =
      'Die Anmeldung hat nicht geklappt. Versuche es noch einmal.';
```

**Zeile 99**
```dart
  /// Themenumschalter im Konto (Nutzerentscheidung 3) [Vorschlag].
  static const String themeLabel = 'Darstellung';
  static const String themeSystem = 'System';
  static const String themeLight = 'Hell';
  static const String themeDark = 'Dunkel';
```

**Zeile 175**
```dart
  /// Ersatzwort der Zeile „Hauptphysio“, wenn der Name nicht lädt [Vorschlag].
  static const String mainPhysioUnknown = 'Name nicht verfügbar';
  static String mainPhysioLine(String name) => 'Hauptphysio: $name';
```

**Zeile 202**
```dart
  /// Patient wird gelöscht (`deleting`) [Vorschlag].
  static const String statusDeleting = 'Wird gelöscht';
```

**Zeile 272**
```dart
  /// Fehlertexte der Felder, wenn „Anlegen“ mit Enter bei ungültiger Eingabe
  /// gesendet wird [Vorschlag, nicht im Brief].
  static const String firstNameRequired = 'Gib einen Vornamen ein';
  static const String injuryOrTemplateRequired =
      'Gib eine Verletzung ein oder wähle eine Vorlage';
```

**Zeile 304**
```dart
  /// Fehler beim Kopieren [Vorschlag, nicht im Brief].
  static const String linkCopyFailed = 'Link konnte nicht kopiert werden';
  static String shareText(String link) => 'Dein Zugang zu CuraOne: $link';
  static const String done = 'Fertig';
  static const String codeShownOnce =
      'Der Code wird nur jetzt angezeigt. Später kannst du einen neuen Code '
      'erzeugen.';
```

**Zeile 363**
```dart
  /// Ohne offenen Code und ohne Ablaufdatum bzw. beim Löschen [Vorschlag].
  static const String accessInvitedNoCode =
      'Eingeladen. Es gibt keinen gültigen Code.';
  static const String accessDeleting = 'Der Zugang wird gelöscht.';
```

**Zeile 379**
```dart
  /// Fehler im Dialog [Vorschlag].
  static const String regenerateFailed =
      'Neuer Code konnte nicht erzeugt werden';
```

**Zeile 395**
```dart
      'Physios konnten nicht geladen werden'; // [Vorschlag]
```

**Zeile 401**
```dart
  // Patientendaten (fünfte Zeile; Nutzerentscheidung 9) [Vorschlag]
  static const String rowPatientData = 'Patientendaten';
  static const String patientDataTitle = 'Patientendaten';
  static const String lastNameLabel = 'Nachname';
  static const String injuryLabel = 'Verletzung';
  static const String referenceDateLabel = 'Datum der Verletzung oder OP';
```

**Zeile 429**
```dart
  // mit [Vorschlag] gekennzeichnet.
  // -------------------------------------------------------------------------
  static const String planUnsaved = 'Nicht gespeichert';
  static const String planSaved = 'Gespeichert';
  static const String planSavingLive = 'Plan wird gespeichert';
  static const String planLoading = 'Plan wird geladen';
  static const String planLoadFailed = 'Plan konnte nicht geladen werden';
```

**Zeile 441**
```dart
  /// Kein Plan (keine aktive Verletzung) [Vorschlag].
  static const String noPlanTitle = 'Kein Plan vorhanden';
  static const String noPlanBody =
      'Für diesen Patienten gibt es keine aktive Verletzung mit Plan.';
```

**Zeile 475**
```dart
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
```

**Zeile 489**
```dart
  /// „Phase 1 bearbeiten“ für den Screenreader [Vorschlag].
  static String editPhaseOf(int number) => 'Phase $number bearbeiten';
  static String addExerciseTo(int number) =>
      'Übung zu Phase $number hinzufügen';
  static String phaseValue(int number, String title) =>
      '$number · ${title.trim().isEmpty ? phaseUntitled : title}';
```

**Zeile 505**
```dart
  /// Die aktuelle Phase rückt vor und lässt Phasen aus [Vorschlag].
  static String skipWarning(List<String> titles) => titles.length == 1
      ? 'Die Phase „${titles.first}“ wird übersprungen. Beim Patienten '
            'erscheint sie als ausgelassen, wenn dort keine Einheit erledigt '
            'wurde.'
      : 'Die Phasen ${titles.map((String t) => '„$t“').join(', ')} werden '
            'übersprungen. Beim Patienten erscheinen sie als ausgelassen, wenn '
            'dort keine Einheit erledigt wurde.';
```

**Zeile 596**
```dart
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
```

**Zeile 628**
```dart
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
```

**Zeile 649**
```dart
  // Vorlage (nur bei leerem Plan, Entscheidung E8) [Vorschlag]
  static const String applyTemplate = 'Vorlage übernehmen';
  static const String applyTemplateHint =
      'Eine Vorlage füllt den leeren Plan mit Phasen und Übungen.';
  static const String templateNoneAvailable = 'Keine Vorlagen vorhanden';
  static const String templateApplyFailed =
      'Vorlage konnte nicht übernommen werden';
```

**Zeile 665**
```dart
  /// Rückfrage vor „Neu laden“ [Vorschlag].
  static const String reloadDiscardBody =
      'Der Plan wird neu geladen. Deine Änderungen am Plan gehen dabei '
      'verloren.';
  static const String closedTitle = 'Dieser Plan ist abgeschlossen';
  static const String closedBody =
      'Die Verletzung ist abgeschlossen. Du kannst den Plan nur ansehen.';
  static const String planSaveFailed = 'Plan konnte nicht gespeichert werden';
  static const String changesKept = 'Deine Änderungen bleiben erhalten.';
```

**Zeile 675**
```dart
  /// Antwort ausgeblieben: unklar, ob gespeichert wurde [Vorschlag].
  static const String planSaveUnclearBody =
      'Es ist unklar, ob der Plan gespeichert wurde. Deine Änderungen bleiben '
      'erhalten. Versuche es noch einmal.';
```

**Zeile 680**
```dart
  /// Sitzung abgelaufen beim Speichern [Vorschlag].
  static const String planSaveSessionBody =
      'Deine Sitzung ist abgelaufen. Melde dich an und speichere dann noch '
      'einmal. Deine Änderungen bleiben erhalten.';
```

**Zeile 685**
```dart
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
```

**Zeile 738**
```dart
  // [Vorschlag] gekennzeichnet, was dort nicht steht.
  // -------------------------------------------------------------------------
  static const String recordTitle = 'Akte';
  static const String treatersHeading = 'Behandler';
  static const String appointmentsHeading = 'Termine';
  static const String historyHeading = 'Krankengeschichte';
  static const String addTreater = 'Behandler hinzufügen';
  static const String addAppointment = 'Termin hinzufügen';
  static const String addHistory = 'Eintrag hinzufügen';
```

**Zeile 768**
```dart
  /// Vorschlags-Chips (Entscheidung 12): Rolle und Art bleiben Freitext.
  static const String suggestionsLabel = 'Vorschläge'; // [Vorschlag]
  static const String roleSuggestionPhysio = 'Physio';
  static const String roleSuggestionDoctor = 'Arzt';
  static const String roleSuggestionOrtho = 'Orthopäde';
  static const String kindSuggestionFinding = 'Befund';
  static const String kindSuggestionOp = 'OP';
  static const String kindSuggestionAccident = 'Unfall';
```

**Zeile 777**
```dart
  /// Zeit statt Datum: nur Datum und Uhrzeit zusammen ergeben einen Termin.
  static const String timeRequired = 'Wähle eine Uhrzeit'; // [Vorschlag]
  static const String treaterRoleRequired = 'Gib eine Rolle ein';
  static const String treaterNameRequired = 'Gib einen Namen ein';
  static const String recTitleRequired = 'Gib einen Titel ein';
```

**Zeile 783**
```dart
  /// Fehlertext bei leerer „Art“ eines Eintrags der Krankengeschichte
  /// [Vorschlag, nicht im Brief].
  static const String recordKindRequired = 'Gib eine Art ein';
```

**Zeile 787**
```dart
  /// Datum der Krankengeschichte ist freiwillig ([dateClear] entfernt es).
  static const String recDateNone = 'Kein Datum'; // [Vorschlag]
```

**Zeile 796**
```dart
  /// Termin eines anderen Physios derselben Praxis [Vorschlag].
  static const String originPracticeReadOnly = 'Von deiner Praxis, nur lesen';
  static const String originPatientReadOnly = 'Vom Patienten, nur lesen';
  static const String noDate = 'ohne Datum';
```

**Zeile 812**
```dart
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
```

**Zeile 824**
```dart
  /// Rückfrage beim Schließen eines Formulars mit Eingaben [Vorschlag].
  static const String discardFormBody =
      'Deine Eingaben sind noch nicht '
      'gespeichert.';
```

**Zeile 829**
```dart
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
```

**Zeile 845**
```dart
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
```

**Zeile 895**
```dart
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
```

**Zeile 1134**
```dart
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
```

**Zeile 1293**
```dart
  // E-V3-12, F2-9b3). Wortlaute [Vorschlag] gelten mit der Freigabe des
  // Briefs. Zahlen in Texten sind Platzhalter; Grenzen und MB kommen aus
  // Konstanten der Logik. Bilder-Texte, die erst F2-9c1 verdrahtet, stehen
  // schon hier, damit die Bausteine vollständig sind.
  // -------------------------------------------------------------------------
  static const String exNew = 'Neue Übung';
  static const String exSourceLabel = 'Quelle';
  static const String exSourceAll = 'Alle';
  static const String exSourcePractice = 'Deine Praxis';
  static const String exSourceCatalog = 'Katalog';
  static String exSourceState(String name, bool selected) =>
      selected ? '$name, ausgewählt' : name;
  static const String exGroupPractice = 'Deine Praxis';
  static const String exGroupCatalog = 'Katalog von CuraOne';
  static const String exListLabel = 'Übungen';
  static const String exFilter = 'Filter';
  static String exFilterCount(int n) => 'Filter · $n';
  static String exFilterSemantics(int n) =>
      n == 0 ? exFilter : 'Filter, $n aktiv';
```

**Zeile 1411**
```dart
  /// [Vorschlag] Statuszeile, wenn die Übung selbst gespeichert ist und nur
  /// ein Folgeschritt (Bild, Zuweisung) offen ist.
  static const String exSavedOpen = 'Gespeichert, Folgeschritt offen';
  static const String exPreviewShow = 'Vorschau ansehen';
```

**Zeile 1436**
```dart
  /// Abschlussmeldung mit dem Hinweis, dass die Seite sich schließt [Vorschlag].
  static String exSavedImagesChanged(String saved) =>
      '$saved. $exImagesChangedElsewhere';
  static const String exImageRestoreFailed =
      'Das Bild wurde inzwischen gelöscht und lässt sich nicht zurückholen';
  static String exImageLimitHint(int max) =>
      'Eine Übung hat höchstens $max Bilder';
  static String exImageTitle(int n) => 'Bild $n';
  static String exImageTitleMain(int n) => 'Bild $n · Titelbild';
  static const String exImageStored = 'Gespeichert';
  static const String exImagePending = 'Noch nicht hochgeladen';
  static const String exImageRunning = 'Wird hochgeladen';
  static const String exImageFailed = 'Hochladen fehlgeschlagen';
  static const String exImageCancelled = 'Hochladen abgebrochen';
  static const String exImageReplacing = 'Wird beim Speichern ersetzt';
```

**Zeile 1465**
```dart
  /// Ursache „Höchstzahl der Bilder“ in der Bildzeile [Vorschlag].
  static const String exImageCauseLimit = 'Höchstzahl erreicht';
```

**Zeile 1468**
```dart
  /// Zeilenzustand, wenn eine Änderung (Lage, Reihenfolge, Beschreibung) eines
  /// gespeicherten Bildes nicht gespeichert wurde [Vorschlag].
  static const String exImageChangeFailed = 'Änderung nicht gespeichert';
  static String exImageProgress(int n, int total) =>
      'Bild $n von $total wird hochgeladen';
  static const String exImageWait = 'Warte, bis die Bilder hochgeladen sind';
  static String exFileTooLarge(String name, int mb) =>
      '$name ist zu groß. Erlaubt sind höchstens $mb\u00A0MB.';
  static String exFileFormat(String name) =>
      '$name hat ein nicht unterstütztes Format. Erlaubt sind JPEG, PNG und '
      'WebP.';
  static const String exPickFailed =
      'Die Dateiauswahl konnte nicht geöffnet werden.';
  static String exFilePixels(String name, int megapixels) =>
      '$name hat zu viele Bildpunkte. Erlaubt sind höchstens '
      '$megapixels\u00A0Megapixel.';
```

**Zeile 1608**
```dart
  /// Abschlusskarte, wenn nur das Entfernen von Bildern scheiterte; die Bilder
  /// sind noch da [Vorschlag].
  static String exImagesNotRemovedTitle(int n) => n == 1
      ? 'Übung gespeichert, 1 Bild nicht entfernt'
      : 'Übung gespeichert, $n Bilder nicht entfernt';
  static const String exImagesNotRemovedBody =
      'Das Bild ist noch vorhanden. Versuche das Entfernen noch einmal.';
```

**Zeile 1616**
```dart
  /// Nur Lage, Reihenfolge oder Beschreibung scheiterten [Vorschlag].
  static String exImagesNotChangedTitle(int n) => n == 1
      ? 'Übung gespeichert, 1 Bildänderung nicht'
      : 'Übung gespeichert, $n Bildänderungen nicht';
  static const String exImagesNotChangedBody =
      'Die Bilder stehen noch wie zuvor. Versuche das Speichern noch einmal.';
```

**Zeile 1623**
```dart
  /// Gemischte Fehler bei Bildern [Vorschlag].
  static String exImagesMixedTitle(int n) => n == 1
      ? 'Übung gespeichert, 1 Bildschritt fehlgeschlagen'
      : 'Übung gespeichert, $n Bildschritte fehlgeschlagen';
  static const String exImagesMixedBody =
      'Nicht alle Bildänderungen sind angekommen. Versuche das Speichern noch '
      'einmal.';
  static const String exAssignPartialTitle =
      'Übung gespeichert, Zuweisung nicht';
  static String exAssignPartialBody(int n) =>
      'Bei ${n == 1 ? '1 Patient' : '$n Patienten'} wurde nichts geändert. '
      'Die Übung steht in deiner Praxis zur Verfügung.';
  static const String exAssignFailedTitle = 'Zuweisung nicht möglich';
  static const String exAssignFailedBody =
      'Bei keinem Patienten wurde etwas geändert.';
```
