// Komponenten-Goldens des Redesigns v3 (Plan 5.2, V3-2): vier Tafeln
// (Anzeigetafel, Knöpfe und Wahl, Hinweise und Zeilen, Leiste und Icons) je in
// hell, dunkel und Hoher Kontrast (hell/dunkel) = 16 Bilder
// `components_<tafel>_<variante>.png`. Kandidaten: Erzeugung mit
// `--update-goldens`, Sichtung durch den `ui-designer` (V3-R), gesammelte
// Freigabe nach V3-K. Referenz ist ausschließlich diese Linux-Umgebung.
// Dazu (V3-8, Plan 5.2): Manny-Posen je Variante (`manny_poses_<look>.png`, 2).
@Tags(<String>['golden'])
library;

import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/theme/cura_typography.dart';
import 'package:curaone/ui/components/appointment_row.dart';
import 'package:curaone/ui/components/avatar.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_card.dart';
import 'package:curaone/ui/components/choice_card.dart';
import 'package:curaone/logic/manny_look.dart';
import 'package:curaone/ui/components/info_chip.dart';
import 'package:curaone/ui/components/manny.dart';
import 'package:curaone/ui/components/notice_card.dart';
import 'package:curaone/ui/components/scoreboard.dart';
import 'package:curaone/ui/components/segment_bar.dart';
import 'package:curaone/ui/components/segmented.dart';
import 'package:curaone/ui/components/settings_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

const double _w = 390;

Future<void> _golden(
  WidgetTester tester,
  String group,
  double height,
  Widget Function(BuildContext) board,
  String variant,
  Brightness brightness,
  bool hc,
) async {
  setViewport(tester, Size(_w, height));
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: CuraTheme.build(brightness: brightness, highContrast: hc),
      locale: const Locale('de'),
      supportedLocales: const <Locale>[Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: Builder(
          builder: (BuildContext context) => ColoredBox(
            color: CuraColors.of(context).page,
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: board(context),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await expectLater(
    find.byType(Scaffold),
    matchesGoldenFile('goldens/components_${group}_$variant.png'),
  );
}

Widget _pad(List<Widget> children) => Padding(
  padding: const EdgeInsets.all(16),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (final Widget w in children) ...<Widget>[
        w,
        const SizedBox(height: 12),
      ],
    ],
  ),
);

Widget _label(BuildContext context, String text) => Text(
  text,
  style: CuraTypography.of(context).meta
      .copyWith(color: CuraColors.of(context).text2),
);

Widget _board(BuildContext context) {
  final CuraColors c = CuraColors.of(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Scoreboard(
        title: 'Heute',
        subtitle: 'Mittwoch, 7. Oktober · Woche 5 · Trainingstag 3',
        chips: InfoChip(
          icon: CuraIcons.snowflake,
          label: '2',
          tone: InfoChipTone.board,
        ),
        cells: <Widget>[
          const StatCell(label: 'Streak', value: '12', unit: 'Tage'),
          StatCell(
            label: 'Wochenziel',
            value: '2',
            unit: 'von 4',
            bar: const SegmentBar(
              count: 4,
              filled: 2,
              todayIndex: 2,
              starIndex: 3,
              tone: SegmentBarTone.board,
            ),
          ),
          const StatCell(label: 'Return to Sport', value: '7', unit: 'Wochen'),
        ],
      ),
      _pad(<Widget>[
        _label(context, 'SegmentBar · card'),
        const SegmentBar(count: 4, filled: 2, todayIndex: 2, starIndex: 3),
        _label(context, 'SegmentBar · lead'),
        CuraCard(
          tone: CuraCardTone.lead,
          child: const SegmentBar(
            count: 3,
            filled: 1,
            tone: SegmentBarTone.lead,
          ),
        ),
        _label(context, 'Chips'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            InfoChip(
              icon: CuraIcons.flame,
              label: '12',
              iconColor: c.isDark ? c.reward : c.leadText,
            ),
            InfoChip(icon: CuraIcons.snowflake, label: '2'),
            InfoChip(
              icon: CuraIcons.pause,
              label: 'Wartet auf Verbindung',
              tone: InfoChipTone.waiting,
            ),
          ],
        ),
        _label(context, 'Karten: card, raised, lead, floating'),
        const CuraCard(child: Text('card')),
        const CuraCard(tone: CuraCardTone.raised, child: Text('raised')),
        const CuraCard(floating: true, child: Text('floating')),
      ]),
    ],
  );
}

