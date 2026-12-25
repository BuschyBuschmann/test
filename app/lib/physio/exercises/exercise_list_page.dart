// Übungsliste (Brief E-V3-12, 2): Überschrift „Übungen“ mit „Neue Übung“,
// Zahl „{N} Übungen · {M} aus deiner Praxis“, Quelle (Alle · Deine Praxis ·
// Katalog), Suche und Filter, danach die Gruppen „Deine Praxis“ und „Katalog
// von CuraOne“. Ab 1024 dp (und genug Breite, Schrift unter 130 %) als
// Tabelle, sonst als Zeilen. Eine Zeile öffnet die Übung (Katalog: nur lesen).
// Die Kachel zeigt das Titelbild (Naht: `ExerciseThumbnailScope`), ohne Bild
// oder solange es lädt den Rückfall.
import 'dart:async';

import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/exercise_list.dart';
import '../../logic/physio_error_kind.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/choice_row.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_icon_button.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/exercise_list_row.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/info_chip.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/segmented.dart';
import '../shell/physio_chrome.dart';
import '../shell/physio_routes.dart';
import '../state/exercise_list_controller.dart';
import '../state/patient_list_controller.dart' show ListLoadState;
import '../state/physio_scope.dart';
import '../state/physio_session.dart';
import 'exercise_page.dart';
import 'exercise_text.dart';
import 'exercise_thumbnails.dart';

class ExerciseListPage extends StatefulWidget {
  const ExerciseListPage({super.key});

  @override
  State<ExerciseListPage> createState() => _ExerciseListPageState();
}

