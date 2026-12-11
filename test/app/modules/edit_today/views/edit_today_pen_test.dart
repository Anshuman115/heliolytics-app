// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/today_layout.dart';
import 'package:heliolytics/app/modules/edit_today/controllers/edit_today_controller.dart';

import '../../../core/support/screen_harness.dart';
import '../edit_today_test_support.dart';

Widget _screen({
  TodayLayout layout = const TodayLayout(),
  void Function(EditTodayController controller)? setup,
}) {
  final screen = EditTodayScreen(layout: layout, setup: setup);
  return screen.view();
}

void main() {
  setUpAll(() => registerFallbackValue(const DayBundle()));
  screenCaptureTests('today/edit-today', {
    '00-edit-mode': () => _screen(
      layout: const TodayLayout(pinned: [TodayCardId.sleep]),
    ),
    '01-long-press-menu': () => _screen(
      layout: const TodayLayout(pinned: [TodayCardId.sleep]),
      setup: (controller) => controller.openMenu(TodayCardId.body),
    ),
    '02-third-pin-refused': () => _screen(
      setup: (controller) {
        controller.pin(TodayCardId.sleep);
        controller.pin(TodayCardId.body);
        controller.pin(TodayCardId.load);
      },
    ),
    '03-all-hidden': () => _screen(
      layout: TodayLayout(hidden: TodayCardId.values.toList()),
    ),
    '04-saved-toast': () => _screen(
      layout: const TodayLayout(
        pinned: [TodayCardId.body],
        hidden: [TodayCardId.stress],
      ),
      setup: (controller) {
        controller.sheetOpen.value = false;
        controller.savedToast.value = true;
      },
    ),
    '05-saving': () => _screen(
      layout: const TodayLayout(pinned: [TodayCardId.sleep]),
      setup: (controller) => controller.saving.value = true,
    ),
    '06-save-failed': () => _screen(
      layout: const TodayLayout(pinned: [TodayCardId.body]),
      setup: (controller) => controller.saveFailed.value = true,
    ),
  });
}
