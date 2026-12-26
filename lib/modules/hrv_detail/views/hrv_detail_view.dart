// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/hrv_detail/controllers/hrv_detail_controller.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_copy.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_header.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_hero.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_related.dart';

/// Day details › HRV: last night's reading against the user's usual range,
/// with the week strip, the night's line and the three related rows.
class HrvDetailView extends GetView<HrvDetailController> {
  const HrvDetailView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // The page keeps its place in the tree while a finger is on the chart,
      // so the drag that started the scrub keeps reaching the same chart.
      // OpenPencil pins the drag pill to the bottom of the screen, over the page.
      return Stack(
        children: [
          TdScreen(child: _page(controller.pageState)),
          if (controller.scrubbing)
            Positioned(
              left: TdSize.sp16,
              right: TdSize.sp16,
              bottom: TdSize.sp16,
              child: Center(child: _toast()),
            ),
        ],
      );
    });
  }

  Widget _page(HrvDetailPageState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: TdSize.sp10,
    children: [
      const HrvDetailHeader(),
      if (state == HrvDetailPageState.failed) _failedBanner(),
      if (state == HrvDetailPageState.offline) _offlineBanner(),
      HrvWeekStrip(controller: controller),
      HrvPeriodBar(dayKey: controller.selectedDayKey.value),
      if (state == HrvDetailPageState.loading)
        TdLoading(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: _cards(),
          ),
        )
      else
        ..._cards(),
    ],
  );

  List<Widget> _cards() => [
      HrvHeroCard(controller: controller),
      HrvBandTiles(controller: controller),
      if (_note() case final note?)
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 30),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: TdHandNote(note, size: TdHandNoteSize.compact),
          ),
        ),
      HrvRelatedRows(controller: controller),
  ];

  Widget _failedBanner() => TdBanner(
    icon: TdIcons.cloudOff,
    title: HrvDetailCopy.failedTitle,
    subtitle: HrvDetailCopy.failedSubtitle,
    actionLabel: HrvDetailCopy.retry,
    onAction: controller.retry,
    size: TdBannerSize.problem,
  );

  Widget _offlineBanner() => TdBanner(
    icon: TdIcons.wifiOff,
    title: HrvDetailCopy.offlineTitle,
    subtitle: HrvDetailCopy.savedAgo(controller.savedHoursAgo),
    actionLabel: HrvDetailCopy.retry,
    onAction: controller.retry,
    size: TdBannerSize.problem,
  );

  /// The server's note for this row. OpenPencil draws it on a loaded day and on a
  /// night with no reading; the failed and offline frames carry no note.
  String? _note() => switch (controller.pageState) {
    HrvDetailPageState.loaded ||
    HrvDetailPageState.noReading => controller.note,
    _ => null,
  };

  /// The pill OpenPencil draws under the line while a finger is on the chart.
  Widget _toast() => Align(
    alignment: Alignment.center,
    child: TdToast(
      icon: controller.scrubAtEnd.value ? TdIcons.flag : TdIcons.moveHorizontal,
      label: controller.scrubAtEnd.value
          ? HrvDetailCopy.stopsAtLast
          : HrvDetailCopy.dragToRead,
      size: TdToastSize.compact,
    ),
  );
}
