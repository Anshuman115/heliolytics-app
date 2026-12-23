// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/modules/sleep_score/controllers/sleep_score_controller.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_detail.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_header.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_loading.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_no_score.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_rated.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_style.dart';

/// Sleep › What shaped the score: the night's score and band, the factors
/// that made it, and the awake scale behind the staying asleep rating.
///
/// The page tone follows the served band: a good night is an on day, every
/// other state (detail of a poor rating, no score, loading, failure) is off.
class SleepScoreView extends GetView<SleepScoreController> {
  const SleepScoreView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final on =
          state == SleepScorePageState.loading ||
          controller.band == ReadinessBand.good;
      final page = TdScreen(
        child: DayTone(
          state: on ? TdDayState.on : TdDayState.off,
          child: _page(context, state),
        ),
      );
      // Back closes the factor detail before it leaves the page.
      return TdSheetScope(
        open: state == SleepScorePageState.detail,
        onClose: controller.closeDetail,
        child: page,
      );
    });
  }

  Widget _page(BuildContext context, SleepScorePageState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: TdSize.sp10,
    children: [
      SleepScoreHeader(controller: controller, state: state),
      switch (state) {
        SleepScorePageState.loading => const SleepScoreLoading(),
        SleepScorePageState.failed => _Failed(controller: controller),
        SleepScorePageState.noScore || SleepScorePageState.editedNoScore =>
          SleepScoreNoScore(controller: controller),
        SleepScorePageState.detail => SleepScoreDetail(controller: controller),
        SleepScorePageState.rated => SleepScoreRated(controller: controller),
      },
    ],
  );
}

/// OpenPencil draws no frame for a failed read; the page keeps its header and offers
/// the read again.
class _Failed extends StatelessWidget {
  const _Failed({required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Text(
            SleepScoreCopy.couldNotLoad,
            style: scoreSans(
              size: TdSize.fsH3,
              weight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          Text(
            SleepScoreCopy.scoreDidNotArrive,
            style: scoreSans(size: TdSize.fsBody, color: td.mut),
          ),
          TdButton(label: SleepScoreCopy.retry, onPressed: controller.load),
        ],
      ),
    );
  }
}
