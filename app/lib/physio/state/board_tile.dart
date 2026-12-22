// Ladezustand einer Kachel der Patientenübersicht und der Historie (Plan
// F2-8, 2 „F2-8b2“; Brief E-V3-11, 7). Jede Kachel lädt für sich: Laden,
// Daten, Fehler. „Aktualisieren“ behält den alten Wert bis zur Antwort; scheitert
// es, bleibt der Wert mit dem Merker [Tile.stale] stehen („Nicht aktuell“).
// Unveränderlich; der Wert kann Gesundheitsdaten tragen, `toString` nennt ihn
// nie.
import '../../logic/physio_error_kind.dart';

enum TileStatus {
  /// Noch nie angefragt.
  initial,

  /// Erstes Laden (noch kein Wert).
  loading,

  /// Es gibt einen Wert (auch ein leerer).
  ready,

  /// Das erste Laden ist gescheitert (noch kein Wert).
  error,
}

class Tile<T> {
  const Tile._({
    required this.status,
    this.value,
    this.error,
    this.updatedAt,
    this.refreshing = false,
    this.stale = false,
  });

  /// Noch nicht angefragt.
  const Tile.initial() : this._(status: TileStatus.initial);

  final TileStatus status;

  /// Letzter erfolgreich geladener Wert; bleibt bei einem fehlgeschlagenen
  /// Aktualisieren erhalten.
  final T? value;

  /// Fehler des letzten Ladens (bei [stale] neben einem alten Wert).
  final PhysioErrorKind? error;

  /// Zeitpunkt (Uhr des Geräts) des Wertes.
  final DateTime? updatedAt;

  /// Ein Laden läuft, während schon ein Wert steht (Ring statt Austausch).
  final bool refreshing;

  /// Das letzte Aktualisieren ist gescheitert: [value] stammt vom Stand
  /// [updatedAt] und ist seitdem nicht bestätigt („Nicht aktuell“).
  final bool stale;

  bool get hasValue => status == TileStatus.ready;
  bool get isLoading => status == TileStatus.loading || refreshing;
  bool get hasError => status == TileStatus.error;

  /// Ein Laden beginnt: ohne Wert „loading“, mit Wert bleibt er stehen.
  Tile<T> begin() => hasValue
      ? Tile<T>._(
          status: TileStatus.ready,
          value: value,
          error: error,
          updatedAt: updatedAt,
          refreshing: true,
          stale: stale,
        )
      : Tile<T>._(status: TileStatus.loading);

  Tile<T> succeed(T newValue, DateTime at) =>
      Tile<T>._(status: TileStatus.ready, value: newValue, updatedAt: at);

  /// Das Laden ist gescheitert: ohne Wert „error“, mit Wert „veraltet“.
  Tile<T> fail(PhysioErrorKind kind) => hasValue
      ? Tile<T>._(
          status: TileStatus.ready,
          value: value,
          error: kind,
          updatedAt: updatedAt,
          stale: true,
        )
      : Tile<T>._(status: TileStatus.error, error: kind);

  /// Ersetzt den Wert, ohne ihn als neu geladen auszugeben (lokale Änderung
  /// nach einer bestätigten Schreibaktion).
  Tile<T> withValue(T newValue) => Tile<T>._(
    status: TileStatus.ready,
    value: newValue,
    error: error,
    updatedAt: updatedAt,
    refreshing: refreshing,
    stale: stale,
  );

  @override
  String toString() => 'Tile(${status.name})';
}
