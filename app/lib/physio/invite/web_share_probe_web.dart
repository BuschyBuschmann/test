// Prüft im Browser, ob `navigator.share` (Web-Share) vorhanden ist. Ohne sie
// würde `share_plus` auf eine E-Mail ausweichen; die Zugangsanzeige bietet
// dann stattdessen „Link kopieren“ als Hauptaktion an.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

bool browserCanShare() {
  final JSAny? navigator = globalContext['navigator'];
  if (navigator == null || !navigator.isA<JSObject>()) return false;
  return (navigator as JSObject).has('share');
}
