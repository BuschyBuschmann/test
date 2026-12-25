// Einstieg des Physio-Bereichs (Plan F2-7, nur Web; A6). Konfiguration wie
// die Patienten-App über `--dart-define` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`,
// optional `INVITE_LINK_BASE`):
//
//   flutter run -d chrome -t lib/main_physio.dart \
//     --dart-define-from-file=config/supabase.local.json
//
// Ohne Konfiguration zeigt er „Zugang nicht eingerichtet“ (kein Demo-Modus,
// A8). Nichts aus `lib/dev/` gelangt hierher (statische Regel 24). Der
// Physio-Bereich speichert lokal nur die Sitzung des Supabase-Clients und die
// Wahl des Themas; keine Patienten- oder Plandaten (A14).
//
// F2-7b2 liefert nur diesen minimalen Einstieg; Anmeldung, Shell und Seiten
// setzen ab F2-7c1 auf [PhysioEntryApp.home] auf.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'backend/physio_backend.dart';
import 'backend/physio_bootstrap.dart';
import 'backend/supabase_config.dart';
import 'data/key_value_store.dart';
import 'l10n/strings_physio_de.dart';
import 'logic/clock.dart';
import 'logic/display_settings.dart' show ThemeChoice;
import 'physio/exercises/exercise_image_tools.dart';
import 'physio/exercises/exercise_thumbnail_host.dart';
import 'physio/exercises/file_selector_image_picker.dart';
import 'physio/shell/physio_home.dart';
import 'physio/state/physio_scope.dart';
import 'physio/state/physio_session.dart';
import 'physio/state/physio_theme_controller.dart';
import 'theme/cura_colors.dart';
import 'theme/cura_metrics.dart';
import 'theme/cura_theme.dart';
import 'ui/components/notice_card.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final PhysioSession session = await buildPhysioSession(
    SupabaseConfig.fromEnvironment(),
  );
  final PhysioThemeController theme = PhysioThemeController(
    store: PrefsKeyValueStore(),
  );
  unawaited(theme.load());
  runApp(
    PhysioEntryApp(
      session: session,
      theme: theme,
      home: (BuildContext context) => const PhysioHome(),
      imagePicker: const FileSelectorImagePicker(),
    ),
  );
}

/// Sitzung des Einstiegs: ohne Konfiguration „nicht eingerichtet“, sonst mit
/// Supabase-Backend und Prüfung der gespeicherten Sitzung. [create] und
/// [clock] gibt es nur für Tests.
Future<PhysioSession> buildPhysioSession(
  SupabaseConfig? config, {
  Future<PhysioBackend?> Function(SupabaseConfig? config)? create,
  Clock? clock,
}) async {
  final Clock now = clock ?? DateTime.now;
  final PhysioBackend? backend = await (create ?? createPhysioBackend)(config);
  if (backend == null) return PhysioSession.notConfigured(clock: now);
  final PhysioSession session = PhysioSession(
    backend: backend,
    clock: now,
    inviteLinkBase: config?.inviteLinkBase,
  );
  unawaited(session.restore());
  return session;
}

/// `MaterialApp` des Physio-Bereichs: Thema aus [PhysioThemeController]
/// (System · Hell · Dunkel), Hoher Kontrast aus `MediaQuery`, Locale `de`.
class PhysioEntryApp extends StatefulWidget {
  const PhysioEntryApp({
    super.key,
    required this.session,
    required this.theme,
    this.home,
    this.wrapper,
    this.imagePicker,
  });

  final PhysioSession session;
  final PhysioThemeController theme;

  /// Inhalt bei vorhandener Konfiguration (ab F2-7c1: Anmeldung und Shell).
  final WidgetBuilder? home;

  /// Umhüllt den Inhalt **über** dem Thema (wie `previewWrapper` der
  /// Patienten-App): Die Prüfumgebung setzt hier Textskalierung und Hohen
  /// Kontrast, bevor das Thema sie liest. Im Produkt `null`.
  final Widget Function(BuildContext context, Widget child)? wrapper;

  /// Dateiauswahl des Systems für die Bilder der Übungen (Produkt:
  /// `FileSelectorImagePicker`); ohne sie gibt es kein „Bild hinzufügen“.
  final ExerciseImagePicker? imagePicker;

  @override
  State<PhysioEntryApp> createState() => _PhysioEntryAppState();
}

class _PhysioEntryAppState extends State<PhysioEntryApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.session.onResumed();
  }

  @override
  Widget build(BuildContext context) {
    return PhysioScope(
      session: widget.session,
      theme: widget.theme,
      child: ExerciseImagePickerScope(
        picker: widget.imagePicker,
        child: ExerciseThumbnailHost(
          thumbnails: widget.session.thumbnails,
          child: ListenableBuilder(
            listenable: widget.theme,
            builder: (BuildContext context, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              title: SP.appTitle,
              theme: CuraTheme.build(),
              themeAnimationDuration: Duration.zero,
              locale: const Locale('de'),
              supportedLocales: const <Locale>[Locale('de')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (BuildContext context, Widget? app) {
                Widget themed(BuildContext context) {
                  final Brightness brightness = switch (widget.theme.choice) {
                    ThemeChoice.light => Brightness.light,
                    ThemeChoice.dark => Brightness.dark,
                    ThemeChoice.system => MediaQuery.platformBrightnessOf(
                      context,
                    ),
                  };
                  return Theme(
                    data: CuraTheme.build(
                      brightness: brightness,
                      highContrast: MediaQuery.highContrastOf(context),
                    ),
                    child: app!,
                  );
                }

                final Widget Function(BuildContext, Widget)? wrap =
                    widget.wrapper;
                return wrap == null
                    ? themed(context)
                    : wrap(context, Builder(builder: themed));
              },
              home: _PhysioGate(home: widget.home),
            ),
          ),
        ),
      ),
    );
  }
}

/// Minimales Tor: ohne Konfiguration der Hinweis, sonst [home] (ab F2-7c1).
class _PhysioGate extends StatelessWidget {
  const _PhysioGate({this.home});

  final WidgetBuilder? home;

  @override
  Widget build(BuildContext context) {
    final PhysioSession session = PhysioScope.of(context);
    final CuraColors c = CuraColors.of(context);
    final Widget body;
    if (session.status == PhysioSessionStatus.notConfigured) {
      // Scrollbar: Die Karte nimmt ihre natürliche Höhe (sie füllt sonst die
      // Seite) und bleibt bei 200 % Schrift erreichbar.
      body = const SingleChildScrollView(
        padding: EdgeInsets.all(CuraSpace.pageMargin),
        child: NoticeCard(
          kind: NoticeKind.info,
          title: SP.notConfiguredTitle,
          message: SP.notConfiguredBody,
        ),
      );
    } else if (home != null) {
      return home!(context);
    } else {
      body = Semantics(
        label: session.status == PhysioSessionStatus.restoring
            ? SP.restoring
            : null,
        child: const SizedBox.expand(),
      );
    }
    // Material-Fläche für die Textstile (ohne sie malt Text mit dem gelben
    // Unterstrich des Frameworks).
    return Material(
      type: MaterialType.transparency,
      child: ColoredBox(
        color: c.page,
        child: SafeArea(
          child: Align(alignment: Alignment.topCenter, child: body),
        ),
      ),
    );
  }
}
