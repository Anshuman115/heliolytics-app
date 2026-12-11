// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';
import 'package:heliolytics/app/modules/night/views/night_empty.dart';
import 'package:heliolytics/app/modules/night/views/night_error.dart';
import 'package:heliolytics/app/modules/night/views/night_header.dart';
import 'package:heliolytics/app/modules/night/views/night_hero.dart';
import 'package:heliolytics/app/modules/night/views/night_links.dart';
import 'package:heliolytics/app/modules/night/views/night_loading.dart';
import 'package:heliolytics/app/modules/night/views/night_naps.dart';
import 'package:heliolytics/app/modules/night/views/night_signals.dart';
import 'package:heliolytics/app/modules/night/views/night_stages.dart';
import 'package:heliolytics/app/modules/night/views/night_stress.dart';
import 'package:heliolytics/app/modules/night/views/night_timeline.dart';

/// Day details › Night: the sleep score, the stage timeline, the stage
/// minutes, the night's signals, sleep stress and any naps.
class NightView extends GetView<NightController> {
  const NightView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final state = controller.pageState;
      return ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.rScreen),
        child: ColoredBox(
          color: colors.bg,
          child: DayTone(
            state: controller.onState ? TdDayState.on : TdDayState.off,
            child: _page(state),
          ),
        ),
      );
    });
  }

  Widget _page(NightPageState state) => Padding(
    padding: const EdgeInsets.fromLTRB(
      TdSize.sp16,
      TdSize.sp18,
      TdSize.sp16,
      TdSize.sp16,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        NightHeader(controller: controller),
        Expanded(
          child: switch (state) {
            NightPageState.loading => const SingleChildScrollView(
              child: NightLoading(),
            ),
            NightPageState.error => SingleChildScrollView(
              child: NightError(controller: controller),
            ),
            NightPageState.notWorn => SingleChildScrollView(
              child: _empty(),
            ),
            _ => SingleChildScrollView(child: _night(state)),
          },
        ),
      ],
    ),
  );

  Widget _empty() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: TdSize.sp10,
    children: [
      NightEmpty(controller: controller),
      NightSignals(controller: controller, missing: true),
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
