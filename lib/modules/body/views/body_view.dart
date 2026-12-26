// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/modules/body/views/body_baseline_card.dart';
import 'package:heliolytics/modules/body/views/body_empty_day.dart';
import 'package:heliolytics/modules/body/views/body_error.dart';
import 'package:heliolytics/modules/body/views/body_footer.dart';
import 'package:heliolytics/modules/body/views/body_header.dart';
import 'package:heliolytics/modules/body/views/body_hr_hero.dart';
import 'package:heliolytics/modules/body/views/body_minute_card.dart';
import 'package:heliolytics/modules/body/views/body_overnight_card.dart';
import 'package:heliolytics/modules/body/views/body_skeletons.dart';
import 'package:heliolytics/modules/body/views/body_spot_card.dart';
import 'package:heliolytics/modules/body/views/body_toast.dart';
import 'package:heliolytics/modules/body/views/body_vitals.dart';

/// Day details › Body: the heart-rate hero, the day's vitals, its minute
/// chart and detail window, the spot readings and the baseline progress.
class BodyView extends GetView<BodyController> {
  const BodyView({super.key, String? tag}) : viewTag = tag;

  final String? viewTag;

  @override
  String? get tag => viewTag;

  static const Set<BodyPageState> _footless = {
    BodyPageState.error,
    BodyPageState.startFailed,
    BodyPageState.strapLost,
    BodyPageState.resting,
    BodyPageState.baseline,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            BodyHeader(controller: controller),
            if (state == BodyPageState.error ||
                state == BodyPageState.emptyDay)
              Expanded(child: _content(state))
            else
              _content(state),
          ],
        ),
      );
    });
  }

  Widget _content(BodyPageState state) {
    if (state == BodyPageState.error) {
      return Center(child: BodyError(controller: controller));
    }
    if (state == BodyPageState.emptyDay) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Expanded(
            child: Center(child: BodyEmptyDay(controller: controller)),
          ),
          BodyFooter(controller: controller, state: state),
        ],
      );
    }
    return _scrolled(state);
  }

  Widget _scrolled(BodyPageState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: TdSize.sp10,
    children: [
      if (state == BodyPageState.loading)
        const TdLoading(child: BodySkeletons())
      else ...[
        BodyHrHero(controller: controller),
        BodyVitals(controller: controller),
        BodyMinuteCard(controller: controller, state: state),
      ],
      if (state == BodyPageState.startFailed ||
          state == BodyPageState.strapLost)
        BodyToast(state: state, reason: controller.live.value.errorMessage),
      if (state == BodyPageState.spotReadings ||
          state == BodyPageState.noSpotReadings)
        BodySpotCard(
          readings: controller.spotReadings ?? const [],
        ),
      if (state == BodyPageState.baseline)
        BodyBaselineCard(controller: controller),
      if (state == BodyPageState.resting)
        BodyOvernightCard(controller: controller),
      if (!_footless.contains(state))
        BodyFooter(controller: controller, state: state),
    ],
  );
}
