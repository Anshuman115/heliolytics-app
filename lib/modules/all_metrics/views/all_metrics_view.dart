// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/all_metrics/controllers/all_metrics_controller.dart';
import 'package:heliolytics/modules/all_metrics/views/all_metrics_copy.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Today › All metrics: every metric for the day in five groups, with search,
/// the collapse choice and the failed and saved states.
class AllMetricsView extends GetView<AllMetricsController> {
  const AllMetricsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return PopScope(
        canPop: !controller.searchFocused.value,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) controller.unfocusSearch();
        },
        child: TdScreen(
          bottom: controller.searchFocused.value ? _keyboard(context) : null,
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp18,
            TdSize.sp16,
            TdSize.sp16,
            TdSize.sp16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              _head(context, state),
              Expanded(child: _body(context, state)),
            ],
          ),
        ),
      );
    });
  }

  /// The arrow closes the keyboard first, then leaves, like the system back.
  void _goBack() {
    if (controller.searchFocused.value) {
      controller.unfocusSearch();
    } else {
      Get.back<void>();
    }
  }

  Widget _head(BuildContext context, AllMetricsPageState state) {
    final td = context.td;
    final collapsed = state == AllMetricsPageState.groupsCollapsed;
    return SizedBox(
      height: TdSize.sp40 + TdSize.sp2,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdTap(
            label: AllMetricsCopy.back,
            onTap: _goBack,
            child: Container(
              width: TdSize.sp32 + TdSize.sp4,
              height: TdSize.sp32 + TdSize.sp4,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.card,
                borderRadius: BorderRadius.circular(TdSize.rButton),
              ),
              child: Icon(TdIcons.chevronLeft, size: 18, color: td.ink),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AllMetricsCopy.title,
                  style: _sans(TdSize.fsTitle, TdWeight.fwBold, td.ink),
                ),
                Text(
                  controller.title,
                  style: _sans(TdSize.fsCaption, TdWeight.fwRegular, td.mut),
                ),
              ],
            ),
          ),
          if (state != AllMetricsPageState.failedToLoad &&
              controller.query.value.trim().isEmpty)
            TdTap(
              label: AllMetricsCopy.toggleGroups,
              onTap: controller.toggleAllGroups,
              child: Container(
                width: TdSize.sp32 + TdSize.sp4,
                height: TdSize.sp32 + TdSize.sp4,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: collapsed ? td.ink : td.card,
                  borderRadius: BorderRadius.circular(TdSize.rButton),
                ),
                child: Icon(
                  TdIcons.chevronsUpDown,
                  size: 17,
                  color: collapsed ? td.acOnInk : td.ink,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, AllMetricsPageState state) =>
      switch (state) {
        AllMetricsPageState.loading => _loading(context),
        AllMetricsPageState.failedToLoad => Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(
              top: TdSize.sp64 * 3 + TdSize.sp40 + TdSize.sp4,
            ),
            child: _failed(context),
          ),
        ),
        _ => _list(context, state),
      };

  Widget _list(BuildContext context, AllMetricsPageState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        if (state == AllMetricsPageState.offlineSaved)
          TdBanner(
            icon: TdIcons.wifiOff,
            title: AllMetricsCopy.offline,
            subtitle: AllMetricsCopy.savedAgo(controller.savedHoursAgo),
            actionLabel: AllMetricsCopy.retry,
            onAction: controller.load,
            size: TdBannerSize.problem,
            radius: TdSize.r22,
          ),
        _searchBar(context),
        _boardLinks(controller.selectedDayKey),
        switch (state) {
          AllMetricsPageState.noResults => _noResults(context),
          AllMetricsPageState.groupsCollapsed => _collapsedGroups(context),
          _ => _groups(context),
        },
      ],
    );
  }

  Widget _searchBar(BuildContext context) {
    final td = context.td;
    final typed = controller.query.value.isNotEmpty;
    return TdTap(
      onTap: controller.focusSearch,
      child: Container(
        height: TdSize.sp40 + TdSize.sp4,
        padding: const EdgeInsets.only(right: TdSize.sp14),
        decoration: BoxDecoration(
          color: td.card,
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Row(
          spacing: TdSize.sp8,
          children: [
            const SizedBox(width: TdSize.sp14),
            Icon(TdIcons.search, size: 17, color: td.mut),
            Expanded(
              child: Row(
                spacing: TdSize.sp2,
                children: [
                  if (controller.searchFocused.value && !typed) _cursor(td),
                  if (typed || controller.searchFocused.value)
                    Flexible(
                      child: Text(
                        controller.query.value.isEmpty
                            ? AllMetricsCopy.searchHint
                            : controller.query.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          TdSize.fsBodyLg,
                          typed ? TdWeight.fwMedium : TdWeight.fwRegular,
                          typed ? td.ink : td.dim,
                        ),
                      ),
                    )
                  else
                    Text(
                      AllMetricsCopy.searchHint,
                      style: _sans(TdSize.fsBodyLg, TdWeight.fwRegular, td.dim),
                    ),
                  if (controller.searchFocused.value && typed) _cursor(td),
                ],
              ),
            ),
            if (typed)
              TdTap(
                label: AllMetricsCopy.clearSearch,
                onTap: controller.clearQuery,
                child: Container(
                  width: TdSize.sp22,
                  height: TdSize.sp22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: td.well,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(TdIcons.x, size: 12, color: td.mut),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cursor(TdColors td) =>
      Container(width: TdSize.sp2, height: TdSize.sp20, color: td.acx);

  /// Compare opens on HRV, the first metric OpenPencil's compare frames draw.
  Widget _boardLinks(String dayKey) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: TdSize.sp32 + TdSize.sp2),
    child: Wrap(
      spacing: TdSize.sp8,
      runSpacing: TdSize.sp8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TdPill(
          label: AllMetricsCopy.compare,
          icon: TdIcons.gitCompare,
          tone: PillTone.well,
          size: PillSize.action,
          onTap: () => Get.toNamed<void>(Routes.compare('hrv', dayKey)),
        ),
        TdPill(
          label: AllMetricsCopy.yourNormal,
          icon: TdIcons.activity,
          tone: PillTone.well,
          size: PillSize.action,
          onTap: () => Get.toNamed<void>(Routes.yourNormal(dayKey)),
        ),
        TdPill(
          label: AllMetricsCopy.journal,
          icon: TdIcons.pencil,
          tone: PillTone.well,
          size: PillSize.action,
          onTap: () => Get.toNamed<void>(Routes.journal),
        ),
      ],
    ),
  );

  /// The grouped list: a group the user closed stays a closed card, so a tap
  /// on one of the closed cards opens that group alone. A search shows every
  /// match, closed or not.
  Widget _groups(BuildContext context) {
    final searching = controller.query.value.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        for (final view in controller.visibleGroups)
          if (!searching && controller.isCollapsed(view.group))
            _collapsedCard(context, view.group)
          else
            _groupCard(context, view),
      ],
    );
  }

  Widget _groupCard(BuildContext context, AllMetricGroupView view) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: view.groupMatch ? TdSize.sp32 : TdSize.sp26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AllMetricsCopy.groupCaption(view.group),
                  style: _sans(
                    TdSize.fsXs,
                    TdWeight.fwMedium,
                    td.mut,
                    spacing: 0.5,
                  ),
                ),
                if (view.groupMatch)
                  const TdPill(
                    label: AllMetricsCopy.groupMatch,
                    tone: PillTone.accent,
                    size: PillSize.regular,
                  ),
              ],
            ),
          ),
          for (final id in view.rows) _metricRow(context, id),
        ],
      ),
    );
  }

  Widget _metricRow(BuildContext context, AllMetricId id) {
    final td = context.td;
    final value = controller.valueFor(id);
    final unit = id == AllMetricId.vo2Max
        ? AllMetricsCopy.vo2MaxUnit(controller.data.value?.vo2Max?.source)
        : AllMetricsCopy.unit(id);
    final onlyMatch =
        controller.query.value.trim().isNotEmpty &&
        controller.visibleGroups.length == 1 &&
        controller.visibleGroups.first.rows.length == 1;
    final route = allMetricsDayRoute(id, controller.selectedDayKey);
    final trend = _trendId(id);
    return TdTap(
      onTap: route == null && trend == null ? null : () => _open(id),
      child: SizedBox(
        height: TdSize.sp40,
        child: Row(
          spacing: TdSize.sp10,
          children: [
            _dot(context, controller.bandFor(id)),
            Expanded(
              child: Text(
                AllMetricsCopy.label(id),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(
                  TdSize.fsBodyLg,
                  onlyMatch ? TdWeight.fwBold : TdWeight.fwMedium,
                  td.ink,
                ),
              ),
            ),
            if (value != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: TdSize.sp4,
                children: [
                  Text(
                    value,
                    style: _sans(TdSize.fsTitleSm, TdWeight.fwBold, td.ink),
                  ),
                  if (unit.isNotEmpty)
                    Text(
                      unit,
                      style: _sans(
                        TdSize.fsCaption,
                        TdWeight.fwRegular,
                        td.mut,
                      ),
                    ),
                ],
              )
            else if (controller.filling.value)
              Text(
                AllMetricsCopy.onTheWay,
                style: _sans(TdSize.fsTitleSm, TdWeight.fwRegular, td.dim),
              ),
            Icon(TdIcons.chevronRight, size: 14, color: td.dim),
          ],
        ),
      ),
    );
  }

  Widget _dot(BuildContext context, AllMetricBand? band) {
    if (band == null) {
      return const SizedBox(width: TdSize.sp10, height: TdSize.sp10);
    }
    final td = context.td;
    return Container(
      width: TdSize.sp10,
      height: TdSize.sp10,
      decoration: switch (band) {
        AllMetricBand.good => BoxDecoration(
          color: td.dg,
          shape: BoxShape.circle,
        ),
        AllMetricBand.fair => BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: td.df, width: 2),
        ),
        AllMetricBand.low => BoxDecoration(
          color: td.dl,
          shape: BoxShape.circle,
        ),
      },
    );
  }

  Widget _collapsedGroups(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        for (final view in controller.visibleGroups)
          _collapsedCard(context, view.group),
        _legend(context),
        const Align(
          alignment: Alignment.centerLeft,
          child: TdHandNote(
            AllMetricsCopy.collapsedNote,
            size: TdHandNoteSize.compact,
          ),
        ),
      ],
    );
  }

  /// One closed group: its title, its dots and its row count. A tap opens it.
  Widget _collapsedCard(BuildContext context, AllMetricGroup group) {
    final td = context.td;
    final rows = controller.servedRowsOf(group);
    return TdTap(
      onTap: () => controller.toggleGroup(group),
      child: TdCard(
        height: TdSize.sp40 + TdSize.sp12,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp16,
          horizontal: TdSize.sp18,
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Text(
              AllMetricsCopy.groupTitle(group),
              style: _sans(TdSize.fsTitleSm, TdWeight.fwBold, td.ink),
            ),
            Expanded(
              child: Row(
                spacing: TdSize.sp4,
                children: [
                  for (final id in rows)
                    _dot(context, controller.bandFor(id)),
                ],
              ),
            ),
            Text(
              '${rows.length}',
              style: _sans(TdSize.fsLabel, TdWeight.fwRegular, td.mut),
            ),
            Icon(TdIcons.chevronRight, size: 16, color: td.dim),
          ],
        ),
      ),
    );
  }

  Widget _legend(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp12,
      children: [
        for (final (band, label) in [
          (AllMetricBand.good, AllMetricsCopy.good),
          (AllMetricBand.fair, AllMetricsCopy.fair),
          (AllMetricBand.low, AllMetricsCopy.low),
        ])
          Row(
            spacing: TdSize.sp5,
            children: [
              _dot(context, band),
              Text(
                label,
                style: _sans(TdSize.fsSm, TdWeight.fwRegular, td.mut),
              ),
            ],
          ),
      ],
    );
  }

  Widget _noResults(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdDashed(
          color: td.line,
          overChild: true,
          child: TdCard(
            height: TdSize.sp64 * 3 + TdSize.sp40 + TdSize.sp15,
            padding: const EdgeInsets.symmetric(
              vertical: TdSize.sp24,
              horizontal: TdSize.sp20,
            ),
            child: Column(
              spacing: TdSize.sp12,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: TdSize.sp8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp8,
                    children: [
                      for (var row = 0; row < 3; row++)
                        Row(
                          spacing: TdSize.sp8,
                          children: [
                            for (var dot = 0; dot < 9; dot++)
                              Container(
                                width: TdSize.sp20,
                                height: TdSize.sp20,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: td.line),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                Text(
                  AllMetricsCopy.noResultTitle(controller.query.value),
                  textAlign: TextAlign.center,
                  style: _sans(TdSize.fsTitle, TdWeight.fwBold, td.ink),
                ),
                Text(
                  AllMetricsCopy.tryAnotherWord,
                  style: _sans(TdSize.fsLabel, TdWeight.fwRegular, td.mut),
                ),
                TdButton(
                  label: AllMetricsCopy.clearSearch,
                  icon: TdIcons.x,
                  kind: ButtonKind.secondary,
                  onPressed: controller.clearQuery,
                ),
              ],
            ),
          ),
        ),
        const Align(
          alignment: Alignment.centerLeft,
          child: TdHandNote(
            AllMetricsCopy.noResultsNote,
            size: TdHandNoteSize.compact,
          ),
        ),
      ],
    );
  }

  Widget _loading(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _searchBar(context),
        _skeletonCard(
          context,
          rows: 2,
          height: TdSize.sp64 + TdSize.sp40 + TdSize.sp22,
        ),
        _skeletonCard(
          context,
          rows: 2,
          height: TdSize.sp64 + TdSize.sp40 + TdSize.sp22,
        ),
        _skeletonCard(
          context,
          rows: 4,
          height: TdSize.sp64 * 2 + TdSize.sp64 + TdSize.sp14,
        ),
        const Align(
          alignment: Alignment.centerLeft,
          child: TdHandNote(
            AllMetricsCopy.loadingNote,
            size: TdHandNoteSize.compact,
          ),
        ),
      ],
    );
  }

  Widget _skeletonCard(
    BuildContext context, {
    required int rows,
    required double height,
  }) {
    final td = context.td;
    return TdCard(
      height: height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: TdSize.sp22 + TdSize.sp4,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: TdSize.sp64,
                height: TdSize.sp9,
                decoration: BoxDecoration(
                  color: td.dl,
                  borderRadius: BorderRadius.circular(TdSize.rXs),
                ),
              ),
            ),
          ),
          for (var i = 0; i < rows; i++)
            SizedBox(
              height: TdSize.sp40,
              child: Row(
                spacing: TdSize.sp10,
                children: [
                  Container(
                    width: TdSize.sp10,
                    height: TdSize.sp10,
                    decoration: BoxDecoration(
                      color: td.dl,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Container(
                    width: i.isEven
                        ? TdSize.sp64 + TdSize.sp6
                        : TdSize.sp64 + TdSize.sp40 + TdSize.sp3,
                    height: TdSize.sp10,
                    decoration: BoxDecoration(
                      color: td.dl,
                      borderRadius: BorderRadius.circular(TdSize.rPill),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: TdSize.sp40 - TdSize.sp2,
                    height: TdSize.sp12,
                    decoration: BoxDecoration(
                      color: td.dl,
                      borderRadius: BorderRadius.circular(TdSize.rSm),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _failed(BuildContext context) {
    final td = context.td;
    return TdCard(
      width: double.infinity,
      padding: const EdgeInsets.all(TdSize.sp18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: TdSize.sp40 + TdSize.sp4,
              height: TdSize.sp40 + TdSize.sp4,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
              child: Icon(TdIcons.cloudOff, size: 22, color: td.onac),
            ),
          ),
          SizedBox(
            height: TdSize.sp24,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                AllMetricsCopy.couldNotLoad,
                maxLines: 1,
                style: _sans(TdSize.fsValue, TdWeight.fwBold, td.ink),
              ),
            ),
          ),
          SizedBox(
            height: TdSize.sp16 + TdSize.sp1,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                AllMetricsCopy.checkConnection,
                maxLines: 1,
                style: _sans(TdSize.fsLabel, TdWeight.fwRegular, td.mut),
              ),
            ),
          ),
          TdButton(
            label: AllMetricsCopy.retry,
            icon: TdIcons.refreshCw,
            onPressed: controller.load,
          ),
        ],
      ),
    );
  }

  Widget _keyboard(BuildContext context) =>
      _AllMetricsKeyboard(controller: controller);

  /// The Trends link id the old metric page used for the row.
  String? _trendId(AllMetricId id) => switch (id) {
    AllMetricId.sleep => 'sleep',
    AllMetricId.calories => 'calories',
    AllMetricId.load => 'load',
    AllMetricId.heartRate => 'heartRate',
    AllMetricId.restingHr => 'rhr',
    AllMetricId.hrv => 'hrv',
    AllMetricId.spo2 => 'spo2',
    AllMetricId.skinTemp => 'temp',
    AllMetricId.breath => 'breath',
    _ => null,
  };

  void _open(AllMetricId id) {
    final route = allMetricsDayRoute(id, controller.selectedDayKey);
    if (route != null) {
      Get.toNamed<void>(route);
      return;
    }
    final trend = _trendId(id);
    if (trend == null) return;
    Get.find<ShellNavController>().open(
      NavTab.trends,
      metric: trend,
      dayKey: controller.selectedDayKey,
    );
  }
}

