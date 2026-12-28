// Texte des Redesigns v3 (Design-Brief v3 12.1, 12.2, 12.3 mit E-V3-2 und
// E-V3-4, UI-V3-64): Wortlaut der geänderten und neuen Konstanten, kein
// Ausrufezeichen, kein Punkt hinter kurzen Meldungen, nichts Entferntes mehr
// in `strings_de.dart`.
import 'dart:io';

import 'package:curaone/l10n/strings_de.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kurze Meldungen und Hinweise aus 12.1: kein Punkt am Ende.
const Map<String, String> _shortMessages = <String, String>{
  'opensToday': S.opensToday,
  'dataSaved': S.dataSaved,
  'loggedSnackbar': S.loggedSnackbar,
  'removedSnackbar': S.removedSnackbar,
  'dataDeleted': S.dataDeleted,
  'newDaySnackbar': S.newDaySnackbar,
  'noAppointments': S.noAppointments,
  'emptyExercises': S.emptyExercises,
  'pathLoadError': S.pathLoadError,
  'lookSheetHint': S.lookSheetHint,
  'exampleMamaLine2': S.exampleMamaLine2,
  'displayThemeHint': S.displayThemeHint,
};

void main() {
  group('12.1 Ändern', () {
    test('Wortlaut', () {
      expect(S.todayTitle, 'Heute');
      expect(S.opensToday, 'Öffnet heute');
      expect(S.dataSaved, 'Gespeichert');
      expect(S.loggedSnackbar, 'Eingetragen');
      expect(S.removedSnackbar, 'Entfernt');
      expect(S.dataDeleted, 'Alle Daten sind gelöscht');
      expect(S.newDaySnackbar, 'Neuer Tag, neues Programm');
      expect(S.noAppointments, 'Heute keine Termine');
      expect(S.emptyExercises, 'Heute noch nichts geplant');
      expect(S.pathLoadError, 'Dein Pfad konnte nicht geladen werden');
      expect(S.lookSheetHint, 'Gilt für die ganze App');
      expect(
        S.displaySoundHint,
        'Gilt für Timer und Pausen im Training. Alles steht auch auf dem Bildschirm.',
      );
      expect(S.exampleMamaLine2, 'Schön, dass du dranbleibst');
      expect(S.displayWorldLabel, 'Himmel');
      expect(
        S.displayWorldHint,
        'Automatisch folgt der Tageszeit. Du kannst auch einen festen Himmel '
        'wählen.',
      );
      expect(S.displayThemeHint, 'Folgt deinem Gerät oder deiner Wahl');
      expect(S.checkupCount, '6 kurze Fragen');
    });

    test('Titel von Heute enthält keinen Namen (UI-V3-65)', () {
      expect(S.todayTitle, isNot(contains(',')));
      expect(S.todayTitle, 'Heute');
    });

    test('kein Punkt hinter kurzen Meldungen und Hinweisen', () {
      for (final MapEntry<String, String> e in _shortMessages.entries) {
        expect(e.value.endsWith('.'), isFalse, reason: e.key);
        expect(e.value.endsWith('!'), isFalse, reason: e.key);
      }
    });

    test('Bleibt: mehrsätzige Texte und Abkürzungen behalten ihre Punkte', () {
      expect(S.hintDone, endsWith('.'));
      expect(S.displaySoundHint, endsWith('.'));
      expect(S.displayVibrationHint, 'Gilt für Timer und Pausen im Training.');
      expect(S.dataSavedRecomputed, 'Gespeichert. Pfad neu berechnet.');
      expect(S.repsThreeTwelve, '3 × 12 Wdh.');
      expect(S.repsThirtySeconds, '3 × 30 Sek.');
    });
  });

  group('12.2 Entfernen', () {
    final String source = File('lib/l10n/strings_de.dart').readAsStringSync();

    test('displayReduceTransparency samt Hinweis ist weg', () {
      expect(source, isNot(contains('displayReduceTransparency')));
      expect(source, isNot(contains('Transparenz reduzieren')));
      expect(source, isNot(contains('ohne Weichzeichner')));
    });

    test('weekGoalLeft entfällt (E-V3-2)', () {
      expect(source, isNot(contains('weekGoalLeft')));
      expect(source, isNot(contains('icebergWeeksLimit')));
    });

    test('Wort „Welt“ kommt in den Darstellungs-Texten nicht mehr vor', () {
      expect(S.displayWorldLabel, isNot(contains('Welt')));
      expect(S.displayWorldHint, isNot(contains('Welt')));
      expect(S.displayThemeHint, isNot(contains('Welt')));
    });
  });

  group('12.3 Neu', () {
    test('Darstellung', () {
      expect(S.displayThemeSection, 'Thema');
      expect(S.displayTodayView, 'Heute-Ansicht');
      expect(S.todayViewBoard, 'Anzeigetafel');
      expect(S.todayViewCards, 'Kartenstapel');
      expect(S.displayPathView, 'Pfad-Ansicht');
      expect(S.pathViewIceberg, 'Eisberg');
      expect(S.pathViewSchedule, 'Spielplan');
      expect(S.displaySkySection, 'Himmel im Eisberg');
      expect(S.displaySoundVibration, 'Ton und Vibration');
      expect(S.selected, 'Ausgewählt');
    });

    test('Tafel (E-V3-2)', () {
      expect(S.statStreak, 'Streak');
      expect(S.unitDays, 'Tage');
      expect(S.statWeekGoal, 'Wochenziel');
      expect(S.ofN(4), 'von 4');
      expect(S.statRts, 'Return to Sport');
      expect(S.unitWeeks, 'Wochen');
      expect(S.rtsThisWeek, 'diese Woche');
      expect(
        S.boardLabel(12, 2, 4, 'Trainingstag 3', 'das Ziel-Training', 7),
        'Streak, 12 Tage. Wochenziel, 2 von 4 Trainings. Heute Trainingstag '
        '3, danach das Ziel-Training. Return to Sport in 7 Wochen.',
      );
      expect(S.unitTrainingDay(3), 'Trainingstag 3');
      expect(S.unitGoalTraining, 'Ziel-Training');
      expect(S.unitPhaseEnd, 'Phasen-Abschluss');
      expect(S.unitBoss, 'Return to Sport');
      expect(S.weekGoalCount(2, 4), 'Wochenziel · 2 von 4 Trainings');
      expect(S.unitsWord, 'Trainings');
      expect(S.nextUnit('Ziel-Training'), 'Als Nächstes: Ziel-Training');
      expect(
        S.goalTrainingHint,
        'Das Ziel-Training ist das vierte Training der Woche. Danach ist das '
        'Wochenziel geschafft.',
      );
      expect(S.bossDone, 'Return to Sport geschafft');
      expect(
        S.nodeWeekProgress(5, 2, 4),
        'Woche 5, aktuell, 2 von 4 Trainings',
      );
    });

    test('Eisberg je Phase (E-V3-4)', () {
      expect(S.icebergPhaseTab(2), 'Phase 2');
      expect(S.icebergGoalTab, 'Ziel');
      expect(
        S.phaseTabLabel(2, S.statusCurrent, 2, 4),
        'Phase 2, aktuell, Reiter 2 von 4',
      );
      expect(
        S.phaseTabLabel(1, S.phaseTabDone, 1, 4),
        'Phase 1, geschafft, Reiter 1 von 4',
      );
      expect(
        S.phaseTabLabel(3, S.statusLocked, 3, 4),
        'Phase 3, gesperrt, Reiter 3 von 4',
      );
      expect(S.phaseEndAfterWeek(8), 'nach Woche 8');
      expect(S.toCurrentPhase, 'Zur aktuellen Phase');
      expect(S.phaseDoneWeeks(1, 4), 'Phase 1 geschafft · 4 Wochen');
      expect(S.phaseComesInWeek(3, 9), 'Phase 3 · kommt in Woche 9');
      expect(S.rtsLastTraining, 'Heute · dein letztes Training im Plan');
      expect(S.allPhasesDone(3), 'Alle 3 Phasen geschafft');
      expect(
        S.phaseTooLongHint(13),
        'Diese Phase hat 13 Wochen. Du siehst sie als Spielplan.',
      );
    });

    test('Heute, Spielplan, Abschluss, Bewertung', () {
      expect(S.checkupSkip, 'Heute nicht');
      expect(S.checkupGo, 'Los');
      expect(S.checkupDone, 'Check-up erledigt');
      expect(S.openExercises(3), '3\u00A0Übungen\u00A0offen');
      expect(S.openExercises(1), '1\u00A0Übung\u00A0offen');
      expect(S.openExercises(0), '0\u00A0Übungen\u00A0offen');
      expect(S.exerciseOfN(2, 3), 'Übung\u00A02\u00A0von\u00A03');
      expect(S.setOfN(2, 3), 'Satz\u00A02\u00A0von\u00A03');
      expect(S.finishedToday, 'Fertig für heute');
      expect(S.allExercises, 'Alle Übungen');
      expect(S.nextUp, 'als Nächstes');
      expect(S.prevExercise, 'Vorige');
      expect(S.nextExercise, 'Nächste');
      expect(S.tableWeek, 'Woche');
      expect(S.tableDay(2), 'Tag 2');
      expect(S.tableGoal, 'Ziel');
      expect(S.dayToday(3), 'Tag 3 heute');
      expect(S.phaseDone(1), 'Phase 1 geschafft');
      expect(S.nodeLabel(4, 'erledigt'), 'Woche 4, erledigt');
      expect(S.start, 'Starten');
      expect(S.doneTitle, 'Geschafft');
      expect(S.weekGoalDone, 'Wochenziel geschafft');
      expect(S.toCheckup, 'Weiter zum Check-up');
      expect(S.later, 'Später');
      expect(S.repUndo, 'Eine Wiederholung zurück');
      expect(
        <String>[S.rating1, S.rating2, S.rating3, S.rating4, S.rating5],
        <String>['sehr schlecht', 'schlecht', 'okay', 'gut', 'sehr gut'],
      );
      expect(S.ratingLabel('gut', 4, false), 'gut, 4 von 5, nicht ausgewählt');
      expect(S.ratingLabel('gut', 4, true), 'gut, 4 von 5, ausgewählt');
      expect(S.selectedValue('gut'), 'Ausgewählt: gut');
      expect(S.pinned, 'Angeheftet');
    });
  });

  group('Ausgelassene Phase (E-V3-7, Abschnitt 5)', () {
    final Map<String, String> texts = <String, String>{
      'statusSkipped': S.statusSkipped,
      'statusPartial': S.statusPartial,
      'phaseTabSkipped': S.phaseTabSkipped,
      'phaseTabPartial': S.phaseTabPartial,
      'phaseSkipped': S.phaseSkipped(2),
      'phasePartial': S.phasePartial(2),
      'phaseEndDone': S.phaseEndDone,
      'phaseEndSkipped': S.phaseEndSkipped,
      'skippedCardLine': S.skippedCardLine,
      'hintSkippedDay': S.hintSkippedDay,
      'hintSkippedWeek': S.hintSkippedWeek,
      'hintSkippedPhase': S.hintSkippedPhase,
      'hintPartialPhase': S.hintPartialPhase,
      'phasesDoneOf': S.phasesDoneOf(2, 3),
      'tabSkipped': S.phaseTabLabel(1, S.phaseTabSkipped, 1, 4),
      'tabPartial': S.phaseTabLabel(1, S.phaseTabPartial, 1, 4),
      'goalTabPartial': S.goalTabLabel(S.phaseTabPartial, 4, 4),
    };

    test('Wortlaut', () {
      expect(S.statusPartial, 'teilweise');
      expect(S.phaseTabSkipped, 'ausgelassen');
      expect(S.phaseTabPartial, 'teilweise erledigt');
      expect(S.phaseSkipped(2), 'Phase 2 ausgelassen');
      expect(S.phasePartial(3), 'Phase 3 teilweise erledigt');
      expect(S.phaseEndDone, 'Abschluss erledigt');
      expect(S.phaseEndSkipped, 'Abschluss ausgelassen');
      expect(
        S.skippedCardLine,
        'Das ist okay. Mach mit der aktuellen Einheit weiter.',
      );
      expect(
        S.hintSkippedDay,
        'Diesen Tag hast du ausgelassen. Das ist okay. '
        'Mach mit der aktuellen Einheit weiter.',
      );
      expect(
        S.hintSkippedWeek,
        'Diese Woche hast du ausgelassen. Das ist okay. '
        'Mach mit der aktuellen Einheit weiter.',
      );
      expect(
        S.hintSkippedPhase,
        'Diese Phase hast du ausgelassen. Das ist okay. '
        'Mach mit der aktuellen Einheit weiter.',
      );
      expect(
        S.hintPartialPhase,
        'Diese Phase hast du nur teilweise erledigt. Das ist okay. '
        'Mach mit der aktuellen Einheit weiter.',
      );
      expect(S.phasesDoneOf(2, 3), '2 von 3 Phasen geschafft');
      expect(
        S.phaseTabLabel(1, S.phaseTabSkipped, 1, 4),
        'Phase 1, ausgelassen, Reiter 1 von 4',
      );
      expect(
        S.phaseTabLabel(1, S.phaseTabPartial, 1, 4),
        'Phase 1, teilweise erledigt, Reiter 1 von 4',
      );
    });

    test('Satzzeichen: Hinweise mit Punkt, Kurztexte ohne', () {
      for (final String k in <String>[
        'skippedCardLine',
        'hintSkippedDay',
        'hintSkippedWeek',
        'hintSkippedPhase',
        'hintPartialPhase',
      ]) {
        expect(texts[k]!.endsWith('.'), isTrue, reason: k);
      }
      for (final String k in <String>[
        'statusPartial',
        'phaseTabSkipped',
        'phaseTabPartial',
        'phaseSkipped',
        'phasePartial',
        'phaseEndDone',
        'phaseEndSkipped',
        'phasesDoneOf',
      ]) {
        expect(texts[k]!.endsWith('.'), isFalse, reason: k);
      }
    });

    test('Textsuche: kein Ausrufezeichen, kein Emoji, kein Haken', () {
      final RegExp emoji = RegExp(
        r'[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]',
        unicode: true,
      );
      for (final MapEntry<String, String> e in texts.entries) {
        expect(e.value, isNot(contains('!')), reason: e.key);
        expect(emoji.hasMatch(e.value), isFalse, reason: e.key);
        expect(e.value, isNot(contains('✓')), reason: e.key);
      }
    });

    test('Textsuche: keine Zahl verpasster Einheiten, kein Schuldton', () {
      // Einzige Zahl in diesen Texten ist die Phasennummer bzw. „N von M
      // Phasen“; nie „N Tage/Wochen/Einheiten/Trainings“ im Zusammenhang mit
      // Ausgelassenem.
      final RegExp missedCount = RegExp(
        r'\d+\s*(Tage|Tagen|Wochen|Einheiten|Trainings|Übungen)',
      );
      final RegExp blame = RegExp(
        r'verpass|versäum|leider|schuld|Rückstand|aufgegeben|nicht geschafft|'
        r'zu wenig|nachholen|fehl',
        caseSensitive: false,
      );
      for (final MapEntry<String, String> e in texts.entries) {
        expect(missedCount.hasMatch(e.value), isFalse, reason: e.key);
        expect(blame.hasMatch(e.value), isFalse, reason: e.key);
      }
      // Auch kein neuer Quelltext-Eintrag mit Schuldton.
      final String source = File('lib/l10n/strings_de.dart').readAsStringSync();
      final List<String> hits = <String>[
        for (final String line in source.split('\n'))
          if (!line.trimLeft().startsWith('//') &&
              RegExp(
                r'verpass|versäum|leider|schuld',
                caseSensitive: false,
              ).hasMatch(line))
            line.trim(),
      ];
      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  });

  test('Löschen ohne Bestätigung sagt keine Löschung zu (F2-10g)', () {
    expect(
      S.csDetachedText,
      'Dieses Gerät ist nicht mehr verbunden, die Daten hier wurden entfernt. '
      'Ob beim Physio-Zugang alles gelöscht ist, konnten wir nicht bestätigen.',
    );
    expect(S.deleteErrorDetachedLocal, isNot(contains('gelöscht')));
    expect(S.csLostOtherText, contains('wurden nicht übertragen'));
  });

  group('Textregeln (UI-V3-64)', () {
    final String source = File('lib/l10n/strings_de.dart').readAsStringSync();

    test('kein Ausrufezeichen in einem Text von strings_de.dart', () {
      final List<String> hits = <String>[];
      for (final String line in source.split('\n')) {
        final String code = line.trimLeft();
        if (code.startsWith('//')) continue;
        if (code.contains('!')) hits.add(code);
      }
      expect(hits, isEmpty, reason: hits.join('\n'));
    });

    test('keine Begrüßung mit Namen im Titel von Heute', () {
      expect(source, isNot(contains("'Heute, ")));
    });

    test(
      'Beispiele für Satzzeichen: Meldungen ohne Punkt, Sätze mit Punkt',
      () {
        expect(S.goalTrainingHint.endsWith('.'), isTrue);
        expect(S.phaseTooLongHint(13).endsWith('.'), isTrue);
        expect(S.phaseDoneWeeks(1, 4).endsWith('.'), isFalse);
        expect(S.rtsLastTraining.endsWith('.'), isFalse);
      },
    );
  });
  group('F2-4b2 Texte (A5, A10, Erratum 6)', () {
    final Map<String, String> texts = <String, String>{
      'syncNoticeTitle1': S.syncNoticeTitle(1),
      'syncNoticeTitle3': S.syncNoticeTitle(3),
      'syncNoticeBody1': S.syncNoticeBody(1),
      'syncNoticeBody3': S.syncNoticeBody(3),
      'syncRetry': S.syncRetry,
      'syncSentAnnouncement': S.syncSentAnnouncement,
      'syncDismiss': S.syncDismiss,
      'todayNothingPlanned': S.todayNothingPlanned,
      'todayAllRemoved': S.todayAllRemoved,
      'planPendingBodyToday': S.planPendingBodyToday,
      'exerciseCheckLabelOff': S.exerciseCheckLabel('Brücke', false),
      'exerciseCheckLabelOn': S.exerciseCheckLabel('Brücke', true),
      'exerciseCheckHintOn': S.exerciseCheckHintOn,
      'exerciseCheckHintOff': S.exerciseCheckHintOff,
      'finishedTodayEarlyLabel': S.finishedTodayEarlyLabel(2),
      'finishedTodayHint': S.finishedTodayHint,
      'summaryDone': S.summaryDone(3, 4),
      'summaryStreak1': S.summaryStreak(1),
      'summaryStreak5': S.summaryStreak(5),
      'summaryClose': S.summaryClose,
      'boardSentenceWeek': S.boardSentenceWeek(5, 9),
    };

    test('Wortlaut', () {
      expect(S.syncNoticeTitle(1), 'Ein Eintrag konnte nicht gesendet werden.');
      expect(S.syncNoticeTitle(3), '3 Einträge konnten nicht gesendet werden.');
      expect(
        S.syncNoticeBody(1),
        'Er bleibt auf diesem Gerät. Die App versucht es weiter.',
      );
      expect(S.syncRetry, 'Nochmal senden');
      expect(S.syncSentAnnouncement, 'Gesendet.');
      expect(S.todayNothingPlanned, 'Heute noch nichts geplant.');
      expect(S.todayAllRemoved, 'Du hast alle Übungen für heute entfernt.');
      expect(
        S.planPendingBodyToday,
        'Sobald er fertig ist, siehst du hier deine Übungen für heute. Schau '
        'später noch einmal vorbei.',
      );
      expect(S.exerciseCheckLabel('Brücke', true), 'Übung Brücke, erledigt');
      expect(S.exerciseCheckLabel('Brücke', false), 'Übung Brücke, offen');
      expect(S.finishedToday, 'Fertig für heute');
      expect(S.summaryDone(3, 4), '3 von 4 Übungen erledigt');
      expect(S.summaryStreak(1), 'Streak: 1 Tag');
      expect(S.summaryStreak(5), 'Streak: 5 Tage');
      expect(S.summaryClose, 'Fertig');
    });

    test(
      'boardSentenceWeek: Demo unverändert „von 12“, sonst Gesamtwochen',
      () {
        expect(S.boardSentenceWeek(5), 'Woche 5 von 12.');
        expect(S.boardSentenceWeek(5, 9), 'Woche 5 von 9.');
      },
    );

    test('Textsuche: kein Emoji, kein Ausrufezeichen, keine Zahl, kein Schuldton', () {
      final RegExp emoji = RegExp(
        r'[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]',
        unicode: true,
      );
      final RegExp blame = RegExp(
        r'verpasst|versäumt|leider|schon wieder|nicht geschafft|Fehler|falsch',
        caseSensitive: false,
      );
      for (final MapEntry<String, String> e in texts.entries) {
        expect(e.value, isNotEmpty, reason: e.key);
        expect(e.value.contains('!'), isFalse, reason: e.key);
        expect(emoji.hasMatch(e.value), isFalse, reason: e.key);
        expect(blame.hasMatch(e.value), isFalse, reason: e.key);
      }
    });

    test('A10 nennt keine Details, Werte oder Stimmung', () {
      final String all = <String>[
        S.syncNoticeTitle(1),
        S.syncNoticeTitle(2),
        S.syncNoticeBody(1),
        S.syncNoticeBody(2),
      ].join(' ').toLowerCase();
      for (final String w in <String>[
        'stimmung',
        'schmerz',
        'check-up',
        'ergebnis',
        'invalid',
      ]) {
        expect(all, isNot(contains(w)), reason: w);
      }
    });

    test('Heute zeigt nie „ausgelassen“ oder „teilweise“ in neuen Texten', () {
      for (final MapEntry<String, String> e in texts.entries) {
        expect(e.value, isNot(contains('ausgelassen')), reason: e.key);
        expect(e.value, isNot(contains('teilweise')), reason: e.key);
        expect(e.value, isNot(contains('Alle Phasen')), reason: e.key);
      }
    });
  });
  group('F2-4b3 Akte (B3-A14)', () {
    final Map<String, String> texts = <String, String>{
      'recordTitle': S.recordTitle,
      'recordCardPlan': S.recordCardPlan,
      'recordCardTreaters': S.recordCardTreaters,
      'recordCardAppointments': S.recordCardAppointments,
      'recordCardHistory': S.recordCardHistory,
      'recordCurrent': S.recordCurrent,
      'recordPlanUpdated': S.recordPlanUpdated('3. September 2026'),
      'recordWeeks1': S.recordWeeks(1),
      'recordWeeks4': S.recordWeeks(4),
      'recordExercises1': S.recordExercises(1),
      'recordExercises6': S.recordExercises(6),
      'recordNoInjury': S.recordNoInjury,
      'recordPlanPendingBody': S.recordPlanPendingBody,
      'recordNoTreaters': S.recordNoTreaters,
      'recordNoAppointments': S.recordNoAppointments,
      'recordNoHistory': S.recordNoHistory,
      'recordLoadError': S.recordLoadError,
      'recordReadOnlyFromPhysio': S.recordReadOnlyFromPhysio,
      'recordFromYou': S.recordFromYou,
      'recordUpcoming': S.recordUpcoming,
      'recordPast': S.recordPast,
      'historyKindOp': S.historyKindOp,
      'historyKindFinding': S.historyKindFinding,
      'historyKindAccident': S.historyKindAccident,
      'historyNoDate': S.historyNoDate,
      'appointmentAdd': S.appointmentAdd,
      'appointmentSheetNew': S.appointmentSheetNew,
      'appointmentSheetEdit': S.appointmentSheetEdit,
      'appointmentFieldTitle': S.appointmentFieldTitle,
      'appointmentFieldDate': S.appointmentFieldDate,
      'appointmentFieldTime': S.appointmentFieldTime,
      'appointmentFieldLocation': S.appointmentFieldLocation,
      'appointmentErrorTitle': S.appointmentErrorTitle,
      'appointmentErrorDate': S.appointmentErrorDate,
      'appointmentErrorTime': S.appointmentErrorTime,
      'appointmentSave': S.appointmentSave,
      'appointmentDelete': S.appointmentDelete,
      'appointmentDeleteTitle': S.appointmentDeleteTitle,
      'appointmentDeleteBody': S.appointmentDeleteBody,
      'appointmentSavedSnackbar': S.appointmentSavedSnackbar,
      'appointmentDeletedSnackbar': S.appointmentDeletedSnackbar,
      'appointmentSavedAnnouncement': S.appointmentSavedAnnouncement,
      'appointmentDeletedAnnouncement': S.appointmentDeletedAnnouncement,
      'appointmentEditLabel': S.appointmentEditLabel('Kontrolle'),
      'appointmentDate': S.appointmentDate('Mi', 14, 'Okt.'),
      'rowLabelPhysio': S.recordAppointmentLabel(
        category: 'Physio',
        title: 'Kontrolle',
        date: 'Mi, 14. Okt.',
        time: '14:30',
        fromPhysio: true,
      ),
      'rowLabelOwn': S.recordAppointmentLabel(
        category: 'Termin',
        title: 'Arzt',
        date: 'Mi, 14. Okt.',
        time: '14:30',
        fromPhysio: false,
        status: S.statusWaiting,
      ),
    };

    test('kein Emoji, kein Ausrufezeichen, kein „Beispiel“, nicht leer', () {
      final RegExp emoji = RegExp(
        r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]',
        unicode: true,
      );
      for (final MapEntry<String, String> e in texts.entries) {
        expect(e.value, isNotEmpty, reason: e.key);
        expect(e.value.contains('!'), isFalse, reason: e.key);
        expect(emoji.hasMatch(e.value), isFalse, reason: e.key);
        expect(
          e.value.toLowerCase(),
          isNot(contains('beispiel')),
          reason: e.key,
        );
      }
    });

    test('Snackbars ohne Punkt, Ansagen mit Punkt (Brief 8)', () {
      expect(S.appointmentSavedSnackbar.endsWith('.'), isFalse);
      expect(S.appointmentDeletedSnackbar.endsWith('.'), isFalse);
      expect(S.appointmentSavedAnnouncement.endsWith('.'), isTrue);
      expect(S.appointmentDeletedAnnouncement.endsWith('.'), isTrue);
    });

    test('Wortlaut nach Plan und Freigabe', () {
      expect(S.recordTitle, 'Mein Plan und meine Verletzung');
      expect(S.recordWeeks(1), '1 Woche');
      expect(S.recordWeeks(4), '4 Wochen');
      expect(S.recordExercises(1), '1 Übung');
      expect(S.recordExercises(6), '6 Übungen');
      expect(S.recordReadOnlyFromPhysio, 'Von deinem Physio, nur lesen');
      expect(S.appointmentDeleteTitle, 'Termin löschen?');
      expect(
        texts['rowLabelPhysio'],
        'Termin, Physio, Kontrolle, Mi, 14. Okt., 14:30 Uhr, '
        'von deinem Physio, nur lesen',
      );
      expect(
        texts['rowLabelOwn'],
        'Termin, Arzt, Mi, 14. Okt., 14:30 Uhr, von dir, '
        'Wartet auf Verbindung',
      );
    });

    test('Regel 10: kein Satz beginnt mit „Sie“', () {
      final RegExp sie = RegExp(r'(^|[.!?]\s+)Sie\b');
      for (final MapEntry<String, String> e in texts.entries) {
        expect(sie.hasMatch(e.value), isFalse, reason: e.key);
      }
    });
  });
}
