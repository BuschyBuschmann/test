// Zugangsanzeige (Brief E-V3-10, 7.3, 8.3): weiße Kachel mit QR-Code, der Code
// in Barlow Condensed, der Link, „Teilen“ mit Rückfall „Link kopieren“ und
// „Fertig“. Dieselbe Anzeige zeigt den Code nach „Anlegen“ und nach „Neuen Code
// erzeugen“. Ein abgelaufener Code zeigt keinen QR-Code, sondern „Neuen Code
// erzeugen“.
//
// Der Code und der Link bleiben im Arbeitsspeicher dieses Widgets: keine
// Ablage, kein Log, kein Teil des Semantik-Labels des QR-Codes. Sie gehen nur
// an das System (Teilen) oder in die Zwischenablage, wenn der Physio es will.
import 'package:flutter/material.dart' show SelectableText;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/access_tile.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_snackbar.dart';
import '../../ui/components/notice_card.dart';
import '../shell/physio_chrome.dart';
import '../shell/placeholder_pages.dart';
import '../state/new_patient_controller.dart' show AccessCode;
import '../state/physio_scope.dart';
import 'invite_sharing.dart';

/// Ganze Seite der Zugangsanzeige.
class AccessScreen extends StatefulWidget {
  const AccessScreen({
    super.key,
    required this.initial,
    required this.title,
    required this.onDone,
    this.onRegenerate,
    this.sharer = const SystemInviteSharer(),
  });

  /// Der Code, mit dem die Seite öffnet.
  final AccessCode initial;

  /// „Zugang für Jonas“ bzw. „Neuer Code für Jonas“.
  final String title;

  /// „Fertig“ und Zurück.
  final VoidCallback onDone;

  /// „Neuen Code erzeugen“ bei abgelaufenem Code; liefert den neuen Code oder
  /// `null` bei einem Fehler. Ohne Angabe fehlt der Knopf.
  final Future<AccessCode?> Function()? onRegenerate;

  final InviteSharer sharer;

  @override
  State<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends State<AccessScreen> {
  late AccessCode _code = widget.initial;
  final GlobalKey _shareKey = GlobalKey(debugLabel: 'Teilen');
  bool _regenerating = false;
  bool _regenerateFailed = false;
  bool _sharing = false;
  int _regenerateToken = 0;

  PhysioUnsavedGuard? _guard;

  bool _nothingUnsaved() => false;
  bool _isBusy() => _regenerating;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final PhysioUnsavedGuard? g = PhysioShellScope.maybeOf(context)?.guard;
    if (identical(g, _guard)) return;
    _guard?.unregister(_nothingUnsaved);
    _guard = g;
    // Verlassen während „Neuen Code erzeugen“ verlöre den neuen Code.
    _guard?.register(_nothingUnsaved, isBusy: _isBusy);
  }

  @override
  void dispose() {
    _regenerateToken++;
    _guard?.unregister(_nothingUnsaved);
    super.dispose();
  }

  SnackbarController? get _snack =>
      PhysioShellScope.maybeOf(context)?.snackbars;

  Future<void> _copy() async {
    final String? link = _code.link;
    if (link == null) return;
    String text = SP.linkCopied;
    try {
      await Clipboard.setData(ClipboardData(text: link));
    } on Object {
      text = SP.linkCopyFailed;
    }
    if (!mounted) return;
    _snack?.show(CuraSnackbarMessage(text: text));
  }