class _ExerciseListPageState extends State<ExerciseListPage> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchNode = FocusNode(debugLabel: 'Übungssuche');
  final FocusNode _filterNode = FocusNode(debugLabel: 'Filter');
  Timer? _announce;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final ExerciseListController list = PhysioScope.of(context).exercises;
    _search.text = list.query;
    if (list.state == ListLoadState.initial) list.load();
  }

  @override
  void dispose() {
    _announce?.cancel();
    _search.dispose();
    _searchNode.dispose();
    _filterNode.dispose();
    super.dispose();
  }

  void _onQuery(ExerciseListController list, String q) {
    list.setQuery(q);
    _announce?.cancel();
    _announce = Timer(CuraPhysioDim.searchAnnounceDelay, () {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        SP.resultCount(list.view.visibleCount),
        Directionality.of(context),
      );
    });
  }

  void _clearSearch(ExerciseListController list) {
    _search.clear();
    list.setQuery('');
    _searchNode.requestFocus();
  }

  void _open(ExerciseRecord e) {
    Navigator.of(context).push<void>(
      physioRoute<void>(
        context,
        PhysioRoutes.exercise(e.id),
        (BuildContext context) => ExercisePage.open(exerciseId: e.id),
      ),
    );
  }

  void _new() {
    Navigator.of(context).push<void>(
      physioRoute<void>(
        context,
        PhysioRoutes.newExercise,
        (BuildContext context) => const ExercisePage.create(),
      ),
    );
  }

  Future<void> _openFilter(ExerciseListController list) => showFormPanel<void>(
    context: context,
    title: SP.exFilterTitle,
    trigger: _filterNode,
    bodyBuilder: (BuildContext context) => _FilterBody(list: list),
    footerBuilder: (BuildContext context) => ListenableBuilder(
      listenable: list,
      builder: (BuildContext context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (list.filter.isActive) ...<Widget>[
            SecondaryButton(
              label: SP.exFilterReset,
              onPressed: () => list.setFilter(const ExerciseFilter()),
            ),
            const SizedBox(height: CuraSpace.s2),
          ],
          PrimaryButton(
            label: SP.done,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    ),
  );

  Widget _newButton({bool expand = false}) => PrimaryButton(
    label: SP.exNew,
    icon: CuraIcons.plus,
    expand: expand,
    onPressed: _new,
  );

  @override
  Widget build(BuildContext context) {
    final PhysioSession session = PhysioScope.of(context);
    final ExerciseListController list = session.exercises;
    return ListenableBuilder(
      listenable: list,
      builder: (BuildContext context, _) {
        final bool wide = PhysioShellScope.wideOf(context);
        return PhysioPageFrame(
          docTitle: SP.docTitle(SP.navExercises),
          builder: (BuildContext context, double width) =>
              SingleChildScrollView(
                padding: const EdgeInsets.only(
                  top: CuraSpace.s6,
                  bottom: CuraSpace.s6,
                ),
                child: _body(context, list, width, wide),
              ),
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    ExerciseListController list,
    double width,
    bool wide,
  ) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final ExerciseListView view = list.view;
    final int active = list.filter.activeCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Expanded(child: PhysioHeading(title: SP.navExercises)),
            if (wide) ...<Widget>[
              const SizedBox(width: CuraSpace.s4),
              _newButton(),
            ],
          ],
        ),
        if (list.hasData) ...<Widget>[
          const SizedBox(height: CuraSpace.s1),
          Text(
            SP.exCountPlain(view.totalCount, view.practiceCount),
            style: t.secondary.copyWith(color: c.text2),
          ),
        ],
        if (!wide) ...<Widget>[
          const SizedBox(height: CuraSpace.s3),
          _newButton(expand: true),
        ],
        const SizedBox(height: CuraSpace.s4),
        Segmented<ExerciseSource>(
          groupLabel: SP.exSourceLabel,
          value: list.source,
          onChanged: list.setSource,
          options: const <SegmentedOption<ExerciseSource>>[
            SegmentedOption<ExerciseSource>(
              value: ExerciseSource.all,
              label: SP.exSourceAll,
            ),
            SegmentedOption<ExerciseSource>(
              value: ExerciseSource.practice,
              label: SP.exSourcePractice,
            ),
            SegmentedOption<ExerciseSource>(
              value: ExerciseSource.catalog,
              label: SP.exSourceCatalog,
            ),
          ],
        ),
        const SizedBox(height: CuraSpace.s3),
        _searchRow(context, list, active),
        if (list.filter.isActive) _activeFilterRow(context, list),
        const SizedBox(height: CuraSpace.s4),
        _content(context, list, view, width),
      ],
    );
  }

  /// Zeile unter der Suche, solange ein Filter wirkt: „Ort: Zuhause · Mit Bild“
  /// und „Filter zurücksetzen“.
  Widget _activeFilterRow(BuildContext context, ExerciseListController list) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final ExerciseFilter f = list.filter;
    final String? image = switch (f.image) {
      ExerciseImageFilter.all => null,
      ExerciseImageFilter.withImage => SP.exImageWith,
      ExerciseImageFilter.withoutImage => SP.exImageWithout,
    };
    final String line = SP.exFilterLine(<String>[
      for (final String code in f.orderedLocations) SP.locationLabel(code),
    ], image);
    return Padding(
      padding: const EdgeInsets.only(top: CuraSpace.s2),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: CuraSpace.s3,
        runSpacing: CuraSpace.s1,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(line, style: t.secondary.copyWith(color: c.text2)),
          ),
          CuraTextButton(
            label: SP.exFilterReset,
            onPressed: () {
              list.setFilter(const ExerciseFilter());
            },
          ),
        ],
      ),
    );
  }

  /// Suche, Filter und „Aktualisieren“: nebeneinander, bei großer Schrift oder
  /// unter 360 dp Breite untereinander (sonst bliebe dem Feld kaum Platz zum
  /// Tippen, UI-L8-39).
  Widget _searchRow(
    BuildContext context,
    ExerciseListController list,
    int active,
  ) {
    final CuraColors c = CuraColors.of(context);
    final bool stacked =
        physioLargeText(context) ||
        MediaQuery.sizeOf(context).width < CuraPhysioDim.exSearchRowMin;
    final Widget field = CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _clearSearch(list),
      },
      child: CuraTextField(
        label: SP.searchExercise,
        showLabel: false,
        hintText: SP.searchExercise,
        controller: _search,
        focusNode: _searchNode,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        minHeight: CuraPhysioDim.searchHeight,
        leading: CuraIcon(CuraIcons.search, color: c.text2),
        trailing: _search.text.isEmpty
            ? null
            : CuraIconButton(
                icon: CuraIcons.close,
                tooltip: SP.searchClear,
                onPressed: () => _clearSearch(list),
              ),
        onChanged: (String q) {
          setState(() {});
          _onQuery(list, q);
        },
      ),
    );
    final Widget filter = SecondaryButton(
      label: active == 0 ? SP.exFilter : SP.exFilterCount(active),
      semanticLabel: SP.exFilterSemantics(active),
      expand: false,
      focusNode: _filterNode,
      onPressed: () => _openFilter(list),
    );
    final Widget refresh = CuraIconButton(
      icon: CuraIcons.sync,
      tooltip: SP.refresh,
      onPressed: list.isLoading ? null : list.load,
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          field,
          const SizedBox(height: CuraSpace.s2),
          Row(
            children: <Widget>[
              filter,
              const SizedBox(width: CuraSpace.s2),
              refresh,
            ],
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(child: field),
        const SizedBox(width: CuraSpace.s2),
        filter,
        const SizedBox(width: CuraSpace.s2),
        refresh,
      ],
    );
  }

  Widget _content(
    BuildContext context,
    ExerciseListController list,
    ExerciseListView view,
    double width,
  ) {
    if (list.state == ListLoadState.initial ||
        (list.state == ListLoadState.loading && !list.hasData)) {
      return const PhysioLoadingView(label: SP.exListLoading);
    }
    if (list.state == ListLoadState.error && !list.hasData) {
      final bool offline = list.error == PhysioErrorKind.offline;
      return NoticeCard(
        kind: NoticeKind.error,
        icon: offline ? CuraIcons.wifiOff : null,
        title: offline ? SP.offlineTitle : SP.exListFailed,
        message: offline ? SP.listOfflineBody : '',
        action: SecondaryButton(label: SP.retry, onPressed: list.load),
      );
    }
    final List<Widget> out = <Widget>[];
    if (list.error != null) {
      out
        ..add(
          NoticeCard(
            kind: NoticeKind.error,
            icon: list.error == PhysioErrorKind.offline
                ? CuraIcons.wifiOff
                : null,
            title: list.error == PhysioErrorKind.offline
                ? SP.offlineTitle
                : SP.exListFailed,
            message: list.error == PhysioErrorKind.offline
                ? SP.listOfflineBody
                : '',
            action: SecondaryButton(label: SP.retry, onPressed: list.load),
          ),
        )
        ..add(const SizedBox(height: CuraSpace.s3));
    }
    final double viewport = MediaQuery.sizeOf(context).width;
    final bool table =
        viewport >= CuraPhysioDim.tableFromWidth &&
        !physioLargeText(context) &&
        width >= CuraPhysioDim.exerciseTableMinWidth;
    switch (view.emptyReason) {
      case ExerciseListEmpty.noExercises:
        out.add(
          NoticeCard(
            kind: NoticeKind.info,
            title: SP.catalogEmptyTitle,
            message: SP.catalogEmptyBody,
          ),
        );
      case ExerciseListEmpty.noMatchQuery:
        out.add(
          NoticeCard(
            kind: NoticeKind.info,
            title: SP.noMatchTitle,
            message: SP.exerciseNoMatchBody(list.query.trim()),
          ),
        );
      case ExerciseListEmpty.noMatchFilter:
        out.add(
          NoticeCard(
            kind: NoticeKind.info,
            title: SP.noMatchTitle,
            message: SP.exNoMatchFilter,
            action: SecondaryButton(
              label: SP.exFilterReset,
              onPressed: () => list.setFilter(const ExerciseFilter()),
            ),
          ),
        );
      case ExerciseListEmpty.noMatchSource:
        out.add(
          NoticeCard(
            kind: NoticeKind.info,
            title: SP.noMatchTitle,
            message: SP.exNoMatchSource,
          ),
        );
      case ExerciseListEmpty.none:
        break;
    }
    if (view.emptyReason == ExerciseListEmpty.none ||
        view.emptyReason == ExerciseListEmpty.noMatchSource) {
      if (view.practice.isNotEmpty || view.showsPracticeEmptyRow) {
        out.add(_groupTitle(context, SP.exGroupPractice));
        if (view.practice.isEmpty) {
          out.add(_practiceEmpty(context));
        } else {
          out.add(_group(context, view.practice, table));
        }
      }
      if (view.catalog.isNotEmpty) {
        out
          ..add(const SizedBox(height: CuraSpace.s4))
          ..add(_groupTitle(context, SP.exGroupCatalog))
          ..add(_group(context, view.catalog, table));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: out,
    );
  }

  Widget _groupTitle(BuildContext context, String title) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: CuraSpace.s2),
      child: Semantics(
        header: true,
        child: Text(title, style: t.title.copyWith(color: c.text1)),
      ),
    );
  }

  Widget _practiceEmpty(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: CuraSpace.s2),
      child: Text(SP.exNoOwn, style: t.body.copyWith(color: c.text2)),
    );
  }

  Widget _group(BuildContext context, List<ExerciseRecord> rows, bool table) {
    final Widget? example = null;
    return ExerciseRowList(
      children: <Widget>[
        if (table)
          const ExerciseTableHead(
            exercise: SP.exColExercise,
            scope: SP.exColScope,
            material: SP.exColMaterial,
            place: SP.exColPlace,
          ),
        for (final ExerciseRecord e in rows)
          _sight(
            e,
            table
                ? ExerciseTableRow(
                    key: ValueKey<String>('ex-${e.id}'),
                    name: e.name,
                    scope: exerciseScope(e),
                    material: exerciseMaterials(e),
                    place: exercisePlaces(e),
                    semanticLabel: exerciseRowLabel(e),
                    exampleChip: e.isExample ? _exampleChip() : example,
                    image: (e.hasImage
                        ? ExerciseThumbnailScope.imageOf(context, e.id)
                        : null),
                    onPressed: () => _open(e),
                  )
                : ExerciseListRow(
                    key: ValueKey<String>('ex-${e.id}'),
                    name: e.name,
                    meta: exerciseMeta(e),
                    semanticLabel: exerciseRowLabel(e),
                    exampleChip: e.isExample ? _exampleChip() : example,
                    image: (e.hasImage
                        ? ExerciseThumbnailScope.imageOf(context, e.id)
                        : null),
                    onPressed: () => _open(e),
                  ),
          ),
      ],
    );
  }

  /// Zeilen mit Titelbild melden, ob sie zu sehen sind (Bild erst dann laden).
  Widget _sight(ExerciseRecord e, Widget row) => e.hasImage
      ? ThumbnailSight(
          key: ValueKey<String>('sight-${e.id}'),
          exerciseId: e.id,
          child: row,
        )
      : row;

  Widget _exampleChip() => const InfoChip(label: SP.exampleChip);
}

