// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_deleted.dart';
import 'package:heliolytics/modules/night/views/night_empty.dart';
import 'package:heliolytics/modules/night/views/night_error.dart';
import 'package:heliolytics/modules/night/views/night_header.dart';
import 'package:heliolytics/modules/night/views/night_hero.dart';
import 'package:heliolytics/modules/night/views/night_links.dart';
import 'package:heliolytics/modules/night/views/night_loading.dart';
import 'package:heliolytics/modules/night/views/night_naps.dart';
import 'package:heliolytics/modules/night/views/night_signals.dart';
import 'package:heliolytics/modules/night/views/night_stages.dart';
import 'package:heliolytics/modules/night/views/night_stress.dart';
import 'package:heliolytics/modules/night/views/night_timeline.dart';

/// Day details › Night: the sleep score, the stage timeline, the stage
/// minutes, the night's signals, sleep stress and any naps.
class NightView extends GetView<NightController> {
  const NightView({super.key, String? tag}) : _tag = tag;

  final String? _tag;

  /// The tag of the Night controller this page draws; null finds the route's
  /// own.
  @override
  String? get tag => _tag;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdScreen(
        child: DayTone(
          state: controller.onState ? TdDayState.on : TdDayState.off,
          child: _page(state),
        ),
      );
    });
  }

  Widget _page(NightPageState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: TdSize.sp10,
    children: [
      NightHeader(controller: controller),
      switch (state) {
        NightPageState.loading => const NightLoading(),
        NightPageState.error => NightError(controller: controller),
        NightPageState.notWorn => _empty(),
        NightPageState.deleted => NightDeleted(controller: controller),
        _ => _night(state),
      },
    ],
  );

  Widget _empty() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: TdSize.sp10,
    children: [
      NightEmpty(controller: controller),
      // A day with only a nap has no night, but its naps still show.
      NightSignals(
        controller: controller,
        missing: true,
        napsText: controller.napSessions.isEmpty
            ? null
            : NightCopy.count(controller.naps),
      ),
      if (controller.napSessions.isNotEmpty)
        NightNaps(controller: controller)
      else
        const SizedBox(
          height: 30,
          child: Align(
            alignment: Alignment.centerRight,
            child: TdHandNote(NightCopy.notWornNote),
          ),
        ),
    ],
  );

  Widget _night(NightPageState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: TdSize.sp10,
    children: [
      NightHero(controller: controller),
      NightTimeline(controller: controller),
      NightStages(controller: controller),
      NightSignals(controller: controller),
      NightStress(controller: controller),
      NightLinks(controller: controller),
      if (state == NightPageState.withNaps) NightNaps(controller: controller),
    ],
  );
}