  Rect? _origin() {
    final RenderObject? box = _shareKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _share() async {
    final String? link = _code.link;
    if (link == null || _sharing) return;
    _sharing = true;
    try {
      await widget.sharer.share(SP.shareText(link), origin: _origin());
    } on Object {
      // Rückfall: Das System-Teilen ist gescheitert, der Link wird kopiert.
      await _copy();
    } finally {
      _sharing = false;
    }
  }

  Future<void> _regenerate() async {
    final Future<AccessCode?> Function()? regenerate = widget.onRegenerate;
    if (_regenerating || regenerate == null) return;
    final int token = ++_regenerateToken;
    setState(() {
      _regenerating = true;
      _regenerateFailed = false;
    });
    AccessCode? next;
    try {
      next = await regenerate();
    } on Object {
      next = null;
    }
    if (!mounted || token != _regenerateToken) return;
    setState(() {
      _regenerating = false;
      if (next == null) {
        _regenerateFailed = true;
      } else {
        _code = next;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final DateTime now = PhysioScope.of(context).clock();
    final bool expired = !_code.expiresAt.isAfter(now);
    final Widget page = PhysioPageFrame(
      docTitle: SP.docTitle(widget.title),
      maxWidth: CuraPhysioDim.singleColumnMax,
      builder: (BuildContext context, double width) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: CuraSpace.s6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PhysioBackRow(label: SP.listTitle, onPressed: widget.onDone),
            PhysioHeading(title: widget.title),
            const SizedBox(height: CuraSpace.s4),
            if (expired)
              ..._expired(context, now)
            else
              ..._active(context, now),
            const SizedBox(height: CuraSpace.s2),
            CuraTextButton(label: SP.done, onPressed: widget.onDone),
          ],
        ),
      ),
    );
    return PopScope(canPop: !_regenerating, child: page);
  }

  List<Widget> _active(BuildContext context, DateTime now) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final DateTime exp = _code.expiresAt.toLocal();
    final String? link = _code.link;
    final bool canShare = widget.sharer.canShare;
    return <Widget>[
      Text(
        SP.accessIntro(_code.firstName),
        style: t.body.copyWith(color: c.text2),
      ),
      const SizedBox(height: CuraSpace.s4),
      Center(
        child: AccessTile(
          data: link ?? _code.code,
          label: SP.qrLabel(_code.firstName),
        ),
      ),
      const SizedBox(height: CuraSpace.s4),
      Text(SP.codeLabel, style: t.secondary.copyWith(color: c.text2)),
      Semantics(
        container: true,
        label: SP.codeSpoken(_code.code),
        excludeSemantics: true,
        child: SelectableText(
          _code.code,
          style: t.codeField.copyWith(
            color: c.text1,
            letterSpacing: CuraPhysioDim.codeLetterSpacing,
          ),
        ),
      ),
      const SizedBox(height: CuraSpace.s2),
      Text(
        SP.validUntil(SP.dateShort(exp.year, exp.month, exp.day, now.year)),
        style: t.secondary.copyWith(color: c.text2),
      ),
      if (link != null) ...<Widget>[
        const SizedBox(height: CuraSpace.s3),
        Text(SP.linkLabel, style: t.secondary.copyWith(color: c.text2)),
        SelectableText(link, style: t.secondary.copyWith(color: c.text1)),
        const SizedBox(height: CuraSpace.s4),
        if (canShare) ...<Widget>[
          KeyedSubtree(
            key: _shareKey,
            child: PrimaryButton(
              label: SP.share,
              icon: CuraIcons.share,
              onPressed: _share,
            ),
          ),
          const SizedBox(height: CuraSpace.s2),
          SecondaryButton(
            label: SP.copyLink,
            icon: CuraIcons.copy,
            onPressed: _copy,
          ),
        ] else
          PrimaryButton(
            label: SP.copyLink,
            icon: CuraIcons.copy,
            onPressed: _copy,
          ),
      ],
      const SizedBox(height: CuraSpace.s3),
      Text(SP.codeShownOnce, style: t.secondary.copyWith(color: c.text2)),
    ];
  }

  List<Widget> _expired(BuildContext context, DateTime now) {
    final DateTime exp = _code.expiresAt.toLocal();
    final bool canRegenerate = widget.onRegenerate != null;
    return <Widget>[
      NoticeCard(
        kind: NoticeKind.info,
        icon: CuraIcons.alertTriangle,
        title: SP.statusCodeExpired,
        message: SP.accessExpired(
          SP.dateShort(exp.year, exp.month, exp.day, now.year),
        ),
      ),
      if (_regenerateFailed) ...<Widget>[
        const SizedBox(height: CuraSpace.s3),
        const NoticeCard(
          kind: NoticeKind.error,
          title: SP.regenerateFailed,
          message: '',
        ),
      ],
      if (canRegenerate) ...<Widget>[
        const SizedBox(height: CuraSpace.s4),
        PrimaryButton(
          label: _regenerateFailed ? SP.retry : SP.regenerate,
          busy: _regenerating,
          busyStatus: SP.regenerateBusy,
          onPressed: _regenerate,
        ),
      ],
    ];
  }
}