class _FilterBody extends StatelessWidget {
  const _FilterBody({required this.list});

  final ExerciseListController list;

  @override
  Widget build(BuildContext context) {
    final CuraTypography t = CuraTypography.of(context);
    final CuraColors c = CuraColors.of(context);
    return ListenableBuilder(
      listenable: list,
      builder: (BuildContext context, _) {
        final ExerciseFilter f = list.filter;
        final List<String> codes = kExerciseLocations;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                SP.exFilterPlace,
                style: t.bodyStrong.copyWith(color: c.text1),
              ),
            ),
            const SizedBox(height: CuraSpace.s2),
            for (int i = 0; i < codes.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: CuraSpace.s2),
              ChoiceRow.multi(
                flush: true,
                title: SP.locationLabel(codes[i]),
                selected: f.locations.contains(codes[i]),
                semanticLabel: SP.exPlaceTileLabel(
                  SP.locationLabel(codes[i]),
                  f.locations.contains(codes[i]),
                ),
                onSelected: () => list.setFilter(f.toggleLocation(codes[i])),
              ),
            ],
            const SizedBox(height: CuraSpace.s4),
            Semantics(
              header: true,
              child: Text(
                SP.exFilterImage,
                style: t.bodyStrong.copyWith(color: c.text1),
              ),
            ),
            const SizedBox(height: CuraSpace.s2),
            Segmented<ExerciseImageFilter>(
              groupLabel: SP.exFilterImage,
              value: f.image,
              onChanged: (ExerciseImageFilter v) => list.setFilter(
                ExerciseFilter(locations: f.locations, image: v),
              ),
              options: const <SegmentedOption<ExerciseImageFilter>>[
                SegmentedOption<ExerciseImageFilter>(
                  value: ExerciseImageFilter.all,
                  label: SP.exImageAll,
                ),
                SegmentedOption<ExerciseImageFilter>(
                  value: ExerciseImageFilter.withImage,
                  label: SP.exImageWith,
                ),
                SegmentedOption<ExerciseImageFilter>(
                  value: ExerciseImageFilter.withoutImage,
                  label: SP.exImageWithout,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