/// The day page a row opens for [dayKey], or null when the row is a Trends
/// link or has no detail page yet.
String? allMetricsDayRoute(AllMetricId id, String dayKey) => switch (id) {
  AllMetricId.recovery => Routes.recovery(dayKey),
  AllMetricId.recoveryTime => Routes.timeToRecover(dayKey),
  AllMetricId.steps => Routes.steps(dayKey),
  AllMetricId.stress => Routes.stress(dayKey),
  AllMetricId.regularity => Routes.regularity(dayKey),
  AllMetricId.vo2Max => Routes.vo2Max(dayKey),
  AllMetricId.distance => Routes.distance(dayKey),
  AllMetricId.floors => Routes.floors(dayKey),
  AllMetricId.onYourFeet => Routes.onYourFeet(dayKey),
  AllMetricId.hrv => Routes.hrvDetailFor(dayKey),
  AllMetricId.disturbances => Routes.breathing(dayKey),
  _ => null,
};

TextStyle _sans(
  double size,
  FontWeight weight,
  Color color, {
  double? spacing,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: spacing,
);

/// The in-page keyboard OpenPencil draws for search: letters, space and search.
class _AllMetricsKeyboard extends StatefulWidget {
  const _AllMetricsKeyboard({required this.controller});

  final AllMetricsController controller;

  @override
  State<_AllMetricsKeyboard> createState() => _AllMetricsKeyboardState();
}

class _AllMetricsKeyboardState extends State<_AllMetricsKeyboard> {
  AllMetricsController get controller => widget.controller;
  bool _shift = false;
  bool _numbers = false;

  static const _rowOne = 'qwertyuiop';
  static const _rowTwo = 'asdfghjkl';
  static const _rowThree = 'zxcvbnm';

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp5,
        TdSize.sp8,
        TdSize.sp5,
        TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp8,
        children: [
          Row(
            spacing: TdSize.sp4,
            children: [
              for (final letter in (_numbers ? '1234567890' : _rowOne).split(
                '',
              ))
                Expanded(child: _letterKey(context, letter)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: TdSize.sp14),
            child: Row(
              spacing: TdSize.sp4,
              children: [
                for (final letter in _rowTwo.split(''))
                  Expanded(child: _letterKey(context, letter)),
              ],
            ),
          ),
          Row(
            spacing: TdSize.sp4,
            children: [
              _wideKey(
                width: TdSize.sp40 + TdSize.sp2,
                label: AllMetricsCopy.shift,
                fill: _shift ? td.card : td.well,
                onTap: () => setState(() => _shift = !_shift),
                child: Icon(TdIcons.arrowBigUp, size: 16, color: td.ink),
              ),
              for (final letter in _rowThree.split(''))
                Expanded(child: _letterKey(context, letter)),
              _wideKey(
                width: TdSize.sp40 + TdSize.sp2,
                fill: td.well,
                label: AllMetricsCopy.deleteLetter,
                onTap: controller.backspace,
                child: Icon(TdIcons.delete, size: 16, color: td.ink),
              ),
            ],
          ),
          Row(
            spacing: TdSize.sp4,
            children: [
              _wideKey(
                width: TdSize.sp40 + TdSize.sp8,
                fill: td.well,
                onTap: () => setState(() => _numbers = !_numbers),
                child: Text(
                  _numbers
                      ? AllMetricsCopy.keyboardLetters
                      : AllMetricsCopy.keyboardNumbers,
                  style: _sans(TdSize.fsLabel, TdWeight.fwMedium, td.ink),
                ),
              ),
              Expanded(
                child: _wideKey(
                  fill: td.card,
                  onTap: () => controller.insertText(' '),
                  child: Text(
                    AllMetricsCopy.keyboardSpace,
                    style: _sans(TdSize.fsLabel, TdWeight.fwMedium, td.mut),
                  ),
                ),
              ),
              _wideKey(
                width: TdSize.sp64 + TdSize.sp20,
                fill: td.ac,
                onTap: controller.unfocusSearch,
                child: Text(
                  AllMetricsCopy.keyboardSearch,
                  style: _sans(TdSize.fsLabel, TdWeight.fwBold, td.onac),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _letterKey(BuildContext context, String letter) => _wideKey(
    fill: context.td.card,
    onTap: () => controller.insertText(_shift ? letter.toUpperCase() : letter),
    child: Text(
      _shift ? letter.toUpperCase() : letter,
      style: _sans(TdSize.fsTitleSm, TdWeight.fwMedium, context.td.ink),
    ),
  );

  Widget _wideKey({
    double? width,
    required Color fill,
    required Widget child,
    VoidCallback? onTap,
    String? label,
  }) => TdTap(
    label: label,
    onTap: onTap,
    child: Container(
      width: width,
      height: TdSize.sp40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(TdSize.r8),
      ),
      child: child,
    ),
  );
}
