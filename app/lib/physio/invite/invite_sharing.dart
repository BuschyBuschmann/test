// Teilen und Kopieren des Einladungslinks (Brief E-V3-10, 7.3). Das System-
// Teilen (`share_plus`) liegt hinter [InviteSharer], damit die Oberfläche in
// Tests ohne Plattform läuft und der Rückfall „Link kopieren“ prüfbar bleibt.
// Der Link kommt nie in einen Speicher oder ein Log: er geht nur an das System
// oder in die Zwischenablage, wenn der Physio es auslöst.
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

import 'web_share_probe_stub.dart'
    if (dart.library.js_interop) 'web_share_probe_web.dart';

abstract class InviteSharer {
  const InviteSharer();

  /// Kann diese Plattform teilen? Sonst entfällt „Teilen“ und „Link kopieren“
  /// wird die Hauptaktion.
  bool get canShare;

  /// Öffnet das System-Teilen mit [text]. [origin] ist der Knopf (iPad). Wirft
  /// bei einem Fehler; die Oberfläche weicht dann auf Kopieren aus.
  Future<void> share(String text, {Rect? origin});
}

/// System-Teilen bzw. Web-Share über `share_plus`.
class SystemInviteSharer extends InviteSharer {
  const SystemInviteSharer();

  @override
  bool get canShare => !kIsWeb || browserCanShare();

  @override
  Future<void> share(String text, {Rect? origin}) async {
    await SharePlus.instance.share(
      ShareParams(text: text, sharePositionOrigin: origin),
    );
  }
}
