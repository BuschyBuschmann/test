// `DataSheet` „Deine Daten“ (Design-Brief v3 7.12; Plan 4.4, 6.3; UI-46 bis
// 58): Profil ändern (Name, Verletzung, Datum) und alle Daten löschen. Ein
// Sheet (`CuraSheetRoute`) mit festem Kopf, scrollendem Mittelteil und fester
// Fußleiste („Speichern“, `PrimaryButton`). Opak (`card`), kein Blur.
//
// - Dieselben Bausteine wie im Onboarding (UI-53, Code-Regel 6): `InputField`,
//   `ChoiceCard`, `DateField`; kein Manny, keine Mikrofon-Zeile.
// - „Speichern“ ist aktiv, wenn der Entwurf vom gespeicherten Stand abweicht, der
//   Name nach dem Trimmen nicht leer ist, ein Typ und ein Datum (nicht in der
//   Zukunft) gesetzt sind (`ProfileDraft.canSave`, UI-54).
// - Schließen mit ungespeicherten Änderungen (X, Zurück, Escape, Scrim,
//   Wegwischen auf dem Kopf): `PopScope(canPop: false)` fängt jeden Weg ab und
//   öffnet „Änderungen verwerfen?“ (UI-57). Ohne Änderungen schließt das Sheet
//   direkt.
// - Speichern: `AppController.updateProfile`; das Sheet schließt mit dem
//   Ergebnis, die Shell setzt die Folgen um (Tageswechsel). Rückmeldung nur als
//   Ansage („Gespeichert. Pfad neu berechnet.“): auf dem Pfad gibt es keine
//   Snackbar (K2). Streak, Freezes und Heute-Änderungen bleiben (Logik in
//   `lib/logic/profile.dart`); der Pfad wird neu berechnet und ohne Puls auf die
//   aktuelle Unit zentriert.
// - „Alle Daten löschen und neu starten“ öffnet den `DeleteDialog`.
// - Ganz unten steht der Link „Datenschutzerklärung“ (SK-1): er öffnet die
//   Platzhalterseite aus dem Onboarding über dem Sheet; der Entwurf bleibt.
// - Öffnen/Schließen und Fokusrückgabe an das Icon in der Pfad-Kopfzeile
//   übernimmt `HomeShellState.openDataSheet`.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../l10n/strings_de.dart';
import '../../logic/clock.dart';
import '../../logic/date_format.dart';
import '../../logic/injury_type.dart';
import '../../logic/profile.dart';
import '../../state/app_controller.dart';
import '../../logic/framework.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/choice_card.dart';
import '../components/input_field.dart';
import '../components/notice_card.dart';
import '../components/probe_keys.dart';
import '../components/sheet_title_bar.dart';
import '../onboarding/step4_date.dart' show DatePickerRange;
import '../routes/app_routes.dart';
import '../routes/cura_sheet_route.dart';
import '../routes/cura_date_picker.dart';
import '../routes/route_focus.dart';
import 'delete_dialog.dart';
import 'discard_dialog.dart';

class DataSheet extends StatefulWidget {
  const DataSheet({super.key});

  /// Die Sheet-Route; Ergebnis ist das [ProfileUpdateResult] nach „Speichern“,
  /// sonst `null`.
  static CuraSheetRoute<ProfileUpdateResult?> route(BuildContext context) {
    return CuraSheetRoute<ProfileUpdateResult?>(
      context: context,
      routeLabel: S.dataSheetTitle,
      builder: (BuildContext context) => const DataSheet(),
    );
  }

  @override
  State<DataSheet> createState() => _DataSheetState();
}

class _DataSheetState extends State<DataSheet> {
  late ProfileDraft _draft;
  late final TextEditingController _name;
  late final TextEditingController _other;
  final FocusNode _dateFocus = FocusNode(debugLabel: 'Datum');
  final FocusNode _deleteFocus = FocusNode(debugLabel: 'Alle Daten löschen');
  final FocusNode _privacyFocus = FocusNode(debugLabel: 'Datenschutzerklärung');
  bool _discardOpen = false;

