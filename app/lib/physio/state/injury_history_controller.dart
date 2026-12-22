// Historie der Verletzungen (Plan F2-8, PB-G, 2 „F2-8b2“; Brief E-V3-11, 5).
// Die Liste lädt über `v_injury_history`, das Detail einer Verletzung
// (Schmerzverlauf, Notizen) erst beim Öffnen. Beides sind [Tile]s: Laden,
// Fehler, Wert; „Aktualisieren“ behält den alten Wert.
//
// Rennen: Je Liste und je Verletzung zählt nur die Antwort des zuletzt
// gestarteten Ladens; nach [discard] und [dispose] kommt keine mehr an. Der
// Controller gehört zu **einem** Patienten.
import 'package:flutter/foundation.dart';

import '../../backend/physio_backend.dart';
import '../../logic/clock.dart';
import '../../logic/injury_history.dart';
import '../../logic/pain_series.dart';
import '../../logic/patient_board.dart' show notesNewestFirst;
import 'board_tile.dart';
import 'physio_errors.dart';
import 'physio_session.dart';

class InjuryHistoryController extends ChangeNotifier implements SessionBound {
  InjuryHistoryController(this._session, this.patientId) {
    _session.register(this);
  }

  final PhysioSession _session;
  final String patientId;

  Tile<List<InjuryRecord>> _list = const Tile<List<InjuryRecord>>.initial();
  final Map<String, Tile<InjuryDetail>> _details =
      <String, Tile<InjuryDetail>>{};
  final Map<String, int> _detailRequests = <String, int>{};
  int _listRequest = 0;
  bool _disposed = false;

  /// Die Verletzungen, laufende zuerst, dann neueste zuerst (`sortInjuries`).
  Tile<List<InjuryRecord>> get list => _list;

  LocalDay get _today => LocalDay.from(_session.clock());

  /// Anzeigewerte aller Verletzungen (Zeitraum, Dauer, Trainingstreue, Phase),
  /// in der Reihenfolge der Liste; leer ohne geladene Liste.
  List<InjurySummary> get summaries =>
      summarizeHistory(_list.value ?? const <InjuryRecord>[], _today);

  /// Detail einer Verletzung (Schmerzverlauf, Notizen); noch nicht geladen:
  /// [TileStatus.initial].
  Tile<InjuryDetail> detailOf(String injuryId) =>
      _details[injuryId] ?? const Tile<InjuryDetail>.initial();

  /// Schmerzverlauf einer Verletzung von ihrem Beginn bis zum Abschluss bzw.
  /// heute (Brief 5: bis 60 Tage je Tag, länger je Woche über
  /// [PainSeries.weekly]); `null`, solange das Detail fehlt.
  PainSeries? painSeriesOf(String injuryId) {
    final InjuryDetail? detail = detailOf(injuryId).value;
    if (detail == null) return null;
    for (final InjurySummary s in summaries) {
      if (s.record.injuryId == injuryId) {
        return PainSeries.build(
          detail.pain,
          from: s.record.startedOn,
          to: s.endDay,
        );
      }
    }
    return null;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// Lädt die Liste („Historie öffnen“, „Neu laden“, „Nochmal versuchen“).
  Future<void> load() async {
    final int request = ++_listRequest;
    _list = _list.begin();
    _changed();
    try {
      final List<InjuryRecord> rows = await _session.run(
        (PhysioBackend b) => b.loadInjuryHistory(patientId),
      );
      if (request != _listRequest || _disposed) return;
      _list = _list.succeed(sortInjuries(rows), _session.clock());
    } on Object catch (e) {
      if (request != _listRequest || _disposed) return;
      _list = _list.fail(physioErrorOf(e));
    }
    _changed();
  }

  /// Lädt das Detail einer Verletzung (Karte geöffnet, „Nochmal versuchen“).
  Future<void> loadDetail(String injuryId) async {
    final int request = (_detailRequests[injuryId] ?? 0) + 1;
    _detailRequests[injuryId] = request;
    _details[injuryId] = detailOf(injuryId).begin();
    _changed();
    try {
      final InjuryDetail detail = await _session.run(
        (PhysioBackend b) => b.loadInjuryDetail(patientId, injuryId),
      );
      if (request != _detailRequests[injuryId] || _disposed) return;
      _details[injuryId] = detailOf(injuryId).succeed(
        InjuryDetail(
          injuryId: injuryId,
          pain: detail.pain,
          notes: notesNewestFirst(detail.notes),
        ),
        _session.clock(),
      );
    } on Object catch (e) {
      if (request != _detailRequests[injuryId] || _disposed) return;
      _details[injuryId] = detailOf(injuryId).fail(physioErrorOf(e));
    }
    _changed();
  }

  @override
  void discard() {
    _listRequest++;
    for (final String id in _detailRequests.keys.toList()) {
      _detailRequests[id] = _detailRequests[id]! + 1;
    }
    _list = const Tile<List<InjuryRecord>>.initial();
    _details.clear();
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _listRequest++;
    for (final String id in _detailRequests.keys.toList()) {
      _detailRequests[id] = _detailRequests[id]! + 1;
    }
    _session.unregister(this);
    super.dispose();
  }
}