Widget _buttonsBoard(BuildContext context) => _pad(<Widget>[
  PrimaryButton(label: 'Weiter', onPressed: () {}),
  PrimaryButton(
    label: 'Training starten',
    meta: '2 Übungen offen',
    start: true,
    onPressed: () {},
  ),
  const PrimaryButton(label: 'Deaktiviert', onPressed: null),
  SecondaryButton(label: 'Nochmal versuchen', onPressed: () {}),
  SecondaryButton(
    label: 'Eigene Übung',
    icon: CuraIcons.plus,
    onPressed: () {},
  ),
  Align(
    alignment: Alignment.centerLeft,
    child: CuraTextButton(label: 'Heute nicht', onPressed: () {}),
  ),
  Segmented<int>(
    value: 1,
    onChanged: (int _) {},
    options: const <SegmentedOption<int>>[
      SegmentedOption<int>(value: 0, label: 'System'),
      SegmentedOption<int>(value: 1, label: 'Hell'),
      SegmentedOption<int>(value: 2, label: 'Dunkel'),
    ],
  ),
  Row(
    children: <Widget>[
      Expanded(
        child: ChoiceCard(
          title: 'Anzeigetafel',
          selected: true,
          index: 1,
          total: 2,
          onSelected: () {},
          preview: Builder(
            builder: (BuildContext c) => SizedBox(
              height: 48,
              child: ColoredBox(color: CuraColors.of(c).lead),
            ),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: ChoiceCard(
          title: 'Kartenstapel',
          selected: false,
          index: 2,
          total: 2,
          onSelected: () {},
          preview: Builder(
            builder: (BuildContext c) => SizedBox(
              height: 48,
              child: ColoredBox(color: CuraColors.of(c).raised),
            ),
          ),
        ),
      ),
    ],
  ),
]);

Widget _noticesBoard(BuildContext context) => _pad(<Widget>[
  const NoticeCard(
    kind: NoticeKind.info,
    title: 'Hinweis',
    message: 'Dein Physio stellt deinen Plan noch zusammen',
  ),
  const NoticeCard(
    kind: NoticeKind.stale,
    title: 'Nicht aktuell',
    message: 'Zuletzt aktualisiert vor 2 Stunden',
  ),
  NoticeCard(
    kind: NoticeKind.error,
    message: 'Dein Pfad konnte nicht geladen werden',
    action: SecondaryButton(label: 'Nochmal versuchen', onPressed: () {}),
  ),
  const NoticeCard(kind: NoticeKind.sync, message: 'Wird abgeglichen'),
  const NoticeCard(
    kind: NoticeKind.fixedHint,
    message: 'Bei starken Schmerzen höre auf und melde dich',
  ),
  const AppointmentRow(
    kind: AppointmentKind.physio,
    kindLabel: 'Physio',
    title: 'Kniekontrolle',
    time: '14:30',
    exampleLabel: 'Beispiel',
  ),
  const AppointmentRow(
    kind: AppointmentKind.doctor,
    kindLabel: 'Arzt',
    title: 'Nachuntersuchung',
    time: '09:00',
  ),
  const AppointmentRow(
    kind: AppointmentKind.deadline,
    kindLabel: 'Frist',
    title: 'Formular abgeben',
    time: '17:00',
  ),
  SettingsRow(
    title: 'Himmel',
    value: 'Automatisch',
    icon: CuraIcons.route,
    onPressed: () {},
  ),
  Builder(
    builder: (BuildContext c) => Row(
      children: <Widget>[
        const Avatar(initials: 'AB'),
        const SizedBox(width: 12),
        const Avatar(initials: 'MK', size: 48),
      ],
    ),
  ),
]);

Widget _navBoard(BuildContext context) {
  final CuraColors c = CuraColors.of(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      _pad(<Widget>[
        _label(context, 'Icons 24 dp, Strich 1,75 dp'),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: <Widget>[
            for (final CuraIconData i in CuraIcons.all)
              CuraIcon(i, color: c.text1, size: CuraIconSize.nav),
          ],
        ),
        _label(context, 'Icons 20 dp, gefüllt: Start, Stern, Pokal, Fahne'),
        Wrap(
          spacing: 12,
          children: <Widget>[
            for (final CuraIconData i in <CuraIconData>[
              CuraIcons.play,
              CuraIcons.star,
              CuraIcons.trophy,
              CuraIcons.flag,
            ])
              CuraIcon(i, color: c.text1, filled: true),
          ],
        ),
        _label(context, 'Gesichter 32 dp (Stufe 1 bis 5)'),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            for (int l = 1; l <= 5; l++)
              CuraRatingFace(
                level: l,
                color: c.text1,
                highContrast: c.highContrast,
              ),
          ],
        ),
      ]),
      BottomNav(
        selectedIndex: 1,
        onSelected: (int _) {},
        items: <BottomNavItem>[
          BottomNavItem(icon: CuraIcons.route, label: 'Pfad'),
          BottomNavItem(icon: CuraIcons.today, label: 'Heute'),
          BottomNavItem(icon: CuraIcons.chat, label: 'Chats', badge: 2),
          BottomNavItem(icon: CuraIcons.user, label: 'Profil'),
        ],
      ),
    ],
  );
}