  AppController get _controller =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  @override
  void initState() {
    super.initState();
    _draft = ProfileDraft.fromState(_controller.state);
    _name = TextEditingController(text: _draft.name);
    _other = TextEditingController(text: _draft.injuryOther);
  }

  @override
  void dispose() {
    _name.dispose();
    _other.dispose();
    _dateFocus.dispose();
    _deleteFocus.dispose();
    _privacyFocus.dispose();
    super.dispose();
  }

  void _update(ProfileDraft draft) => setState(() => _draft = draft);

  Future<void> _pickDate() async {
    final AppController c = _controller;
    final DatePickerRange range = DatePickerRange.from(
      today: c.today,
      saved: _draft.injuryDate,
    );
    final DateTime? picked = await showCuraDatePicker(
      context: context,
      initialDate: range.initial,
      firstDate: range.first,
      lastDate: range.last,
      currentDate: DateTime(c.today.year, c.today.month, c.today.day),
    );
    if (!mounted) return;
    if (picked != null) {
      _update(_draft.copyWith(injuryDate: LocalDay.from(picked)));
    }
    _dateFocus.requestFocus();
  }

  /// Schließversuch mit ungespeicherten Änderungen: „Änderungen verwerfen?“.
  Future<void> _confirmDiscard() async {
    if (_discardOpen) return;
    _discardOpen = true;
    final NavigatorState navigator = Navigator.of(context);
    final bool? discard = await navigator.push<bool>(
      DiscardDialog.route(context),
    );
    _discardOpen = false;
    // Verwerfen schließt das Sheet; die Felder gehen mit ihm unter (nichts
    // wurde gespeichert).
    if (discard == true && mounted) navigator.pop();
  }

  void _save() {
    final AppController c = _controller;
    final ProfileUpdateResult result = c.updateProfile(_draft);
    if (!result.saved) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      result.pathRecomputed ? S.dataSavedRecomputed : S.dataSaved,
      Directionality.of(context),
    );
    Navigator.of(context).pop(result);
  }

  Future<void> _openDelete() {
    return pushReturningFocus<void>(
      Navigator.of(context),
      DeleteDialog.route(context),
      trigger: _deleteFocus,
    );
  }

  /// Öffnet die Datenschutz-Platzhalterseite aus dem Onboarding. Das Sheet
  /// bleibt darunter offen, der Entwurf bleibt erhalten; der Fokus kehrt an den
  /// Eintrag zurück.
  Future<void> _openPrivacy() {
    return pushReturningFocus<void>(
      Navigator.of(context),
      AppRoutes.privacy(context),
      trigger: _privacyFocus,
    );
  }

  static const List<(InjuryType, String)> _types = <(InjuryType, String)>[
    (InjuryType.acl, S.injuryAcl),
    (InjuryType.ankle, S.injuryAnkle),
    (InjuryType.muscle, S.injuryMuscle),
    (InjuryType.other, S.injuryOther),
  ];

  Widget _injuryCard(int i) {
    final (InjuryType type, String title) = _types[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: CuraSpace.s3),
      child: ChoiceCard(
        title: title,
        selected: _draft.injuryType == type,
        index: i + 1,
        total: _types.length,
        onSelected: () => _update(_draft.copyWith(injuryType: type)),
      ),
    );
  }

  /// Abschnittsüberschrift (`body`, `text2`), Überschrift für den Screenreader.
  Widget _section(String title) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      header: true,
      child: Text(title, style: t.body.copyWith(color: c.text2)),
    );
  }

  /// Abschnitt „Daten löschen“ samt Trennlinie. `Offstage` statt `if`: die
  /// Struktur bleibt gleich, die Felder darüber behalten Element, Fokus und
  /// Eingabeverbindung, wenn die Tastatur erscheint. Ausgeblendet nimmt der
  /// Abschnitt weder Platz, noch Fokus, noch Semantik.
  Widget _deleteSection({required bool showDelete, String? text}) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography type = CuraTypography.of(context);
    return Offstage(
      offstage: !showDelete,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: CuraSpace.s6),
          SizedBox(
            height: CuraSize.hairline,
            child: ColoredBox(color: colors.hair),
          ),
          const SizedBox(height: CuraSpace.s6),
          _section(S.dataDeleteLabel),
          const SizedBox(height: CuraSpace.s2),
          Text(
            text ?? S.dataDeleteText,
            style: type.body.copyWith(color: colors.text2),
          ),
          const SizedBox(height: CuraSpace.s3),
          SecondaryButton(
            label: S.dataDeleteButton,
            icon: CuraIcons.trash,
            focusNode: _deleteFocus,
            onPressed: _openDelete,
          ),
        ],
      ),
    );
  }

  /// Eine lesbare Angabe unter ihrer Abschnittsüberschrift.
  Widget _readOnly(String? value) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography type = CuraTypography.of(context);
    return Text(
      value ?? S.dataValueMissing,
      style: type.body.copyWith(color: colors.text1),
    );
  }

  /// Backend-Modus (A11): Name, Verletzung und Datum kommen vom Physio und
  /// sind nur lesbar; es gibt weder Entwurf noch „Speichern“. Löschen und
  /// Datenschutz bleiben.
  Widget _buildBound(BuildContext context, BackendSession session) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography type = CuraTypography.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final Framework? framework = session.framework;
    final String first = framework?.patient.firstName.trim() ?? '';
    final String last = framework?.patient.lastName?.trim() ?? '';
    final String name = <String>[
      if (first.isNotEmpty) first,
      if (last.isNotEmpty) last,
    ].join(' ');
    final Injury? injury = framework?.injury;
    final String label = injury?.label.trim() ?? '';
    final bool largeText =
        scaler.scale(CuraSize.textScaleUnit) >= CuraSize.textScaleScrollAlong;
    final bool compact = largeText || CuraSheetScope.compactOf(context);
    final bool showDelete =
        !(CuraSheetScope.compactOf(context) &&
            CuraSheetScope.keyboardVisibleOf(context));
    return CuraSheetFrame(
      header: SheetTitleBar(
        title: S.dataSheetTitle,
        subtitle: compact ? null : S.dataSheetSubtitleBackend,
      ),
      body: Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (compact)
              Text(
                S.dataSheetSubtitleBackend,
                style: type.secondary.copyWith(color: colors.text2),
              )
            else
              const SizedBox.shrink(),
            SizedBox(height: compact ? CuraSpace.s4 : CuraSpace.s2),
            _section(S.dataProfileLabel),
            const SizedBox(height: CuraSpace.s2),
            _readOnly(name.isEmpty ? null : name),
            const SizedBox(height: CuraSpace.s6),
            _section(S.dataInjuryLabel),
            const SizedBox(height: CuraSpace.s2),
            _readOnly(label.isEmpty ? null : label),
            const SizedBox(height: CuraSpace.s6),
            _section(S.dataDateLabel),
            const SizedBox(height: CuraSpace.s2),
            _readOnly(
              injury == null ? null : formatDateFull(injury.referenceDate),
            ),
            _deleteSection(
              showDelete: showDelete,
              text: S.dataDeleteTextBackend,
            ),
            const SizedBox(height: CuraSpace.s4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: CuraTextButton(
                label: S.dataPrivacyEntry,
                focusNode: _privacyFocus,
                onPressed: _openPrivacy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography type = CuraTypography.of(context);
    final BackendSession? session = SessionScope.maybeOf(context);
    if (session != null) return _buildBound(context, session);
    final bool dirty = _draft.isDirty(c.state);
    final bool canSave = _draft.canSave(c.state, c.today);
    final LocalDay? date = _draft.injuryDate;
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return PopScope(
      // Jeder Weg des Schließens läuft über `maybePop` (Zurück, Escape, Scrim,
      // Wischen) und landet hier.
      canPop: !dirty,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _confirmDiscard();
      },
      child: Builder(
        builder: (BuildContext context) {
          // Große Schrift oder wenig Platz: der Untertitel läuft im Scrollbereich
          // mit (bei wenig Platz der ganze Kopf, siehe `CuraSheetFrame`).
          final bool largeText =
              scaler.scale(CuraSize.textScaleUnit) >=
              CuraSize.textScaleScrollAlong;
          final bool compact = largeText || CuraSheetScope.compactOf(context);
          // Wenig Platz und Tastatur sichtbar (kleines Gerät, große Schrift): der
          // Abschnitt „Daten löschen“ entfällt, solange die Tastatur steht. Der
          // lange Löschen-Button (vier Zeilen) bliebe sonst höher als der
          // Scrollbereich, und beim Schreiben tippt ihn niemand. Mit der
          // Tastatur verschwindet auch diese Einschränkung.
          final bool showDelete =
              !(CuraSheetScope.compactOf(context) &&
                  CuraSheetScope.keyboardVisibleOf(context));
          final Widget subtitle = Text(
            S.dataSheetSubtitle,
            style: type.secondary.copyWith(color: colors.text2),
          );
          return CuraSheetFrame(
            header: SheetTitleBar(
              title: S.dataSheetTitle,
              subtitle: compact ? null : S.dataSheetSubtitle,
            ),
            body: Padding(
              padding: const EdgeInsets.only(bottom: CuraSpace.s2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Feste Kindpositionen (der Fokus eines Feldes übersteht den
                  // Wechsel zwischen normal und kompakt).
                  if (compact) subtitle else const SizedBox.shrink(),
                  SizedBox(height: compact ? CuraSpace.s4 : CuraSpace.s2),
                  _section(S.dataProfileLabel),
                  const SizedBox(height: CuraSpace.s2),
                  InputField(
                    label: S.nameLabel,
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    autofillHints: const <String>[AutofillHints.givenName],
                    onChanged: (String v) => _update(_draft.copyWith(name: v)),
                  ),
                  const SizedBox(height: CuraSpace.s6),
                  _section(S.dataInjuryLabel),
                  const SizedBox(height: CuraSpace.s2),
                  Semantics(
                    container: true,
                    explicitChildNodes: true,
                    label: S.dataInjuryLabel,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (int i = 0; i < _types.length; i++) _injuryCard(i),
                      ],
                    ),
                  ),
                  if (_draft.injuryType == InjuryType.other)
                    InputField(
                      label: S.injuryOtherLabel,
                      controller: _other,
                      textInputAction: TextInputAction.done,
                      onChanged: (String v) =>
                          _update(_draft.copyWith(injuryOther: v)),
                    ),
                  if (_draft.injuryType != null &&
                      _draft.injuryType != InjuryType.acl) ...<Widget>[
                    const SizedBox(height: CuraSpace.s2),
                    // Nur ansagen, wenn der Typ im Entwurf gerade geändert
                    // wurde, nicht beim Öffnen mit gespeichertem Typ.
                    Semantics(
                      container: true,
                      label: S.injuryNoOwnPath,
                      excludeSemantics: true,
                      liveRegion:
                          _draft.injuryType !=
                          _controller.state.onboarding.injuryType,
                      child: const NoticeCard(
                        kind: NoticeKind.info,
                        message: S.injuryNoOwnPath,
                      ),
                    ),
                  ],
                  const SizedBox(height: CuraSpace.s6),
                  _section(S.dataDateLabel),
                  const SizedBox(height: CuraSpace.s2),
                  DateField(
                    valueText: date == null ? null : formatDateFull(date),
                    focusNode: _dateFocus,
                    onPressed: _pickDate,
                  ),
                  const SizedBox(height: CuraSpace.s4),
                  MergeSemantics(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(top: CuraSpace.s1),
                          child: CuraIcon(CuraIcons.info, color: colors.text2),
                        ),
                        const SizedBox(width: CuraSpace.s2),
                        Expanded(
                          child: Text(
                            S.dataRecomputeNote,
                            style: type.secondary.copyWith(color: colors.text2),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _deleteSection(showDelete: showDelete),
                  const SizedBox(height: CuraSpace.s4),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: CuraTextButton(
                      label: S.dataPrivacyEntry,
                      focusNode: _privacyFocus,
                      onPressed: _openPrivacy,
                    ),
                  ),
                ],
              ),
            ),
            footer: PrimaryButton(
              key: ProbeKeys.primary,
              label: S.dataSave,
              onPressed: canSave ? _save : null,
            ),
          );
        },
      ),
    );
  }
}