void main() {
  final Map<String, (double, Widget Function(BuildContext))> groups =
      <String, (double, Widget Function(BuildContext))>{
        'board': (780, _board),
        'buttons': (640, _buttonsBoard),
        'notices': (900, _noticesBoard),
        'nav': (520, _navBoard),
      };
  final Map<String, (Brightness, bool)> variants = <String, (Brightness, bool)>{
    'light': (Brightness.light, false),
    'dark': (Brightness.dark, false),
    'hc': (Brightness.light, true),
    'hc_dark': (Brightness.dark, true),
  };
  group('Komponenten-Goldens (Kandidaten)', () {
    for (final MapEntry<String, (double, Widget Function(BuildContext))> g
        in groups.entries) {
      for (final MapEntry<String, (Brightness, bool)> v in variants.entries) {
        testWidgets('components_${g.key}_${v.key}', (
          WidgetTester tester,
        ) async {
          await _golden(
            tester,
            g.key,
            g.value.$1,
            g.value.$2,
            v.key,
            v.value.$1,
            v.value.$2,
          );
        });
      }
    }
  });

  // Manny-Posen je Variante (Plan 5.2): normal, freudig, traurig und der Kopf
  // als Avatar in 40 und 48 dp, ohne Halo, ohne Scheibe (Brief v3 6).
  group('Manny-Posen-Goldens (Kandidaten)', () {
    for (final MannyLook look in MannyLook.values) {
      testWidgets('manny_poses_${look.name}', (WidgetTester tester) async {
        setViewport(tester, const Size(_w, 260));
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: CuraTheme.build(),
            locale: const Locale('de'),
            supportedLocales: const <Locale>[Locale('de')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) => ColoredBox(
                  color: CuraColors.of(context).page,
                  child: Center(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 12,
                      runSpacing: 12,
                      children: <Widget>[
                        for (final MannyPose p in const <MannyPose>[
                          MannyPose.neutral,
                          MannyPose.feiernd,
                          MannyPose.troestend,
                        ])
                          MannyIllustration(height: 88, pose: p, look: look),
                        const Avatar.manny(),
                        const Avatar.manny(size: 48),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          for (final Element e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/manny_poses_${look.name}.png'),
        );
      });
    }
  });
}
